extends Node2D
## Main: orquestra o menu principal, a estação, o trem, o HUD e a árvore de habilidades.
## Fluxo: menu (Iniciar Jogo / Habilidades) -> estação -> trem parte -> menu.

## Tempo entre o fim de uma estação e o início da saída do trem.
const RETURN_TO_MENU_DELAY: float = 0.35
## Duração das animações de entrada e saída do trem.
const TRAIN_ENTER_DURATION: float = 0.5
const TRAIN_LEAVE_DURATION: float = 0.6
## Posições do trem: no topo da tela (visível) e acima da tela (fora de cena).
const TRAIN_TOP_POSITION: Vector2 = Vector2(640, 190)
const TRAIN_HIDDEN_POSITION: Vector2 = Vector2(640, -240)

@onready var _station: Station = $Station
@onready var _train: Train = $Train
@onready var _hud: HUD = $HUD
@onready var _main_menu: MainMenu = $MainMenu
@onready var _skill_tree: SkillTree = $SkillTreeLayer/SkillTree

## Evita iniciar duas estações enquanto uma estação ou animação está em andamento.
var _game_active: bool = false


func _ready() -> void:
	_station.station_started.connect(_on_station_started)
	_station.station_time_changed.connect(_on_station_time_changed)
	_station.station_ended.connect(_on_station_ended)
	_station.passenger_boarded.connect(_on_passenger_boarded)
	_main_menu.start_game_requested.connect(_on_main_menu_start_requested)
	_main_menu.skills_requested.connect(_on_main_menu_skills_requested)
	_skill_tree.closed.connect(_on_skill_tree_closed)
	_show_main_menu()


## Volta para o menu principal, escondendo os elementos da estação.
func _show_main_menu() -> void:
	_game_active = false
	_station.visible = false
	_train.visible = false
	_train.position = TRAIN_HIDDEN_POSITION
	_hud.visible = false
	_main_menu.visible = true
	_main_menu.refresh()


## Inicia uma estação com o progresso atual (moedas, habilidades e save são preservados).
func start_run() -> void:
	if _game_active:
		return
	_game_active = true
	_main_menu.visible = false
	_station.visible = true
	_hud.visible = true
	_hud._refresh_all()
	_train.enter_station(TRAIN_TOP_POSITION, TRAIN_HIDDEN_POSITION, TRAIN_ENTER_DURATION)
	_station.start_station()


func _on_main_menu_start_requested() -> void:
	start_run()


func _on_main_menu_skills_requested() -> void:
	if _game_active:
		return
	_skill_tree.open()


func _on_skill_tree_closed() -> void:
	if not _game_active:
		_main_menu.refresh()


func _on_station_started(duration_total: float) -> void:
	_hud.update_station_timer(duration_total, duration_total)


func _on_station_time_changed(time_left: float, time_total: float) -> void:
	_hud.update_station_timer(time_left, time_total)


func _on_station_ended() -> void:
	_game_active = false
	GameManager.end_station()
	_hud.update_station_timer(0.0, 0.0)
	# Pequena pausa para o jogador perceber o fim da estação antes do trem partir.
	await get_tree().create_timer(RETURN_TO_MENU_DELAY).timeout
	await _train.leave_station(TRAIN_HIDDEN_POSITION, TRAIN_LEAVE_DURATION).finished
	_show_main_menu()


func _on_passenger_boarded(bilhetes: int, _position: Vector2) -> void:
	_train.notify_boarding(bilhetes)
