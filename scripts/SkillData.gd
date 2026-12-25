class_name SkillData
extends Resource
## Dados de um nó da árvore de habilidades.
## Cada arquivo em res://resources/skills/*.tres é uma instância deste Resource.

## Identificador único (ex.: "raio_1"). Usado em pré-requisitos e no save.
@export var id: String = ""
## Nome exibido na árvore.
@export var nome: String = ""
## Categoria do efeito: forca, raio, tempo, valor, fluxo, linha, vagao ou regra.
@export var categoria: String = ""
## Tipo de nó: indicador, linha, vagao ou regra.
@export var tipo: String = "indicador"
## Rank do indicador (1-10) ou ordem do nó de ramo.
@export var rank: int = 1
## Nível de Condutor necessário (só vagões e nós pós-prestígio; resto = 1).
@export var nivel_requisito: int = 1
## Legado (fundação removida): mantido 0 para compatibilidade de save/tres.
@export var fundacao_requisito: int = 0
## Legado (ponto de especialização aposentado): mantido 0.
@export var custo_pontos: int = 0
## Ramo do nó de regra: punho, maestro ou magnata.
@export var ramo: String = ""
## Tier de passageiro desbloqueado (nós de linha).
@export var tier_desbloqueado: int = 0
## Payback estimado em estações (tooltip).
@export var payback_estacoes: float = 0.0
## Grupo de exclusividade (capstones 1-de-2).
@export var exclusivo_grupo: String = ""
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
