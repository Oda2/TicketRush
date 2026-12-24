class_name BalanceData
extends Resource
## Valores-base de balanceamento do jogo.
## Ficam em Resource (resources/balance.tres) para nunca serem hardcoded na lógica.

@export_group("Economia")
## Moedas recebidas por bilhete no fim da estação (valor base).
@export var ticket_value_base: int = 5
## XP concedido por bilhete ganho (antes do bônus da categoria "xp").
@export var xp_per_ticket: int = 10
## XP base para subir do nível 1 para o nível 2.
@export var xp_base_per_level: int = 100
## Expoente da curva de XP: xp_para_proximo = xp_base_per_level * nivel ^ expoente.
@export var xp_level_exponent: float = 1.0

@export_group("Estação")
## Intervalo mínimo entre spawns, mesmo com todas as habilidades de "spawn".
@export var spawn_interval_min: float = 0.4
## Duração mínima da estação, mesmo com penalidades futuras de "tempo".
@export var station_duration_min: float = 3.0
## Esqueleto de HP por unidade de cliques_base (HP = cliques_base * hp_scale).
@export var hp_scale: float = 10.0
## Escala de dificuldade: +1% de HP por estação concluída (10% a cada 10).
@export var escala_hp_por_estacao: float = 0.01
## Escala de recompensa: +1% de bilhetes por estação concluída.
@export var escala_recompensa_por_estacao: float = 0.01

@export_group("Combate")
## Dano base por clique (antes dos multiplicadores de Força/passivas).
@export var dano_base_clique: float = 10.0
## Chance base de crítico (0.05 = 5%).
@export var chance_critico: float = 0.05
## Multiplicador de dano do crítico.
@export var multiplicador_critico: float = 3.0
## Bônus de dano por stack de combo (0.02 = +2% por stack).
@export var combo_bonus_por_stack: float = 0.02
## Teto de stacks do combo (+50% em 25 stacks).
@export var combo_max_stacks: int = 25
