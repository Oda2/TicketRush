class_name PassiveChoice
extends CanvasLayer
## Escolha de carta no level up: 3 cartas visuais com raridade
## (Normal/Rara/Épica/Lendária/Mítica), revelação em flip sequencial,
## moldura/partículas/som por raridade, trava de 1 carta no reroll.

signal passive_selected(passive: PassiveData)
signal reroll_requested(locked: PassiveData)

const RARITY_LABELS: Dictionary = {
	"normal": "NORMAL",
	"rara": "RARA",
	"epica": "ÉPICA",
	"lendaria": "LENDÁRIA",
	"mitica": "MÍTICA",
}
const RARITY_COLORS: Dictionary = {
	"normal": Color(0.62, 0.68, 0.78),
	"rara": Color(0.35, 0.62, 1.0),
	"epica": Color(0.72, 0.42, 1.0),
	"lendaria": Color(1.0, 0.78, 0.25),
	"mitica": Color(1.0, 0.45, 0.85),
}
const RARITY_ICONS: Dictionary = {
	"normal": "◆", "rara": "◆◆", "epica": "★", "lendaria": "★★", "mitica": "✦✦✦",
}
const RARITY_SFX: Dictionary = {
	"normal": "click", "rara": "coin", "epica": "unlock",
	"lendaria": "levelup", "mitica": "boss",
}
const CARD_SIZE: Vector2 = Vector2(240, 340)

@onready var _title: Label = $Root/Center/Panel/Margin/VBox/Title
@onready var _dimmer: ColorRect = $Root/Dimmer
@onready var _option_buttons: Array[Button] = [
	$Root/Center/Panel/Margin/VBox/Options/Option1,
	$Root/Center/Panel/Margin/VBox/Options/Option2,
	$Root/Center/Panel/Margin/VBox/Options/Option3,
]

var _current_options: Array[PassiveData] = []
var current_level: int = 1
var _reroll_button: Button
var _info_label: Label
var _locked_index: int = -1
var _card_fronts: Array[Control] = []
var _card_backs: Array[Label] = []
var _card_particles: Array[CPUParticles2D] = []
var _lock_checks: Array[CheckBox] = []
var _reveal_tween: Tween
var _anim_time: float = 0.0


func _ready() -> void:
	for index in _option_buttons.size():
		var button: Button = _option_buttons[index]
		button.custom_minimum_size = CARD_SIZE
		button.text = ""
		button.pressed.connect(_on_option_pressed.bind(index))
		button.mouse_entered.connect(_on_card_hover.bind(index, true))
		button.mouse_exited.connect(_on_card_hover.bind(index, false))
		_build_card_children(button, index)
	_reroll_button = Button.new()
	_reroll_button.pressed.connect(_on_reroll_pressed)
	$Root/Center/Panel/Margin/VBox.add_child(_reroll_button)
	_info_label = Label.new()
	_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_label.add_theme_font_size_override("font_size", 14)
	_info_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	$Root/Center/Panel/Margin/VBox.add_child(_info_label)


func _process(delta: float) -> void:
	if not visible or Settings.reduce_animations:
		return
	_anim_time += delta
	for index in _current_options.size():
		var rarity: String = _current_options[index].raridade
		var button: Button = _option_buttons[index]
		if rarity == "mitica":
			var hue: float = fmod(_anim_time * 0.35, 1.0)
			_apply_frame(button, Color.from_hsv(hue, 0.75, 1.0), 5)
		elif rarity == "lendaria":
			var pulse: float = 0.5 + 0.5 * sin(_anim_time * 3.0)
			_apply_frame(button, (RARITY_COLORS["lendaria"] as Color).lightened(pulse * 0.35), 4)
		elif rarity == "epica":
			var pulse: float = 0.5 + 0.5 * sin(_anim_time * 2.0)
			_apply_frame(button, (RARITY_COLORS["epica"] as Color).lightened(pulse * 0.2), 3)


## Exibe as cartas sorteadas para o nível alcançado, com flip sequencial.
func show_choice(options: Array[PassiveData], new_level: int) -> void:
	_current_options = options
	current_level = new_level
	_locked_index = -1
	_title.text = "Nível %d — Escolha uma carta" % new_level
	var has_mythic: bool = false
	for index in _option_buttons.size():
		var button: Button = _option_buttons[index]
		button.scale = Vector2.ONE
		button.modulate = Color.WHITE
		if index < options.size():
			var passive: PassiveData = options[index]
			if passive.raridade == "mitica":
				has_mythic = true
			button.visible = true
			button.disabled = false
			_fill_card(index, passive)
		else:
			button.visible = false
	_dimmer.color = Color(0.01, 0.01, 0.04, 0.94) if has_mythic else Color(0.02, 0.03, 0.06, 0.82)
	refresh_reroll_button()
	visible = true
	_reveal_cards()


func refresh_reroll_button() -> void:
	if _reroll_button == null:
		return
	var locked: bool = _locked_index >= 0
	var cost: int = GameManager.get_passive_reroll_cost(locked)
	var suffix: String = " (carta travada)" if locked else ""
	_reroll_button.text = "Reroll das cartas (%d moedas)%s" % [cost, suffix]
	_reroll_button.disabled = GameManager.coins < cost
	_info_label.text = "Fragmentos: %d · Pity: Épica %d/%d · Lendária %d/%d · Mítica %d/%d" % [
		GameManager.card_fragments,
		GameManager.card_pity_epic, GameManager.balance.card_pity_epic_slots,
		GameManager.card_pity_legendary, GameManager.balance.card_pity_legendary_slots,
		GameManager.card_pity_mythic, GameManager.balance.card_pity_mythic_hard_slots,
	]


## Fecha a tela de escolha.
func hide_choice() -> void:
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	visible = false
	_current_options.clear()
	_locked_index = -1


func get_locked_passive() -> PassiveData:
	if _locked_index >= 0 and _locked_index < _current_options.size():
		return _current_options[_locked_index]
	return null


func _build_card_children(button: Button, index: int) -> void:
	var back := Label.new()
	back.text = "?\n🚂"
	back.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	back.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	back.add_theme_font_size_override("font_size", 64)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(back)
	_card_backs.append(back)

	var front := VBoxContainer.new()
	front.set_anchors_preset(Control.PRESET_FULL_RECT)
	front.offset_left = 16
	front.offset_top = 14
	front.offset_right = -16
	front.offset_bottom = -44
	front.add_theme_constant_override("separation", 8)
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(front)
	_card_fronts.append(front)

	var particles := CPUParticles2D.new()
	particles.position = CARD_SIZE * 0.5
	particles.emitting = false
	particles.amount = 24
	particles.lifetime = 0.9
	particles.direction = Vector2(0, -1)
	particles.spread = 180.0
	particles.initial_velocity_min = 30.0
	particles.initial_velocity_max = 90.0
	particles.scale_amount_min = 2.0
	particles.scale_amount_max = 4.0
	button.add_child(particles)
	_card_particles.append(particles)

	var lock := CheckBox.new()
	lock.text = "Travar"
	lock.position = Vector2(14, CARD_SIZE.y - 38)
	lock.add_theme_font_size_override("font_size", 14)
	lock.toggled.connect(_on_lock_toggled.bind(index))
	button.add_child(lock)
	_lock_checks.append(lock)


func _fill_card(index: int, passive: PassiveData) -> void:
	var button: Button = _option_buttons[index]
	var color: Color = RARITY_COLORS.get(passive.raridade, Color.WHITE) as Color
	var border: int = 2 + maxi(0, GameManager.CARD_RARITIES.find(passive.raridade))
	_apply_frame(button, color, border)
	var front: Control = _card_fronts[index]
	for child in front.get_children():
		front.remove_child(child)
		child.queue_free()

	var rarity_label := _make_label("%s %s" % [
		str(RARITY_ICONS.get(passive.raridade, "◆")),
		str(RARITY_LABELS.get(passive.raridade, passive.raridade.to_upper())),
	], 17, color)
	front.add_child(rarity_label)

	if passive.icone != null:
		var icon := TextureRect.new()
		icon.texture = passive.icone
		icon.custom_minimum_size = Vector2(84, 84)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		front.add_child(icon)

	front.add_child(_make_label(passive.nome, 24, Color.WHITE))
	var desc := _make_label(passive.descricao, 16, Color(1, 1, 1, 0.92))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	front.add_child(desc)

	var footer_text: String
	if passive.tipo == "regra":
		footer_text = "⚙ Carta de regra"
	else:
		var stacks: int = int(GameManager.active_passives.get(passive.id, 0))
		var next_pct: int = int(round(GameManager.get_next_stack_effect(passive) * 100.0))
		footer_text = "Você tem ×%d → próximo +%d%%" % [stacks, next_pct]
	var footer := _make_label(footer_text, 15, color.lightened(0.25))
	front.add_child(footer)

	_lock_checks[index].set_pressed_no_signal(false)
	_card_particles[index].emitting = false
	_card_particles[index].color = color
	var amount_by_rarity: Dictionary = {"normal": 0, "rara": 10, "epica": 22, "lendaria": 36, "mitica": 60}
	_card_particles[index].amount = int(float(amount_by_rarity.get(passive.raridade, 0)) * Settings.get_particle_multiplier())


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _apply_frame(button: Button, color: Color, border_width: int) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.09, 0.11, 0.17, 0.99).lerp(color, 0.10 if state == "hover" else 0.05)
		style.border_color = color
		style.set_border_width_all(border_width)
		style.set_corner_radius_all(18)
		button.add_theme_stylebox_override(state, style)


func _reveal_cards() -> void:
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	for index in _current_options.size():
		_card_fronts[index].visible = Settings.reduce_animations
		_card_backs[index].visible = not Settings.reduce_animations
		_option_buttons[index].pivot_offset = CARD_SIZE * 0.5
	if Settings.reduce_animations:
		for index in _current_options.size():
			_on_card_revealed(index)
		return
	_reveal_tween = create_tween()
	for index in _current_options.size():
		var button: Button = _option_buttons[index]
		var is_mythic: bool = _current_options[index].raridade == "mitica"
		if is_mythic:
			_reveal_tween.tween_interval(0.5)
		_reveal_tween.tween_callback(func() -> void: button.scale = Vector2(1.12, 1.12) if is_mythic else Vector2.ONE)
		_reveal_tween.tween_property(button, "scale:x", 0.0, 0.14)
		_reveal_tween.tween_callback(_swap_card_face.bind(index))
		_reveal_tween.tween_property(button, "scale:x", 1.12 if is_mythic else 1.0, 0.14)
		_reveal_tween.tween_interval(0.15)


func _swap_card_face(index: int) -> void:
	_card_backs[index].visible = false
	_card_fronts[index].visible = true
	_on_card_revealed(index)


func _on_card_revealed(index: int) -> void:
	var rarity: String = _current_options[index].raridade
	AudioManager.play_sfx(str(RARITY_SFX.get(rarity, "click")), -4.0 if rarity == "normal" else 0.0)
	if _card_particles[index].amount > 0:
		_card_particles[index].restart()


func _on_card_hover(index: int, entered: bool) -> void:
	if Settings.reduce_animations:
		return
	for i in _current_options.size():
		var button: Button = _option_buttons[i]
		var base: float = 1.12 if _current_options[i].raridade == "mitica" else 1.0
		if entered and i == index:
			button.scale = Vector2.ONE * base * 1.05
			button.modulate = Color.WHITE
		elif entered:
			button.scale = Vector2.ONE * base
			button.modulate = Color(0.72, 0.72, 0.78)
		else:
			button.scale = Vector2.ONE * base
			button.modulate = Color.WHITE


func _on_lock_toggled(pressed: bool, index: int) -> void:
	if pressed:
		_locked_index = index
		for i in _lock_checks.size():
			if i != index:
				_lock_checks[i].set_pressed_no_signal(false)
	elif _locked_index == index:
		_locked_index = -1
	refresh_reroll_button()


func _on_reroll_pressed() -> void:
	reroll_requested.emit(get_locked_passive())


func _on_option_pressed(index: int) -> void:
	if index < 0 or index >= _current_options.size():
		return
	passive_selected.emit(_current_options[index])
