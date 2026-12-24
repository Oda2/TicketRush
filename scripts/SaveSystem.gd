extends Node
## SaveSystem (autoload) — leitura e escrita do save em JSON (user://save.json).
## Responsabilidade única: persistir/serializar um Dictionary. Nada de regras de jogo aqui.

## Caminho do arquivo de save dentro da pasta de usuário do jogo.
const SAVE_PATH: String = "user://save.json"
## Versão do formato do save (para futuras migrações).
const SAVE_VERSION: int = 1

## Emitido depois que o arquivo é gravado com sucesso.
signal game_saved
## Emitido depois que o arquivo é lido e convertido em Dictionary com sucesso.
signal game_loaded

## Retorna true se existe um arquivo de save no disco.
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

## Grava o dicionário informado como JSON. Retorna true em caso de sucesso.
func save_game(data: Dictionary) -> bool:
	var payload: Dictionary = data.duplicate(true)
	payload["version"] = SAVE_VERSION
	payload["saved_at"] = Time.get_datetime_string_from_system(true)

	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveSystem: falha ao abrir %s para escrita (erro %d)." % [SAVE_PATH, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	game_saved.emit()
	return true

## Lê o save do disco. Retorna {} se o arquivo não existir ou estiver corrompido.
func load_game() -> Dictionary:
	if not has_save():
		return {}

	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("SaveSystem: falha ao abrir %s para leitura (erro %d)." % [SAVE_PATH, FileAccess.get_open_error()])
		return {}
	var content: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(content)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("SaveSystem: save corrompido ou inválido em %s." % SAVE_PATH)
		return {}

	game_loaded.emit()
	return parsed as Dictionary

## Apaga o save do disco. Retorna true se não existir mais arquivo de save.
func delete_save() -> bool:
	if not has_save():
		return true
	var absolute_path: String = ProjectSettings.globalize_path(SAVE_PATH)
	var err: Error = DirAccess.remove_absolute(absolute_path)
	if err != OK:
		push_error("SaveSystem: não foi possível apagar %s (erro %d)." % [SAVE_PATH, err])
		return false
	return true
