class_name OfflineCollection
extends CanvasLayer
## Tela "Enquanto você estava fora": coleta de bilhetes gerados offline.

signal collect_requested

@onready var _reward_label: Label = $Root/Center/Panel/Margin/VBox/RewardLabel
@onready var _collect_button: Button = $Root/Center/Panel/Margin/VBox/CollectButton


func _ready() -> void:
	visible = false
	_collect_button.pressed.connect(_on_collect_pressed)


func show_offline(tickets: int, coins: int) -> void:
	_reward_label.text = "Seus condutores geraram %d bilhetes.\nIsso equivale a %d moedas." % [tickets, coins]
	visible = true


func hide_offline() -> void:
	visible = false


func _on_collect_pressed() -> void:
	collect_requested.emit()
