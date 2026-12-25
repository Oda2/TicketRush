extends Node
## GameManager (autoload) — estado econômico e de progressão do jogador.
## Toda a regra de moedas, bilhetes, XP, níveis, skills, passivas, tiers, contratos,
## linha/boss, prestígio, álbum e offline vive aqui.

signal coins_changed(value: int)
signal tickets_changed(value: int)
signal xp_changed(value: int)
signal level_changed(value: int)
signal skills_changed()
signal passives_changed()
signal level_up_gained(new_level: int)
signal tier_unlocked(tier: int)
signal conductor_changed(level: int, xp: int)
signal contracts_changed()
signal album_changed()
signal seals_changed(value: int)
signal card_album_changed()
signal seats_changed(used: int, capacity: int)

const BALANCE_PATH: String = "res://resources/balance.tres"
const SKILLS_DIR: String = "res://resources/skills"
const PASSIVES_DIR: String = "res://resources/passives"
const PASSENGERS_DIR: String = "res://resources/passengers"
const CATEGORY_ORDER: Array[String] = ["forca", "raio", "tempo", "valor", "fluxo"]
const BRANCH_ORDER: Array[String] = ["punho", "maestro", "magnata"]
const META_UPGRADE_KEYS: Array[String] = ["renda", "pontos", "condutor", "offline"]
## Sistema único de cartas: cada slot sorteia raridade -> carta.
const CARD_RARITIES: Array[String] = ["normal", "rara", "epica", "lendaria", "mitica"]
const CARD_RARITY_LABELS: Dictionary = {
	"normal": "NORMAL", "rara": "RARA", "epica": "ÉPICA",
	"lendaria": "LENDÁRIA", "mitica": "MÍTICA",
}
## Retorno decrescente do stack de percentual Épica (1º, 2º, 3º, 4º+).
const EPIC_STACK_FACTORS: Array[float] = [1.0, 0.7, 0.5, 0.3]

# --- Estado persistido ---
var coins: int = 0
var tickets: int = 0
var xp: int = 0
var level: int = 1
var stations_completed: int = 0
var ticket_value: float = 5.0
var unlocked_skills: Array[String] = []

# --- Linha, tiers, boss ---
var line_station: int = 1
var best_station: int = 1
var unlocked_tiers: Array[int] = [1]
var tier_unlock_stations: Array[int] = [0, 0, 0, 0, 0, 0]
var pending_tier_unlocks: Array[int] = []
var bosses_defeated: Array[int] = []

# --- Condutor, prestígio e árvore v3 ---
var conductor_level: int = 1
var conductor_xp: int = 0
## Legado: ponto de especialização aposentado (virou desconto do Condutor).
## Mantido só para ler save antigo e converter na migração.
var special_points: int = 0
## Assentos da estação atual (Station registra cada embarque).
var station_seats_used: int = 0
var station_boarded_count: int = 0
var station_train_full: bool = false
var prestige_count: int = 0
var seals: int = 0
var meta_upgrades: Dictionary = {"renda": 0, "pontos": 0, "condutor": 0, "offline": 0}
var infinite_forca_level: int = 0
## Upgrade infinito por indicador (sink); infinite_forca_level espelha ["forca"] p/ save antigo.
var infinite_levels: Dictionary = {"forca": 0, "raio": 0, "tempo": 0, "valor": 0, "fluxo": 0}
var respec_free_used: bool = false
## Preço efetivamente pago por nó (respec sem lucro após mudança de preços).
var skill_paid_costs: Dictionary = {}
## Renda (moedas) das últimas 5 estações: teto de contrato e offline.
var recent_station_income: Array[int] = []
## Rerolls de carta usados na estação atual.
var passive_rerolls_this_station: int = 0
## Pity de cartas (persistente, contado por slot ofertado).
var card_pity_epic: int = 0
var card_pity_legendary: int = 0
var card_pity_mythic: int = 0
## Álbum de cartas: vistas (silhueta) e escolhidas (desbloqueadas).
var card_album_seen: Dictionary = {}
var card_album_chosen: Dictionary = {}
## Fragmentos de coleção (duplicata forçada / Normal além de 5 stacks).
var card_fragments: int = 0
## Bônus de fragmentos aguardando uso: "", "reroll" ou "rara".
var card_fragment_bonus: String = ""
## Estações restantes sem rolar Mítica após pegar uma.
var mythic_cooldown_stations: int = 0
## Estado da estação para as travas da Mítica.
var card_choices_this_station: int = 0
var mythic_offered_this_station: bool = false
## Trem do Tempo: repetição em andamento / já usada nesta sequência.
var time_train_repeat_active: bool = false
var time_train_used: bool = false

# --- Contratos, álbum e offline ---
var contracts: Array[Dictionary] = []
var daily_contract_date: String = ""
var daily_contract_rerolled: bool = false
var contract_seq: int = 0
var album_counts: Dictionary = {}
var last_seen_at: float = 0.0
var pending_offline_tickets: int = 0

# --- Bônus derivados ---
var multiplicador_forca: float = 1.0
var bonus_raio: int = 0
var bonus_tempo: float = 0.0
## Bônus percentual acumulado de Valor (ex.: 0.04 = +4%).
var bonus_valor: float = 0.0
var valor_multiplier: float = 1.0
var bonus_spawn: float = 0.0
var bonus_inicio: int = 0
var bonus_xp: float = 0.0

var balance: BalanceData
var skill_catalog: Array[SkillData] = []
var skills_by_id: Dictionary = {}
var passenger_catalog: Array[PassengerData] = []
var passive_catalog: Array[PassiveData] = []
var passives_by_id: Dictionary = {}
var active_passives: Dictionary = {}
var _passive_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next_premiado_threshold: int = 20
var _premiado_step: int = 20

## Contratos recalibrados para o teto de assentos: alvo de embarque cabe em
## ~1 estação (30-55 embarques), não acumulado longo.
const CONTRACT_TEMPLATES: Array[Dictionary] = [
	{"tipo": "board_tier", "base": 4, "inc": 2, "texto": "Embarque %d passageiros do Tier %d"},
	{"tipo": "board_total", "base": 15, "texto": "Embarque %d passageiros"},
	{"tipo": "board_total", "base": 30, "texto": "Embarque %d passageiros"},
	{"tipo": "tickets", "base": 30, "texto": "Ganhe %d bilhetes"},
	{"tipo": "tickets", "base": 70, "texto": "Ganhe %d bilhetes"},
	{"tipo": "stations", "base": 1, "texto": "Conclua %d estação"},
	{"tipo": "stations", "base": 2, "texto": "Conclua %d estações"},
	{"tipo": "combo", "base": 8, "texto": "Alcance combo de %d stacks"},
	{"tipo": "combo", "base": 15, "texto": "Alcance combo de %d stacks"},
	{"tipo": "boss", "base": 1, "texto": "Derrote %d boss"},
	{"tipo": "spend", "base": 50, "texto": "Gaste %d moedas"},
	{"tipo": "spend", "base": 150, "texto": "Gaste %d moedas"},
	{"tipo": "clicks", "base": 40, "texto": "Acerte %d cliques em passageiros"},
	{"tipo": "board_tier", "base": 6, "inc": 3, "texto": "Embarque %d passageiros do Tier %d"},
	{"tipo": "board_tier", "base": 9, "inc": 4, "texto": "Embarque %d passageiros do Tier %d"},
]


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
# Economia, XP da run e condutor
# =============================================================================

func add_tickets(amount: int) -> void:
	if amount <= 0:
		return
	tickets += amount
	tickets_changed.emit(tickets)
	var gained_xp: int = roundi(float(amount) * float(balance.xp_per_ticket) \
		* (1.0 + bonus_xp) * (1.0 + get_passive_bonus("xp")))
	add_xp(gained_xp)
	notify_contract_event("tickets", amount)
	if has_rule_card("regra_bilhete_premiado"):
		while tickets >= _next_premiado_threshold:
			# Limiar triangular (20, 60, 120, ...): sem isso a carta gera
			# dezenas de níveis por estação e a renda explode.
			_premiado_step += 20
			_next_premiado_threshold += _premiado_step
			var needed: int = get_xp_para_proximo_nivel() - xp
			if needed > 0:
				add_xp(needed)


func add_coins(amount: int) -> void:
	if amount == 0:
		return
	coins = maxi(0, coins + amount)
	coins_changed.emit(coins)


func spend_coins(amount: int) -> bool:
	if amount < 0:
		return false
	if coins < amount:
		return false
	coins -= amount
	coins_changed.emit(coins)
	notify_contract_event("spend", amount)
	return true


func end_station(boss_won: bool = false) -> int:
	var earned: int = roundi(float(tickets) * ticket_value)
	recent_station_income.append(earned)
	while recent_station_income.size() > 5:
		recent_station_income.pop_front()
	passive_rerolls_this_station = 0
	tickets = 0
	tickets_changed.emit(tickets)
	if earned > 0:
		add_coins(earned)
	stations_completed += 1
	var station_number: int = line_station
	var was_boss: bool = is_boss_station()
	best_station = maxi(best_station, station_number)
	var base_xp: int = 20 + 2 * station_number
	if was_boss:
		if boss_won:
			if not bosses_defeated.has(station_number):
				bosses_defeated.append(station_number)
			line_station = station_number + 1
			notify_contract_event("boss", 1)
		else:
			line_station = maxi(1, station_number - 5)
			base_xp = int(round(float(base_xp) * 0.5))
	else:
		line_station = station_number + 1
	var expected_level: int = clampi(1 + int(stations_completed / 4), 1, get_conductor_level_cap())
	if conductor_level < expected_level:
		base_xp = int(round(float(base_xp) * (1.0 + balance.conductor_catchup_bonus)))
	# XP por desempenho: +1 a cada 10 embarques e +25% do base se lotou.
	base_xp += int(station_boarded_count / 10)
	if station_train_full:
		base_xp += int(round(float(20 + 2 * station_number) * 0.25))
	add_conductor_xp(base_xp)
	notify_contract_event("stations", 1)
	# Cooldown da Mítica conta estações sem Mítica ativa.
	var has_mythic: bool = false
	for passive_id in active_passives.keys():
		var active_card: PassiveData = passives_by_id.get(passive_id) as PassiveData
		if active_card != null and active_card.raridade == "mitica":
			has_mythic = true
	if not has_mythic and mythic_cooldown_stations > 0:
		mythic_cooldown_stations -= 1
	time_train_repeat_active = false
	reset_station_seats()
	_reset_card_station_state()
	# XP, nível e passivas são apenas da estação atual.
	xp = 0
	level = 1
	active_passives.clear()
	_next_premiado_threshold = 20
	_premiado_step = 20
	passive_rerolls_this_station = 0
	_recompute_bonuses()
	xp_changed.emit(xp)
	level_changed.emit(level)
	passives_changed.emit()
	refresh_contracts_if_needed()
	save_game()
	return earned


func get_xp_para_proximo_nivel(for_level: int = -1) -> int:
	var target_level: int = level if for_level < 0 else for_level
	var raw: float = float(balance.xp_base_per_level) * pow(float(maxi(1, target_level)), balance.xp_level_exponent)
	return maxi(1, roundi(raw))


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


func get_conductor_level_cap() -> int:
	return balance.conductor_level_cap + prestige_count * balance.prestige_level_cap_increment


func get_conductor_xp_required(for_level: int = -1) -> int:
	var lvl: int = conductor_level if for_level < 0 else for_level
	var raw: float = balance.conductor_xp_base * (pow(float(lvl + 1), balance.conductor_xp_exponent) \
		- pow(float(lvl), balance.conductor_xp_exponent))
	return maxi(1, roundi(raw))


func add_conductor_xp(amount: int) -> void:
	if amount <= 0:
		return
	var cap: int = get_conductor_level_cap()
	if conductor_level >= cap:
		conductor_xp = 0
		return
	conductor_xp += amount
	while conductor_level < cap and conductor_xp >= get_conductor_xp_required(conductor_level):
		conductor_xp -= get_conductor_xp_required(conductor_level)
		conductor_level += 1
	if conductor_level >= cap:
		conductor_xp = 0
	refresh_contracts_if_needed()
	conductor_changed.emit(conductor_level, conductor_xp)


# =============================================================================
# Combate, Força, passivas e regras
# =============================================================================

func get_passive_bonus(category: String) -> float:
	var total: float = 0.0
	for passive_id in active_passives.keys():
		var passive: PassiveData = passives_by_id.get(passive_id) as PassiveData
		if passive != null and passive.categoria == category:
			total += passive.efeito_valor * get_passive_stack_factor(passive, int(active_passives[passive_id]))
	return maxf(0.0, total)


## Fator acumulado dos stacks: Normal/Rara somam 1 por stack; Épica
## percentual tem retorno decrescente (100/70/50/30%).
func get_passive_stack_factor(passive: PassiveData, stacks: int) -> float:
	if passive == null or stacks <= 0:
		return 0.0
	if passive.raridade != "epica" or passive.tipo != "percentual":
		return float(stacks)
	var factor: float = 0.0
	for i in range(stacks):
		factor += EPIC_STACK_FACTORS[mini(i, EPIC_STACK_FACTORS.size() - 1)]
	return factor


## Efeito real do próximo stack (para o rodapé da carta).
func get_next_stack_effect(passive: PassiveData) -> float:
	if passive == null:
		return 0.0
	var stacks: int = int(active_passives.get(passive.id, 0))
	return passive.efeito_valor * (get_passive_stack_factor(passive, stacks + 1) \
		- get_passive_stack_factor(passive, stacks))


func get_total_active_passives() -> int:
	var total: int = 0
	for passive_id in active_passives.keys():
		total += int(active_passives[passive_id])
	return total


func has_rule_node(node_id: String) -> bool:
	return unlocked_skills.has(node_id)


func has_rule_card(card_id: String) -> bool:
	return active_passives.has(card_id)


func get_click_power() -> float:
	var mult: float = multiplicador_forca * (1.0 + get_passive_bonus("forca"))
	if has_rule_node("punho_1"):
		mult *= 1.25
	if has_rule_node("punho_4"):
		mult *= 1.25
	var infinite_forca: int = get_infinite_level("forca")
	if infinite_forca > 0:
		mult *= pow(1.0 + balance.infinite_effect, float(infinite_forca))
	return maxf(0.01, mult)


func get_click_power_with_skill(skill: SkillData) -> float:
	if skill == null or skill.tipo != "indicador" or skill.categoria != "forca":
		return get_click_power()
	return maxf(0.01, get_click_power() * (1.0 + skill.efeito_valor))


func get_click_damage() -> float:
	return balance.dano_base_clique * get_click_power()


func get_cliques_necessarios(cliques_base: int) -> int:
	return maxi(1, ceili(get_passenger_hp_max(cliques_base) / maxf(0.01, get_click_damage())))


func get_crit_chance() -> float:
	var chance: float = balance.chance_critico
	if has_rule_node("punho_2"):
		chance += 0.10
	if has_rule_node("punho_furia_final"):
		chance += 0.10
	return clampf(chance, 0.0, 1.0)


func get_crit_multiplier() -> float:
	var mult: float = 4.0 if has_rule_node("punho_6") else balance.multiplicador_critico
	if has_rule_node("punho_furia_final"):
		mult += 1.0
	return mult


func get_crit_ticket_bonus() -> int:
	return 1 if has_rule_node("punho_6") else 0


func get_knockback_multiplier() -> float:
	var mult: float = 1.0
	if has_rule_node("punho_3"):
		mult *= 2.0
	if has_rule_card("regra_mao_pesada"):
		mult *= 3.0
	return mult


func get_overkill_splash_ratio() -> float:
	if has_rule_node("punho_abalo"):
		return 1.25
	if has_rule_node("punho_5") or has_rule_card("regra_mao_pesada"):
		return 1.0
	return balance.overkill_splash_ratio


func get_combo_bonus_per_stack() -> float:
	var base: float = balance.combo_bonus_por_stack
	if has_rule_node("maestro_3"):
		base += 0.02
	return base


func get_combo_max_stacks() -> int:
	var base: int = balance.combo_max_stacks
	if has_rule_node("maestro_3"):
		base += 25
	return base


func get_auto_conductor_count() -> int:
	var count: int = 0
	if has_rule_node("maestro_orquestra"):
		count = 3
	elif has_rule_node("maestro_5"):
		count = 1
	if has_rule_node("maestro_metronomo"):
		count += 1
	return count


func get_hp_multiplier() -> float:
	var mult: float = pow(1.0 + balance.escala_hp_por_estacao, float(maxi(0, stations_completed)))
	if has_rule_card("regra_plataforma_lotada"):
		mult *= 1.30
	if has_rule_card("regra_turma_escola"):
		mult *= 0.60
	if has_rule_card("regra_estacao_lendaria"):
		mult *= 2.0
	return mult


func get_reward_multiplier() -> float:
	return pow(1.0 + balance.escala_recompensa_por_estacao, float(maxi(0, stations_completed)))


func get_passenger_hp_max(cliques_base: int) -> float:
	return float(cliques_base) * balance.hp_scale * get_hp_multiplier()


func get_meta_level(key: String) -> int:
	return int(meta_upgrades.get(key, 0))


func get_meta_income_multiplier() -> float:
	return 1.0 + 0.05 * float(get_meta_level("renda"))


func get_album_milestones_achieved() -> int:
	var total: int = 0
	for passenger in passenger_catalog:
		var count: int = int(album_counts.get(passenger.nome, 0))
		for milestone in balance.album_milestones:
			if count >= milestone:
				total += 1
	return total


func is_album_complete() -> bool:
	if passenger_catalog.is_empty():
		return false
	for passenger in passenger_catalog:
		if int(album_counts.get(passenger.nome, 0)) <= 0:
			return false
	return true


func get_album_income_multiplier() -> float:
	var mult: float = 1.0 + float(get_album_milestones_achieved()) * balance.album_milestone_bonus
	if has_rule_node("magnata_colecionador") and is_album_complete():
		mult *= 1.5
	return mult


func can_use_album() -> bool:
	return conductor_level >= balance.album_unlock_level


func get_album_unlock_level() -> int:
	return balance.album_unlock_level


## Média ponderada de bilhetes por passageiro de um tier (peso = spawn_weight).
func get_tier_avg_tickets(tier: int) -> float:
	var total_weight: float = 0.0
	var weighted: float = 0.0
	for passenger in passenger_catalog:
		if passenger.tier != tier:
			continue
		var weight: float = maxf(0.0, passenger.spawn_weight)
		weighted += float(passenger.bilhetes) * weight
		total_weight += weight
	if total_weight <= 0.0:
		return 0.0
	return weighted / total_weight


## Média ponderada de bilhetes por passageiro no mix-alvo de um estágio.
func get_stage_avg_tickets(stage: int) -> float:
	var offset: int = (clampi(stage, 1, 5) - 1) * 5
	if offset + 5 > balance.tier_mix.size():
		return 0.0
	var total_share: float = 0.0
	var weighted: float = 0.0
	for i in range(5):
		var share: float = maxf(0.0, balance.tier_mix[offset + i])
		weighted += share * get_tier_avg_tickets(i + 1)
		total_share += share
	if total_share <= 0.0:
		return 0.0
	return weighted / total_share


## Ganho percentual de bilhetes/passageiro do estágio `tier` sobre o anterior.
func get_tier_ticket_gain_percent(tier: int) -> int:
	if tier < 2:
		return 0
	var before: float = get_stage_avg_tickets(tier - 1)
	var after: float = get_stage_avg_tickets(tier)
	if before <= 0.0:
		return 0
	return int(round((after / before - 1.0) * 100.0))


func get_income_multiplier() -> float:
	var mult: float = get_meta_income_multiplier() * get_album_income_multiplier()
	if has_rule_node("magnata_juros"):
		mult *= 1.10
	return mult


## Recompensa especial (dourado/shiny): sem escala de estação, só renda permanente.
func get_special_ticket_reward(base_tickets: int, special_multiplier: float) -> int:
	var reward: float = float(base_tickets) * get_income_multiplier() * special_multiplier
	if has_rule_card("regra_pacto_maquinista"):
		reward *= 2.0
	reward *= get_capacity_ticket_multiplier()
	return maxi(1, roundi(reward))


## Renda média (moedas/estação) das últimas estações; 0 sem histórico.
func get_recent_avg_station_income() -> float:
	if recent_station_income.is_empty():
		return 0.0
	var total: int = 0
	for value in recent_station_income:
		total += value
	return float(total) / float(recent_station_income.size())


func get_ticket_reward(base_tickets: int) -> int:
	var reward: float = float(base_tickets) * get_reward_multiplier() * get_income_multiplier()
	if has_rule_card("regra_trem_expresso"):
		reward *= 2.0
	if has_rule_card("regra_pacto_maquinista"):
		reward *= 2.0
	if has_rule_card("regra_relogio_quebrado"):
		reward *= 0.70
	if time_train_repeat_active:
		reward *= 0.5
	reward *= get_capacity_ticket_multiplier()
	return maxi(1, roundi(reward))


func get_shiny_chance() -> float:
	if not can_use_album():
		return 0.0
	var chance: float = balance.shiny_chance
	if has_rule_node("magnata_colecionador"):
		chance *= 5.0
	return clampf(chance, 0.0, 1.0)


func get_passageiros_iniciais(passageiros_base: int) -> int:
	return maxi(1, passageiros_base + bonus_inicio)


func get_min_spawn_interval() -> float:
	return balance.spawn_interval_min


func get_min_station_duration() -> float:
	return balance.station_duration_min


func start_run_state() -> void:
	reset_station_seats()
	_reset_card_station_state()
	tickets = 0
	xp = 0
	level = 1
	active_passives.clear()
	_next_premiado_threshold = 20
	_premiado_step = 20
	passive_rerolls_this_station = 0
	_recompute_bonuses()
	_emit_all()


# =============================================================================
# Capacidade do trem (assentos, vagões e cartas de capacidade)
# =============================================================================

## Quantos nós do tronco Vagões estão comprados.
func get_wagon_count() -> int:
	var count: int = 0
	for skill_id in unlocked_skills:
		var skill: SkillData = skills_by_id.get(skill_id) as SkillData
		if skill != null and skill.tipo == "vagao":
			count += 1
	return count


func get_wagon_nodes() -> Array[SkillData]:
	var result: Array[SkillData] = []
	for skill in skill_catalog:
		if skill.tipo == "vagao":
			result.append(skill)
	return result


## Assentos permanentes: base 30 + 10 por vagão (sem cartas da estação).
func get_base_seat_capacity() -> int:
	return balance.base_seats + balance.seats_per_wagon * get_wagon_count()


## Trem Infinito (mítica): sem teto nesta estação.
func has_unlimited_seats() -> bool:
	return has_rule_card("capacidade_trem_infinito")


## Teto de stacks das cartas de capacidade empilháveis (-1 = sem teto).
func get_capacity_card_stack_cap(card_id: String) -> int:
	match card_id:
		"capacidade_banco_extra":
			return 3
		"capacidade_vagao_reserva":
			return 2
	return -1


## Assentos efetivos da estação com as cartas ativas. -1 = sem teto.
## Banco Extra +5 (teto +15), Vagão Reserva +10 (teto 2x), Trem Longo +20
## com retorno decrescente épico, Corredor em Pé +50%, Executiva -10.
func get_seat_capacity() -> int:
	if has_unlimited_seats():
		return -1
	var capacity: int = get_base_seat_capacity()
	capacity += 5 * mini(3, int(active_passives.get("capacidade_banco_extra", 0)))
	capacity += 10 * mini(2, int(active_passives.get("capacidade_vagao_reserva", 0)))
	var longo: PassiveData = passives_by_id.get("capacidade_trem_longo") as PassiveData
	if longo != null:
		capacity += int(floor(20.0 * get_passive_stack_factor(longo, int(active_passives.get(longo.id, 0)))))
	if has_rule_card("capacidade_corredor_pe"):
		capacity = int(floor(float(capacity) * 1.5))
	if has_rule_card("capacidade_classe_executiva"):
		capacity -= 10
	return maxi(5, capacity)


## Multiplicador de bilhetes das cartas de capacidade regra.
func get_capacity_ticket_multiplier() -> float:
	var mult: float = 1.0
	if has_rule_card("capacidade_corredor_pe"):
		mult *= 0.85
	if has_rule_card("capacidade_classe_executiva"):
		mult *= 2.0
	return mult


func get_seats_remaining() -> int:
	var capacity: int = get_seat_capacity()
	if capacity < 0:
		return 999999
	return maxi(0, capacity - station_seats_used)


## Família (3 assentos) não embarca se faltarem lugares: fica na plataforma.
## Boss ocupa 0 e nunca é barrado pelo teto.
func can_board_seats(seats_needed: int, is_boss: bool = false) -> bool:
	if is_boss or has_unlimited_seats():
		return true
	return get_seats_remaining() >= maxi(1, seats_needed)


func reset_station_seats() -> void:
	station_seats_used = 0
	station_boarded_count = 0
	station_train_full = false
	seats_changed.emit(station_seats_used, get_seat_capacity())


## Registra um embarque; retorna true se o trem lotou (deve partir).
func note_boarding(seats_needed: int, is_boss: bool = false) -> bool:
	station_boarded_count += 1
	if not is_boss:
		station_seats_used += maxi(1, seats_needed)
	var capacity: int = get_seat_capacity()
	if capacity > 0 and station_seats_used >= capacity:
		station_train_full = true
	seats_changed.emit(station_seats_used, capacity)
	return station_train_full and not is_boss


# =============================================================================
# Tiers, linha, boss e prestige mix ramp
# =============================================================================

func is_tier_unlocked(tier: int) -> bool:
	return unlocked_tiers.has(tier)


func get_highest_unlocked_tier() -> int:
	var highest: int = 1
	for tier in unlocked_tiers:
		highest = maxi(highest, tier)
	return highest


func get_effective_tier_stage() -> int:
	if prestige_count > 0:
		var stage: int = 1
		for threshold in balance.tier_unlock_stations:
			if stations_completed >= int(ceil(float(threshold) / 2.0)):
				stage += 1
		return clampi(stage, 1, 5)
	return clampi(get_highest_unlocked_tier(), 1, 5)


func get_tier_spawn_weights() -> Array[float]:
	var shares: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var stage: int = get_effective_tier_stage()
	var offset: int = (stage - 1) * 5
	var ramping: Array[int] = []
	var ramping_total: float = 0.0
	for i in range(5):
		var tier: int = i + 1
		if not unlocked_tiers.has(tier) or tier > stage:
			continue
		var target_share: float = balance.tier_mix[offset + i]
		if target_share <= 0.0:
			continue
		if tier > 1:
			var ramp_len: int = maxi(1, balance.tier_ramp_stations)
			var since: int = 0
			if prestige_count > 0:
				ramp_len = maxi(1, int(balance.tier_ramp_stations / 2))
				var threshold: int = int(balance.tier_unlock_stations[mini(tier - 2, balance.tier_unlock_stations.size() - 1)])
				since = stations_completed - int(ceil(float(threshold) / 2.0))
			else:
				since = stations_completed - tier_unlock_stations[tier]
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


func unlock_tier(tier: int) -> void:
	if tier < 1 or tier > 5 or unlocked_tiers.has(tier):
		return
	unlocked_tiers.append(tier)
	unlocked_tiers.sort()
	tier_unlock_stations[tier] = stations_completed
	pending_tier_unlocks.append(tier)
	if can_use_contracts():
		refresh_contracts_if_needed()
		contracts_changed.emit()
	tier_unlocked.emit(tier)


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


func find_passenger_by_name(passenger_name: String) -> PassengerData:
	for passenger in passenger_catalog:
		if passenger.nome == passenger_name:
			return passenger
	return null


# =============================================================================
# Árvore v3: indicadores, linha, regras, respec e upgrade infinito
# =============================================================================

func get_skill_category_order() -> Array[String]:
	var order: Array[String] = []
	order.assign(CATEGORY_ORDER)
	return order


func get_branch_order() -> Array[String]:
	var order: Array[String] = []
	order.assign(BRANCH_ORDER)
	return order


func get_category_order() -> Array[String]:
	return get_skill_category_order()


func get_skills_by_category(category: String) -> Array[SkillData]:
	var result: Array[SkillData] = []
	for skill in skill_catalog:
		if skill.categoria == category and skill.tipo == "indicador":
			result.append(skill)
	return result


func get_indicator_nodes(category: String) -> Array[SkillData]:
	return get_skills_by_category(category)


func get_line_nodes() -> Array[SkillData]:
	var result: Array[SkillData] = []
	for skill in skill_catalog:
		if skill.tipo == "linha":
			result.append(skill)
	return result


func get_branch_nodes(branch: String) -> Array[SkillData]:
	var result: Array[SkillData] = []
	for skill in skill_catalog:
		if skill.tipo == "regra" and skill.ramo == branch:
			result.append(skill)
	return result


func get_indicator_rank(category: String) -> int:
	var rank: int = 0
	for i in range(1, 16):
		if unlocked_skills.has("%s_%d" % [category, i]):
			rank = i
	return rank


## Legado: fundação removida da árvore livre. Mantido para UI/testes antigos
## (soma de ranks), sem travar compra nenhuma.
func get_foundation_points(exclude_category: String, cap_rank: int) -> int:
	var total: int = 0
	for category in CATEGORY_ORDER:
		if category == exclude_category:
			continue
		total += mini(get_indicator_rank(category), cap_rank)
	return total


func get_foundation_points_total() -> int:
	var total: int = 0
	for category in CATEGORY_ORDER:
		total += get_indicator_rank(category)
	return total


## Desconto do Condutor (ponto de especialização aposentado): -1% por nível
## acima do 1 (teto 20%) + meta "pontos" +2%/nível (teto total 30%).
func get_conductor_discount() -> float:
	var discount: float = minf(balance.conductor_discount_cap,
		float(maxi(0, conductor_level - 1)) * balance.conductor_discount_per_level)
	discount += float(get_meta_level("pontos")) * balance.meta_discount_per_level
	return minf(balance.conductor_discount_total_cap, discount)


func get_rule_nodes_owned_count() -> int:
	var count: int = 0
	for skill_id in unlocked_skills:
		var skill: SkillData = skills_by_id.get(skill_id) as SkillData
		if skill != null and skill.tipo == "regra":
			count += 1
	return count


## Preço efetivo em moedas. Indicador/regra têm desconto do Condutor; regra
## custa base x crescimento^(regras já compradas) + custo fixo do nó (sinks).
## Linha e vagão pagam preço cheio (gate é boss/nível, não desconto).
func get_skill_cost(skill: SkillData) -> int:
	if skill == null:
		return 0
	if skill.tipo == "regra":
		var raw: float = float(balance.rule_node_base_cost) \
			* pow(balance.rule_node_cost_growth, float(get_rule_nodes_owned_count())) \
			+ float(skill.custo)
		return maxi(1, roundi(raw * (1.0 - get_conductor_discount())))
	if skill.tipo == "indicador":
		return maxi(1, roundi(float(skill.custo) * (1.0 - get_conductor_discount())))
	return skill.custo


func get_skill_lock_reason(skill: SkillData) -> String:
	if skill == null:
		return "Inválido"
	if unlocked_skills.has(skill.id):
		return "Desbloqueado"
	if skill.tipo == "linha":
		var threshold: int = 0
		if skill.tier_desbloqueado >= 2 and skill.tier_desbloqueado - 2 < balance.tier_unlock_stations.size():
			threshold = balance.tier_unlock_stations[skill.tier_desbloqueado - 2]
		if threshold > 0 and not bosses_defeated.has(threshold):
			return "Boss da estação %d" % threshold
	if skill.tipo == "vagao" or skill.nivel_requisito > 1:
		if conductor_level < skill.nivel_requisito:
			return "Nv. %d" % skill.nivel_requisito
	if not are_prerequisites_met(skill):
		return "Requer nó anterior"
	if skill.tipo == "indicador" and skill.rank > 1 \
			and not unlocked_skills.has("%s_%d" % [skill.categoria, skill.rank - 1]):
		return "Requer rank anterior"
	if not skill.exclusivo_grupo.is_empty():
		for other_id in unlocked_skills:
			var other: SkillData = skills_by_id.get(other_id) as SkillData
			if other != null and other.exclusivo_grupo == skill.exclusivo_grupo:
				return "Capstone exclusivo"
	return "Custo: %d" % get_skill_cost(skill)


func is_skill_unlocked(skill_id: String) -> bool:
	return unlocked_skills.has(skill_id)


func are_prerequisites_met(skill: SkillData) -> bool:
	if skill == null:
		return false
	for required_id in skill.pre_requisito:
		if not unlocked_skills.has(required_id):
			return false
	return true


## Árvore livre: só pré-requisito linear, tier atrás do boss, capstone
## exclusivo, gate de nível dos vagões/pós-prestígio e moedas.
func can_purchase_skill(skill: SkillData) -> bool:
	if skill == null or unlocked_skills.has(skill.id):
		return false
	if skill.tipo == "linha":
		var threshold: int = 0
		if skill.tier_desbloqueado >= 2 and skill.tier_desbloqueado - 2 < balance.tier_unlock_stations.size():
			threshold = balance.tier_unlock_stations[skill.tier_desbloqueado - 2]
		if threshold > 0 and not bosses_defeated.has(threshold):
			return false
	if (skill.tipo == "vagao" or skill.nivel_requisito > 1) and conductor_level < skill.nivel_requisito:
		return false
	if not are_prerequisites_met(skill):
		return false
	if skill.tipo == "indicador" and skill.rank > 1 \
			and not unlocked_skills.has("%s_%d" % [skill.categoria, skill.rank - 1]):
		return false
	if not skill.exclusivo_grupo.is_empty():
		for other_id in unlocked_skills:
			var other: SkillData = skills_by_id.get(other_id) as SkillData
			if other != null and other.exclusivo_grupo == skill.exclusivo_grupo:
				return false
	return coins >= get_skill_cost(skill)


func purchase_skill(skill: SkillData) -> bool:
	if not can_purchase_skill(skill):
		return false
	var cost: int = get_skill_cost(skill)
	if not spend_coins(cost):
		return false
	unlocked_skills.append(skill.id)
	skill_paid_costs[skill.id] = cost
	if skill.tipo == "linha" and skill.tier_desbloqueado >= 2:
		unlock_tier(skill.tier_desbloqueado)
	if skill.id == "magnata_6":
		for contract in contracts:
			contract["recompensa_selos"] = int(contract.get("recompensa_selos", 0)) + 1
	_recompute_bonuses()
	refresh_contracts_if_needed()
	skills_changed.emit()
	seats_changed.emit(station_seats_used, get_seat_capacity())
	save_game()
	return true


func respec_ranks() -> int:
	var ratio: float = 1.0 if not respec_free_used else balance.respec_refund_ratio
	var refund: int = 0
	var removed_ranks: int = 0
	var kept: Array[String] = []
	for skill_id in unlocked_skills:
		var skill: SkillData = skills_by_id.get(skill_id) as SkillData
		if skill != null and (skill.tipo == "indicador" or skill.tipo == "vagao"):
			removed_ranks += 1
			var paid: int = int(skill_paid_costs.get(skill_id, skill.custo))
			refund += int(round(float(paid) * ratio))
			skill_paid_costs.erase(skill_id)
		else:
			kept.append(skill_id)
	if removed_ranks <= 0:
		return 0
	if not respec_free_used:
		respec_free_used = true
	unlocked_skills.clear()
	for skill_id in kept:
		unlocked_skills.append(skill_id)
	if refund > 0:
		add_coins(refund)
	_recompute_bonuses()
	skills_changed.emit()
	save_game()
	return refund


func get_infinite_level(category: String) -> int:
	if category == "forca":
		return maxi(infinite_forca_level, int(infinite_levels.get("forca", 0)))
	return int(infinite_levels.get(category, 0))


func get_infinite_cost(category: String) -> int:
	return maxi(1, roundi(float(balance.infinite_base_cost) \
		* pow(balance.infinite_cost_growth, float(get_infinite_level(category)))))


func buy_infinite(category: String) -> bool:
	if not CATEGORY_ORDER.has(category):
		return false
	var cost: int = get_infinite_cost(category)
	if not spend_coins(cost):
		return false
	infinite_levels[category] = get_infinite_level(category) + 1
	if category == "forca":
		infinite_forca_level = int(infinite_levels["forca"])
	_recompute_bonuses()
	skills_changed.emit()
	save_game()
	return true


func get_infinite_forca_cost() -> int:
	return get_infinite_cost("forca")


func buy_infinite_forca() -> bool:
	return buy_infinite("forca")


## Reroll de carta do level up: 50 moedas, dobra a cada reroll na mesma
## estação. Travar 1 carta custa +50%. Bônus de fragmentos = reroll grátis.
func get_passive_reroll_cost(locked: bool = false) -> int:
	if card_fragment_bonus == "reroll":
		return 0
	var cost: int = balance.passive_reroll_base_cost * int(pow(2.0, float(passive_rerolls_this_station)))
	if locked:
		cost = int(ceil(float(cost) * 1.5))
	return cost


func try_reroll_passive(locked: bool = false) -> bool:
	if card_fragment_bonus == "reroll":
		card_fragment_bonus = ""
		passive_rerolls_this_station += 1
		save_game()
		return true
	if not spend_coins(get_passive_reroll_cost(locked)):
		return false
	passive_rerolls_this_station += 1
	save_game()
	return true

func _recompute_bonuses() -> void:
	multiplicador_forca = 1.0
	bonus_raio = 0
	bonus_tempo = 0.0
	bonus_valor = 0.0
	valor_multiplier = 1.0
	bonus_spawn = 0.0
	bonus_inicio = 0
	bonus_xp = 0.0
	for skill_id in unlocked_skills:
		if not skills_by_id.has(skill_id):
			continue
		var skill: SkillData = skills_by_id.get(skill_id) as SkillData
		if skill == null:
			continue
		if skill.tipo == "indicador":
			match skill.categoria:
				"forca":
					multiplicador_forca *= (1.0 + skill.efeito_valor)
				"raio":
					bonus_raio += int(round(skill.efeito_valor))
				"tempo":
					bonus_tempo += skill.efeito_valor
				"valor":
					valor_multiplier *= (1.0 + skill.efeito_valor)
				"fluxo":
					bonus_spawn += skill.efeito_valor
					if skill.rank <= 10:
						bonus_inicio += 1
		elif skill.tipo == "regra":
			match skill.id:
				"maestro_1", "maestro_4":
					bonus_raio += 20
				"maestro_2":
					bonus_spawn += 0.15
				"maestro_encore":
					bonus_spawn += 0.10
				"magnata_1":
					valor_multiplier *= 1.10
				"magnata_4":
					valor_multiplier *= 1.20
				"magnata_2":
					bonus_xp += 0.25
	# Upgrade infinito (sink): +3% por nível em cada indicador.
	bonus_raio += 3 * get_infinite_level("raio")
	bonus_tempo += 0.25 * float(get_infinite_level("tempo"))
	valor_multiplier *= pow(1.0 + balance.infinite_effect, float(get_infinite_level("valor")))
	bonus_spawn += 0.02 * float(get_infinite_level("fluxo"))
	bonus_raio = maxi(0, bonus_raio)
	multiplicador_forca = maxf(1.0, multiplicador_forca)
	bonus_tempo = maxf(0.0, bonus_tempo)
	valor_multiplier = maxf(1.0, valor_multiplier)
	bonus_valor = valor_multiplier - 1.0
	bonus_spawn = maxf(0.0, bonus_spawn)
	bonus_inicio = maxi(0, bonus_inicio)
	bonus_xp = maxf(0.0, bonus_xp)
	ticket_value = maxf(1.0, float(balance.ticket_value_base) * valor_multiplier \
		* (1.0 + get_passive_bonus("valor")))


# =============================================================================
# Passivas e cartas de regra (level up)
# =============================================================================

## Sorteio único de cartas: cada slot rola raridade (pesos do balance,
## pity e travas da Mítica) e depois a carta dentro da raridade.
## `locked` é a carta travada no reroll: ela volta na oferta sem
## consumir slot de pity nem contar como nova escolha.
func roll_passive_options(count: int = 3, locked: PassiveData = null) -> Array[PassiveData]:
	var options: Array[PassiveData] = []
	var used_categories: Dictionary = {}
	if locked != null:
		options.append(locked)
		if locked.tipo == "percentual":
			used_categories[locked.categoria] = true
	card_choices_this_station += 1
	var force_rare: bool = card_fragment_bonus == "rara"
	if force_rare:
		card_fragment_bonus = ""
	while options.size() < count:
		var rarity: String = _roll_card_rarity(options)
		if force_rare and options.size() == (1 if locked != null else 0):
			rarity = "rara"
		var picked: PassiveData = _pick_card_of_rarity(rarity, options, used_categories)
		if picked == null:
			# Pool da raridade esgotado: desce raridade até achar carta.
			var idx: int = CARD_RARITIES.find(rarity)
			while picked == null and idx > 0:
				idx -= 1
				picked = _pick_card_of_rarity(CARD_RARITIES[idx], options, used_categories)
		if picked == null:
			break
		options.append(picked)
		if picked.tipo == "percentual":
			used_categories[picked.categoria] = true
		_register_card_offer(picked)
	save_game()
	return options


## Rola a raridade de um slot respeitando pity e travas da Mítica.
func _roll_card_rarity(current_options: Array[PassiveData]) -> String:
	# Hard pity da Mítica (espera se estiver em cooldown/gate).
	if card_pity_mythic >= balance.card_pity_mythic_hard_slots and _mythic_can_roll(current_options):
		return "mitica"
	if card_pity_legendary >= balance.card_pity_legendary_slots - 1:
		return "lendaria"
	if card_pity_epic >= balance.card_pity_epic_slots - 1:
		return "epica"
	var weights: Array[float] = []
	var total: float = 0.0
	for i in range(CARD_RARITIES.size()):
		var weight: float = balance.card_rarity_weights[i] if i < balance.card_rarity_weights.size() else 0.0
		if CARD_RARITIES[i] == "mitica":
			if not _mythic_can_roll(current_options):
				weight = 0.0
			elif card_pity_mythic >= balance.card_pity_mythic_soft_slots:
				# Soft pity: +0,25 p.p. a cada 50 slots além de 400.
				var steps: int = int((card_pity_mythic - balance.card_pity_mythic_soft_slots) / 50)
				weight += 0.25 * float(steps + 1)
		weights.append(maxf(0.0, weight))
		total += weights[i]
	if total <= 0.0:
		return "normal"
	var roll: float = _passive_rng.randf() * total
	for i in range(CARD_RARITIES.size()):
		roll -= weights[i]
		if roll <= 0.0:
			var rarity: String = CARD_RARITIES[i]
			# Mítica antes do gate de nível vira Lendária.
			if rarity == "mitica" and conductor_level < balance.card_mythic_unlock_level:
				return "lendaria"
			return rarity
	return "normal"


## Travas da Mítica: gate de nível, cooldown, máx. 1 oferta/estação,
## só nas 6 primeiras escolhas e 1 ativa por estação.
func _mythic_can_roll(current_options: Array[PassiveData]) -> bool:
	if conductor_level < balance.card_mythic_unlock_level:
		return false
	if mythic_cooldown_stations > 0 or mythic_offered_this_station:
		return false
	if card_choices_this_station > 6:
		return false
	for option in current_options:
		if option.raridade == "mitica":
			return false
	for passive_id in active_passives.keys():
		var active: PassiveData = passives_by_id.get(passive_id) as PassiveData
		if active != null and active.raridade == "mitica":
			return false
	return true


## Carta uniforme dentro da raridade (peso da carta), sem repetir carta
## na oferta, sem regra já ativa e sem repetir categoria percentual.
func _pick_card_of_rarity(rarity: String, options: Array[PassiveData], used_categories: Dictionary) -> PassiveData:
	var pool: Array[PassiveData] = []
	for passive in passive_catalog:
		if passive.raridade != rarity or options.has(passive):
			continue
		if passive.tipo == "regra" and active_passives.has(passive.id):
			continue
		if passive.tipo == "percentual" and used_categories.has(passive.categoria):
			continue
		var stack_cap: int = get_capacity_card_stack_cap(passive.id)
		if stack_cap >= 0 and int(active_passives.get(passive.id, 0)) >= stack_cap:
			continue
		pool.append(passive)
	if pool.is_empty():
		return null
	return _pick_weighted(pool)


## Registra a oferta: álbum (vista) e contadores de pity por slot.
## Pegar épica+ zera o pity dela e dos níveis abaixo; mítica idem.
func _register_card_offer(passive: PassiveData) -> void:
	if not card_album_seen.has(passive.id):
		card_album_seen[passive.id] = true
		card_album_changed.emit()
	card_pity_epic += 1
	card_pity_legendary += 1
	card_pity_mythic += 1
	var idx: int = CARD_RARITIES.find(passive.raridade)
	if idx >= 2:
		card_pity_epic = 0
	if idx >= 3:
		card_pity_legendary = 0
	if idx >= 4:
		card_pity_mythic = 0
		mythic_offered_this_station = true


func _pick_weighted(pool: Array[PassiveData]) -> PassiveData:
	if pool.is_empty():
		return null
	var total: float = 0.0
	for passive in pool:
		total += maxf(0.0, passive.peso)
	if total <= 0.0:
		return pool[_passive_rng.randi() % pool.size()]
	var roll: float = _passive_rng.randf() * total
	for passive in pool:
		roll -= maxf(0.0, passive.peso)
		if roll <= 0.0:
			return passive
	return pool[pool.size() - 1]


func apply_passive(passive: PassiveData) -> void:
	if passive == null or passive.id.is_empty():
		return
	if passive.tipo == "regra":
		if active_passives.has(passive.id):
			# Duplicata forçada vira Fragmentos em vez de carta morta.
			add_card_fragments(10)
			return
		active_passives[passive.id] = 1
		if passive.raridade == "mitica":
			mythic_cooldown_stations = balance.card_mythic_cooldown_stations
	else:
		var stack_cap: int = get_capacity_card_stack_cap(passive.id)
		if stack_cap >= 0 and int(active_passives.get(passive.id, 0)) >= stack_cap:
			add_card_fragments(10)
			return
		var stacks: int = int(active_passives.get(passive.id, 0)) + 1
		active_passives[passive.id] = stacks
		if passive.raridade == "normal" and stacks > 5:
			add_card_fragments(5)
	if not card_album_chosen.has(passive.id):
		card_album_chosen[passive.id] = true
		card_album_changed.emit()
	_recompute_bonuses()
	passives_changed.emit()
	seats_changed.emit(station_seats_used, get_seat_capacity())
	save_game()


# =============================================================================
# Álbum de cartas, fragmentos e títulos
# =============================================================================

func add_card_fragments(amount: int) -> void:
	if amount <= 0:
		return
	card_fragments += amount
	card_album_changed.emit()


## Troca fragmentos por reroll grátis ou carta Rara garantida na próxima
## escolha (escolha do jogador no álbum).
func redeem_card_fragments(bonus: String) -> bool:
	if bonus != "reroll" and bonus != "rara":
		return false
	if card_fragments < balance.card_fragment_cost or not card_fragment_bonus.is_empty():
		return false
	card_fragments -= balance.card_fragment_cost
	card_fragment_bonus = bonus
	card_album_changed.emit()
	save_game()
	return true


## Progresso do álbum por raridade: [escolhidas, total].
func get_card_album_progress(rarity: String) -> Array[int]:
	var chosen: int = 0
	var total: int = 0
	for passive in passive_catalog:
		if passive.raridade != rarity:
			continue
		total += 1
		if card_album_chosen.has(passive.id):
			chosen += 1
	return [chosen, total]


## Título cosmético da coleção (sem poder).
func get_card_album_title() -> String:
	var mythic: Array[int] = get_card_album_progress("mitica")
	if mythic[1] > 0 and mythic[0] >= mythic[1]:
		return "Maquinista Mítico"
	var titles: Dictionary = {
		"lendaria": "Colecionador Lendário", "epica": "Colecionador Épico",
		"rara": "Colecionador Raro", "normal": "Colecionador",
	}
	for rarity in ["lendaria", "epica", "rara", "normal"]:
		var progress: Array[int] = get_card_album_progress(rarity)
		if progress[1] > 0 and progress[0] >= progress[1]:
			return str(titles[rarity])
	return ""


## Seed do RNG de cartas (testes de distribuição determinísticos).
func seed_passive_rng(seed_value: int) -> void:
	_passive_rng.seed = seed_value


## Coração da Linha: clique custa 1 bilhete (se tiver).
## Trem do Tempo: snapshot antes do end_station limpar as cartas.
func capture_time_train_snapshot() -> Dictionary:
	if not has_rule_card("regra_trem_tempo") or time_train_used:
		return {}
	return {"passives": active_passives.duplicate(), "level": level, "xp": xp}


## Restaura cartas/nível para a estação repetida (bilhetes x0,5).
func begin_time_train_repeat(snapshot: Dictionary) -> bool:
	if snapshot.is_empty() or time_train_used:
		return false
	time_train_used = true
	time_train_repeat_active = true
	active_passives = (snapshot.get("passives", {}) as Dictionary).duplicate()
	level = maxi(1, int(snapshot.get("level", 1)))
	xp = maxi(0, int(snapshot.get("xp", 0)))
	tickets = 0
	_reset_card_station_state()
	passive_rerolls_this_station = 0
	_recompute_bonuses()
	_emit_all()
	return true


## Nova sequência (voltar ao menu) libera o Trem do Tempo de novo.
func reset_time_train_run() -> void:
	time_train_used = false
	time_train_repeat_active = false


## Zera o estado de cartas da estação (escolhas/oferta de Mítica).
func _reset_card_station_state() -> void:
	card_choices_this_station = 0
	mythic_offered_this_station = false


func spend_tickets(amount: int) -> bool:
	if amount <= 0 or tickets < amount:
		return false
	tickets -= amount
	tickets_changed.emit(tickets)
	return true

# =============================================================================
# Contratos, álbum, prestígio, meta e offline
# =============================================================================

func can_use_contracts() -> bool:
	return conductor_level >= 4 or has_rule_node("magnata_3")


func get_max_contracts() -> int:
	return 4 if has_rule_node("magnata_3") else 3


func refresh_contracts_if_needed() -> void:
	if not can_use_contracts():
		if not contracts.is_empty():
			contracts.clear()
			contracts_changed.emit()
		return
	var today: String = Time.get_date_string_from_system()
	var changed: bool = false
	for contract in contracts:
		if bool(contract.get("diario", false)) and daily_contract_date != today:
			contracts.erase(contract)
			changed = true
			break
	if daily_contract_date != today:
		daily_contract_date = today
		daily_contract_rerolled = false
	var target_count: int = get_max_contracts()
	while contracts.size() < target_count:
		var is_daily: bool = not _has_daily_contract()
		contracts.append(_generate_contract(is_daily))
		changed = true
	if changed:
		contracts_changed.emit()


func _has_daily_contract() -> bool:
	for contract in contracts:
		if bool(contract.get("diario", false)):
			return true
	return false


func _generate_contract(daily: bool = false, template_index: int = -1) -> Dictionary:
	if template_index < 0:
		template_index = _passive_rng.randi() % CONTRACT_TEMPLATES.size()
	var template: Dictionary = CONTRACT_TEMPLATES[template_index]
	var tipo: String = str(template["tipo"])
	var tier: int = 0
	var target: int = int(template["base"])
	if tipo == "board_tier":
		var choices: Array[int] = []
		for t in unlocked_tiers:
			choices.append(t)
		tier = choices[_passive_rng.randi() % choices.size()] if not choices.is_empty() else 1
		target = int(template["base"]) + int(template.get("inc", 0)) * tier
	var step: int = maxi(1, line_station)
	var reward_coins: int = maxi(20, 30 + step * 5)
	var reward_seals: int = 1 if has_rule_node("magnata_6") else 0
	var reward_xp: int = maxi(3, 5 + int(step / 2))
	if daily:
		reward_coins *= 2
		reward_seals += 1
		reward_xp *= 2
	# Teto: contrato nunca paga mais que 25% da renda média recente.
	var avg_income: float = get_recent_avg_station_income()
	if avg_income > 0.0:
		reward_coins = mini(reward_coins, maxi(10, roundi(avg_income * balance.contract_reward_cap_ratio)))
	var description: String = ""
	if tipo == "board_tier":
		description = str(template["texto"]) % [target, tier]
	else:
		description = str(template["texto"]) % target
	contract_seq += 1
	return {
		"id": "%s_%d" % [tipo, contract_seq],
		"tipo": tipo,
		"alvo": target,
		"progresso": 0,
		"descricao": description,
		"recompensa_moedas": reward_coins,
		"recompensa_selos": reward_seals,
		"recompensa_xp": reward_xp,
		"diario": daily,
		"tier": tier,
	}


func reroll_daily_contract() -> bool:
	refresh_contracts_if_needed()
	if not can_use_contracts() or daily_contract_rerolled:
		return false
	for i in range(contracts.size()):
		if bool(contracts[i].get("diario", false)):
			contracts[i] = _generate_contract(true)
			daily_contract_rerolled = true
			contracts_changed.emit()
			return true
	return false


func notify_contract_event(event_type: String, data: Variant) -> void:
	if not can_use_contracts():
		return
	if contracts.is_empty():
		refresh_contracts_if_needed()
		# Contratos recém-gerados não recebem o evento que os gerou:
		# sem isso um gasto grande completava na hora um contrato
		# "spend" recém-criado e creditava a recompensa no mesmo ato.
		return
	var changed: bool = false
	for i in range(contracts.size()):
		var contract: Dictionary = contracts[i]
		var tipo: String = str(contract.get("tipo", ""))
		var target: int = int(contract.get("alvo", 1))
		var progress: int = int(contract.get("progresso", 0))
		var add: int = 0
		match tipo:
			"board_tier":
				if event_type == "board" and int(data.get("tier", 0)) == int(contract.get("tier", 0)):
					add = 1
			"board_total":
				if event_type == "board":
					add = 1
			"tickets":
				if event_type == "tickets":
					add = int(data)
			"stations":
				if event_type == "stations":
					add = int(data)
			"combo":
				if event_type == "combo" and int(data) >= target and progress < target:
					add = target - progress
			"boss":
				if event_type == "boss":
					add = int(data)
			"spend":
				if event_type == "spend":
					add = int(data)
			"clicks":
				if event_type == "hit":
					add = int(data)
		var completed_now: bool = false
		if add > 0:
			progress = mini(target, progress + add)
			contract["progresso"] = progress
			changed = true
			if progress >= target:
				completed_now = true
		if completed_now:
			contract["concluido"] = true
			add_coins(int(contract.get("recompensa_moedas", 0)))
			var seal_reward: int = int(contract.get("recompensa_selos", 0))
			if seal_reward > 0:
				seals += seal_reward
				seals_changed.emit(seals)
			var xp_reward: int = int(contract.get("recompensa_xp", maxi(3, 5 + int(maxi(1, line_station) / 2))))
			if xp_reward > 0:
				add_conductor_xp(xp_reward)
			contracts[i] = _generate_contract(bool(contract.get("diario", false)))
			changed = true
	if changed:
		contracts_changed.emit()


func record_boarding(passenger: PassengerData) -> void:
	if passenger == null:
		return
	var key: String = passenger.nome
	album_counts[key] = int(album_counts.get(key, 0)) + 1
	album_changed.emit()


func get_prestige_reward() -> int:
	return maxi(1, int(best_station / 10) + int(conductor_level / 2))


func can_prestige() -> bool:
	return best_station >= 50 or conductor_level >= get_conductor_level_cap()


func prestige() -> bool:
	if not can_prestige():
		return false
	var reward: int = get_prestige_reward()
	seals += reward
	prestige_count += 1
	coins = 0
	var kept: Array[String] = []
	for skill_id in unlocked_skills:
		var skill: SkillData = skills_by_id.get(skill_id) as SkillData
		if skill != null and skill.tipo == "linha":
			kept.append(skill_id)
	unlocked_skills.clear()
	for skill_id in kept:
		unlocked_skills.append(skill_id)
	active_passives.clear()
	line_station = 1
	best_station = 1
	stations_completed = 0
	infinite_forca_level = 0
	infinite_levels = {"forca": 0, "raio": 0, "tempo": 0, "valor": 0, "fluxo": 0}
	recent_station_income.clear()
	passive_rerolls_this_station = 0
	_reset_card_station_state()
	time_train_used = false
	time_train_repeat_active = false
	for skill_id in skill_paid_costs.keys().duplicate():
		var paid_skill: SkillData = skills_by_id.get(skill_id) as SkillData
		if paid_skill != null and paid_skill.tipo != "linha":
			skill_paid_costs.erase(skill_id)
	conductor_xp = 0
	respec_free_used = false
	special_points = 0
	reset_station_seats()
	bosses_defeated.clear()
	contracts.clear()
	daily_contract_date = ""
	daily_contract_rerolled = false
	pending_offline_tickets = 0
	_recompute_bonuses()
	_emit_all()
	seals_changed.emit(seals)
	refresh_contracts_if_needed()
	save_game()
	return true


func get_meta_upgrade_cost(key: String) -> int:
	var level: int = get_meta_level(key)
	var index: int = mini(level, balance.meta_upgrade_costs.size() - 1)
	return balance.meta_upgrade_costs[index]


func buy_meta_upgrade(key: String) -> bool:
	if not META_UPGRADE_KEYS.has(key):
		return false
	var cost: int = get_meta_upgrade_cost(key)
	if seals < cost:
		return false
	seals -= cost
	meta_upgrades[key] = get_meta_level(key) + 1
	if key == "condutor":
		conductor_level = mini(get_conductor_level_cap(), conductor_level + 1)
	_recompute_bonuses()
	seals_changed.emit(seals)
	save_game()
	return true


func calculate_offline_tickets(elapsed_seconds: float) -> int:
	var conductors: int = get_auto_conductor_count()
	if conductors <= 0:
		return 0
	var cap_seconds: float = balance.offline_cap_hours * 3600.0
	var seconds: float = clampf(elapsed_seconds, 0.0, cap_seconds)
	if seconds <= 0.0:
		return 0
	var stage: int = get_effective_tier_stage()
	var tier_mult: float = 1.0 + balance.offline_tier_bonus * float(maxi(0, stage - 1))
	var meta_mult: float = 1.0 + 0.25 * float(get_meta_level("offline"))
	if has_rule_node("magnata_imperio"):
		meta_mult *= 2.0
	if has_rule_node("magnata_cofre"):
		meta_mult *= 1.5
	var rate: float = balance.offline_base_tickets_per_hour * balance.offline_active_fraction \
		* float(conductors) * tier_mult * meta_mult
	# Teto: offline <= 30% da renda ativa estimada/h (histórico recente).
	var avg_income: float = get_recent_avg_station_income()
	if avg_income > 0.0 and ticket_value > 0.0:
		var station_seconds: float = (12.0 + bonus_tempo) * balance.station_duration_scale + 1.2
		var active_tickets_per_hour: float = (avg_income / ticket_value) * 3600.0 / station_seconds
		rate = minf(rate, active_tickets_per_hour * balance.offline_active_income_fraction)
	return maxi(0, floori(rate * seconds / 3600.0))


func collect_offline() -> int:
	var tickets_offline: int = pending_offline_tickets
	pending_offline_tickets = 0
	if tickets_offline <= 0:
		return 0
	add_coins(roundi(float(tickets_offline) * ticket_value))
	save_game()
	return tickets_offline


# =============================================================================
# Save / Load
# =============================================================================

func get_save_data() -> Dictionary:
	last_seen_at = Time.get_unix_time_from_system()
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
		"bosses_defeated": bosses_defeated.duplicate(),
		"conductor_level": conductor_level,
		"conductor_xp": conductor_xp,
		"special_points": special_points,
		"prestige_count": prestige_count,
		"seals": seals,
		"meta_upgrades": meta_upgrades.duplicate(),
		"infinite_forca_level": get_infinite_level("forca"),
		"infinite_levels": infinite_levels.duplicate(),
		"skill_paid_costs": skill_paid_costs.duplicate(),
		"recent_station_income": recent_station_income.duplicate(),
		"respec_free_used": respec_free_used,
		"contracts": contracts.duplicate(true),
		"daily_contract_date": daily_contract_date,
		"daily_contract_rerolled": daily_contract_rerolled,
		"contract_seq": contract_seq,
		"album_counts": album_counts.duplicate(),
		"card_pity_epic": card_pity_epic,
		"card_pity_legendary": card_pity_legendary,
		"card_pity_mythic": card_pity_mythic,
		"card_album_seen": card_album_seen.duplicate(),
		"card_album_chosen": card_album_chosen.duplicate(),
		"card_fragments": card_fragments,
		"card_fragment_bonus": card_fragment_bonus,
		"mythic_cooldown_stations": mythic_cooldown_stations,
		"last_seen_at": last_seen_at,
	}


func save_game() -> bool:
	return SaveSystem.save_game(get_save_data())


func load_game() -> bool:
	var data: Dictionary = SaveSystem.load_game()
	if data.is_empty():
		return false
	var legacy_version: int = int(data.get("version", 1))
	# Legado (v1/v2, sem Condutor) migra árvore/linha; v3 só ganha a migração
	# de capacidade (vagões retroativos) sem confiscar nada.
	var needs_migration: bool = legacy_version < 3 or not data.has("conductor_level")
	var needs_seats_migration: bool = legacy_version < SaveSystem.SAVE_VERSION
	if needs_migration or needs_seats_migration:
		SaveSystem.backup_current()
	var legacy_record: int = maxi(0, int(data.get("stations_completed", 0)))
	coins = maxi(0, int(data.get("coins", 0)))
	tickets = 0
	level = 1
	xp = 0
	stations_completed = legacy_record
	active_passives.clear()
	pending_tier_unlocks.clear()
	respec_free_used = false
	tier_unlock_stations = [0, 0, 0, 0, 0, 0]
	unlocked_skills.clear()
	var raw_unlocked: Variant = data.get("unlocked_skills", [])
	var raw_skill_ids: Array[String] = []
	if raw_unlocked is Array:
		for entry in (raw_unlocked as Array):
			var skill_id: String = str(entry)
			if not raw_skill_ids.has(skill_id):
				raw_skill_ids.append(skill_id)
	# Carrega campos da linha/tiers primeiro.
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
		_migrate_legacy_line(legacy_record)
	bosses_defeated.clear()
	var raw_bosses: Variant = data.get("bosses_defeated", [])
	if raw_bosses is Array:
		for entry in (raw_bosses as Array):
			var station_num: int = int(entry)
			if not bosses_defeated.has(station_num):
				bosses_defeated.append(station_num)
	if needs_migration:
		_migrate_skills_and_conductor(raw_skill_ids, legacy_record, legacy_version)
		# Tiers desbloqueados em saves v1/v2 pressupõem os bosses e nós de linha correspondentes.
		var line_ids: Array[String] = ["linha_regular", "linha_premium", "linha_elite", "linha_lendaria"]
		for i in balance.tier_unlock_stations.size():
			var migrated_tier: int = i + 2
			if unlocked_tiers.has(migrated_tier):
				var boss_station: int = balance.tier_unlock_stations[i]
				if not bosses_defeated.has(boss_station):
					bosses_defeated.append(boss_station)
				var line_id: String = line_ids[i] if i < line_ids.size() else ""
				if skills_by_id.has(line_id) and not unlocked_skills.has(line_id):
					unlocked_skills.append(line_id)
	else:
		for skill_id in raw_skill_ids:
			if skills_by_id.has(skill_id):
				unlocked_skills.append(skill_id)
		conductor_level = clampi(int(data.get("conductor_level", 1)), 1, 200)
		conductor_xp = maxi(0, int(data.get("conductor_xp", 0)))
		special_points = maxi(0, int(data.get("special_points", 0)))
		prestige_count = maxi(0, int(data.get("prestige_count", 0)))
		seals = maxi(0, int(data.get("seals", 0)))
		infinite_forca_level = maxi(0, int(data.get("infinite_forca_level", 0)))
		infinite_levels = {"forca": infinite_forca_level, "raio": 0, "tempo": 0, "valor": 0, "fluxo": 0}
		var raw_infinite: Variant = data.get("infinite_levels", {})
		if raw_infinite is Dictionary:
			for category in CATEGORY_ORDER:
				infinite_levels[category] = maxi(0, int((raw_infinite as Dictionary).get(category, 0)))
			infinite_levels["forca"] = maxi(infinite_forca_level, int(infinite_levels["forca"]))
			infinite_forca_level = int(infinite_levels["forca"])
		skill_paid_costs.clear()
		var raw_paid: Variant = data.get("skill_paid_costs", {})
		if raw_paid is Dictionary:
			for key in (raw_paid as Dictionary).keys():
				skill_paid_costs[str(key)] = maxi(0, int((raw_paid as Dictionary)[key]))
		recent_station_income.clear()
		var raw_income: Variant = data.get("recent_station_income", [])
		if raw_income is Array:
			for entry in (raw_income as Array):
				recent_station_income.append(maxi(0, int(entry)))
			while recent_station_income.size() > 5:
				recent_station_income.pop_front()
		respec_free_used = bool(data.get("respec_free_used", false))
		meta_upgrades = {"renda": 0, "pontos": 0, "condutor": 0, "offline": 0}
		var raw_meta: Variant = data.get("meta_upgrades", {})
		if raw_meta is Dictionary:
			for key in META_UPGRADE_KEYS:
				meta_upgrades[key] = maxi(0, int((raw_meta as Dictionary).get(key, 0)))
	if needs_seats_migration:
		_migrate_seats_and_points(data)
	album_counts.clear()
	var raw_album: Variant = data.get("album_counts", {})
	if raw_album is Dictionary:
		for key in (raw_album as Dictionary).keys():
			album_counts[str(key)] = maxi(0, int((raw_album as Dictionary)[key]))
	# Cartas: save antigo começa pity zerado e álbum vazio (nada confiscado).
	card_pity_epic = maxi(0, int(data.get("card_pity_epic", 0)))
	card_pity_legendary = maxi(0, int(data.get("card_pity_legendary", 0)))
	card_pity_mythic = maxi(0, int(data.get("card_pity_mythic", 0)))
	card_album_seen.clear()
	var raw_seen: Variant = data.get("card_album_seen", {})
	if raw_seen is Dictionary:
		for key in (raw_seen as Dictionary).keys():
			if passives_by_id.has(str(key)):
				card_album_seen[str(key)] = true
	card_album_chosen.clear()
	var raw_chosen: Variant = data.get("card_album_chosen", {})
	if raw_chosen is Dictionary:
		for key in (raw_chosen as Dictionary).keys():
			if passives_by_id.has(str(key)):
				card_album_chosen[str(key)] = true
				card_album_seen[str(key)] = true
	card_fragments = maxi(0, int(data.get("card_fragments", 0)))
	card_fragment_bonus = str(data.get("card_fragment_bonus", ""))
	if card_fragment_bonus != "reroll" and card_fragment_bonus != "rara":
		card_fragment_bonus = ""
	mythic_cooldown_stations = maxi(0, int(data.get("mythic_cooldown_stations", 0)))
	_reset_card_station_state()
	contracts.clear()
	var raw_contracts: Variant = data.get("contracts", [])
	if raw_contracts is Array:
		for entry in (raw_contracts as Array):
			if entry is Dictionary:
				contracts.append((entry as Dictionary).duplicate(true))
	daily_contract_date = str(data.get("daily_contract_date", ""))
	daily_contract_rerolled = bool(data.get("daily_contract_rerolled", false))
	contract_seq = maxi(0, int(data.get("contract_seq", 0)))
	last_seen_at = float(data.get("last_seen_at", Time.get_unix_time_from_system()))
	_recompute_bonuses()
	var elapsed: float = Time.get_unix_time_from_system() - last_seen_at
	if elapsed < 0.0:
		elapsed = 0.0
	pending_offline_tickets = calculate_offline_tickets(elapsed)
	if has_rule_node("magnata_imperio") and pending_offline_tickets > 0:
		add_coins(roundi(float(pending_offline_tickets) * ticket_value))
		pending_offline_tickets = 0
	refresh_contracts_if_needed()
	_emit_all()
	return true


## Migração capacidade (save pré-v4): vagões retroativos pelo recorde
## (recorde 20->I, 30->II, 40->III, ... teto VI), regras já compradas
## mantidas e pontos de especialização não gastos viram 150 moedas/ponto.
## Nada é confiscado; preço pago dos vagões concedidos = 0 (respec sem lucro).
func _migrate_seats_and_points(data: Dictionary) -> void:
	var retro_wagons: int = clampi(int(best_station / 10) - 1, 0, 6)
	for rank in range(1, retro_wagons + 1):
		var wagon_id: String = "vagao_%d" % rank
		if skills_by_id.has(wagon_id) and not unlocked_skills.has(wagon_id):
			unlocked_skills.append(wagon_id)
			skill_paid_costs[wagon_id] = 0
	var legacy_points: int = maxi(0, int(data.get("special_points", 0)))
	if legacy_points > 0:
		coins += legacy_points * 150
	special_points = 0


func _migrate_legacy_line(legacy_record: int) -> void:
	line_station = maxi(1, legacy_record + 1)
	best_station = maxi(1, legacy_record)
	unlocked_tiers = [1]
	for i in balance.tier_unlock_stations.size():
		if legacy_record >= balance.tier_unlock_stations[i]:
			var tier: int = i + 2
			unlocked_tiers.append(tier)
			tier_unlock_stations[tier] = -maxi(1, balance.tier_ramp_stations)
			var line_id: String = ["linha_regular", "linha_premium", "linha_elite", "linha_lendaria"][i]
			if skills_by_id.has(line_id) and not unlocked_skills.has(line_id):
				unlocked_skills.append(line_id)
	pending_tier_unlocks.clear()


func _migrate_skills_and_conductor(raw_skill_ids: Array[String], legacy_record: int, _legacy_version: int) -> void:
	var counts: Dictionary = {}
	var refund: int = 0
	var legacy_costs: Array[int] = [20, 50, 120, 300, 750, 1800, 4500]
	for skill_id in raw_skill_ids:
		if skill_id.ends_with("_linha") or skill_id.begins_with("linha_") or skills_by_id.has(skill_id):
			# Se já existe na nova árvore, mantém (regras/linha/indicador).
			if skills_by_id.has(skill_id):
				var existing: SkillData = skills_by_id[skill_id] as SkillData
				if existing.tipo == "regra" or existing.tipo == "linha":
					if not unlocked_skills.has(skill_id):
						unlocked_skills.append(skill_id)
					continue
		var base: String = skill_id
		var tier_index: int = 0
		var parts: PackedStringArray = skill_id.rsplit("_", true, 1)
		if parts.size() == 2:
			base = parts[0]
			tier_index = maxi(0, int(parts[1]) - 1)
		if base == "xp":
			if tier_index < legacy_costs.size():
				refund += legacy_costs[tier_index]
			continue
		if base in ["spawn", "inicio"]:
			counts["fluxo"] = int(counts.get("fluxo", 0)) + 1
			continue
		if base in ["forca", "raio", "tempo", "valor"]:
			counts[base] = int(counts.get(base, 0)) + 1
	if refund > 0:
		coins += refund
	for category in CATEGORY_ORDER:
		var old_count: int = int(counts.get(category, 0))
		if old_count <= 0:
			continue
		var max_old: int = 14 if category == "fluxo" else 7
		var new_rank: int = clampi(int(round(float(old_count) / float(max_old) * 10.0)), 1, 10)
		for rank in range(1, new_rank + 1):
			var id: String = "%s_%d" % [category, rank]
			if not unlocked_skills.has(id):
				unlocked_skills.append(id)
	var score: float = float(legacy_record * 30 + raw_skill_ids.size() * 50)
	var estimated: int = 1
	if score > 0.0:
		estimated = int(round(pow(score / balance.conductor_xp_base, 1.0 / balance.conductor_xp_exponent)))
	conductor_level = clampi(estimated, 1, balance.conductor_level_cap)
	conductor_xp = 0
	special_points = 0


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
	bosses_defeated.clear()
	conductor_level = 1
	conductor_xp = 0
	special_points = 0
	prestige_count = 0
	seals = 0
	meta_upgrades = {"renda": 0, "pontos": 0, "condutor": 0, "offline": 0}
	infinite_forca_level = 0
	infinite_levels = {"forca": 0, "raio": 0, "tempo": 0, "valor": 0, "fluxo": 0}
	skill_paid_costs.clear()
	recent_station_income.clear()
	passive_rerolls_this_station = 0
	respec_free_used = false
	contracts.clear()
	daily_contract_date = ""
	daily_contract_rerolled = false
	contract_seq = 0
	album_counts.clear()
	card_pity_epic = 0
	card_pity_legendary = 0
	card_pity_mythic = 0
	card_album_seen.clear()
	card_album_chosen.clear()
	card_fragments = 0
	card_fragment_bonus = ""
	mythic_cooldown_stations = 0
	_reset_card_station_state()
	time_train_used = false
	time_train_repeat_active = false
	last_seen_at = Time.get_unix_time_from_system()
	pending_offline_tickets = 0
	reset_station_seats()
	unlocked_skills.clear()
	active_passives.clear()
	_next_premiado_threshold = 20
	_premiado_step = 20
	_recompute_bonuses()
	_emit_all()
	seals_changed.emit(seals)


func _emit_all() -> void:
	coins_changed.emit(coins)
	tickets_changed.emit(tickets)
	xp_changed.emit(xp)
	level_changed.emit(level)
	skills_changed.emit()
	passives_changed.emit()
	conductor_changed.emit(conductor_level, conductor_xp)
	contracts_changed.emit()
	album_changed.emit()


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


func _sort_skills(a: SkillData, b: SkillData) -> bool:
	var tipo_order: Array[String] = ["indicador", "linha", "vagao", "regra"]
	var order_a: int = tipo_order.find(a.tipo)
	var order_b: int = tipo_order.find(b.tipo)
	if order_a != order_b:
		return order_a < order_b
	if a.tipo == "indicador":
		var cat_a: int = CATEGORY_ORDER.find(a.categoria)
		var cat_b: int = CATEGORY_ORDER.find(b.categoria)
		if cat_a != cat_b:
			return cat_a < cat_b
		return a.rank < b.rank
	if a.tipo == "linha":
		return a.tier_desbloqueado < b.tier_desbloqueado
	if a.tipo == "vagao":
		return a.rank < b.rank
	var branch_a: int = BRANCH_ORDER.find(a.ramo)
	var branch_b: int = BRANCH_ORDER.find(b.ramo)
	if branch_a != branch_b:
		return branch_a < branch_b
	if a.rank != b.rank:
		return a.rank < b.rank
	return a.id < b.id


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
