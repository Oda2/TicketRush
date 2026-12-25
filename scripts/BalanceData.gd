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
@export var boss_hp_multiplier: float = 14.0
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
@export var respec_refund_ratio: float = 0.9
@export var line_costs: Array[int] = [300, 900, 2500, 7000]
@export var meta_upgrade_costs: Array[int] = [1, 2, 3, 5]
## Árvore livre: sem fundação/nível nos indicadores e regras do ciclo 1.
## Condutor vira desconto: -1% por nível acima do 1 (teto 20%; meta "pontos"
## soma +2%/nível, teto total 30%). Ponto de especialização aposentado.
@export var conductor_discount_per_level: float = 0.01
@export var conductor_discount_cap: float = 0.20
@export var meta_discount_per_level: float = 0.02
@export var conductor_discount_total_cap: float = 0.30
## Regra paga em moeda: custo = base x crescimento^(regras já compradas)
## (+ custo fixo do nó nos sinks pós-prestígio), com desconto do Condutor.
@export var rule_node_base_cost: int = 300
@export var rule_node_cost_growth: float = 1.35

@export_group("Capacidade / Vagões")
## Assentos base do trem; ao lotar, o trem parte (boss fora do teto).
@export var base_seats: int = 30
@export var seats_per_wagon: int = 10
## Tronco Vagões: 6 no ciclo 1 + 4 pós-prestígio, gate de Condutor mantido.
@export var wagon_costs: Array[int] = [400, 900, 1800, 3200, 5500, 9000, 14000, 21000, 31000, 45000]
@export var wagon_required_levels: Array[int] = [2, 5, 8, 11, 14, 17, 21, 23, 25, 27]
## Duração total x0,67 (boss isento do corte).
@export var station_duration_scale: float = 0.67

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
@export var infinite_cost_growth: float = 1.25
@export var infinite_effect: float = 0.03
## Reroll de carta no level up da run: custo base, dobra a cada reroll na estação.
@export var passive_reroll_base_cost: int = 50

@export_group("Cartas com raridade")
## Pesos por slot: Normal/Rara/Épica/Lendária/Mítica (soma ~98,75; normalizado no sorteio).
@export var card_rarity_weights: Array[float] = [62.0, 24.0, 9.0, 3.5, 0.25]
## Pity por slot: épica+ a cada N, lendária+ a cada N, mítica soft/hard.
@export var card_pity_epic_slots: int = 30
@export var card_pity_legendary_slots: int = 120
@export var card_pity_mythic_soft_slots: int = 400
@export var card_pity_mythic_hard_slots: int = 800
## Mítica só rola a partir deste nível de Condutor; cooldown após pegar uma.
@export var card_mythic_unlock_level: int = 10
@export var card_mythic_cooldown_stations: int = 5
## Fragmentos para trocar por reroll grátis ou carta Rara garantida.
@export var card_fragment_cost: int = 100
## Teto de passageiros simultâneos (Plataforma Infinita remove).
@export var max_active_passengers: int = 16
