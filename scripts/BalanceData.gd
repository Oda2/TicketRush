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
## Escala leve de dificuldade: ×1.04 de HP por estação concluída.
@export var escala_hp_por_estacao: float = 0.04
## Escala leve de recompensa: ×1.05 de bilhetes por estação concluída.
@export var escala_recompensa_por_estacao: float = 0.05

@export_group("Tiers e Boss")
## Mix-alvo de spawn por estágio (5 estágios x 5 tiers, achatado; soma 1 por estágio).
@export var tier_mix: Array[float] = [
	1.0, 0.0, 0.0, 0.0, 0.0,
	0.55, 0.45, 0.0, 0.0, 0.0,
	0.30, 0.40, 0.30, 0.0, 0.0,
	0.15, 0.25, 0.35, 0.25, 0.0,
	0.05, 0.15, 0.30, 0.32, 0.18
]
## Share inicial de um tier recém-desbloqueado (8%).
@export var tier_starting_share: float = 0.08
## Estações necessárias para o tier novo atingir o mix-alvo.
@export var tier_ramp_stations: int = 8
## Estações (múltiplos de 10) em que o boss aparece / libera o próximo tier.
@export var tier_unlock_stations: Array[int] = [10, 20, 30, 40]
## Multiplicadores de boss.
@export var boss_hp_multiplier: float = 20.0
@export var boss_ticket_multiplier: float = 5.0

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
