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
## Emitido quando uma habilidade passiva é adquirida/removida ou o estado da run muda.
signal passives_changed()
## Emitido a cada nível alcançado durante a estação (abre a escolha de 3 passivas).
signal level_up_gained(new_level: int)
## Emitido quando um novo tier de passageiro é desbloqueado.
signal tier_unlocked(tier: int)

## Caminho dos valores-base de balanceamento (Resource, nunca hardcoded na lógica).
## Obs.: é carregado em runtime (var) e não como const preload, pois o GDScript
## pode dobrar propriedades de recursos pré-carregados em constantes de compilação.
const BALANCE_PATH: String = "res://resources/balance.tres"
## Pasta com os recursos de habilidade (.tres).
const SKILLS_DIR: String = "res://resources/skills"
## Pasta com os recursos de habilidades passivas (.tres).
const PASSIVES_DIR: String = "res://resources/passives"
## Pasta com os recursos de passageiros (.tres).
const PASSENGERS_DIR: String = "res://resources/passengers"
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

# --- Linha, tiers de passageiros e bosses (persistidos) ---
## Estação atual da linha (começa em 1; múltiplos de 10 são boss).
var line_station: int = 1
## Maior estação alcançada na linha (recorde).
var best_station: int = 1
## Tiers de passageiros desbloqueados (sempre inclui 1; até 5).
var unlocked_tiers: Array[int] = [1]
## Estação concluída em que cada tier foi desbloqueado (índice = tier; 0 = base).
var tier_unlock_stations: Array[int] = [0, 0, 0, 0, 0, 0]
## Tiers desbloqueados desde o último end_station (consumido pelo Main para UI).
var pending_tier_unlocks: Array[int] = []

# --- Bônus derivados das habilidades desbloqueadas ---
## Multiplicador de dano por clique (1.25 = 1.25x; cresce 1.25x por nó de Força).
var multiplicador_forca: float = 1.0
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

# --- Catálogo de passageiros (para tiers, boss e tela de desbloqueio) ---
var passenger_catalog: Array[PassengerData] = []

# --- Catálogo de passivas e passivas ativas apenas na estação atual ---
var passive_catalog: Array[PassiveData] = []
var passives_by_id: Dictionary = {}
## id da passiva -> quantidade de stacks adquiridos na estação atual.
var active_passives: Dictionary = {}
var _passive_rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_passive_rng.randomize()
	balance = load(BALANCE_PATH) as BalanceData
	if balance == null:
		push_error("GameManager: falha ao carregar %s; usando valores padrão." % BALANCE_PATH)
		balance = BalanceData.new()
	_load_skill_catalog()
	_load_passenger_catalog()
	_load_passive_catalog()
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
	var gained_xp: int = roundi(float(amount) * float(balance.xp_per_ticket) \
		* (1.0 + bonus_xp) * (1.0 + get_passive_bonus("xp")))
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
## bilhetes, incrementa a linha/contadores, aplica boss/desbloqueios e faz o auto-save.
## Retorna as moedas ganhas.
func end_station(boss_won: bool = false) -> int:
	var earned: int = tickets * ticket_value
	tickets = 0
	tickets_changed.emit(tickets)
	if earned > 0:
		add_coins(earned)
	stations_completed += 1
	var station_number: int = line_station
	var was_boss: bool = is_boss_station()
	best_station = maxi(best_station, station_number)
	if was_boss:
		if boss_won:
			var next_tier: int = _tier_for_boss_station(station_number)
			if next_tier > 0 and not unlocked_tiers.has(next_tier):
				unlock_tier(next_tier)
			line_station = station_number + 1
		else:
			line_station = maxi(1, station_number - 5)
	else:
		line_station = station_number + 1
	# XP, nível e passivas são apenas da estação atual: zeram ao finalizar.
	xp = 0
	level = 1
	active_passives.clear()
	_recompute_bonuses()
	xp_changed.emit(xp)
	level_changed.emit(level)
	passives_changed.emit()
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
	var new_levels: Array[int] = []
	while xp >= get_xp_para_proximo_nivel():
		xp -= get_xp_para_proximo_nivel()
		level += 1
		new_levels.append(level)
	if not new_levels.is_empty():
		level_changed.emit(level)
		for new_level in new_levels:
			level_up_gained.emit(new_level)
	xp_changed.emit(xp)


## Multiplicador de dano por clique da árvore + passivas de Força.
func get_click_power() -> float:
	return maxf(0.01, multiplicador_forca * (1.0 + get_passive_bonus("forca")))


## Poder de clique considerando um nó de Força ainda não comprado (preview da árvore).
func get_click_power_with_skill(skill: SkillData) -> float:
	if skill == null or skill.categoria != "forca":
		return get_click_power()
	return maxf(0.01, multiplicador_forca * (1.0 + skill.efeito_valor) \
		* (1.0 + get_passive_bonus("forca")))


## Dano aplicado por clique (dano base × multiplicadores de Força/passivas).
func get_click_damage() -> float:
	return balance.dano_base_clique * get_click_power()


## Cliques necessários para derrubar um passageiro (usado como breakpoint/estimativa).
## Fórmula: max(1, ceil(cliques_base / poder_de_clique)).
func get_cliques_necessarios(cliques_base: int) -> int:
	return maxi(1, ceili(float(cliques_base) / get_click_power()))


## Multiplicador de HP por estação concluída (×1.04 por estação).
func get_hp_multiplier() -> float:
	return pow(1.0 + balance.escala_hp_por_estacao, float(maxi(0, stations_completed)))


## Multiplicador de bilhetes por estação concluída (×1.05 por estação).
func get_reward_multiplier() -> float:
	return pow(1.0 + balance.escala_recompensa_por_estacao, float(maxi(0, stations_completed)))


## HP máximo de um passageiro: cliques_base × hp_scale × escala da estação.
func get_passenger_hp_max(cliques_base: int) -> float:
	return float(cliques_base) * balance.hp_scale * get_hp_multiplier()


## Bilhetes concedidos ao embarcar (base × escala de recompensa da estação).
func get_ticket_reward(base_tickets: int) -> int:
	return maxi(1, roundi(float(base_tickets) * get_reward_multiplier()))


# =============================================================================
# Tiers de passageiros, mix/rampa e linha/boss
# =============================================================================

func is_tier_unlocked(tier: int) -> bool:
	return unlocked_tiers.has(tier)


func get_highest_unlocked_tier() -> int:
	var highest: int = 1
	for tier in unlocked_tiers:
		highest = maxi(highest, tier)
	return highest


## Mix atual de spawn por tier (5 valores que somam 1), com rampa de 8% ao alvo
## ao longo de `tier_ramp_stations` estações após o desbloqueio.
func get_tier_spawn_weights() -> Array[float]:
	var shares: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var highest: int = get_highest_unlocked_tier()
	var stage: int = clampi(highest - 1, 0, 4)
	var offset: int = stage * 5
	var ramping: Array[int] = []
	var ramping_total: float = 0.0
	for i in range(5):
		var tier: int = i + 1
		if not unlocked_tiers.has(tier):
			continue
		var target_share: float = balance.tier_mix[offset + i]
		if target_share <= 0.0:
			continue
		if tier > 1:
			var ramp_len: int = maxi(1, balance.tier_ramp_stations)
			var since: int = stations_completed - tier_unlock_stations[tier]
			if since < ramp_len:
				var ramp_share: float = minf(target_share,
					balance.tier_starting_share + (target_share - balance.tier_starting_share) * float(maxi(0, since)) / float(ramp_len))
				shares[i] = ramp_share
				ramping.append(i)
				ramping_total += ramp_share
				continue
		shares[i] = target_share
	if not ramping.is_empty():
		var remaining: float = maxf(0.0, 1.0 - ramping_total)
		var fixed_total: float = 0.0
		for i in range(5):
			if shares[i] > 0.0 and not ramping.has(i):
				fixed_total += shares[i]
		if fixed_total > 0.0:
			for i in range(5):
				if shares[i] > 0.0 and not ramping.has(i):
					shares[i] = shares[i] / fixed_total * remaining
		elif ramping_total > 0.0:
			for i in ramping:
				shares[i] = shares[i] / ramping_total
	var total: float = 0.0
	for share in shares:
		total += share
	if total <= 0.0:
		shares[0] = 1.0
	elif absf(total - 1.0) > 0.0001:
		for i in range(5):
			shares[i] /= total
	return shares


## Desbloqueia um tier permanentemente (usado por boss/migração/testes).
func unlock_tier(tier: int) -> void:
	if tier < 1 or tier > 5 or unlocked_tiers.has(tier):
		return
	unlocked_tiers.append(tier)
	unlocked_tiers.sort()
	tier_unlock_stations[tier] = stations_completed
	pending_tier_unlocks.append(tier)
	tier_unlocked.emit(tier)


## Retorna e limpa os tiers desbloqueados desde a última chamada (para a UI).
func take_pending_tier_unlocks() -> Array[int]:
	var result: Array[int] = []
	result.assign(pending_tier_unlocks)
	pending_tier_unlocks.clear()
	return result


func is_boss_station() -> bool:
	return line_station > 0 and line_station % 10 == 0


func _tier_for_boss_station(station_number: int) -> int:
	for i in balance.tier_unlock_stations.size():
		if station_number == balance.tier_unlock_stations[i]:
			return i + 2
	return 0


## Tipo mais forte (maior cliques_base) do maior tier atualmente desbloqueado.
func get_boss_passenger_data() -> PassengerData:
	var highest: int = get_highest_unlocked_tier()
	var best: PassengerData = null
	for passenger in passenger_catalog:
		if passenger.tier != highest:
			continue
		if best == null or passenger.cliques_base > best.cliques_base:
			best = passenger
	if best == null and not passenger_catalog.is_empty():
		best = passenger_catalog[0]
	return best


func get_passenger_names_for_tier(tier: int) -> Array[String]:
	var names: Array[String] = []
	for passenger in passenger_catalog:
		if passenger.tier == tier:
			names.append(passenger.nome)
	return names


func _load_passenger_catalog() -> void:
	passenger_catalog.clear()
	var dir: DirAccess = DirAccess.open(PASSENGERS_DIR)
	if dir == null:
		push_error("GameManager: não foi possível abrir %s." % PASSENGERS_DIR)
		return
	for raw_name in dir.get_files():
		var file_name: String = String(raw_name)
		if file_name.ends_with(".remap"):
			file_name = file_name.trim_suffix(".remap")
		if not file_name.ends_with(".tres"):
			continue
		var res: Resource = load(PASSENGERS_DIR + "/" + file_name)
		if res is PassengerData:
			passenger_catalog.append(res as PassengerData)


## Passageiros presentes no início da estação: base + bônus da categoria Início.
func get_passageiros_iniciais(passageiros_base: int) -> int:
	return maxi(1, passageiros_base + bonus_inicio)


## Prepara o estado da estação atual: XP/nível/tickets/passivas começam zerados.
func start_run_state() -> void:
	tickets = 0
	xp = 0
	level = 1
	active_passives.clear()
	_recompute_bonuses()
	_emit_all()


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


## Carrega todas as passivas de res://resources/passives.
func _load_passive_catalog() -> void:
	passive_catalog.clear()
	passives_by_id.clear()

	var dir: DirAccess = DirAccess.open(PASSIVES_DIR)
	if dir == null:
		push_error("GameManager: não foi possível abrir %s." % PASSIVES_DIR)
		return

	var file_names: Array[String] = []
	for raw_name in dir.get_files():
		var file_name: String = String(raw_name)
		if file_name.ends_with(".remap"):
			file_name = file_name.trim_suffix(".remap")
		if file_name.ends_with(".tres") and not file_names.has(file_name):
			file_names.append(file_name)

	for file_name in file_names:
		var res: Resource = load(PASSIVES_DIR + "/" + file_name)
		if res is PassiveData:
			var passive: PassiveData = res as PassiveData
			if passive.id.is_empty():
				passive.id = file_name.get_basename()
			passive_catalog.append(passive)
			passives_by_id[passive.id] = passive

	passive_catalog.sort_custom(_sort_passives)


func _sort_passives(a: PassiveData, b: PassiveData) -> bool:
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
	multiplicador_forca = 1.0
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
				multiplicador_forca *= (1.0 + skill.efeito_valor)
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
	multiplicador_forca = maxf(1.0, multiplicador_forca)
	bonus_tempo = maxf(0.0, bonus_tempo)
	bonus_valor = maxi(0, bonus_valor)
	bonus_spawn = maxf(0.0, bonus_spawn)
	bonus_inicio = maxi(0, bonus_inicio)
	bonus_xp = maxf(0.0, bonus_xp)
	ticket_value = maxi(1, roundi(float(balance.ticket_value_base + bonus_valor) \
		* (1.0 + get_passive_bonus("valor"))))


# =============================================================================
# Habilidades passivas da estação (XP/nível)
# =============================================================================

## Soma os bônus da categoria informada entre as passivas ativas na estação.
func get_passive_bonus(category: String) -> float:
	var total: float = 0.0
	for passive_id in active_passives.keys():
		var passive: PassiveData = passives_by_id.get(passive_id) as PassiveData
		if passive != null and passive.categoria == category:
			total += passive.efeito_valor * float(int(active_passives[passive_id]))
	return maxf(0.0, total)


## Quantidade total de stacks de passivas ativas na estação.
func get_total_active_passives() -> int:
	var total: int = 0
	for passive_id in active_passives.keys():
		total += int(active_passives[passive_id])
	return total


## Sorteia até `count` passivas distintas ponderadas pelo peso/raridade.
func roll_passive_options(count: int = 3) -> Array[PassiveData]:
	var options: Array[PassiveData] = []
	var pool: Array[PassiveData] = []
	pool.assign(passive_catalog)
	while options.size() < count and not pool.is_empty():
		var total_weight: float = 0.0
		for passive in pool:
			total_weight += maxf(0.0, passive.peso)
		if total_weight <= 0.0:
			break
		var roll: float = _passive_rng.randf() * total_weight
		var chosen_index: int = pool.size() - 1
		for i in pool.size():
			roll -= maxf(0.0, pool[i].peso)
			if roll <= 0.0:
				chosen_index = i
				break
		options.append(pool[chosen_index])
		pool.remove_at(chosen_index)
	return options


## Aplica uma passiva escolhida no level up (adiciona stack e recalcula bônus).
func apply_passive(passive: PassiveData) -> void:
	if passive == null or passive.id.is_empty():
		return
	active_passives[passive.id] = int(active_passives.get(passive.id, 0)) + 1
	_recompute_bonuses()
	passives_changed.emit()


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
		"line_station": line_station,
		"best_station": best_station,
		"unlocked_tiers": unlocked_tiers.duplicate(),
		"tier_unlock_stations": tier_unlock_stations.duplicate(),
	}


## Salva o progresso atual via SaveSystem.
func save_game() -> bool:
	return SaveSystem.save_game(get_save_data())


## Carrega o save (se existir) e reaplica os bônus das habilidades. Retorna true se carregou.
## XP, nível, bilhetes e passivas são estado da estação atual e sempre começam zerados.
func load_game() -> bool:
	var data: Dictionary = SaveSystem.load_game()
	if data.is_empty():
		return false

	coins = maxi(0, int(data.get("coins", 0)))
	tickets = 0
	level = 1
	xp = 0
	stations_completed = maxi(0, int(data.get("stations_completed", 0)))
	active_passives.clear()
	pending_tier_unlocks.clear()
	tier_unlock_stations = [0, 0, 0, 0, 0, 0]

	unlocked_skills.clear()
	var raw_unlocked: Variant = data.get("unlocked_skills", [])
	if raw_unlocked is Array:
		for entry in (raw_unlocked as Array):
			var skill_id: String = str(entry)
			# Ignora IDs que não existem mais no catálogo e evita duplicatas.
			if skills_by_id.has(skill_id) and not unlocked_skills.has(skill_id):
				unlocked_skills.append(skill_id)

	if data.has("unlocked_tiers"):
		line_station = maxi(1, int(data.get("line_station", 1)))
		best_station = maxi(1, int(data.get("best_station", stations_completed)))
		unlocked_tiers.clear()
		var raw_tiers: Variant = data.get("unlocked_tiers", [1])
		if raw_tiers is Array:
			for entry in (raw_tiers as Array):
				var tier: int = int(entry)
				if tier >= 1 and tier <= 5 and not unlocked_tiers.has(tier):
					unlocked_tiers.append(tier)
		if not unlocked_tiers.has(1):
			unlocked_tiers.append(1)
		unlocked_tiers.sort()
		var raw_station_for_tier: Variant = data.get("tier_unlock_stations", [])
		if raw_station_for_tier is Array:
			var stations_array: Array = raw_station_for_tier as Array
			for tier in range(1, 6):
				if tier < stations_array.size():
					tier_unlock_stations[tier] = int(stations_array[tier])
	else:
		_migrate_legacy_save(stations_completed)

	_recompute_bonuses()
	_emit_all()
	return true


## Migra saves v1 (sem tiers/linha): recorde de estações desbloqueia tiers retroativos
## e o mix começa no steady-state do maior tier (sem rampa).
func _migrate_legacy_save(legacy_record: int) -> void:
	line_station = maxi(1, legacy_record + 1)
	best_station = maxi(1, legacy_record)
	unlocked_tiers = [1]
	for i in balance.tier_unlock_stations.size():
		if legacy_record >= balance.tier_unlock_stations[i]:
			var tier: int = i + 2
			unlocked_tiers.append(tier)
			tier_unlock_stations[tier] = -maxi(1, balance.tier_ramp_stations)
	pending_tier_unlocks.clear()


## Zera o progresso em memória (usado em testes/desenvolvimento; não apaga o arquivo).
func reset_progress() -> void:
	coins = 0
	tickets = 0
	xp = 0
	level = 1
	stations_completed = 0
	line_station = 1
	best_station = 1
	unlocked_tiers = [1]
	tier_unlock_stations = [0, 0, 0, 0, 0, 0]
	pending_tier_unlocks.clear()
	unlocked_skills.clear()
	active_passives.clear()
	_recompute_bonuses()
	_emit_all()


func _emit_all() -> void:
	coins_changed.emit(coins)
	tickets_changed.emit(tickets)
	xp_changed.emit(xp)
	level_changed.emit(level)
	skills_changed.emit()
	passives_changed.emit()
