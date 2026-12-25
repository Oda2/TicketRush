class_name PassiveData
extends Resource
## Dados de uma habilidade passiva obtida durante uma estação (run-only).
## Os bônus valem apenas durante a estação atual e são zerados ao terminar/iniciar outra.

## Identificador único (ex.: "forca_furia").
@export var id: String = ""
## Nome exibido no card de escolha.
@export var nome: String = ""
## Descrição do efeito exibida no card.
@export_multiline var descricao: String = ""
## Categoria do efeito: tempo, raio, forca, valor, spawn, xp ou capacidade.
@export var categoria: String = ""
## Tipo: percentual (bônus numérico) ou regra (carta que muda mecânica).
@export var tipo: String = "percentual"
## Raridade: normal, rara, epica, lendaria ou mitica.
@export var raridade: String = "comum"
## Peso no sorteio das 3 opções (quanto maior, mais frequente).
@export var peso: float = 1.0
## Valor do efeito (fração: 0.04 = +4%, 0.20 = +20%).
@export var efeito_valor: float = 0.0
## Ícone exibido no card.
@export var icone: Texture2D
