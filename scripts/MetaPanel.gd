class_name MetaPanel
extends Control
## Meta-árvore pós-prestígio: gasta Selos em bônus permanentes.

const KEYS: Array[String] = ["renda", "pontos", "condutor", "offline"]
const LABELS: Dictionary = {
	"renda": "Renda +5%",
	"pontos": "+1 ponto de especialização",
	"condutor": "+1 nível de Condutor",
	"offline": "Offline +25%",
}

@onready var _buttons: Dictionary = {
	"renda": $Center/Panel/Margin/VBox/RendaButton,
	"pontos": $Center/Panel/Margin/VBox/PontosButton,
	"condutor": $Center/Panel/Margin/VBox/CondutorButton,
	"offline": $Center/Panel/Margin/VBox/OfflineButton,
}
@onready var _seals_label: Label = $Center/Panel/Margin/VBox/SealsLabel
@onready var _close_button: Button = $Center/Panel/Margin/VBox/CloseButton


func _ready() -> void:
	visible = false
	_close_button.pressed.connect(hide_panel)
	for key in KEYS:
		(_buttons[key] as Button).pressed.connect(_on_buy_pressed.bind(key))


func show_panel() -> void:
	refresh()
	visible = true


func hide_panel() -> void:
	visible = false


func refresh() -> void:
	_seals_label.text = "Selos: %d" % GameManager.seals
	for key in KEYS:
		var button: Button = _buttons[key] as Button
		var level: int = GameManager.get_meta_level(key)
		var cost: int = GameManager.get_meta_upgrade_cost(key)
		button.text = "%s (Nv. %d) — %d Selo(s)" % [str(LABELS[key]), level, cost]
		button.disabled = GameManager.seals < cost


func _on_buy_pressed(key: String) -> void:
	if GameManager.buy_meta_upgrade(key):
		refresh()
