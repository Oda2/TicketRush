class_name UiTheme
extends RefCounted
## Tema visual compartilhado do TicketRush: estação ferroviária clássica.
## Tinta azul-marinho profunda, papel de bilhete creme, latão/âmbar para a
## ação principal, verde-sinal para progresso e vermelho para perigo.
## Só apresentação: nenhum estado de jogo mora aqui.

const INK := Color(0.043, 0.075, 0.114, 1.0) # fundo mais profundo
const PANEL := Color(0.075, 0.118, 0.176, 0.97)
const PANEL_RAISED := Color(0.106, 0.161, 0.235, 1.0)
const PANEL_SOFT := Color(0.13, 0.19, 0.27, 0.85)
const LINE := Color(0.98, 0.78, 0.42, 0.35) # fio de latão
const LINE_SOFT := Color(0.62, 0.72, 0.86, 0.22)
const PAPER := Color(0.98, 0.94, 0.85, 1.0) # texto principal (papel de bilhete)
const PAPER_DIM := Color(0.82, 0.85, 0.9, 0.82)
const PAPER_FAINT := Color(0.68, 0.74, 0.84, 0.75)
const BRASS := Color(0.98, 0.72, 0.25, 1.0) # ação principal
const BRASS_HOVER := Color(1.0, 0.8, 0.38, 1.0)
const BRASS_PRESSED := Color(0.9, 0.62, 0.18, 1.0)
const BRASS_TEXT := Color(0.16, 0.1, 0.02, 1.0)
const SIGNAL := Color(0.25, 0.85, 0.55, 1.0) # verde de sinal / desbloqueado
const SIGNAL_DIM := Color(0.16, 0.45, 0.32, 1.0)
const DANGER := Color(0.92, 0.36, 0.32, 1.0)
const DANGER_PANEL := Color(0.24, 0.09, 0.1, 0.9)
const TEAL := Color(0.16, 0.62, 0.66, 1.0)

const CATEGORY_COLORS: Dictionary = {
	"forca": Color(0.95, 0.45, 0.35),
	"raio": Color(0.98, 0.78, 0.3),
	"tempo": Color(0.35, 0.75, 0.95),
	"valor": Color(0.45, 0.9, 0.55),
	"fluxo": Color(0.72, 0.55, 0.98),
}


static func category_color(category: String) -> Color:
	return CATEGORY_COLORS.get(category, BRASS)


static func panel_style(bg: Color = PANEL, border: Color = LINE, radius: int = 20) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 18
	style.shadow_offset = Vector2(0, 6)
	return style


static func card_style(bg: Color = PANEL_RAISED, border: Color = LINE_SOFT, radius: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0, 0, 0, 0.3)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 3)
	return style


static func chip_style(border: Color = LINE_SOFT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.09, 0.14, 0.85)
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(999)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style


## variant: "primary" (latão), "secondary" (tinta com fio), "ghost"
## (transparente) ou "danger".
static func apply_button(button: Button, variant: String = "secondary", font_size: int = 16) -> void:
	var normal := StyleBoxFlat.new()
	var hover := StyleBoxFlat.new()
	var pressed := StyleBoxFlat.new()
	var disabled := StyleBoxFlat.new()
	var focus := StyleBoxFlat.new()
	for style in [normal, hover, pressed, disabled, focus]:
		style.set_corner_radius_all(13)
		style.content_margin_left = 16
		style.content_margin_right = 16
		style.content_margin_top = 8
		style.content_margin_bottom = 8
	var text_color := PAPER
	var hover_text := PAPER
	var disabled_text := Color(0.62, 0.67, 0.76, 0.65)
	match variant:
		"primary":
			normal.bg_color = BRASS
			normal.border_color = Color(1, 0.88, 0.55, 0.9)
			hover.bg_color = BRASS_HOVER
			pressed.bg_color = BRASS_PRESSED
			disabled.bg_color = Color(0.35, 0.3, 0.2, 0.7)
			text_color = BRASS_TEXT
			hover_text = BRASS_TEXT
			normal.shadow_color = Color(0.98, 0.66, 0.15, 0.35)
			normal.shadow_size = 14
			normal.shadow_offset = Vector2(0, 4)
		"ghost":
			normal.bg_color = Color(1, 1, 1, 0.04)
			normal.border_color = LINE_SOFT
			hover.bg_color = Color(1, 1, 1, 0.1)
			pressed.bg_color = Color(1, 1, 1, 0.16)
			disabled.bg_color = Color(1, 1, 1, 0.02)
			text_color = PAPER_DIM
		"danger":
			normal.bg_color = Color(0.42, 0.13, 0.13, 0.95)
			normal.border_color = Color(0.92, 0.36, 0.32, 0.7)
			hover.bg_color = Color(0.55, 0.17, 0.16, 1)
			pressed.bg_color = Color(0.34, 0.1, 0.1, 1)
			disabled.bg_color = Color(0.2, 0.1, 0.1, 0.6)
			text_color = Color(1, 0.88, 0.85)
		_: # secondary
			normal.bg_color = PANEL_RAISED
			normal.border_color = LINE
			hover.bg_color = Color(0.15, 0.22, 0.32, 1)
			pressed.bg_color = Color(0.08, 0.13, 0.2, 1)
			disabled.bg_color = Color(0.07, 0.1, 0.15, 0.7)
	normal.set_border_width_all(1)
	hover.border_color = normal.border_color
	hover.set_border_width_all(1)
	pressed.border_color = normal.border_color
	pressed.set_border_width_all(1)
	disabled.border_color = LINE_SOFT
	disabled.set_border_width_all(1)
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = BRASS
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", hover_text)
	button.add_theme_color_override("font_pressed_color", hover_text)
	button.add_theme_color_override("font_disabled_color", disabled_text)
	button.add_theme_color_override("font_focus_color", hover_text)
	button.add_theme_font_size_override("font_size", font_size)


static func style_title(label: Label, font_size: int) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", PAPER)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 3)


static func style_eyebrow(label: Label) -> void:
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", BRASS)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


static func style_body(label: Label, font_size: int = 14, color: Color = PAPER_DIM) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)


## Linha de seção: título em caixa alta com fio de latão à direita,
## como placa de plataforma.
static func section_header(text: String, accent: Color = BRASS) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := ColorRect.new()
	dot.color = accent
	dot.custom_minimum_size = Vector2(4, 20)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(dot)
	var label := Label.new()
	label.text = text.to_upper()
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", PAPER)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	var rule := HSeparator.new()
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rule_style := StyleBoxLine.new()
	rule_style.color = LINE
	rule_style.thickness = 1
	rule.add_theme_stylebox_override("separator", rule_style)
	row.add_child(rule)
	return row


## Picote de bilhete: linha tracejada fina para separar blocos.
static func ticket_rule() -> HSeparator:
	var rule := HSeparator.new()
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxLine.new()
	style.color = Color(0.98, 0.94, 0.85, 0.18)
	style.thickness = 1
	rule.add_theme_stylebox_override("separator", style)
	return rule


static func style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.05, 0.09, 0.14, 1)
	track.border_color = LINE_SOFT
	track.set_border_width_all(1)
	track.set_corner_radius_all(999)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := StyleBoxFlat.new()
	fill.bg_color = BRASS
	fill.set_corner_radius_all(999)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)


static func style_check(check: CheckBox) -> void:
	check.add_theme_color_override("font_color", PAPER)
	check.add_theme_color_override("font_hover_color", PAPER)
	check.add_theme_color_override("font_disabled_color", PAPER_FAINT)
	check.add_theme_font_size_override("font_size", 15)
	check.add_theme_color_override("checkbox_checked_color", BRASS)
	check.add_theme_color_override("checkbox_unchecked_color", PAPER_DIM)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1, 1, 1, 0.03)
	normal.border_color = LINE_SOFT
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 1, 1, 0.08)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.98, 0.72, 0.25, 0.14)
	pressed.border_color = LINE
	check.add_theme_stylebox_override("normal", normal)
	check.add_theme_stylebox_override("hover", hover)
	check.add_theme_stylebox_override("pressed", pressed)
	check.add_theme_stylebox_override("hover_pressed", pressed)
	check.add_theme_stylebox_override("disabled", normal)
	check.add_theme_stylebox_override("focus", pressed)


static func style_option(option: OptionButton) -> void:
	apply_button(option, "secondary", 15)
	option.alignment = HORIZONTAL_ALIGNMENT_LEFT
