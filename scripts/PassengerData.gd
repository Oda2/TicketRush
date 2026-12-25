class_name PassengerData
extends Resource
## Dados de um tipo de passageiro (balanceamento + visual).
## Cada arquivo em res://resources/passengers/*.tres é uma instância deste Resource.

## Nome exibido abaixo do passageiro.
@export var nome: String = ""
## Cliques necessários para derrubar o passageiro sem bônus de força.
@export_range(1, 10000, 1) var cliques_base: int = 1
## Bilhetes concedidos ao embarcar o passageiro.
@export_range(1, 100000, 1) var bilhetes: int = 1
## Peso relativo no sorteio de spawn (peso maior = aparece mais).
@export_range(0.0, 100000.0, 0.01) var spawn_weight: float = 1.0
## Assentos ocupados ao embarcar (família = 3; boss ocupa 0, fora do teto).
@export_range(1, 10, 1) var assentos: int = 1
## Tier do passageiro (1-5); tiers são liberados progressivamente na linha.
@export_range(1, 5, 1) var tier: int = 1
## Cor principal (usada no corpo fallback e nas partículas).
@export var cor: Color = Color.WHITE
## Folha idle opcional. Se nula, o passageiro usa o corpo circular colorido.
@export var sprite: Texture2D
## Folha de caminhada/embarque opcional (usa `sprite` como fallback).
@export var walk_sprite: Texture2D
## Folha de dano opcional (sem fallback: sem ela, o dano não troca a animação).
@export var hurt_sprite: Texture2D
