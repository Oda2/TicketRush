extends Node
## GameManager (autoload) — estado econômico e de progressão do jogador.
## Toda a regra de moedas, bilhetes, XP, níveis e habilidades vive aqui.
## A UI apenas escuta os sinais emitidos por este nó (nunca acessa regras diretamente).

signal coins_changed(value: int)
signal tickets_changed(value: int)
signal xp_changed(value: int)
signal level_changed(value: int)
## Emitido quando o conjunto de habilidades desbloqueadas muda (compra ou load).
signal skills_changed()

## Caminho dos valores-base de balanceamento (Resource, nunca hardcoded na lógica).
## Obs.: é carregado em runtime (var) e não como const preload, pois o GDScript
## pode dobrar propriedades de recursos pré-carregados em constantes de compilação.
const BALANCE_PATH: String = "res://resources/balance.tres"
## Pasta com os recursos de habilidade (.tres).
const SKILLS_DIR: String = "res://resources/skills"
## Ordem de exibição das categorias na árvore de habilidades.
const CATEGORY_ORDER: Array[String] = ["raio", "forca", "tempo", "valor", "spawn", "inicio", "xp"]

# --- Estado persistido ---
var coins: int = 0
var tickets: int = 0
## XP acumulado dentro do nível atual (zera ao subir de nível).
var xp: int = 0
var level: int = 1
var stations_completed: int = 0
var ticket_value: int = 5
var unlocked_skills: Array[String] = []

# --- Bônus derivados das habilidades desbloqueadas ---
var bonus_forca: int = 0
var bonus_raio: int = 0
var bonus_tempo: float = 0.0
var bonus_valor: int = 0
var bonus_spawn: float = 0.0
var bonus_inicio: int = 0
var bonus_xp: float = 0.0

## Valores-base de balanceamento (carregado de BALANCE_PATH no _ready).
var balance: BalanceData

# --- Catálogo de habilidades carregado de res://resources/skills ---
var skill_catalog: Array[SkillData] = []
var skills_by_id: Dictionary = {}


func _ready() -> void:
	balance = load(BALANCE_PATH) as BalanceData
	if balance == null:
		push_error("GameManager: falha ao carregar %s; usando valores padrão." % BALANCE_PATH)
		balance = BalanceData.new()
	_load_skill_catalog()
	_recompute_bonuses()
	load_game()


# =============================================================================
# Economia e XP
# =============================================================================

## Adiciona bilhetes e concede o XP correspondente (10 XP por bilhete, ajustado por bonus_xp).
func add_tickets(amount: int) -> void:
	if amount <= 0:
		return
	tickets += amount
	tickets_changed.emit(tickets)
	var gained_xp: int = roundi(float(amount) * float(balance.xp_per_ticket) * (1.0 + bonus_xp))
	add_xp(gained_xp)


## Adiciona (ou remove, se negativo) moedas, nunca deixando o total abaixo de zero.
func add_coins(amount: int) -> void:
	if amount == 0:
		return
	coins = maxi(0, coins + amount)
	coins_changed.emit(coins)


## Tenta gastar moedas. Retorna false (sem alterar nada) se o saldo for insuficiente.
func spend_coins(amount: int) -> bool:
	if amount < 0:
		return false
	if coins < amount:
		return false
	coins -= amount
	coins_changed.emit(coins)
	return true


## Encerra a estação: converte bilhetes em moedas (tickets * ticket_value), zera os
## bilhetes, incrementa o contador de estações e faz o auto-save. Retorna as moedas ganhas.
func end_station() -> int:
	var earned: int = tickets * ticket_value
	tickets = 0
	tickets_changed.emit(tickets)
	if earned > 0:
		add_coins(earned)
	stations_completed += 1
	save_game()
	return earned


## XP necessário para passar do nível informado para o próximo (padrão: nível atual).
func get_xp_para_proximo_nivel(for_level: int = -1) -> int:
	var target_level: int = level if for_level < 0 else for_level
	var raw: float = float(balance.xp_base_per_level) * pow(float(maxi(1, target_level)), balance.xp_level_exponent)
	return maxi(1, roundi(raw))


## Adiciona XP e sobe de nível quantas vezes forem necessárias (loop para overshoot).
func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp += amount
	var leveled_up: bool = false
	while xp >= get_xp_para_proximo_nivel():
		xp -= get_xp_para_proximo_nivel()
		level += 1
		leveled_up = true
	if leveled_up:
		level_changed.emit(level)
	xp_changed.emit(xp)


## Cliques necessários para derrubar um passageiro: max(1, cliques_base - bonus_forca).
func get_cliques_necessarios(cliques_base: int) -> int:
	return maxi(1, cliques_base - bonus_forca)


## Passageiros presentes no início da estação: base + bônus da categoria Início.
func get_passageiros_iniciais(passageiros_base: int) -> int:
	return maxi(1, passageiros_base + bonus_inicio)


## Limites vindos do balanceamento (usados por Station).
func get_min_spawn_interval() -> float:
	return balance.spawn_interval_min


func get_min_station_duration() -> float:
	return balance.station_duration_min


func get_category_order() -> Array[String]:
	var order: Array[String] = []
	order.assign(CATEGORY_ORDER)
	return order


# =============================================================================
# Habilidades
# =============================================================================

## Carrega todos os SkillData de res://resources/skills, ordenados por categoria e custo.
func _load_skill_catalog() -> void:
	skill_catalog.clear()
	skills_by_id.clear()

	var dir: DirAccess = DirAccess.open(SKILLS_DIR)
	if dir == null:
		push_error("GameManager: não foi possível abrir %s." % SKILLS_DIR)
		return

	var file_names: Array[String] = []
	for raw_name in dir.get_files():
		var file_name: String = String(raw_name)
		# Em builds exportados os recursos podem aparecer com sufixo .remap.
		if file_name.ends_with(".remap"):
			file_name = file_name.trim_suffix(".remap")
		if file_name.ends_with(".tres") and not file_names.has(file_name):
			file_names.append(file_name)

	for file_name in file_names:
		var res: Resource = load(SKILLS_DIR + "/" + file_name)
		if res is SkillData:
			var skill: SkillData = res as SkillData
			if skill.id.is_empty():
				skill.id = file_name.get_basename()
			skill_catalog.append(skill)
			skills_by_id[skill.id] = skill

	skill_catalog.sort_custom(_sort_skills)


## Critério de ordenação: ordem da categoria, depois custo (tier), depois id.
func _sort_skills(a: SkillData, b: SkillData) -> bool:
	var order_a: int = CATEGORY_ORDER.find(a.categoria)
	var order_b: int = CATEGORY_ORDER.find(b.categoria)
	if order_a != order_b:
		return order_a < order_b
	if a.custo != b.custo:
		return a.custo < b.custo
	return a.id < b.id


## Retorna as habilidades de uma categoria já ordenadas por tier (custo crescente).
func get_skills_by_category(category: String) -> Array[SkillData]:
	var result: Array[SkillData] = []
	for skill in skill_catalog:
		if skill.categoria == category:
			result.append(skill)
	return result


func is_skill_unlocked(skill_id: String) -> bool:
	return unlocked_skills.has(skill_id)


## Retorna true se todos os pré-requisitos da habilidade estão desbloqueados.
func are_prerequisites_met(skill: SkillData) -> bool:
	if skill == null:
		return false
	for required_id in skill.pre_requisito:
		if not unlocked_skills.has(required_id):
			return false
	return true


## Retorna true se a habilidade pode ser comprada agora (não comprada, pré-requisitos ok, moedas).
func can_purchase_skill(skill: SkillData) -> bool:
	if skill == null:
		return false
	if unlocked_skills.has(skill.id):
		return false
	if not are_prerequisites_met(skill):
		return false
	return coins >= skill.custo


## Compra a habilidade: valida, desconta moedas, aplica efeitos e persiste.
func purchase_skill(skill: SkillData) -> bool:
	if not can_purchase_skill(skill):
		return false
	if not spend_coins(skill.custo):
		return false
	unlocked_skills.append(skill.id)
	_recompute_bonuses()
	skills_changed.emit()
	# Persiste imediatamente para não perder a compra se o jogo fechar.
	save_game()
	return true


## Recalcula todos os bônus a partir do catálogo e das habilidades desbloqueadas.
func _recompute_bonuses() -> void:
	bonus_forca = 0
	bonus_raio = 0
	bonus_tempo = 0.0
	bonus_valor = 0
	bonus_spawn = 0.0
	bonus_inicio = 0
	bonus_xp = 0.0

	for skill_id in unlocked_skills:
		if not skills_by_id.has(skill_id):
			continue
		var skill: SkillData = skills_by_id[skill_id] as SkillData
		if skill == null:
			continue
		match skill.categoria:
			"raio":
				bonus_raio += int(round(skill.efeito_valor))
			"forca":
				bonus_forca += int(round(skill.efeito_valor))
			"tempo":
				bonus_tempo += skill.efeito_valor
			"valor":
				bonus_valor += int(round(skill.efeito_valor))
			"spawn":
				bonus_spawn += skill.efeito_valor
			"inicio":
				bonus_inicio += int(round(skill.efeito_valor))
			"xp":
				bonus_xp += skill.efeito_valor
			_:
				push_warning("GameManager: categoria desconhecida '%s' na habilidade '%s'." % [skill.categoria, skill.id])

	bonus_raio = maxi(0, bonus_raio)
	bonus_forca = maxi(0, bonus_forca)
	bonus_tempo = maxf(0.0, bonus_tempo)
	bonus_valor = maxi(0, bonus_valor)
	bonus_spawn = maxf(0.0, bonus_spawn)
	bonus_inicio = maxi(0, bonus_inicio)
	bonus_xp = maxf(0.0, bonus_xp)
	ticket_value = balance.ticket_value_base + bonus_valor


# =============================================================================
# Save / Load
# =============================================================================

## Monta o dicionário persistido pelo SaveSystem.
func get_save_data() -> Dictionary:
	return {
		"coins": coins,
		"tickets": tickets,
		"xp": xp,
		"level": level,
		"unlocked_skills": unlocked_skills.duplicate(),
		"stations_completed": stations_completed,
	}


## Salva o progresso atual via SaveSystem.
func save_game() -> bool:
	return SaveSystem.save_game(get_save_data())


## Carrega o save (se existir) e reaplica os bônus das habilidades. Retorna true se carregou.
func load_game() -> bool:
	if not SaveSystem.has_save():
		return false
	var data: Dictionary = SaveSystem.load_game()
	if data.is_empty():
		return false

	coins = maxi(0, int(data.get("coins", 0)))
	tickets = maxi(0, int(data.get("tickets", 0)))
	level = maxi(1, int(data.get("level", 1)))
	xp = maxi(0, int(data.get("xp", 0)))
	stations_completed = maxi(0, int(data.get("stations_completed", 0)))

	unlocked_skills.clear()
	var raw_unlocked: Variant = data.get("unlocked_skills", [])
	if raw_unlocked is Array:
		for entry in (raw_unlocked as Array):
			var skill_id: String = str(entry)
			# Ignora IDs que não existem mais no catálogo e evita duplicatas.
			if skills_by_id.has(skill_id) and not unlocked_skills.has(skill_id):
				unlocked_skills.append(skill_id)

	_recompute_bonuses()
	_emit_all()
	return true


## Zera o progresso em memória (usado em testes/desenvolvimento; não apaga o arquivo).
func reset_progress() -> void:
	coins = 0
	tickets = 0
	xp = 0
	level = 1
	stations_completed = 0
	unlocked_skills.clear()
	_recompute_bonuses()
	_emit_all()


func _emit_all() -> void:
	coins_changed.emit(coins)
	tickets_changed.emit(tickets)
	xp_changed.emit(xp)
	level_changed.emit(level)
	skills_changed.emit()
