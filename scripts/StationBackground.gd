class_name StationBackground
extends CanvasLayer
## Fundo de cidade da estação: troca de textura conforme a estação atual
## (uma cidade a cada CityBackgrounds.STATIONS_PER_CITY estações).

@onready var _texture_rect: TextureRect = $Texture

var _station_number: int = 1


func _ready() -> void:
	layer = -10
	apply_station(GameManager.line_station)


func get_station_number() -> int:
	return _station_number


func get_city_index() -> int:
	return CityBackgrounds.get_city_index(_station_number)


func get_city_name() -> String:
	return CityBackgrounds.get_city_name(_station_number)


func get_current_texture() -> Texture2D:
	if _texture_rect == null:
		return null
	return _texture_rect.texture


func apply_station(station_number: int) -> void:
	_station_number = maxi(1, station_number)
	if _texture_rect == null:
		_texture_rect = get_node_or_null("Texture") as TextureRect
	if _texture_rect == null:
		return
	_texture_rect.texture = CityBackgrounds.get_texture(_station_number)
