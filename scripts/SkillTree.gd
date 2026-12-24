class_name SkillTree
extends Control
## Árvore de habilidades: monta um grid (categorias x tiers) com os nós vindos do
## catálogo do GameManager, compra habilidades e atualiza o estado visual.
## Enquanto aberta, pausa a árvore de cena (a estação fica congelada).

## Emitido quando a tela é fechada.
signal closed

const SKILL_NODE_SCENE: PackedScene = preload("res://scenes/UI/SkillNode.tscn")
## Rótulos de exibição das categorias (apenas UI; a lógica usa as chaves em inglês).
const CATEGORY_TITLES: Dictionary = {
	"raio": "Raio",
	"forca": "Força",
	"tempo": "Tempo",
	"valor": "Valor",
	"spawn": "Spawn",
	"inicio": "Início",
	"xp": "XP",
}
## Cor de destaque de cada categoria (apenas UI).
const CATEGORY_COLORS: Dictionary = {
	"raio": Color(0.49, 0.78, 1.0),
	"forca": Color(1.0, 0.55, 0.4),
	"tempo": Color(0.98, 0.85, 0.45),
	"valor": Color(1.0, 0.78, 0.3),
	"spawn": Color(0.6, 0.92, 0.65),
	"inicio": Color(0.55, 0.91, 0.94),
	"xp": Color(0.75, 0.62, 1.0),
}

## id da habilidade -> nó visual (SkillNode).
var _nodes_by_id: Dictionary = {}

@onready var _grid: GridContainer = $Window/Margin/VBox/Scroll/Grid
@onready var _coins_label: Label = $Window/Margin/VBox/Header/CoinsLabel


func _ready() -> void:
	GameManager.coins_changed.connect(_on_coins_changed)
	GameManager.skills_changed.connect(_on_skills_changed)
	_build_tree()
	_refresh_all()


## Abre a tela da árvore de habilidades e pausa o jogo.
func open() -> void:
	_refresh_all()
	visible = true
	get_tree().paused = true


## Fecha a tela e retoma o jogo.
func close() -> void:
	visible = false
	get_tree().paused = false


## Reconstrói o grid a partir do catálogo de habilidades do GameManager.
func _build_tree() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_nodes_by_id.clear()

	var categories: Array[String] = GameManager.get_category_order()
	if categories.is_empty():
		return
	_grid.columns = categories.size()

	# Descobre o número máximo de tiers entre as categorias.
	var max_tiers: int = 0
	for category in categories:
		max_tiers = maxi(max_tiers, GameManager.get_skills_by_category(category).size())
	if max_tiers == 0:
		return

	# Linha de cabeçalho: nome da categoria em cada coluna.
	for category in categories:
		var header: Label = Label.new()
		header.text = str(CATEGORY_TITLES.get(category, category.capitalize()))
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header.custom_minimum_size = Vector2(0.0, 32.0)
		header.add_theme_font_size_override("font_size", 20)
		header.add_theme_color_override("font_color", CATEGORY_COLORS.get(category, Color.WHITE) as Color)
		_grid.add_child(header)

	# Para cada tier: uma linha de nós e (exceto no último) uma linha de conectores.
	for tier in max_tiers:
		for category in categories:
			var skills: Array[SkillData] = GameManager.get_skills_by_category(category)
			if tier < skills.size():
				var node: SkillNode = SKILL_NODE_SCENE.instantiate() as SkillNode
				_grid.add_child(node)
				node.setup(skills[tier])
				node.purchase_requested.connect(_on_purchase_requested)
				_nodes_by_id[skills[tier].id] = node
			else:
				_grid.add_child(_make_placeholder())
		if tier < max_tiers - 1:
			for _category in categories:
				var connector: Label = Label.new()
				connector.text = "▼"
				connector.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				connector.mouse_filter = Control.MOUSE_FILTER_IGNORE
				connector.add_theme_font_size_override("font_size", 14)
				connector.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.35))
				_grid.add_child(connector)


func _make_placeholder() -> Control:
	var placeholder: Control = Control.new()
	placeholder.custom_minimum_size = Vector2(150.0, 78.0)
	placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return placeholder


## Atualiza moedas e o estado visual de todos os nós.
func _refresh_all() -> void:
	_coins_label.text = "Moedas: %d" % GameManager.coins
	for skill_id in _nodes_by_id.keys():
		var node: SkillNode = _nodes_by_id[skill_id] as SkillNode
		var skill: SkillData = GameManager.skills_by_id.get(skill_id) as SkillData
		if node == null or skill == null:
			continue
		var unlocked: bool = GameManager.is_skill_unlocked(skill.id)
		var prerequisites_met: bool = GameManager.are_prerequisites_met(skill)
		var can_afford: bool = GameManager.coins >= skill.custo
		node.refresh_state(unlocked, prerequisites_met, can_afford)


func _on_purchase_requested(skill: SkillData) -> void:
	if skill == null:
		return
	var bought: bool = GameManager.purchase_skill(skill)
	if not bought:
		var node: SkillNode = _nodes_by_id.get(skill.id) as SkillNode
		if node != null:
			node.play_deny_feedback()
	_refresh_all()


func _on_coins_changed(_value: int) -> void:
	_refresh_all()


func _on_skills_changed() -> void:
	_refresh_all()


func _on_close_pressed() -> void:
	close()
	closed.emit()
