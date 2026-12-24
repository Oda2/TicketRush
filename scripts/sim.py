#!/usr/bin/env python3
"""Simulação de balanceamento do TicketRush (issue #3 — plano v3).

Lê os Resources reais (.tres) e simula estações com:
- HP/dano contínuos (cliques_base × 10 × 1.04^estações; Força multiplicativa +25%)
- Estação base 30s, 4 passageiros iniciais + Fluxo
- 5 tiers de passageiros com mix-alvo e rampa (8%→alvo em 8 estações)
- Linha com boss a cada 10 (HP ×20, bilhetes ×5; derrota volta 5)
- Condutor lv1–20 (curva 25×lv^1.7, pontos em níveis pares, catch-up +50%)
- Árvore v3: 5 indicadores × 10 ranks com nível/fundação/preço por valor
  e 4 nós de linha (desbloqueio de tier após boss).

Não modelados (simulação conservadora): crítico, combo, knockback, overkill splash,
passivas/cartas de regra, contratos, prestígio/meta, álbum/shiny e offline.

Uso:
    python3 scripts/sim.py --stations 50 --rates 3
    python3 scripts/sim.py --stations 50 --rates 2,3,4 --scenario custos_2x
"""
from __future__ import annotations

import argparse
import math
import os
import random
import re
from dataclasses import dataclass, field, replace
from typing import Any

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RESOURCES_DIR = os.path.join(ROOT, "resources")

STATION_DURACAO = 30.0
STATION_RAIO_SPAWN = 300.0
STATION_INTERVALO_SPAWN = 1.2
STATION_PASSAGEIROS_INICIAIS = 4
STATION_POSITION = (640.0, 520.0)
STATION_SPAWN_TOP_LIMIT = 360.0
STATION_SPAWN_MARGIN = 64.0
VIEWPORT_SIZE = (1280.0, 720.0)
STATION_DISTANCIA_MINIMA = 74.0
STATION_MAX_TENTATIVAS = 24
CLICK_TICK = 0.05
CATEGORY_PRIORITY = ["fluxo", "forca", "tempo", "valor", "raio"]


def parse_tres(path: str) -> dict[str, str]:
    values: dict[str, str] = {}
    in_resource = False
    with open(path, encoding="utf-8") as fh:
        for raw_line in fh:
            line = raw_line.strip()
            if line.startswith("[resource]"):
                in_resource = True
                continue
            if line.startswith("[") and in_resource:
                break
            if not in_resource or " = " not in line:
                continue
            key, value = line.split(" = ", 1)
            values[key.strip()] = value.strip()
    return values


def as_str(value: str) -> str:
    return value.strip().strip('"')


def as_int(value: str, default: int = 0) -> int:
    try:
        return int(float(value))
    except (TypeError, ValueError):
        return default


def as_float(value: str, default: float = 0.0) -> float:
    try:
        return float(value)
    except (TypeError, ValueError):
        return default


def as_str_array(value: str) -> list[str]:
    return re.findall(r'"([^"]*)"', value or "")


def as_int_array(value: str) -> list[int]:
    match = re.search(r"\(\[([^\]]*)\]\)", value or "")
    if not match:
        return []
    return [int(float(x)) for x in match.group(1).split(",") if x.strip()]


def as_float_array(value: str) -> list[float]:
    match = re.search(r"\(\[([^\]]*)\]\)", value or "")
    if not match:
        return []
    return [float(x) for x in match.group(1).split(",") if x.strip()]


@dataclass(frozen=True)
class PassengerType:
    id: str
    nome: str
    cliques_base: int
    bilhetes: int
    spawn_weight: float
    tier: int


@dataclass(frozen=True)
class Skill:
    id: str
    nome: str
    categoria: str
    tipo: str
    rank: int
    nivel_requisito: int
    fundacao_requisito: int
    custo: int
    custo_pontos: int
    tier_desbloqueado: int
    efeito_valor: float
    pre_requisito: tuple[str, ...]


@dataclass(frozen=True)
class Balance:
    ticket_value_base: int
    xp_per_ticket: float
    spawn_interval_min: float
    station_duration_min: float
    tier_mix: tuple[float, ...]
    tier_starting_share: float
    tier_ramp_stations: int
    tier_unlock_stations: tuple[int, ...]
    boss_hp_multiplier: float
    boss_ticket_multiplier: float
    conductor_level_cap: int
    conductor_xp_base: float
    conductor_xp_exponent: float
    conductor_catchup_bonus: float
    foundation_requirements: tuple[int, ...]
    line_costs: tuple[int, ...]
    line_required_levels: tuple[int, ...]
    line_foundation_requirements: tuple[int, ...]


@dataclass
class GameData:
    balance: Balance
    passengers: list[PassengerType]
    skills: list[Skill]


def load_game_data() -> GameData:
    raw_balance = parse_tres(os.path.join(RESOURCES_DIR, "balance.tres"))
    balance = Balance(
        ticket_value_base=as_int(raw_balance.get("ticket_value_base", "5"), 5),
        xp_per_ticket=as_float(raw_balance.get("xp_per_ticket", "10"), 10.0),
        spawn_interval_min=as_float(raw_balance.get("spawn_interval_min", "0.4"), 0.4),
        station_duration_min=as_float(raw_balance.get("station_duration_min", "3"), 3.0),
        tier_mix=tuple(as_float_array(raw_balance.get("tier_mix", ""))),
        tier_starting_share=as_float(raw_balance.get("tier_starting_share", "0.08"), 0.08),
        tier_ramp_stations=as_int(raw_balance.get("tier_ramp_stations", "8"), 8),
        tier_unlock_stations=tuple(as_int_array(raw_balance.get("tier_unlock_stations", ""))),
        boss_hp_multiplier=as_float(raw_balance.get("boss_hp_multiplier", "20"), 20.0),
        boss_ticket_multiplier=as_float(raw_balance.get("boss_ticket_multiplier", "5"), 5.0),
        conductor_level_cap=as_int(raw_balance.get("conductor_level_cap", "20"), 20),
        conductor_xp_base=as_float(raw_balance.get("conductor_xp_base", "25"), 25.0),
        conductor_xp_exponent=as_float(raw_balance.get("conductor_xp_exponent", "1.7"), 1.7),
        conductor_catchup_bonus=as_float(raw_balance.get("conductor_catchup_bonus", "0.5"), 0.5),
        foundation_requirements=tuple(as_int_array(raw_balance.get("foundation_requirements", ""))),
        line_costs=tuple(as_int_array(raw_balance.get("line_costs", ""))),
        line_required_levels=tuple(as_int_array(raw_balance.get("line_required_levels", ""))),
        line_foundation_requirements=tuple(as_int_array(raw_balance.get("line_foundation_requirements", ""))),
    )
    passengers: list[PassengerType] = []
    pax_dir = os.path.join(RESOURCES_DIR, "passengers")
    for file_name in sorted(os.listdir(pax_dir)):
        if not file_name.endswith(".tres"):
            continue
        raw = parse_tres(os.path.join(pax_dir, file_name))
        passengers.append(PassengerType(
            id=file_name[:-5],
            nome=as_str(raw.get("nome", file_name[:-5])),
            cliques_base=as_int(raw.get("cliques_base", "1"), 1),
            bilhetes=as_int(raw.get("bilhetes", "1"), 1),
            spawn_weight=as_float(raw.get("spawn_weight", "1"), 1.0),
            tier=as_int(raw.get("tier", "1"), 1),
        ))
    skills: list[Skill] = []
    skills_dir = os.path.join(RESOURCES_DIR, "skills")
    for file_name in sorted(os.listdir(skills_dir)):
        if not file_name.endswith(".tres"):
            continue
        raw = parse_tres(os.path.join(skills_dir, file_name))
        skills.append(Skill(
            id=as_str(raw.get("id", file_name[:-5])),
            nome=as_str(raw.get("nome", "")),
            categoria=as_str(raw.get("categoria", "")),
            tipo=as_str(raw.get("tipo", "indicador")),
            rank=as_int(raw.get("rank", "1"), 1),
            nivel_requisito=as_int(raw.get("nivel_requisito", "1"), 1),
            fundacao_requisito=as_int(raw.get("fundacao_requisito", "0"), 0),
            custo=as_int(raw.get("custo", "0"), 0),
            custo_pontos=as_int(raw.get("custo_pontos", "0"), 0),
            tier_desbloqueado=as_int(raw.get("tier_desbloqueado", "0"), 0),
            efeito_valor=as_float(raw.get("efeito_valor", "0"), 0.0),
            pre_requisito=tuple(as_str_array(raw.get("pre_requisito", ""))),
        ))
    return GameData(balance=balance, passengers=passengers, skills=skills)


@dataclass
class StationResult:
    station: int
    earned_coins: int
    tickets: int
    xp_gained: int
    spawns_attempted: int
    spawns_placed: int
    cleared: int
    duration: float
    spawn_interval: float
    level: int
    coins_bank: int
    unlocked_count: int
    line_station: int = 1
    conductor_level: int = 1
    tiers_unlocked: int = 1
    boss_station: bool = False
    boss_won: bool = True
    purchases: list[str] = field(default_factory=list)


class Bot:
    def __init__(self, data: GameData, rng: random.Random):
        self.data = data
        self.rng = rng
        self.coins = 0
        self.tickets = 0
        self.level = 1  # nível da run (só para XP de passivas; não modelado)
        self.xp = 0
        self.unlocked: set[str] = set()
        self.skills_by_id = {s.id: s for s in data.skills}
        self.conductor_level = 1
        self.conductor_xp = 0
        self.special_points = 0
        self.line_station = 1
        self.best_station = 1
        self.stations_completed = 0
        self.unlocked_tiers = [1]
        self.tier_unlock_stations: dict[int, int] = {}
        self.bosses_defeated: set[int] = set()
        self.force_mult = 1.0
        self.bonus_raio = 0.0
        self.bonus_tempo = 0.0
        self.bonus_valor = 0
        self.bonus_spawn = 0.0
        self.bonus_inicio = 0

    def indicator_rank(self, category: str) -> int:
        return sum(1 for r in range(1, 11) if f"{category}_{r}" in self.unlocked)

    def foundation_points(self, exclude: str, cap_rank: int) -> int:
        return sum(min(self.indicator_rank(c), cap_rank) for c in CATEGORY_PRIORITY if c != exclude)

    def foundation_total(self) -> int:
        return sum(self.indicator_rank(c) for c in CATEGORY_PRIORITY)

    def _foundation_extra_met(self, skill: Skill) -> bool:
        if skill.tipo != "indicador":
            return True
        if skill.rank == 4:
            return sum(1 for c in CATEGORY_PRIORITY if c != skill.categoria and self.indicator_rank(c) >= 2) >= 3
        if skill.rank == 7:
            return sum(1 for c in CATEGORY_PRIORITY if c != skill.categoria and self.indicator_rank(c) >= 3) >= 4
        return True

    def recompute_bonuses(self) -> None:
        self.force_mult = 1.0
        self.bonus_raio = 0.0
        self.bonus_tempo = 0.0
        self.bonus_valor = 0
        self.bonus_spawn = 0.0
        self.bonus_inicio = 0
        for sid in self.unlocked:
            skill = self.skills_by_id[sid]
            if skill.tipo != "indicador":
                continue
            if skill.categoria == "forca":
                self.force_mult *= (1.0 + skill.efeito_valor)
            elif skill.categoria == "raio":
                self.bonus_raio += skill.efeito_valor
            elif skill.categoria == "tempo":
                self.bonus_tempo += skill.efeito_valor
            elif skill.categoria == "valor":
                self.bonus_valor += int(round(skill.efeito_valor))
            elif skill.categoria == "fluxo":
                self.bonus_spawn += skill.efeito_valor
                self.bonus_inicio += 1

    def xp_needed(self) -> int:
        return max(1, round(100.0 * (self.level ** 1.0)))

    def add_xp(self, amount: int) -> None:
        self.xp += amount
        while self.xp >= self.xp_needed():
            self.xp -= self.xp_needed()
            self.level += 1

    def conductor_xp_required(self, lvl: int | None = None) -> int:
        level = self.conductor_level if lvl is None else lvl
        b = self.data.balance
        raw = b.conductor_xp_base * ((level + 1) ** b.conductor_xp_exponent - level ** b.conductor_xp_exponent)
        return max(1, round(raw))

    def add_conductor_xp(self, amount: int) -> None:
        cap = self.data.balance.conductor_level_cap
        if self.conductor_level >= cap:
            self.conductor_xp = 0
            return
        self.conductor_xp += amount
        while self.conductor_level < cap and self.conductor_xp >= self.conductor_xp_required():
            self.conductor_xp -= self.conductor_xp_required()
            self.conductor_level += 1
            if self.conductor_level % 2 == 0:
                self.special_points += 1
        if self.conductor_level >= cap:
            self.conductor_xp = 0

    def station_duration(self) -> float:
        return max(self.data.balance.station_duration_min, STATION_DURACAO + self.bonus_tempo)

    def spawn_interval(self) -> float:
        return max(self.data.balance.spawn_interval_min, STATION_INTERVALO_SPAWN - self.bonus_spawn)

    def initial_passengers(self) -> int:
        return max(1, STATION_PASSAGEIROS_INICIAIS + self.bonus_inicio)

    def ticket_value(self) -> int:
        return self.data.balance.ticket_value_base + self.bonus_valor

    def click_damage(self) -> float:
        return 10.0 * self.force_mult

    def hp_for(self, cliques_base: int) -> float:
        return float(cliques_base) * 10.0 * pow(1.04, float(self.stations_completed))

    def reward_for(self, base_tickets: int) -> int:
        return max(1, round(float(base_tickets) * pow(1.05, float(self.stations_completed))))

    def tier_spawn_weights(self) -> list[float]:
        shares = [0.0] * 5
        unlocked = sorted(self.unlocked_tiers)
        stage = max(unlocked) if unlocked else 1
        offset = (stage - 1) * 5
        ramping: list[int] = []
        ramping_total = 0.0
        for i in range(5):
            tier = i + 1
            if tier not in self.unlocked_tiers or tier > stage:
                continue
            target = self.data.balance.tier_mix[offset + i] if offset + i < len(self.data.balance.tier_mix) else 0.0
            if target <= 0.0:
                continue
            if tier > 1:
                ramp_len = max(1, self.data.balance.tier_ramp_stations)
                since = self.stations_completed - self.tier_unlock_stations.get(tier, 0)
                if since < ramp_len:
                    ramp_share = min(target, self.data.balance.tier_starting_share
                                     + (target - self.data.balance.tier_starting_share) * max(0, since) / ramp_len)
                    shares[i] = ramp_share
                    ramping.append(i)
                    ramping_total += ramp_share
                    continue
            shares[i] = target
        if ramping:
            remaining = max(0.0, 1.0 - ramping_total)
            fixed_total = sum(shares[i] for i in range(5) if shares[i] > 0 and i not in ramping)
            if fixed_total > 0:
                for i in range(5):
                    if shares[i] > 0 and i not in ramping:
                        shares[i] = shares[i] / fixed_total * remaining
            elif ramping_total > 0:
                for i in ramping:
                    shares[i] /= ramping_total
        total = sum(shares)
        if total <= 0:
            shares[0] = 1.0
        elif abs(total - 1.0) > 1e-4:
            shares = [s / total for s in shares]
        return shares

    def pick_passenger(self) -> PassengerType:
        weights = self.tier_spawn_weights()
        total = sum(max(0.0, w) for w in weights)
        roll = self.rng.random() * total
        chosen_tier = 1
        for i, w in enumerate(weights):
            roll -= max(0.0, w)
            if roll <= 0:
                chosen_tier = i + 1
                break
        candidates = [p for p in self.data.passengers if p.tier == chosen_tier and p.spawn_weight > 0]
        if not candidates:
            candidates = [p for p in self.data.passengers if p.spawn_weight > 0]
        total_w = sum(p.spawn_weight for p in candidates)
        roll2 = self.rng.random() * total_w
        for p in candidates:
            roll2 -= p.spawn_weight
            if roll2 <= 0:
                return p
        return candidates[-1]

    def find_spawn_position(self, alive: list[dict[str, Any]]) -> tuple[float, float] | None:
        for _ in range(STATION_MAX_TENTATIVAS):
            angle = self.rng.random() * math.tau
            distance = math.sqrt(self.rng.random()) * STATION_RAIO_SPAWN
            candidate = (math.cos(angle) * distance, math.sin(angle) * distance)
            global_x = STATION_POSITION[0] + candidate[0]
            global_y = STATION_POSITION[1] + candidate[1]
            if not (STATION_SPAWN_MARGIN <= global_x <= VIEWPORT_SIZE[0] - STATION_SPAWN_MARGIN):
                continue
            if not (STATION_SPAWN_TOP_LIMIT <= global_y <= VIEWPORT_SIZE[1] - STATION_SPAWN_MARGIN):
                continue
            if all(math.dist(candidate, other["pos"]) >= STATION_DISTANCIA_MINIMA for other in alive):
                return candidate
        return None

    def available_skills(self) -> list[Skill]:
        result: list[Skill] = []
        for skill in self.data.skills:
            if skill.id in self.unlocked or skill.tipo == "regra":
                continue
            if all(req in self.unlocked for req in skill.pre_requisito):
                if skill.tipo == "indicador":
                    if self.conductor_level < skill.nivel_requisito:
                        continue
                    if self.foundation_points(skill.categoria, skill.rank) < skill.fundacao_requisito:
                        continue
                    if not self._foundation_extra_met(skill):
                        continue
                elif skill.tipo == "linha":
                    threshold = 0
                    if 2 <= skill.tier_desbloqueado <= 5 and skill.tier_desbloqueado - 2 < len(self.data.balance.tier_unlock_stations):
                        threshold = self.data.balance.tier_unlock_stations[skill.tier_desbloqueado - 2]
                    if threshold and threshold not in self.bosses_defeated:
                        continue
                    if self.conductor_level < skill.nivel_requisito:
                        continue
                    if self.foundation_total() < skill.fundacao_requisito:
                        continue
                result.append(skill)
        return result

    def buy_greedy(self) -> list[str]:
        bought: list[str] = []
        while True:
            candidates = [s for s in self.available_skills() if s.custo <= self.coins]
            if not candidates:
                break
            candidate = min(candidates, key=lambda s: (s.custo, CATEGORY_PRIORITY.index(s.categoria) if s.categoria in CATEGORY_PRIORITY else 99, s.id))
            self.coins -= candidate.custo
            self.unlocked.add(candidate.id)
            if candidate.tipo == "linha" and candidate.tier_desbloqueado >= 2:
                tier = candidate.tier_desbloqueado
                if tier not in self.unlocked_tiers:
                    self.unlocked_tiers.append(tier)
                    self.tier_unlock_stations[tier] = self.stations_completed
            self.recompute_bonuses()
            bought.append(candidate.id)
        return bought


def simulate_station(bot: Bot, click_rate: float, iteration: int) -> StationResult:
    station_number = bot.line_station
    is_boss = station_number % 10 == 0
    duration = bot.station_duration()
    interval = bot.spawn_interval()
    spawn_times: list[float] = [] if is_boss else [0.0] * bot.initial_passengers()
    if not is_boss:
        t = interval
        while t < duration - 1e-9:
            spawn_times.append(t)
            t += interval
    alive: list[dict[str, Any]] = []
    tickets = 0
    xp_gained = 0
    spawns_attempted = 0
    spawns_placed = 0
    cleared = 0
    click_budget = 0.0
    next_spawn = 0
    steps = int(round(duration / CLICK_TICK))
    boss_alive = False
    if is_boss:
        highest = max(bot.unlocked_tiers)
        tier_types = [p for p in bot.data.passengers if p.tier == highest]
        boss_type = max(tier_types, key=lambda p: p.cliques_base) if tier_types else bot.data.passengers[0]
        boss_hp = bot.hp_for(boss_type.cliques_base) * bot.data.balance.boss_hp_multiplier
        boss_tickets = max(1, round(bot.reward_for(boss_type.bilhetes) * bot.data.balance.boss_ticket_multiplier))
        alive.append({"pos": (0.0, 0.0), "hp": boss_hp, "bilhetes": boss_tickets, "boss": True})
        spawns_attempted = 1
        spawns_placed = 1
        boss_alive = True
    for step in range(steps):
        now = step * CLICK_TICK
        while next_spawn < len(spawn_times) and spawn_times[next_spawn] <= now + 1e-9:
            next_spawn += 1
            spawns_attempted += 1
            ptype = bot.pick_passenger()
            pos = bot.find_spawn_position(alive)
            if pos is None:
                continue
            spawns_placed += 1
            alive.append({"pos": pos, "hp": bot.hp_for(ptype.cliques_base), "bilhetes": bot.reward_for(ptype.bilhetes)})
        click_budget += click_rate * CLICK_TICK
        while click_budget >= 1.0 and alive:
            click_budget -= 1.0
            target = min(alive, key=lambda p: (p["hp"], -p["bilhetes"]))
            target["hp"] -= bot.click_damage()
            if target["hp"] <= 0.0:
                alive.remove(target)
                cleared += 1
                tickets += target["bilhetes"]
                xp_gained += int(target["bilhetes"] * bot.data.balance.xp_per_ticket + 0.5)
                if target.get("boss"):
                    boss_alive = False
                    break
        if is_boss and not boss_alive:
            break
    boss_won = (not is_boss) or (not boss_alive)
    earned = tickets * bot.ticket_value()
    bot.coins += earned
    bot.add_xp(xp_gained)
    # Conductor XP, linha/boss e progressão.
    base_xp = 20 + 2 * station_number
    if is_boss:
        if boss_won:
            bot.bosses_defeated.add(station_number)
            bot.line_station = station_number + 1
            sig = int(round(base_xp * 0.5))
        else:
            bot.line_station = max(1, station_number - 5)
            base_xp = int(round(base_xp * 0.5))
    else:
        bot.line_station = station_number + 1
    bot.stations_completed += 1
    bot.best_station = max(bot.best_station, station_number)
    expected = max(1, min(bot.data.balance.conductor_level_cap, 1 + bot.stations_completed // 4))
    if bot.conductor_level < expected:
        base_xp = int(round(base_xp * (1.0 + bot.data.balance.conductor_catchup_bonus)))
    bot.add_conductor_xp(base_xp)
    return StationResult(
        station=iteration,
        earned_coins=earned,
        tickets=tickets,
        xp_gained=xp_gained,
        spawns_attempted=spawns_attempted,
        spawns_placed=spawns_placed,
        cleared=cleared,
        duration=duration,
        spawn_interval=interval,
        level=bot.level,
        coins_bank=bot.coins,
        unlocked_count=len(bot.unlocked),
        line_station=station_number,
        conductor_level=bot.conductor_level,
        tiers_unlocked=len(bot.unlocked_tiers),
        boss_station=is_boss,
        boss_won=boss_won,
    )


def apply_scenario(data: GameData, scenario: str) -> GameData:
    if scenario == "atual":
        return data
    if scenario == "custos_2x":
        skills = [replace(s, custo=s.custo * 2) if s.tipo != "regra" else s for s in data.skills]
        return GameData(balance=data.balance, passengers=data.passengers, skills=skills)
    if scenario == "ajuste":
        skills = []
        for s in data.skills:
            if s.tipo == "indicador":
                skills.append(replace(s, custo=max(1, int(round(s.custo * 1.5))), efeito_valor=s.efeito_valor * 1.25))
            else:
                skills.append(s)
        return GameData(balance=data.balance, passengers=data.passengers, skills=skills)
    raise SystemExit(f"cenário desconhecido: {scenario}")


def run_simulation(data: GameData, click_rate: float, stations: int, seed: int) -> list[StationResult]:
    rng = random.Random(seed)
    bot = Bot(data, rng)
    results: list[StationResult] = []
    for index in range(1, stations + 1):
        result = simulate_station(bot, click_rate, index)
        result.purchases = bot.buy_greedy()
        result.coins_bank = bot.coins
        result.unlocked_count = len(bot.unlocked)
        results.append(result)
    return results


MILESTONES = [1, 2, 3, 5, 10, 20, 35, 50, 75, 100, 150, 200, 300, 400, 500]


def print_report(results: list[StationResult], click_rate: float, total_skills: int) -> None:
    print(f"\n=== Taxa de cliques: {click_rate:.1f} cliques/s ===")
    print(f"{'Iter':>5} | {'Linha':>5} | {'Moedas':>8} | {'Bilhetes':>8} | {'Cond':>4} | {'Skills':>6} | {'Tiers':>5} | {'Duração':>7} | {'Intervalo':>9}")
    print("-" * 92)
    selected = set(MILESTONES)
    selected.add(len(results))
    for r in results:
        if r.station in selected:
            boss = " BOSS" if r.boss_station else ""
            if r.boss_station and not r.boss_won:
                boss += " (falhou)"
            print(f"{r.station:>5} | {r.line_station:>5}{boss} | {r.earned_coins:>8} | {r.tickets:>8} | "
                  f"{r.conductor_level:>4} | {r.unlocked_count:>6} | {r.tiers_unlocked:>5} | {r.duration:>6.1f}s | {r.spawn_interval:>8.2f}s")

    def first_station(predicate) -> int | None:
        for r in results:
            if predicate(r):
                return r.station
        return None

    def fmt(value: int | None) -> str:
        return f"estação {value}" if value is not None else f"não em {len(results)} estações"

    average_last = sum(r.earned_coins for r in results[-20:]) / min(20, len(results))
    average_first = sum(r.earned_coins for r in results[:10]) / min(10, len(results))
    print(f"1ª compra:                   {fmt(first_station(lambda r: r.unlocked_count >= 1))}")
    print(f"Todas as linhas (Tiers 2-5): {fmt(first_station(lambda r: r.tiers_unlocked >= 5))}")
    print(f"Primeiro boss:               {fmt(first_station(lambda r: r.boss_station))}")
    print(f"Skill comprável total:       {total_skills} (indicadores+linhas; regras não modeladas)")
    print(f"Renda média: primeiras 10 = {average_first:.1f}/estação; últimas 20 = {average_last:.1f}/estação "
          f"(x{average_last / max(1.0, average_first):.1f})")
    if results:
        last = results[-1]
        print(f"Estado final: linha {last.line_station}, Condutor Nv. {last.conductor_level}, "
              f"Tiers {last.tiers_unlocked}, skills {last.unlocked_count}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Simulação de balanceamento do TicketRush")
    parser.add_argument("--stations", type=int, default=300)
    parser.add_argument("--rates", type=str, default="2,3,4")
    parser.add_argument("--scenario", type=str, default="atual", choices=["atual", "custos_2x", "ajuste"])
    parser.add_argument("--seed", type=int, default=1234)
    args = parser.parse_args()
    data = apply_scenario(load_game_data(), args.scenario)
    print("TicketRush — simulação de balanceamento (plano v3)")
    print(f"Cenário: {args.scenario} | estações: {args.stations} | semente: {args.seed}")
    print(f"Passageiros: {len(data.passengers)} | Tiers: {len(set(p.tier for p in data.passengers))} | "
          f"Skills: {len(data.skills)} (indicadores+linhas+regras)")
    total_skills = sum(1 for s in data.skills if s.tipo in ("indicador", "linha"))
    for rate_text in args.rates.split(","):
        rate = float(rate_text)
        results = run_simulation(data, rate, args.stations, args.seed)
        print_report(results, rate, total_skills)


if __name__ == "__main__":
    main()
