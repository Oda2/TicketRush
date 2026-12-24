class_name Passenger
extends Area2D
## Passageiro clicável da estação.
## Recebe PassengerData no _ready()
## var cliques_restantes: int
## Ao ser clicado (input_event): decrementa cliques_restantes, toca feedback visual (scale tween)
## Quando cliques_restantes <= 0: emite sinal passenger_boarded(bilhetes: int) e chama queue_free()
## Aplica get_cliques_necessarios() do GameManager ao iniciar
## NOVOS RECURSOS: entrada no trem, feedback visual melhorado

## Emitido quando o passageiro é derrotado e entra no trem.
signal passenger_boarded(bilhetes: int)
## Emitido a cada clique válido (usado pela Station para tocar o som de click).
signal passenger_clicked

## Dados deste passageiro (definidos pela Station antes de entrar na árvore).
@export var data: PassengerData

## Cliques restantes para derrotar o passageiro (já com bônus de força aplicado).
var cliques_restantes: int = 0

var _boarded: bool = false
var _click_tween: Tween
var _idle_time: float = 0.0
var _idle_phase: float = 0.0

@onready var _visual: Node2D = $Visual
@onready var _body: Polygon2D = $Visual/Body
@onready var _sprite: Sprite2D = $Visual/Sprite
@onready var _hp_label: Label = $Visual/HpLabel
@onready var _name_label: Label = $Visual/NameLabel


func _ready() -> void:
	_boarded = false
	_idle_phase = randf() * TAU
	if data == null:
		push_warning("Passenger: nenhum PassengerData atribuído antes do _ready().")
		return
	# Aplica o bônus de força do jogador no momento em que o passageiro nasce.
	cliques_restantes = GameManager.get_cliques_necessarios(data.cliques_base)
	_apply_data()
	_refresh_hp_label()


func _process(delta: float) -> void:
	# Balanço suave (efeito de "flutuar") para dar vida ao passageiro.
	if _visual == null:
		return
	_idle_time += delta
	_visual.position.y = sin(_idle_time * 2.4 + _idle_phase) * 3.0


## Aplica cor, sprite (ou corpo fallback) e nome do PassengerData.
func _apply_data() -> void:
	_body.color = data.cor
	if data.sprite != null:
		_sprite.texture = data.sprite
		_sprite.visible = true
		_body.visible = false
	else:
		_sprite.visible = false
		_body.visible = true
	_name_label.text = data.nome
	_name_label.modulate = data.cor.lightened(0.35)


## Recebe o input do mouse/toque na área do passageiro.
func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	var pressed: bool = false
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		pressed = mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed
	elif event is InputEventScreenTouch:
		var touch_event: InputEventScreenTouch = event as InputEventScreenTouch
		pressed = touch_event.pressed

	if pressed:
		receber_clique()
		get_viewport().set_input_as_handled()


## Processa um clique: decrementa HP, toca feedback visual e, se zerar, entra no trem.
func receber_clique() -> void:
	if _boarded or data == null or cliques_restantes <= 0:
		return

	cliques_restantes -= 1
	_refresh_hp_label()
	_play_click_feedback()
	passenger_clicked.emit()

	if cliques_restantes <= 0:
		_entrar_no_trem()


## Entrada no trem: partículas, som, sinal e queue_free
func _entrar_no_trem() -> void:
	_boarded = true
	input_pickable = false
	set_deferred("monitoring", false)
	
	# Emitir partículas de saída
	_spawn_burst(16, data.cor.lightened(0.25), 150.0, 0.5)

	# Emitir sinal com bilhetes para o GameManager
	passenger_boarded.emit(data.bilhetes)

	# Marcar para queue_free após o próximo frame
	queue_free()


## Feedback de clique: "punch" de escala + partículas curtas.
func _play_click_feedback() -> void:
	_spawn_burst(6, data.cor.lightened(0.4), 90.0, 0.3)
	if _click_tween != null and _click_tween.is_valid():
		_click_tween.kill()
	_visual.scale = Vector2(0.86, 0.86)
	_click_tween = create_tween()
	_click_tween.tween_property(_visual, "scale", Vector2.ONE, 0.14) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Cria uma explosão de partículas simples (CPUParticles2D) que sobrevive ao queue_free.
## O nó é adicionado ao pai (Station/Passengers) para continuar vivo após o embarque.
func _spawn_burst(amount: int, color: Color, speed: float, lifetime: float) -> void:
	var parent: Node = get_parent()
	if parent == null or not is_inside_tree():
		return

	var burst: CPUParticles2D = CPUParticles2D.new()
	burst.emitting = false
	burst.one_shot = true
	burst.amount = amount
	burst.lifetime = lifetime
	burst.explosiveness = 0.95
	burst.direction = Vector2.UP
	burst.spread = 180.0
	burst.initial_velocity_min = speed * 0.45
	burst.initial_velocity_max = speed
	burst.gravity = Vector2(0.0, 260.0)
	burst.scale_amount_min = 4.0
	burst.scale_amount_max = 7.0
	burst.color = color
	burst.position = position
	burst.z_index = 5
	parent.add_child(burst)
	burst.emitting = true

	# Libera as partículas depois que o efeito termina.
	var cleanup: SceneTreeTimer = get_tree().create_timer(lifetime + 0.4)
	cleanup.timeout.connect(burst.queue_free)


func _refresh_hp_label() -> void:
	if _hp_label != null:
		_hp_label.text = str(cliques_restantes)