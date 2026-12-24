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


func _ready() -> void:
	_boarding_origin = _boarding_label.position
	_boarding_label.modulate.a = 0.0


## Anima o trem entrando pela parte de cima da tela até a posição de destino.
func enter_station(target_position: Vector2, offscreen_position: Vector2, duration: float = 0.5) -> Tween:
	position = offscreen_position
	visible = true
	var tween: Tween = create_tween()
	tween.tween_property(self, "position", target_position, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return tween


## Anima o trem saindo para fora da tela pela parte de cima.
func leave_station(offscreen_position: Vector2, duration: float = 0.6) -> Tween:
	var tween: Tween = create_tween()
	tween.tween_property(self, "position", offscreen_position, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return tween


## Feedback de embarque: pulso no desenho do trem e "+N bilhete(s)" subindo.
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
