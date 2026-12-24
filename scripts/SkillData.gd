class_name SkillData
extends Resource
## Dados de um nó da árvore de habilidades.
## Cada arquivo em res://resources/skills/*.tres é uma instância deste Resource.

## Identificador único (ex.: "raio_1"). Usado em pré-requisitos e no save.
@export var id: String = ""
## Nome exibido na árvore.
@export var nome: String = ""
## Categoria do efeito: raio, forca, tempo, valor, spawn ou xp.
@export var categoria: String = ""
## Custo em moedas para desbloquear.
@export_range(0, 100000000, 1) var custo: int = 0
## Valor do efeito aplicado por este nó (unidade depende da categoria).
@export var efeito_valor: float = 0.0
## IDs de habilidades que precisam estar desbloqueadas antes desta.
@export var pre_requisito: Array[String] = []
## Ícone exibido no botão da habilidade.
@export var icone: Texture2D
## Texto de descrição/efeito (usado como tooltip e em documentação).
@export_multiline var descricao: String = ""
