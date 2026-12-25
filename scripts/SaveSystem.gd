extends Node
## SaveSystem (autoload) — leitura e escrita do save em JSON (user://save.json).
## Responsabilidade única: persistir/serializar um Dictionary. Nada de regras de jogo aqui.
## Escrita atômica (arquivo .tmp + rename) com backup automático (.bak).

## Caminho padrão do arquivo de save dentro da pasta de usuário do jogo.
const SAVE_PATH: String = "user://save.json"
## Versão do formato do save (para migrações).
const SAVE_VERSION: int = 3

## Emitido depois que o arquivo é gravado com sucesso.
signal game_saved
## Emitido depois que o arquivo é lido e convertido em Dictionary com sucesso.
signal game_loaded

## Caminho ativo (pode ser alterado em testes para isolar o save real).
var save_path: String = SAVE_PATH


## Define um caminho alternativo de save (usado pelo smoke test).
func set_save_path(path: String) -> void:
	save_path = path


## Restaura o caminho padrão de save.
func reset_save_path() -> void:
	save_path = SAVE_PATH


func get_backup_path() -> String:
	return save_path + ".bak"


func get_temp_path() -> String:
	return save_path + ".tmp"


## Backup guardado antes do reset de progresso. Fica fora do caminho de
## leitura (load_game não o usa), para o reset não "ressuscitar" no próximo
## boot; serve de rede de segurança para restauração manual.
func get_pre_reset_backup_path() -> String:
	return save_path + ".pre-reset.bak"


## Retorna true se existe um arquivo de save primário no disco.
func has_save() -> bool:
	return FileAccess.file_exists(save_path)


## Retorna true se existe um backup de save no disco.
func has_backup() -> bool:
	return FileAccess.file_exists(get_backup_path())


## Copia o save primário válido para .bak sem alterar o primário.
## Usado antes de migrações de versão para preservar o save original.
func backup_current() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var save_abs: String = ProjectSettings.globalize_path(save_path)
	var backup_abs: String = ProjectSettings.globalize_path(get_backup_path())
	if FileAccess.file_exists(get_backup_path()):
		DirAccess.remove_absolute(backup_abs)
	return DirAccess.copy_absolute(save_abs, backup_abs) == OK


## Copia o save primário válido para o backup pré-reset, sem tocar no
## primário. Retorna false se não houver save válido para preservar.
func backup_before_reset() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var save_abs: String = ProjectSettings.globalize_path(save_path)
	var backup_abs: String = ProjectSettings.globalize_path(get_pre_reset_backup_path())
	if FileAccess.file_exists(get_pre_reset_backup_path()):
		DirAccess.remove_absolute(backup_abs)
	return DirAccess.copy_absolute(save_abs, backup_abs) == OK


## Grava o dicionário informado como JSON de forma atômica (tmp + rename),
## mantendo o save anterior em .bak. Retorna true em caso de sucesso.
func save_game(data: Dictionary) -> bool:
	var payload: Dictionary = data.duplicate(true)
	payload["version"] = SAVE_VERSION
	payload["saved_at"] = Time.get_datetime_string_from_system(true)

	var temp_path: String = get_temp_path()
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_error("SaveSystem: falha ao abrir %s para escrita (erro %d)." % [temp_path, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()

	var temp_abs: String = ProjectSettings.globalize_path(temp_path)
	var save_abs: String = ProjectSettings.globalize_path(save_path)
	var backup_abs: String = ProjectSettings.globalize_path(get_backup_path())

	# Mantém a versão anterior como backup antes de substituir.
	if FileAccess.file_exists(save_path):
		if FileAccess.file_exists(get_backup_path()):
			DirAccess.remove_absolute(backup_abs)
		DirAccess.copy_absolute(save_abs, backup_abs)

	var err: Error = DirAccess.rename_absolute(temp_abs, save_abs)
	if err != OK:
		# Em sistemas onde rename não sobrescreve, remove o antigo e tenta de novo.
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_abs)
		err = DirAccess.rename_absolute(temp_abs, save_abs)
	if err != OK:
		push_error("SaveSystem: falha ao mover save temporário para %s (erro %d)." % [save_path, err])
		DirAccess.remove_absolute(temp_abs)
		return false

	game_saved.emit()
	return true


## Lê o save do disco (primário; se ausente/corrompido tenta o backup .bak).
## Retorna {} se não existir nenhum save válido.
func load_game() -> Dictionary:
	var primary: Dictionary = _read_json_file(save_path)
	if not primary.is_empty():
		game_loaded.emit()
		return primary

	var backup_path: String = get_backup_path()
	var backup: Dictionary = _read_json_file(backup_path)
	if not backup.is_empty():
		push_warning("SaveSystem: save principal inválido/ausente; usando backup %s." % backup_path)
		game_loaded.emit()
		return backup
	return {}


func _read_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("SaveSystem: falha ao abrir %s para leitura (erro %d)." % [path, FileAccess.get_open_error()])
		return {}
	var content: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(content)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("SaveSystem: save corrompido ou inválido em %s." % path)
		return {}
	return parsed as Dictionary


## Apaga save primário, backup e temporário (o backup pré-reset é mantido).
## Retorna true se não restar nenhum arquivo de save ativo.
func delete_save() -> bool:
	var ok: bool = true
	for path in [save_path, get_backup_path(), get_temp_path()]:
		if not FileAccess.file_exists(path):
			continue
		var err: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if err != OK:
			push_error("SaveSystem: não foi possível apagar %s (erro %d)." % [path, err])
			ok = false
	return ok
