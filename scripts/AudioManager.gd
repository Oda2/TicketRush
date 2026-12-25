extends Node
## AudioManager (autoload) — música de menu/estação em loop e SFX de eventos,
## sempre pelos buses Music/SFX que as Configurações controlam.
## Assets CC0 (ver CREDITS.md). Se um arquivo faltar, o jogo segue sem som
## naquele canal (fallback silencioso), nunca quebra.

const MUSIC_MENU: String = "res://assets/audio/music_menu.ogg"
const MUSIC_STATION: String = "res://assets/audio/music_station.ogg"
const SFX_PATHS: Dictionary = {
	"click": "res://assets/audio/sfx_click.ogg",
	"board": "res://assets/audio/sfx_board.ogg",
	"coin": "res://assets/audio/sfx_coin.ogg",
	"levelup": "res://assets/audio/sfx_levelup.ogg",
	"boss": "res://assets/audio/sfx_boss.ogg",
	"unlock": "res://assets/audio/sfx_unlock.ogg",
}
const SFX_POOL_SIZE: int = 8
const COIN_THROTTLE_MSEC: int = 180

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary = {}
var _current_music: String = ""
var _last_coins: int = -1
var _last_coin_msec: int = 0


func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = Settings.MUSIC_BUS
	_music_player.volume_db = -8.0
	add_child(_music_player)
	for i in SFX_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = Settings.SFX_BUS
		add_child(player)
		_sfx_players.append(player)
	for key in SFX_PATHS:
		if ResourceLoader.exists(SFX_PATHS[key]):
			_sfx_streams[key] = load(SFX_PATHS[key])
	GameManager.level_up_gained.connect(func(_level: int) -> void: play_sfx("levelup"))
	GameManager.tier_unlocked.connect(func(_tier: int) -> void: play_sfx("unlock"))
	GameManager.coins_changed.connect(_on_coins_changed)


func _exit_tree() -> void:
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	for player in _sfx_players:
		player.stop()
		player.stream = null
	_sfx_streams.clear()
	_current_music = ""


## Headless (CI/testes): carrega a trilha mas não toca. Tocar Ogg e sair
## poucos frames depois vaza o playback ("resources still in use at
## exit", ERROR que o CI trata como falha no startup) e não há saída
## de áudio para ouvir mesmo.
func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Trilha do menu principal em loop.
func play_menu_music() -> void:
	_play_music(MUSIC_MENU)


## Trilha da estação em loop (mais animada que a do menu).
func play_station_music() -> void:
	_play_music(MUSIC_STATION)


func stop_music() -> void:
	_current_music = ""
	_music_player.stop()


func current_music_path() -> String:
	return _current_music


func is_music_playing() -> bool:
	return _music_player != null and _music_player.playing


func music_stream_loaded() -> bool:
	return _music_player != null and _music_player.stream != null


## Toca um SFX pelo nome ("click", "board", "coin", "levelup", "boss",
## "unlock"). Nome/arquivo ausente = silêncio, sem erro.
func play_sfx(sfx_name: String, volume_db: float = 0.0) -> void:
	if not _sfx_streams.has(sfx_name):
		return
	for player in _sfx_players:
		if not player.playing:
			player.stream = _sfx_streams[sfx_name]
			player.volume_db = volume_db
			player.pitch_scale = randf_range(0.97, 1.03)
			if not _is_headless():
				player.play()
			return


func _play_music(path: String) -> void:
	if _current_music == path and _music_player.playing:
		return
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_music_player.stream = stream
	_current_music = path
	if not _is_headless():
		_music_player.play()


func _on_coins_changed(value: int) -> void:
	var gained: bool = _last_coins >= 0 and value > _last_coins
	_last_coins = value
	if not gained:
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_coin_msec < COIN_THROTTLE_MSEC:
		return
	_last_coin_msec = now
	play_sfx("coin", -10.0)
