class_name MenuBackground
extends Control
## Fundo animado do menu principal: cidade CraftPix da próxima estação,
## trilhos e o trem do pacote CraftPix (vagão + locomotiva) atravessando
## a tela em loop, com as portas abrindo e fechando.

const CARRIAGE_TEXTURE = preload("res://assets/sprites/train_carriage.png")
const LOCOMOTIVE_TEXTURE = preload("res://assets/sprites/train_locomotive.png")
const DOOR_DOUBLE_TEXTURE = preload("res://assets/sprites/train_door_double.png")
const DOOR_SINGLE_TEXTURE = preload("res://assets/sprites/train_door_single.png")
const TRAIN_SCALE: float = 2.0
const TRAIN_MODULE_SIZE := Vector2(150.0, 81.0)
const DOOR_FRAME_SIZE := Vector2(32.0, 42.0)
const DOOR_FRAMES: int = 6
## Origem do quadro da porta dentro de cada módulo (150×81).
const CARRIAGE_DOOR_ORIGIN := Vector2(34.0, 19.0)
const LOCOMOTIVE_DOOR_ORIGIN := Vector2(56.0, 19.0)

var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(true)
	Settings.settings_changed.connect(queue_redraw)


func _process(delta: float) -> void:
	if Settings.reduce_animations:
		return
	_time += delta
	queue_redraw()


func get_background_texture() -> Texture2D:
	return CityBackgrounds.get_texture(maxi(1, GameManager.line_station))


func _draw() -> void:
	var rect: Rect2 = get_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var w: float = rect.size.x
	var h: float = rect.size.y
	# Cidade da próxima estação como pano de fundo.
	var texture: Texture2D = get_background_texture()
	if texture != null:
		_draw_texture_cover(texture, rect)
	else:
		draw_rect(rect, Color(0.055, 0.078, 0.125))
	# Véu azul-marinho em degradê: topo mais fechado, miolo respirando.
	for i in range(24):
		var t: float = float(i) / 23.0
		var alpha: float = lerpf(0.52, 0.16, sin(t * PI))
		draw_rect(Rect2(0, h * t, w, h / 24.0 + 1.0), Color(0.02, 0.045, 0.09, alpha))
	# Halo quente das luminárias da plataforma.
	for lamp_x in [0.08, 0.92]:
		var center := Vector2(w * lamp_x, h * 0.30)
		for ring in range(5, 0, -1):
			draw_circle(center, float(ring) * 26.0, Color(1.0, 0.76, 0.35, 0.028))
		draw_circle(center, 5.0, Color(1.0, 0.85, 0.5, 0.9))
	# Chão / plataforma.
	draw_rect(Rect2(0, h * 0.80, w, h * 0.20), Color(0.04, 0.06, 0.10, 0.55))
	# Faixa de segurança amarela da borda da plataforma.
	draw_rect(Rect2(0, h * 0.80, w, 4.0), Color(0.98, 0.72, 0.25, 0.75))
	# Trilhos com dormentes em movimento.
	var rail_y: float = h * 0.865
	draw_rect(Rect2(0, rail_y, w, 5.0), Color(0.62, 0.66, 0.72))
	draw_rect(Rect2(0, rail_y + 16.0, w, 5.0), Color(0.45, 0.48, 0.55))
	var sleeper_gap: float = 54.0
	var offset: float = fmod(_time * 190.0, sleeper_gap)
	for x in range(-1, int(w / sleeper_gap) + 2):
		draw_rect(Rect2(float(x) * sleeper_gap - offset, rail_y - 3.0, 30.0, 26.0), Color(0.23, 0.16, 0.11))
	_draw_train(w, rail_y)


func _draw_texture_cover(texture: Texture2D, rect: Rect2) -> void:
	var tex_size: Vector2 = texture.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return
	var scale_factor: float = maxf(rect.size.x / tex_size.x, rect.size.y / tex_size.y)
	var draw_size: Vector2 = tex_size * scale_factor
	var offset: Vector2 = rect.position + (rect.size - draw_size) * 0.5
	draw_texture_rect(texture, Rect2(offset, draw_size), false)


## Quadro (0–5) das portas do trem no menu: fecha, abre, segura e fecha.
func get_door_frame(at_time: float = -1.0) -> int:
	if Settings.reduce_animations:
		return 0
	var t: float = _time if at_time < 0.0 else at_time
	var cycle: float = fposmod(t, 5.2)
	var amount: float = 0.0
	if cycle >= 1.2 and cycle < 1.8:
		amount = (cycle - 1.2) / 0.6
	elif cycle >= 1.8 and cycle < 3.4:
		amount = 1.0
	elif cycle >= 3.4 and cycle < 4.0:
		amount = 1.0 - (cycle - 3.4) / 0.6
	return roundi(clampf(amount, 0.0, 1.0) * float(DOOR_FRAMES - 1))


func _draw_train(w: float, rail_y: float) -> void:
	# Trem de dois carros atravessa em loop (~14 s), balançando de leve.
	var cycle: float = fmod(_time, 14.0) / 14.0
	var module_size: Vector2 = TRAIN_MODULE_SIZE * TRAIN_SCALE
	var train_w: float = module_size.x * 2.0
	var x: float = lerpf(-train_w - 60.0, w + 60.0, cycle)
	var bob: float = sin(_time * 18.0) * 1.6
	var top_y: float = rail_y + 8.0 - module_size.y + bob
	var carriage_pos := Vector2(x, top_y)
	var locomotive_pos := Vector2(x + module_size.x, top_y)
	draw_texture_rect(CARRIAGE_TEXTURE, Rect2(carriage_pos, module_size), false)
	draw_texture_rect(LOCOMOTIVE_TEXTURE, Rect2(locomotive_pos, module_size), false)
	# Portas animadas sobrepostas aos módulos (quadros de 32×42).
	var frame: int = get_door_frame()
	var src := Rect2(float(frame) * DOOR_FRAME_SIZE.x, 0.0, DOOR_FRAME_SIZE.x, DOOR_FRAME_SIZE.y)
	var door_size: Vector2 = DOOR_FRAME_SIZE * TRAIN_SCALE
	draw_texture_rect_region(
		DOOR_DOUBLE_TEXTURE,
		Rect2(carriage_pos + CARRIAGE_DOOR_ORIGIN * TRAIN_SCALE, door_size),
		src)
	draw_texture_rect_region(
		DOOR_SINGLE_TEXTURE,
		Rect2(locomotive_pos + LOCOMOTIVE_DOOR_ORIGIN * TRAIN_SCALE, door_size),
		src)
