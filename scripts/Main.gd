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
@onready var _settings_panel: SettingsPanel = $SettingsPanel

## Overlay de pausa (construído em código, processa com o jogo pausado).
var _pause_layer: CanvasLayer
var _paused_by_player: bool = false

## Evita iniciar duas estações enquanto uma estação ou animação está em andamento.
var _game_active: bool = false
## True entre o apito de fechamento e a saída do trem (sem modal de passiva).
var _station_closing: bool = false
## Níveis alcançados durante a estação que ainda precisam abrir a escolha de passiva.
var _pending_level_ups: Array[int] = []
## Tutorial de primeira vez: -1 inativo, 0 menu, 1 clicar, 2 combo,
## 3 resumo/habilidades, 4 árvore de habilidades.
var _tutorial: Tutorial
var _tutorial_step: int = -1
## Banner do evento da estação (some sozinho após alguns segundos).
var _event_banner: Label
var _event_banner_tween: Tween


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
	_hud.pause_requested.connect(_on_pause_requested)
	_settings_panel.reset_requested.connect(_on_settings_reset_requested)
	GameManager.level_up_gained.connect(_on_level_up_gained)
	_build_pause_overlay()
	_build_event_banner()
	_tutorial = Tutorial.new()
	add_child(_tutorial)
	_tutorial.skip_requested.connect(_finish_tutorial)
	_station.station_event_announced.connect(_on_station_event_announced)
	_station.thief_stole.connect(_on_thief_stole)
	_station.family_completed.connect(_on_family_completed)
	_show_main_menu()


## Volta para o menu principal, escondendo os elementos da estação.
func _show_main_menu() -> void:
	_game_active = false
	_set_player_pause(false)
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
	AudioManager.play_menu_music()
	if not GameManager.tutorial_done and _tutorial_step < 0:
		_tutorial_step = 0
		_tutorial.show_step("Bem-vindo ao TicketRush! 🚂",
			"Embarque passageiros clicando neles antes do apito. Toque em Iniciar Jogo para começar.", 1, 5)
	if GameManager.pending_offline_tickets > 0:
		_offline_collection.show_offline(GameManager.pending_offline_tickets, roundi(float(GameManager.pending_offline_tickets) * GameManager.ticket_value))


## Inicia uma estação com o progresso atual (moedas, habilidades e save são preservados).
func start_run() -> void:
	if _game_active:
		return
	_game_active = true
	_set_player_pause(false)
	_station_closing = false
	_pending_level_ups.clear()
	_passive_choice.hide_choice()
	_station_summary.hide_summary()
	_tier_unlock.hide_unlock()
	_offline_collection.hide_offline()
	GameManager.start_run_state()
	AudioManager.play_station_music()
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
	if _tutorial_step == 0:
		_tutorial_step = 1
		_tutorial.show_step("Hora de embarcar! 👆",
			"Clique nos passageiros na plataforma para eles entrarem no trem.", 2, 5)
	start_run()


func _on_main_menu_skills_requested() -> void:
	if _game_active:
		return
	if _tutorial_step == 3:
		_tutorial_step = 4
		_tutorial.show_step("Árvore de habilidades 🌳",
			"Força embarca mais rápido, Raio acerta uma área maior. Compre o que der e feche a árvore.", 5, 5)
	_skill_tree.open()


func _on_skill_tree_closed() -> void:
	if _tutorial_step == 4:
		_finish_tutorial()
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
	if _tutorial_step == 2:
		_tutorial_step = 3
		_tutorial.show_step("Bilhetes viraram moedas! 🪙",
			"Volte ao menu e abra Habilidades para deixar seu clique mais forte.", 4, 5)
	_station_summary.show_summary(
		GameManager.stations_completed,
		tickets_estacao,
		moedas_ganhas,
		level_alcancado,
		GameManager.coins
	)


func _on_station_summary_next_requested() -> void:
	_station_summary.hide_summary()
	if _tutorial_step == 3:
		_finish_tutorial()
	start_run()


func _on_station_summary_menu_requested() -> void:
	_station_summary.hide_summary()
	_show_main_menu()


func _on_station_combo_changed(stacks: int, bonus: float) -> void:
	_hud.update_combo(stacks, bonus)


func _on_passenger_boarded(bilhetes: int, _position: Vector2) -> void:
	_train.notify_boarding(bilhetes)
	if _tutorial_step == 1:
		_tutorial_step = 2
		_tutorial.show_step("Isso aí! 🎟",
			"Embarque o máximo antes do apito. Acertar sem errar aumenta o combo e o dano!", 3, 5)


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


# =============================================================================
# Pausa do jogador (Esc / P / botão do HUD) e configurações na estação
# =============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_P):
		if _settings_panel.is_open():
			_settings_panel.hide_settings()
			get_viewport().set_input_as_handled()
		elif _game_active and not _station_closing and not _passive_choice.visible:
			_set_player_pause(not _paused_by_player)
			get_viewport().set_input_as_handled()


func _on_pause_requested() -> void:
	if _game_active and not _station_closing and not _passive_choice.visible:
		_set_player_pause(true)


func _set_player_pause(paused: bool) -> void:
	_paused_by_player = paused
	if _pause_layer != null:
		_pause_layer.visible = paused
	if not paused:
		_settings_panel.hide_settings()
	# Só mexe no pause da árvore se não houver modal de passiva segurando.
	if not _passive_choice.visible:
		get_tree().paused = paused


func _build_pause_overlay() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 50
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_layer.visible = false
	add_child(_pause_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.66)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.085, 0.11, 0.17, 0.97)
	style.border_color = Color(0.35, 0.55, 0.9, 0.6)
	style.set_border_width_all(2)
	style.set_corner_radius_all(22)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "Pausado"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	vbox.add_child(title)

	var resume_button := Button.new()
	resume_button.name = "ResumeButton"
	resume_button.text = "Continuar"
	resume_button.custom_minimum_size = Vector2(0, 52)
	resume_button.add_theme_font_size_override("font_size", 19)
	resume_button.pressed.connect(func() -> void: _set_player_pause(false))
	vbox.add_child(resume_button)

	var settings_button := Button.new()
	settings_button.name = "PauseSettingsButton"
	settings_button.text = "Configurações"
	settings_button.custom_minimum_size = Vector2(0, 52)
	settings_button.add_theme_font_size_override("font_size", 19)
	settings_button.pressed.connect(func() -> void: _settings_panel.show_settings())
	vbox.add_child(settings_button)

	var menu_button := Button.new()
	menu_button.name = "PauseMenuButton"
	menu_button.text = "Voltar ao Menu (abandona a estação)"
	menu_button.custom_minimum_size = Vector2(0, 52)
	menu_button.add_theme_font_size_override("font_size", 16)
	menu_button.pressed.connect(_on_pause_menu_requested)
	vbox.add_child(menu_button)


## Abandona a estação atual sem recompensa de fim e volta ao menu.
func _on_pause_menu_requested() -> void:
	_set_player_pause(false)
	_station.abandon_station()
	_show_main_menu()


## Reset pelas configurações durante a estação: backup, zera, abandona e
## volta ao menu (o painel segue aberto mostrando o status).
func _on_settings_reset_requested() -> void:
	var backed_up: bool = SaveSystem.backup_before_reset()
	GameManager.reset_progress()
	SaveSystem.delete_save()
	_station.abandon_station()
	_show_main_menu()
	_settings_panel.show_settings()
	_settings_panel.show_status(
		"Progresso reiniciado. Backup do save anterior guardado." if backed_up
		else "Progresso reiniciado.")


# =============================================================================
# Tutorial de primeira vez e banner de evento/comportamentos
# =============================================================================

func _finish_tutorial() -> void:
	_tutorial_step = -1
	if _tutorial != null:
		_tutorial.hide_tutorial()
	GameManager.mark_tutorial_done()


func _build_event_banner() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 45
	add_child(layer)
	_event_banner = Label.new()
	_event_banner.name = "EventBanner"
	_event_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_event_banner.offset_left = -420
	_event_banner.offset_right = 420
	_event_banner.offset_top = 86
	_event_banner.offset_bottom = 150
	_event_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_banner.add_theme_font_size_override("font_size", 26)
	_event_banner.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.1, 0.95))
	_event_banner.add_theme_constant_override("outline_size", 8)
	_event_banner.modulate.a = 0.0
	layer.add_child(_event_banner)


func _show_banner(texto: String) -> void:
	if _event_banner == null:
		return
	_event_banner.text = texto
	if _event_banner_tween != null and _event_banner_tween.is_valid():
		_event_banner_tween.kill()
	_event_banner.modulate.a = 1.0
	_event_banner_tween = create_tween()
	_event_banner_tween.tween_interval(3.2)
	_event_banner_tween.tween_property(_event_banner, "modulate:a", 0.0, 0.6)


func _on_station_event_announced(_event_id: StringName, titulo: String, descricao: String) -> void:
	_show_banner("%s\n%s" % [titulo, descricao])


func _on_thief_stole(amount: int, _position: Vector2) -> void:
	if amount > 0:
		_show_banner("💰 O ladrão fugiu com %d bilhetes!" % amount)


func _on_family_completed(bonus: int, _position: Vector2) -> void:
	_show_banner("👨‍👩‍👧 Família completa! +%d bilhetes de bônus" % bonus)
