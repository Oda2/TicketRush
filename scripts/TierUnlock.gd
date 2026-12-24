class_name TierUnlock
extends CanvasLayer
## Modal de desbloqueio de novo tier de passageiro ("Novo passageiro na plataforma!").

signal continue_requested

const TIER_NAMES: Dictionary = {
	1: "Comum",
	2: "Regular",
	3: "Premium",
	4: "Elite",
	5: "Lendário",
}

@onready var _title: Label = $Root/Center/Panel/Margin/VBox/Title
@onready var _subtitle: Label = $Root/Center/Panel/Margin/VBox/Subtitle
@onready var _passengers_label: Label = $Root/Center/Panel/Margin/VBox/PassengersLabel
@onready var _continue_button: Button = $Root/Center/Panel/Margin/VBox/ContinueButton


func _ready() -> void:
	_continue_button.pressed.connect(_on_continue_pressed)


## Mostra o desbloqueio do tier informado com os nomes dos 5 passageiros.
func show_unlock(tier: int) -> void:
	var tier_name: String = str(TIER_NAMES.get(tier, "Tier %d" % tier))
	var names: Array[String] = GameManager.get_passenger_names_for_tier(tier)
	_title.text = "Novo passageiro na plataforma!"
	_subtitle.text = "Tier %d — Linha %s desbloqueada!" % [tier, tier_name]
	_passengers_label.text = "\n".join(names)
	visible = true


func hide_unlock() -> void:
	visible = false


func _on_continue_pressed() -> void:
	continue_requested.emit()
