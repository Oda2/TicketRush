class_name HUD
extends CanvasLayer
## HUD: exibe moedas, bilhetes, XP, nível e o timer da estação.
## Escuta os sinais do GameManager (nunca altera o estado diretamente).
## O timer é atualizado pelo Main via update_station_timer().

signal pause_requested

@onready var _coins_label: Label = $Root/TopBar/Margin/Row/CoinsLabel
@onready var _tickets_label: Label = $Root/TopBar/Margin/Row/TicketsLabel
@onready var _seats_label: Label = $Root/TopBar/Margin/Row/SeatsLabel
@onready var _level_label: Label = $Root/TopBar/Margin/Row/LevelLabel
@onready var _xp_label: Label = $Root/TopBar/Margin/Row/XpLabel
@onready var _passives_label: Label = $Root/TopBar/Margin/Row/PassivesLabel
@onready var _combo_label: Label = $Root/TopBar/Margin/Row/ComboLabel
@onready var _conductor_label: Label = $Root/TopBar/Margin/Row/ConductorLabel
@onready var _station_timer: StationTimer = $Root/TopBar/Margin/Row/StationTimer
@onready var _pause_button: Button = $Root/TopBar/Margin/Row/PauseButton


func _ready() -> void:
	GameManager.coins_changed.connect(_on_coins_changed)
	GameManager.tickets_changed.connect(_on_tickets_changed)
	GameManager.xp_changed.connect(_on_xp_changed)
	GameManager.level_changed.connect(_on_level_changed)
	GameManager.passives_changed.connect(_refresh_passives)
	GameManager.seats_changed.connect(_on_seats_changed)
	GameManager.conductor_changed.connect(_on_conductor_changed)
	_pause_button.pressed.connect(func() -> void: pause_requested.emit())
	_refresh_all()


## Atualiza todos os labels com o estado atual do GameManager.
func _refresh_all() -> void:
	_on_coins_changed(GameManager.coins)
	_on_tickets_changed(GameManager.tickets)
	_on_level_changed(GameManager.level)
	_refresh_xp()
	_refresh_passives()
	_refresh_seats()
	_refresh_conductor()
	update_combo(0, 0.0)
	_station_timer.set_time(0.0, 0.0)


## Atualiza o widget de timer da estação (chamado pelo Main).
func update_station_timer(remaining: float, total: float) -> void:
	_station_timer.set_time(remaining, total)


## Atualiza o contador de combo (stacks e bônus percentual atual).
func update_combo(stacks: int, bonus: float) -> void:
	_combo_label.text = "Combo: +%d%% (%dx)" % [roundi(bonus * 100.0), stacks]


func _on_coins_changed(value: int) -> void:
	_coins_label.text = "Moedas: %d" % value


func _on_tickets_changed(value: int) -> void:
	_tickets_label.text = "Bilhetes: %d" % value


func _on_xp_changed(_value: int) -> void:
	_refresh_xp()


func _on_level_changed(value: int) -> void:
	_level_label.text = "Nível: %d" % value
	_refresh_xp()


func _refresh_xp() -> void:
	_xp_label.text = "XP: %d / %d" % [GameManager.xp, GameManager.get_xp_para_proximo_nivel()]


func _refresh_passives() -> void:
	_passives_label.text = "Passivas: %d" % GameManager.get_total_active_passives()
	_refresh_seats()


## Assentos ocupados/capacidade; boss fora do teto, Trem Infinito sem teto.
func update_seats(used: int, capacity: int) -> void:
	if GameManager.is_boss_station():
		_seats_label.text = "🚂 BOSS"
	elif capacity < 0:
		_seats_label.text = "🚂 %d/∞" % used
	else:
		_seats_label.text = "🚂 %d/%d" % [used, capacity]


func _refresh_seats() -> void:
	update_seats(GameManager.station_seats_used, GameManager.get_seat_capacity())


func _on_seats_changed(used: int, capacity: int) -> void:
	update_seats(used, capacity)


func _on_conductor_changed(_level: int, _xp: int) -> void:
	_refresh_conductor()


func _refresh_conductor() -> void:
	_conductor_label.text = "Condutor: Nv. %d" % GameManager.conductor_level
