extends Node
## Settings (autoload) — configurações do jogador, separadas do save de
## progresso: persistem em user://settings.cfg e sobrevivem ao reset.
## Responsabilidades: carregar/salvar, aplicar áudio (buses Master/Music/SFX),
## janela desktop (resolução/tela cheia/VSync/FPS) e expor preferências
## visuais (partículas, animações, nomes) para as cenas consultarem.

signal settings_changed

const SETTINGS_PATH: String = "user://settings.cfg"
const MUSIC_BUS: String = "Music"
const SFX_BUS: String = "SFX"
## Resoluções oferecidas no desktop (largura × altura).
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(960, 540),
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]
## Qualidade de partículas: 0 = baixa, 1 = média, 2 = alta.
const PARTICLE_MULTIPLIERS: Array[float] = [0.35, 0.65, 1.0]

var master_volume: float = 1.0
var music_volume: float = 0.8
var sfx_volume: float = 1.0
var muted: bool = false
var resolution_index: int = 1
var fullscreen: bool = false
var vsync: bool = true
## 0 = sem limite.
var fps_limit: int = 0
var particle_quality: int = 2
var reduce_animations: bool = false
var show_names: bool = true

## Caminho ativo (pode ser alterado em testes para isolar as settings reais).
var settings_path: String = SETTINGS_PATH


func _ready() -> void:
	load_settings()
	apply_all()


## Define um caminho alternativo (usado pelo smoke test) e recarrega.
func set_settings_path(path: String) -> void:
	settings_path = path
	load_settings()
	apply_all()


func reset_settings_path() -> void:
	settings_path = SETTINGS_PATH
	load_settings()
	apply_all()


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(settings_path) != OK:
		return
	master_volume = clampf(float(config.get_value("audio", "master_volume", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(config.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(config.get_value("audio", "sfx_volume", sfx_volume)), 0.0, 1.0)
	muted = bool(config.get_value("audio", "muted", muted))
	resolution_index = clampi(int(config.get_value("window", "resolution_index", resolution_index)), 0, RESOLUTIONS.size() - 1)
	fullscreen = bool(config.get_value("window", "fullscreen", fullscreen))
	vsync = bool(config.get_value("window", "vsync", vsync))
	fps_limit = int(config.get_value("window", "fps_limit", fps_limit))
	particle_quality = clampi(int(config.get_value("visual", "particle_quality", particle_quality)), 0, 2)
	reduce_animations = bool(config.get_value("visual", "reduce_animations", reduce_animations))
	show_names = bool(config.get_value("visual", "show_names", show_names))


func save_settings() -> bool:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "sfx_volume", sfx_volume)
	config.set_value("audio", "muted", muted)
	config.set_value("window", "resolution_index", resolution_index)
	config.set_value("window", "fullscreen", fullscreen)
	config.set_value("window", "vsync", vsync)
	config.set_value("window", "fps_limit", fps_limit)
	config.set_value("visual", "particle_quality", particle_quality)
	config.set_value("visual", "reduce_animations", reduce_animations)
	config.set_value("visual", "show_names", show_names)
	return config.save(settings_path) == OK


## Aplica tudo (áudio, janela, FPS) sem salvar. Chamado ao abrir o jogo.
func apply_all() -> void:
	apply_audio()
	apply_window()
	Engine.max_fps = fps_limit


func apply_audio() -> void:
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	_set_bus_volume("Master", master_volume)
	_set_bus_volume(MUSIC_BUS, music_volume)
	_set_bus_volume(SFX_BUS, sfx_volume)
	var master_index: int = AudioServer.get_bus_index("Master")
	if master_index >= 0:
		AudioServer.set_bus_mute(master_index, muted)


## Janela só faz sentido no desktop; web/mobile/headless ignoram.
func apply_window() -> void:
	if not is_desktop():
		return
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var size: Vector2i = RESOLUTIONS[resolution_index]
	DisplayServer.window_set_size(size)
	# Centraliza na tela atual.
	var screen: int = DisplayServer.window_get_current_screen()
	var screen_size: Vector2i = DisplayServer.screen_get_size(screen)
	var screen_position: Vector2i = DisplayServer.screen_get_position(screen)
	DisplayServer.window_set_position(screen_position + (screen_size - size) / 2)


func is_desktop() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	return OS.has_feature("windows") or OS.has_feature("linux") or OS.has_feature("macos")


## Multiplicador de quantidade de partículas conforme a qualidade.
func get_particle_multiplier() -> float:
	if reduce_animations:
		return minf(PARTICLE_MULTIPLIERS[particle_quality], 0.35)
	return PARTICLE_MULTIPLIERS[particle_quality]


## Quantidade de partículas já escalada (mínimo 1 quando base > 0).
func scale_particle_amount(base_amount: int) -> int:
	if base_amount <= 0:
		return 0
	return maxi(1, roundi(float(base_amount) * get_particle_multiplier()))


# --- Setters: aplicam, salvam e avisam quem escuta -------------------------

func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_commit_audio()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_commit_audio()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_commit_audio()


func set_muted(value: bool) -> void:
	muted = value
	_commit_audio()


func set_resolution_index(value: int) -> void:
	resolution_index = clampi(value, 0, RESOLUTIONS.size() - 1)
	apply_window()
	_commit()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	apply_window()
	_commit()


func set_vsync(value: bool) -> void:
	vsync = value
	apply_window()
	_commit()


func set_fps_limit(value: int) -> void:
	fps_limit = maxi(0, value)
	Engine.max_fps = fps_limit
	_commit()


func set_particle_quality(value: int) -> void:
	particle_quality = clampi(value, 0, 2)
	_commit()


func set_reduce_animations(value: bool) -> void:
	reduce_animations = value
	_commit()


func set_show_names(value: bool) -> void:
	show_names = value
	_commit()


func _commit_audio() -> void:
	apply_audio()
	_commit()


func _commit() -> void:
	save_settings()
	settings_changed.emit()


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")


func _set_bus_volume(bus_name: String, linear: float) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	# linear_to_db(0) = -inf; o piso de -80 dB é silêncio prático.
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.0001)))
