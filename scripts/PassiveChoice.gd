class_name PassiveChoice
extends CanvasLayer
## Tela de escolha de habilidade passiva exibida a cada level up durante a estação.
## Mostra 3 opções (cards) e emite passive_selected com a PassiveData escolhida.

signal passive_selected(passive: PassiveData)
signal reroll_requested

const RARITY_LABELS: Dictionary = {
	"comum": "COMUM",
	"incomum": "INCOMUM",
	"raro": "RARO",
	"epico": "ÉPICO",
	"lendario": "LENDÁRIO",
	"regra": "CARTA DE REGRA",
}
const RARITY_COLORS: Dictionary = {
	"comum": Color(0.86, 0.88, 0.92),
	"incomum": Color(0.55, 0.92, 0.62),
	"raro": Color(0.5, 0.72, 1.0),
	"epico": Color(0.82, 0.58, 1.0),
	"lendario": Color(1.0, 0.8, 0.3),
	"regra": Color(1.0, 0.74, 0.32),
}

@onready var _title: Label = $Root/Center/Panel/Margin/VBox/Title
@onready var _option_buttons: Array[Button] = [
	$Root/Center/Panel/Margin/VBox/Options/Option1,
	$Root/Center/Panel/Margin/VBox/Options/Option2,
	$Root/Center/Panel/Margin/VBox/Options/Option3,
]

var _current_options: Array[PassiveData] = []
var current_level: int = 1
var _reroll_button: Button


func _ready() -> void:
	for index in _option_buttons.size():
		_option_buttons[index].pressed.connect(_on_option_pressed.bind(index))
	_reroll_button = Button.new()
	_reroll_button.pressed.connect(func() -> void: reroll_requested.emit())
	$Root/Center/Panel/Margin/VBox.add_child(_reroll_button)


## Exibe as opções sorteadas para o nível alcançado.
func show_choice(options: Array[PassiveData], new_level: int) -> void:
	_current_options = options
	current_level = new_level
	refresh_reroll_button()
	_title.text = "Nível %d — Escolha uma habilidade passiva" % new_level

	for index in _option_buttons.size():
		var button: Button = _option_buttons[index]
		if index < options.size():
			var passive: PassiveData = options[index]
			var rarity_label: String = str(RARITY_LABELS.get(passive.raridade, passive.raridade.to_upper()))
			var color: Color = RARITY_COLORS.get(passive.raridade, Color.WHITE) as Color
			button.visible = true
			button.text = "%s\n\n%s\n\n%s" % [rarity_label, passive.nome, passive.descricao]
			button.add_theme_color_override("font_color", color)
			button.add_theme_color_override("font_hover_color", color.lightened(0.2))
			button.add_theme_color_override("font_pressed_color", color)
		else:
			button.visible = false

	visible = true


func refresh_reroll_button() -> void:
	if _reroll_button == null:
		return
	var cost: int = GameManager.get_passive_reroll_cost()
	_reroll_button.text = "Reroll das cartas (%d moedas)" % cost
	_reroll_button.disabled = GameManager.coins < cost


## Fecha a tela de escolha.
func hide_choice() -> void:
	visible = false
	_current_options.clear()


func _on_option_pressed(index: int) -> void:
	if index < 0 or index >= _current_options.size():
		return
	passive_selected.emit(_current_options[index])
