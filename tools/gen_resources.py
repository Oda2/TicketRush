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
    ("elite", "Elite", 12, 4, 10.0, "#9B59B6"),
    ("lendario", "Lendário", 24, 8, 2.0, "#F1C40F"),
    ("comum_veloz", "Comum Veloz", 2, 1, 80.0, "#A8D0E6"),
    ("comum_solteiro", "Comum Solteiro", 4, 1, 65.0, "#C5E0F4"),
    ("comum_pacifico", "Comum Pacífico", 5, 1, 55.0, "#D0E8F0"),
    ("estudante", "Estudante", 3, 1, 50.0, "#C0D8EA"),
    ("trabalhador", "Trabalhador", 6, 2, 40.0, "#9EC8F8"),
    ("viajante", "Viajante", 4, 2, 45.0, "#B8D8F0"),
    ("negociador", "Negociador", 5, 3, 30.0, "#8CB8E8"),
    ("turista", "Turista", 7, 3, 25.0, "#98C8E8"),
    ("empresario", "Empresário", 8, 4, 20.0, "#78C8E8"),
    ("celebridade", "Celebridade", 10, 4, 15.0, "#FFD580"),
    ("atleta", "Atleta", 9, 4, 18.0, "#FFE8B8"),
    ("artista", "Artista", 11, 4, 12.0, "#FFB8D0"),
    ("gancho_principal", "Gancho Principal", 15, 6, 8.0, "#FF8C8C"),
    ("vip_ultimate", "VIP Ultimate", 20, 6, 5.0, "#FFB880"),
    ("lenda_viva", "Lenda Viva", 25, 8, 3.0, "#FF9878"),
    ("high_roller", "High Roller", 30, 10, 2.0, "#FF5858"),
    ("mega_sorte", "Mega Sorte", 50, 14, 1.0, "#FFB8B8"),
    ("peregrino", "Peregrino", 3, 1, 48.0, "#A8C8E8"),
    ("empreendedor", "Empreendedor", 7, 3, 22.0, "#C8E8A8"),
    ("artista_plastico", "Artista Plástico", 9, 3, 16.0, "#FFD8B8"),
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

# Passenger sprites (assets/sprites/passengers/<id>_{idle,walk,hurt}.png) are
# generated per passenger by tools/build_passenger_sprites.gd from the CraftPix
# chibi packs in temp/ (each of the 25 types has its own animated character).
PASSENGER_ANIMATIONS = ("idle", "walk", "hurt")

# --- Árvore livre: 5 indicadores x 15 ranks + linhas + vagões + ramos ---
# Capacidade/assentos: sem fundação e sem nível-requisito nos indicadores e
# regras do ciclo 1 (só pré-requisito linear, tier atrás do boss e capstone
# exclusivo). Maestria XI-XV e sinks de regra mantêm gate pós-prestígio
# (Nv. 21+), como os Vagões VII-X. Regra paga em moeda (custo crescente por
# ordem de compra, no GameManager); ponto de especialização aposentado vira
# desconto do Condutor. Preço do indicador: base x 1,75^(rank-1).
ROMAN = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII", "XIV", "XV"]
PAYBACK_BY_RANK = [2.0, 2.5, 3.0, 3.5, 4.0, 4.5, 5.0, 5.5, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0]
MAX_RANK = 15


def indicator_level(categoria: str, rank: int) -> int:
    if rank > 10:
        return 21 + 2 * (rank - 11)
    return 1


def indicator_cost(base: int, rank: int) -> int:
    return int(round(base * (1.75 ** (rank - 1)) / 5.0) * 5)


# categoria: (título, base de custo, efeitos ranks 1-15, descrição, descrição maestria 11-15)
INDICATORS = {
    "forca": ("Força", 20, [0.25] * 10 + [0.15] * 5,
              "Aumenta o dano por clique em +25% (multiplicativo).",
              "Maestria: dano por clique +15% (multiplicativo)."),
    "raio": ("Raio", 25, [15.0] * 10 + [10.0] * 5,
             "Aumenta o raio de acerto ao redor do cursor em +15 px.",
             "Maestria: raio de acerto +10 px."),
    # Tempo recalibrado p/ duração x0,67 + assentos: +2s/rank deixava a
    # estação tardia com 25-35s (spawn/cartas compõem de novo).
    "tempo": ("Tempo", 20, [1.0] * 10 + [0.5] * 5,
              "Aumenta a duração da estação em +0,75 s (folga para selecionar).",
              "Maestria: duração da estação +0,5 s."),
    "valor": ("Valor", 30, [0.04] * 10 + [0.025] * 5,
              "Aumenta o valor de cada bilhete em +4% (multiplicativo).",
              "Maestria: valor de cada bilhete +2,5% (multiplicativo)."),
    "fluxo": ("Fluxo", 15, [0.1] * 10 + [0.05] * 5,
              "Reduz o intervalo entre spawns em 0,10 s e adiciona +1 passageiro inicial.",
              "Maestria: reduz o intervalo entre spawns em 0,05 s."),
}

# id, nome, tier, nível, fundação, custo, payback, descrição
# Linha só exige o boss da estação do tier + moedas (árvore livre).
LINE_NODES = [
    ("linha_regular", "Linha Regular", 2, 1, 0, 300, 6.5, "Desbloqueia o Tier 2 (Regular) na plataforma."),
    ("linha_premium", "Linha Premium", 3, 1, 0, 900, 6.5, "Desbloqueia o Tier 3 (Premium) na plataforma."),
    ("linha_elite", "Linha Elite", 4, 1, 0, 2500, 7.0, "Desbloqueia o Tier 4 (Elite) na plataforma."),
    ("linha_lendaria", "Linha Lendária", 5, 1, 0, 7000, 7.0, "Desbloqueia o Tier 5 (Lendário) na plataforma."),
]

# Tronco Vagões: +10 assentos por nó, gate de Condutor espaçado (único gate
# de nível do ciclo 1). Preço por payback ~2,5 estações do estágio.
# id, nome, rank, nível, custo, payback, descrição
WAGON_NODES = [
    ("vagao_1", "Vagão I", 1, 2, 400, 2.5, "+10 assentos no trem (30 -> 40)."),
    ("vagao_2", "Vagão II", 2, 5, 900, 2.5, "+10 assentos no trem (40 -> 50)."),
    ("vagao_3", "Vagão III", 3, 8, 1800, 2.5, "+10 assentos no trem (50 -> 60)."),
    ("vagao_4", "Vagão IV", 4, 11, 3200, 2.5, "+10 assentos no trem (60 -> 70)."),
    ("vagao_5", "Vagão V", 5, 14, 5500, 2.5, "+10 assentos no trem (70 -> 80)."),
    ("vagao_6", "Vagão VI", 6, 17, 9000, 2.5, "+10 assentos no trem (80 -> 90)."),
    ("vagao_7", "Vagão VII", 7, 21, 14000, 3.0, "+10 assentos no trem (90 -> 100). Pós-prestígio."),
    ("vagao_8", "Vagão VIII", 8, 23, 21000, 3.0, "+10 assentos no trem (100 -> 110). Pós-prestígio."),
    ("vagao_9", "Vagão IX", 9, 25, 31000, 3.0, "+10 assentos no trem (110 -> 120). Pós-prestígio."),
    ("vagao_10", "Vagão X", 10, 27, 45000, 3.0, "+10 assentos no trem (120 -> 130). Pós-prestígio."),
]

# id, nome, ramo, rank, nível, efeito, exclusivo_grupo, descrição, ícone, custo_moedas (sink)
RULE_NODES = [
    ("punho_1", "Punho de Ferro I", "punho", 1, 1, 0.25, "", "Aumenta o dano por clique em +25% (multiplicativo).", "skill_forca.svg", 0),
    ("punho_2", "Crítico I", "punho", 2, 1, 0.10, "", "Aumenta a chance de crítico em +10%.", "skill_forca.svg", 0),
    ("punho_3", "Impacto", "punho", 3, 1, 2.0, "", "Knockback agrupador x2.", "skill_forca.svg", 0),
    ("punho_4", "Punho de Ferro II", "punho", 4, 1, 0.25, "", "Aumenta o dano por clique em +25% (multiplicativo).", "skill_forca.svg", 0),
    ("punho_5", "Splash", "punho", 5, 1, 1.0, "", "Overkill splash aumenta para 100% nos vizinhos.", "skill_forca.svg", 0),
    ("punho_6", "Crítico II", "punho", 6, 1, 4.0, "", "Crítico passa a x4 e gera +1 bilhete por abate crítico.", "skill_forca.svg", 0),
    ("punho_terremoto", "Terremoto", "punho", 7, 1, 1.0, "punho_capstone", "A cada 10 cliques, uma onda acerta todos os passageiros.", "skill_forca.svg", 0),
    ("punho_executor", "Executor", "punho", 7, 1, 1.0, "punho_capstone", "Passageiro abaixo de 30% de HP embarca instantaneamente.", "skill_forca.svg", 0),
    ("maestro_1", "Raio I", "maestro", 1, 1, 20.0, "", "Aumenta o raio de acerto em +20 px.", "skill_raio.svg", 0),
    ("maestro_2", "Cadência", "maestro", 2, 1, 0.15, "", "Reduz o intervalo de spawn em 0,15 s.", "skill_spawn.svg", 0),
    ("maestro_3", "Combo", "maestro", 3, 1, 0.02, "", "Combo ganha +2% extra por stack e +25 de teto.", "skill_raio.svg", 0),
    ("maestro_4", "Raio II", "maestro", 4, 1, 20.0, "", "Aumenta o raio de acerto em +20 px.", "skill_raio.svg", 0),
    ("maestro_5", "Condutor Automático", "maestro", 5, 1, 1.0, "", "1 condutor automático clica 1x/s no passageiro mais valioso.", "skill_spawn.svg", 0),
    ("maestro_6", "Combo Eterno", "maestro", 6, 1, 1.0, "", "Combo não zera em cliques vazios.", "skill_raio.svg", 0),
    ("maestro_hora_rush", "Hora do Rush", "maestro", 7, 1, 1.0, "maestro_capstone", "Últimos 30% da estação: spawn x3 e bilhetes x2.", "skill_tempo.svg", 0),
    ("maestro_orquestra", "Orquestra", "maestro", 7, 1, 1.0, "maestro_capstone", "3 condutores automáticos.", "skill_spawn.svg", 0),
    ("magnata_1", "Valor I", "magnata", 1, 1, 0.10, "", "Aumenta o valor de cada bilhete em +10% (multiplicativo).", "skill_valor.svg", 0),
    ("magnata_2", "XP +25%", "magnata", 2, 1, 0.25, "", "Aumenta o XP da run em +25%.", "skill_valor.svg", 0),
    ("magnata_3", "Contratos", "magnata", 3, 1, 1.0, "", "Adiciona +1 contrato ativo (4 no total).", "skill_valor.svg", 0),
    ("magnata_4", "Valor II", "magnata", 4, 1, 0.20, "", "Aumenta o valor de cada bilhete em +20% (multiplicativo).", "skill_valor.svg", 0),
    ("magnata_5", "Passageiro Dourado", "magnata", 5, 1, 5.0, "", "Um passageiro dourado aparece a cada 5 s (x10 bilhetes).", "skill_valor.svg", 0),
    ("magnata_6", "Contratos Pagam Selo", "magnata", 6, 1, 1.0, "", "Contratos concluídos também concedem +1 Selo.", "skill_valor.svg", 0),
    ("magnata_imperio", "Império", "magnata", 7, 1, 2.0, "magnata_capstone", "Coleta offline x2 e coleta automática.", "skill_valor.svg", 0),
    ("magnata_colecionador", "Colecionador", "magnata", 7, 1, 5.0, "magnata_capstone", "Shiny 5x mais provável e álbum completo dá +50% renda permanente.", "skill_valor.svg", 0),
    ("punho_furia_final", "Fúria Final", "punho", 8, 22, 0.10, "", "Chance de crítico +10% e multiplicador de crítico +1.", "skill_forca.svg", 2000),
    ("punho_abalo", "Abalo", "punho", 9, 26, 1.25, "", "Overkill splash sobe para 125% nos vizinhos.", "skill_forca.svg", 6000),
    ("maestro_metronomo", "Metrônomo", "maestro", 8, 22, 1.0, "", "+1 condutor automático.", "skill_spawn.svg", 2000),
    ("maestro_encore", "Encore", "maestro", 9, 26, 0.10, "", "Reduz o intervalo entre spawns em 0,10 s.", "skill_tempo.svg", 6000),
    ("magnata_juros", "Juros", "magnata", 8, 22, 0.10, "", "Renda de bilhetes +10%.", "skill_valor.svg", 2500),
    ("magnata_cofre", "Cofre", "magnata", 9, 26, 0.50, "", "Coleta offline +50%.", "skill_valor.svg", 8000),
]

# Cartas de regra (run-only): id, nome, raridade, peso, descrição, ícone.
# Raridades: normal/rara/epica/lendaria/mitica (sistema único de cartas).
PASSIVE_RULES = [
    # Normal (regra fraca)
    ("regra_ima_passageiros", "Ímã de Passageiros", "normal", 40.0, "Passageiros derivam para o centro da tela.", "skill_raio.svg"),
    ("regra_gorjeta_generosa", "Gorjeta Generosa", "normal", 45.0, "Abates críticos pagam +2 bilhetes.", "skill_valor.svg"),
    ("regra_combo_eterno", "Combo Eterno", "normal", 35.0, "Combo não zera em cliques vazios.", "skill_forca.svg"),
    ("regra_segunda_chance", "Segunda Chance", "normal", 30.0, "1x por estação: +30% de duração quando o tempo acabaria.", "skill_tempo.svg"),
    # Rara (regra média)
    ("regra_domino", "Efeito Dominó", "rara", 50.0, "Ao embarcar, causa 30% do HP máximo nos passageiros vizinhos.", "skill_forca.svg"),
    ("regra_apito_final", "Apito Final", "rara", 50.0, "Nos últimos 25% da estação, dano x2.", "skill_tempo.svg"),
    ("regra_turma_escola", "Turma da Escola", "rara", 45.0, "Spawns em grupos de 4 com HP -40%.", "skill_spawn.svg"),
    ("regra_vip_plataforma", "VIP na Plataforma", "rara", 25.0, "Garante 1 VIP Ultimate nesta estação.", "skill_valor.svg"),
    ("regra_mao_pesada", "Mão Pesada", "rara", 30.0, "Knockback x3 e overkill splash 100%.", "skill_forca.svg"),
    # Épica (regra forte)
    ("regra_plataforma_lotada", "Plataforma Lotada", "epica", 35.0, "Spawn x2, HP +30%.", "skill_spawn.svg"),
    # Lendária
    ("regra_trem_expresso", "Trem Expresso", "lendaria", 35.0, "Estação -30% tempo, bilhetes x2.", "skill_valor.svg"),
    ("regra_bilhete_premiado", "Bilhete Premiado", "lendaria", 30.0, "Bilhete Premiado: +1 nível instantâneo em limiares crescentes (20, 60, 120... bilhetes).", "skill_xp.svg"),
    ("regra_condutor_fantasma", "Condutor Fantasma", "lendaria", 30.0, "Um condutor automático embarca 1 passageiro a cada 2s.", "skill_spawn.svg"),
    ("regra_bilhete_dourado_eterno", "Bilhete Dourado Eterno", "lendaria", 30.0, "Todo passageiro tem +2% de chance de ser dourado (x10 bilhetes).", "skill_valor.svg"),
    ("regra_plataforma_infinita", "Plataforma Infinita", "lendaria", 30.0, "Spawn sem teto de passageiros simultâneos na plataforma.", "skill_spawn.svg"),
    ("regra_relogio_quebrado", "Relógio Quebrado", "lendaria", 30.0, "Sem timer: a estação dura até o trem lotar (teto de segurança 60s), bilhetes -30%.", "skill_tempo.svg"),
    ("regra_eco_apito", "Eco do Apito", "lendaria", 30.0, "Todo embarque tem 25% de embarcar também o vizinho mais próximo.", "skill_raio.svg"),
    ("capacidade_corredor_pe", "Corredor em Pé", "lendaria", 30.0, "+50% de assentos nesta estação, bilhetes -15%.", "skill_spawn.svg"),
    ("capacidade_classe_executiva", "Classe Executiva", "lendaria", 30.0, "-10 assentos nesta estação, bilhetes x2.", "skill_valor.svg"),
    # Mítica (extremamente rara, quebra de regra única)
    ("regra_trem_tempo", "Trem do Tempo", "mitica", 25.0, "Ao fim da estação, repete a estação com as mesmas cartas por bilhetes x0,5. Uma vez por sequência.", "skill_tempo.svg"),
    ("regra_coracao_linha", "Coração da Linha", "mitica", 25.0, "Clique atinge a plataforma inteira, mas cada clique custa 1 bilhete (se tiver).", "skill_raio.svg"),
    ("regra_estacao_lendaria", "Estação Lendária", "mitica", 25.0, "Todos os passageiros são do tier máximo desbloqueado; HP x2.", "skill_valor.svg"),
    ("regra_pacto_maquinista", "Pacto do Maquinista", "mitica", 25.0, "Dobra todos os bilhetes; a estação dura metade.", "skill_valor.svg"),
    ("capacidade_trem_infinito", "Trem Infinito", "mitica", 25.0, "Sem teto de assentos nesta estação: o trem nunca lota.", "skill_spawn.svg"),
]

# Habilidades passivas (run-only): id, nome, categoria, raridade, peso, efeito, descrição.
# Categorias raras (ex.: tempo) usam pesos menores para aparecer menos.
PASSIVES = [
    # Tempo: rara/épica/lendária
    ("tempo_ritmo_leve", "Ritmo Constante", "tempo", "rara", 18.0, 0.03, "Aumenta a duração da estação em +3%."),
    ("tempo_fluxo_estavel", "Fluxo Estável", "tempo", "rara", 14.0, 0.05, "Aumenta a duração da estação em +5%."),
    ("tempo_hora_extra", "Hora Extra", "tempo", "epica", 7.0, 0.08, "Aumenta a duração da estação em +8%."),
    ("tempo_turno_eterno", "Turno Eterno", "tempo", "lendaria", 3.0, 0.12, "Aumenta a duração da estação em +12%."),
    # Raio
    ("raio_foco_leve", "Foco Leve", "raio", "normal", 100.0, 0.04, "Aumenta o raio de acerto em +4%."),
    ("raio_alcance_amplo", "Alcance Amplo", "raio", "normal", 85.0, 0.06, "Aumenta o raio de acerto em +6%."),
    ("raio_onda_expansiva", "Onda Expansiva", "raio", "normal", 50.0, 0.10, "Aumenta o raio de acerto em +10%."),
    ("raio_dominio_total", "Domínio Total", "raio", "rara", 18.0, 0.16, "Aumenta o raio de acerto em +16%."),
    # Força (dano por clique)
    ("forca_punho_firme", "Punho Firme", "forca", "normal", 100.0, 0.15, "Aumenta o dano por clique em +15%."),
    ("forca_golpe_preciso", "Golpe Preciso", "forca", "normal", 85.0, 0.20, "Aumenta o dano por clique em +20%."),
    ("forca_impacto_brutal", "Impacto Brutal", "forca", "normal", 50.0, 0.25, "Aumenta o dano por clique em +25%."),
    ("forca_furia", "Fúria", "forca", "rara", 16.0, 0.40, "Aumenta o dano por clique em +40%."),
    # Valor
    ("valor_moeda_extra", "Moeda Extra", "valor", "normal", 100.0, 0.10, "Aumenta o valor dos bilhetes em +10%."),
    ("valor_gorjeta", "Gorjeta", "valor", "normal", 85.0, 0.15, "Aumenta o valor dos bilhetes em +15%."),
    ("valor_mercado", "Mercado Aquecido", "valor", "normal", 48.0, 0.25, "Aumenta o valor dos bilhetes em +25%."),
    ("valor_fortuna", "Fortuna", "valor", "rara", 14.0, 0.40, "Aumenta o valor dos bilhetes em +40%."),
    # Spawn
    ("spawn_fluxo_rapido", "Fluxo Rápido", "spawn", "normal", 100.0, 0.04, "Acelera o spawn em +4%."),
    ("spawn_onda_extra", "Onda Extra", "spawn", "normal", 85.0, 0.06, "Acelera o spawn em +6%."),
    ("spawn_cadencia", "Cadência", "spawn", "normal", 50.0, 0.10, "Acelera o spawn em +10%."),
    ("spawn_torrente", "Torrente", "spawn", "rara", 18.0, 0.16, "Acelera o spawn em +16%."),
    # XP
    ("xp_aprendizado", "Aprendizado", "xp", "normal", 100.0, 0.05, "Aumenta o XP ganho em +5%."),
    ("xp_foco", "Foco", "xp", "normal", 85.0, 0.08, "Aumenta o XP ganho em +8%."),
    ("xp_experiencia", "Experiência", "xp", "normal", 50.0, 0.12, "Aumenta o XP ganho em +12%."),
    ("xp_maestria", "Maestria", "xp", "rara", 18.0, 0.20, "Aumenta o XP ganho em +20%."),
    # Épicas percentuais novas (uma por categoria)
    ("forca_colosso", "Colosso", "forca", "epica", 10.0, 0.60, "Aumenta o dano por clique em +60%."),
    ("valor_tesouro", "Tesouro da Linha", "valor", "epica", 10.0, 0.60, "Aumenta o valor dos bilhetes em +60%."),
    ("raio_horizonte", "Horizonte", "raio", "epica", 10.0, 0.24, "Aumenta o raio de acerto em +24%."),
    ("spawn_multidao", "Multidão", "spawn", "epica", 10.0, 0.24, "Acelera o spawn em +24%."),
    ("xp_iluminacao", "Iluminação", "xp", "epica", 10.0, 0.30, "Aumenta o XP ganho em +30%."),
    # Capacidade (assentos da estação; tetos de stack no GameManager)
    ("capacidade_banco_extra", "Banco Extra", "capacidade", "normal", 60.0, 5.0, "+5 assentos nesta estação (empilha até +15)."),
    ("capacidade_vagao_reserva", "Vagão Reserva", "capacidade", "rara", 30.0, 10.0, "+10 assentos nesta estação (empilha até 2x)."),
    ("capacidade_trem_longo", "Trem Longo", "capacidade", "epica", 12.0, 20.0, "+20 assentos nesta estação (retorno decrescente ao empilhar)."),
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
escala_recompensa_por_estacao = 0.01
tier_mix = Array[float]([1, 0, 0, 0, 0, 0.55, 0.45, 0, 0, 0, 0.3, 0.4, 0.3, 0, 0, 0.15, 0.25, 0.35, 0.25, 0, 0.05, 0.15, 0.3, 0.32, 0.18])
tier_starting_share = 0.08
tier_ramp_stations = 8
tier_unlock_stations = Array[int]([10, 20, 30, 40])
boss_hp_multiplier = 14.0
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
respec_refund_ratio = 0.9
line_costs = Array[int]([300, 900, 2500, 7000])
meta_upgrade_costs = Array[int]([1, 2, 3, 5])
conductor_discount_per_level = 0.01
conductor_discount_cap = 0.2
meta_discount_per_level = 0.02
conductor_discount_total_cap = 0.3
rule_node_base_cost = 300
rule_node_cost_growth = 1.35
base_seats = 30
seats_per_wagon = 10
wagon_costs = Array[int]([400, 900, 1800, 3200, 5500, 9000, 14000, 21000, 31000, 45000])
wagon_required_levels = Array[int]([2, 5, 8, 11, 14, 17, 21, 23, 25, 27])
station_duration_scale = 0.67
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
contract_reward_cap_ratio = 0.25
offline_active_income_fraction = 0.3
infinite_base_cost = 100
infinite_cost_growth = 1.25
infinite_effect = 0.03
passive_reroll_base_cost = 50
card_rarity_weights = Array[float]([62, 24, 9, 3.5, 0.25])
card_pity_epic_slots = 30
card_pity_legendary_slots = 120
card_pity_mythic_soft_slots = 400
card_pity_mythic_hard_slots = 800
card_mythic_unlock_level = 10
card_mythic_cooldown_stations = 5
card_fragment_cost = 100
max_active_passengers = 16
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
        tier = PASSENGER_TIERS.get(file_id, 1)
        content = f"""[gd_resource type="Resource" script_class="PassengerData" load_steps=5 format=3]

[ext_resource type="Script" path="res://scripts/PassengerData.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/sprites/passengers/{file_id}_idle.png" id="2_sprite"]
[ext_resource type="Texture2D" path="res://assets/sprites/passengers/{file_id}_walk.png" id="3_walk"]
[ext_resource type="Texture2D" path="res://assets/sprites/passengers/{file_id}_hurt.png" id="4_hurt"]

[resource]
script = ExtResource("1_script")
nome = "{nome}"
cliques_base = {cliques}
bilhetes = {bilhetes}
spawn_weight = {weight}
assentos = 1
tier = {tier}
cor = {hex_to_godot_color(cor)}
sprite = ExtResource("2_sprite")
walk_sprite = ExtResource("3_walk")
hurt_sprite = ExtResource("4_hurt")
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
    # 5 indicadores x 15 ranks (11-15 = maestria pós-prestígio).
    for categoria, (titulo, base_custo, efeitos, descricao, descricao_maestria) in INDICATORS.items():
        for rank in range(1, MAX_RANK + 1):
            skill_id = f"{categoria}_{rank}"
            prereq = f'Array[String](["{categoria}_{rank - 1}"])' if rank > 1 else "Array[String]([])"
            desc = descricao if rank <= 10 else descricao_maestria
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
nivel_requisito = {indicator_level(categoria, rank)}
fundacao_requisito = 0
custo = {indicator_cost(base_custo, rank)}
custo_pontos = 0
ramo = ""
tier_desbloqueado = 0
payback_estacoes = {PAYBACK_BY_RANK[rank - 1]}
exclusivo_grupo = ""
efeito_valor = {efeitos[rank - 1]}
pre_requisito = {prereq}
icone = ExtResource("2_icon")
descricao = "{desc}"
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

    # 10 nós do tronco Vagões (+10 assentos, gate de Condutor, linear).
    for skill_id, nome, rank, nivel, custo, payback, descricao in WAGON_NODES:
        prereq = f'Array[String](["vagao_{rank - 1}"])' if rank > 1 else "Array[String]([])"
        content = f"""[gd_resource type="Resource" script_class="SkillData" load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/SkillData.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/icons/skill_spawn.svg" id="2_icon"]

[resource]
script = ExtResource("1_script")
id = "{skill_id}"
nome = "{nome}"
categoria = "vagao"
tipo = "vagao"
rank = {rank}
nivel_requisito = {nivel}
fundacao_requisito = 0
custo = {custo}
custo_pontos = 0
ramo = ""
tier_desbloqueado = 0
payback_estacoes = {payback}
exclusivo_grupo = ""
efeito_valor = 10.0
pre_requisito = {prereq}
icone = ExtResource("2_icon")
descricao = "{descricao}"
"""
        _skill_resource(content, skill_id)

    # 30 nós de regra (3 ramos x 6 + 2 capstones + 2 nós sink pós-prestígio cada).
    previous_by_branch = {"punho": "", "maestro": "", "magnata": ""}
    rank6_by_branch = {}
    for skill_id, nome, ramo, rank, nivel, efeito, grupo, descricao, icon, custo_moedas in RULE_NODES:
        if rank <= 6:
            prereq_ids = [previous_by_branch[ramo]] if previous_by_branch[ramo] else []
            previous_by_branch[ramo] = skill_id
            if rank == 6:
                rank6_by_branch[ramo] = skill_id
        elif rank == 7:  # capstone: exige o rank 6, não o outro capstone
            prereq_ids = [rank6_by_branch[ramo]]
        elif rank == 8:  # sink pós-prestígio: exige rank 6 (capstone continua opcional)
            prereq_ids = [rank6_by_branch[ramo]]
            previous_by_branch[ramo] = skill_id
        else:  # rank 9 exige o sink rank 8
            prereq_ids = [previous_by_branch[ramo]]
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
custo = {custo_moedas}
custo_pontos = 0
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
[ext_resource type="Texture2D" path="res://assets/icons/skill_{'spawn' if categoria == 'capacidade' else categoria}.svg" id="2_icon"]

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
    for passive_id, nome, raridade, peso, descricao, icone in PASSIVE_RULES:
        content = f"""[gd_resource type="Resource" script_class="PassiveData" load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/PassiveData.gd" id="1_script"]
[ext_resource type="Texture2D" path="res://assets/icons/{icone}" id="2_icon"]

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
