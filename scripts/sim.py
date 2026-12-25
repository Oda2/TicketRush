#!/usr/bin/env python3
"""Simulação de balanceamento do TicketRush (capacidade/assentos + árvore livre).

Lê os Resources reais (.tres) e simula o jogo com:
- HP/dano contínuos, crítico, combo, knockback, overkill splash, Terremoto/Executor
- passivas percentuais (24) e cartas de regra (12), escolha em level up
- ramos de regra (3 ramos + capstones exclusivos), condutores automáticos,
  passageiro dourado, VIP, shiny
- contratos + diário (recompensas em moedas, Selos e XP de Condutor)
- 5 tiers com mix-alvo, rampa, bosses a cada 10 e linha/recorde
- Condutor lv1–20+ (curva 25×lv^1.7, pontos, catch-up, teto +5/prestígio)
- árvore livre: indicadores 15 ranks (11-15 pós-prestígio), linhas atrás do boss,
  tronco Vagões (+10 assentos, gate de nível), regras pagas em moeda com custo
  crescente, desconto do Condutor, upgrade infinito +3% 100x1,25^n
- capacidade: base 30 assentos, trem parte ao lotar, boss fora do teto e
  isento do corte de duração x0,67, cartas de capacidade nas 5 raridades
- tetos: contrato <=25% renda média recente; offline <=30% renda ativa/h;
  dourado/shiny sem escala de estação; Valor percentual multiplicativo
- prestígio "Nova Linha", Selos, meta-árvore, re-ramp 2× mais rápido
- álbum/marcos/shiny (Nv. 8) e cálculo de offline

Uso:
    python3 scripts/sim.py --stations 50 --rates 3
    python3 scripts/sim.py --stations 400 --rates 3 --prestiges 1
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

STATION_DURACAO = 12.0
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
STATION_OVERHEAD = 1.2
CATEGORY_PRIORITY = ["fluxo", "forca", "tempo", "valor", "raio"]
RULE_NODE_PRIORITY = [
    "punho_1", "punho_2", "punho_4", "punho_5", "punho_6", "punho_terremoto",
    "maestro_1", "maestro_2", "maestro_3", "maestro_4", "maestro_5", "maestro_6",
    "maestro_orquestra", "magnata_1", "magnata_2", "magnata_3", "magnata_4",
    "magnata_5", "magnata_6", "magnata_colecionador",
]
RULE_CARD_PRIORITY = {
    "regra_turma_escola": 100,
    "regra_apito_final": 95,
    "regra_trem_expresso": 90,
    "regra_domino": 85,
    "regra_plataforma_lotada": 80,
    "regra_vip_plataforma": 78,
    "regra_combo_eterno": 76,
    "regra_mao_pesada": 74,
    "regra_gorjeta_generosa": 72,
    "regra_segunda_chance": 70,
    "regra_bilhete_premiado": 68,
    "regra_ima_passageiros": 50,
    "regra_condutor_fantasma": 92, "regra_bilhete_dourado_eterno": 88,
    "regra_plataforma_infinita": 60, "regra_relogio_quebrado": 84,
    "regra_eco_apito": 86, "regra_trem_tempo": 98,
    "regra_coracao_linha": 99, "regra_estacao_lendaria": 97,
    "regra_pacto_maquinista": 96,
    "capacidade_corredor_pe": 82, "capacidade_classe_executiva": 81,
    "capacidade_trem_infinito": 95,
}
CAPACITY_STACK_CAPS = {"capacidade_banco_extra": 3, "capacidade_vagao_reserva": 2}
PERCENT_CATEGORY_PRIORITY = {"capacidade": 6, "forca": 5, "tempo": 4, "spawn": 3, "valor": 2, "raio": 1, "xp": 0}
CARD_RARITIES = ["normal", "rara", "epica", "lendaria", "mitica"]
CARD_POWER = {"normal": 30.0, "rara": 55.0, "epica": 85.0, "lendaria": 120.0, "mitica": 170.0}
EPIC_STACK_FACTORS = [1.0, 0.7, 0.5, 0.3]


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


def clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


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
    ramo: str = ""
    exclusivo_grupo: str = ""
    payback_estacoes: float = 0.0


@dataclass(frozen=True)
class Passive:
    id: str
    nome: str
    categoria: str
    tipo: str
    raridade: str
    peso: float
    efeito_valor: float


@dataclass(frozen=True)
class Balance:
    ticket_value_base: int
    xp_per_ticket: float
    xp_base_per_level: float
    xp_level_exponent: float
    spawn_interval_min: float
    station_duration_min: float
    hp_scale: float
    escala_hp: float
    escala_recompensa: float
    tier_mix: tuple[float, ...]
    tier_starting_share: float
    tier_ramp_stations: int
    tier_unlock_stations: tuple[int, ...]
    boss_hp_multiplier: float
    boss_ticket_multiplier: float
    dano_base: float
    chance_critico: float
    multiplicador_critico: float
    combo_bonus_por_stack: float
    combo_max_stacks: int
    overkill_splash_ratio: float
    conductor_level_cap: int
    conductor_xp_base: float
    conductor_xp_exponent: float
    conductor_catchup_bonus: float
    prestige_level_cap_increment: int
    line_costs: tuple[int, ...]
    meta_upgrade_costs: tuple[int, ...]
    conductor_discount_per_level: float
    conductor_discount_cap: float
    meta_discount_per_level: float
    conductor_discount_total_cap: float
    rule_node_base_cost: int
    rule_node_cost_growth: float
    base_seats: int
    seats_per_wagon: int
    wagon_costs: tuple[int, ...]
    wagon_required_levels: tuple[int, ...]
    station_duration_scale: float
    auto_conductor_interval: float
    golden_interval: float
    golden_ticket_multiplier: float
    shiny_chance: float
    shiny_ticket_multiplier: float
    album_milestones: tuple[int, ...]
    album_milestone_bonus: float
    album_unlock_level: int
    offline_cap_hours: float
    offline_base_tickets_per_hour: float
    offline_active_fraction: float
    offline_tier_bonus: float
    contract_reward_cap_ratio: float = 0.25
    offline_active_income_fraction: float = 0.3
    infinite_base_cost: int = 100
    infinite_cost_growth: float = 1.25
    infinite_effect: float = 0.03
    card_rarity_weights: tuple[float, ...] = (62.0, 24.0, 9.0, 3.5, 0.25)
    card_pity_epic_slots: int = 30
    card_pity_legendary_slots: int = 120
    card_pity_mythic_soft_slots: int = 400
    card_pity_mythic_hard_slots: int = 800
    card_mythic_unlock_level: int = 10
    card_mythic_cooldown_stations: int = 5
    max_active_passengers: int = 16


@dataclass
class GameData:
    balance: Balance
    passengers: list[PassengerType]
    skills: list[Skill]
    passives: list[Passive]


def load_game_data() -> GameData:
    raw_balance = parse_tres(os.path.join(RESOURCES_DIR, "balance.tres"))
    balance = Balance(
        ticket_value_base=as_int(raw_balance.get("ticket_value_base", "5"), 5),
        xp_per_ticket=as_float(raw_balance.get("xp_per_ticket", "10"), 10.0),
        xp_base_per_level=as_float(raw_balance.get("xp_base_per_level", "100"), 100.0),
        xp_level_exponent=as_float(raw_balance.get("xp_level_exponent", "1.0"), 1.0),
        spawn_interval_min=as_float(raw_balance.get("spawn_interval_min", "0.4"), 0.4),
        station_duration_min=as_float(raw_balance.get("station_duration_min", "3"), 3.0),
        hp_scale=as_float(raw_balance.get("hp_scale", "10"), 10.0),
        escala_hp=as_float(raw_balance.get("escala_hp_por_estacao", "0.04"), 0.04),
        escala_recompensa=as_float(raw_balance.get("escala_recompensa_por_estacao", "0.01"), 0.01),
        tier_mix=tuple(as_float_array(raw_balance.get("tier_mix", ""))),
        tier_starting_share=as_float(raw_balance.get("tier_starting_share", "0.08"), 0.08),
        tier_ramp_stations=as_int(raw_balance.get("tier_ramp_stations", "8"), 8),
        tier_unlock_stations=tuple(as_int_array(raw_balance.get("tier_unlock_stations", ""))),
        boss_hp_multiplier=as_float(raw_balance.get("boss_hp_multiplier", "20"), 20.0),
        boss_ticket_multiplier=as_float(raw_balance.get("boss_ticket_multiplier", "5"), 5.0),
        dano_base=as_float(raw_balance.get("dano_base_clique", "10"), 10.0),
        chance_critico=as_float(raw_balance.get("chance_critico", "0.05"), 0.05),
        multiplicador_critico=as_float(raw_balance.get("multiplicador_critico", "3"), 3.0),
        combo_bonus_por_stack=as_float(raw_balance.get("combo_bonus_por_stack", "0.02"), 0.02),
        combo_max_stacks=as_int(raw_balance.get("combo_max_stacks", "25"), 25),
        overkill_splash_ratio=as_float(raw_balance.get("overkill_splash_ratio", "0.5"), 0.5),
        conductor_level_cap=as_int(raw_balance.get("conductor_level_cap", "20"), 20),
        conductor_xp_base=as_float(raw_balance.get("conductor_xp_base", "25"), 25.0),
        conductor_xp_exponent=as_float(raw_balance.get("conductor_xp_exponent", "1.7"), 1.7),
        conductor_catchup_bonus=as_float(raw_balance.get("conductor_catchup_bonus", "0.5"), 0.5),
        prestige_level_cap_increment=as_int(raw_balance.get("prestige_level_cap_increment", "5"), 5),
        line_costs=tuple(as_int_array(raw_balance.get("line_costs", ""))),
        meta_upgrade_costs=tuple(as_int_array(raw_balance.get("meta_upgrade_costs", ""))),
        conductor_discount_per_level=as_float(raw_balance.get("conductor_discount_per_level", "0.01"), 0.01),
        conductor_discount_cap=as_float(raw_balance.get("conductor_discount_cap", "0.2"), 0.2),
        meta_discount_per_level=as_float(raw_balance.get("meta_discount_per_level", "0.02"), 0.02),
        conductor_discount_total_cap=as_float(raw_balance.get("conductor_discount_total_cap", "0.3"), 0.3),
        rule_node_base_cost=as_int(raw_balance.get("rule_node_base_cost", "300"), 300),
        rule_node_cost_growth=as_float(raw_balance.get("rule_node_cost_growth", "1.35"), 1.35),
        base_seats=as_int(raw_balance.get("base_seats", "30"), 30),
        seats_per_wagon=as_int(raw_balance.get("seats_per_wagon", "10"), 10),
        wagon_costs=tuple(as_int_array(raw_balance.get("wagon_costs", ""))) or (400, 900, 1800, 3200, 5500, 9000, 14000, 21000, 31000, 45000),
        wagon_required_levels=tuple(as_int_array(raw_balance.get("wagon_required_levels", ""))) or (2, 5, 8, 11, 14, 17, 21, 23, 25, 27),
        station_duration_scale=as_float(raw_balance.get("station_duration_scale", "0.67"), 0.67),
        auto_conductor_interval=as_float(raw_balance.get("auto_conductor_interval", "1"), 1.0),
        golden_interval=as_float(raw_balance.get("golden_interval", "5"), 5.0),
        golden_ticket_multiplier=as_float(raw_balance.get("golden_ticket_multiplier", "10"), 10.0),
        shiny_chance=as_float(raw_balance.get("shiny_chance", "0.005"), 0.005),
        shiny_ticket_multiplier=as_float(raw_balance.get("shiny_ticket_multiplier", "5"), 5.0),
        album_milestones=tuple(as_int_array(raw_balance.get("album_milestones", ""))),
        album_milestone_bonus=as_float(raw_balance.get("album_milestone_bonus", "0.01"), 0.01),
        album_unlock_level=as_int(raw_balance.get("album_unlock_level", "8"), 8),
        offline_cap_hours=as_float(raw_balance.get("offline_cap_hours", "8"), 8.0),
        offline_base_tickets_per_hour=as_float(raw_balance.get("offline_base_tickets_per_hour", "120"), 120.0),
        offline_active_fraction=as_float(raw_balance.get("offline_active_fraction", "0.25"), 0.25),
        offline_tier_bonus=as_float(raw_balance.get("offline_tier_bonus", "0.25"), 0.25),
        contract_reward_cap_ratio=as_float(raw_balance.get("contract_reward_cap_ratio", "0.25"), 0.25),
        offline_active_income_fraction=as_float(raw_balance.get("offline_active_income_fraction", "0.3"), 0.3),
        infinite_base_cost=as_int(raw_balance.get("infinite_base_cost", "100"), 100),
        infinite_cost_growth=as_float(raw_balance.get("infinite_cost_growth", "1.35"), 1.35),
        infinite_effect=as_float(raw_balance.get("infinite_effect", "0.02"), 0.02),
        card_rarity_weights=tuple(as_float_array(raw_balance.get("card_rarity_weights", ""))) or (62.0, 24.0, 9.0, 3.5, 0.25),
        card_pity_epic_slots=as_int(raw_balance.get("card_pity_epic_slots", "30"), 30),
        card_pity_legendary_slots=as_int(raw_balance.get("card_pity_legendary_slots", "120"), 120),
        card_pity_mythic_soft_slots=as_int(raw_balance.get("card_pity_mythic_soft_slots", "400"), 400),
        card_pity_mythic_hard_slots=as_int(raw_balance.get("card_pity_mythic_hard_slots", "800"), 800),
        card_mythic_unlock_level=as_int(raw_balance.get("card_mythic_unlock_level", "10"), 10),
        card_mythic_cooldown_stations=as_int(raw_balance.get("card_mythic_cooldown_stations", "5"), 5),
        max_active_passengers=as_int(raw_balance.get("max_active_passengers", "16"), 16),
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
            ramo=as_str(raw.get("ramo", "")),
            exclusivo_grupo=as_str(raw.get("exclusivo_grupo", "")),
            payback_estacoes=as_float(raw.get("payback_estacoes", "0"), 0.0),
        ))
    passives: list[Passive] = []
    passives_dir = os.path.join(RESOURCES_DIR, "passives")
    for file_name in sorted(os.listdir(passives_dir)):
        if not file_name.endswith(".tres"):
            continue
        raw = parse_tres(os.path.join(passives_dir, file_name))
        passives.append(Passive(
            id=as_str(raw.get("id", file_name[:-5])),
            nome=as_str(raw.get("nome", "")),
            categoria=as_str(raw.get("categoria", "")),
            tipo=as_str(raw.get("tipo", "percentual")),
            raridade=as_str(raw.get("raridade", "comum")),
            peso=as_float(raw.get("peso", "1"), 1.0),
            efeito_valor=as_float(raw.get("efeito_valor", "0"), 0.0),
        ))
    return GameData(balance=balance, passengers=passengers, skills=skills, passives=passives)


@dataclass
class StationResult:
    station: int
    cycle: int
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
    coin_skills: int
    rule_skills: int
    line_station: int = 1
    conductor_level: int = 1
    tiers_unlocked: int = 1
    boss_station: bool = False
    boss_won: bool = True
    tier_unlocked_now: int = 0
    purchases: list[str] = field(default_factory=list)
    seats_used: int = 0
    seat_capacity: int = 30
    train_full: bool = False
    level_ups: int = 0
    available_before_buy: int = 0
    elapsed_cycle: float = 0.0
    elapsed_total: float = 0.0


class Bot:
    def __init__(self, data: GameData, rng: random.Random):
        self.data = data
        self.rng = rng
        self.coins = 0
        self.tickets = 0
        self.level = 1
        self.xp = 0
        self.unlocked: set[str] = set()
        self.skills_by_id = {s.id: s for s in data.skills}
        self.passives_by_id = {p.id: p for p in data.passives}
        self.conductor_level = 1
        self.conductor_xp = 0
        self.special_points = 0
        self.prestige_count = 0
        self.seals = 0
        self.meta_upgrades: dict[str, int] = {"renda": 0, "pontos": 0, "condutor": 0, "offline": 0}
        self.line_station = 1
        self.best_station = 1
        self.stations_completed = 0
        self.unlocked_tiers = [1]
        self.tier_unlock_stations: dict[int, int] = {}
        self.bosses_defeated: set[int] = set()
        self.force_mult = 1.0
        self.bonus_raio = 0.0
        self.bonus_tempo = 0.0
        self.bonus_valor = 0.0
        self.valor_multiplier = 1.0
        self.bonus_spawn = 0.0
        self.bonus_inicio = 0
        self.bonus_xp = 0.0
        self.infinite_levels: dict[str, int] = {c: 0 for c in CATEGORY_PRIORITY}
        self.recent_station_income: list[int] = []
        self.respec_free_used = False
        self.album_counts: dict[str, int] = {}
        self.contracts: list[dict[str, Any]] = []
        self.contract_seq = 0
        self.daily_date = ""
        self.daily_rerolled = False
        self.active_passives: dict[str, int] = {}
        self.card_pity = {"epica": 0, "lendaria": 0, "mitica": 0}
        self.mythic_cooldown_stations = 0
        self.card_choices_this_station = 0
        self.mythic_offered_this_station = False
        self.card_offer_counts: dict[str, int] = {r: 0 for r in CARD_RARITIES}
        self.card_chosen_power: list[float] = []
        self._next_premiado_threshold = 20
        self._premiado_step = 20
        self.total_elapsed = 0.0
        self.cycle_elapsed = 0.0

    # --- Progressão / bônus ---
    def has_node(self, node_id: str) -> bool:
        return node_id in self.unlocked

    def has_card(self, card_id: str) -> bool:
        return card_id in self.active_passives

    def indicator_rank(self, category: str) -> int:
        return sum(1 for r in range(1, 16) if f"{category}_{r}" in self.unlocked)

    def conductor_discount(self) -> float:
        b = self.data.balance
        discount = min(b.conductor_discount_cap,
                       max(0, self.conductor_level - 1) * b.conductor_discount_per_level)
        discount += self.meta_level("pontos") * b.meta_discount_per_level
        return min(b.conductor_discount_total_cap, discount)

    def rule_nodes_owned(self) -> int:
        return sum(1 for sid in self.unlocked
                   if self.skills_by_id.get(sid) and self.skills_by_id[sid].tipo == "regra")

    def skill_cost(self, skill: Skill) -> int:
        b = self.data.balance
        if skill.tipo == "regra":
            raw = b.rule_node_base_cost * (b.rule_node_cost_growth ** self.rule_nodes_owned()) + skill.custo
            return max(1, round(raw * (1.0 - self.conductor_discount())))
        if skill.tipo == "indicador":
            return max(1, round(skill.custo * (1.0 - self.conductor_discount())))
        return skill.custo

    def wagon_count(self) -> int:
        return sum(1 for sid in self.unlocked
                   if self.skills_by_id.get(sid) and self.skills_by_id[sid].tipo == "vagao")

    def base_seat_capacity(self) -> int:
        b = self.data.balance
        return b.base_seats + b.seats_per_wagon * self.wagon_count()

    def has_unlimited_seats(self) -> bool:
        return self.has_card("capacidade_trem_infinito")

    def seat_capacity(self) -> int:
        if self.has_unlimited_seats():
            return -1
        capacity = self.base_seat_capacity()
        capacity += 5 * min(3, int(self.active_passives.get("capacidade_banco_extra", 0)))
        capacity += 10 * min(2, int(self.active_passives.get("capacidade_vagao_reserva", 0)))
        longo_stacks = int(self.active_passives.get("capacidade_trem_longo", 0))
        if longo_stacks:
            factor = sum(EPIC_STACK_FACTORS[min(i, 3)] for i in range(longo_stacks))
            capacity += int(20.0 * factor)
        if self.has_card("capacidade_corredor_pe"):
            capacity = int(capacity * 1.5)
        if self.has_card("capacidade_classe_executiva"):
            capacity -= 10
        return max(5, capacity)

    def capacity_ticket_multiplier(self) -> float:
        mult = 1.0
        if self.has_card("capacidade_corredor_pe"):
            mult *= 0.85
        if self.has_card("capacidade_classe_executiva"):
            mult *= 2.0
        return mult

    def recompute_bonuses(self) -> None:
        self.force_mult = 1.0
        self.bonus_raio = 0.0
        self.bonus_tempo = 0.0
        self.bonus_valor = 0.0
        self.valor_multiplier = 1.0
        self.bonus_spawn = 0.0
        self.bonus_inicio = 0
        self.bonus_xp = 0.0
        for sid in sorted(self.unlocked):
            skill = self.skills_by_id.get(sid)
            if skill is None:
                continue
            if skill.tipo == "indicador":
                if skill.categoria == "forca":
                    self.force_mult *= (1.0 + skill.efeito_valor)
                elif skill.categoria == "raio":
                    self.bonus_raio += float(round(skill.efeito_valor))
                elif skill.categoria == "tempo":
                    self.bonus_tempo += skill.efeito_valor
                elif skill.categoria == "valor":
                    self.valor_multiplier *= (1.0 + skill.efeito_valor)
                elif skill.categoria == "fluxo":
                    self.bonus_spawn += skill.efeito_valor
                    if skill.rank <= 10:
                        self.bonus_inicio += 1
            elif skill.tipo == "regra":
                if sid in ("maestro_1", "maestro_4"):
                    self.bonus_raio += 20.0
                elif sid == "maestro_2":
                    self.bonus_spawn += 0.15
                elif sid == "maestro_encore":
                    self.bonus_spawn += 0.10
                elif sid == "magnata_1":
                    self.valor_multiplier *= 1.10
                elif sid == "magnata_4":
                    self.valor_multiplier *= 1.20
                elif sid == "magnata_2":
                    self.bonus_xp += 0.25
        self.bonus_raio += 3 * self.infinite_levels.get("raio", 0)
        self.bonus_tempo += 0.25 * self.infinite_levels.get("tempo", 0)
        self.valor_multiplier *= (1.0 + self.data.balance.infinite_effect) ** self.infinite_levels.get("valor", 0)
        self.bonus_spawn += 0.02 * self.infinite_levels.get("fluxo", 0)
        self.force_mult = max(1.0, self.force_mult)
        self.bonus_raio = max(0.0, self.bonus_raio)
        self.bonus_tempo = max(0.0, self.bonus_tempo)
        self.valor_multiplier = max(1.0, self.valor_multiplier)
        self.bonus_valor = self.valor_multiplier - 1.0
        self.bonus_spawn = max(0.0, self.bonus_spawn)
        self.bonus_inicio = max(0, self.bonus_inicio)
        self.bonus_xp = max(0.0, self.bonus_xp)

    def passive_bonus(self, category: str) -> float:
        if category == "capacidade":
            return 0.0
        total = 0.0
        for pid, stacks in self.active_passives.items():
            passive = self.passives_by_id.get(pid)
            if passive is not None and passive.categoria == category:
                if passive.raridade == "epica" and passive.tipo == "percentual":
                    factor = sum(EPIC_STACK_FACTORS[min(i, 3)] for i in range(stacks))
                else:
                    factor = float(stacks)
                total += passive.efeito_valor * factor
        return max(0.0, total)

    def ticket_value(self) -> float:
        raw = self.data.balance.ticket_value_base * self.valor_multiplier * (1.0 + self.passive_bonus("valor"))
        return max(1.0, raw)

    def recent_avg_income(self) -> float:
        return sum(self.recent_station_income) / len(self.recent_station_income) if self.recent_station_income else 0.0

    def special_reward_for(self, base_tickets: int, multiplier: float) -> int:
        reward = float(base_tickets) * self.income_multiplier() * multiplier
        if self.has_card("regra_pacto_maquinista"):
            reward *= 2.0
        reward *= self.capacity_ticket_multiplier()
        return max(1, round(reward))

    def meta_level(self, key: str) -> int:
        return int(self.meta_upgrades.get(key, 0))

    def conductor_cap(self) -> int:
        return self.data.balance.conductor_level_cap + self.prestige_count * self.data.balance.prestige_level_cap_increment

    def conductor_xp_required(self, lvl: int | None = None) -> int:
        level = self.conductor_level if lvl is None else lvl
        b = self.data.balance
        raw = b.conductor_xp_base * ((level + 1) ** b.conductor_xp_exponent - level ** b.conductor_xp_exponent)
        return max(1, round(raw))

    def add_conductor_xp(self, amount: int) -> None:
        if amount <= 0:
            return
        cap = self.conductor_cap()
        if self.conductor_level >= cap:
            self.conductor_xp = 0
            return
        self.conductor_xp += amount
        while self.conductor_level < cap and self.conductor_xp >= self.conductor_xp_required():
            self.conductor_xp -= self.conductor_xp_required()
            self.conductor_level += 1
        if self.conductor_level >= cap:
            self.conductor_xp = 0
        self.refresh_contracts_if_needed()

    def can_use_album(self) -> bool:
        return self.conductor_level >= self.data.balance.album_unlock_level

    def get_shiny_chance(self) -> float:
        if not self.can_use_album():
            return 0.0
        chance = self.data.balance.shiny_chance
        if self.has_node("magnata_colecionador"):
            chance *= 5.0
        return clamp(chance, 0.0, 1.0)

    def album_income_multiplier(self) -> float:
        milestones = 0
        for p in self.data.passengers:
            count = self.album_counts.get(p.nome, 0)
            for milestone in self.data.balance.album_milestones:
                if count >= milestone:
                    milestones += 1
        mult = 1.0 + milestones * self.data.balance.album_milestone_bonus
        if self.has_node("magnata_colecionador") and all(self.album_counts.get(p.nome, 0) > 0 for p in self.data.passengers):
            mult *= 1.5
        return mult

    def income_multiplier(self) -> float:
        mult = (1.0 + 0.05 * self.meta_level("renda")) * self.album_income_multiplier()
        if self.has_node("magnata_juros"):
            mult *= 1.10
        return mult

    def get_hp_multiplier(self) -> float:
        mult = (1.0 + self.data.balance.escala_hp) ** max(0, self.stations_completed)
        if self.has_card("regra_plataforma_lotada"):
            mult *= 1.30
        if self.has_card("regra_turma_escola"):
            mult *= 0.60
        if self.has_card("regra_estacao_lendaria"):
            mult *= 2.0
        return mult

    def hp_for(self, cliques_base: int) -> float:
        return float(cliques_base) * self.data.balance.hp_scale * self.get_hp_multiplier()

    def reward_for(self, base_tickets: int) -> int:
        reward = float(base_tickets) * ((1.0 + self.data.balance.escala_recompensa) ** max(0, self.stations_completed)) * self.income_multiplier()
        if self.has_card("regra_trem_expresso"):
            reward *= 2.0
        if self.has_card("regra_pacto_maquinista"):
            reward *= 2.0
        if self.has_card("regra_relogio_quebrado"):
            reward *= 0.70
        reward *= self.capacity_ticket_multiplier()
        return max(1, round(reward))

    def get_click_power(self) -> float:
        mult = self.force_mult * (1.0 + self.passive_bonus("forca"))
        if self.has_node("punho_1"):
            mult *= 1.25
        if self.has_node("punho_4"):
            mult *= 1.25
        if self.infinite_levels.get("forca", 0) > 0:
            mult *= (1.0 + self.data.balance.infinite_effect) ** self.infinite_levels["forca"]
        return max(0.01, mult)

    def get_click_damage(self) -> float:
        return self.data.balance.dano_base * self.get_click_power()

    def get_crit_chance(self) -> float:
        chance = self.data.balance.chance_critico
        if self.has_node("punho_2"):
            chance += 0.10
        if self.has_node("punho_furia_final"):
            chance += 0.10
        return clamp(chance, 0.0, 1.0)

    def get_crit_multiplier(self) -> float:
        mult = 4.0 if self.has_node("punho_6") else self.data.balance.multiplicador_critico
        if self.has_node("punho_furia_final"):
            mult += 1.0
        return mult

    def get_crit_ticket_bonus(self) -> int:
        return 1 if self.has_node("punho_6") else 0

    def get_combo_bonus_per_stack(self) -> float:
        base = self.data.balance.combo_bonus_por_stack
        if self.has_node("maestro_3"):
            base += 0.02
        return base

    def get_combo_max_stacks(self) -> int:
        base = self.data.balance.combo_max_stacks
        if self.has_node("maestro_3"):
            base += 25
        return base

    def get_auto_conductor_count(self) -> int:
        count = 3 if self.has_node("maestro_orquestra") else (1 if self.has_node("maestro_5") else 0)
        if self.has_node("maestro_metronomo"):
            count += 1
        return count

    def get_overkill_splash_ratio(self) -> float:
        if self.has_node("punho_abalo"):
            return 1.25
        if self.has_node("punho_5") or self.has_card("regra_mao_pesada"):
            return 1.0
        return self.data.balance.overkill_splash_ratio

    def get_knockback_multiplier(self) -> float:
        mult = 1.0
        if self.has_node("punho_3"):
            mult *= 2.0
        if self.has_card("regra_mao_pesada"):
            mult *= 3.0
        return mult

    def xp_needed(self) -> int:
        b = self.data.balance
        return max(1, round(b.xp_base_per_level * (self.level ** b.xp_level_exponent)))

    def add_xp(self, amount: int) -> int:
        gained = 0
        self.xp += amount
        while self.xp >= self.xp_needed():
            need = self.xp_needed()
            self.xp -= need
            self.level += 1
            gained = self.level
        return gained

    # --- Tiers / mix / rampa / prestígio ---
    def prestiged(self) -> bool:
        return self.prestige_count > 0

    def effective_tier_stage(self) -> int:
        if self.prestiged():
            stage = 1
            for threshold in self.data.balance.tier_unlock_stations:
                if self.stations_completed >= math.ceil(threshold / 2.0):
                    stage += 1
            return max(1, min(5, stage))
        return max(1, min(5, max(self.unlocked_tiers) if self.unlocked_tiers else 1))

    def tier_spawn_weights(self) -> list[float]:
        shares = [0.0] * 5
        stage = self.effective_tier_stage()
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
                if self.prestiged():
                    ramp_len = max(1, self.data.balance.tier_ramp_stations // 2)
                    threshold = self.data.balance.tier_unlock_stations[min(tier - 2, len(self.data.balance.tier_unlock_stations) - 1)]
                    since = self.stations_completed - math.ceil(threshold / 2.0)
                else:
                    since = self.stations_completed - self.tier_unlock_stations.get(tier, 0)
                if since < ramp_len:
                    ramp_share = min(target, self.data.balance.tier_starting_share + (target - self.data.balance.tier_starting_share) * max(0, since) / ramp_len)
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
        if self.has_card("regra_estacao_lendaria"):
            top = max(self.unlocked_tiers) if self.unlocked_tiers else 1
            candidates = [p for p in self.data.passengers if p.tier == top and p.spawn_weight > 0]
            if candidates:
                return self.rng.choice(candidates)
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

    # --- Contratos ---
    def can_use_contracts(self) -> bool:
        return self.conductor_level >= 4 or self.has_node("magnata_3")

    def max_contracts(self) -> int:
        return 4 if self.has_node("magnata_3") else 3

    def _has_daily(self) -> bool:
        return any(c.get("diario", False) for c in self.contracts)

    def _new_contract(self, daily: bool = False) -> dict[str, Any]:
        templates = [
            ("board_tier", 4, 2), ("board_total", 15, 0), ("board_total", 30, 0),
            ("tickets", 30, 0), ("tickets", 70, 0), ("stations", 1, 0), ("stations", 2, 0),
            ("combo", 8, 0), ("combo", 15, 0), ("boss", 1, 0), ("spend", 50, 0),
            ("spend", 150, 0), ("clicks", 40, 0),
            ("board_tier", 6, 3), ("board_tier", 9, 4),
        ]
        tipo, base, inc = templates[self.rng.randrange(len(templates))]
        tier = 0
        target = base
        if tipo == "board_tier":
            choices = list(self.unlocked_tiers) if self.unlocked_tiers else [1]
            tier = choices[self.rng.randrange(len(choices))]
            target = base + inc * tier
        step = max(1, self.line_station)
        coins = max(20, 30 + step * 5)
        seals = 1 if self.has_node("magnata_6") else 0
        xp = max(3, 5 + step // 2)
        if daily:
            coins *= 2
            seals += 1
            xp *= 2
        avg_income = self.recent_avg_income()
        if avg_income > 0:
            coins = min(coins, max(10, round(avg_income * self.data.balance.contract_reward_cap_ratio)))
        self.contract_seq += 1
        return {
            "id": f"{tipo}_{self.contract_seq}", "tipo": tipo, "alvo": target, "progresso": 0,
            "recompensa_moedas": coins, "recompensa_selos": seals, "recompensa_xp": xp,
            "diario": daily, "tier": tier,
        }

    def refresh_contracts_if_needed(self) -> None:
        if not self.can_use_contracts():
            if self.contracts:
                self.contracts.clear()
            return
        while len(self.contracts) < self.max_contracts():
            daily = not self._has_daily()
            self.contracts.append(self._new_contract(daily))

    def notify_contract_event(self, event_type: str, data: Any = 1) -> None:
        if not self.can_use_contracts():
            return
        if not self.contracts:
            self.refresh_contracts_if_needed()
        if not self.contracts:
            return
        for i in range(len(self.contracts)):
            contract = self.contracts[i]
            tipo = str(contract.get("tipo", ""))
            target = int(contract.get("alvo", 1))
            progress = int(contract.get("progresso", 0))
            add = 0
            if tipo == "board_tier":
                if event_type == "board" and int(data.get("tier", 0) if isinstance(data, dict) else 0) == int(contract.get("tier", 0)):
                    add = 1
            elif tipo == "board_total":
                if event_type == "board":
                    add = 1
            elif tipo == "tickets":
                if event_type == "tickets":
                    add = int(data)
            elif tipo == "stations":
                if event_type == "stations":
                    add = int(data)
            elif tipo == "combo":
                if event_type == "combo" and int(data) >= target and progress < target:
                    add = target - progress
            elif tipo == "boss":
                if event_type == "boss":
                    add = int(data)
            elif tipo == "spend":
                if event_type == "spend":
                    add = int(data)
            elif tipo == "clicks":
                if event_type == "hit":
                    add = int(data)
            if add <= 0:
                continue
            progress = min(target, progress + add)
            contract["progresso"] = progress
            if progress >= target:
                self.coins += int(contract.get("recompensa_moedas", 0))
                seal_reward = int(contract.get("recompensa_selos", 0))
                if seal_reward:
                    self.seals += seal_reward
                xp_reward = int(contract.get("recompensa_xp", 0))
                self.contracts[i] = self._new_contract(bool(contract.get("diario", False)))
                if xp_reward:
                    self.add_conductor_xp(xp_reward)

    # --- Compra de habilidades, regras, meta e prestígio ---
    def available_abilities(self) -> list[Skill]:
        """Nós com gate/pré-requisito ok (moeda conferida na compra/métrica)."""
        result: list[Skill] = []
        for skill in self.data.skills:
            if skill.id in self.unlocked:
                continue
            if not all(req in self.unlocked for req in skill.pre_requisito):
                continue
            if skill.tipo == "linha":
                threshold = 0
                if 2 <= skill.tier_desbloqueado <= 5 and skill.tier_desbloqueado - 2 < len(self.data.balance.tier_unlock_stations):
                    threshold = self.data.balance.tier_unlock_stations[skill.tier_desbloqueado - 2]
                if threshold and threshold not in self.bosses_defeated:
                    continue
            if (skill.tipo == "vagao" or skill.nivel_requisito > 1) and self.conductor_level < skill.nivel_requisito:
                continue
            if skill.tipo == "indicador" and skill.rank > 1 and f"{skill.categoria}_{skill.rank - 1}" not in self.unlocked:
                continue
            if skill.exclusivo_grupo and any(
                    self.skills_by_id.get(sid) and self.skills_by_id[sid].exclusivo_grupo == skill.exclusivo_grupo
                    for sid in self.unlocked):
                continue
            result.append(skill)
        return result

    def affordable_abilities(self) -> list[Skill]:
        return [sk for sk in self.available_abilities() if self.skill_cost(sk) <= self.coins]

    def _rule_rank(self, skill: Skill) -> tuple[int, str]:
        if skill.id in RULE_NODE_PRIORITY:
            return (0, f"{RULE_NODE_PRIORITY.index(skill.id):03d}")
        return (1, skill.id)

    def buy_greedy(self) -> list[str]:
        """Bot guloso: compra o mais barato disponível (vagão com peso 0,5 no
        custo efetivo, pois +10 assentos vale ~+15-33% de renda quando o teto
        está binding); sink infinito absorve saldo parado acima de 3000."""
        bought: list[str] = []
        while True:
            candidates = self.affordable_abilities()
            if not candidates:
                break
            def effective(sk: Skill) -> float:
                cost = float(self.skill_cost(sk))
                if sk.tipo == "vagao":
                    cost *= 0.5
                elif sk.tipo == "regra":
                    cost *= 0.9
                elif sk.categoria == "forca":
                    cost *= 0.6
                elif sk.tipo == "linha":
                    cost *= 0.7
                return cost
            candidate = min(candidates, key=lambda sk: (effective(sk), sk.id))
            cost = self.skill_cost(candidate)
            self.coins -= cost
            self.unlocked.add(candidate.id)
            if candidate.tipo == "linha" and candidate.tier_desbloqueado >= 2:
                tier = candidate.tier_desbloqueado
                if tier not in self.unlocked_tiers:
                    self.unlocked_tiers.append(tier)
                    self.unlocked_tiers.sort()
                    self.tier_unlock_stations[tier] = self.stations_completed
                    self.refresh_contracts_if_needed()
            if candidate.id == "magnata_6":
                for contract in self.contracts:
                    contract["recompensa_selos"] = int(contract.get("recompensa_selos", 0)) + 1
            self.recompute_bonuses()
            if cost:
                self.notify_contract_event("spend", cost)
            bought.append(candidate.id)
            self.refresh_contracts_if_needed()
        while self.coins > 3000:
            costs = {c: max(1, round(self.data.balance.infinite_base_cost
                     * (self.data.balance.infinite_cost_growth ** self.infinite_levels.get(c, 0))))
                     for c in CATEGORY_PRIORITY}
            category = min(costs, key=lambda c: costs[c])
            cost = costs[category]
            if cost > self.coins * 0.25:
                break
            self.coins -= cost
            self.infinite_levels[category] = self.infinite_levels.get(category, 0) + 1
            self.recompute_bonuses()
            self.notify_contract_event("spend", cost)
            bought.append(f"{category}_infinito")
        self.buy_meta_greedy()
        return bought

    def buy_meta_greedy(self) -> None:
        costs = self.data.balance.meta_upgrade_costs
        for key in ["renda", "pontos", "offline", "condutor"]:
            level = self.meta_level(key)
            if level >= 5:
                continue
            cost = costs[min(level, len(costs) - 1)]
            if self.seals >= cost:
                self.seals -= cost
                self.meta_upgrades[key] = level + 1
                if key == "condutor":
                    self.conductor_level = min(self.conductor_cap(), self.conductor_level + 1)

    def can_prestige(self) -> bool:
        return self.best_station >= 50 or self.conductor_level >= self.conductor_cap()

    def prestige(self) -> None:
        reward = max(1, self.best_station // 10 + self.conductor_level // 2)
        self.seals += reward
        self.prestige_count += 1
        self.coins = 0
        kept = [sid for sid in self.unlocked if self.skills_by_id.get(sid) and self.skills_by_id[sid].tipo == "linha"]
        self.unlocked = set(kept)
        self.active_passives.clear()
        self.line_station = 1
        self.best_station = 1
        self.stations_completed = 0
        self.infinite_levels = {c: 0 for c in CATEGORY_PRIORITY}
        self.recent_station_income = []
        self.conductor_xp = 0
        self.respec_free_used = False
        self.special_points = 0
        self.bosses_defeated.clear()
        self.contracts.clear()
        self.recompute_bonuses()
        self.refresh_contracts_if_needed()
        self.buy_meta_greedy()

    def calculate_offline_tickets(self, elapsed_seconds: float) -> int:
        conductors = self.get_auto_conductor_count()
        if conductors <= 0:
            return 0
        cap_seconds = self.data.balance.offline_cap_hours * 3600.0
        seconds = clamp(elapsed_seconds, 0.0, cap_seconds)
        if seconds <= 0:
            return 0
        stage = self.effective_tier_stage()
        tier_mult = 1.0 + self.data.balance.offline_tier_bonus * max(0, stage - 1)
        meta_mult = 1.0 + 0.25 * self.meta_level("offline")
        if self.has_node("magnata_imperio"):
            meta_mult *= 2.0
        if self.has_node("magnata_cofre"):
            meta_mult *= 1.5
        rate = (self.data.balance.offline_base_tickets_per_hour * self.data.balance.offline_active_fraction
                * conductors * tier_mult * meta_mult)
        avg_income = self.recent_avg_income()
        if avg_income > 0 and self.ticket_value() > 0:
            station_seconds = (12.0 + self.bonus_tempo) * self.data.balance.station_duration_scale + STATION_OVERHEAD
            active_per_hour = (avg_income / self.ticket_value()) * 3600.0 / station_seconds
            rate = min(rate, active_per_hour * self.data.balance.offline_active_income_fraction)
        return max(0, math.floor(rate * seconds / 3600.0))

    # --- Passivas run-only ---
    def _pick_weighted(self, pool: list[Passive]) -> Passive | None:
        if not pool:
            return None
        total = sum(max(0.0, p.peso) for p in pool)
        if total <= 0:
            return pool[self.rng.randrange(len(pool))]
        roll = self.rng.random() * total
        for p in pool:
            roll -= max(0.0, p.peso)
            if roll <= 0:
                return p
        return pool[-1]

    def _mythic_can_roll(self, options: list[Passive]) -> bool:
        b = self.data.balance
        if self.conductor_level < b.card_mythic_unlock_level:
            return False
        if self.mythic_cooldown_stations > 0 or self.mythic_offered_this_station:
            return False
        if self.card_choices_this_station > 6:
            return False
        if any(o.raridade == "mitica" for o in options):
            return False
        return not any(self.passives_by_id[pid].raridade == "mitica" for pid in self.active_passives)

    def _roll_card_rarity(self, options: list[Passive]) -> str:
        b = self.data.balance
        if self.card_pity["mitica"] >= b.card_pity_mythic_hard_slots and self._mythic_can_roll(options):
            return "mitica"
        if self.card_pity["lendaria"] >= b.card_pity_legendary_slots - 1:
            return "lendaria"
        if self.card_pity["epica"] >= b.card_pity_epic_slots - 1:
            return "epica"
        weights = []
        for i, rarity in enumerate(CARD_RARITIES):
            weight = b.card_rarity_weights[i] if i < len(b.card_rarity_weights) else 0.0
            if rarity == "mitica":
                if not self._mythic_can_roll(options):
                    weight = 0.0
                elif self.card_pity["mitica"] >= b.card_pity_mythic_soft_slots:
                    weight += 0.25 * (int((self.card_pity["mitica"] - b.card_pity_mythic_soft_slots) / 50) + 1)
            weights.append(max(0.0, weight))
        total = sum(weights)
        if total <= 0:
            return "normal"
        roll = self.rng.random() * total
        for i, rarity in enumerate(CARD_RARITIES):
            roll -= weights[i]
            if roll <= 0:
                if rarity == "mitica" and self.conductor_level < b.card_mythic_unlock_level:
                    return "lendaria"
                return rarity
        return "normal"

    def _pick_card_of_rarity(self, rarity: str, options: list[Passive],
                             used_categories: set[str]) -> Passive | None:
        pool = [p for p in self.data.passives if p.raridade == rarity and p not in options
                and not (p.tipo == "regra" and p.id in self.active_passives)
                and not (p.tipo == "percentual" and p.categoria in used_categories)
                and not (p.id in CAPACITY_STACK_CAPS
                         and int(self.active_passives.get(p.id, 0)) >= CAPACITY_STACK_CAPS[p.id])]
        return self._pick_weighted(pool)

    def roll_passive_options(self, count: int = 3) -> list[Passive]:
        options: list[Passive] = []
        used_categories: set[str] = set()
        self.card_choices_this_station += 1
        while len(options) < count:
            rarity = self._roll_card_rarity(options)
            picked = self._pick_card_of_rarity(rarity, options, used_categories)
            idx = CARD_RARITIES.index(rarity)
            while picked is None and idx > 0:
                idx -= 1
                picked = self._pick_card_of_rarity(CARD_RARITIES[idx], options, used_categories)
            if picked is None:
                break
            options.append(picked)
            if picked.tipo == "percentual":
                used_categories.add(picked.categoria)
            self.card_offer_counts[picked.raridade] = self.card_offer_counts.get(picked.raridade, 0) + 1
            for key in self.card_pity:
                self.card_pity[key] += 1
            ridx = CARD_RARITIES.index(picked.raridade)
            if ridx >= 2:
                self.card_pity["epica"] = 0
            if ridx >= 3:
                self.card_pity["lendaria"] = 0
            if ridx >= 4:
                self.card_pity["mitica"] = 0
                self.mythic_offered_this_station = True
        return options

    def choose_passive(self) -> Passive | None:
        options = self.roll_passive_options(3)
        if not options:
            return None

        def score(p: Passive) -> float:
            base = CARD_POWER.get(p.raridade, 30.0)
            if p.tipo == "regra":
                return base + RULE_CARD_PRIORITY.get(p.id, 0) * 0.1
            return base + PERCENT_CATEGORY_PRIORITY.get(p.categoria, 0) + p.efeito_valor * 20.0

        chosen = max(options, key=score)
        self.card_chosen_power.append(CARD_POWER.get(chosen.raridade, 30.0))
        self.apply_passive(chosen)
        return chosen

    def apply_passive(self, passive: Passive) -> None:
        if passive.tipo == "regra":
            if passive.id in self.active_passives:
                return
            self.active_passives[passive.id] = 1
            if passive.raridade == "mitica":
                self.mythic_cooldown_stations = self.data.balance.card_mythic_cooldown_stations
        else:
            cap = CAPACITY_STACK_CAPS.get(passive.id, -1)
            if cap >= 0 and int(self.active_passives.get(passive.id, 0)) >= cap:
                return
            self.active_passives[passive.id] = int(self.active_passives.get(passive.id, 0)) + 1
        self.recompute_bonuses()


class StationSim:
    def __init__(self, bot: Bot, click_rate: float, iteration: int, cycle: int):
        self.bot = bot
        self.click_rate = click_rate
        self.iteration = iteration
        self.cycle = cycle
        self.rng = bot.rng
        self.balance = bot.data.balance
        self.station_number = bot.line_station
        self.is_boss = self.station_number > 0 and self.station_number % 10 == 0
        self.alive: list[dict[str, Any]] = []
        self.spawns_attempted = 0
        self.spawns_placed = 0
        self.cleared = 0
        self.tickets = 0
        self.xp_gained = 0
        self.level_ups = 0
        self.domino_running = False
        self.combo_stacks = 0
        self.total_clicks = 0
        self.conductor_timer = 0.0
        self.golden_timer = 0.0
        self.spawn_timer_left = 0.0
        self.segunda_chance_used = False
        self.boss_defeated = False
        self.elapsed = 0.0
        self.initial_duration = self.calculate_duration()
        self.total_duration = self.initial_duration
        self.time_left = self.total_duration
        self.initial_interval = self.effective_spawn_interval()
        self.bot.level = 1
        self.bot.xp = 0
        if not any(self.bot.passives_by_id[pid].raridade == "mitica" for pid in self.bot.active_passives) \
                and self.bot.mythic_cooldown_stations > 0:
            self.bot.mythic_cooldown_stations -= 1
        self.bot.active_passives.clear()
        self.bot.card_choices_this_station = 0
        self.bot.mythic_offered_this_station = False
        self.ghost_timer = 0.0
        self.eco_running = False
        self.seats_used = 0
        self.train_full = False
        self.bot._next_premiado_threshold = 20
        bot._premiado_step = 20
        self.bot._premiado_step = 20
        self.bot.recompute_bonuses()

    def calculate_duration(self) -> float:
        base = STATION_DURACAO + self.bot.bonus_tempo
        duration = base * (1.0 + self.bot.passive_bonus("tempo"))
        if self.bot.has_card("regra_trem_expresso"):
            duration *= 0.70
        if self.bot.has_card("regra_pacto_maquinista"):
            duration *= 0.50
        if self.bot.has_card("regra_relogio_quebrado") and not self.is_boss:
            return 60.0
        if not self.is_boss:
            duration *= self.balance.station_duration_scale
        return max(self.balance.station_duration_min, duration)

    def effective_spawn_interval(self, time_left: float | None = None) -> float:
        base = max(0.0, STATION_INTERVALO_SPAWN - self.bot.bonus_spawn)
        speed = 1.0 + self.bot.passive_bonus("spawn")
        interval = base / max(0.01, speed)
        if self.bot.has_card("regra_plataforma_lotada"):
            interval /= 2.0
        left = self.time_left if time_left is None else time_left
        if self.bot.has_node("maestro_hora_rush") and left <= self.total_duration * 0.30:
            interval /= 3.0
        return max(self.balance.spawn_interval_min, interval)

    def add_tickets(self, amount: int) -> None:
        if amount <= 0:
            return
        self.tickets += amount
        gained_xp = round(amount * self.balance.xp_per_ticket * (1.0 + self.bot.bonus_xp) * (1.0 + self.bot.passive_bonus("xp")))
        self.bot.add_xp(gained_xp)
        self.xp_gained += gained_xp
        self.bot.notify_contract_event("tickets", amount)
        if self.bot.has_card("regra_bilhete_premiado"):
            while self.tickets >= self.bot._next_premiado_threshold:
                self.bot._premiado_step += 20
                self.bot._next_premiado_threshold += self.bot._premiado_step
                needed = self.bot.xp_needed() - self.bot.xp
                if needed > 0:
                    self.bot.add_xp(needed)
                    self.xp_gained += needed
        self._process_level_ups()

    def _process_level_ups(self) -> None:
        while self.level_ups < self.bot.level - 1 and self.level_ups < 200:
            self.bot.choose_passive()
            self.level_ups += 1
            self._update_timers_after_passive()

    def _update_timers_after_passive(self) -> None:
        new_total = self.calculate_duration()
        if new_total > self.total_duration:
            self.time_left += new_total - self.total_duration
            self.total_duration = new_total
        new_interval = self.effective_spawn_interval(self.time_left)
        if self.spawn_timer_left > 0.0 and new_interval < self.spawn_timer_left:
            self.spawn_timer_left = new_interval

    def spawn_passenger(self, allow_group: bool = True, fixed_data: PassengerType | None = None,
                        is_golden: bool = False, is_boss: bool = False) -> bool:
        if allow_group and self.bot.has_card("regra_turma_escola") and not is_boss and not is_golden:
            ok = True
            for _ in range(4):
                ok = self.spawn_passenger(False) and ok
            return ok
        if allow_group and not is_boss and not self.bot.has_card("regra_plataforma_infinita") \
                and len(self.alive) >= self.balance.max_active_passengers:
            return False
        self.spawns_attempted += 1
        if is_boss:
            highest = max(self.bot.unlocked_tiers) if self.bot.unlocked_tiers else 1
            tier_types = [p for p in self.bot.data.passengers if p.tier == highest]
            data = max(tier_types, key=lambda p: p.cliques_base) if tier_types else self.bot.data.passengers[0]
            pos = (0.0, 0.0)
        else:
            data = fixed_data if fixed_data is not None else self.bot.pick_passenger()
            pos = self.bot.find_spawn_position(self.alive)
            if pos is None:
                return False
        self.spawns_placed += 1
        hp_max = self.bot.hp_for(data.cliques_base)
        tickets = self.bot.reward_for(data.bilhetes)
        if is_boss:
            hp_max *= self.balance.boss_hp_multiplier
            tickets = max(1, round(tickets * self.balance.boss_ticket_multiplier))
        shiny = False
        if not is_boss and not is_golden and self.bot.has_card("regra_bilhete_dourado_eterno") \
                and self.rng.random() < 0.02:
            is_golden = True
        if not is_boss and not is_golden:
            chance = self.bot.get_shiny_chance()
            if chance > 0 and self.rng.random() < chance:
                shiny = True
                tickets = self.bot.special_reward_for(data.bilhetes, self.balance.shiny_ticket_multiplier)
        if is_golden:
            tickets = self.bot.special_reward_for(data.bilhetes, self.balance.golden_ticket_multiplier)
        passenger = {
            "pos": pos, "hp": hp_max, "hp_max": hp_max, "tickets": tickets,
            "boss": is_boss, "golden": is_golden, "shiny": shiny,
            "data": data, "tier": data.tier,
        }
        self.alive.append(passenger)
        return True

    def board_passenger(self, p: dict[str, Any]) -> None:
        if p not in self.alive:
            return
        # Sem assento (família=3 quando existir): não embarca.
        seats_needed = int(p.get("assentos", 1))
        capacity = self.bot.seat_capacity()
        if not p.get("boss") and capacity > 0 and self.seats_used + seats_needed > capacity:
            p["hp"] = max(1.0, p["hp_max"] * 0.05)
            return
        self.alive.remove(p)
        if p.get("boss"):
            self.boss_defeated = True
        else:
            self.seats_used += seats_needed
        self.cleared += 1
        if capacity > 0 and self.seats_used >= capacity and not self.is_boss:
            self.train_full = True
            self.time_left = min(self.time_left, 0.0)
        amount = int(p["tickets"])
        self.add_tickets(amount)
        self.bot.album_counts[p["data"].nome] = self.bot.album_counts.get(p["data"].nome, 0) + 1
        self.bot.notify_contract_event("board", {"tier": int(p["tier"]), "bilhetes": amount})
        if self.bot.has_node("maestro_hora_rush") and self.time_left <= self.total_duration * 0.30:
            self.add_tickets(amount)
        if self.bot.has_card("regra_domino") and not self.domino_running:
            self.domino_running = True
            domino_damage = p["hp_max"] * 0.30
            snapshot = [other for other in self.alive if other is not p and math.dist(other["pos"], p["pos"]) <= 100.0]
            for other in snapshot:
                self.plain_damage(other, domino_damage)
            self.domino_running = False
        if self.bot.has_card("regra_eco_apito") and not self.eco_running and self.rng.random() < 0.25:
            self.eco_running = True
            if self.alive:
                nearest = min(self.alive, key=lambda o: math.dist(o["pos"], p["pos"]))
                self.plain_damage(nearest, nearest["hp"] + 1.0)
            self.eco_running = False

    def plain_damage(self, p: dict[str, Any], damage: float) -> bool:
        if p not in self.alive or damage <= 0:
            return False
        p["hp"] -= damage
        if p["hp"] <= 0.0:
            self.board_passenger(p)
            return True
        return False

    def process_click(self, now: float) -> None:
        if not self.alive:
            return
        target = min(self.alive, key=lambda p: (p["hp"], -p["tickets"]))
        click_pos = target["pos"]
        if self.bot.has_card("regra_coracao_linha"):
            if self.tickets > 0:
                self.tickets -= 1
            radius = 10000.0
        else:
            radius = max(10.0, (55.0 + self.bot.bonus_raio) * (1.0 + self.bot.passive_bonus("raio")))
        combo_mult = 1.0 + self.combo_stacks * self.bot.get_combo_bonus_per_stack()
        damage = self.bot.get_click_damage() * combo_mult
        if self.bot.has_card("regra_apito_final") and self.time_left <= self.total_duration * 0.25:
            damage *= 2.0
        is_crit = self.rng.random() < self.bot.get_crit_chance()
        if is_crit:
            damage *= self.bot.get_crit_multiplier()
        splash_ratio = self.bot.get_overkill_splash_ratio()
        targets = [p for p in self.alive if math.dist(p["pos"], click_pos) <= radius]
        if not targets:
            self._empty_click()
            return
        hits = 0
        knockback_strength = (6.0 + 4.0 * math.sqrt(self.bot.get_click_power())) * self.bot.get_knockback_multiplier()
        for p in list(targets):
            if p not in self.alive or p["hp"] <= 0.0:
                continue
            hp_before = p["hp"]
            if self.bot.has_node("punho_executor") and hp_before <= p["hp_max"] * 0.30:
                applied = hp_before + 1.0
            else:
                applied = damage
            p["hp"] -= applied
            hits += 1
            if p["hp"] <= 0.0:
                bonus = 0
                if is_crit:
                    bonus += self.bot.get_crit_ticket_bonus()
                    if self.bot.has_card("regra_gorjeta_generosa"):
                        bonus += 2
                if bonus > 0:
                    self.add_tickets(bonus)
                excess = max(0.0, applied - hp_before)
                self.board_passenger(p)
                if excess > 0.0 and splash_ratio > 0.0:
                    splash = excess * splash_ratio
                    for other in list(targets):
                        if other is not p and other in self.alive and other["hp"] > 0.0:
                            self.plain_damage(other, splash)
            elif p in self.alive:
                direction = (click_pos[0] - p["pos"][0], click_pos[1] - p["pos"][1])
                dist = math.hypot(direction[0], direction[1])
                if dist > 0.01:
                    move = min(dist * 0.35, max(0.0, knockback_strength))
                    p["pos"] = (p["pos"][0] + direction[0] / dist * move, p["pos"][1] + direction[1] / dist * move)
        if hits > 0:
            self.total_clicks += 1
            if self.bot.has_node("punho_terremoto") and self.total_clicks % 10 == 0:
                wave_damage = self.bot.get_click_damage() * combo_mult
                for other in list(self.alive):
                    self.plain_damage(other, wave_damage)
            self.combo_stacks = min(self.combo_stacks + 1, self.bot.get_combo_max_stacks())
            self.bot.notify_contract_event("hit", 1)
            self.bot.notify_contract_event("combo", self.combo_stacks)
        else:
            self._empty_click()

    def _empty_click(self) -> None:
        if self.combo_stacks != 0 and not self.bot.has_card("regra_combo_eterno") and not self.bot.has_node("maestro_6"):
            self.combo_stacks = 0

    def process_conductors(self, dt: float) -> None:
        if self.bot.has_card("regra_condutor_fantasma"):
            self.ghost_timer += dt
            ghost_interval = clamp(self.total_duration * 0.20, 1.2, 3.0)
            while self.ghost_timer >= ghost_interval:
                self.ghost_timer -= ghost_interval
                if self.alive:
                    target = max(self.alive, key=lambda p: p["tickets"])
                    self.plain_damage(target, self.bot.get_click_damage())
        conductors = self.bot.get_auto_conductor_count()
        if conductors <= 0:
            return
        self.conductor_timer += dt * conductors
        interval = max(0.05, self.balance.auto_conductor_interval)
        while self.conductor_timer >= interval:
            self.conductor_timer -= interval
            if not self.alive:
                continue
            target = max(self.alive, key=lambda p: p["tickets"])
            self.plain_damage(target, self.bot.get_click_damage())

    def process_golden(self, dt: float) -> None:
        if not self.bot.has_node("magnata_5") or self.is_boss:
            return
        self.golden_timer += dt
        if self.golden_timer >= max(3.0, self.total_duration * self.balance.golden_interval / 12.0):
            self.golden_timer = 0.0
            self.spawn_passenger(is_golden=True)

    def finish(self) -> StationResult:
        bot = self.bot
        level_before = bot.level
        earned = round(self.tickets * bot.ticket_value())
        bot.recent_station_income.append(earned)
        bot.recent_station_income = bot.recent_station_income[-5:]
        boss_won = (not self.is_boss) or self.boss_defeated
        station_number = self.station_number
        bot.coins += earned
        bot.stations_completed += 1
        bot.best_station = max(bot.best_station, station_number)
        base_xp = 20 + 2 * station_number
        if self.is_boss:
            if boss_won:
                if station_number not in bot.bosses_defeated:
                    bot.bosses_defeated.add(station_number)
                bot.line_station = station_number + 1
                bot.notify_contract_event("boss", 1)
            else:
                bot.line_station = max(1, station_number - 5)
                base_xp = int(round(base_xp * 0.5))
        else:
            bot.line_station = station_number + 1
        expected = clamp(1 + bot.stations_completed // 4, 1, bot.conductor_cap())
        if bot.conductor_level < expected:
            base_xp = int(round(base_xp * (1.0 + self.balance.conductor_catchup_bonus)))
        base_xp += self.cleared // 10
        if self.train_full:
            base_xp += round((20 + 2 * station_number) * 0.25)
        bot.add_conductor_xp(base_xp)
        bot.notify_contract_event("stations", 1)
        bot.level = 1
        bot.xp = 0
        bot.active_passives.clear()
        bot._next_premiado_threshold = 20
        bot._premiado_step = 20
        bot.recompute_bonuses()
        return StationResult(
            station=self.iteration,
            cycle=self.cycle,
            earned_coins=earned,
            tickets=self.tickets,
            xp_gained=self.xp_gained,
            spawns_attempted=self.spawns_attempted,
            spawns_placed=self.spawns_placed,
            cleared=self.cleared,
            duration=self.elapsed,
            spawn_interval=self.initial_interval,
            level=level_before,
            coins_bank=bot.coins,
            unlocked_count=len(bot.unlocked),
            coin_skills=sum(1 for sid in bot.unlocked if bot.skills_by_id[sid].tipo in ("indicador", "linha", "vagao")),
            rule_skills=sum(1 for sid in bot.unlocked if bot.skills_by_id[sid].tipo == "regra"),
            seats_used=self.seats_used,
            seat_capacity=bot.seat_capacity(),
            train_full=self.train_full,
            level_ups=self.level_ups,
            line_station=station_number,
            conductor_level=bot.conductor_level,
            tiers_unlocked=len(bot.unlocked_tiers),
            boss_station=self.is_boss,
            boss_won=boss_won,
            tier_unlocked_now=0,
            elapsed_cycle=bot.cycle_elapsed,
            elapsed_total=bot.total_elapsed,
        )

    def run(self) -> StationResult:
        bot = self.bot
        if self.is_boss:
            self.spawn_passenger(is_boss=True)
        else:
            for _ in range(max(1, STATION_PASSAGEIROS_INICIAIS + bot.bonus_inicio)):
                self.spawn_passenger(allow_group=False)
            if bot.has_card("regra_vip_plataforma"):
                vip = next((p for p in bot.data.passengers if p.nome == "VIP Ultimate"), None)
                if vip is not None:
                    self.spawn_passenger(fixed_data=vip)
            self.spawn_timer_left = self.effective_spawn_interval()
        click_budget = 0.0
        step = 0
        while self.time_left > 0.0 and step < 5000:
            dt = CLICK_TICK
            now = self.elapsed
            if not self.is_boss:
                self.spawn_timer_left -= dt
                if self.spawn_timer_left <= 0.0:
                    self.spawn_passenger(allow_group=True)
                    self.spawn_timer_left = self.effective_spawn_interval(self.time_left)
            self.process_conductors(dt)
            self.process_golden(dt)
            click_budget += self.click_rate * dt
            while click_budget >= 1.0:
                click_budget -= 1.0
                if self.alive:
                    self.process_click(now)
                    if self.boss_defeated:
                        break
                else:
                    self._empty_click()
            if self.is_boss and self.boss_defeated:
                break
            self.time_left -= dt
            self.elapsed += dt
            step += 1
            if self.time_left <= 0.0:
                if bot.has_card("regra_segunda_chance") and not self.segunda_chance_used and not self.train_full:
                    self.segunda_chance_used = True
                    extra = max(2.0, self.total_duration * 0.30)
                    self.time_left = extra
                    self.total_duration += extra
                    continue
                break
        bot.cycle_elapsed += self.elapsed + STATION_OVERHEAD
        bot.total_elapsed += self.elapsed + STATION_OVERHEAD
        return self.finish()


def apply_scenario(data: GameData, scenario: str) -> GameData:
    if scenario == "atual":
        return data
    if scenario == "custos_2x":
        skills = [replace(s, custo=s.custo * 2) if s.tipo != "regra" else s for s in data.skills]
        return replace(data, skills=skills)
    if scenario == "ajuste":
        skills = []
        for s in data.skills:
            if s.tipo == "indicador":
                skills.append(replace(s, custo=max(1, int(round(s.custo * 1.5))), efeito_valor=s.efeito_valor * 1.25))
            else:
                skills.append(s)
        return replace(data, skills=skills)
    raise SystemExit(f"cenário desconhecido: {scenario}")


def run_simulation(data: GameData, click_rate: float, stations: int, seed: int, max_prestiges: int = 1) -> list[StationResult]:
    rng = random.Random(seed)
    bot = Bot(data, rng)
    results: list[StationResult] = []
    cycle = 1
    prestiges = 0
    for index in range(1, stations + 1):
        sim = StationSim(bot, click_rate, index, cycle)
        result = sim.run()
        result.available_before_buy = len(bot.affordable_abilities())
        result.purchases = bot.buy_greedy()
        result.coins_bank = bot.coins
        result.unlocked_count = len(bot.unlocked)
        result.coin_skills = sum(1 for sid in bot.unlocked if bot.skills_by_id[sid].tipo in ("indicador", "linha", "vagao"))
        result.rule_skills = sum(1 for sid in bot.unlocked if bot.skills_by_id[sid].tipo == "regra")
        result.elapsed_cycle = bot.cycle_elapsed
        result.elapsed_total = bot.total_elapsed
        result.card_offer_counts = dict(bot.card_offer_counts)
        result.card_chosen_power = list(bot.card_chosen_power)
        results.append(result)
        if prestiges < max_prestiges and bot.can_prestige():
            bot.prestige()
            prestiges += 1
            cycle += 1
            bot.cycle_elapsed = 0.0
    return results


def print_report(results: list[StationResult], click_rate: float, total_coin_skills: int, data: GameData) -> None:
    print(f"\n=== Taxa de cliques: {click_rate:.1f} cliques/s ===")
    print(f"{'Iter':>5} | {'Ciclo':>5} | {'Linha':>5} | {'Moedas':>8} | {'Bilhetes':>8} | {'Cond':>4} | {'Skills':>6} | {'Tiers':>5} | {'Duração':>7} | {'Intervalo':>9}")
    print("-" * 108)
    selected = {1, 2, 3, 5, 10, 20, 35, 50, 75, 100, 150, 200, 300, 400, 500, len(results)}
    for r in results:
        if r.station in selected:
            boss = " BOSS" if r.boss_station else ""
            if r.boss_station and not r.boss_won:
                boss += " (falhou)"
            print(f"{r.station:>5} | {r.cycle:>5} | {r.line_station:>5}{boss} | {r.earned_coins:>8} | {r.tickets:>8} | "
                  f"{r.conductor_level:>4} | {r.unlocked_count:>6} | {r.tiers_unlocked:>5} | {r.duration:>6.1f}s | {r.spawn_interval:>8.2f}s")

    def first(predicate):
        for r in results:
            if predicate(r):
                return r
        return None

    cycle1 = [r for r in results if r.cycle == 1]
    first_purchase = first(lambda r: r.unlocked_count >= 1)
    first_boss = first(lambda r: r.boss_station and r.boss_won)
    first_prestige = first(lambda r: r.cycle == 2)
    cycle2_boss = next((r for r in results if r.cycle == 2 and r.boss_station and r.boss_won), None)
    lv20 = first(lambda r: r.conductor_level >= 20)
    print(f"1ª compra:               {'estação ' + str(first_purchase.station) if first_purchase else 'não alcançada'}")
    all_lines = first(lambda r: r.tiers_unlocked >= 5)
    print(f"Todas as linhas:         {'estação ' + str(all_lines.station) if all_lines else 'não em ' + str(len(results)) + ' estações'}")
    print(f"Primeiro boss (vitória): {'estação ' + str(first_boss.station) + f' ({first_boss.elapsed_total / 60.0:.1f} min)' if first_boss else 'não alcançado'}")
    print(f"Condutor Nv. 20:         {'estação ' + str(lv20.station) + f' ({lv20.elapsed_total / 60.0:.1f} min)' if lv20 else 'não alcançado'}")
    prestige_time = (first_prestige.elapsed_total - first_prestige.elapsed_cycle) if first_prestige else 0.0
    prestige_station = (first_prestige.station - 1) if first_prestige else 0
    print(f"1º prestígio:            {'estação ' + str(prestige_station) + f' ({prestige_time / 60.0:.1f} min)' if first_prestige else 'não alcançado'}")
    if cycle2_boss and first_prestige and first_boss:
        c2_cycle_time = cycle2_boss.elapsed_cycle
        print(f"Ciclo 2 ao boss 1:       {c2_cycle_time / 60.0:.1f} min (ciclo 1: {first_boss.elapsed_total / 60.0:.1f} min, ratio {c2_cycle_time / max(1e-6, first_boss.elapsed_total):.2f})")
    elif first_prestige:
        print("Ciclo 2 ao boss 1:       não alcançado")

    if cycle1:
        cycle1_last = cycle1[-1]
        print(f"Ranks/linhas no ciclo 1: {cycle1_last.coin_skills}/{total_coin_skills} (regras: {cycle1_last.rule_skills})")
        sample = [r for r in cycle1 if r.station <= 50]
        if sample:
            incomes = [r.earned_coins / max(0.01, (r.duration + STATION_OVERHEAD) / 60.0) for r in sample]
            max_drop = 0.0
            for i in range(1, len(incomes)):
                if incomes[i - 1] > 0:
                    max_drop = max(max_drop, (incomes[i - 1] - incomes[i]) / incomes[i - 1])
            ratios = [r.cleared / r.spawns_placed for r in sample if r.spawns_placed > 0 and not r.boss_station]
            avg_ratio = sum(ratios) / len(ratios) if ratios else 0.0
            print(f"Renda/min 1–50:          maior queda = {max_drop * 100.0:.1f}%")
            print(f"Embarcados 1–50 (média): {avg_ratio * 100.0:.1f}% (faixa {min(ratios) * 100.0 if ratios else 0.0:.0f}–{max(ratios) * 100.0 if ratios else 0.0:.0f}%)")
    last = results[-1]
    offline = Bot(data, random.Random(1))
    offline.unlocked.add("maestro_5")
    offline.recompute_bonuses()
    offline_1h = offline.calculate_offline_tickets(3600.0)
    print(f"Offline 1h (1 condutor/T1): {offline_1h} bilhetes")
    print(f"Estado final: ciclo {last.cycle}, linha {last.line_station}, Condutor Nv. {last.conductor_level}, "
          f"Tiers {last.tiers_unlocked}, skills {last.unlocked_count} (moedas: {last.coin_skills}, regras: {last.rule_skills})")
    skills_by_id = {s.id: s for s in data.skills}
    cycle1_results = [r for r in results if r.cycle == 1] or results
    coin_purchases = [sum(1 for pid in r.purchases
                          if pid in skills_by_id and skills_by_id[pid].tipo in ("indicador", "linha"))
                      for r in cycle1_results]
    if coin_purchases:
        print(f"Pacing (ciclo 1): nós de moeda/estação média = {sum(coin_purchases) / len(coin_purchases):.2f} "
              f"(máx {max(coin_purchases)} numa estação, ao liberar gate)")
    bank_ratios = [r.coins_bank / r.earned_coins for r in cycle1_results if r.earned_coins > 0 and not r.boss_station]
    if bank_ratios:
        print(f"Pacing (ciclo 1): saldo/renda da estação média = {sum(bank_ratios) / len(bank_ratios):.2f}x "
              f"(máx {max(bank_ratios):.2f}x; alvo < 4x)")
    for rank in (5, 10):
        line_cost = sum(s.custo for s in data.skills if s.tipo == "indicador" and s.rank == rank)
        print(f"Pacing: linha do rank {rank} custa {line_cost} moedas")
    offers = getattr(last, "card_offer_counts", {})
    total_offers = sum(offers.values())
    if total_offers:
        dist = " · ".join(f"{r} {offers.get(r, 0) / total_offers * 100:.2f}%" for r in CARD_RARITIES)
        print(f"Cartas ofertadas ({total_offers} slots): {dist}")
    powers = getattr(last, "card_chosen_power", [])
    if powers:
        print(f"Poder médio da carta escolhida: {sum(powers) / len(powers):.1f} ({len(powers)} escolhas; alvo ~67,4)")
    # Critérios de aceite §7.4 (60 estações do ciclo 1).
    first60 = [r for r in results if r.cycle == 1][:60]
    if len(first60) >= 60:
        last60 = first60[-1]
        purchases_per = sum(len(r.purchases) for r in first60) / 60.0
        no_buy = sum(1 for r in first60 if not r.purchases)
        boss_results = [r for r in first60 if r.boss_station]
        boss_wins = sum(1 for r in boss_results if r.boss_won)
        level_ups_per = sum(r.level_ups for r in first60) / 60.0
        session_min = last60.elapsed_cycle / 60.0
        non_boss = [r for r in first60 if not r.boss_station]
        avg_cleared = sum(r.cleared for r in non_boss) / max(1, len(non_boss))
        mid = [r for r in non_boss if 20 <= r.station <= 60]
        avg_mid = sum(r.cleared for r in mid) / max(1, len(mid))
        full_pct = 100.0 * sum(1 for r in non_boss if r.train_full) / max(1, len(non_boss))
        avg_available = sum(r.available_before_buy for r in first60) / 60.0
        avg_income = sum(r.earned_coins for r in non_boss[-10:]) / max(1, len(non_boss[-10:]))
        saldo_ratio = last60.coins_bank / avg_income if avg_income > 0 else 0.0
        print(f"Pacing §7.4 (60 est.):   skills {last60.unlocked_count} (alvo 65-80) | "
              f"saldo {last60.coins_bank} = {saldo_ratio:.2f}x renda est. (alvo <3x) | "
              f"compras/est. {purchases_per:.2f} (alvo >=1,0) | sem compra {no_buy} (alvo <=10)")
        print(f"                         boss {boss_wins}/{len(boss_results)} (alvo >=5/6) | "
              f"level-ups/est. {level_ups_per:.1f} (alvo 4-9) | sessão {session_min:.1f} min (alvo 10-15)")
        print(f"                         embarques/est. média {avg_cleared:.1f}, estágio médio(20-60) {avg_mid:.1f} | "
              f"lotou {full_pct:.0f}% das estações | nós compráveis média {avg_available:.1f} | "
              f"assentos base {30 + 10 * sum(1 for r in first60 for p in r.purchases if p.startswith('vagao_'))}")
    bad_payback = []
    for s in data.skills:
        if s.tipo in ("indicador", "linha", "vagao") and s.payback_estacoes <= 0:
            bad_payback.append(s.id)
    print(f"Payback declarado:       {'OK (todos os nós com payback > 0)' if not bad_payback else 'faltando em ' + ', '.join(bad_payback[:5])}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Simulação de balanceamento do TicketRush")
    parser.add_argument("--stations", type=int, default=300)
    parser.add_argument("--rates", type=str, default="2,3,4")
    parser.add_argument("--scenario", type=str, default="atual", choices=["atual", "custos_2x", "ajuste"])
    parser.add_argument("--seed", type=int, default=1234)
    parser.add_argument("--prestiges", type=int, default=1)
    args = parser.parse_args()
    data = apply_scenario(load_game_data(), args.scenario)
    print("TicketRush — simulação de balanceamento (rebalanceamento)")
    print(f"Cenário: {args.scenario} | estações: {args.stations} | semente: {args.seed}")
    print(f"Passageiros: {len(data.passengers)} | Tiers: {len(set(p.tier for p in data.passengers))} | "
          f"Skills: {len(data.skills)} | Passivas: {len(data.passives)}")
    total_coin_skills = sum(1 for s in data.skills if s.tipo in ("indicador", "linha", "vagao"))
    for rate_text in args.rates.split(","):
        rate = float(rate_text)
        results = run_simulation(data, rate, args.stations, args.seed, args.prestiges)
        print_report(results, rate, total_coin_skills, data)


if __name__ == "__main__":
    main()
