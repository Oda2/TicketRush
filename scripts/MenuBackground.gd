class_name MenuBackground
extends Control
## Fundo animado do menu principal: céu, colinas, trilhos e um trem
## atravessando a tela com fumacinha, em loop. Só desenho (sem assets).

var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)
	Settings.settings_changed.connect(queue_redraw)


func _process(delta: float) -> void:
	if Settings.reduce_animations:
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var rect: Rect2 = get_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var w: float = rect.size.x
	var h: float = rect.size.y
	# Céu em faixas (gradiente simples).
	var sky_top := Color(0.05, 0.09, 0.20)
	var sky_bottom := Color(0.16, 0.30, 0.48)
	var bands: int = 24
	for i in bands:
		var t: float = float(i) / float(bands)
		draw_rect(Rect2(0, h * t * 0.78, w, h * 0.78 / bands + 1.0), sky_top.lerp(sky_bottom, t))
	# Estrelas piscando.
	for i in 70:
		var sx: float = fmod(float(i * 173 + 41), w)
		var sy: float = fmod(float(i * 97 + 13), h * 0.45)
		var tw: float = 0.35 + 0.65 * absf(sin(_time * 1.7 + float(i)))
		draw_circle(Vector2(sx, sy), 1.6, Color(1, 1, 1, 0.55 * tw))
	# Lua.
	var moon := Vector2(w * 0.86, h * 0.16)
	draw_circle(moon, 34.0, Color(0.98, 0.94, 0.78, 0.95))
	draw_circle(moon + Vector2(-14, -8), 30.0, sky_top.lerp(sky_bottom, 0.25))
	# Colinas em duas camadas deslizando devagar (parallax).
	_draw_hills(h * 0.66, 46.0, _time * 6.0, Color(0.10, 0.22, 0.30))
	_draw_hills(h * 0.74, 34.0, _time * 14.0, Color(0.07, 0.16, 0.22))
	# Chão / plataforma.
	draw_rect(Rect2(0, h * 0.80, w, h * 0.20), Color(0.09, 0.11, 0.16))
	# Trilhos com dormentes em movimento.
	var rail_y: float = h * 0.865
	draw_rect(Rect2(0, rail_y, w, 5.0), Color(0.62, 0.66, 0.72))
	draw_rect(Rect2(0, rail_y + 16.0, w, 5.0), Color(0.45, 0.48, 0.55))
	var sleeper_gap: float = 54.0
	var offset: float = fmod(_time * 190.0, sleeper_gap)
	for x in range(-1, int(w / sleeper_gap) + 2):
		draw_rect(Rect2(float(x) * sleeper_gap - offset, rail_y - 3.0, 30.0, 26.0), Color(0.23, 0.16, 0.11))
	_draw_train(w, rail_y)


func _draw_hills(base_y: float, amp: float, shift: float, color: Color) -> void:
	var w: float = get_rect().size.x
	var points := PackedVector2Array()
	var step: float = 40.0
	var x: float = -step
	while x <= w + step:
		var y: float = base_y - absf(sin((x + shift) * 0.008)) * amp
		points.append(Vector2(x, y))
		x += step
	points.append(Vector2(w + step, get_rect().size.y))
	points.append(Vector2(-step, get_rect().size.y))
	draw_colored_polygon(points, color)


func _draw_train(w: float, rail_y: float) -> void:
	# Trem atravessa em loop (~14 s), balançando de leve.
	var cycle: float = fmod(_time, 14.0) / 14.0
	var train_w: float = 430.0
	var x: float = lerpf(-train_w - 60.0, w + 60.0, cycle)
	var bob: float = sin(_time * 18.0) * 1.6
	var body_y: float = rail_y - 92.0 + bob
	var body := Color(0.10, 0.38, 0.78)
	var dark := Color(0.05, 0.10, 0.22)
	# Fumacinha saindo da chaminé.
	for i in 9:
		var age: float = fmod(_time * 1.4 + float(i) / 9.0, 1.0)
		var puff := Vector2(x + 52.0 - age * 70.0, body_y - 26.0 - age * 74.0)
		draw_circle(puff, 8.0 + age * 22.0, Color(0.92, 0.94, 0.97, 0.38 * (1.0 - age)))
	# Vagões + locomotiva.
	for car in 3:
		var cx: float = x + float(car) * 118.0
		draw_rect(Rect2(cx, body_y, 108.0, 74.0), body if car < 2 else Color(0.08, 0.30, 0.66))
		draw_rect(Rect2(cx, body_y + 58.0, 108.0, 8.0), Color(0.98, 0.66, 0.10))
		for win in 3:
			var lit: float = 0.75 + 0.25 * sin(_time * 3.0 + float(car * 3 + win))
			draw_rect(Rect2(cx + 12.0 + float(win) * 32.0, body_y + 14.0, 22.0, 26.0), Color(1.0, 0.85, 0.45, lit))
	# Chaminé e cabine.
	draw_rect(Rect2(x + 42.0, body_y - 24.0, 20.0, 26.0), dark)
	draw_rect(Rect2(x + 330.0, body_y - 30.0, 74.0, 104.0), Color(0.08, 0.30, 0.66))
	draw_rect(Rect2(x + 344.0, body_y - 18.0, 44.0, 36.0), Color(0.55, 0.85, 1.0, 0.95))
	# Rodas girando.
	for i in 7:
		var wx: float = x + 26.0 + float(i) * 56.0
		var wy: float = rail_y - 8.0 + bob
		draw_circle(Vector2(wx, wy), 15.0, dark)
		var a: float = _time * 9.0
		draw_line(Vector2(wx, wy), Vector2(wx, wy) + Vector2(cos(a), sin(a)) * 12.0, Color(0.8, 0.83, 0.88), 3.0)
		draw_line(Vector2(wx, wy), Vector2(wx, wy) + Vector2(cos(a + PI), sin(a + PI)) * 12.0, Color(0.8, 0.83, 0.88), 3.0)
