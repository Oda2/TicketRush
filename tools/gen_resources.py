#!/usr/bin/env python3
"""Gera os Resources (.tres) de passageiros, habilidades e balanceamento.

Uso: python3 tools/gen_resources.py   (a partir da raiz do projeto Godot)
Editar valores aqui e reexecutar mantém os .tres consistentes entre si.
"""
from __future__ import annotations

import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PASSENGERS_DIR = os.path.join(ROOT, "resources", "passengers")
SKILLS_DIR = os.path.join(ROOT, "resources", "skills")

# ---------------------------------------------------------------------------
# Passenger balance (mirrors 01-GDD/Passenger-Types.md and assets/icons/*.svg)
# ---------------------------------------------------------------------------
PASSENGERS = [
    # file id, display name, base clicks, tickets, spawn weight, color hex
    ("comum", "Comum", 3, 1, 60.0, "#5B9BD5"),
    ("forte", "Forte", 6, 2, 28.0, "#ED7D31"),
    ("elite", "Elite", 12, 5, 10.0, "#9B59B6"),
    ("lendario", "Lendário", 24, 15, 2.0, "#F1C40F"),
    ("comum_veloz", "Comum Veloz", 2, 1, 80.0, "#A8D0E6"),
    ("comum_solteiro", "Comum Solteiro", 4, 1, 65.0, "#C5E0F4"),
    ("comum_pacifico", "Comum Pacífico", 5, 1, 55.0, "#D0E8F0"),
    ("estudante", "Estudante", 3, 1, 50.0, "#C0D8EA"),
    ("trabalhador", "Trabalhador", 6, 2, 40.0, "#9EC8F8"),
    ("viajante", "Viajante", 4, 2, 45.0, "#B8D8F0"),
    ("negociador", "Negociador", 5, 3, 30.0, "#8CB8E8"),
    ("turista", "Turista", 7, 3, 25.0, "#98C8E8"),
    ("empresario", "Empresário", 8, 4, 20.0, "#78C8E8"),
    ("celebridade", "Celebridade", 10, 5, 15.0, "#FFD580"),
    ("atleta", "Atleta", 9, 4, 18.0, "#FFE8B8"),
    ("artista", "Artista", 11, 5, 12.0, "#FFB8D0"),
    ("gancho_principal", "Gancho Principal", 15, 8, 8.0, "#FF8C8C"),
    ("vip_ultimate", "VIP Ultimate", 20, 12, 5.0, "#FFB880"),
    ("lenda_viva", "Lenda Viva", 25, 15, 3.0, "#FF9878"),
    ("high_roller", "High Roller", 30, 20, 2.0, "#FF5858"),
    ("mega_sorte", "Mega Sorte", 50, 30, 1.0, "#FFB8B8"),
    ("peregrino", "Peregrino", 3, 1, 48.0, "#A8C8E8"),
    ("empreendedor", "Empreendedor", 7, 3, 22.0, "#C8E8A8"),
    ("artista_plastico", "Artista Plástico", 9, 4, 16.0, "#FFD8B8"),
    ("digital_nomad", "Digital Nomad", 5, 2, 35.0, "#C8F0D8"),
]

# Passenger tier (1-5) mapped from the issue #3 plan (5 types per tier).
PASSENGER_TIERS = {
    # Tier 1 - Comum
    "comum_veloz": 1, "comum": 1, "estudante": 1, "peregrino": 1, "comum_solteiro": 1,
    # Tier 2 - Regular
    "viajante": 2, "comum_pacifico": 2, "digital_nomad": 2, "negociador": 2, "trabalhador": 2,
    # Tier 3 - Premium
    "forte": 3, "turista": 3, "empreendedor": 3, "empresario": 3, "atleta": 3,
    # Tier 4 - Elite
    "artista_plastico": 4, "celebridade": 4, "artista": 4, "elite": 4, "gancho_principal": 4,
    # Tier 5 - Lendário
    "vip_ultimate": 5, "lendario": 5, "lenda_viva": 5, "high_roller": 5, "mega_sorte": 5,
}

# Character sprite (assets/sprites/passengers/<name>.png) per passenger type.
PASSENGER_SPRITES = {
    "comum": "soldier_idle",
    "comum_veloz": "soldier_idle",
    "comum_solteiro": "soldier_idle",
    "comum_pacifico": "soldier_idle",
    "estudante": "soldier_idle",
    "peregrino": "soldier_idle",
    "artista_plastico": "soldier_idle",
    "viajante": "soldier_attack",
    "turista": "soldier_attack",
    "artista": "soldier_attack",
    "empreendedor": "soldier_attack",
    "digital_nomad": "soldier_attack",
    "forte": "orc_idle",
    "elite": "orc_idle",
    "trabalhador": "orc_idle",
    "negociador": "orc_idle",
    "empresario": "orc_idle",
    "celebridade": "orc_idle",
    "atleta": "orc_idle",
    "lendario": "orc_attack",
    "gancho_principal": "orc_attack",
    "vip_ultimate": "orc_attack",
    "lenda_viva": "orc_attack",
    "high_roller": "orc_attack",
    "mega_sorte": "orc_attack",
}

# --- Árvore v3: 5 indicadores x 10 ranks + 4 nós de linha + 3 ramos de regra ---
ROMAN = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
FOUNDATION_REQUIREMENTS = [0, 2, 4, 6, 9, 12, 15, 19, 23, 27]
PAYBACK_BY_RANK = [2.0, 2.5, 3.0, 3.5, 4.0, 4.5, 5.0, 5.5, 6.0, 7.0]

# categoria: (título, efeito por rank, custos por rank, descrição)
INDICATORS = {
    "forca": ("Força", 0.25,
              [12, 30, 55, 110, 220, 400, 850, 1500, 2800, 5700],
              "Aumenta o dano por clique em +25% (multiplicativo)."),
    "raio": ("Raio", 15.0,
             [31, 58, 95, 160, 270, 450, 720, 1150, 1900, 3150],
             "Aumenta o raio de acerto ao redor do cursor em +15 px."),
    "tempo": ("Tempo", 2.0,
              [24, 47, 80, 140, 235, 400, 660, 1050, 1750, 2850],
              "Aumenta a duração da estação em +2 s."),
    "valor": ("Valor", 1.0,
              [28, 55, 95, 165, 290, 500, 850, 1400, 2300, 3800],
              "Aumenta o valor de cada bilhete em +1 moeda."),
    "fluxo": ("Fluxo", 0.1,
              [10, 25, 50, 100, 200, 380, 780, 1350, 2500, 4700],
              "Reduz o intervalo entre spawns em 0,10 s e adiciona +1 passageiro inicial."),
}

# id, nome, tier, nível, fundação, custo, payback, descrição
LINE_NODES = [
    ("linha_regular", "Linha Regular", 2, 5, 6, 120, 6.5, "Desbloqueia o Tier 2 (Regular) na plataforma."),
    ("linha_premium", "Linha Premium", 3, 9, 12, 350, 6.5, "Desbloqueia o Tier 3 (Premium) na plataforma."),
    ("linha_elite", "Linha Elite", 4, 13, 19, 900, 7.0, "Desbloqueia o Tier 4 (Elite) na plataforma."),
    ("linha_lendaria", "Linha Lendária", 5, 17, 23, 3500, 7.0, "Desbloqueia o Tier 5 (Lendário) na plataforma."),
]

# id, nome, ramo, rank, nível, efeito, exclusivo_grupo, descrição, ícone
RULE_NODES = [
    ("punho_1", "Punho de Ferro I", "punho", 1, 2, 0.25, "", "Aumenta o dano por clique em +25% (multiplicativo).", "skill_forca.svg"),
    ("punho_2", "Crítico I", "punho", 2, 4, 0.10, "", "Aumenta a chance de crítico em +10%.", "skill_forca.svg"),
    ("punho_3", "Impacto", "punho", 3, 6, 2.0, "", "Knockback agrupador x2.", "skill_forca.svg"),
    ("punho_4", "Punho de Ferro II", "punho", 4, 10, 0.25, "", "Aumenta o dano por clique em +25% (multiplicativo).", "skill_forca.svg"),
    ("punho_5", "Splash", "punho", 5, 12, 1.0, "", "Overkill splash aumenta para 100% nos vizinhos.", "skill_forca.svg"),
    ("punho_6", "Crítico II", "punho", 6, 16, 4.0, "", "Crítico passa a x4 e gera +1 bilhete por abate crítico.", "skill_forca.svg"),
    ("punho_terremoto", "Terremoto", "punho", 7, 18, 1.0, "punho_capstone", "A cada 10 cliques, uma onda acerta todos os passageiros.", "skill_forca.svg"),
    ("punho_executor", "Executor", "punho", 7, 18, 1.0, "punho_capstone", "Passageiro abaixo de 30% de HP embarca instantaneamente.", "skill_forca.svg"),
    ("maestro_1", "Raio I", "maestro", 1, 2, 20.0, "", "Aumenta o raio de acerto em +20 px.", "skill_raio.svg"),
    ("maestro_2", "Cadência", "maestro", 2, 4, 0.15, "", "Reduz o intervalo de spawn em 0,15 s.", "skill_spawn.svg"),
    ("maestro_3", "Combo", "maestro", 3, 6, 0.02, "", "Combo ganha +2% extra por stack e +25 de teto.", "skill_raio.svg"),
    ("maestro_4", "Raio II", "maestro", 4, 10, 20.0, "", "Aumenta o raio de acerto em +20 px.", "skill_raio.svg"),
    ("maestro_5", "Condutor Automático", "maestro", 5, 12, 1.0, "", "1 condutor automático clica 1x/s no passageiro mais valioso.", "skill_spawn.svg"),
    ("maestro_6", "Combo Eterno", "maestro", 6, 16, 1.0, "", "Combo não zera em cliques vazios.", "skill_raio.svg"),
    ("maestro_hora_rush", "Hora do Rush", "maestro", 7, 18, 1.0, "maestro_capstone", "Últimos 5s da estação: spawn x3 e bilhetes x2.", "skill_tempo.svg"),
    ("maestro_orquestra", "Orquestra", "maestro", 7, 18, 1.0, "maestro_capstone", "3 condutores automáticos.", "skill_spawn.svg"),
    ("magnata_1", "Valor I", "magnata", 1, 2, 1.0, "", "Aumenta o valor de cada bilhete em +1 moeda.", "skill_valor.svg"),
    ("magnata_2", "XP +25%", "magnata", 2, 4, 0.25, "", "Aumenta o XP da run em +25%.", "skill_valor.svg"),
    ("magnata_3", "Contratos", "magnata", 3, 6, 1.0, "", "Adiciona +1 contrato ativo (4 no total).", "skill_valor.svg"),
    ("magnata_4", "Valor II", "magnata", 4, 10, 2.0, "", "Aumenta o valor de cada bilhete em +2 moedas.", "skill_valor.svg"),
    ("magnata_5", "Passageiro Dourado", "magnata", 5, 12, 5.0, "", "Um passageiro dourado aparece a cada 5 s (x10 bilhetes).", "skill_valor.svg"),
    ("magnata_6", "Contratos Pagam Selo", "magnata", 6, 16, 1.0, "", "Contratos concluídos também concedem +1 Selo.", "skill_valor.svg"),
    ("magnata_imperio", "Império", "magnata", 7, 18, 2.0, "magnata_capstone", "Coleta offline x2 e coleta automática.", "skill_valor.svg"),
    ("magnata_colecionador", "Colecionador", "magnata", 7, 18, 5.0, "magnata_capstone", "Shiny 5x mais provável e álbum completo dá +50% renda permanente.", "skill_valor.svg"),
]

# Cartas de regra (run-only) — 12 novas passivas de regra.
PASSIVE_RULES = [
    ("regra_domino", "Efeito Dominó", "regra", 50.0, "Ao embarcar, causa 30% do HP máximo nos passageiros vizinhos."),
    ("regra_apito_final", "Apito Final", "regra", 50.0, "Nos últimos 3s da estação, dano x2."),
    ("regra_turma_escola", "Turma da Escola", "regra", 45.0, "Spawns em grupos de 4 com HP -40%."),
    ("regra_gorjeta_generosa", "Gorjeta Generosa", "regra", 45.0, "Abates críticos pagam +2 bilhetes."),
    ("regra_trem_expresso", "Trem Expresso", "regra", 35.0, "Estação -30% tempo, bilhetes x2."),
    ("regra_plataforma_lotada", "Plataforma Lotada", "regra", 35.0, "Spawn x2, HP +30%."),
    ("regra_ima_passageiros", "Ímã de Passageiros", "regra", 40.0, "Passageiros derivam para o centro da tela."),
    ("regra_segunda_chance", "Segunda Chance", "regra", 30.0, "1x por estação: +5s quando o tempo acabaria."),
    ("regra_vip_plataforma", "VIP na Plataforma", "regra", 25.0, "Garante 1 VIP Ultimate nesta estação."),
    ("regra_combo_eterno", "Combo Eterno", "regra", 35.0, "Combo não zera em cliques vazios."),
    ("regra_mao_pesada", "Mão Pesada", "regra", 30.0, "Knockback x3 e overkill splash 100%."),
    ("regra_bilhete_premiado", "Bilhete Premiado", "regra", 30.0, "A cada 20 bilhetes, +1 nível instantâneo."),
]

# Habilidades passivas (run-only): id, nome, categoria, raridade, peso, efeito, descrição.
# Categorias raras (ex.: tempo) usam pesos menores para aparecer menos.
PASSIVES = [
    # Tempo: raro/épico/lendário (aparece pouco)
    ("tempo_ritmo_leve", "Ritmo Constante", "tempo", "raro", 18.0, 0.03, "Aumenta a duração da estação em +3%."),
    ("tempo_fluxo_estavel", "Fluxo Estável", "tempo", "raro", 14.0, 0.05, "Aumenta a duração da estação em +5%."),
    ("tempo_hora_extra", "Hora Extra", "tempo", "epico", 7.0, 0.08, "Aumenta a duração da estação em +8%."),
    ("tempo_turno_eterno", "Turno Eterno", "tempo", "lendario", 3.0, 0.12, "Aumenta a duração da estação em +12%."),
    # Raio
    ("raio_foco_leve", "Foco Leve", "raio", "comum", 100.0, 0.04, "Aumenta o raio de acerto em +4%."),
    ("raio_alcance_amplo", "Alcance Amplo", "raio", "comum", 85.0, 0.06, "Aumenta o raio de acerto em +6%."),
    ("raio_onda_expansiva", "Onda Expansiva", "raio", "incomum", 50.0, 0.10, "Aumenta o raio de acerto em +10%."),
    ("raio_dominio_total", "Domínio Total", "raio", "raro", 18.0, 0.16, "Aumenta o raio de acerto em +16%."),
    # Força (dano por clique)
    ("forca_punho_firme", "Punho Firme", "forca", "comum", 100.0, 0.15, "Aumenta o dano por clique em +15%."),
    ("forca_golpe_preciso", "Golpe Preciso", "forca", "comum", 85.0, 0.20, "Aumenta o dano por clique em +20%."),
    ("forca_impacto_brutal", "Impacto Brutal", "forca", "incomum", 50.0, 0.25, "Aumenta o dano por clique em +25%."),
    ("forca_furia", "Fúria", "forca", "raro", 16.0, 0.40, "Aumenta o dano por clique em +40%."),
    # Valor
    ("valor_moeda_extra", "Moeda Extra", "valor", "comum", 100.0, 0.10, "Aumenta o valor dos bilhetes em +10%."),
    ("valor_gorjeta", "Gorjeta", "valor", "comum", 85.0, 0.15, "Aumenta o valor dos bilhetes em +15%."),
    ("valor_mercado", "Mercado Aquecido", "valor", "incomum", 48.0, 0.25, "Aumenta o valor dos bilhetes em +25%."),
    ("valor_fortuna", "Fortuna", "valor", "raro", 14.0, 0.40, "Aumenta o valor dos bilhetes em +40%."),
    # Spawn
    ("spawn_fluxo_rapido", "Fluxo Rápido", "spawn", "comum", 100.0, 0.04, "Acelera o spawn em +4%."),
    ("spawn_onda_extra", "Onda Extra", "spawn", "comum", 85.0, 0.06, "Acelera o spawn em +6%."),
    ("spawn_cadencia", "Cadência", "spawn", "incomum", 50.0, 0.10, "Acelera o spawn em +10%."),
    ("spawn_torrente", "Torrente", "spawn", "raro", 18.0, 0.16, "Acelera o spawn em +16%."),
    # XP
    ("xp_aprendizado", "Aprendizado", "xp", "comum", 100.0, 0.05, "Aumenta o XP ganho em +5%."),
    ("xp_foco", "Foco", "xp", "comum", 85.0, 0.08, "Aumenta o XP ganho em +8%."),
    ("xp_experiencia", "Experiência", "xp", "incomum", 50.0, 0.12, "Aumenta o XP ganho em +12%."),
    ("xp_maestria", "Maestria", "xp", "raro", 18.0, 0.20, "Aumenta o XP ganho em +20%."),
]


def write_file(path: str, content: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(content)
    print("gerado:", os.path.relpath(path, ROOT))


def generate_balance() -> None:
    content = """[gd_resource type="Resource" script_class="BalanceData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/BalanceData.gd" id="1_script"]

[resource]
script = ExtResource("1_script")
ticket_value_base = 5
xp_per_ticket = 10
xp_base_per_level = 100
xp_level_exponent = 1.0
spawn_interval_min = 0.4
station_duration_min = 3.0
hp_scale = 10.0
escala_hp_por_estacao = 0.04
escala_recompensa_por_estacao = 0.05
tier_mix = Array[float]([1, 0, 0, 0, 0, 0.55, 0.45, 0, 0, 0, 0.3, 0.4, 0.3, 0, 0, 0.15, 0.25, 0.35, 0.25, 0, 0.05, 0.15, 0.3, 0.32, 0.18])
tier_starting_share = 0.08
tier_ramp_stations = 8
tier_unlock_stations = Array[int]([10, 20, 30, 40])
boss_hp_multiplier = 20.0
boss_ticket_multiplier = 5.0
dano_base_clique = 10.0
chance_critico = 0.05
multiplicador_critico = 3.0
combo_bonus_por_stack = 0.02
combo_max_stacks = 25
overkill_splash_ratio = 0.5
conductor_level_cap = 20
conductor_xp_base = 25.0
conductor_xp_exponent = 1.7
conductor_catchup_bonus = 0.5
prestige_level_cap_increment = 5
foundation_requirements = Array[int]([0, 2, 4, 6, 9, 12, 15, 19, 23, 27])
respec_refund_ratio = 0.8
line_costs = Array[int]([120, 350, 900, 3500])
line_required_levels = Array[int]([5, 9, 13, 17])
line_foundation_requirements = Array[int]([6, 12, 19, 23])
meta_upgrade_costs = Array[int]([1, 2, 3, 5])
auto_conductor_interval = 1.0
golden_interval = 5.0
golden_ticket_multiplier = 10.0
shiny_chance = 0.005
shiny_ticket_multiplier = 5.0
album_milestones = Array[int]([100, 1000])
album_milestone_bonus = 0.01
album_unlock_level = 8
offline_cap_hours = 8.0
offline_base_tickets_per_hour = 120.0
offline_active_fraction = 0.25
offline_tier_bonus = 0.25
"""
    write_file(os.path.join(ROOT, "resources", "balance.tres"), content)


def hex_to_godot_color(hex_color: str) -> str:
    value = hex_color.lstrip("#")
    r = int(value[0:2], 16) / 255.0
    g = int(value[2:4], 16) / 255.0
    b = int(value[4:6], 16) / 255.0
    return f"Color({r:.3f}, {g:.3f}, {b:.3f}, 1)"


def generate_passengers() -> None:
    for file_id, nome, cliques, bilhetes, weight, cor in PASSENGERS:
        sprite_name = PASSENGER_SPRITES.get(file_id, "soldier_idle")
        tier = PASSENGER_TIERS.get(file_id, 1)
        content = f"""[gd_resource type="Resource" script_class="PassengerData" load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/PassengerData.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/sprites/passengers/{sprite_name}.png" id="2_sprite"]

[resource]
script = ExtResource("1_script")
nome = "{nome}"
cliques_base = {cliques}
bilhetes = {bilhetes}
spawn_weight = {weight}
tier = {tier}
cor = {hex_to_godot_color(cor)}
sprite = ExtResource("2_sprite")
"""
        write_file(os.path.join(PASSENGERS_DIR, f"{file_id}.tres"), content)


def _skill_resource(content: str, skill_id: str) -> None:
    write_file(os.path.join(SKILLS_DIR, f"{skill_id}.tres"), content)


def generate_skills() -> None:
    # Remove recursos antigos para a árvore v3 ser a única fonte de verdade.
    if os.path.isdir(SKILLS_DIR):
        for old_name in os.listdir(SKILLS_DIR):
            if old_name.endswith(".tres"):
                os.remove(os.path.join(SKILLS_DIR, old_name))
    # 5 indicadores x 10 ranks.
    for categoria, (titulo, efeito, costs, descricao) in INDICATORS.items():
        for rank in range(1, 11):
            skill_id = f"{categoria}_{rank}"
            prereq = f'Array[String](["{categoria}_{rank - 1}"])' if rank > 1 else "Array[String]([])"
            content = f"""[gd_resource type="Resource" script_class="SkillData" load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/SkillData.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/icons/skill_{categoria}.svg" id="2_icon"]

[resource]
script = ExtResource("1_script")
id = "{skill_id}"
nome = "{titulo} {ROMAN[rank - 1]}"
categoria = "{categoria}"
tipo = "indicador"
rank = {rank}
nivel_requisito = {2 * rank - 1}
fundacao_requisito = {FOUNDATION_REQUIREMENTS[rank - 1]}
custo = {costs[rank - 1]}
custo_pontos = 0
ramo = ""
tier_desbloqueado = 0
payback_estacoes = {PAYBACK_BY_RANK[rank - 1]}
exclusivo_grupo = ""
efeito_valor = {efeito}
pre_requisito = {prereq}
icone = ExtResource("2_icon")
descricao = "{descricao}"
"""
            _skill_resource(content, skill_id)

    # 4 nós de linha (desbloqueio de tiers).
    for skill_id, nome, tier, nivel, fundacao, custo, payback, descricao in LINE_NODES:
        content = f"""[gd_resource type="Resource" script_class="SkillData" load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/SkillData.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/icons/skill_inicio.svg" id="2_icon"]

[resource]
script = ExtResource("1_script")
id = "{skill_id}"
nome = "{nome}"
categoria = "linha"
tipo = "linha"
rank = {tier}
nivel_requisito = {nivel}
fundacao_requisito = {fundacao}
custo = {custo}
custo_pontos = 0
ramo = ""
tier_desbloqueado = {tier}
payback_estacoes = {payback}
exclusivo_grupo = ""
efeito_valor = 0.0
pre_requisito = Array[String]([])
icone = ExtResource("2_icon")
descricao = "{descricao}"
"""
        _skill_resource(content, skill_id)

    # 24 nós de regra (3 ramos x 6 + 2 capstones exclusivos cada).
    previous_by_branch = {"punho": "", "maestro": "", "magnata": ""}
    for skill_id, nome, ramo, rank, nivel, efeito, grupo, descricao, icon in RULE_NODES:
        if rank <= 6:
            prereq_ids = [previous_by_branch[ramo]] if previous_by_branch[ramo] else []
            previous_by_branch[ramo] = skill_id
        else:
            prereq_ids = [previous_by_branch[ramo]] if previous_by_branch[ramo] else []
        prereq = "Array[String]([" + ", ".join(f'"{p}"' for p in prereq_ids) + "])"
        content = f"""[gd_resource type="Resource" script_class="SkillData" load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/SkillData.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/icons/{icon}" id="2_icon"]

[resource]
script = ExtResource("1_script")
id = "{skill_id}"
nome = "{nome}"
categoria = "regra"
tipo = "regra"
rank = {rank}
nivel_requisito = {nivel}
fundacao_requisito = 0
custo = 0
custo_pontos = 1
ramo = "{ramo}"
tier_desbloqueado = 0
payback_estacoes = 0.0
exclusivo_grupo = "{grupo}"
efeito_valor = {efeito}
pre_requisito = {prereq}
icone = ExtResource("2_icon")
descricao = "{descricao}"
"""
        _skill_resource(content, skill_id)


def generate_passives() -> None:
    passives_dir = os.path.join(ROOT, "resources", "passives")
    for passive_id, nome, categoria, raridade, peso, efeito, descricao in PASSIVES:
        content = f"""[gd_resource type="Resource" script_class="PassiveData" load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/PassiveData.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/icons/skill_{categoria}.svg" id="2_icon"]

[resource]
script = ExtResource("1_script")
id = "{passive_id}"
nome = "{nome}"
descricao = "{descricao}"
categoria = "{categoria}"
tipo = "percentual"
raridade = "{raridade}"
peso = {peso}
efeito_valor = {efeito}
icone = ExtResource("2_icon")
"""
        write_file(os.path.join(passives_dir, f"{passive_id}.tres"), content)
    for passive_id, nome, raridade, peso, descricao in PASSIVE_RULES:
        content = f"""[gd_resource type="Resource" script_class="PassiveData" load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/PassiveData.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/icons/skill_valor.svg" id="2_icon"]

[resource]
script = ExtResource("1_script")
id = "{passive_id}"
nome = "{nome}"
descricao = "{descricao}"
categoria = "regra"
tipo = "regra"
raridade = "{raridade}"
peso = {peso}
efeito_valor = 0.0
icone = ExtResource("2_icon")
"""
        write_file(os.path.join(passives_dir, f"{passive_id}.tres"), content)


def main() -> None:
    generate_balance()
    generate_passengers()
    generate_skills()
    generate_passives()


if __name__ == "__main__":
    main()
