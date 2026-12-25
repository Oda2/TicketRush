extends SceneTree
## Gera as folhas de animação dos passageiros a partir dos pacotes Chibi da
## CraftPix em `temp/` (ignorado pelo Git).
##
## Uso (na raiz do projeto):
##   godot --headless --path . --script tools/build_passenger_sprites.gd
##
## Cada um dos 25 passageiros recebe um personagem único (9 pacotes × 3
## variações de paleta = 27 personagens). São geradas três folhas horizontais
## de 100×100 por quadro em `assets/sprites/passengers/`:
##   <id>_idle.png  (18 quadros, Idle)
##   <id>_walk.png  (24 quadros, Walking)
##   <id>_hurt.png  (12 quadros, Hurt)

const SOURCE_ROOT := "temp"
const OUTPUT_DIR := "res://assets/sprites/passengers"
const FRAME_SIZE := 100
## Recorte quadrado (no quadro 900×900 de origem) que enquadra todos os
## personagens e animações com margem, mantendo a mesma escala entre eles.
const CROP_RECT := Rect2i(30, 120, 700, 700)
const ANIMATIONS := {
	"idle": "Idle",
	"walk": "Walking",
	"hurt": "Hurt",
}

## pacote -> pasta em temp/ e nomes das 3 variações de personagem.
const PACKS := {
	"forest_ranger": {
		"dir": "craftpix-net-619226-free-forest-ranger-chibi-character-sprites",
		"variants": ["Forest_Ranger_1", "Forest_Ranger_2", "Forest_Ranger_3"],
	},
	"valkyrie": {
		"dir": "craftpix-net-469596-free-chibi-valkyrie-character-sprites",
		"variants": ["Valkyrie_1", "Valkyrie_2", "Valkyrie_3"],
	},
	"skeleton_crusader": {
		"dir": "craftpix-net-166787-free-chibi-skeleton-crusader-character-sprites",
		"variants": ["Skeleton_Crusader_1", "Skeleton_Crusader_2", "Skeleton_Crusader_3"],
	},
	"minotaur": {
		"dir": "craftpix-net-534656-free-minotaur-chibi-character-sprites",
		"variants": ["Minotaur_1", "Minotaur_2", "Minotaur_3"],
	},
	"golem": {
		"dir": "craftpix-891123-free-golems-chibi-2d-game-sprites",
		"variants": ["Golem_1", "Golem_2", "Golem_3"],
	},
	"reaper_man": {
		"dir": "craftpix-904589-free-reaper-man-chibi-2d-game-sprites",
		"variants": ["Reaper_Man_1", "Reaper_Man_2", "Reaper_Man_3"],
	},
	"fallen_angel": {
		"dir": "craftpix-991117-free-fallen-angel-chibi-2d-game-sprites",
		"variants": ["Fallen_Angels_1", "Fallen_Angels_2", "Fallen_Angels_3"],
	},
	"dark_oracle": {
		"dir": "craftpix-net-919731-free-chibi-dark-oracle-character-sprites",
		"variants": ["Dark_Oracle_1", "Dark_Oracle_2", "Dark_Oracle_3"],
	},
	"bloody_alchemist": {
		"dir": "craftpix-net-938458-free-bloody-alchemist-chibi-character-sprites",
		"variants": ["Bloody_Alchemist_1", "Bloody_Alchemist_2", "Bloody_Alchemist_3"],
	},
}

## passageiro -> [pacote, índice da variação (0–2)].
const PASSENGER_SPRITES := {
	# Tier 1
	"comum": ["forest_ranger", 0],
	"comum_veloz": ["forest_ranger", 1],
	"comum_solteiro": ["forest_ranger", 2],
	"estudante": ["dark_oracle", 0],
	"peregrino": ["valkyrie", 0],
	# Tier 2
	"viajante": ["valkyrie", 1],
	"comum_pacifico": ["fallen_angel", 0],
	"digital_nomad": ["dark_oracle", 1],
	"negociador": ["dark_oracle", 2],
	"trabalhador": ["golem", 0],
	# Tier 3
	"forte": ["minotaur", 0],
	"turista": ["valkyrie", 2],
	"empreendedor": ["bloody_alchemist", 0],
	"empresario": ["golem", 1],
	"atleta": ["minotaur", 1],
	# Tier 4
	"artista_plastico": ["bloody_alchemist", 1],
	"celebridade": ["fallen_angel", 1],
	"artista": ["fallen_angel", 2],
	"elite": ["skeleton_crusader", 0],
	"gancho_principal": ["reaper_man", 0],
	# Tier 5
	"vip_ultimate": ["skeleton_crusader", 1],
	"lendario": ["skeleton_crusader", 2],
	"lenda_viva": ["minotaur", 2],
	"high_roller": ["reaper_man", 1],
	"mega_sorte": ["reaper_man", 2],
}


func _init() -> void:
	var out_dir_abs: String = ProjectSettings.globalize_path(OUTPUT_DIR)
	DirAccess.make_dir_recursive_absolute(out_dir_abs)
	var generated := 0
	var failed := false
	for passenger_id in PASSENGER_SPRITES:
		var mapping: Array = PASSENGER_SPRITES[passenger_id]
		var pack: Dictionary = PACKS[mapping[0]]
		var variant: String = pack["variants"][int(mapping[1])]
		var source_dir: String = "%s/%s/%s/PNG/PNG Sequences" % [SOURCE_ROOT, pack["dir"], variant]
		for anim_key in ANIMATIONS:
			var anim_folder: String = ANIMATIONS[anim_key]
			var sheet := _build_sheet(source_dir + "/" + anim_folder)
			if sheet == null:
				printerr("Falha ao gerar %s_%s (origem: %s/%s)" % [passenger_id, anim_key, source_dir, anim_folder])
				failed = true
				continue
			var out_path: String = "%s/%s_%s.png" % [out_dir_abs, passenger_id, anim_key]
			var err: int = sheet.save_png(out_path)
			if err != OK:
				printerr("Falha ao salvar %s (erro %d)" % [out_path, err])
				failed = true
				continue
			generated += 1
			print("gerado: %s (%d quadros)" % [out_path.get_file(), sheet.get_width() / FRAME_SIZE])
	quit(1 if failed else 0)


func _build_sheet(frames_abs_dir: String) -> Image:
	var dir := DirAccess.open(frames_abs_dir)
	if dir == null:
		return null
	var files: Array[String] = []
	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while file_name != "":
		if file_name.ends_with(".png"):
			files.append(file_name)
		file_name = dir.get_next()
	files.sort()
	if files.is_empty():
		return null
	var sheet := Image.create(files.size() * FRAME_SIZE, FRAME_SIZE, false, Image.FORMAT_RGBA8)
	for i in files.size():
		var frame := Image.load_from_file(frames_abs_dir + "/" + files[i])
		if frame == null:
			return null
		if frame.get_format() != Image.FORMAT_RGBA8:
			frame.convert(Image.FORMAT_RGBA8)
		var cropped := frame.get_region(CROP_RECT)
		cropped.resize(FRAME_SIZE, FRAME_SIZE, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(cropped, Rect2i(0, 0, FRAME_SIZE, FRAME_SIZE), Vector2i(i * FRAME_SIZE, 0))
	return sheet
