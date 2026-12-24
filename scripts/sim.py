#!/usr/bin/env python3
"""Simulação de balanceamento do TicketRush (Sprint 4).

Lê os Resources reais do projeto (resources/passengers/*.tres, resources/skills/*.tres
e resources/balance.tres) para não duplicar números, simula estações com um bot que
clica e compra habilidades e imprime métricas de progressão.

Uso (a partir da raiz do projeto Godot):
    python3 scripts/sim.py
    python3 scripts/sim.py --stations 400 --rates 2,3,4 --scenario atual
    python3 scripts/sim.py --scenario ajuste --stations 200

Premissas do modelo (documentadas em 01-GDD/Balance.md):
- Taxa de cliques constante por segundo (cenários: casual 2, ativo 3, ágil 4).
- O bot sempre clica no passageiro com menos cliques restantes (desempate: mais bilhetes).
- Onda inicial em t = 0 com 4 + bônus da categoria Início passageiros; depois spawns
  em I, 2I, ... enquanto t < duração (igual à Station.gd).
- Posição uniforme no disco de raio 300 px centrado na estação (640, 520), recortado
  para a região inferior visível da tela (y entre 360 e 656; margem lateral 64 px),
  distância mínima 74 px e 24 tentativas; se não houver posição, o spawn é pulado.
- HP contínuo: hp = cliques_base × 10 × escala de HP da estação; dano por clique =
  10 × multiplicador multiplicativo de Força (+25% por nó).
- Crítico, combo, knockback e o multi-hit do raio do cursor não são modelados;
  habilidades passivas de level up (XP) também não. A simulação é conservadora.
- Escala por estação: HP ×1.04 e bilhetes ×1.05 por estação concluída.
- Tiers de passageiros, mix/rampa, boss e desbloqueios de linha não são modelados
  nesta versão da simulação (equivale a ficar no Tier 1).
- Após cada estação o bot compra, enquanto puder, a habilidade disponível mais barata
  (empate: valor > forca > tempo > spawn > inicio > raio > xp).
- XP e nível são rastreados, mas ainda não afetam a renda (não há efeito de nível no GDD).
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

# Parâmetros padrão da Station.gd (exportados na cena)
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

CATEGORY_PRIORITY = ["valor", "forca", "tempo", "spawn", "inicio", "raio", "xp"]


# ---------------------------------------------------------------------------
# Leitura dos Resources (.tres)
# ---------------------------------------------------------------------------

def parse_tres(path: str) -> dict[str, str]:
    """Lê um .tres simples (chave = valor) da seção [resource]."""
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


@dataclass(frozen=True)
class PassengerType:
    id: str
    nome: str
    cliques_base: int
    bilhetes: int
    spawn_weight: float


@dataclass(frozen=True)
class Skill:
    id: str
    nome: str
    categoria: str
    custo: int
    efeito_valor: float
    pre_requisito: tuple[str, ...]


@dataclass(frozen=True)
class Balance:
    ticket_value_base: int
    xp_per_ticket: float
    xp_base_per_level: float
    xp_level_exponent: float
    spawn_interval_min: float
    station_duration_min: float


@dataclass
class GameData:
    balance: Balance
    passengers: list[PassengerType]
    skills: list[Skill]


def load_game_data() -> GameData:
    balance_raw = parse_tres(os.path.join(RESOURCES_DIR, "balance.tres"))
    balance = Balance(
        ticket_value_base=as_int(balance_raw["ticket_value_base"], 5),
        xp_per_ticket=as_float(balance_raw["xp_per_ticket"], 10.0),
        xp_base_per_level=as_float(balance_raw["xp_base_per_level"], 100.0),
        xp_level_exponent=as_float(balance_raw["xp_level_exponent"], 1.0),
        spawn_interval_min=as_float(balance_raw["spawn_interval_min"], 0.4),
        station_duration_min=as_float(balance_raw["station_duration_min"], 3.0),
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
            cliques_base=as_int(raw["cliques_base"], 1),
            bilhetes=as_int(raw["bilhetes"], 1),
            spawn_weight=as_float(raw["spawn_weight"], 1.0),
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
            categoria=as_str(raw["categoria"]),
            custo=as_int(raw["custo"], 0),
            efeito_valor=as_float(raw["efeito_valor"], 0.0),
            pre_requisito=tuple(as_str_array(raw.get("pre_requisito", ""))),
        ))
    skills.sort(key=lambda s: (CATEGORY_PRIORITY.index(s.categoria) if s.categoria in CATEGORY_PRIORITY else 99, s.custo, s.id))
    return GameData(balance=balance, passengers=passengers, skills=skills)


# ---------------------------------------------------------------------------
# Simulação
# ---------------------------------------------------------------------------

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
    purchases: list[str] = field(default_factory=list)


class Bot:
    """Estado do jogador simulado (economia + habilidades)."""

    def __init__(self, data: GameData, rng: random.Random):
        self.data = data
        self.rng = rng
        self.coins = 0
        self.tickets = 0
        self.xp = 0
        self.level = 1
        self.unlocked: set[str] = set()
        self.bonuses: dict[str, float] = {c: 0.0 for c in CATEGORY_PRIORITY}
        self.bonuses["forca"] = 1.0
        self.skills_by_id = {s.id: s for s in data.skills}

    # --- Derivados ---
    def xp_needed(self) -> int:
        b = self.data.balance
        return max(1, round(b.xp_base_per_level * (self.level ** b.xp_level_exponent)))

    def add_xp(self, amount: int) -> None:
        self.xp += amount
        while self.xp >= self.xp_needed():
            self.xp -= self.xp_needed()
            self.level += 1

    def station_duration(self) -> float:
        b = self.data.balance
        return max(b.station_duration_min, STATION_DURACAO + self.bonuses["tempo"])

    def spawn_interval(self) -> float:
        b = self.data.balance
        return max(b.spawn_interval_min, STATION_INTERVALO_SPAWN - self.bonuses["spawn"])

    def spawn_radius(self) -> float:
        return STATION_RAIO_SPAWN

    def initial_passengers(self) -> int:
        return max(1, STATION_PASSAGEIROS_INICIAIS + int(round(self.bonuses.get("inicio", 0.0))))

    def ticket_value(self) -> int:
        return self.data.balance.ticket_value_base + int(round(self.bonuses["valor"]))

    def click_damage(self) -> float:
        return 10.0 * max(0.01, self.bonuses["forca"])

    def hp_for(self, cliques_base: int, station_index: int) -> float:
        return float(cliques_base) * 10.0 * pow(1.04, float(station_index - 1))

    def reward_for(self, base_tickets: int, station_index: int) -> int:
        return max(1, round(float(base_tickets) * pow(1.05, float(station_index - 1))))

    # --- Sorteios ---
    def pick_passenger(self) -> PassengerType:
        total = sum(p.spawn_weight for p in self.data.passengers if p.spawn_weight > 0)
        roll = self.rng.random() * total
        for p in self.data.passengers:
            if p.spawn_weight <= 0:
                continue
            roll -= p.spawn_weight
            if roll <= 0:
                return p
        return self.data.passengers[-1]

    def find_spawn_position(self, alive: list[dict[str, Any]]) -> tuple[float, float] | None:
        radius = self.spawn_radius()
        for _ in range(STATION_MAX_TENTATIVAS):
            angle = self.rng.random() * math.tau
            distance = math.sqrt(self.rng.random()) * radius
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

    # --- Compra ---
    def available_skills(self) -> list[Skill]:
        result = []
        for skill in self.data.skills:
            if skill.id in self.unlocked:
                continue
            if all(req in self.unlocked for req in skill.pre_requisito):
                result.append(skill)
        return result

    def buy_greedy(self) -> list[str]:
        bought: list[str] = []
        while True:
            candidates = [s for s in self.available_skills() if s.custo <= self.coins]
            if not candidates:
                break
            candidate = min(candidates, key=lambda s: (s.custo, CATEGORY_PRIORITY.index(s.categoria), s.id))
            self.coins -= candidate.custo
            self.unlocked.add(candidate.id)
            if candidate.categoria == "forca":
                self.bonuses["forca"] *= (1.0 + candidate.efeito_valor)
            else:
                self.bonuses[candidate.categoria] += candidate.efeito_valor
            bought.append(candidate.id)
        return bought


def simulate_station(bot: Bot, click_rate: float, station_index: int) -> StationResult:
    duration = bot.station_duration()
    interval = bot.spawn_interval()

    spawn_times: list[float] = [0.0] * bot.initial_passengers()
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

    for step in range(steps):
        now = step * CLICK_TICK
        # 1) Spawns agendados para este instante.
        while next_spawn < len(spawn_times) and spawn_times[next_spawn] <= now + 1e-9:
            next_spawn += 1
            spawns_attempted += 1
            ptype = bot.pick_passenger()
            pos = bot.find_spawn_position(alive)
            if pos is None:
                continue  # círculo lotado: spawn pulado
            spawns_placed += 1
            alive.append({
                "pos": pos,
                "hp": bot.hp_for(ptype.cliques_base, station_index),
                "bilhetes": bot.reward_for(ptype.bilhetes, station_index),
            })

        # 2) Cliques acumulados neste tick (dano contínuo).
        click_budget += click_rate * CLICK_TICK
        while click_budget >= 1.0 and alive:
            click_budget -= 1.0
            target = min(alive, key=lambda p: (p["hp"], -p["bilhetes"]))
            target["hp"] -= bot.click_damage()
            if target["hp"] <= 0.0:
                alive.remove(target)
                cleared += 1
                tickets += target["bilhetes"]
                xp_gained += int(target["bilhetes"] * bot.data.balance.xp_per_ticket
                                 * (1.0 + bot.bonuses["xp"]) + 0.5)

    earned = tickets * bot.ticket_value()
    bot.coins += earned
    bot.add_xp(xp_gained)
    return StationResult(
        station=station_index,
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
    )


def apply_scenario(data: GameData, scenario: str) -> GameData:
    if scenario == "atual":
        return data
    if scenario == "custos_2x":
        # Curva de custo com crescimento 2x: 20 -> 40 -> 80 -> 160 -> 320 -> 640 -> 1280.
        new_costs = [20, 40, 80, 160, 320, 640, 1280]
        skills = []
        for skill in data.skills:
            tier = int(skill.id.rsplit("_", 1)[1]) - 1
            skills.append(replace(skill, custo=new_costs[tier]))
        return GameData(balance=data.balance, passengers=data.passengers, skills=skills)
    if scenario == "ajuste":
        # Proposta sugerida em 01-GDD/Balance.md:
        # custos [20, 40, 80, 160, 320, 640, 1280] + efeitos de forca/valor crescendo com o tier.
        new_costs = [20, 40, 80, 160, 320, 640, 1280]
        new_effects = {
            # efeito do tier n (1..7)
            "raio": [15, 15, 15, 15, 20, 20, 20],
            "forca": [0.25, 0.25, 0.25, 0.25, 0.25, 0.25, 0.25],
            "tempo": [2, 2, 2, 2, 3, 3, 3],
            "valor": [1, 1, 1, 2, 2, 3, 3],
            "spawn": [0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1],
            "inicio": [1, 1, 1, 1, 1, 1, 1],
            "xp": [0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1],
        }
        skills = []
        for skill in data.skills:
            tier = int(skill.id.rsplit("_", 1)[1])
            skills.append(replace(skill, custo=new_costs[tier - 1],
                                  efeito_valor=float(new_effects[skill.categoria][tier - 1])))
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


# ---------------------------------------------------------------------------
# Relatório
# ---------------------------------------------------------------------------

MILESTONES = [1, 2, 3, 5, 10, 20, 35, 50, 75, 100, 150, 200, 300, 400, 500]


def first_station_where(results: list[StationResult], predicate) -> int | None:
    for result in results:
        if predicate(result):
            return result.station
    return None


def print_report(results: list[StationResult], click_rate: float, total_skills: int) -> None:
    print(f"\n=== Taxa de cliques: {click_rate:.1f} cliques/s ===")
    print(f"{'Estação':>8} | {'Moedas/estação':>14} | {'Bilhetes':>8} | {'Spawns':>8} | {'Nível':>5} | "
          f"{'Habilidades':>11} | {'Duração':>7} | {'Intervalo':>9}")
    print("-" * 96)
    selected = set(MILESTONES)
    selected.add(len(results))
    for result in results:
        if result.station in selected:
            print(f"{result.station:>8} | {result.earned_coins:>14} | {result.tickets:>8} | "
                  f"{result.spawns_placed:>8} | {result.level:>5} | {result.unlocked_count:>11} | "
                  f"{result.duration:>6.1f}s | {result.spawn_interval:>8.2f}s")

    def station_of_count(target: int) -> int | None:
        return first_station_where(results, lambda r: r.unlocked_count >= target)

    categories = total_skills // 7
    tier1 = station_of_count(categories)
    tier2 = station_of_count(categories * 2)
    tier4 = station_of_count(categories * 4)
    one_category = first_station_where(results, lambda r: _category_maxed(results, r.station))
    all_skills = station_of_count(total_skills)
    average_last = sum(r.earned_coins for r in results[-20:]) / min(20, len(results))
    average_first = sum(r.earned_coins for r in results[:10]) / min(10, len(results))

    def fmt(value: int | None) -> str:
        return f"estação {value}" if value is not None else f"não em {len(results)} estações"

    print(f"1ª habilidade comprada:      {fmt(station_of_count(1))}")
    print(f"Todas do tier 1 ({categories}):      {fmt(tier1)}")
    print(f"Todas do tier 2 (50):        {fmt(tier2)}")
    print(f"Todas do tier 4 (300):       {fmt(tier4)}")
    print(f"1ª categoria completa (7):   {fmt(one_category)}")
    print(f"Árvore inteira ({total_skills} nós):     {fmt(all_skills)}")
    print(f"Renda média: primeiras 10 estações = {average_first:.1f}/estação; "
          f"últimas 20 = {average_last:.1f}/estação (x{average_last / max(1.0, average_first):.1f})")


def _category_maxed(results: list[StationResult], up_to_station: int) -> bool:
    """Verifica se alguma categoria tem 7 nós comprados até a estação informada."""
    # Reconstruída a partir dos ids comprados nas estações 1..up_to_station.
    bought: dict[str, int] = {}
    for result in results[:up_to_station]:
        for skill_id in result.purchases:
            category = skill_id.rsplit("_", 1)[0]
            bought[category] = bought.get(category, 0) + 1
    return any(count >= 7 for count in bought.values())


def main() -> None:
    parser = argparse.ArgumentParser(description="Simulação de balanceamento do TicketRush")
    parser.add_argument("--stations", type=int, default=300, help="número de estações simuladas")
    parser.add_argument("--rates", type=str, default="2,3,4", help="taxas de cliques/s separadas por vírgula")
    parser.add_argument("--scenario", type=str, default="atual",
                        choices=["atual", "custos_2x", "ajuste"], help="cenário de balanceamento")
    parser.add_argument("--seed", type=int, default=1234, help="semente do gerador aleatório")
    args = parser.parse_args()

    data = apply_scenario(load_game_data(), args.scenario)

    print("TicketRush — simulação de balanceamento")
    print(f"Cenário: {args.scenario} | estações: {args.stations} | semente: {args.seed}")
    print("Passageiros: " + ", ".join(
        f"{p.nome} ({p.cliques_base} cliques, {p.bilhetes} bilhete(s), peso {p.spawn_weight:g})"
        for p in data.passengers))
    costs = sorted({s.custo for s in data.skills})
    print("Custos por tier: " + " -> ".join(str(c) for c in costs))
    print(f"Valor base do bilhete: {data.balance.ticket_value_base} moeda(s) | "
          f"XP por bilhete: {data.balance.xp_per_ticket:g} | "
          f"XP para o próximo nível: {data.balance.xp_base_per_level:g} * nível^{data.balance.xp_level_exponent:g}")

    for rate in [float(x) for x in args.rates.split(",") if x.strip()]:
        results = run_simulation(data, rate, args.stations, args.seed)
        print_report(results, rate, len(data.skills))


if __name__ == "__main__":
    main()
