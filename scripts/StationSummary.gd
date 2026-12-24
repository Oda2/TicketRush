class_name StationSummary
extends CanvasLayer
## Resumo exibido ao final de cada estação, antes de escolher a próxima ação.
## Permite iniciar a próxima estação sem passar pelo menu principal.

signal next_station_requested
signal menu_requested

@onready var _title: Label = $Root/Center/Panel/Margin/VBox/Title
@onready var _tickets_label: Label = $Root/Center/Panel/Margin/VBox/Stats/TicketsLabel
@onready var _coins_label: Label = $Root/Center/Panel/Margin/VBox/Stats/CoinsLabel
@onready var _level_label: Label = $Root/Center/Panel/Margin/VBox/Stats/LevelLabel
@onready var _conductor_label: Label = $Root/Center/Panel/Margin/VBox/Stats/ConductorLabel
@onready var _total_label: Label = $Root/Center/Panel/Margin/VBox/Stats/TotalLabel
@onready var _next_station_button: Button = $Root/Center/Panel/Margin/VBox/Buttons/NextStationButton
@onready var _menu_button: Button = $Root/Center/Panel/Margin/VBox/Buttons/MenuButton


func _ready() -> void:
	_next_station_button.pressed.connect(_on_next_station_pressed)
	_menu_button.pressed.connect(_on_menu_pressed)


## Preenche e exibe o resumo da estação concluída.
func show_summary(station_number: int, tickets: int, coins_earned: int, level_reached: int, total_coins: int) -> void:
	_title.text = "Estação %d concluída" % station_number
	_tickets_label.text = "Bilhetes embarcados: %d" % tickets
	_coins_label.text = "Moedas ganhas: %d" % coins_earned
	_level_label.text = "Nível da run: %d" % level_reached
	_conductor_label.text = "Condutor: Nv. %d (%d/%d XP)" % [
		GameManager.conductor_level,
		GameManager.conductor_xp,
		GameManager.get_conductor_xp_required(),
	]
	_total_label.text = "Moedas totais: %d" % total_coins
	visible = true


func hide_summary() -> void:
	visible = false


func _on_next_station_pressed() -> void:
	next_station_requested.emit()


func _on_menu_pressed() -> void:
	menu_requested.emit()
