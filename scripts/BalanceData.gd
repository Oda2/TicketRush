class_name BalanceData
extends Resource
## Valores-base de balanceamento do jogo.
## Ficam em Resource (resources/balance.tres) para nunca serem hardcoded na lógica.

@export_group("Economia")
## Moedas recebidas por bilhete no fim da estação (valor base).
@export var ticket_value_base: int = 5
## XP concedido por bilhete ganho (multiplicado por passivas de XP e bônus de ramo).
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
## Escala leve de recompensa: ×1.01 de bilhetes por estação concluída (rebalanceamento anti-composição).
@export var escala_recompensa_por_estacao: float = 0.01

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
## Estações (múltiplos de 10) em que o boss aparece; o nó de linha correspondente libera o tier.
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
## Fração do dano excedente (overkill) que respinga nos vizinhos.
@export var overkill_splash_ratio: float = 0.5

@export_group("Condutor e Árvore v3")
@export var conductor_level_cap: int = 20
@export var conductor_xp_base: float = 25.0
@export var conductor_xp_exponent: float = 1.7
@export var conductor_catchup_bonus: float = 0.5
@export var prestige_level_cap_increment: int = 5
@export var foundation_requirements: Array[int] = [0, 3, 6, 10, 14, 19, 24, 29, 33, 36, 40, 44, 48, 52, 56]
@export var respec_refund_ratio: float = 0.9
@export var line_costs: Array[int] = [300, 900, 2500, 7000]
@export var line_required_levels: Array[int] = [5, 9, 13, 17]
@export var line_foundation_requirements: Array[int] = [6, 12, 19, 23]
@export var meta_upgrade_costs: Array[int] = [1, 2, 3, 5]

@export_group("Cartas, Álbum e Offline")
@export var auto_conductor_interval: float = 1.0
@export var golden_interval: float = 5.0
@export var golden_ticket_multiplier: float = 10.0
@export var shiny_chance: float = 0.005
@export var shiny_ticket_multiplier: float = 5.0
@export var album_milestones: Array[int] = [100, 1000]
@export var album_milestone_bonus: float = 0.01
## Nível do Condutor em que Álbum e shiny são desbloqueados.
@export var album_unlock_level: int = 8
@export var offline_cap_hours: float = 8.0
@export var offline_base_tickets_per_hour: float = 120.0
@export var offline_active_fraction: float = 0.25
@export var offline_tier_bonus: float = 0.25

@export_group("Rebalanceamento / Sinks")
## Teto da recompensa em moedas de um contrato: fração da renda média das últimas 5 estações.
@export var contract_reward_cap_ratio: float = 0.25
## Teto do offline: fração da renda ativa estimada por hora.
@export var offline_active_income_fraction: float = 0.3
## Upgrade infinito (todos os indicadores): custo base, crescimento e efeito por nível.
@export var infinite_base_cost: int = 100
@export var infinite_cost_growth: float = 1.35
@export var infinite_effect: float = 0.02
## Reroll de carta no level up da run: custo base, dobra a cada reroll na estação.
@export var passive_reroll_base_cost: int = 50

@export_group("Comportamentos e Eventos")
## Comportamentos especiais rolados no spawn (chance e estação mínima de
## estações concluídas para começar a aparecer; nunca no boss/dourado/shiny).
@export var behavior_apressado_chance: float = 0.06
@export var behavior_apressado_min_stations: int = 2
@export var behavior_apressado_reward_multiplier: float = 2.0
@export var behavior_apressado_patience: float = 6.0
@export var behavior_escudo_chance: float = 0.05
@export var behavior_escudo_min_stations: int = 5
@export var behavior_escudo_reward_multiplier: float = 1.5
@export var behavior_escudo_hp_ratio: float = 0.5
@export var behavior_familia_chance: float = 0.04
@export var behavior_familia_min_stations: int = 8
@export var behavior_familia_size: int = 3
@export var behavior_ladrao_chance: float = 0.03
@export var behavior_ladrao_min_stations: int = 12
@export var behavior_ladrao_reward_multiplier: float = 3.0
@export var behavior_ladrao_patience: float = 8.0
@export var behavior_ladrao_steal_tickets: int = 5
## Eventos aleatórios de estação (nunca no boss nem nas primeiras estações).
@export var event_chance: float = 0.35
@export var event_min_stations: int = 2
