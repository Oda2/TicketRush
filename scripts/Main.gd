extends Node2D
## Main: orquestra a cena principal (Station, Train, HUD e SkillTree).
## Fluxo: station_ended -> GameManager.end_station() -> pequena pausa -> próxima estação.

## Tempo entre o fim de uma estação e o início da próxima (para o som/feedback).
const RESTART_DELAY: float = 0.75

@onready var _station: Station = $Station
@onready var _train: Train = $Train
@onready var _hud: HUD = $HUD
@onready var _skill_tree: SkillTree = $SkillTreeLayer/SkillTree


func _ready() -> void:
	_station.station_started.connect(_on_station_started)
	_station.station_time_changed.connect(_on_station_time_changed)
	_station.station_ended.connect(_on_station_ended)
	_station.passenger_boarded.connect(_on_passenger_boarded)
	_hud.skill_tree_requested.connect(_on_skill_tree_requested)
	_station.start_station()


func start_new_game() -> void:
	_reset_progress()
	_station.start_station()


func toggle_skill_tree() -> void:
	if _skill_tree.visible:
		_skill_tree.close()
	else:
		_skill_tree.open()


func pause_game(paused: bool) -> void:
	get_tree().paused = paused


func _reset_progress() -> void:
	GameManager.reset_progress()
	SaveSystem.delete_save()
	_station.clear_passengers()
	_hud._refresh_all()
	_hud.update_station_timer(0.0, 0.0)


func _on_station_started(duration_total: float) -> void:
	_hud.update_station_timer(duration_total, duration_total)


func _on_station_time_changed(time_left: float, time_total: float) -> void:
	_hud.update_station_timer(time_left, time_total)


func _on_station_ended() -> void:
	GameManager.end_station()
	_hud.update_station_timer(0.0, 0.0)
	# Espera um instante para o jogador perceber o fim da estação.
	await get_tree().create_timer(RESTART_DELAY).timeout
	_station.start_station()


func _on_passenger_boarded(bilhetes: int, _position: Vector2) -> void:
	_train.notify_boarding(bilhetes)


func _on_skill_tree_requested() -> void:
	_skill_tree.open()
