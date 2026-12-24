class_name Station
extends Node2D
## Estação: controla o timer da estação, o spawn de passageiros (com peso e
## distância mínima) e os sons de click/embarque/fim de estação.
## O clique atinge todos os passageiros dentro do raio ao redor do cursor
## (raio base + bônus da categoria Raio).
## Não mexe em moedas: apenas repassa os bilhetes ao GameManager e emite sinais.

## Emitido ao iniciar uma estação, com a duração total efetiva (já com bônus de tempo).
signal station_started(duracao_total: float)
## Emitido a cada frame enquanto a estação está ativa (para o HUD atualizar o timer).
signal station_time_changed(tempo_restante: float, tempo_total: float)
## Emitido quando o tempo da estação termina (após limpar os passageiros restantes).
signal station_ended
## Emitido quando um passageiro embarca (bilhetes e posição global para efeitos visuais).
signal passenger_boarded(bilhetes: int, posicao_global: Vector2)
## Emitido quando o combo muda (stacks e bônus percentual atual).
signal combo_changed(stacks: int, bonus: float)

const SEGMENTOS_ANEL: int = 64

@export var duracao: float = 10.0
@export var raio_spawn: float = 300.0
@export var intervalo_spawn: float = 1.2
@export var passenger_scene: PackedScene
@export var passageiros_disponiveis: Array[PassengerData] = []
## Quantidade de passageiros que surge imediatamente ao iniciar a estação
## (aumentada pelo bônus da categoria Início).
@export var passageiros_iniciais: int = 4
## Distância mínima entre dois passageiros para evitar sobreposição.
@export var distancia_minima: float = 74.0
## Tentativas de posicionamento antes de pular o spawn daquele tick.
@export var max_tentativas_spawn: int = 24
## Limites da área visível para manter o spawn na parte de baixo da tela.
@export var spawn_top_limit: float = 360.0
@export var spawn_margin: float = 64.0
## Raio base de acerto ao redor do cursor (aumentado pelo bônus da categoria Raio).
@export var raio_acerto: float = 55.0

## Duração total da estação atual (efetiva, com bônus de tempo).
var tempo_total: float = 0.0

var _ativa: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Stacks atuais de combo (cada clique que acerta ≥1 alvo aumenta; clique vazio zera).
var _combo_stacks: int = 0
var _is_boss_station: bool = false
var _boss_defeated: bool = false

@onready var _passengers_root: Node2D = $Passengers
@onready var _hit_ring: Line2D = $HitRing
@onready var _station_timer: Timer = $StationTimer
@onready var _spawn_timer: Timer = $SpawnTimer
@onready var _click_player: AudioStreamPlayer = $ClickPlayer
@onready var _board_player: AudioStreamPlayer = $BoardPlayer
@onready var _station_end_player: AudioStreamPlayer = $StationEndPlayer
@onready var _train_connector: Node2D = $TrainConnector


func _ready() -> void:
	_rng.randomize()
	if _hit_ring != null:
		_hit_ring.visible = false
	_update_hit_ring()


func _process(_delta: float) -> void:
	if not _ativa:
		return
	_update_hit_ring()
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


## Stacks atuais do combo.
func get_combo_stacks() -> int:
	return _combo_stacks


## Bônus percentual atual do combo (fração: 0.02 = +2%).
func get_combo_bonus() -> float:
	return float(_combo_stacks) * GameManager.balance.combo_bonus_por_stack


## Aplica um clique em área: dano contínuo (Força + passivas + combo + crítico),
## knockback agrupando passageiros e atualização do combo.
func process_click_at(world_position: Vector2) -> void:
	if not _ativa:
		return
	var radius: float = get_effective_hit_radius()
	var base_damage: float = GameManager.get_click_damage()
	var combo_mult: float = 1.0 + get_combo_bonus()
	var is_crit: bool = _rng.randf() < GameManager.balance.chance_critico
	var damage: float = base_damage * combo_mult
	if is_crit:
		damage *= GameManager.balance.multiplicador_critico
	var knockback_strength: float = 6.0 + 4.0 * sqrt(GameManager.get_click_power())
	var hits: int = 0
	for child in _passengers_root.get_children():
		if not (child is Passenger) or child.is_queued_for_deletion():
			continue
		var passenger: Passenger = child as Passenger
		if passenger.global_position.distance_to(world_position) <= radius:
			passenger.receber_dano(damage, is_crit)
			hits += 1
			if not passenger.is_queued_for_deletion() and passenger.hp_atual > 0.0:
				passenger.aplicar_knockback(world_position, knockback_strength)
	if hits > 0:
		_combo_stacks = mini(_combo_stacks + 1, GameManager.balance.combo_max_stacks)
		_emit_combo_changed()
		_play_click_sound()
	elif _combo_stacks != 0:
		_combo_stacks = 0
		_emit_combo_changed()


func _emit_combo_changed() -> void:
	combo_changed.emit(_combo_stacks, get_combo_bonus())


# =============================================================================
# Valores efetivos (base do recurso + bônus das habilidades)
# =============================================================================

func get_effective_duration() -> float:
	var base_duration: float = duracao + GameManager.bonus_tempo
	var passive_mult: float = 1.0 + GameManager.get_passive_bonus("tempo")
	return maxf(GameManager.get_min_station_duration(), base_duration * passive_mult)


## Raio da área de spawn ao redor da estação (não é afetado pelo Raio de acerto).
func get_effective_spawn_radius() -> float:
	return maxf(10.0, raio_spawn)


## Passageiros que aparecem imediatamente no início da estação.
func get_effective_initial_passengers() -> int:
	return GameManager.get_passageiros_iniciais(passageiros_iniciais)


## Raio de acerto ao redor do cursor: (base + bônus da árvore) * bônus de passivas.
func get_effective_hit_radius() -> float:
	var base_radius: float = raio_acerto + float(GameManager.bonus_raio)
	var passive_mult: float = 1.0 + GameManager.get_passive_bonus("raio")
	return maxf(10.0, base_radius * passive_mult)


func get_effective_spawn_interval() -> float:
	var base_interval: float = maxf(0.0, intervalo_spawn - GameManager.bonus_spawn)
	var passive_speed: float = 1.0 + GameManager.get_passive_bonus("spawn")
	return maxf(GameManager.get_min_spawn_interval(), base_interval / maxf(0.01, passive_speed))


## Reaplica imediatamente passivas de Tempo/Spawn na estação em andamento.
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


# =============================================================================
# Ciclo da estação
# =============================================================================

## Inicia (ou reinicia) uma estação: limpa passageiros, ajusta timers e faz o primeiro spawn.
func start_station() -> void:
	clear_passengers()
	tempo_total = get_effective_duration()
	_ativa = true
	_is_boss_station = GameManager.is_boss_station()
	_boss_defeated = false
	_combo_stacks = 0
	_emit_combo_changed()
	if _hit_ring != null:
		_hit_ring.visible = true
	_update_hit_ring()
	_station_timer.start(tempo_total)
	if _is_boss_station:
		_spawn_timer.stop()
	else:
		_spawn_timer.start(get_effective_spawn_interval())
	station_started.emit(tempo_total)
	station_time_changed.emit(tempo_total, tempo_total)
	if _is_boss_station:
		_spawn_boss()
	else:
		# Onda inicial de passageiros para a estação não começar vazia.
		for _i in get_effective_initial_passengers():
			_spawn_passenger()


## Remove todos os passageiros vivos da estação (sem conceder bilhetes).
func clear_passengers() -> void:
	for child in _passengers_root.get_children():
		_passengers_root.remove_child(child)
		child.queue_free()


## Quantidade de passageiros ativos (útil para testes e depuração).
func get_active_passenger_count() -> int:
	var count: int = 0
	for child in _passengers_root.get_children():
		if child is Passenger and not child.is_queued_for_deletion():
			count += 1
	return count


func _on_station_timer_timeout() -> void:
	if not _ativa:
		return
	_ativa = false
	if _hit_ring != null:
		_hit_ring.visible = false
	if _combo_stacks != 0:
		_combo_stacks = 0
		_emit_combo_changed()
	_spawn_timer.stop()
	clear_passengers()
	_play_sound(_station_end_player)
	station_time_changed.emit(0.0, tempo_total)
	station_ended.emit()


func _on_spawn_timer_timeout() -> void:
	if not _ativa:
		return
	_spawn_passenger()


# =============================================================================
# Spawn
# =============================================================================

## Sorteia um PassengerData em dois passos: primeiro o tier pelo mix/rampa atual,
## depois o tipo pelo spawn_weight dentro do tier.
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


## Instancia o passageiro de boss: tipo mais forte do maior tier desbloqueado,
## com HP ×20 e recompensa multiplicada.
func _spawn_boss() -> void:
	if not _ativa or passenger_scene == null:
		return
	var data: PassengerData = GameManager.get_boss_passenger_data()
	if data == null:
		return
	var passenger: Passenger = passenger_scene.instantiate() as Passenger
	if passenger == null:
		push_error("Station: passenger_scene não tem o script Passenger.")
		return
	passenger.data = data
	passenger.is_boss = true
	passenger.position = Vector2(0.0, 40.0)
	passenger.passenger_boarded.connect(GameManager.add_tickets)
	passenger.passenger_boarded.connect(_on_passenger_boarded.bind(passenger))
	_passengers_root.add_child(passenger)


## Instancia um passageiro em uma posição livre dentro do círculo de spawn.
func _spawn_passenger() -> void:
	if not _ativa or passenger_scene == null or passageiros_disponiveis.is_empty():
		return

	var data: PassengerData = _pick_passenger_data()
	if data == null:
		return

	var spawn_position: Variant = _find_spawn_position()
	if spawn_position == null:
		# Círculo lotado: pula o spawn deste tick para não sobrepor passageiros.
		return

	var passenger: Passenger = passenger_scene.instantiate() as Passenger
	if passenger == null:
		push_error("Station: passenger_scene não tem o script Passenger.")
		return

	passenger.data = data
	passenger.position = spawn_position as Vector2
	# Repassa os bilhetes diretamente ao GameManager e escuta para som/efeitos.
	passenger.passenger_boarded.connect(GameManager.add_tickets)
	passenger.passenger_boarded.connect(_on_passenger_boarded.bind(passenger))
	_passengers_root.add_child(passenger)


## Sorteia um ponto uniforme no disco (raio de spawn) que respeite a distância mínima.
## Retorna Vector2 ou null se não houver posição livre após max_tentativas_spawn.
func _find_spawn_position() -> Variant:
	var effective_radius: float = get_effective_spawn_radius()
	for _attempt in max_tentativas_spawn:
		var angle: float = _rng.randf() * TAU
		# sqrt garante distribuição uniforme por área dentro do círculo.
		var distance: float = sqrt(_rng.randf()) * effective_radius
		var candidate: Vector2 = Vector2(cos(angle), sin(angle)) * distance
		if _is_position_in_bounds(candidate) and _is_position_free(candidate):
			return candidate
	return null


## Mantém o passageiro dentro da região de spawn visível (parte de baixo da tela,
## abaixo do trem e longe das bordas).
func _is_position_in_bounds(candidate: Vector2) -> bool:
	var viewport_size: Vector2 = get_viewport_rect().size
	var global_candidate: Vector2 = global_position + candidate
	return global_candidate.x >= spawn_margin \
		and global_candidate.x <= viewport_size.x - spawn_margin \
		and global_candidate.y >= spawn_top_limit \
		and global_candidate.y <= viewport_size.y - spawn_margin


func _is_position_free(candidate: Vector2) -> bool:
	for child in _passengers_root.get_children():
		if not (child is Passenger) or child.is_queued_for_deletion():
			continue
		var other: Passenger = child as Passenger
		if other.position.distance_to(candidate) < distancia_minima:
			return false
	return true


# =============================================================================
# Sinais dos passageiros e feedback
# =============================================================================

func _play_click_sound() -> void:
	if _click_player != null and _click_player.stream != null:
		_click_player.pitch_scale = _rng.randf_range(0.92, 1.08)
	_play_sound(_click_player)


func _on_passenger_boarded(bilhetes: int, passenger: Node2D) -> void:
	var boarding_position: Vector2 = global_position
	if is_instance_valid(passenger):
		boarding_position = passenger.global_position
		if passenger is Passenger and (passenger as Passenger).is_boss:
			_boss_defeated = true
			call_deferred("_finish_boss_station")
	_play_sound(_board_player)
	passenger_boarded.emit(bilhetes, boarding_position)

	# Instanciar conector visual no trem
	var connector: Node2D = _train_connector.duplicate() as Node2D
	connector.position = boarding_position
	connector.z_index = 10
	connector.modulate = Color(1.0, 1.0, 1.0, 1.0)
	get_parent().add_child(connector)

	# Animação de entrada no trem
	var tween: Tween = create_tween()
	tween.tween_property(connector, "position:y", boarding_position.y - 80.0, 0.5) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(connector, "modulate:a", 0.0, 0.3).set_delay(0.45)
	tween.finished.connect(connector.queue_free)


func _play_sound(player: AudioStreamPlayer) -> void:
	if player == null or player.stream == null:
		return
	player.play()


## Encerra a estação imediatamente quando o boss é derrotado.
func _finish_boss_station() -> void:
	if not _ativa:
		return
	_on_station_timer_timeout()


func is_boss_station() -> bool:
	return _is_boss_station


func was_boss_defeated() -> bool:
	return _boss_defeated


## Atualiza o anel visual de acerto, centralizado na posição atual do mouse.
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
