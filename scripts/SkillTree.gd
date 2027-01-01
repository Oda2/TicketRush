class_name SkillTree
extends Control
## Árvore livre: 5 indicadores x 15 ranks (11-15 maestria pós-prestígio),
## 4 nós de linha (boss), tronco Vagões (+10 assentos, gate de nível) e
## 3 ramos de regra pagos em moeda (capstones exclusivos). Pausa a cena.

signal closed

const SKILL_NODE_SCENE: PackedScene = preload("res://scenes/UI/SkillNode.tscn")
const CATEGORY_TITLES: Dictionary = {
	"forca": "Força",
	"raio": "Raio",
	"tempo": "Tempo",
	"valor": "Valor",
	"fluxo": "Fluxo",
}
const BRANCH_TITLES: Dictionary = {
	"punho": "Punho de Ferro",
	"maestro": "Maestro da Plataforma",
	"magnata": "Magnata",
}

var _nodes_by_id: Dictionary = {}
var _line_silhouette_labels: Dictionary = {}
var _infinite_buttons: Dictionary = {}
var _detail_label: Label

@onready var _content: VBoxContainer = $Window/Margin/VBox/Scroll/Content
@onready var _coins_label: Label = $Window/Margin/VBox/Header/CoinsLabel
@onready var _conductor_label: Label = $Window/Margin/VBox/Header/ConductorLabel
@onready var _points_label: Label = $Window/Margin/VBox/Header/PointsLabel
@onready var _foundation_label: Label = $Window/Margin/VBox/Footer/FoundationLabel
@onready var _respec_button: Button = $Window/Margin/VBox/Footer/RespecButton


func _ready() -> void:
	GameManager.coins_changed.connect(_on_state_changed)
	GameManager.skills_changed.connect(_on_state_changed)
	GameManager.conductor_changed.connect(_on_conductor_changed)
	$Window/Margin/VBox/Header/CloseButton.pressed.connect(_on_close_pressed)
	_respec_button.pressed.connect(_on_respec_pressed)
	_apply_theme()
	_build_tree()
	_refresh_all()


func open() -> void:
	_refresh_all()
	visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	get_tree().paused = false


func _build_tree() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_nodes_by_id.clear()
	_line_silhouette_labels.clear()

	# --- Passageiros / linhas (primeiro no topo: desbloqueio de tiers) ---
	_content.add_child(_make_section_title("Passageiros — desbloqueie novos tiers na plataforma"))
	var line_hint: Label = Label.new()
	line_hint.text = "Linhas liberam 5 passageiros novos por tier; exigem o boss vencido e moedas."
	line_hint.add_theme_font_size_override("font_size", 12)
	line_hint.add_theme_color_override("font_color", Color(0.85, 0.88, 0.98, 0.78))
	_content.add_child(line_hint)
	var line_row: HBoxContainer = HBoxContainer.new()
	line_row.alignment = BoxContainer.ALIGNMENT_CENTER
	line_row.add_theme_constant_override("separation", 10)
	_content.add_child(line_row)
	for line_skill in GameManager.get_line_nodes():
		var entry: VBoxContainer = VBoxContainer.new()
		entry.add_theme_constant_override("separation", 2)
		entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line_row.add_child(entry)
		var line_node: SkillNode = SKILL_NODE_SCENE.instantiate() as SkillNode
		line_node.custom_minimum_size = Vector2(270.0, 78.0)
		entry.add_child(line_node)
		line_node.setup(line_skill)
		line_node.purchase_requested.connect(_on_purchase_requested)
		_nodes_by_id[line_skill.id] = line_node
		var silhouettes: Label = Label.new()
		silhouettes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		silhouettes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		silhouettes.add_theme_font_size_override("font_size", 11)
		silhouettes.add_theme_color_override("font_color", Color(0.72, 0.78, 0.9, 0.85))
		entry.add_child(silhouettes)
		_line_silhouette_labels[line_skill.id] = silhouettes

	# --- Tronco Vagões (+10 assentos por nó, gate de Condutor) ---
	_content.add_child(_make_section_title("Vagões — capacidade do trem (base 30 assentos, parte ao lotar)"))
	var wagon_grid: GridContainer = GridContainer.new()
	wagon_grid.columns = 5
	wagon_grid.add_theme_constant_override("h_separation", 10)
	wagon_grid.add_theme_constant_override("v_separation", 6)
	wagon_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(wagon_grid)
	for wagon_skill in GameManager.get_wagon_nodes():
		var wagon_node: SkillNode = SKILL_NODE_SCENE.instantiate() as SkillNode
		wagon_node.custom_minimum_size = Vector2(220.0, 78.0)
		wagon_grid.add_child(wagon_node)
		wagon_node.setup(wagon_skill)
		wagon_node.purchase_requested.connect(_on_purchase_requested)
		_nodes_by_id[wagon_skill.id] = wagon_node

	# --- Indicadores (5 colunas x 15 ranks) ---
	_content.add_child(_make_section_title("Indicadores (Força · Raio · Tempo · Valor · Fluxo) — livre, só moedas"))
	var indicator_grid: GridContainer = GridContainer.new()
	indicator_grid.columns = 5
	indicator_grid.add_theme_constant_override("h_separation", 10)
	indicator_grid.add_theme_constant_override("v_separation", 6)
	indicator_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(indicator_grid)
	var categories: Array[String] = GameManager.get_category_order()
	for category in categories:
		var head := Label.new()
		head.text = str(CATEGORY_TITLES.get(category, category)).to_upper()
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_theme_font_size_override("font_size", 14)
		head.add_theme_color_override("font_color", UiTheme.category_color(category))
		head.add_theme_stylebox_override("normal", UiTheme.chip_style(UiTheme.category_color(category)))
		indicator_grid.add_child(head)
	var skills_by_cat: Dictionary = {}
	for category in categories:
		skills_by_cat[category] = GameManager.get_skills_by_category(category)
	for rank_index in range(15):
		for category in categories:
			var list: Array[SkillData] = skills_by_cat[category]
			if rank_index < list.size():
				var node: SkillNode = SKILL_NODE_SCENE.instantiate() as SkillNode
				node.custom_minimum_size = Vector2(220.0, 78.0)
				indicator_grid.add_child(node)
				node.setup(list[rank_index])
				node.purchase_requested.connect(_on_purchase_requested)
				_nodes_by_id[list[rank_index].id] = node
			else:
				indicator_grid.add_child(_make_placeholder(Vector2(220.0, 78.0)))

	# --- Upgrade infinito (sink de moedas, todos os indicadores) ---
	_content.add_child(_make_section_title("Upgrade Infinito (+3% por nível, custo 100 × 1,25^n) — sempre comprável"))
	var infinite_row: HBoxContainer = HBoxContainer.new()
	infinite_row.alignment = BoxContainer.ALIGNMENT_CENTER
	infinite_row.add_theme_constant_override("separation", 10)
	_content.add_child(infinite_row)
	_infinite_buttons.clear()
	for category in categories:
		var infinite_button: Button = Button.new()
		infinite_button.custom_minimum_size = Vector2(220.0, 54.0)
		UiTheme.apply_button(infinite_button, "secondary", 14)
		infinite_button.pressed.connect(_on_infinite_pressed.bind(category))
		infinite_row.add_child(infinite_button)
		_infinite_buttons[category] = infinite_button

	# --- Ramos de regra (3 colunas) ---
	_content.add_child(_make_section_title("Ramos de Regra (moedas, custo crescente por regra comprada)"))
	var branches_row: HBoxContainer = HBoxContainer.new()
	branches_row.add_theme_constant_override("separation", 12)
	_content.add_child(branches_row)
	for branch in GameManager.get_branch_order():
		var column: VBoxContainer = VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 6)
		branches_row.add_child(column)
		var title: Label = Label.new()
		title.text = str(BRANCH_TITLES.get(branch, branch.capitalize()))
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 17)
		title.add_theme_color_override("font_color", UiTheme.BRASS)
		column.add_child(title)
		for branch_skill in GameManager.get_branch_nodes(branch):
			var branch_node: SkillNode = SKILL_NODE_SCENE.instantiate() as SkillNode
			branch_node.custom_minimum_size = Vector2(360.0, 78.0)
			column.add_child(branch_node)
			branch_node.setup(branch_skill)
			branch_node.purchase_requested.connect(_on_purchase_requested)
			_nodes_by_id[branch_skill.id] = branch_node

func _make_section_title(text: String) -> HBoxContainer:
	return UiTheme.section_header(text)


## Janela, cabeçalho em chips, legenda de estados e painel de detalhe
## (passar o mouse/foco num nó mostra a ficha dele no rodapé).
func _apply_theme() -> void:
	var window: PanelContainer = $Window
	window.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.PANEL, UiTheme.LINE, 18))
	var title: Label = $Window/Margin/VBox/Header/Title
	title.text = "Árvore de Habilidades"
	UiTheme.style_title(title, 26)
	for chip in [_coins_label, _conductor_label, _points_label]:
		chip.add_theme_stylebox_override("normal", UiTheme.chip_style())
		chip.add_theme_color_override("font_color", UiTheme.PAPER)
		chip.add_theme_font_size_override("font_size", 14)
	UiTheme.apply_button($Window/Margin/VBox/Header/CloseButton, "ghost", 15)
	UiTheme.apply_button(_respec_button, "secondary", 14)
	UiTheme.style_body(_foundation_label, 13, UiTheme.PAPER_DIM)
	var hint: Label = $Window/Margin/VBox/Hint
	hint.visible = false
	var legend := HBoxContainer.new()
	legend.name = "Legend"
	legend.add_theme_constant_override("separation", 18)
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for entry in [["Disponível", UiTheme.BRASS], ["Desbloqueado", UiTheme.SIGNAL], ["Sem moedas", UiTheme.DANGER], ["Bloqueado (boss/nível/pré-requisito)", UiTheme.PAPER_FAINT]]:
		var item := Label.new()
		item.text = "● " + str(entry[0])
		item.add_theme_font_size_override("font_size", 12)
		item.add_theme_color_override("font_color", entry[1])
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		legend.add_child(item)
	var legend_note := Label.new()
	legend_note.text = "— passe o mouse num nó para ver a ficha"
	legend_note.add_theme_font_size_override("font_size", 12)
	legend_note.add_theme_color_override("font_color", UiTheme.PAPER_FAINT)
	legend_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.add_child(legend_note)
	var vbox_legend: VBoxContainer = $Window/Margin/VBox
	vbox_legend.add_child(legend)
	vbox_legend.move_child(legend, hint.get_index() + 1)
	_detail_label = Label.new()
	_detail_label.name = "DetailLabel"
	_detail_label.text = "Selecione um nó para ver detalhes, custo e efeito."
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_label.custom_minimum_size = Vector2(0, 40)
	_detail_label.add_theme_stylebox_override("normal", UiTheme.card_style(UiTheme.PANEL_SOFT, UiTheme.LINE, 12))
	UiTheme.style_body(_detail_label, 13, UiTheme.PAPER)
	var vbox: VBoxContainer = $Window/Margin/VBox
	vbox.add_child(_detail_label)
	vbox.move_child(_detail_label, vbox.get_child_count() - 2)


func _show_detail(skill: SkillData) -> void:
	if _detail_label == null or skill == null:
		return
	var node: SkillNode = _nodes_by_id.get(skill.id) as SkillNode
	_detail_label.text = node.tooltip_text if node != null and node.tooltip_text != "" else skill.nome


func _make_placeholder(size: Vector2) -> Control:
	var placeholder: Control = Control.new()
	placeholder.custom_minimum_size = size
	placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return placeholder


func _refresh_all() -> void:
	_coins_label.text = "Moedas: %d" % GameManager.coins
	_conductor_label.text = "Condutor: Nv. %d (%d/%d XP)" % [
		GameManager.conductor_level,
		GameManager.conductor_xp,
		GameManager.get_conductor_xp_required(),
	]
	_points_label.text = "Desconto: %d%% · Assentos: %d" % [roundi(GameManager.get_conductor_discount() * 100.0), GameManager.get_base_seat_capacity()]
	var rank_summary: Array[String] = []
	for category in GameManager.get_category_order():
		rank_summary.append("%s %d" % [str(CATEGORY_TITLES.get(category, category)), GameManager.get_indicator_rank(category)])
	_foundation_label.text = "Assentos base: %d (%s)" % [GameManager.get_base_seat_capacity(), " · ".join(rank_summary)]
	_respec_button.disabled = GameManager.get_foundation_points_total() <= 0 and GameManager.get_wagon_count() <= 0
	_respec_button.text = "Respec (grátis)" if not GameManager.respec_free_used else "Respec (90%)"
	for category in _infinite_buttons.keys():
		var infinite_button: Button = _infinite_buttons[category] as Button
		if infinite_button != null:
			infinite_button.text = "%s Infinito Nv. %d\n%d moedas" % [
				str(CATEGORY_TITLES.get(category, category)),
				GameManager.get_infinite_level(category),
				GameManager.get_infinite_cost(category),
			]
			infinite_button.disabled = GameManager.coins < GameManager.get_infinite_cost(category)
	_refresh_line_silhouettes()
	for skill_id in _nodes_by_id.keys():
		var node: SkillNode = _nodes_by_id[skill_id] as SkillNode
		if node != null:
			node.refresh_skill(GameManager.is_skill_unlocked(skill_id))
			if not node.has_meta("detail_connected"):
				node.set_meta("detail_connected", true)
				var skill_ref: SkillData = GameManager.skills_by_id.get(skill_id) as SkillData
				node.mouse_entered.connect(_show_detail.bind(skill_ref))
				node.focus_entered.connect(_show_detail.bind(skill_ref))


func _refresh_line_silhouettes() -> void:
	for skill_id in _line_silhouette_labels.keys():
		var label: Label = _line_silhouette_labels[skill_id] as Label
		var skill: SkillData = GameManager.skills_by_id.get(skill_id) as SkillData
		if label == null or skill == null:
			continue
		var tier: int = skill.tier_desbloqueado
		var gain: int = GameManager.get_tier_ticket_gain_percent(tier)
		var names: Array[String] = GameManager.get_passenger_names_for_tier(tier)
		if GameManager.is_tier_unlocked(tier):
			label.text = "+%d%% bilhetes · %s" % [gain, " · ".join(names)]
			label.add_theme_color_override("font_color", Color(0.62, 1.0, 0.68, 0.95))
		else:
			var silhouettes: Array[String] = []
			for _i in names.size():
				silhouettes.append("???")
			label.text = "+%d%% bilhetes · %s" % [gain, " · ".join(silhouettes)]
			label.add_theme_color_override("font_color", Color(0.72, 0.78, 0.9, 0.85))


func _on_state_changed(_value: Variant = null) -> void:
	_refresh_all()


func _on_conductor_changed(_level: int, _xp: int) -> void:
	_refresh_all()


func _on_purchase_requested(skill: SkillData) -> void:
	if skill == null:
		return
	var bought: bool = GameManager.purchase_skill(skill)
	if not bought:
		var node: SkillNode = _nodes_by_id.get(skill.id) as SkillNode
		if node != null:
			node.play_deny_feedback()
	_refresh_all()


func _on_infinite_pressed(category: String) -> void:
	GameManager.buy_infinite(category)
	_refresh_all()


func _on_respec_pressed() -> void:
	GameManager.respec_ranks()
	_refresh_all()


func _on_close_pressed() -> void:
	close()
	closed.emit()
