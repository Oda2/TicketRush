class_name Train
extends Node2D
## Trem: elemento visual que recebe os passageiros.
## Não tem regra de jogo: apenas reage ao embarque com um pulso e um texto flutuante.

const ALTURA_PULO: float = 10.0
const DISTANCIA_LABEL: float = 46.0

@onready var _art: Node2D = $Art
@onready var _boarding_label: Label = $BoardingLabel

var _boarding_origin: Vector2 = Vector2.ZERO
var _bump_tween: Tween
var _label_tween: Tween
var _move_tween: Tween


func _ready() -> void:
	_boarding_origin = _boarding_label.position
	_boarding_label.modulate.a = 0.0


## Anima o trem chegando à estação (freando até parar na plataforma).
func enter_station(target_position: Vector2, offscreen_position: Vector2, duration: float = 0.9) -> Tween:
	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()
	position = offscreen_position
	visible = true
	_move_tween = create_tween().bind_node(self)
	_move_tween.tween_property(self, "position", target_position, duration) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	return _move_tween


## Anima o trem partindo da estação (acelerando para fora da tela).
func leave_station(offscreen_position: Vector2, duration: float = 1.0) -> Tween:
	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()
	_move_tween = create_tween().bind_node(self)
	_move_tween.tween_property(self, "position", offscreen_position, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return _move_tween


## Pulso curto quando um passageiro termina de entrar pela porta.
func notify_passenger_entered() -> void:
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
