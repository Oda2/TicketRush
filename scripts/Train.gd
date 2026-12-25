class_name Train
extends Node2D
## Trem: elemento visual que recebe os passageiros.
## Não tem regra de jogo: apenas reage ao embarque com um pulso e um texto flutuante.

const ALTURA_PULO: float = 10.0
const DISTANCIA_LABEL: float = 46.0

const DOOR_FRAMES: int = 6

@onready var _art: Node2D = $Art
@onready var _smoke: CPUParticles2D = $Smoke
@onready var _door_double: Sprite2D = $Art/DoorDouble
@onready var _door_single: Sprite2D = $Art/DoorSingle
@onready var _boarding_label: Label = $BoardingLabel

var _boarding_origin: Vector2 = Vector2.ZERO
var _bump_tween: Tween
var _label_tween: Tween
var _move_tween: Tween
var _door_tween: Tween
var _door_progress: float = 0.0
var _doors_open: bool = false


func _ready() -> void:
	_boarding_origin = _boarding_label.position
	_boarding_label.modulate.a = 0.0
	_set_doors(0.0)


## Anima o trem chegando à estação (freando até parar na plataforma).
func enter_station(target_position: Vector2, offscreen_position: Vector2, duration: float = 0.9) -> Tween:
	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()
	position = offscreen_position
	visible = true
	close_doors(true)
	_set_smoke_amount(42)
	_move_tween = create_tween().bind_node(self)
	_move_tween.tween_property(self, "position", target_position, duration) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_move_tween.tween_callback(open_doors)
	_move_tween.tween_callback(_set_smoke_amount.bind(22))
	return _move_tween


## Anima o trem partindo da estação (acelerando para fora da tela).
func leave_station(offscreen_position: Vector2, duration: float = 1.0) -> Tween:
	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()
	close_doors()
	_set_smoke_amount(52)
	_move_tween = create_tween().bind_node(self)
	_move_tween.tween_interval(0.38)
	_move_tween.tween_property(self, "position", offscreen_position, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return _move_tween


## Pulso curto quando um passageiro termina de entrar pela porta.
## Abre as portas animadas (ao parar na estação / durante o embarque).
func open_doors() -> void:
	_animate_doors(1.0)


## Fecha as portas (antes de partir). instant=true pula a animação.
func close_doors(instant: bool = false) -> void:
	if instant:
		if _door_tween != null and _door_tween.is_valid():
			_door_tween.kill()
		_set_doors(0.0)
		return
	_animate_doors(0.0)


func are_doors_open() -> bool:
	return _doors_open


func _animate_doors(target: float) -> void:
	if Settings.reduce_animations:
		if _door_tween != null and _door_tween.is_valid():
			_door_tween.kill()
		_set_doors(target)
		return
	_doors_open = target > 0.5
	if _door_tween != null and _door_tween.is_valid():
		_door_tween.kill()
	_door_tween = create_tween().bind_node(self)
	_door_tween.tween_method(_set_doors, _door_progress, target, 0.38) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _set_doors(open_amount: float) -> void:
	_door_progress = clampf(open_amount, 0.0, 1.0)
	_doors_open = _door_progress > 0.5
	var frame: int = roundi(_door_progress * float(DOOR_FRAMES - 1))
	if _door_double != null:
		_door_double.frame = frame
	if _door_single != null:
		_door_single.frame = frame


func _set_smoke_amount(amount: int) -> void:
	if _smoke != null:
		_smoke.amount = Settings.scale_particle_amount(amount)
		_smoke.emitting = true


func notify_passenger_entered() -> void:
	open_doors()
	if _bump_tween != null and _bump_tween.is_valid():
		_bump_tween.kill()
	_art.position = Vector2.ZERO
	_bump_tween = create_tween()
	_bump_tween.tween_property(_art, "position", Vector2(0.0, -ALTURA_PULO * 0.6), 0.07) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bump_tween.tween_property(_art, "position", Vector2.ZERO, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Feedback do bilhete ganho no clique: pulso e "+N bilhete(s)" subindo.
func notify_boarding(bilhetes: int) -> void:
	if bilhetes <= 0:
		return
	open_doors()

	_boarding_label.text = "+%d bilhete%s" % [bilhetes, "" if bilhetes == 1 else "s"]

	if _bump_tween != null and _bump_tween.is_valid():
		_bump_tween.kill()
	_art.position = Vector2.ZERO
	_bump_tween = create_tween()
	_bump_tween.tween_property(_art, "position", Vector2(0.0, -ALTURA_PULO), 0.08) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bump_tween.tween_property(_art, "position", Vector2.ZERO, 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if _label_tween != null and _label_tween.is_valid():
		_label_tween.kill()
	_boarding_label.position = _boarding_origin
	_boarding_label.modulate = Color(1.0, 0.92, 0.45, 1.0)
	_label_tween = create_tween()
	_label_tween.set_parallel(true)
	_label_tween.tween_property(_boarding_label, "position:y", _boarding_origin.y - DISTANCIA_LABEL, 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_label_tween.tween_property(_boarding_label, "modulate:a", 0.0, 0.35).set_delay(0.25)
