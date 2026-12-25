class_name Passenger
extends Area2D
## Passageiro clicável da estação.
## Recebe PassengerData no _ready().
## HP contínuo (cliques_base × hp_scale), crítico, knockback e embarque no
## trem ao zerar o HP. Visual limpo: só imagem + nome (sem número/barra de HP),
## andando pela plataforma enquanto espera. Cada personagem tem folhas de
## animação de idle, caminhada e dano (quadros de 100×100).

## Emitido no clique que zera o HP: o bilhete é ganho na hora, antes da
## animação de caminhar até o trem (a economia não espera a animação).
signal passenger_boarded(bilhetes: int)
## Emitido quando a animação de embarque termina e ele some na porta do trem.
signal boarding_finished

const FRAME_SIZE: int = 100
const IDLE_FPS: float = 12.0
const WALK_FPS: float = 24.0
const HURT_FPS: float = 24.0

## Dados deste passageiro (definidos pela Station antes de entrar na árvore).
@export var data: PassengerData
## Marcado pela Station em estações de boss (HP e recompensa multiplicados).
var is_boss: bool = false
## Passageiro dourado (regra Magnata): ×10 bilhetes e visual dourado.
var is_golden: bool = false
## Passageiro shiny (1/200; ×5 bilhetes e visual dourado).
var is_shiny: bool = false

## HP máximo e atual (contínuos, escalados por hp_scale e pela estação).
var hp_max: float = 0.0
var hp_atual: float = 0.0
## Bilhetes efetivos concedidos ao embarcar (já com a escala de recompensa da estação).
var bilhetes_recompensa: int = 1

## Porta do trem (coordenadas globais) para onde ele caminha ao embarcar.
## A Station atribui no spawn, com um deslocamento por passageiro para não
## empilhar todo mundo no mesmo ponto da porta.
var boarding_target: Vector2 = Vector2(440.0, 215.0)

var _boarded: bool = false
var _boarding: bool = false
var _boarding_tween: Tween
var _click_tween: Tween
var _idle_time: float = 0.0
var _idle_phase: float = 0.0
var _anchor: Vector2 = Vector2.ZERO
var _walk_target: Vector2 = Vector2.ZERO
var _walk_pause: float = 0.0
var _walking: bool = false
var _idle_texture: Texture2D
var _walk_texture: Texture2D
var _hurt_texture: Texture2D
var _anim_state: String = "idle"
var _anim_time: float = 0.0

@onready var _visual: Node2D = $Visual
@onready var _body: Polygon2D = $Visual/Body
@onready var _sprite: Sprite2D = $Visual/Sprite
@onready var _foot_left: Polygon2D = $Visual/FootLeft
@onready var _foot_right: Polygon2D = $Visual/FootRight
@onready var _name_label: Label = $Visual/NameLabel


func _ready() -> void:
	_boarded = false
	_idle_phase = randf() * TAU
	_anchor = global_position
	_walk_target = _anchor
	_walk_pause = randf_range(0.2, 1.4)
	if data == null:
		push_warning("Passenger: nenhum PassengerData atribuído antes do _ready().")
		return
	if not is_boss and not is_golden and GameManager.has_rule_card("regra_bilhete_dourado_eterno") \
			and randf() < 0.02:
		is_golden = true
	hp_max = GameManager.get_passenger_hp_max(data.cliques_base)
	bilhetes_recompensa = GameManager.get_ticket_reward(data.bilhetes)
	if not is_boss and not is_golden and randf() < GameManager.get_shiny_chance():
		is_shiny = true
	# Dourado/shiny não aplicam escala de estação (anti-composição de renda).
	if is_shiny:
		bilhetes_recompensa = GameManager.get_special_ticket_reward(data.bilhetes, GameManager.balance.shiny_ticket_multiplier)
	if is_golden:
		bilhetes_recompensa = GameManager.get_special_ticket_reward(data.bilhetes, GameManager.balance.golden_ticket_multiplier)
	if is_boss:
		hp_max *= GameManager.balance.boss_hp_multiplier
		bilhetes_recompensa = maxi(1, roundi(float(bilhetes_recompensa) * GameManager.balance.boss_ticket_multiplier))
	hp_atual = hp_max
	_apply_data()
	if is_boss:
		scale = Vector2(1.35, 1.35)
		_name_label.text = "BOSS " + data.nome
	elif is_golden:
		modulate = Color(1.25, 1.08, 0.45, 1.0)
		_name_label.text = "Dourado " + data.nome
	elif is_shiny:
		modulate = Color(1.15, 1.0, 0.55, 1.0)
		_name_label.text = "SHINY " + data.nome
	_refresh_hp_display()
	_name_label.visible = Settings.show_names
	Settings.settings_changed.connect(_on_settings_changed)


func _on_settings_changed() -> void:
	if _name_label != null and not _boarding:
		_name_label.visible = Settings.show_names


func _process(delta: float) -> void:
	if _visual == null:
		return
	_idle_time += delta
	if _boarding:
		_advance_sprite_animation(delta, true)
		if Settings.reduce_animations:
			_visual.position.y = 0.0
			_visual.rotation = 0.0
			return
		# Passinhos rápidos enquanto caminha até a porta do trem.
		var step: float = sin(_idle_time * 14.0 + _idle_phase)
		_visual.position.y = -absf(step) * 5.0
		_visual.rotation = step * 0.06
		_animate_feet(step, 7.0)
		return
	if Settings.reduce_animations:
		_advance_sprite_animation(delta, false)
		_visual.position.y = 0.0
		_visual.rotation = 0.0
		_animate_feet(0.0, 0.0)
		return
	_update_wander(delta)
	_advance_sprite_animation(delta, false)
	var speed_factor: float = 9.0 if _walking else 2.4
	var bob: float = sin(_idle_time * speed_factor + _idle_phase)
	_visual.position.y = -absf(bob) * (4.0 if _walking else 2.0)
	_visual.rotation = bob * (0.05 if _walking else 0.015)
	_animate_feet(bob, 6.0 if _walking else 1.5)
	if GameManager.has_rule_card("regra_ima_passageiros") and not _boarded and hp_atual > 0.0:
		var center: Vector2 = get_viewport_rect().size * 0.5
		var station: Node = get_parent().get_parent() if get_parent() != null else null
		if station != null and station.has_method("get_play_area"):
			center = (station.call("get_play_area") as Rect2).get_center()
		var to_center: Vector2 = center - global_position
		if to_center.length() > 4.0:
			global_position += to_center.normalized() * 14.0 * delta
			_anchor = global_position


## Anda devagar pela plataforma em volta do ponto de spawn, com pausas.
func _update_wander(delta: float) -> void:
	_walking = false
	if _boarded or data == null or hp_atual <= 0.0:
		return
	if _walk_pause > 0.0:
		_walk_pause -= delta
		return
	var to_target: Vector2 = _walk_target - global_position
	if to_target.length() < 6.0:
		_walk_pause = randf_range(0.6, 2.2)
		_walk_target = _anchor + Vector2(randf_range(-72.0, 72.0), randf_range(-26.0, 26.0))
		return
	_walking = true
	global_position += to_target.normalized() * 26.0 * delta
	if absf(to_target.x) > 2.0 and _sprite != null:
		_sprite.flip_h = to_target.x < 0.0


func _animate_feet(step: float, amplitude: float) -> void:
	if _foot_left != null:
		_foot_left.position = Vector2(-13.0 + step * amplitude, 37.0 - maxf(0.0, step) * 4.0)
	if _foot_right != null:
		_foot_right.position = Vector2(13.0 - step * amplitude, 37.0 - maxf(0.0, -step) * 4.0)


## Avança a animação do personagem: idle em pé, walk andando/embarcando e
## hurt (uma vez, até o fim da folha) ao levar dano.
func _advance_sprite_animation(delta: float, boarding: bool) -> void:
	if _sprite == null or _sprite.texture == null:
		return
	if Settings.reduce_animations:
		if _anim_state != "idle":
			_set_animation_state("idle")
		_sprite.frame = 0
		return
	if _anim_state == "hurt" and not boarding:
		_anim_time += delta
		var hurt_frame: int = int(_anim_time * HURT_FPS)
		if hurt_frame < _sprite.hframes:
			_sprite.frame = hurt_frame
			return
		_set_animation_state("idle")
	var desired: String = "walk" if (boarding or _walking) else "idle"
	if _anim_state != desired:
		_set_animation_state(desired)
	_anim_time += delta
	var fps: float = WALK_FPS if desired == "walk" else IDLE_FPS
	if _sprite.hframes > 1:
		_sprite.frame = int(_anim_time * fps) % _sprite.hframes


func _set_animation_state(state: String) -> void:
	_anim_state = state
	_anim_time = 0.0
	var texture: Texture2D = _idle_texture
	if state == "walk" and _walk_texture != null:
		texture = _walk_texture
	elif state == "hurt" and _hurt_texture != null:
		texture = _hurt_texture
	_set_sprite_sheet(texture)


func _set_sprite_sheet(texture: Texture2D) -> void:
	if texture == null:
		return
	_sprite.texture = texture
	_sprite.hframes = maxi(1, int(texture.get_width() / FRAME_SIZE))
	_sprite.vframes = 1
	_sprite.frame = 0


func _play_hurt_animation() -> void:
	if _hurt_texture == null or Settings.reduce_animations:
		return
	_set_animation_state("hurt")


## Aplica cor, sprite (ou corpo fallback) e nome do PassengerData.
func _apply_data() -> void:
	_body.color = data.cor
	_idle_texture = data.sprite
	_walk_texture = data.walk_sprite if data.walk_sprite != null else data.sprite
	_hurt_texture = data.hurt_sprite
	_anim_state = "idle"
	_anim_time = 0.0
	if _idle_texture != null:
		_sprite.visible = true
		_set_sprite_sheet(_idle_texture)
	else:
		_sprite.visible = false
	# O personagem animado já tem corpo inteiro; os pés procedurais só valem
	# para o fallback sem sprite.
	if _foot_left != null:
		_foot_left.visible = _idle_texture == null
	if _foot_right != null:
		_foot_right.visible = _idle_texture == null
	# O corpo circular colorido serve de fundo/identificador visual para o personagem.
	_body.visible = true
	_name_label.text = data.nome
	_name_label.modulate = data.cor.lightened(0.35)


## Aplica dano contínuo ao passageiro, gera número flutuante e verifica embarque.
func receber_dano(dano: float, is_crit: bool = false) -> void:
	if _boarded or data == null or hp_atual <= 0.0:
		return

	var applied_damage: float = maxf(0.0, dano)
	hp_atual = maxf(0.0, hp_atual - applied_damage)
	_play_click_feedback(is_crit)
	_refresh_hp_display()
	if hp_atual > 0.0:
		_play_hurt_animation()

	if hp_atual <= 0.0:
		# Sem assento para ele (ex.: família de 3 com 2 lugares): não embarca,
		# fica na plataforma com HP mínimo até abrir lugar ou o trem partir.
		if not GameManager.can_board_seats(data.assentos, is_boss):
			hp_atual = maxf(1.0, hp_max * 0.05)
			_refresh_hp_display()
			return
		_entrar_no_trem()


## Compatibilidade: aplica um clique com o dano atual do jogador.
func receber_clique() -> void:
	receber_dano(GameManager.get_click_damage())


## Empurra levemente o passageiro para perto do centro do clique (agrupamento).
func aplicar_knockback(world_position: Vector2, intensidade: float) -> void:
	if _boarded or data == null or hp_atual <= 0.0:
		return
	var direction: Vector2 = world_position - global_position
	var distance: float = direction.length()
	if distance <= 0.01:
		return
	var move_distance: float = minf(distance * 0.35, maxf(0.0, intensidade))
	global_position += direction.normalized() * move_distance


## True enquanto ele já ganhou o bilhete e está caminhando até o trem.
## Nesse estado ele não é clicável, não conta como ativo e não bloqueia spawn.
func is_boarding() -> bool:
	return _boarding


## Embarque: o bilhete é emitido na hora (economia intacta) e o passageiro
## caminha até a porta do trem, encolhendo/sumindo ao entrar. Só então é
## liberado — é essa espera que segura a saída do trem no fim da estação.
func _entrar_no_trem() -> void:
	_boarded = true
	_boarding = true
	input_pickable = false
	set_deferred("monitoring", false)
	_name_label.visible = false
	# Atrás do trem (z_index 100): ao chegar na porta, ele some atrás dele.
	z_index = 90
	if not Settings.reduce_animations:
		_set_animation_state("walk")

	_spawn_burst(16, data.cor.lightened(0.25), 150.0, 0.5)

	# Bilhete ganho no clique, sem esperar a caminhada.
	passenger_boarded.emit(bilhetes_recompensa)

	var distance: float = global_position.distance_to(boarding_target)
	var duration: float = clampf(distance / 520.0, 0.40, 1.25)
	if _click_tween != null and _click_tween.is_valid():
		_click_tween.kill()
	_visual.scale = Vector2.ONE
	_boarding_tween = create_tween().bind_node(self)
	_boarding_tween.set_parallel(true)
	_boarding_tween.tween_property(self, "global_position", boarding_target, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Encolhe e apaga no trecho final, como quem entra pela porta.
	_boarding_tween.tween_property(self, "scale", scale * 0.55, duration * 0.30) \
		.set_delay(duration * 0.70)
	_boarding_tween.tween_property(self, "modulate:a", 0.0, duration * 0.25) \
		.set_delay(duration * 0.75)
	_boarding_tween.chain().tween_callback(_finish_boarding)


func _finish_boarding() -> void:
	_boarding = false
	_boarding_tween = null
	boarding_finished.emit()
	queue_free()


## Feedback de clique: "punch" de escala + partículas curtas.
func _play_click_feedback(is_crit: bool = false) -> void:
	_spawn_burst(14 if is_crit else 6, Color(1.0, 0.84, 0.28) if is_crit else data.cor.lightened(0.4), 150.0 if is_crit else 90.0, 0.4 if is_crit else 0.3)
	if Settings.reduce_animations:
		return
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
	burst.amount = Settings.scale_particle_amount(amount)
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


func _refresh_hp_display() -> void:
	# Sem número/barra de HP no personagem (pedido visual): só nome + imagem.
	# Mantido como no-op para compatibilidade com chamadas/testes existentes.
	pass
