class_name Station
extends Node2D
## Estação: timer, spawn em dois passos (tier → tipo), boss, combate contínuo,
## combo, crítico, knockback, overkill splash, condutores automáticos e regras.

signal station_started(duracao_total: float)
signal station_time_changed(tempo_restante: float, tempo_total: float)
## Tempo acabou (ou boss derrotado): apito tocado, cliques/spawn desligados,
## mas o trem ainda espera quem está caminhando para embarcar.
signal station_closing
## Todos os que estavam embarcando já entraram: o trem pode sair.
signal station_ended
signal passenger_boarded(bilhetes: int, posicao_global: Vector2)
## Um passageiro terminou de entrar pela porta do trem.
signal passenger_entered_train
signal combo_changed(stacks: int, bonus: float)
## Evento aleatório da estação (anunciado ao começar; banner no Main).
signal station_event_announced(event_id: StringName, titulo: String, descricao: String)
## Família inteira embarcou: bônus de bilhetes concedido.
signal family_completed(bonus: int, posicao_global: Vector2)
## Ladrão fugiu roubando bilhetes / apressado foi embora.
signal thief_stole(amount: int, posicao_global: Vector2)
signal passenger_left(passenger: Passenger)

## Eventos de estação: modificadores aplicados nos getters/spawn.
const EVENTOS: Dictionary = {
	&"hora_rush": {"titulo": "🚀 Hora do Rush!", "descricao": "Passageiros chegando rápido e bilhetes +10%."},
	&"chuva": {"titulo": "🌧 Chuva na plataforma", "descricao": "Chegadas mais lentas, mas seu clique alcança +15%."},
	&"trem_atrasado": {"titulo": "🕐 Trem atrasado", "descricao": "+5s de estação, bilhetes -10%."},
	&"festival": {"titulo": "🎉 Festival na cidade", "descricao": "Mais passageiros no início e shiny 5x mais comum!"},
	&"plataforma_cheia": {"titulo": "👥 Plataforma cheia", "descricao": "+4 passageiros no início, estação 3s mais curta."},
}

const SEGMENTOS_ANEL: int = 64
## Porta do trem parado na estação (o trem fica em 640,190, sprite 230×130).
const PORTA_TREM: Vector2 = Vector2(640.0, 238.0)
## Teto de segurança da espera no fechamento: a caminhada mais longa dura
## 1,25 s, então 3 s só dispara se algo travar — nunca prende o jogador.
const ESPERA_EMBARQUE_MAXIMA: float = 3.0

@export var duracao: float = 12.0
## Área jogável em coordenadas globais da tela 1280×720: toda a largura
## abaixo do trem (que ocupa até ~y=255). O topo em y=320 deixa espaço para
## a barra de HP do passageiro (-50 px) sem encostar no trem, e as margens
## laterais/inferior mantêm corpo e nome dentro da tela.
@export var area_jogavel: Rect2 = Rect2(64.0, 320.0, 1152.0, 336.0)
@export var intervalo_spawn: float = 1.2
@export var passenger_scene: PackedScene
@export var passageiros_disponiveis: Array[PassengerData] = []
@export var passageiros_iniciais: int = 4
@export var distancia_minima: float = 74.0
@export var max_tentativas_spawn: int = 24
@export var raio_acerto: float = 55.0

var tempo_total: float = 0.0

var _ativa: bool = false
var _preparada: bool = false
var _encerrando: bool = false
var _embarcando: int = 0
var _geracao_fechamento: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _combo_stacks: int = 0
var _is_boss_station: bool = false
var _boss_defeated: bool = false
var _conductor_timer: float = 0.0
var _golden_timer: float = 0.0
var _total_clicks: int = 0
var _segunda_chance_used: bool = false
var _domino_running: bool = false
## Evento atual da estação (&"" = nenhum) e textos para o banner.
var current_event_id: StringName = &""
var current_event_titulo: String = ""
var current_event_descricao: String = ""
## Força comportamento/evento nos próximos spawns/prepare (testes).
var force_behavior: StringName = &""
var force_event_id: StringName = &""
var _family_remaining: Dictionary = {}
var _next_family_id: int = 1

@onready var _passengers_root: Node2D = $Passengers
@onready var _hit_ring: Line2D = $HitRing
@onready var _station_timer: Timer = $StationTimer
@onready var _spawn_timer: Timer = $SpawnTimer
@onready var _click_player: AudioStreamPlayer = $ClickPlayer
@onready var _board_player: AudioStreamPlayer = $BoardPlayer
@onready var _whistle_player: AudioStreamPlayer = $WhistlePlayer


func _ready() -> void:
	_rng.randomize()
	if _whistle_player != null and _whistle_player.stream == null:
		_whistle_player.stream = _make_whistle_stream()
	if _hit_ring != null:
		_hit_ring.visible = false
	_update_hit_ring()


func _process(delta: float) -> void:
	if not _ativa:
		return
	_clamp_passengers_to_play_area()
	_update_hit_ring()
	_process_conductors(delta)
	_process_golden(delta)
	station_time_changed.emit(_station_timer.time_left, tempo_total)


func _unhandled_input(event: InputEvent) -> void:
	if not _ativa:
		return
	var click_position: Variant = null
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			click_position = get_global_mouse_position()
	elif event is InputEventScreenTouch:
		var touch_event: InputEventScreenTouch = event as InputEventScreenTouch
		if touch_event.pressed:
			click_position = get_canvas_transform().affine_inverse() * touch_event.position
	if click_position == null:
		return
	process_click_at(click_position as Vector2)
	get_viewport().set_input_as_handled()


func get_combo_stacks() -> int:
	return _combo_stacks


func get_combo_bonus() -> float:
	return float(_combo_stacks) * GameManager.get_combo_bonus_per_stack()


func process_click_at(world_position: Vector2) -> void:
	if not _ativa:
		return
	var radius: float = get_effective_hit_radius()
	var combo_mult: float = 1.0 + get_combo_bonus()
	var damage: float = GameManager.get_click_damage() * combo_mult
	if GameManager.has_rule_card("regra_apito_final") and _station_timer.time_left <= 3.0:
		damage *= 2.0
	var is_crit: bool = _rng.randf() < GameManager.get_crit_chance()
	if is_crit:
		damage *= GameManager.get_crit_multiplier()
	var knockback_strength: float = (6.0 + 4.0 * sqrt(GameManager.get_click_power())) * GameManager.get_knockback_multiplier()
	var splash_ratio: float = GameManager.get_overkill_splash_ratio()
	var targets: Array[Passenger] = []
	for child in _passengers_root.get_children():
		if child is Passenger and not child.is_queued_for_deletion():
			var passenger: Passenger = child as Passenger
			if passenger.global_position.distance_to(world_position) <= radius:
				targets.append(passenger)
	var hits: int = 0
	for passenger in targets:
		if passenger.is_queued_for_deletion() or passenger.hp_atual <= 0.0:
			continue
		var hp_before: float = passenger.hp_atual
		var applied_damage: float = damage
		if GameManager.has_rule_node("punho_executor") and hp_before <= passenger.hp_max * 0.30:
			applied_damage = hp_before + 1.0
			passenger.receber_dano(applied_damage, true)
		else:
			passenger.receber_dano(applied_damage, is_crit)
		hits += 1
		var killed: bool = passenger.hp_atual <= 0.0 or passenger.is_queued_for_deletion()
		if killed:
			var bonus_tickets: int = 0
			if is_crit:
				bonus_tickets += GameManager.get_crit_ticket_bonus()
				if GameManager.has_rule_card("regra_gorjeta_generosa"):
					bonus_tickets += 2
			if bonus_tickets > 0:
				GameManager.add_tickets(bonus_tickets)
			var excess: float = maxf(0.0, applied_damage - hp_before)
			if excess > 0.0 and splash_ratio > 0.0:
				var splash_damage: float = excess * splash_ratio
				for other in targets:
					if other != passenger and not other.is_queued_for_deletion() and other.hp_atual > 0.0:
						other.receber_dano(splash_damage, false)
		elif not passenger.is_queued_for_deletion() and passenger.hp_atual > 0.0:
			passenger.aplicar_knockback(world_position, knockback_strength)
	if hits > 0:
		_total_clicks += 1
		if GameManager.has_rule_node("punho_terremoto") and _total_clicks % 10 == 0:
			_terremoto_wave(GameManager.get_click_damage() * combo_mult)
		_combo_stacks = mini(_combo_stacks + 1, GameManager.get_combo_max_stacks())
		_emit_combo_changed()
		GameManager.notify_contract_event("hit", 1)
		GameManager.notify_contract_event("combo", _combo_stacks)
		_play_click_sound()
	else:
		if _combo_stacks != 0 and not GameManager.has_rule_card("regra_combo_eterno") and not GameManager.has_rule_node("maestro_6"):
			_combo_stacks = 0
			_emit_combo_changed()


func _terremoto_wave(damage: float) -> void:
	var snapshot: Array[Passenger] = []
	for child in _passengers_root.get_children():
		if child is Passenger and not child.is_queued_for_deletion() \
				and not (child as Passenger).is_boarding():
			snapshot.append(child as Passenger)
	for passenger in snapshot:
		if not passenger.is_queued_for_deletion() and passenger.hp_atual > 0.0:
			passenger.receber_dano(damage, false)


func _emit_combo_changed() -> void:
	combo_changed.emit(_combo_stacks, get_combo_bonus())


func get_effective_duration() -> float:
	var base_duration: float = duracao + GameManager.bonus_tempo
	var passive_mult: float = 1.0 + GameManager.get_passive_bonus("tempo")
	var duration: float = base_duration * passive_mult
	if GameManager.has_rule_card("regra_trem_expresso"):
		duration *= 0.70
	if current_event_id == &"trem_atrasado":
		duration += 5.0
	elif current_event_id == &"plataforma_cheia":
		duration -= 3.0
	return maxf(GameManager.get_min_station_duration(), duration)


## Retângulo jogável (coordenadas globais) onde os passageiros nascem e ficam.
func get_play_area() -> Rect2:
	return area_jogavel


func is_position_in_play_area(global_candidate: Vector2) -> bool:
	# Bordas inclusivas (Rect2.has_point exclui a borda final, onde o clamp
	# pode deixar um passageiro encostado).
	return global_candidate.x >= area_jogavel.position.x \
		and global_candidate.x <= area_jogavel.end.x \
		and global_candidate.y >= area_jogavel.position.y \
		and global_candidate.y <= area_jogavel.end.y


func get_effective_initial_passengers() -> int:
	var total: int = GameManager.get_passageiros_iniciais(passageiros_iniciais)
	if current_event_id == &"festival":
		total += 2
	elif current_event_id == &"plataforma_cheia":
		total += 4
	return total


func get_effective_hit_radius() -> float:
	var base_radius: float = raio_acerto + float(GameManager.bonus_raio)
	var passive_mult: float = 1.0 + GameManager.get_passive_bonus("raio")
	var radius: float = base_radius * passive_mult
	if current_event_id == &"chuva":
		radius *= 1.15
	return maxf(10.0, radius)


func get_effective_spawn_interval() -> float:
	var base_interval: float = maxf(0.0, intervalo_spawn - GameManager.bonus_spawn)
	var passive_speed: float = 1.0 + GameManager.get_passive_bonus("spawn")
	var interval: float = base_interval / maxf(0.01, passive_speed)
	if GameManager.has_rule_card("regra_plataforma_lotada"):
		interval /= 2.0
	if GameManager.has_rule_node("maestro_hora_rush") and _ativa and _station_timer.time_left <= 5.0:
		interval /= 3.0
	if current_event_id == &"hora_rush":
		interval /= 1.5
	elif current_event_id == &"chuva":
		interval *= 1.25
	return maxf(GameManager.get_min_spawn_interval(), interval)


func apply_passive_timers() -> void:
	if not _ativa:
		return
	var new_total: float = get_effective_duration()
	var extra_time: float = new_total - tempo_total
	if extra_time > 0.0:
		tempo_total = new_total
		_station_timer.start(_station_timer.time_left + extra_time)
	var new_interval: float = get_effective_spawn_interval()
	if new_interval < _spawn_timer.wait_time and _spawn_timer.time_left > 0.0:
		var ratio: float = clampf(_spawn_timer.time_left / maxf(0.001, _spawn_timer.wait_time), 0.0, 1.0)
		_spawn_timer.start(new_interval * ratio)
	else:
		_spawn_timer.wait_time = new_interval


## Prepara a estação: passageiros já esperam na plataforma enquanto o trem
## chega, mas timer, spawn e cliques só ligam em begin_station().
func prepare_station() -> void:
	clear_passengers()
	_ativa = false
	_preparada = true
	_encerrando = false
	_embarcando = 0
	_is_boss_station = GameManager.is_boss_station()
	_family_remaining.clear()
	_roll_station_event()
	tempo_total = get_effective_duration()
	_boss_defeated = false
	_combo_stacks = 0
	_conductor_timer = 0.0
	_golden_timer = 0.0
	_total_clicks = 0
	_segunda_chance_used = false
	_domino_running = false
	_emit_combo_changed()
	if _hit_ring != null:
		_hit_ring.visible = false
	_station_timer.stop()
	_spawn_timer.stop()
	station_time_changed.emit(tempo_total, tempo_total)
	if _is_boss_station:
		_spawn_boss()
	else:
		for _i in get_effective_initial_passengers():
			_spawn_passenger(false)
		if GameManager.has_rule_card("regra_vip_plataforma"):
			var vip_data: PassengerData = GameManager.find_passenger_by_name("VIP Ultimate")
			if vip_data != null:
				_spawn_passenger_with_data(vip_data, false, false)


## Libera o jogo quando o trem termina de chegar e para na estação.
func begin_station() -> void:
	if _ativa or not _preparada:
		return
	_ativa = true
	if _hit_ring != null:
		_hit_ring.visible = true
	_update_hit_ring()
	_station_timer.start(tempo_total)
	if _is_boss_station:
		_spawn_timer.stop()
	else:
		_spawn_timer.start(get_effective_spawn_interval())
	_set_behavior_active(true)
	station_started.emit(tempo_total)
	if current_event_id != &"":
		station_event_announced.emit(current_event_id, current_event_titulo, current_event_descricao)
	station_time_changed.emit(tempo_total, tempo_total)


## Atalho prepare+begin (sem animação de chegada), para testes e chamadas diretas.
func start_station() -> void:
	prepare_station()
	begin_station()


func is_active() -> bool:
	return _ativa


## Abandona a estação em andamento (pausa -> voltar ao menu): para timers,
## limpa passageiros e não emite station_ended (sem recompensa de fim).
func abandon_station() -> void:
	_set_behavior_active(false)
	_ativa = false
	_preparada = false
	_encerrando = false
	_geracao_fechamento += 1
	_station_timer.stop()
	_spawn_timer.stop()
	clear_passengers()
	if _hit_ring != null:
		_hit_ring.visible = false


func is_closing() -> bool:
	return _encerrando


## Quantos passageiros já ganharam o bilhete e ainda estão caminhando ao trem.
func get_boarding_count() -> int:
	return _embarcando


func clear_passengers() -> void:
	_embarcando = 0
	_encerrando = false
	_geracao_fechamento += 1
	for child in _passengers_root.get_children():
		_passengers_root.remove_child(child)
		child.queue_free()


## Passageiros ainda jogáveis (quem está caminhando ao trem não conta).
func get_active_passenger_count() -> int:
	var count: int = 0
	for child in _passengers_root.get_children():
		if child is Passenger and not child.is_queued_for_deletion() \
				and not (child as Passenger).is_boarding():
			count += 1
	return count


func _on_station_timer_timeout(force_end: bool = false) -> void:
	if not _ativa:
		return
	if not force_end and GameManager.has_rule_card("regra_segunda_chance") and not _segunda_chance_used:
		_segunda_chance_used = true
		tempo_total += 5.0
		_station_timer.start(5.0)
		station_time_changed.emit(5.0, tempo_total)
		return
	# Fechamento: apito, sem cliques nem spawn novos. Quem já ganhou o
	# bilhete termina de caminhar e entrar; quem ficou na plataforma fica
	# visível até o trem sair. station_ended só sai depois do último embarque.
	_set_behavior_active(false)
	_ativa = false
	_encerrando = true
	_geracao_fechamento += 1
	if _hit_ring != null:
		_hit_ring.visible = false
	if _combo_stacks != 0:
		_combo_stacks = 0
		_emit_combo_changed()
	_spawn_timer.stop()
	_station_timer.stop()
	play_whistle()
	station_time_changed.emit(0.0, tempo_total)
	station_closing.emit()
	if _embarcando <= 0:
		_finish_closing()
	else:
		var geracao: int = _geracao_fechamento
		get_tree().create_timer(ESPERA_EMBARQUE_MAXIMA).timeout.connect(
			_on_boarding_wait_timeout.bind(geracao))


func _on_boarding_wait_timeout(geracao: int) -> void:
	if not _encerrando or geracao != _geracao_fechamento:
		return
	# Segurança: se algum embarque travar, libera quem ficou e encerra.
	for child in _passengers_root.get_children():
		if child is Passenger and (child as Passenger).is_boarding():
			child.queue_free()
	_embarcando = 0
	_finish_closing()


func _finish_closing() -> void:
	if not _encerrando:
		return
	_encerrando = false
	_preparada = false
	station_ended.emit()


## Apito do trem (sintetizado em código, sem asset de terceiros).
func play_whistle() -> void:
	_play_sound(_whistle_player)


func _make_whistle_stream() -> AudioStreamWAV:
	# Dois apitos (curto + longo) em acorde de terça menor, com vibrato e
	# respiro de ruído — o clássico "piiiii" de locomotiva, gerado na hora.
	var sample_rate: int = 22050
	var blasts: Array = [[0.0, 0.28], [0.42, 0.75]]
	var total: float = 1.25
	var frames: int = int(total * float(sample_rate))
	var data: PackedByteArray = PackedByteArray()
	data.resize(frames)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	for i in frames:
		var t: float = float(i) / float(sample_rate)
		var value: float = 0.0
		for blast in blasts:
			var start: float = float(blast[0])
			var duration: float = float(blast[1])
			var local: float = t - start
			if local < 0.0 or local > duration:
				continue
			var attack: float = clampf(local / 0.03, 0.0, 1.0)
			var release: float = clampf((duration - local) / 0.08, 0.0, 1.0)
			var envelope: float = attack * release
			var vibrato: float = 1.0 + 0.004 * sin(TAU * 5.5 * t)
			var chord: float = sin(TAU * 466.16 * vibrato * t) * 0.55 \
				+ sin(TAU * 622.25 * vibrato * t) * 0.45 \
				+ sin(TAU * 932.33 * vibrato * t) * 0.18
			var breath: float = rng.randf_range(-1.0, 1.0) * 0.05
			value += (chord + breath) * envelope
		data[i] = int(clampf(128.0 + value * 90.0, 0.0, 255.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream


func _on_spawn_timer_timeout() -> void:
	if not _ativa:
		return
	_spawn_passenger(true)
	_spawn_timer.wait_time = get_effective_spawn_interval()


func _pick_passenger_data() -> PassengerData:
	var tier_weights: Array[float] = GameManager.get_tier_spawn_weights()
	var total_tier_weight: float = 0.0
	for weight in tier_weights:
		total_tier_weight += maxf(0.0, weight)
	if total_tier_weight <= 0.0:
		return null
	var tier_roll: float = _rng.randf() * total_tier_weight
	var chosen_tier: int = 1
	for i in range(tier_weights.size()):
		tier_roll -= maxf(0.0, tier_weights[i])
		if tier_roll <= 0.0:
			chosen_tier = i + 1
			break
	var tier_types: Array[PassengerData] = []
	var total_type_weight: float = 0.0
	for data in passageiros_disponiveis:
		if data != null and data.tier == chosen_tier and data.spawn_weight > 0.0:
			tier_types.append(data)
			total_type_weight += data.spawn_weight
	if total_type_weight <= 0.0:
		return null
	var type_roll: float = _rng.randf() * total_type_weight
	for data in tier_types:
		type_roll -= data.spawn_weight
		if type_roll <= 0.0:
			return data
	return tier_types[tier_types.size() - 1]


func _spawn_boss() -> void:
	var data: PassengerData = GameManager.get_boss_passenger_data()
	if data == null:
		return
	_spawn_passenger_with_data(data, false, true, get_play_area().get_center() - global_position)


func _spawn_passenger(allow_group_rule: bool = true) -> void:
	if not _preparada or passenger_scene == null or passageiros_disponiveis.is_empty():
		return
	if allow_group_rule and GameManager.has_rule_card("regra_turma_escola"):
		for _i in 4:
			_spawn_passenger(false)
		return
	var data: PassengerData = _pick_passenger_data()
	if data == null:
		return
	var behavior: StringName = _roll_behavior()
	if behavior == &"familia":
		_spawn_family(data)
		return
	_spawn_passenger_with_data(data, false, false, null, behavior)


func _spawn_golden_passenger() -> void:
	if not _ativa or _is_boss_station:
		return
	var data: PassengerData = _pick_passenger_data()
	if data != null:
		_spawn_passenger_with_data(data, true, false)


func _spawn_passenger_with_data(data: PassengerData, is_golden: bool, is_boss: bool, fixed_position: Variant = null, behavior: StringName = &"", family_id: int = 0) -> Passenger:
	if not _preparada or passenger_scene == null:
		return null
	var spawn_position: Variant = fixed_position
	if spawn_position == null:
		spawn_position = _find_spawn_position()
	if spawn_position == null:
		return null
	var passenger: Passenger = passenger_scene.instantiate() as Passenger
	if passenger == null:
		push_error("Station: passenger_scene não tem o script Passenger.")
		return null
	passenger.data = data
	passenger.is_golden = is_golden
	passenger.is_boss = is_boss
	passenger.behavior = behavior
	passenger.family_id = family_id
	passenger.behavior_active = _ativa
	passenger.reward_multiplier = _event_reward_multiplier()
	passenger.shiny_chance_multiplier = 5.0 if current_event_id == &"festival" else 1.0
	passenger.thief_stole.connect(func(amount: int, pos: Vector2) -> void: thief_stole.emit(amount, pos))
	passenger.behavior_left.connect(func(left: Passenger) -> void: passenger_left.emit(left))
	passenger.position = spawn_position as Vector2
	passenger.passenger_boarded.connect(GameManager.add_tickets)
	passenger.passenger_boarded.connect(_on_passenger_boarded.bind(passenger))
	passenger.boarding_finished.connect(_on_passenger_entered_train)
	_passengers_root.add_child(passenger)
	return passenger


## Rola o comportamento especial de um spawn comum (progressão libera).
func _roll_behavior() -> StringName:
	if force_behavior != &"":
		return force_behavior
	var b: BalanceData = GameManager.balance
	var done: int = GameManager.stations_completed
	var roll: float = _rng.randf()
	var cumulative: float = 0.0
	var table: Array = [
		[&"apressado", b.behavior_apressado_chance, b.behavior_apressado_min_stations],
		[&"escudo", b.behavior_escudo_chance, b.behavior_escudo_min_stations],
		[&"familia", b.behavior_familia_chance, b.behavior_familia_min_stations],
		[&"ladrao", b.behavior_ladrao_chance, b.behavior_ladrao_min_stations],
	]
	for entry in table:
		if done < int(entry[2]):
			continue
		cumulative += float(entry[1])
		if roll < cumulative:
			return entry[0] as StringName
	return &""


## Família: grupo agrupado do mesmo tipo; bônus quando todos embarcam.
func _spawn_family(data: PassengerData) -> void:
	var size: int = maxi(2, GameManager.balance.behavior_familia_size)
	var family_id: int = _next_family_id
	_next_family_id += 1
	var spawned: int = 0
	var center: Variant = _find_spawn_position()
	for i in size:
		var pos: Variant = null
		if center != null:
			var offset: Vector2 = Vector2(float(i - 1) * 84.0, float(i % 2) * 36.0 - 18.0)
			var candidate: Vector2 = (center as Vector2) + offset
			var global_candidate: Vector2 = candidate + global_position
			if is_position_in_play_area(global_candidate) and _is_position_free(candidate):
				pos = candidate
		if _spawn_passenger_with_data(data, false, false, pos, &"familia", family_id) != null:
			spawned += 1
	if spawned > 0:
		_family_remaining[family_id] = spawned


func _roll_station_event() -> void:
	current_event_id = &""
	current_event_titulo = ""
	current_event_descricao = ""
	if _is_boss_station:
		return
	var chosen: StringName = force_event_id
	if chosen == &"":
		if GameManager.stations_completed < GameManager.balance.event_min_stations:
			return
		if _rng.randf() >= GameManager.balance.event_chance:
			return
		var ids: Array = EVENTOS.keys()
		chosen = ids[_rng.randi_range(0, ids.size() - 1)] as StringName
	if not EVENTOS.has(chosen):
		return
	current_event_id = chosen
	current_event_titulo = str(EVENTOS[chosen]["titulo"])
	current_event_descricao = str(EVENTOS[chosen]["descricao"])


func _event_reward_multiplier() -> float:
	if current_event_id == &"hora_rush":
		return 1.10
	if current_event_id == &"trem_atrasado":
		return 0.90
	return 1.0


func _set_behavior_active(active: bool) -> void:
	for child in _passengers_root.get_children():
		if child is Passenger:
			(child as Passenger).behavior_active = active


func _find_spawn_position() -> Variant:
	# Distribuição uniforme em toda a área jogável abaixo do trem, sem o
	# antigo disco de spawn centrado na estação.
	for _attempt in max_tentativas_spawn:
		var global_candidate: Vector2 = Vector2(
			_rng.randf_range(area_jogavel.position.x, area_jogavel.end.x),
			_rng.randf_range(area_jogavel.position.y, area_jogavel.end.y)
		)
		var candidate: Vector2 = global_candidate - global_position
		if _is_position_free(candidate):
			return candidate
	return null


## Mantém os passageiros dentro da área jogável mesmo após knockback ou
## a deriva da regra Ímã, para ninguém sair da região clicável da plataforma.
func _clamp_passengers_to_play_area() -> void:
	for child in _passengers_root.get_children():
		if not (child is Passenger) or child.is_queued_for_deletion():
			continue
		var passenger: Passenger = child as Passenger
		if passenger.is_boarding():
			continue
		passenger.global_position = passenger.global_position.clamp(area_jogavel.position, area_jogavel.end)


func _is_position_free(candidate: Vector2) -> bool:
	for child in _passengers_root.get_children():
		if not (child is Passenger) or child.is_queued_for_deletion():
			continue
		var other: Passenger = child as Passenger
		if other.is_boarding():
			continue
		if other.position.distance_to(candidate) < distancia_minima:
			return false
	return true


func _process_conductors(delta: float) -> void:
	var conductors: int = GameManager.get_auto_conductor_count()
	if conductors <= 0:
		return
	_conductor_timer += delta * float(conductors)
	var interval: float = maxf(0.05, GameManager.balance.auto_conductor_interval)
	while _conductor_timer >= interval:
		_conductor_timer -= interval
		_auto_conductor_click()


func _auto_conductor_click() -> void:
	var target: Passenger = null
	for child in _passengers_root.get_children():
		if not (child is Passenger) or child.is_queued_for_deletion():
			continue
		var passenger: Passenger = child as Passenger
		if passenger.hp_atual <= 0.0 or passenger.is_boarding():
			continue
		if target == null or passenger.bilhetes_recompensa > target.bilhetes_recompensa:
			target = passenger
	if target == null:
		return
	target.receber_dano(GameManager.get_click_damage(), false)


func _process_golden(delta: float) -> void:
	if not GameManager.has_rule_node("magnata_5") or _is_boss_station:
		return
	_golden_timer += delta
	if _golden_timer >= GameManager.balance.golden_interval:
		_golden_timer = 0.0
		_spawn_golden_passenger()


func _play_click_sound() -> void:
	if _click_player != null and _click_player.stream != null:
		_click_player.pitch_scale = _rng.randf_range(0.92, 1.08)
	_play_sound(_click_player)


func _on_passenger_boarded(bilhetes: int, passenger: Node2D) -> void:
	_embarcando += 1
	# Porta com deslocamento rotativo para a fila não empilhar num ponto só.
	# Roda durante o sinal, antes de o passageiro montar o tween da caminhada.
	var boarded: Passenger = passenger as Passenger
	if boarded != null:
		var door_offset: float = float(((_embarcando - 1) % 5) - 2) * 36.0
		boarded.boarding_target = PORTA_TREM + Vector2(0.0 if boarded.is_boss else door_offset, 0.0)
	var boarding_position: Vector2 = global_position
	var boarded_passenger: Passenger = passenger as Passenger
	if is_instance_valid(passenger):
		boarding_position = passenger.global_position
		if boarded_passenger != null:
			if boarded_passenger.family_id > 0 and _family_remaining.has(boarded_passenger.family_id):
				var remaining: int = int(_family_remaining[boarded_passenger.family_id]) - 1
				if remaining <= 0:
					_family_remaining.erase(boarded_passenger.family_id)
					var bonus: int = boarded_passenger.bilhetes_recompensa
					GameManager.add_tickets(bonus)
					family_completed.emit(bonus, boarding_position)
				else:
					_family_remaining[boarded_passenger.family_id] = remaining
			GameManager.record_boarding(boarded_passenger.data)
			GameManager.notify_contract_event("board", {"tier": boarded_passenger.data.tier, "bilhetes": bilhetes})
			if boarded_passenger.is_boss:
				_boss_defeated = true
				AudioManager.play_sfx("boss")
				call_deferred("_finish_boss_station")
			if GameManager.has_rule_node("maestro_hora_rush") and _station_timer.time_left <= 5.0:
				GameManager.add_tickets(bilhetes)
			if GameManager.has_rule_card("regra_domino") and not _domino_running:
				_domino_running = true
				var domino_damage: float = boarded_passenger.hp_max * 0.30
				var snapshot: Array[Passenger] = []
				for child in _passengers_root.get_children():
					if child is Passenger and child != boarded_passenger and not child.is_queued_for_deletion() \
							and not (child as Passenger).is_boarding():
						snapshot.append(child as Passenger)
				for other in snapshot:
					if other.global_position.distance_to(boarding_position) <= 100.0 and other.hp_atual > 0.0:
						other.receber_dano(domino_damage, false)
				_domino_running = false
	_play_sound(_board_player)
	passenger_boarded.emit(bilhetes, boarding_position)


func _on_passenger_entered_train() -> void:
	_embarcando = maxi(0, _embarcando - 1)
	passenger_entered_train.emit()
	if _encerrando and _embarcando <= 0:
		_finish_closing()


func _play_sound(player: AudioStreamPlayer) -> void:
	if player == null or player.stream == null:
		return
	player.play()


func _finish_boss_station() -> void:
	if not _ativa:
		return
	_on_station_timer_timeout(true)


func is_boss_station() -> bool:
	return _is_boss_station


func was_boss_defeated() -> bool:
	return _boss_defeated


func _update_hit_ring() -> void:
	if _hit_ring == null:
		return
	var radius: float = get_effective_hit_radius()
	var points: PackedVector2Array = PackedVector2Array()
	for i in SEGMENTOS_ANEL:
		var angle: float = TAU * float(i) / float(SEGMENTOS_ANEL)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	_hit_ring.points = points
	_hit_ring.position = get_global_mouse_position() - global_position
