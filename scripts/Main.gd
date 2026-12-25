extends Node2D
## Main: orquestra o menu principal, a estação, o trem, o HUD e a árvore de habilidades.
## Fluxo: menu (Iniciar Jogo / Habilidades) -> estação -> trem parte -> menu.

## Pausa entre o último embarque e o início da saída do trem.
const RETURN_TO_MENU_DELAY: float = 0.35
## Duração das animações de chegada e partida do trem.
const TRAIN_ENTER_DURATION: float = 0.9
const TRAIN_LEAVE_DURATION: float = 1.0
## Posições do trem: parado na estação, chegando pela esquerda e partindo
## pela direita (mesmo sentido da viagem).
const TRAIN_TOP_POSITION: Vector2 = Vector2(640, 190)
const TRAIN_ENTER_FROM_POSITION: Vector2 = Vector2(-220, 190)
const TRAIN_LEAVE_TO_POSITION: Vector2 = Vector2(1500, 190)
const TRAIN_HIDDEN_POSITION: Vector2 = TRAIN_ENTER_FROM_POSITION

@onready var _station: Station = $Station
@onready var _train: Train = $Train
@onready var _hud: HUD = $HUD
@onready var _main_menu: MainMenu = $MainMenu
@onready var _skill_tree: SkillTree = $SkillTreeLayer/SkillTree
@onready var _passive_choice: PassiveChoice = $PassiveChoice
@onready var _station_summary: StationSummary = $StationSummary
@onready var _tier_unlock: TierUnlock = $TierUnlock
@onready var _offline_collection: OfflineCollection = $OfflineCollection

## Evita iniciar duas estações enquanto uma estação ou animação está em andamento.
var _game_active: bool = false
## True entre o apito de fechamento e a saída do trem (sem modal de passiva).
var _station_closing: bool = false
## Níveis alcançados durante a estação que ainda precisam abrir a escolha de passiva.
var _pending_level_ups: Array[int] = []


func _ready() -> void:
	_station.station_started.connect(_on_station_started)
	_station.station_time_changed.connect(_on_station_time_changed)
	_station.station_closing.connect(_on_station_closing)
	_station.station_ended.connect(_on_station_ended)
	_station.passenger_boarded.connect(_on_passenger_boarded)
	_station.passenger_entered_train.connect(_on_passenger_entered_train)
	_main_menu.start_game_requested.connect(_on_main_menu_start_requested)
	_main_menu.skills_requested.connect(_on_main_menu_skills_requested)
	_skill_tree.closed.connect(_on_skill_tree_closed)
	_passive_choice.passive_selected.connect(_on_passive_selected)
	_passive_choice.reroll_requested.connect(_on_passive_reroll_requested)
	_station.combo_changed.connect(_on_station_combo_changed)
	_station_summary.next_station_requested.connect(_on_station_summary_next_requested)
	_station_summary.menu_requested.connect(_on_station_summary_menu_requested)
	_offline_collection.collect_requested.connect(_on_offline_collect_requested)
	GameManager.level_up_gained.connect(_on_level_up_gained)
	_show_main_menu()


## Volta para o menu principal, escondendo os elementos da estação.
func _show_main_menu() -> void:
	_game_active = false
	_station_closing = false
	_pending_level_ups.clear()
	_passive_choice.hide_choice()
	_station_summary.hide_summary()
	_tier_unlock.hide_unlock()
	_offline_collection.hide_offline()
	get_tree().paused = false
	_station.visible = false
	_train.visible = false
	_train.position = TRAIN_HIDDEN_POSITION
	_hud.visible = false
	_main_menu.visible = true
	_main_menu.refresh()
	if GameManager.pending_offline_tickets > 0:
		_offline_collection.show_offline(GameManager.pending_offline_tickets, roundi(float(GameManager.pending_offline_tickets) * GameManager.ticket_value))


## Inicia uma estação com o progresso atual (moedas, habilidades e save são preservados).
func start_run() -> void:
	if _game_active:
		return
	_game_active = true
	_station_closing = false
	_pending_level_ups.clear()
	_passive_choice.hide_choice()
	_station_summary.hide_summary()
	_tier_unlock.hide_unlock()
	_offline_collection.hide_offline()
	GameManager.start_run_state()
	_main_menu.visible = false
	_station.visible = true
	_hud.visible = true
	_hud._refresh_all()
	# Passageiros já esperam na plataforma; o trem chega e só então o
	# timer/cliques são liberados (a chegada não come tempo de jogo).
	_station.prepare_station()
	await _train.enter_station(TRAIN_TOP_POSITION, TRAIN_ENTER_FROM_POSITION, TRAIN_ENTER_DURATION).finished
	if not _game_active or _station_closing:
		return
	_station.begin_station()


func _on_main_menu_start_requested() -> void:
	start_run()


func _on_main_menu_skills_requested() -> void:
	if _game_active:
		return
	_skill_tree.open()


func _on_skill_tree_closed() -> void:
	if not _game_active:
		var unlocked: Array[int] = await _show_pending_tier_unlocks()
		_main_menu.refresh()
		if not unlocked.is_empty():
			_main_menu.show_album_for_tier(unlocked[unlocked.size() - 1])


func _show_pending_tier_unlocks() -> Array[int]:
	var unlocked: Array[int] = GameManager.take_pending_tier_unlocks()
	for tier in unlocked:
		_tier_unlock.show_unlock(tier)
		await _tier_unlock.continue_requested
		_tier_unlock.hide_unlock()
	return unlocked


func _on_offline_collect_requested() -> void:
	GameManager.collect_offline()
	_offline_collection.hide_offline()
	_main_menu.refresh()


func _on_station_started(duration_total: float) -> void:
	_hud.update_station_timer(duration_total, duration_total)


func _on_station_time_changed(time_left: float, time_total: float) -> void:
	_hud.update_station_timer(time_left, time_total)


## Apito de fechamento: a estação espera os embarcando entrarem. Fecha
## qualquer escolha de passiva pendente para a animação não ficar pausada.
func _on_station_closing() -> void:
	_station_closing = true
	_pending_level_ups.clear()
	_passive_choice.hide_choice()
	get_tree().paused = false
	_hud.update_station_timer(0.0, _station.tempo_total)


func _on_station_ended() -> void:
	# Todos que estavam embarcando já entraram: agora o trem pode sair.
	_game_active = false
	_pending_level_ups.clear()
	_passive_choice.hide_choice()
	get_tree().paused = false
	var tickets_estacao: int = GameManager.tickets
	var level_alcancado: int = GameManager.level
	var boss_won: bool = _station.is_boss_station() and _station.was_boss_defeated()
	var moedas_ganhas: int = GameManager.end_station(boss_won)
	_hud.update_station_timer(0.0, 0.0)
	# Pequena pausa para o jogador perceber o fim da estação antes do trem partir.
	await get_tree().create_timer(RETURN_TO_MENU_DELAY).timeout
	await _train.leave_station(TRAIN_LEAVE_TO_POSITION, TRAIN_LEAVE_DURATION).finished
	_station_closing = false
	_station.visible = false
	_hud.visible = false
	_train.visible = false
	await _show_pending_tier_unlocks()
	_station_summary.show_summary(
		GameManager.stations_completed,
		tickets_estacao,
		moedas_ganhas,
		level_alcancado,
		GameManager.coins
	)


func _on_station_summary_next_requested() -> void:
	_station_summary.hide_summary()
	start_run()


func _on_station_summary_menu_requested() -> void:
	_station_summary.hide_summary()
	_show_main_menu()


func _on_station_combo_changed(stacks: int, bonus: float) -> void:
	_hud.update_combo(stacks, bonus)


func _on_passenger_boarded(bilhetes: int, _position: Vector2) -> void:
	_train.notify_boarding(bilhetes)


func _on_passenger_entered_train() -> void:
	_train.notify_passenger_entered()


func _on_level_up_gained(new_level: int) -> void:
	if not _game_active or _station_closing:
		return
	_pending_level_ups.append(new_level)
	_try_show_next_passive_choice()


func _try_show_next_passive_choice() -> void:
	if not _game_active or _station_closing or _passive_choice.visible or _pending_level_ups.is_empty():
		return
	var new_level: int = _pending_level_ups.pop_front()
	var options: Array[PassiveData] = GameManager.roll_passive_options(3)
	if options.is_empty():
		_try_show_next_passive_choice()
		return
	get_tree().paused = true
	_passive_choice.show_choice(options, new_level)


func _on_passive_reroll_requested() -> void:
	if not GameManager.try_reroll_passive():
		_passive_choice.refresh_reroll_button()
		return
	var options: Array[PassiveData] = GameManager.roll_passive_options(3)
	if not options.is_empty():
		_passive_choice.show_choice(options, _passive_choice.current_level)


func _on_passive_selected(passive: PassiveData) -> void:
	GameManager.apply_passive(passive)
	_station.apply_passive_timers()
	_passive_choice.hide_choice()
	if not _pending_level_ups.is_empty():
		_try_show_next_passive_choice()
	else:
		get_tree().paused = false
