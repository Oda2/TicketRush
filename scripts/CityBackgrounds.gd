class_name CityBackgrounds
extends RefCounted
## Catálogo dos fundos de cidade CraftPix e regra de troca por estação.
## Cada cidade cobre STATIONS_PER_CITY estações consecutivas; depois da
## última cidade o ciclo recomeça.

const CITY_TEXTURES: Array[Texture2D] = [
	preload("res://assets/sprites/backgrounds/city_1.png"),
	preload("res://assets/sprites/backgrounds/city_2.png"),
	preload("res://assets/sprites/backgrounds/city_3.png"),
	preload("res://assets/sprites/backgrounds/city_4.png"),
]
const CITY_NAMES: Array[String] = [
	"Distrito Neon",
	"Vila Synth",
	"Torre Ciano",
	"Subúrbio Âmbar",
]
## Quantas estações cada cidade permanece antes de trocar o fundo.
const STATIONS_PER_CITY: int = 5


static func get_city_count() -> int:
	return CITY_TEXTURES.size()


static func get_city_index(station_number: int) -> int:
	var city_count: int = CITY_TEXTURES.size()
	if city_count <= 0:
		return 0
	var zero_based: int = maxi(0, station_number - 1)
	return int(zero_based / STATIONS_PER_CITY) % city_count


static func get_city_number(station_number: int) -> int:
	return get_city_index(station_number) + 1


static func get_city_name(station_number: int) -> String:
	var index: int = get_city_index(station_number)
	if index < 0 or index >= CITY_NAMES.size():
		return ""
	return CITY_NAMES[index]


static func get_texture(station_number: int) -> Texture2D:
	var index: int = get_city_index(station_number)
	if index < 0 or index >= CITY_TEXTURES.size():
		return null
	return CITY_TEXTURES[index]


static func get_station_in_city(station_number: int) -> int:
	return ((maxi(1, station_number) - 1) % STATIONS_PER_CITY) + 1
