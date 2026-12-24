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
