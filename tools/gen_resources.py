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

# Curva de custo da árvore (7 tiers por categoria).
SKILL_COSTS = [20, 50, 120, 300, 750, 1800, 4500]
ROMAN = ["I", "II", "III", "IV", "V", "VI", "VII"]

# categoria: (título, efeito por nível, unidade/descrição)
SKILL_CATEGORIES = {
    "raio": ("Raio", 15.0, "Aumenta o raio de acerto ao redor do cursor em +15 px."),
    "forca": ("Força", 1.0, "Reduz em 1 o número de cliques necessário para derrubar cada passageiro (mínimo 1)."),
    "tempo": ("Tempo", 2.0, "Aumenta a duração da estação em +2 s."),
    "valor": ("Valor", 1.0, "Aumenta o valor de cada bilhete em +1 moeda."),
    "spawn": ("Spawn", 0.1, "Reduz o intervalo entre spawns em 0,10 s (mínimo 0,40 s)."),
    "inicio": ("Início", 1.0, "Começa a estação com +1 passageiro adicional."),
    "xp": ("XP", 0.1, "Aumenta o XP ganho por bilhete em +10%."),
}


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
        content = f"""[gd_resource type="Resource" script_class="PassengerData" load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/PassengerData.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/sprites/passengers/{sprite_name}.png" id="2_sprite"]

[resource]
script = ExtResource("1_script")
nome = "{nome}"
cliques_base = {cliques}
bilhetes = {bilhetes}
spawn_weight = {weight}
cor = {hex_to_godot_color(cor)}
sprite = ExtResource("2_sprite")
"""
        write_file(os.path.join(PASSENGERS_DIR, f"{file_id}.tres"), content)


def generate_skills() -> None:
    for categoria, (titulo, efeito, descricao) in SKILL_CATEGORIES.items():
        for index, custo in enumerate(SKILL_COSTS, start=1):
            skill_id = f"{categoria}_{index}"
            prereq = f'Array[String](["{categoria}_{index - 1}"])' if index > 1 else "Array[String]([])"
            content = f"""[gd_resource type="Resource" script_class="SkillData" load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/SkillData.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/icons/skill_{categoria}.svg" id="2_icon"]

[resource]
script = ExtResource("1_script")
id = "{skill_id}"
nome = "{titulo} {ROMAN[index - 1]}"
categoria = "{categoria}"
custo = {custo}
efeito_valor = {efeito}
pre_requisito = {prereq}
icone = ExtResource("2_icon")
descricao = "{descricao}"
"""
            write_file(os.path.join(SKILLS_DIR, f"{skill_id}.tres"), content)


def main() -> None:
    generate_balance()
    generate_passengers()
    generate_skills()


if __name__ == "__main__":
    main()
