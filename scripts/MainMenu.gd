class_name MainMenu
extends CanvasLayer
## Menu principal: inicia uma estação ou abre a árvore de habilidades.
## Também exibe o progresso atual (moedas, nível e estações concluídas).

signal start_game_requested
signal skills_requested

@onready var _coins_label: Label = $Root/Center/Panel/Margin/VBox/Stats/CoinsLabel
@onready var _level_label: Label = $Root/Center/Panel/Margin/VBox/Stats/LevelLabel
@onready var _stations_label: Label = $Root/Center/Panel/Margin/VBox/Stats/StationsLabel
@onready var _start_button: Button = $Root/Center/Panel/Margin/VBox/StartButton
@onready var _skills_button: Button = $Root/Center/Panel/Margin/VBox/SkillsButton
@onready var _reset_button: Button = $Root/Center/Panel/Margin/VBox/ResetButton
@onready var _reset_dialog: ConfirmationDialog = $ResetDialog


func _ready() -> void:
	GameManager.coins_changed.connect(_on_progress_changed)
	GameManager.level_changed.connect(_on_progress_changed)
	_start_button.pressed.connect(_on_start_button_pressed)
	_skills_button.pressed.connect(_on_skills_button_pressed)
	_reset_button.pressed.connect(_on_reset_button_pressed)
	_reset_dialog.confirmed.connect(_on_reset_confirmed)
	refresh()


## Atualiza os indicadores de progresso exibidos no menu.
func refresh() -> void:
	_coins_label.text = "Moedas: %d" % GameManager.coins
	_level_label.text = "Nível: %d" % GameManager.level
	_stations_label.text = "Estações: %d" % GameManager.stations_completed


func _on_progress_changed(_value: int) -> void:
	refresh()


func _on_start_button_pressed() -> void:
	start_game_requested.emit()


func _on_skills_button_pressed() -> void:
	skills_requested.emit()


func _on_reset_button_pressed() -> void:
	_reset_dialog.popup_centered()


func _on_reset_confirmed() -> void:
	GameManager.reset_progress()
	SaveSystem.delete_save()
	refresh()
