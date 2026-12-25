class_name Tutorial
extends CanvasLayer
## Tutorial de primeira vez: cartão inferior não-modal com passos guiados
## pela ação real do jogador (Main controla a máquina de estados).
## Só os botões capturam clique; o resto da tela continua jogável.

signal skip_requested

var _title_label: Label
var _text_label: Label
var _step_label: Label


func _ready() -> void:
	layer = 55
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()


func show_step(titulo: String, texto: String, passo: int = 0, total: int = 0) -> void:
	_title_label.text = titulo
	_text_label.text = texto
	_step_label.text = "%d/%d" % [passo, total] if total > 0 else ""
	visible = true


func hide_tutorial() -> void:
	visible = false


func is_showing() -> bool:
	return visible


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var anchor := VBoxContainer.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anchor.offset_left = 240
	anchor.offset_right = -240
	anchor.offset_top = -150
	anchor.offset_bottom = -18
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(anchor)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.085, 0.11, 0.17, 0.96)
	style.border_color = Color(0.98, 0.75, 0.3, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	panel.add_theme_stylebox_override("panel", style)
	anchor.add_child(panel)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(header)

	_title_label = Label.new()
	_title_label.name = "TutorialTitle"
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_label)

	_step_label = Label.new()
	_step_label.name = "TutorialStep"
	_step_label.add_theme_font_size_override("font_size", 15)
	_step_label.modulate = Color(1, 1, 1, 0.65)
	header.add_child(_step_label)

	var skip_button := Button.new()
	skip_button.name = "TutorialSkipButton"
	skip_button.text = "Pular tutorial"
	skip_button.custom_minimum_size = Vector2(130, 36)
	skip_button.pressed.connect(func() -> void: skip_requested.emit())
	header.add_child(skip_button)

	_text_label = Label.new()
	_text_label.name = "TutorialText"
	_text_label.add_theme_font_size_override("font_size", 18)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_text_label)
