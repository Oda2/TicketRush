extends Node
## Teste de fumaça (smoke test) do TicketRush — cobre a árvore v3 completa (issue #3).
## Executa com: godot --headless --path . res://tests/SmokeTest.tscn
## Usa save isolado em user://smoke_test_save.json (não toca o save real).

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveSystem.set_save_path("user://smoke_test_save.json")
	SaveSystem.delete_save()
	Settings.set_settings_path("user://smoke_test_settings.cfg")
	await get_tree().process_frame
	await _run_all()
	print("")
	print("SMOKE TEST: %d checks, %d falhas" % [_checks, _failures])
	SaveSystem.delete_save()
	SaveSystem.reset_save_path()
	Settings.reset_settings_path()
	get_tree().quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  [OK] ", label)
	else:
		_failures += 1
		print("  [FALHOU] ", label)


func _run_all() -> void:
	SaveSystem.delete_save()
	GameManager.reset_progress()

	_test_catalog_and_data()
	_test_city_backgrounds()
	_test_economy_combat_scaling()
	_test_conductor()
	_test_tree_v3_gates_and_rules()
	_test_branch_effects()
	_test_balance_rework()
	await _test_seats_capacity()
	_test_save_atomic_backup_and_migration()
	_test_tiers_and_ramp()
	_test_line_and_boss_rules()
	await _test_rule_cards_and_splash()
	_test_card_rarities()
	await _test_contracts_prestige_album_offline()
	await _test_main_scene_integration()
	await _test_station_end_and_summary()
	await _test_boss_unlock_flow()
	await _test_menu_reset()
	await _test_settings()

	SaveSystem.delete_save()
	get_tree().paused = false


func _test_catalog_and_data() -> void:
	print("== Catálogo e dados ==")
	GameManager.reset_progress()
	_check(GameManager.skill_catalog.size() == 119, "árvore tem 119 nós (75 indicadores + 4 linhas + 10 vagões + 30 regras)")
	var indicator_count: int = 0
	var line_count: int = 0
	var wagon_count: int = 0
	var rule_count: int = 0
	for skill in GameManager.skill_catalog:
		if skill.tipo == "indicador":
			indicator_count += 1
		elif skill.tipo == "linha":
			line_count += 1
		elif skill.tipo == "vagao":
			wagon_count += 1
		elif skill.tipo == "regra":
			rule_count += 1
	_check(indicator_count == 75 and line_count == 4 and wagon_count == 10 and rule_count == 30, "contagem por tipo confere")
	_check(GameManager.get_category_order() == ["forca", "raio", "tempo", "valor", "fluxo"], "5 indicadores (XP removido, Fluxo funde Spawn+Início)")
	_check(GameManager.skills_by_id.has("forca_15") and GameManager.skills_by_id.has("fluxo_1"), "indicadores vão até o rank 15 (maestria)")
	_check(GameManager.skills_by_id.has("linha_regular") and GameManager.skills_by_id.has("linha_lendaria"), "nós de linha presentes")
	_check(GameManager.skills_by_id.has("punho_1") and GameManager.skills_by_id.has("magnata_colecionador"), "nós de ramo e capstones presentes")
	var forca_1: SkillData = GameManager.skills_by_id["forca_1"] as SkillData
	var raio_1: SkillData = GameManager.skills_by_id["raio_1"] as SkillData
	var linha_regular: SkillData = GameManager.skills_by_id["linha_regular"] as SkillData
	_check(forca_1.custo == 20 and raio_1.custo == 25, "preço por fórmula: Força I=20, Raio I=25")
	_check(linha_regular.custo == 300 and linha_regular.nivel_requisito == 1 and linha_regular.fundacao_requisito == 0, "Linha Regular: custo 300, só boss+moedas")
	_check(GameManager.passenger_catalog.size() == 25, "catálogo de passageiros tem 25 tipos")
	var tier_counts: Dictionary = {}
	var unique_sprites: Dictionary = {}
	var all_animated: bool = true
	for passenger in GameManager.passenger_catalog:
		tier_counts[passenger.tier] = int(tier_counts.get(passenger.tier, 0)) + 1
		if passenger.sprite != null:
			unique_sprites[passenger.sprite.resource_path] = true
		if passenger.walk_sprite == null or passenger.hurt_sprite == null:
			all_animated = false
	_check(tier_counts.size() == 5 and tier_counts.get(1, 0) == 5 and tier_counts.get(5, 0) == 5, "25 passageiros em 5 tiers de 5")
	_check(unique_sprites.size() == 25, "25 passageiros com sprites únicos")
	_check(all_animated, "passageiros com folhas idle, walk e hurt")
	_check(GameManager.passive_catalog.size() == 56, "catálogo tem 56 cartas (32 percentuais + 24 de regra)")
	var rule_cards: int = 0
	var rarity_counts: Dictionary = {}
	for passive in GameManager.passive_catalog:
		if passive.tipo == "regra":
			rule_cards += 1
		rarity_counts[passive.raridade] = int(rarity_counts.get(passive.raridade, 0)) + 1
	_check(rule_cards == 24, "24 cartas de regra no catálogo")
	_check(rarity_counts.get("normal", 0) == 20 and rarity_counts.get("rara", 0) == 13 \
		and rarity_counts.get("epica", 0) == 8 and rarity_counts.get("lendaria", 0) == 10 \
		and rarity_counts.get("mitica", 0) == 5, "pool por raridade: 20/13/8/10/5")
	_check(GameManager.get_min_spawn_interval() == 0.4, "intervalo mínimo de spawn = 0.4")
	_check(GameManager.get_min_station_duration() == 3.0, "duração mínima de estação = 3s")
	_check(is_equal_approx(GameManager.ticket_value, 5.0), "ticket_value inicial = 5")


func _test_city_backgrounds() -> void:
	print("== Fundos de cidade ==")
	GameManager.reset_progress()
	_check(CityBackgrounds.get_city_count() == 4, "4 fundos de cidade CraftPix")
	var unique_textures: Dictionary = {}
	for i in CityBackgrounds.get_city_count():
		var texture: Texture2D = CityBackgrounds.CITY_TEXTURES[i]
		if texture != null:
			unique_textures[texture.resource_path] = true
	_check(unique_textures.size() == 4, "fundos de cidade são texturas distintas")
	_check(CityBackgrounds.STATIONS_PER_CITY == 5, "cada cidade dura 5 estações")
	_check(CityBackgrounds.get_city_index(1) == 0 and CityBackgrounds.get_city_index(5) == 0, "estações 1-5 usam a cidade 1")
	_check(CityBackgrounds.get_city_index(6) == 1 and CityBackgrounds.get_city_index(10) == 1, "estações 6-10 usam a cidade 2")
	_check(CityBackgrounds.get_city_index(11) == 2 and CityBackgrounds.get_city_index(15) == 2, "estações 11-15 usam a cidade 3")
	_check(CityBackgrounds.get_city_index(16) == 3 and CityBackgrounds.get_city_index(20) == 3, "estações 16-20 usam a cidade 4")
	_check(CityBackgrounds.get_city_index(21) == 0, "ciclo de cidades recomeça na estação 21")
	_check(CityBackgrounds.get_station_in_city(1) == 1 and CityBackgrounds.get_station_in_city(6) == 1 and CityBackgrounds.get_station_in_city(10) == 5, "estação dentro da cidade é reiniciada a cada troca")
	_check(CityBackgrounds.get_city_name(1) != CityBackgrounds.get_city_name(6) \
		and CityBackgrounds.get_city_name(6) != CityBackgrounds.get_city_name(11) \
		and CityBackgrounds.get_city_name(11) != CityBackgrounds.get_city_name(16), "cidades têm nomes distintos")


func _test_economy_combat_scaling() -> void:
	print("== Economia, combate e escala ==")
	GameManager.reset_progress()
	GameManager.add_tickets(2)
	_check(GameManager.tickets == 2, "add_tickets soma bilhetes")
	_check(GameManager.xp == 20, "2 bilhetes = 20 XP (10 por bilhete, sem árvore XP)")
	GameManager.add_coins(20)
	_check(GameManager.coins == 20 and GameManager.spend_coins(50) == false, "spend_coins recusa saldo insuficiente")
	_check(GameManager.spend_coins(5) == true and GameManager.coins == 15, "spend_coins desconta moedas")
	GameManager.add_xp(85)
	_check(GameManager.level == 2 and GameManager.xp == 5, "105 XP: nível 2 e sobram 5")
	_check(GameManager.get_xp_para_proximo_nivel() == 200, "nível 2 exige 200 XP")
	GameManager.add_xp(650)
	_check(GameManager.level == 4 and GameManager.xp == 155, "655 XP: nível 4 e sobram 155")
	_check(GameManager.get_cliques_necessarios(5) == 5 and GameManager.get_cliques_necessarios(1) == 1, "cliques base sem bônus")
	_check(is_equal_approx(GameManager.balance.hp_scale, 10.0), "HP escala x10")
	_check(is_equal_approx(GameManager.get_passenger_hp_max(3), 30.0), "Comum base HP = 30")
	_check(is_equal_approx(GameManager.get_click_damage(), 10.0), "dano base por clique = 10")
	_check(is_equal_approx(GameManager.get_crit_chance(), 0.05), "chance de crítico base = 5%")
	_check(is_equal_approx(GameManager.get_crit_multiplier(), 3.0), "crítico base = x3")
	_check(is_equal_approx(GameManager.get_overkill_splash_ratio(), 0.5), "overkill splash base = 50%")
	_check(is_equal_approx(GameManager.get_combo_bonus_per_stack(), 0.02) and GameManager.get_combo_max_stacks() == 25, "combo: +2%/stack, teto 25 stacks")
	var base_hp: float = GameManager.get_passenger_hp_max(3)
	GameManager.stations_completed = 10
	_check(is_equal_approx(GameManager.get_passenger_hp_max(3), base_hp * pow(1.04, 10)), "HP escala x1.04 por estação")
	_check(GameManager.get_ticket_reward(10) == roundi(10.0 * pow(1.01, 10)), "recompensa escala x1.01 por estação")
	GameManager.reset_progress()


func _test_conductor() -> void:
	print("== Condutor lv1-20 ==")
	GameManager.reset_progress()
	_check(GameManager.conductor_level == 1 and GameManager.conductor_xp == 0, "Condutor começa no Nv. 1")
	_check(GameManager.get_conductor_level_cap() == 20, "teto inicial = Nv. 20")
	var need_1: int = GameManager.get_conductor_xp_required()
	_check(need_1 > 0 and need_1 < 200, "curva de XP do Condutor (Nv.1→2 = %d)" % need_1)
	GameManager.add_conductor_xp(need_1)
	_check(GameManager.conductor_level == 2 and GameManager.conductor_xp == 0, "sobe para Nv. 2 ao atingir XP")
	_check(GameManager.special_points == 0 and is_equal_approx(GameManager.get_conductor_discount(), 0.01), "ponto aposentado: Nv.2 = desconto de 1%")
	GameManager.add_conductor_xp(100000)
	_check(GameManager.conductor_level == 20 and GameManager.conductor_xp == 0, "XP trava no teto Nv. 20")
	_check(is_equal_approx(GameManager.get_conductor_discount(), 0.19), "desconto do Condutor no Nv.20 = 19%")
	GameManager.reset_progress()


func _test_tree_v3_gates_and_rules() -> void:
	print("== Árvore v3: gates, fundação, preço, regras e respec ==")
	GameManager.reset_progress()
	var forca_2: SkillData = GameManager.skills_by_id["forca_2"] as SkillData
	var raio_2: SkillData = GameManager.skills_by_id["raio_2"] as SkillData
	_check(GameManager.can_purchase_skill(GameManager.skills_by_id["forca_1"]) == false, "não compra sem moedas")
	GameManager.add_coins(50000)
	_check(GameManager.purchase_skill(GameManager.skills_by_id["forca_1"]) == true, "compra Força I por 20")
	_check(GameManager.coins == 50000 - 20 and is_equal_approx(GameManager.multiplicador_forca, 1.25), "Força I aplica x1.25")
	_check(GameManager.can_purchase_skill(forca_2) == true, "árvore livre: Força II comprável sem nível/fundação")
	_check(GameManager.get_skill_lock_reason(forca_2).begins_with("Custo"), "Força II mostra só o custo")
	_check(GameManager.purchase_skill(GameManager.skills_by_id["raio_1"]) == true, "compra Raio I (25)")
	_check(GameManager.purchase_skill(GameManager.skills_by_id["fluxo_1"]) == true, "compra Fluxo I (15)")
	_check(GameManager.purchase_skill(GameManager.skills_by_id["tempo_1"]) == true, "compra Tempo I (20)")
	_check(GameManager.bonus_raio == 15 and is_equal_approx(GameManager.bonus_spawn, 0.1) and GameManager.bonus_inicio == 1, "Raio I=+15, Fluxo I=-0.1s e +1 inicial")
	_check(GameManager.can_purchase_skill(forca_2) == true, "Força II segue comprável (linear)")
	_check(GameManager.purchase_skill(forca_2) == true, "compra Força II")
	_check(is_equal_approx(GameManager.multiplicador_forca, 1.5625), "Força II multiplica para 1.5625x")
	_check(GameManager.can_purchase_skill(GameManager.skills_by_id["forca_4"]) == false, "Força IV exige o rank anterior")
	_check(GameManager.purchase_skill(GameManager.skills_by_id["valor_1"]) == true, "compra Valor I")
	_check(GameManager.purchase_skill(GameManager.skills_by_id["raio_2"]) == true and GameManager.purchase_skill(GameManager.skills_by_id["fluxo_2"]) == true, "compra Raio II e Fluxo II (largura)")
	_check(GameManager.can_purchase_skill(GameManager.skills_by_id["forca_3"]) == true, "rank anterior libera Força III")
	_check(GameManager.purchase_skill(GameManager.skills_by_id["forca_3"]) == true, "compra Força III")
	_check(is_equal_approx(GameManager.multiplicador_forca, pow(1.25, 3)), "3 nós de Força = 1.25^3")
	_check(GameManager.get_cliques_necessarios(3) == 2 and GameManager.get_cliques_necessarios(12) == 7, "breakpoints com Força III (3→2, 12→7)")
	_check(GameManager.bonus_tempo == 1.0 and is_equal_approx(GameManager.bonus_valor, 0.04) and is_equal_approx(GameManager.ticket_value, 5.2), "Tempo I (+1s)/Valor I (+4%) aplicados")
	_check(GameManager.is_skill_unlocked("raio_2"), "Raio II comprado na árvore livre")

	# Regra: ramo Punho de Ferro (6 nós + capstone exclusivo).
	GameManager.conductor_level = 18
	GameManager.add_coins(100000)
	for node_id in ["punho_1", "punho_2", "punho_3", "punho_4", "punho_5", "punho_6"]:
		_check(GameManager.purchase_skill(GameManager.skills_by_id[node_id]) == true, "compra regra %s" % node_id)
	_check(GameManager.get_rule_nodes_owned_count() == 6, "6 regras compradas em moeda")
	_check(is_equal_approx(GameManager.get_crit_chance(), 0.15), "Crítico I soma +10% (15%)")
	_check(is_equal_approx(GameManager.get_crit_multiplier(), 4.0), "Crítico II eleva crítico para x4")
	_check(GameManager.get_crit_ticket_bonus() == 1, "Crítico II dá +1 bilhete por abate crítico")
	_check(is_equal_approx(GameManager.get_knockback_multiplier(), 2.0), "Impacto dobra o knockback")
	_check(is_equal_approx(GameManager.get_overkill_splash_ratio(), 1.0), "Splash eleva overkill para 100%")
	_check(GameManager.purchase_skill(GameManager.skills_by_id["punho_terremoto"]) == true, "compra capstone Terremoto")
	_check(GameManager.get_skill_lock_reason(GameManager.skills_by_id["punho_executor"]) == "Capstone exclusivo", "capstone alternativo fica exclusivo")
	_check(GameManager.can_purchase_skill(GameManager.skills_by_id["punho_executor"]) == false, "não compra segundo capstone do mesmo ramo")

	# Nó de linha exige boss + nível + fundação + moedas.
	var linha_regular: SkillData = GameManager.skills_by_id["linha_regular"] as SkillData
	_check(GameManager.get_skill_lock_reason(linha_regular).begins_with("Boss"), "Linha Regular exige boss da estação 10")
	GameManager.bosses_defeated.append(10)
	GameManager.coins = 5000
	GameManager.contracts.clear()
	for _i in 3:
		GameManager.contracts.append({"id": "dummy", "tipo": "boss", "alvo": 99, "progresso": 0, "descricao": "dummy", "recompensa_moedas": 0, "recompensa_selos": 0, "diario": false, "tier": 0})
	_check(GameManager.can_purchase_skill(linha_regular) == true, "Linha Regular liberada após o boss")
	_check(GameManager.purchase_skill(linha_regular) == true, "compra Linha Regular")
	_check(GameManager.unlocked_tiers.has(2) and GameManager.take_pending_tier_unlocks() == [2], "compra da linha desbloqueia Tier 2 e enfileira modal")
	_check(GameManager.coins == 5000 - 300, "Linha Regular desconta 300 moedas")

	# Respec reembolsa 90% (taxa 10%) dos indicadores e preserva regras/linha.
	var coins_before_respec: int = GameManager.coins
	var refund: int = GameManager.respec_ranks()
	_check(refund > 0 and GameManager.coins == coins_before_respec + refund, "respec grátis devolve 100%% das moedas gastas em indicadores")
	_check(GameManager.get_indicator_rank("forca") == 0 and GameManager.get_indicator_rank("raio") == 0, "respec remove ranks dos indicadores")
	_check(GameManager.is_skill_unlocked("punho_1") and GameManager.is_skill_unlocked("linha_regular"), "respec preserva regras e linhas")
	_check(GameManager.respec_free_used == true, "primeiro respec do ciclo consome o respec grátis")
	# Segundo respec no mesmo ciclo devolve 90%; prestígio renova o grátis.
	GameManager.conductor_level = 1
	GameManager.add_coins(1000)
	_check(GameManager.purchase_skill(GameManager.skills_by_id["forca_1"]) == true, "recompra Força I para testar respec pago")
	GameManager.add_coins(1000)
	var paid_coins_before: int = GameManager.coins
	var paid_refund: int = GameManager.respec_ranks()
	_check(paid_refund == int(round(20.0 * 0.9)) and GameManager.coins == paid_coins_before + paid_refund, "respec pago devolve 90% do preço pago")

	# Upgrade infinito fora da árvore.
	GameManager.coins = 1000
	var infinite_cost: int = GameManager.get_infinite_forca_cost()
	_check(infinite_cost == 100, "custo inicial do upgrade infinito = 100")
	var power_before: float = GameManager.get_click_power()
	_check(GameManager.buy_infinite_forca() == true, "compra upgrade infinito de Força")
	_check(GameManager.infinite_forca_level == 1 and GameManager.get_infinite_forca_cost() == 125, "custo cresce x1.25 (100 -> 125)")
	_check(GameManager.get_click_power() > power_before, "upgrade infinito aumenta poder de clique")
	GameManager.reset_progress()


func _test_branch_effects() -> void:
	print("== Ramificações: Maestro, Magnata e capstones ==")
	GameManager.reset_progress()
	GameManager.conductor_level = 18
	GameManager.add_coins(100000)
	var maestro_all: bool = true
	for node_id in ["maestro_1", "maestro_2", "maestro_3", "maestro_4", "maestro_5", "maestro_6"]:
		if not GameManager.purchase_skill(GameManager.skills_by_id[node_id]):
			maestro_all = false
	_check(maestro_all, "compra os 6 nós do ramo Maestro")
	_check(GameManager.bonus_raio == 40, "Raio I/II (Maestro) somam +40 px")
	_check(is_equal_approx(GameManager.bonus_spawn, 0.15), "Cadência reduz o intervalo de spawn em 0.15 s")
	_check(is_equal_approx(GameManager.get_combo_bonus_per_stack(), 0.04) and GameManager.get_combo_max_stacks() == 50, "Combo: +4%/stack e teto 50")
	_check(GameManager.get_auto_conductor_count() == 1, "Condutor Automático dá 1 condutor")
	_check(GameManager.purchase_skill(GameManager.skills_by_id["maestro_hora_rush"]), "compra capstone Hora do Rush")
	_check(GameManager.get_skill_lock_reason(GameManager.skills_by_id["maestro_orquestra"]) == "Capstone exclusivo", "Orquestra bloqueada por Hora do Rush")

	GameManager.reset_progress()
	GameManager.conductor_level = 18
	GameManager.add_coins(100000)
	var magnata_all: bool = true
	for node_id in ["magnata_1", "magnata_2", "magnata_3", "magnata_4", "magnata_5", "magnata_6"]:
		if not GameManager.purchase_skill(GameManager.skills_by_id[node_id]):
			magnata_all = false
	_check(magnata_all, "compra os 6 nós do ramo Magnata")
	_check(is_equal_approx(GameManager.bonus_valor, 0.32) and is_equal_approx(GameManager.bonus_xp, 0.25), "Valor I/II +10%/+20% multiplicativo e XP +25%")
	_check(GameManager.get_max_contracts() == 4 and GameManager.contracts.size() == 4, "Contratos: 4 slots e liberação antecipada por magnata_3")
	var all_contracts_have_seal: bool = true
	for contract in GameManager.contracts:
		if int(contract.get("recompensa_selos", 0)) <= 0:
			all_contracts_have_seal = false
	_check(all_contracts_have_seal, "Contratos Pagam Selo atualiza contratos ativos")
	_check(GameManager.has_rule_node("magnata_5"), "Passageiro Dourado comprado")
	_check(GameManager.purchase_skill(GameManager.skills_by_id["magnata_imperio"]), "compra capstone Império")
	_check(GameManager.get_skill_lock_reason(GameManager.skills_by_id["magnata_colecionador"]) == "Capstone exclusivo", "Colecionador bloqueado por Império")

	GameManager.reset_progress()
	GameManager.conductor_level = 18
	GameManager.add_coins(100000)
	for node_id in ["maestro_1", "maestro_2", "maestro_3", "maestro_4", "maestro_5", "maestro_6"]:
		GameManager.purchase_skill(GameManager.skills_by_id[node_id])
	_check(GameManager.purchase_skill(GameManager.skills_by_id["maestro_orquestra"]), "compra capstone Orquestra")
	_check(GameManager.get_auto_conductor_count() == 3, "Orquestra concede 3 condutores automáticos")
	GameManager.reset_progress()


func _test_balance_rework() -> void:
	print("== Rebalanceamento: gates, tetos, sinks e maestria ==")
	GameManager.reset_progress()
	# Gates descompassados: rank 5 abre em níveis diferentes por categoria.
	_check((GameManager.skills_by_id["forca_5"] as SkillData).nivel_requisito == 1, "Força V livre (sem nível)")
	_check((GameManager.skills_by_id["tempo_5"] as SkillData).nivel_requisito == 1, "Tempo V livre (sem nível)")
	_check((GameManager.skills_by_id["raio_5"] as SkillData).nivel_requisito == 1, "Raio V livre (sem nível)")
	_check((GameManager.skills_by_id["valor_10"] as SkillData).nivel_requisito == 1, "Valor X livre no ciclo 1")
	_check((GameManager.skills_by_id["forca_15"] as SkillData).nivel_requisito == 29, "Maestria XV exige Nv. 29 (pós-prestígio)")
	_check((GameManager.skills_by_id["forca_15"] as SkillData).fundacao_requisito == 0, "fundação removida de todos os nós")
	# Bilhetes T4/T5 achatados.
	_check(is_equal_approx(GameManager.get_tier_avg_tickets(5), 8.0), "Tier 5 médio = 8 bilhetes")
	_check(GameManager.get_tier_avg_tickets(4) < 4.2, "Tier 4 médio ~4 bilhetes")
	# Especial sem escala de estação.
	GameManager.stations_completed = 40
	_check(GameManager.get_special_ticket_reward(4, 10.0) == 40, "dourado x10 sem escala de estação")
	_check(GameManager.get_ticket_reward(4) > 4, "recompensa comum mantém escala leve")
	GameManager.reset_progress()
	# Teto de contrato: 25% da renda média recente.
	GameManager.conductor_level = 4
	GameManager.recent_station_income = [100, 100, 100, 100, 100] as Array[int]
	GameManager.refresh_contracts_if_needed()
	var capped: bool = true
	for contract in GameManager.contracts:
		if int(contract.get("recompensa_moedas", 0)) > 25:
			capped = false
	_check(capped, "contratos limitados a 25% da renda média recente")
	# Teto offline: 30% da renda ativa/h.
	GameManager.unlocked_skills.append("maestro_5")
	GameManager.recent_station_income = [1, 1, 1, 1, 1] as Array[int]
	var offline_capped: int = GameManager.calculate_offline_tickets(3600.0)
	_check(offline_capped > 0 and offline_capped < 30, "offline limitado a 30% da renda ativa/h")
	# Reroll de carta: 50 e dobra.
	GameManager.reset_progress()
	GameManager.add_coins(1000)
	_check(GameManager.get_passive_reroll_cost() == 50 and GameManager.try_reroll_passive(), "reroll de carta custa 50")
	_check(GameManager.get_passive_reroll_cost() == 100 and GameManager.coins == 950, "reroll dobra na mesma estação")
	# Upgrade infinito em todos os indicadores.
	_check(GameManager.buy_infinite("valor") and GameManager.get_infinite_level("valor") == 1, "infinito de Valor comprável")
	_check(GameManager.ticket_value > 5.0, "infinito de Valor sobe ticket_value")
	_check(GameManager.buy_infinite("categoria_invalida") == false, "infinito recusa categoria inválida")
	# Nó de regra sink custa ponto + moedas.
	GameManager.reset_progress()
	GameManager.conductor_level = 22
	GameManager.unlocked_skills.append("punho_6")
	var furia: SkillData = GameManager.skills_by_id["punho_furia_final"] as SkillData
	_check(GameManager.can_purchase_skill(furia) == false, "nó sink exige moedas")
	var furia_cost: int = GameManager.get_skill_cost(furia)
	GameManager.add_coins(5000)
	_check(GameManager.purchase_skill(furia) and GameManager.coins == 5000 - furia_cost, "nó sink desconta custo crescente + fixo com desconto")
	_check(GameManager.get_crit_chance() > 0.14, "Fúria Final soma chance de crítico")
	# Migração sem confiscar: save antigo mantém nós/moedas e infinito de Força.
	var legacy: Dictionary = GameManager.get_save_data()
	legacy.erase("infinite_levels")
	legacy.erase("skill_paid_costs")
	legacy.erase("recent_station_income")
	legacy["infinite_forca_level"] = 3
	legacy["coins"] = 777
	SaveSystem.save_game(legacy)
	_check(GameManager.load_game() and GameManager.coins == 777, "migração mantém moedas")
	_check(GameManager.get_infinite_level("forca") == 3, "migração mantém infinito de Força antigo")
	GameManager.reset_progress()



func _test_seats_capacity() -> void:
	print("== Capacidade: assentos, vagões, cartas, XP e migração ==")
	GameManager.reset_progress()
	_check(GameManager.get_base_seat_capacity() == 30 and GameManager.get_seat_capacity() == 30, "base de 30 assentos")
	var vagao_1: SkillData = GameManager.skills_by_id["vagao_1"] as SkillData
	GameManager.add_coins(10000)
	_check(GameManager.can_purchase_skill(vagao_1) == false, "Vagão I exige Condutor Nv. 2")
	_check(GameManager.get_skill_lock_reason(vagao_1) == "Nv. 2", "Vagão I mostra gate Nv. 2")
	GameManager.conductor_level = 2
	var coins_before_wagon: int = GameManager.coins
	_check(GameManager.purchase_skill(vagao_1) == true and GameManager.coins == coins_before_wagon - 400, "Vagão I custa 400")
	_check(GameManager.get_base_seat_capacity() == 40, "Vagão I: 30 -> 40 assentos")
	_check(GameManager.can_purchase_skill(GameManager.skills_by_id["vagao_2"]) == false, "Vagão II exige Nv. 5")

	# Cartas de capacidade: stacks com teto, % e inversas.
	GameManager.reset_progress()
	for _i in 4:
		GameManager.apply_passive(GameManager.passives_by_id["capacidade_banco_extra"] as PassiveData)
	_check(GameManager.get_seat_capacity() == 45, "Banco Extra empilha até +15 (4º vira fragmento)")
	for _i in 3:
		GameManager.apply_passive(GameManager.passives_by_id["capacidade_vagao_reserva"] as PassiveData)
	_check(GameManager.get_seat_capacity() == 65, "Vagão Reserva empilha até 2x (+20)")
	GameManager.apply_passive(GameManager.passives_by_id["capacidade_trem_longo"] as PassiveData)
	GameManager.apply_passive(GameManager.passives_by_id["capacidade_trem_longo"] as PassiveData)
	_check(GameManager.get_seat_capacity() == 65 + 20 + 14, "Trem Longo +20 com retorno decrescente")
	GameManager.reset_progress()
	GameManager.apply_passive(GameManager.passives_by_id["capacidade_corredor_pe"] as PassiveData)
	_check(GameManager.get_seat_capacity() == 45, "Corredor em Pé: +50% assentos")
	_check(GameManager.get_ticket_reward(100) == 85, "Corredor em Pé: bilhetes -15%")
	GameManager.reset_progress()
	GameManager.apply_passive(GameManager.passives_by_id["capacidade_classe_executiva"] as PassiveData)
	_check(GameManager.get_seat_capacity() == 20, "Classe Executiva: -10 assentos")
	_check(GameManager.get_ticket_reward(10) == 20, "Classe Executiva: bilhetes x2")
	GameManager.reset_progress()
	GameManager.apply_passive(GameManager.passives_by_id["capacidade_trem_infinito"] as PassiveData)
	_check(GameManager.get_seat_capacity() == -1 and GameManager.has_unlimited_seats(), "Trem Infinito: sem teto")

	# Regra paga em moeda com custo crescente + desconto.
	GameManager.reset_progress()
	GameManager.add_coins(10000)
	var punho_1: SkillData = GameManager.skills_by_id["punho_1"] as SkillData
	_check(GameManager.get_skill_cost(punho_1) == 300, "1ª regra custa 300 moedas")
	_check(GameManager.purchase_skill(punho_1) == true, "compra regra em moeda")
	_check(GameManager.get_skill_cost(GameManager.skills_by_id["punho_2"]) == 405, "2ª regra custa 300 x1,35 = 405")
	GameManager.conductor_level = 11
	_check(is_equal_approx(GameManager.get_conductor_discount(), 0.10), "Condutor Nv.11 = desconto de 10%")
	_check(GameManager.get_skill_cost(GameManager.skills_by_id["forca_1"]) == 18, "desconto aplica no indicador (20 -> 18)")

	# XP de Condutor por embarque + trem lotado.
	GameManager.reset_progress()
	GameManager.line_station = 1
	GameManager.station_boarded_count = 30
	GameManager.station_train_full = true
	GameManager.end_station()
	_check(GameManager.conductor_xp == 22 + 3 + 6, "XP: base 22 + 3 (30 embarques) + 6 (lotou)")

	# Contratos de embarque cabem em ~1 estação.
	var max_board_target: int = 0
	for template in GameManager.CONTRACT_TEMPLATES:
		if str(template.get("tipo", "")) == "board_total":
			max_board_target = maxi(max_board_target, int(template.get("base", 0)))
	_check(max_board_target <= 30, "contrato board_total máximo = 30")

	# Migração v3: vagões retroativos, regra mantida, pontos viram moedas.
	GameManager.reset_progress()
	var legacy_save: Dictionary = GameManager.get_save_data()
	legacy_save["version"] = 3
	legacy_save["best_station"] = 40
	legacy_save["line_station"] = 41
	legacy_save["unlocked_skills"] = ["punho_1", "forca_1"]
	legacy_save["special_points"] = 4
	legacy_save["coins"] = 100
	SaveSystem.save_game(legacy_save)
	# save_game grava a versão atual; regrava como v3 na mão.
	var raw_file: FileAccess = FileAccess.open(SaveSystem.save_path, FileAccess.READ)
	var raw_text: String = raw_file.get_as_text()
	raw_file.close()
	var write_file: FileAccess = FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	write_file.store_string(raw_text.replace("\"version\":4", "\"version\":3").replace("\"version\": 4", "\"version\": 3"))
	write_file.close()
	GameManager.reset_progress()
	_check(GameManager.load_game() == true, "load de save v3 funciona")
	_check(GameManager.get_wagon_count() == 3, "recorde 40 concede Vagões I-III retroativos")
	_check(GameManager.get_base_seat_capacity() == 60, "capacidade migrada = 60 assentos")
	_check(GameManager.is_skill_unlocked("punho_1") and GameManager.is_skill_unlocked("forca_1"), "regra/indicador já comprados mantidos")
	_check(GameManager.coins == 100 + 4 * 150, "pontos não gastos viram 150 moedas/ponto")
	SaveSystem.delete_save()
	GameManager.reset_progress()

	# Estação real: lotar parte o trem; família (3) não embarca sem lugar.
	var main_scene: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main: Node = main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	main.start_run()
	await get_tree().process_frame
	await get_tree().create_timer(main.TRAIN_ENTER_DURATION + 0.15).timeout
	var station: Station = main.get_node("Station") as Station
	_check(station.is_active() == true, "estação ativa para teste de lotação")
	_check(is_equal_approx(station.tempo_total, 12.0 * 0.67), "duração total x0,67 na estação")
	station.clear_passengers()
	GameManager.reset_station_seats()
	GameManager.station_seats_used = 28
	var comum: PassengerData = GameManager.find_passenger_by_name("Comum")
	var familia_data: PassengerData = comum.duplicate() as PassengerData
	familia_data.assentos = 3
	var passenger_scene: PackedScene = load("res://scenes/Passenger.tscn") as PackedScene
	var familia: Passenger = passenger_scene.instantiate() as Passenger
	familia.data = familia_data
	station.get_node("Passengers").add_child(familia)
	await get_tree().process_frame
	familia.receber_dano(100000.0)
	_check(familia.hp_atual > 0.0 and GameManager.station_seats_used == 28, "família de 3 não embarca com 2 lugares")
	familia.queue_free()
	await get_tree().process_frame
	var last_one: Passenger = passenger_scene.instantiate() as Passenger
	last_one.data = comum
	last_one.passenger_boarded.connect(GameManager.add_tickets)
	last_one.passenger_boarded.connect(station._on_passenger_boarded.bind(last_one))
	last_one.boarding_finished.connect(station._on_passenger_entered_train)
	station.get_node("Passengers").add_child(last_one)
	await get_tree().process_frame
	GameManager.station_seats_used = 29
	last_one.receber_dano(100000.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(GameManager.station_train_full == true, "trem lotou ao atingir 30/30")
	_check(station.is_closing() or not station.is_active(), "trem parte ao lotar (fechamento)")
	var hud: HUD = main.get_node("HUD") as HUD
	hud.update_seats(30, 30)
	_check((hud.get_node("Root/TopBar/Margin/Row/SeatsLabel") as Label).text == "🚂 30/30", "HUD mostra assentos n/30")
	main.queue_free()
	await get_tree().process_frame
	GameManager.reset_progress()
	SaveSystem.delete_save()

func _test_save_atomic_backup_and_migration() -> void:
	print("== Save atômico, backup e migração ==")
	SaveSystem.delete_save()
	_check(SaveSystem.save_game({"marker": 1}) == true, "primeiro save atômico funciona")
	_check(SaveSystem.has_save() and not FileAccess.file_exists(SaveSystem.get_temp_path()), "save primário existe e .tmp foi removido")
	_check(SaveSystem.save_game({"marker": 2}) == true and SaveSystem.has_backup(), "segundo save cria .bak")
	_check(int(SaveSystem.load_game().get("marker", -1)) == 2, "load lê o save primário atual")
	var corrupt_file: FileAccess = FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	corrupt_file.store_string("{corrompido")
	corrupt_file.close()
	_check(int(SaveSystem.load_game().get("marker", -1)) == 1, "load usa backup quando o primário está corrompido")

	SaveSystem.delete_save()
	SaveSystem.save_game({
		"coins": 123,
		"tickets": 0,
		"xp": 0,
		"level": 1,
		"unlocked_skills": ["raio_1", "xp_1"],
		"stations_completed": 25,
	})
	GameManager.reset_progress()
	_check(GameManager.load_game() == true, "load de save legado funciona")
	_check(SaveSystem.has_backup(), "migração cria backup .bak antes de migrar")
	_check(GameManager.coins == 123 + 20, "migração reembolsa 100% do gasto com XP")
	_check(GameManager.is_skill_unlocked("raio_1"), "migração mapeia skill antiga para indicador")
	_check(GameManager.unlocked_tiers == [1, 2, 3], "migração desbloqueia tiers retroativos (recorde 25 -> T2/T3)")
	_check(GameManager.bosses_defeated.has(10) and GameManager.bosses_defeated.has(20), "migração marca bosses dos tiers retroativos")
	_check(GameManager.is_skill_unlocked("linha_regular") and GameManager.is_skill_unlocked("linha_premium"), "migração concede nós de linha dos tiers retroativos")
	_check(GameManager.line_station == 26 and GameManager.best_station == 25, "migração estima linha/recorde")
	_check(GameManager.conductor_level >= 2, "migração estima nível do Condutor")
	var migrated_weights: Array[float] = GameManager.get_tier_spawn_weights()
	_check(is_equal_approx(migrated_weights[0], 0.30) and is_equal_approx(migrated_weights[2], 0.30), "migração começa no steady-state do maior tier")
	SaveSystem.delete_save()
	GameManager.reset_progress()


func _test_tiers_and_ramp() -> void:
	print("== Tiers, mix e rampa ==")
	GameManager.reset_progress()
	var weights: Array[float] = GameManager.get_tier_spawn_weights()
	var sum: float = 0.0
	for w in weights:
		sum += w
	_check(absf(sum - 1.0) < 0.0001 and is_equal_approx(weights[0], 1.0), "save novo começa só no Tier 1")
	GameManager.unlocked_tiers = [1, 2]
	GameManager.stations_completed = 10
	GameManager.tier_unlock_stations[2] = 10
	weights = GameManager.get_tier_spawn_weights()
	_check(is_equal_approx(weights[1], 0.08) and is_equal_approx(weights[0], 0.92), "rampa 0 estações: T2=8%, T1=92%")
	_check(weights[2] == 0.0 and weights[4] == 0.0, "tiers travados têm peso zero")
	GameManager.stations_completed = 12
	weights = GameManager.get_tier_spawn_weights()
	_check(absf(weights[1] - (0.08 + (0.45 - 0.08) * 2.0 / 8.0)) < 0.0001, "rampa 2 estações: T2=17.25%")
	GameManager.stations_completed = 18
	weights = GameManager.get_tier_spawn_weights()
	_check(is_equal_approx(weights[1], 0.45) and is_equal_approx(weights[0], 0.55), "rampa 8 estações: T2=45%")
	var expected_mixes: Array = [
		[1.0, 0.0, 0.0, 0.0, 0.0],
		[0.55, 0.45, 0.0, 0.0, 0.0],
		[0.30, 0.40, 0.30, 0.0, 0.0],
		[0.15, 0.25, 0.35, 0.25, 0.0],
		[0.05, 0.15, 0.30, 0.32, 0.18],
	]
	var previous_t1: float = 1.1
	for stage in range(1, 6):
		GameManager.unlocked_tiers = []
		for t in range(1, stage + 1):
			GameManager.unlocked_tiers.append(t)
		GameManager.tier_unlock_stations = [0, -8, -8, -8, -8, -8]
		GameManager.stations_completed = 0
		weights = GameManager.get_tier_spawn_weights()
		var stage_sum: float = 0.0
		for w in weights:
			stage_sum += w
		_check(absf(stage_sum - 1.0) < 0.0001, "estágio %d soma 100%%" % stage)
		var row: Array = expected_mixes[stage - 1]
		var row_ok: bool = true
		for i in range(5):
			if absf(weights[i] - float(row[i])) > 0.0001:
				row_ok = false
		_check(row_ok, "estágio %d usa mix-alvo" % stage)
		_check(weights[0] <= previous_t1 + 0.0001, "T1 cai monotonicamente no estágio %d" % stage)
		previous_t1 = weights[0]
	GameManager.reset_progress()


func _test_line_and_boss_rules() -> void:
	print("== Linha, boss e recorde ==")
	GameManager.reset_progress()
	GameManager.line_station = 9
	GameManager.end_station()
	_check(GameManager.line_station == 10 and GameManager.is_boss_station(), "estação 10 é boss")
	GameManager.line_station = 10
	GameManager.stations_completed = 9
	GameManager.best_station = 9
	GameManager.end_station(false)
	_check(GameManager.line_station == 5, "derrota no boss volta 5 estações")
	_check(GameManager.best_station == 10, "recorde permanece após derrota")
	_check(GameManager.bosses_defeated.is_empty() and not GameManager.unlocked_tiers.has(2), "derrota não registra boss nem desbloqueia tier")
	GameManager.reset_progress()
	GameManager.line_station = 10
	GameManager.stations_completed = 9
	GameManager.best_station = 9
	GameManager.end_station(true)
	_check(GameManager.bosses_defeated.has(10), "vitória no boss registra boss da estação 10")
	_check(GameManager.line_station == 11, "vitória no boss avança a linha")
	_check(not GameManager.unlocked_tiers.has(2), "tier só é liberado comprando o nó de linha")
	GameManager.reset_progress()


func _test_rule_cards_and_splash() -> void:
	print("== Cartas de regra, combo e overkill splash ==")
	GameManager.reset_progress()
	var options: Array[PassiveData] = GameManager.roll_passive_options(3)
	_check(options.size() == 3, "level up sorteia 3 opções")
	var percent_count: int = 0
	var ids: Dictionary = {}
	for option in options:
		ids[option.id] = true
		if option.tipo == "percentual":
			percent_count += 1
	_check(ids.size() == 3, "opções são distintas")
	var percent_categories: Dictionary = {}
	var repeated_category: bool = false
	for option in options:
		if option.tipo == "percentual":
			if percent_categories.has(option.categoria):
				repeated_category = true
			percent_categories[option.categoria] = true
	_check(not repeated_category, "categoria percentual não repete na oferta")

	var domino: PassiveData = GameManager.passives_by_id["regra_domino"] as PassiveData
	GameManager.apply_passive(domino)
	_check(GameManager.has_rule_card("regra_domino") and GameManager.get_total_active_passives() == 1, "carta de regra aplicada")
	GameManager.apply_passive(domino)
	_check(GameManager.get_total_active_passives() == 1, "carta de regra não empilha")
	var options2: Array[PassiveData] = GameManager.roll_passive_options(3)
	var removed_ok: bool = true
	for option in options2:
		if option.id == "regra_domino":
			removed_ok = false
	_check(removed_ok, "carta de regra já ativa sai do pool")

	GameManager.apply_passive(GameManager.passives_by_id["regra_trem_expresso"] as PassiveData)
	_check(GameManager.get_ticket_reward(10) == 20, "Trem Expresso dobra bilhetes (10 -> 20)")
	GameManager.apply_passive(GameManager.passives_by_id["regra_plataforma_lotada"] as PassiveData)
	_check(is_equal_approx(GameManager.get_hp_multiplier(), 1.30), "Plataforma Lotada: HP +30%")
	GameManager.apply_passive(GameManager.passives_by_id["regra_mao_pesada"] as PassiveData)
	_check(is_equal_approx(GameManager.get_knockback_multiplier(), 3.0), "Mão Pesada: knockback x3")
	_check(is_equal_approx(GameManager.get_overkill_splash_ratio(), 1.0), "Mão Pesada: overkill splash 100%")
	GameManager.apply_passive(GameManager.passives_by_id["regra_bilhete_premiado"] as PassiveData)
	GameManager.start_run_state()
	GameManager.apply_passive(GameManager.passives_by_id["regra_bilhete_premiado"] as PassiveData)
	GameManager.add_tickets(20)
	_check(GameManager.level >= 3, "Bilhete Premiado concede +1 nível a cada 20 bilhetes")

	# Splash real em uma estação: dano excedente respinga nos vizinhos dentro do raio.
	GameManager.reset_progress()
	SaveSystem.delete_save()
	var main_scene: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main: Node = main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	main.start_run()
	await get_tree().process_frame
	var station: Station = main.get_node("Station") as Station
	_check(station.is_active() == false, "cliques/timer travados enquanto o trem chega")
	await get_tree().create_timer(main.TRAIN_ENTER_DURATION + 0.15).timeout
	_check(station.is_active() == true, "estação libera quando o trem para")
	station.clear_passengers()
	var balance_ref: BalanceData = GameManager.balance
	var old_crit: float = balance_ref.chance_critico
	balance_ref.chance_critico = 0.0
	var passenger_scene: PackedScene = load("res://scenes/Passenger.tscn") as PackedScene
	var comum: PassengerData = GameManager.find_passenger_by_name("Comum")
	var p1: Passenger = passenger_scene.instantiate() as Passenger
	var p2: Passenger = passenger_scene.instantiate() as Passenger
	p1.data = comum
	p2.data = comum
	station.get_node("Passengers").add_child(p1)
	station.get_node("Passengers").add_child(p2)
	p1.position = Vector2(0.0, 0.0)
	p2.position = Vector2(40.0, 0.0)
	await get_tree().process_frame
	p1.hp_atual = 5.0
	p2.hp_atual = p2.hp_max
	var dmg: float = GameManager.get_click_damage()
	station.process_click_at(p1.global_position)
	_check(is_equal_approx(p2.hp_atual, p2.hp_max - dmg - (dmg - 5.0) * 0.5), "overkill splash 50%% atinge vizinho sem recursão")
	balance_ref.chance_critico = old_crit
	main.queue_free()
	await get_tree().process_frame


func _test_card_rarities() -> void:
	print("== Cartas com raridade, pity, álbum e fragmentos ==")
	GameManager.reset_progress()
	GameManager.conductor_level = 15
	GameManager.seed_passive_rng(42)
	var counts: Dictionary = {}
	var total_slots: int = 0
	for _i in range(400):
		GameManager.card_choices_this_station = 0
		GameManager.mythic_offered_this_station = false
		GameManager.mythic_cooldown_stations = 0
		for option in GameManager.roll_passive_options(3):
			counts[option.raridade] = int(counts.get(option.raridade, 0)) + 1
			total_slots += 1
	_check(total_slots == 1200, "distribuição: 1200 slots sorteados com seed")
	var normal_share: float = float(counts.get("normal", 0)) / float(total_slots)
	var rare_share: float = float(counts.get("rara", 0)) / float(total_slots)
	var epic_share: float = float(counts.get("epica", 0)) / float(total_slots)
	var legendary_share: float = float(counts.get("lendaria", 0)) / float(total_slots)
	var mythic_share: float = float(counts.get("mitica", 0)) / float(total_slots)
	_check(normal_share > 0.55 and normal_share < 0.72, "Normal ~62%% dos slots (%.1f%%)" % (normal_share * 100.0))
	_check(rare_share > 0.17 and rare_share < 0.32, "Rara ~24%% dos slots (%.1f%%)" % (rare_share * 100.0))
	_check(epic_share > 0.05 and epic_share < 0.14, "Épica ~9%% dos slots (%.1f%%)" % (epic_share * 100.0))
	_check(legendary_share > 0.015 and legendary_share < 0.07, "Lendária ~3,5%% dos slots (%.1f%%)" % (legendary_share * 100.0))
	_check(mythic_share < 0.02, "Mítica extremamente rara (<2%%, %.2f%%)" % (mythic_share * 100.0))

	# Pity: épica garantida, lendária garantida, hard pity da mítica.
	GameManager.reset_progress()
	GameManager.card_pity_epic = 29
	var pity_epic: Array[PassiveData] = GameManager.roll_passive_options(3)
	_check(pity_epic[0].raridade == "epica" or pity_epic[0].raridade == "lendaria" or pity_epic[0].raridade == "mitica", "pity garante épica+ no slot 30")
	_check(GameManager.card_pity_epic <= 2, "pity épica zera ao ofertar épica+")
	GameManager.card_pity_legendary = 119
	var pity_legendary: Array[PassiveData] = GameManager.roll_passive_options(3)
	_check(pity_legendary[0].raridade == "lendaria" or pity_legendary[0].raridade == "mitica", "pity garante lendária+ no slot 120")
	GameManager.reset_progress()
	GameManager.conductor_level = 15
	GameManager.card_pity_mythic = 800
	var pity_mythic: Array[PassiveData] = GameManager.roll_passive_options(3)
	var mythic_count: int = 0
	for option in pity_mythic:
		if option.raridade == "mitica":
			mythic_count += 1
	_check(mythic_count == 1, "hard pity traz exatamente 1 Mítica")

	# Travas da Mítica: gate de nível, cooldown e teto por estação.
	GameManager.reset_progress()
	GameManager.conductor_level = 5
	GameManager.card_pity_mythic = 800
	var gated: Array[PassiveData] = GameManager.roll_passive_options(3)
	var gated_mythic: int = 0
	for option in gated:
		if option.raridade == "mitica":
			gated_mythic += 1
	_check(gated_mythic == 0, "Mítica não rola antes do Condutor Nv. 10")
	GameManager.conductor_level = 15
	GameManager.mythic_cooldown_stations = 3
	var cooling: Array[PassiveData] = GameManager.roll_passive_options(3)
	var cooling_mythic: int = 0
	for option in cooling:
		if option.raridade == "mitica":
			cooling_mythic += 1
	_check(cooling_mythic == 0, "Mítica não rola em cooldown")

	# Stack épico com retorno decrescente.
	GameManager.reset_progress()
	var colosso: PassiveData = GameManager.passives_by_id["forca_colosso"] as PassiveData
	for _i in range(4):
		GameManager.apply_passive(colosso)
	_check(is_equal_approx(GameManager.get_passive_bonus("forca"), 0.60 * (1.0 + 0.7 + 0.5 + 0.3)), "Épica empilha 100/70/50/30%")
	_check(is_equal_approx(GameManager.get_next_stack_effect(colosso), 0.60 * 0.3), "próximo stack épico = 30% do efeito")

	# Álbum, fragmentos e títulos.
	GameManager.reset_progress()
	_check(GameManager.get_card_album_progress("mitica")[1] == 5, "álbum agrupa por raridade (5 Míticas)")
	GameManager.roll_passive_options(3)
	_check(GameManager.card_album_seen.size() == 3, "cartas vistas entram no álbum como silhueta")
	var chosen_card: PassiveData = GameManager.passives_by_id["regra_domino"] as PassiveData
	GameManager.apply_passive(chosen_card)
	_check(GameManager.card_album_chosen.has("regra_domino"), "carta escolhida desbloqueia no álbum")
	var fragments_before: int = GameManager.card_fragments
	GameManager.apply_passive(chosen_card)
	_check(GameManager.card_fragments == fragments_before + 10, "duplicata forçada vira Fragmentos")
	GameManager.card_fragments = 100
	_check(GameManager.redeem_card_fragments("rara"), "100 fragmentos = carta Rara garantida")
	var forced: Array[PassiveData] = GameManager.roll_passive_options(3)
	_check(forced[0].raridade == "rara", "bônus de fragmentos força Rara no 1º slot")
	GameManager.card_fragments = 100
	_check(GameManager.redeem_card_fragments("reroll") and GameManager.get_passive_reroll_cost() == 0, "100 fragmentos = reroll grátis")
	_check(GameManager.try_reroll_passive() and GameManager.card_fragment_bonus.is_empty(), "reroll grátis consome o bônus")
	for passive in GameManager.passive_catalog:
		if passive.raridade == "mitica":
			GameManager.card_album_chosen[passive.id] = true
	_check(GameManager.get_card_album_title() == "Maquinista Mítico", "5 Míticas escolhidas = título Maquinista Mítico")

	# Reroll com carta travada custa +50% e mantém a carta.
	GameManager.reset_progress()
	GameManager.add_coins(1000)
	_check(GameManager.get_passive_reroll_cost(true) == 75, "travar carta: reroll 50 -> 75")
	var locked_card: PassiveData = GameManager.passives_by_id["forca_furia"] as PassiveData
	var rerolled: Array[PassiveData] = GameManager.roll_passive_options(3, locked_card)
	_check(rerolled.size() == 3 and rerolled[0] == locked_card, "carta travada volta na oferta do reroll")

	# Efeitos das cartas novas (lendárias/míticas).
	GameManager.reset_progress()
	GameManager.apply_passive(GameManager.passives_by_id["regra_pacto_maquinista"] as PassiveData)
	_check(GameManager.get_ticket_reward(10) == 20, "Pacto do Maquinista dobra bilhetes")
	_check(GameManager.mythic_cooldown_stations == 5, "pegar Mítica inicia cooldown de 5 estações")
	GameManager.reset_progress()
	GameManager.apply_passive(GameManager.passives_by_id["regra_relogio_quebrado"] as PassiveData)
	_check(GameManager.get_ticket_reward(10) == 7, "Relógio Quebrado: bilhetes -30%")
	GameManager.reset_progress()
	GameManager.apply_passive(GameManager.passives_by_id["regra_estacao_lendaria"] as PassiveData)
	_check(is_equal_approx(GameManager.get_hp_multiplier(), 2.0), "Estação Lendária: HP x2")
	GameManager.reset_progress()
	GameManager.apply_passive(GameManager.passives_by_id["regra_trem_tempo"] as PassiveData)
	var snapshot: Dictionary = GameManager.capture_time_train_snapshot()
	_check(not snapshot.is_empty(), "Trem do Tempo captura snapshot das cartas")
	GameManager.end_station()
	_check(GameManager.begin_time_train_repeat(snapshot), "Trem do Tempo repete a estação")
	_check(GameManager.has_rule_card("regra_trem_tempo") and GameManager.get_ticket_reward(10) == 5, "repetição mantém cartas com bilhetes x0,5")
	_check(GameManager.capture_time_train_snapshot().is_empty(), "Trem do Tempo só 1x por sequência")
	GameManager.reset_progress()
	GameManager.add_tickets(3)
	_check(GameManager.spend_tickets(1) and GameManager.tickets == 2, "Coração da Linha: clique custa 1 bilhete")

	# Save: pity/álbum/fragmentos persistem; save antigo migra zerado.
	GameManager.reset_progress()
	GameManager.card_pity_epic = 7
	GameManager.card_fragments = 42
	GameManager.card_album_chosen["regra_domino"] = true
	GameManager.save_game()
	GameManager.reset_progress()
	_check(GameManager.load_game(), "load do save com cartas")
	_check(GameManager.card_pity_epic == 7 and GameManager.card_fragments == 42, "pity e fragmentos persistem no save")
	_check(GameManager.card_album_chosen.has("regra_domino"), "álbum de cartas persiste no save")
	GameManager.reset_progress()
	SaveSystem.delete_save()


func _test_contracts_prestige_album_offline() -> void:
	print("== Contratos, prestígio, meta, álbum, shiny e offline ==")
	GameManager.reset_progress()
	_check(GameManager.can_use_contracts() == false, "contratos bloqueados antes do Nv. 4")
	GameManager.conductor_level = 4
	GameManager.refresh_contracts_if_needed()
	_check(GameManager.contracts.size() == 3, "3 contratos ativos no Nv. 4")
	var has_daily: bool = false
	var locked_tier_requested: bool = false
	for contract in GameManager.contracts:
		if bool(contract.get("diario", false)):
			has_daily = true
		if str(contract.get("tipo", "")) == "board_tier" and not GameManager.is_tier_unlocked(int(contract.get("tier", 0))):
			locked_tier_requested = true
	_check(has_daily, "um contrato diário ativo")
	_check(locked_tier_requested == false, "contratos nunca pedem tier travado")
	_check(GameManager.reroll_daily_contract() == true and GameManager.reroll_daily_contract() == false, "reroll diário permitido 1x")
	var reward_contract: Dictionary = {"id": "teste", "tipo": "tickets", "alvo": 10, "progresso": 0, "descricao": "Ganhe 10 bilhetes", "recompensa_moedas": 100, "recompensa_selos": 1, "recompensa_xp": 50, "diario": false, "tier": 0}
	GameManager.contracts[0] = reward_contract
	var coins_before: int = GameManager.coins
	var seals_before: int = GameManager.seals
	GameManager.notify_contract_event("tickets", 10)
	_check(GameManager.coins == coins_before + 100 and GameManager.seals == seals_before + 1, "contrato concluído paga moedas e Selos")
	_check(GameManager.conductor_xp == 50, "contrato concluído paga XP ao Condutor")
	_check(GameManager.contracts.size() == 3, "contrato concluído é substituído (3 ativos)")
	var contracts_have_xp: bool = true
	for contract in GameManager.contracts:
		if int(contract.get("recompensa_xp", 0)) <= 0:
			contracts_have_xp = false
	_check(contracts_have_xp, "contratos gerados carregam recompensa_xp")

	# Álbum e milestones (desbloqueiam no Condutor Nv. 8).
	GameManager.reset_progress()
	var comum_data: PassengerData = GameManager.find_passenger_by_name("Comum")
	_check(GameManager.can_use_album() == false, "álbum/shinny bloqueados antes do Nv. 8")
	_check(is_equal_approx(GameManager.get_shiny_chance(), 0.0), "shiny chance zero antes do Nv. 8")
	GameManager.conductor_level = 8
	_check(GameManager.can_use_album() == true, "álbum/shinny liberados no Nv. 8")
	_check(GameManager.get_shiny_chance() > 0.0, "shiny ativo após Nv. 8")
	for _i in 100:
		GameManager.record_boarding(comum_data)
	_check(int(GameManager.album_counts.get("Comum", 0)) == 100, "álbum conta embarques por tipo")
	_check(GameManager.get_album_milestones_achieved() == 1, "marco de 100 embarques alcançado")
	_check(is_equal_approx(GameManager.get_album_income_multiplier(), 1.01), "marco dá +1% renda permanente")
	for passenger in GameManager.passenger_catalog:
		if int(GameManager.album_counts.get(passenger.nome, 0)) <= 0:
			GameManager.album_counts[passenger.nome] = 1
	GameManager.unlocked_skills.append("magnata_colecionador")
	_check(GameManager.is_album_complete() == true, "álbum completo com 25 tipos")
	_check(is_equal_approx(GameManager.get_album_income_multiplier(), (1.0 + 0.01) * 1.5), "Colecionador dobra? +50% renda com álbum completo")

	# Shiny forçado.
	GameManager.reset_progress()
	GameManager.conductor_level = 8
	var old_shiny: float = GameManager.balance.shiny_chance
	GameManager.balance.shiny_chance = 1.0
	var passenger_scene: PackedScene = load("res://scenes/Passenger.tscn") as PackedScene
	var shiny_passenger: Passenger = passenger_scene.instantiate() as Passenger
	shiny_passenger.data = comum_data
	add_child(shiny_passenger)
	await get_tree().process_frame
	_check(shiny_passenger.is_shiny == true, "shiny pode ser forçado pela chance (seed)")
	_check(shiny_passenger.bilhetes_recompensa == GameManager.get_special_ticket_reward(comum_data.bilhetes, GameManager.balance.shiny_ticket_multiplier), "shiny paga x5 sem escala de estação")
	shiny_passenger.queue_free()
	GameManager.balance.shiny_chance = old_shiny
	await get_tree().process_frame

	# Offline via condutores do Maestro.
	GameManager.reset_progress()
	_check(GameManager.calculate_offline_tickets(3600.0) == 0, "sem condutor não gera offline")
	GameManager.unlocked_skills.append("maestro_5")
	_check(GameManager.get_auto_conductor_count() == 1, "Condutor Automático dá 1 condutor")
	_check(GameManager.calculate_offline_tickets(0.0) == 0 and GameManager.calculate_offline_tickets(-3600.0) == 0, "offline 0h/relógio pra trás = 0")
	_check(GameManager.calculate_offline_tickets(3600.0) == 30, "offline 1h = 30 bilhetes (25% de 120/h)")
	_check(GameManager.calculate_offline_tickets(8 * 3600.0) == 240, "offline 8h = 240 bilhetes")
	_check(GameManager.calculate_offline_tickets(24 * 3600.0) == 240, "offline 24h trava no teto de 8h")
	GameManager.pending_offline_tickets = 60
	var offline_coins_before: int = GameManager.coins
	var collected: int = GameManager.collect_offline()
	_check(collected == 60 and GameManager.coins == offline_coins_before + roundi(60.0 * GameManager.ticket_value), "coleta offline converte bilhetes em moedas")
	_check(GameManager.pending_offline_tickets == 0, "coleta offline zera pendência")

	# Carrega save com last_seen antigo e condutor -> gera offline.
	var saved: Dictionary = GameManager.get_save_data()
	saved["last_seen_at"] = Time.get_unix_time_from_system() - 3600.0
	SaveSystem.save_game(saved)
	GameManager.reset_progress()
	GameManager.load_game()
	_check(GameManager.pending_offline_tickets >= 30, "load calcula bilhetes offline do tempo decorrido")

	# Prestígio e meta-árvore.
	GameManager.reset_progress()
	GameManager.conductor_level = 20
	GameManager.best_station = 50
	GameManager.coins = 500
	GameManager.unlocked_tiers = [1, 2, 3]
	GameManager.unlocked_skills = ["forca_1", "forca_2", "punho_1", "linha_regular", "linha_premium"]
	GameManager.special_points = 0
	_check(GameManager.can_prestige() == true, "prestígio liberado com estação 50 / Nv. 20")
	var reward: int = GameManager.get_prestige_reward()
	_check(GameManager.prestige() == true, "prestígio executado")
	_check(GameManager.seals == reward and GameManager.prestige_count == 1, "prestígio concede Selos e incrementa ciclo")
	_check(GameManager.coins == 0 and GameManager.line_station == 1 and GameManager.best_station == 1, "prestígio reseta moedas/linha")
	_check(GameManager.conductor_level == 20 and GameManager.get_conductor_level_cap() == 25, "Condutor não reseta e teto sobe +5")
	_check(GameManager.unlocked_tiers.has(2) and GameManager.is_skill_unlocked("linha_regular"), "desbloqueios de tier são permanentes")
	_check(GameManager.is_skill_unlocked("forca_1") == false and GameManager.is_skill_unlocked("punho_1") == false, "prestígio limpa indicadores e regras")
	_check(GameManager.special_points == 0 and GameManager.get_wagon_count() == 0, "prestígio: sem pontos e vagões resetam")
	_check(GameManager.respec_free_used == false, "prestígio renova o respec grátis")
	var post_weights: Array[float] = GameManager.get_tier_spawn_weights()
	_check(is_equal_approx(post_weights[0], 1.0), "mix volta ao estágio 1 após prestígio")
	GameManager.stations_completed = 5
	post_weights = GameManager.get_tier_spawn_weights()
	_check(post_weights[1] > 0.0 and post_weights[1] < 0.45, "mix re-rampa 2x mais rápido após prestígio")
	var seals_before_meta: int = GameManager.seals
	_check(GameManager.buy_meta_upgrade("renda") == true, "compra meta upgrade de renda")
	_check(GameManager.seals == seals_before_meta - 1 and GameManager.get_meta_level("renda") == 1, "meta upgrade consome Selos")
	_check(is_equal_approx(GameManager.get_meta_income_multiplier(), 1.05), "renda meta +5%")
	_check(GameManager.buy_meta_upgrade("pontos") == true and GameManager.get_conductor_discount() > 0.19, "meta pontos vira desconto extra")
	_check(GameManager.buy_meta_upgrade("offline") == true, "meta offline comprado")
	GameManager.best_station = 50
	_check(GameManager.prestige() == true and GameManager.get_meta_level("pontos") == 1, "meta desconto permanece após novo prestígio")
	GameManager.reset_progress()


func _test_main_scene_integration() -> void:
	print("== Integração Menu/Main/Station/HUD/SkillTree ==")
	GameManager.reset_progress()
	SaveSystem.delete_save()
	var main_scene: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main: Node = main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	var station: Station = main.get_node("Station") as Station
	var hud: HUD = main.get_node("HUD") as HUD
	var skill_tree: SkillTree = main.get_node("SkillTreeLayer/SkillTree") as SkillTree
	var train: Train = main.get_node("Train") as Train
	var main_menu: MainMenu = main.get_node("MainMenu") as MainMenu
	var passive_choice: PassiveChoice = main.get_node("PassiveChoice") as PassiveChoice
	var station_summary: StationSummary = main.get_node("StationSummary") as StationSummary
	var tier_unlock: TierUnlock = main.get_node("TierUnlock") as TierUnlock
	var offline_collection: OfflineCollection = main.get_node("OfflineCollection") as OfflineCollection
	_check(station != null and hud != null and skill_tree != null and train != null and main_menu != null and passive_choice != null and station_summary != null and tier_unlock != null and offline_collection != null, "Main instancia todos os nós")
	var station_background: StationBackground = main.get_node_or_null("StationBackground") as StationBackground
	_check(station_background != null and station_background.layer < 0, "fundo da estação fica atrás do trem e dos passageiros")
	_check(station_background != null and station_background.get_current_texture() == CityBackgrounds.get_texture(1), "estação 1 usa o fundo da cidade 1")
	_check((station.get_node("Platform") as Polygon2D).color.a < 0.85, "plataforma translúcida deixa a cidade aparecer")
	_check(main_menu.visible == true and station.visible == false and hud.visible == false and train.visible == false, "menu principal aparece primeiro")
	_check(skill_tree.visible == false, "SkillTree começa oculta")
	_check(station.get_active_passenger_count() == 0, "nenhum passageiro antes de iniciar")
	var menu_coins_label: Label = main_menu.get_node("Root/Center/Panel/Margin/VBox/Stats/CoinsLabel") as Label
	var menu_level_label: Label = main_menu.get_node("Root/Center/Panel/Margin/VBox/Stats/LevelLabel") as Label
	var menu_stations_label: Label = main_menu.get_node("Root/Center/Panel/Margin/VBox/Stats/StationsLabel") as Label
	_check(menu_coins_label.text.begins_with("Moedas:"), "menu exibe Moedas")
	_check(menu_level_label.text.begins_with("Condutor:"), "menu exibe Condutor")
	_check(menu_stations_label.text.begins_with("Estações:"), "menu exibe Estações/Selos")
	_check((main_menu.get_node("Root/Center/Panel/Margin/VBox/ContractsLabel") as Label).text.contains("Nv. 4"), "menu mostra contratos bloqueados no Nv. 1")
	var menu_album_button: Button = main_menu.get_node("Root/Center/Panel/Margin/VBox/ExtraButtons/AlbumButton") as Button
	_check(menu_album_button.disabled == true and menu_album_button.text.contains("Nv. 8"), "menu mostra álbum bloqueado até o Nv. 8")

	GameManager.add_coins(200)
	GameManager.conductor_level = 3
	var menu_skills_button: Button = main_menu.get_node("Root/Center/Panel/Margin/VBox/SkillsButton") as Button
	menu_skills_button.pressed.emit()
	await get_tree().process_frame
	_check(skill_tree.visible == true and get_tree().paused == true, "Habilidades abre a árvore e pausa")
	_check(skill_tree._nodes_by_id.size() == 119, "SkillTree monta os 119 nós")
	var node_raio_1: SkillNode = skill_tree._nodes_by_id["raio_1"] as SkillNode
	var node_raio_2: SkillNode = skill_tree._nodes_by_id["raio_2"] as SkillNode
	var node_forca_1: SkillNode = skill_tree._nodes_by_id["forca_1"] as SkillNode
	_check(node_forca_1.tooltip_text.contains("cliques") and node_forca_1.tooltip_text.contains("Payback"), "tooltip de Força mostra breakpoint e payback")
	var node_linha_regular: SkillNode = skill_tree._nodes_by_id["linha_regular"] as SkillNode
	_check(node_linha_regular.tooltip_text.contains("bilhetes/passageiro") and node_linha_regular.tooltip_text.contains("???"), "tooltip de linha mostra ganho e silhuetas dos novos passageiros")
	_check(skill_tree._line_silhouette_labels.has("linha_regular"), "linha de passageiros tem silhuetas visíveis na árvore")
	var first_tree_header: HBoxContainer = skill_tree._content.get_child(0) as HBoxContainer
	var first_tree_title: Label = first_tree_header.get_child(1) as Label if first_tree_header != null and first_tree_header.get_child_count() > 1 else null
	_check(first_tree_title != null and first_tree_title.text.contains("PASSAGEIROS"), "seção Passageiros aparece no topo da árvore")
	_check(node_raio_1.disabled == false, "raio_1 comprável com moedas")
	_check(node_raio_2.disabled == true and node_raio_2._cost_label.text.begins_with("Requer"), "raio_2 mostra pré-requisito linear")
	node_raio_1.pressed.emit()
	await get_tree().process_frame
	_check(GameManager.is_skill_unlocked("raio_1") and GameManager.coins == 175 and GameManager.bonus_raio == 15, "clique compra raio_1 por 25 moedas")
	_check(node_raio_1.disabled == true and node_raio_1._cost_label.text == "Desbloqueado" and (node_raio_1.get_theme_stylebox("disabled") as StyleBoxFlat).border_color.is_equal_approx(UiTheme.SIGNAL), "nó comprado fica desbloqueado (verde-sinal)")
	var tree_foundation_label: Label = skill_tree.get_node("Window/Margin/VBox/Footer/FoundationLabel") as Label
	_check(tree_foundation_label.text.contains("Assentos base: 30"), "barra de assentos atualiza")
	skill_tree.close()
	await get_tree().process_frame
	_check(skill_tree.visible == false and get_tree().paused == false, "SkillTree.close retoma o menu")
	_check(GameManager.purchase_skill(GameManager.skills_by_id["forca_1"]) == true, "compra forca_1")
	_check(GameManager.purchase_skill(GameManager.skills_by_id["fluxo_1"]) == true, "compra fluxo_1")
	_check(is_equal_approx(GameManager.multiplicador_forca, 1.25) and is_equal_approx(GameManager.bonus_spawn, 0.1) and GameManager.bonus_inicio == 1, "forca_1/fluxo_1 aplicam bônus")
	_check(station.get_play_area() == Rect2(64.0, 320.0, 1152.0, 336.0), "área jogável = largura total abaixo do trem")
	_check(is_equal_approx(station.get_effective_hit_radius(), 70.0), "raio de acerto = 55 + 15 do raio_1")
	_check(station.get_effective_initial_passengers() == 5, "passageiros iniciais = 4 base + 1 do Fluxo I")

	var menu_start_button: Button = main_menu.get_node("Root/Center/Panel/Margin/VBox/StartButton") as Button
	GameManager.add_coins(7)
	menu_start_button.pressed.emit()
	await get_tree().process_frame
	_check(main_menu.visible == false and station.visible == true and hud.visible == true, "Iniciar Jogo abre estação/HUD")
	_check((station.get_node("StationLabel") as Label).text.contains("ESTAÇÃO 1") and (station.get_node("StationLabel") as Label).text.contains(CityBackgrounds.get_city_name(1).to_upper()), "rótulo da estação mostra número e cidade")
	_check(train.visible == true and train.z_index == 100, "trem aparece acima de tudo chegando")
	_check(train.position.x < main.TRAIN_TOP_POSITION.x, "trem chega pela esquerda")
	_check(station.get_active_passenger_count() == 5, "passageiros esperam na plataforma (5)")
	_check(station.is_active() == false, "timer/cliques só liberam com o trem parado")
	_check(is_equal_approx(station.tempo_total, 12.0 * 0.67), "duração base = 12s x0,67")
	_check(skill_tree.visible == false, "SkillTree não abre durante a partida")
	await get_tree().create_timer(main.TRAIN_ENTER_DURATION + 0.15).timeout
	_check(train.position.is_equal_approx(main.TRAIN_TOP_POSITION), "trem para na estação")
	_check(station.is_active() == true, "estação ativa após a chegada do trem")
	(station.get_node("SpawnTimer") as Timer).stop()

	var coins_label: Label = hud.get_node("Root/TopBar/Margin/Row/CoinsLabel") as Label
	var tickets_label: Label = hud.get_node("Root/TopBar/Margin/Row/TicketsLabel") as Label
	var xp_label: Label = hud.get_node("Root/TopBar/Margin/Row/XpLabel") as Label
	var level_label: Label = hud.get_node("Root/TopBar/Margin/Row/LevelLabel") as Label
	var passives_label: Label = hud.get_node("Root/TopBar/Margin/Row/PassivesLabel") as Label
	var combo_label: Label = hud.get_node("Root/TopBar/Margin/Row/ComboLabel") as Label
	var conductor_label: Label = hud.get_node("Root/TopBar/Margin/Row/ConductorLabel") as Label
	var timer_label: Label = hud.get_node("Root/TopBar/Margin/Row/StationTimer/VBox/TimerLabel") as Label
	_check(coins_label.text.begins_with("Moedas:") and tickets_label.text.begins_with("Bilhetes:"), "HUD exibe Moedas/Bilhetes")
	_check(xp_label.text.begins_with("XP:") and level_label.text.begins_with("Nível:"), "HUD exibe XP/Nível")
	_check(passives_label.text.begins_with("Passivas:") and combo_label.text.begins_with("Combo:"), "HUD exibe Passivas/Combo")
	_check(conductor_label.text.begins_with("Condutor:") and timer_label.text.begins_with("Timer:"), "HUD exibe Condutor/Timer")

	var passengers_root: Node2D = station.get_node("Passengers") as Node2D
	var passenger: Passenger = null
	var all_in_bounds: bool = true
	for child in passengers_root.get_children():
		if child is Passenger:
			passenger = child as Passenger
			break
	for child in passengers_root.get_children():
		if child is Passenger:
			var gp: Vector2 = (child as Passenger).global_position
			if not station.is_position_in_play_area(gp):
				all_in_bounds = false
	_check(all_in_bounds, "spawn fica na área jogável abaixo do trem")
	# A área nova é retangular e de largura total (sem o antigo disco de
	# raio 300): amostras de spawn precisam alcançar os extremos laterais
	# e verticais que o círculo não cobria.
	var sample_min_x: float = 1280.0
	var sample_max_x: float = 0.0
	var sample_min_y: float = 720.0
	var sample_max_y: float = 0.0
	var samples_in_area: bool = true
	for _sample in 200:
		var sample_local: Variant = station._find_spawn_position()
		if sample_local == null:
			continue
		var sample_global: Vector2 = station.global_position + (sample_local as Vector2)
		if not station.is_position_in_play_area(sample_global):
			samples_in_area = false
		sample_min_x = minf(sample_min_x, sample_global.x)
		sample_max_x = maxf(sample_max_x, sample_global.x)
		sample_min_y = minf(sample_min_y, sample_global.y)
		sample_max_y = maxf(sample_max_y, sample_global.y)
	_check(samples_in_area, "amostras de spawn dentro da área jogável")
	_check(sample_min_x < 250.0 and sample_max_x > 1030.0, "spawn alcança as laterais da tela (sem círculo limitante)")
	_check(sample_min_y < 380.0 and sample_max_y > 600.0, "spawn usa toda a altura abaixo do trem")
	var platform: Polygon2D = station.get_node("Platform") as Polygon2D
	var platform_min_x: float = 0.0
	var platform_max_x: float = 0.0
	for point in platform.polygon:
		platform_min_x = minf(platform_min_x, point.x)
		platform_max_x = maxf(platform_max_x, point.x)
	_check(platform_max_x - platform_min_x >= 1200.0, "plataforma visual cobre a largura total")
	_check(passenger != null, "passageiro instanciado")
	if passenger == null:
		main.queue_free()
		return
	# Isola o passageiro-alvo: vizinhos dentro do raio de acerto tornariam o teste
	# dependente da posição aleatória de spawn (crítico/splash/embarque em dobro).
	passenger.global_position = Vector2(640.0, 480.0)
	var other_x: float = 90.0
	for child in passengers_root.get_children():
		if child is Passenger and child != passenger:
			(child as Passenger).global_position = Vector2(other_x, 650.0)
			other_x += 24.0
	_check(passenger._sprite.texture != null and passenger._sprite.visible and passenger._body.visible, "passageiro com sprite e badge")
	_check(passenger._sprite.hframes == 18 and passenger._sprite.vframes == 1, "passageiro usa folha idle animada (18 quadros)")
	_check(not passenger._foot_left.visible and not passenger._foot_right.visible, "pés procedurais ocultos com sprite animado")
	_check(is_equal_approx(passenger.hp_max, GameManager.get_passenger_hp_max(passenger.data.cliques_base)), "HP máximo = cliques_base x10 escalado")
	_check(is_equal_approx(passenger.hp_atual, passenger.hp_max), "HP começa cheio")
	var bilhetes_do_passageiro: int = passenger.bilhetes_recompensa
	var tickets_before: int = GameManager.tickets
	var xp_before: int = GameManager.xp
	var balance_ref: BalanceData = GameManager.balance
	var original_crit: float = balance_ref.chance_critico
	balance_ref.chance_critico = 0.0
	var miss_click: Vector2 = passenger.global_position + Vector2(600.0, 400.0)
	station.process_click_at(miss_click)
	_check(is_equal_approx(passenger.hp_atual, passenger.hp_max) and station.get_combo_stacks() == 0, "clique vazio não atinge e mantém combo 0")
	var hp_before_click: float = passenger.hp_atual
	var click_pos: Vector2 = passenger.global_position + Vector2(40.0, 0.0)
	var distance_before: float = passenger.global_position.distance_to(click_pos)
	station.process_click_at(click_pos)
	_check(is_equal_approx(passenger.hp_atual, hp_before_click - GameManager.get_click_damage()), "clique aplica dano contínuo (Força 1.25)")
	_check(passenger._anim_state == "hurt" and passenger._sprite.hframes == 12, "clique dispara animação de dano")
	_check(station.get_combo_stacks() == 1 and is_equal_approx(station.get_combo_bonus(), 0.02) and combo_label.text.begins_with("Combo: +2%"), "combo +2% e HUD atualizado")
	_check(passenger.global_position.distance_to(click_pos) < distance_before, "knockback agrupa passageiro")
	var damage_label_found: bool = false
	for child in passengers_root.get_children():
		if child is Label:
			damage_label_found = true
			break
	_check(not damage_label_found, "sem número de dano/HP no personagem (só nome + imagem)")
	_check(passenger.get_node_or_null("Visual/HpLabel") == null and passenger.get_node_or_null("Visual/HpBar") == null, "personagem sem label/barra de HP")
	_check((passenger.get_node("Visual/NameLabel") as Label).text != "", "personagem mantém o nome")
	_check(train.get_node_or_null("Smoke") != null and (train.get_node("Smoke") as CPUParticles2D).emitting, "trem com fumacinha (partículas)")
	var door_double: Sprite2D = train.get_node_or_null("Art/DoorDouble") as Sprite2D
	var door_single: Sprite2D = train.get_node_or_null("Art/DoorSingle") as Sprite2D
	_check(door_double != null and door_single != null and door_double.hframes == 6 and door_single.hframes == 6, "trem com portas animadas em 6 quadros")
	_check(train.get_node_or_null("Art/Carriage") != null and train.get_node_or_null("Art/Locomotive") != null, "trem com vagão e locomotiva")
	train.open_doors()
	await get_tree().create_timer(0.5).timeout
	_check(train.are_doors_open() and door_double.frame == 5 and door_single.frame == 5, "portas abrem animadas")
	train.close_doors()
	await get_tree().create_timer(0.5).timeout
	_check(not train.are_doors_open() and door_double.frame == 0 and door_single.frame == 0, "portas fecham animadas")
	_check(main_menu.get_node_or_null("Root/AnimatedBackground") != null, "menu com fundo animado")
	var menu_bg: MenuBackground = main_menu.get_node_or_null("Root/AnimatedBackground") as MenuBackground
	_check(menu_bg != null and MenuBackground.CARRIAGE_TEXTURE != null \
		and MenuBackground.LOCOMOTIVE_TEXTURE != null \
		and MenuBackground.DOOR_DOUBLE_TEXTURE != null \
		and MenuBackground.DOOR_SINGLE_TEXTURE != null, "menu usa trem CraftPix com portas animadas")
	_check(menu_bg != null and menu_bg.get_background_texture() != null, "menu usa fundo de cidade CraftPix")
	_check((main_menu.get_node("Root/Center/Panel") as PanelContainer).custom_minimum_size.x >= 700.0, "menu maior (painel responsivo)")
	_check(main_menu.get_node_or_null("Root/Center/Panel/Margin/VBox/Eyebrow") != null, "menu com placa de estação (eyebrow)")
	var start_style: StyleBoxFlat = (main_menu.get_node("Root/Center/Panel/Margin/VBox/StartButton") as Button).get_theme_stylebox("normal") as StyleBoxFlat
	_check(start_style != null and start_style.bg_color.is_equal_approx(UiTheme.BRASS), "botão principal em latão (tema UiTheme)")
	_check(skill_tree.get_node_or_null("Window/Margin/VBox/DetailLabel") != null, "árvore com painel de detalhe do nó")
	station.process_click_at(miss_click)
	_check(station.get_combo_stacks() == 0 and combo_label.text.begins_with("Combo: +0%"), "clique vazio zera combo")
	balance_ref.chance_critico = 1.0
	station._rng.seed = 12345
	passenger.hp_max = 500.0
	passenger.hp_atual = 500.0
	passenger._refresh_hp_display()
	station.process_click_at(passenger.global_position)
	_check(is_equal_approx(passenger.hp_atual, 500.0 - GameManager.get_click_damage() * 3.0), "crítico causa dano x3")
	balance_ref.chance_critico = original_crit
	var guard: int = 0
	while passenger.hp_atual > 0.0 and guard < 200:
		station.process_click_at(passenger.global_position)
		guard += 1
	_check(passenger.is_boarding() and not passenger.is_queued_for_deletion(), "ao zerar HP ele caminha ao trem (não some na hora)")
	_check(passenger._anim_state == "walk" and passenger._sprite.hframes == 24, "embarque usa animação de caminhada")
	_check(station.get_boarding_count() == 1, "um passageiro embarcando")
	_check(GameManager.tickets == tickets_before + bilhetes_do_passageiro, "bilhete ganho no clique, antes de entrar")
	_check(GameManager.xp == xp_before + bilhetes_do_passageiro * 10, "embarque concede 10 XP por bilhete")
	_check(tickets_label.text == "Bilhetes: %d" % GameManager.tickets and xp_label.text == "XP: %d / %d" % [GameManager.xp, GameManager.get_xp_para_proximo_nivel()], "HUD atualiza Bilhetes/XP")
	_check(station.get_active_passenger_count() == 4, "embarcando não conta como ativo (restam 4)")
	var boarding_start: Vector2 = passenger.global_position
	await get_tree().create_timer(0.25).timeout
	_check(is_instance_valid(passenger) and passenger.global_position.y < boarding_start.y, "passageiro anda em direção ao trem")
	for _attempt in 40:
		await get_tree().create_timer(0.05).timeout
		if not is_instance_valid(passenger):
			break
	_check(not is_instance_valid(passenger), "passageiro some ao entrar pela porta")
	_check(station.get_boarding_count() == 0, "embarque concluído zera a fila")

	GameManager.start_run_state()
	GameManager.add_xp(100)
	await get_tree().process_frame
	_check(passive_choice.visible == true and get_tree().paused == true, "level up abre escolha de passivas e pausa")
	_check(passive_choice._current_options.size() == 3, "escolha mostra 3 opções")
	var option1: Button = passive_choice.get_node("Root/Center/Panel/Margin/VBox/Options/Option1") as Button
	var option2: Button = passive_choice.get_node("Root/Center/Panel/Margin/VBox/Options/Option2") as Button
	var option3: Button = passive_choice.get_node("Root/Center/Panel/Margin/VBox/Options/Option3") as Button
	_check(option1.visible and option2.visible and option3.visible, "3 cards visíveis")
	var chosen: PassiveData = passive_choice._current_options[0]
	option1.pressed.emit()
	await get_tree().process_frame
	_check(passive_choice.visible == false and get_tree().paused == false, "escolha fecha e retoma")
	_check(GameManager.active_passives.has(chosen.id) and GameManager.get_total_active_passives() == 1, "passiva/carta escolhida aplicada")
	_check(passives_label.text == "Passivas: 1", "HUD atualiza contador de passivas")
	var radius_before: float = station.get_effective_hit_radius()
	GameManager.apply_passive(GameManager.passives_by_id["raio_foco_leve"] as PassiveData)
	_check(is_equal_approx(station.get_effective_hit_radius() - radius_before, 70.0 * 0.04), "passiva de raio +4%")
	var duration_before: float = station.get_effective_duration()
	var tempo_bonus_before: float = GameManager.get_passive_bonus("tempo")
	GameManager.apply_passive(GameManager.passives_by_id["tempo_hora_extra"] as PassiveData)
	_check(is_equal_approx(station.get_effective_duration() - duration_before, duration_before * 0.08 / (1.0 + tempo_bonus_before)), "passiva de tempo +8%")
	_check(passives_label.text == "Passivas: 3", "HUD contador com 3 passivas")

	main.queue_free()
	await get_tree().process_frame


func _test_station_end_and_summary() -> void:
	print("== Fim de estação, resumo e próxima estação ==")
	SaveSystem.delete_save()
	GameManager.reset_progress()
	var coins_before: int = GameManager.coins
	var completed_before: int = GameManager.stations_completed
	var main_scene: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main: Node = main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	var station: Station = main.get_node("Station") as Station
	var main_menu: MainMenu = main.get_node("MainMenu") as MainMenu
	var train: Train = main.get_node("Train") as Train
	var hud: HUD = main.get_node("HUD") as HUD
	var station_summary: StationSummary = main.get_node("StationSummary") as StationSummary
	station.duracao = 0.9
	_check(is_equal_approx(station.get_effective_duration(), 3.0), "duração mínima de 3s respeitada")
	var balance_ref: BalanceData = GameManager.balance
	balance_ref.station_duration_min = 0.2
	var menu_start_button: Button = main_menu.get_node("Root/Center/Panel/Margin/VBox/StartButton") as Button
	menu_start_button.pressed.emit()
	await get_tree().process_frame
	_check(station.is_active() == false, "fim de estação: jogo espera o trem chegar")
	await get_tree().create_timer(main.TRAIN_ENTER_DURATION + 0.15).timeout
	_check(station.is_active() == true, "fim de estação: liberado com o trem parado")
	GameManager.apply_passive(GameManager.passives_by_id["tempo_ritmo_leve"] as PassiveData)
	var passengers_root: Node2D = station.get_node("Passengers") as Node2D
	var whistle: AudioStreamPlayer = station.get_node("WhistlePlayer") as AudioStreamPlayer
	_check(whistle != null and whistle.stream is AudioStreamWAV and (whistle.stream as AudioStreamWAV).get_length() > 0.8, "apito sintetizado pronto")
	_check(AudioManager.current_music_path() == AudioManager.MUSIC_STATION, "música da estação tocando na run")
	# Headless carrega mas não toca (evita vazamento de playback na saída).
	_check(AudioManager.music_stream_loaded(), "trilha da estação carregada no player")
	AudioManager.play_sfx("levelup")
	AudioManager.play_sfx("inexistente")
	_check(true, "SFX conhecido e desconhecido sem erro (fallback)")
	for audio_path in [AudioManager.MUSIC_MENU, AudioManager.MUSIC_STATION]:
		_check(ResourceLoader.exists(audio_path), "trilha existe: " + audio_path)
	for child in passengers_root.get_children():
		if child is Passenger:
			var passenger: Passenger = child as Passenger
			# Longe da porta: a caminhada dura mais que o tempo restante,
			# então o fechamento precisa esperar ele entrar.
			passenger.global_position = Vector2(90.0, 650.0)
			var guard: int = 0
			while passenger.hp_atual > 0.0 and guard < 200:
				station.process_click_at(passenger.global_position)
				guard += 1
			_check(passenger.is_boarding(), "passageiro caminhando ao trem no fim")
			break
	var tickets_esperados: int = GameManager.tickets
	_check(tickets_esperados > 0, "houve bilhetes antes do fim")
	await get_tree().create_timer(0.45).timeout
	_check(station.is_closing() == true, "tempo acabou: apito e fechamento aguardando embarque")
	_check(GameManager.stations_completed == completed_before, "trem não sai antes de todos entrarem")
	_check(train.position.is_equal_approx(main.TRAIN_TOP_POSITION), "trem continua parado durante o embarque final")
	for _attempt in 60:
		await get_tree().create_timer(0.05).timeout
		if GameManager.stations_completed == completed_before + 1:
			break
	_check(GameManager.stations_completed == completed_before + 1, "station_ended -> end_station")
	_check(GameManager.tickets == 0, "bilhetes zerados no fim")
	_check(GameManager.coins == coins_before + tickets_esperados * 5, "moedas = bilhetes * 5")
	_check(GameManager.xp == 0 and GameManager.level == 1 and GameManager.active_passives.is_empty(), "fim zera XP/nível/passivas")
	_check(GameManager.conductor_level >= 1 and (GameManager.conductor_level > 1 or GameManager.conductor_xp > 0), "estação concede XP ao Condutor")
	_check(SaveSystem.has_save(), "auto-save gravado")
	var saved: Dictionary = SaveSystem.load_game()
	_check(int(saved.get("stations_completed", 0)) == 1 and int(saved.get("tickets", -1)) == 0, "save pós-estação correto")
	_check(saved.has("line_station") and saved.has("unlocked_tiers") and saved.has("conductor_level") and saved.has("contracts"), "save v3 contém linha/tiers/condutor/contratos")
	var summary_shown: bool = false
	for _attempt in 100:
		await get_tree().create_timer(0.05).timeout
		if station_summary.visible:
			summary_shown = true
			break
	_check(summary_shown, "resumo da estação aparece")
	_check(main_menu.visible == false and station.visible == false and hud.visible == false and train.visible == false, "elementos do jogo ocultos no resumo")
	_check(train.position.is_equal_approx(main.TRAIN_LEAVE_TO_POSITION), "trem partiu pela direita")
	var summary_title: Label = station_summary.get_node("Root/Center/Panel/Margin/VBox/Title") as Label
	var summary_coins: Label = station_summary.get_node("Root/Center/Panel/Margin/VBox/Stats/CoinsLabel") as Label
	var summary_conductor: Label = station_summary.get_node("Root/Center/Panel/Margin/VBox/Stats/ConductorLabel") as Label
	_check(summary_title.text.begins_with("Estação 1 concluída"), "título do resumo correto")
	_check(summary_coins.text == "Moedas ganhas: %d" % (tickets_esperados * 5), "resumo exibe moedas ganhas")
	_check(summary_conductor.text.begins_with("Condutor:"), "resumo exibe Condutor/XP")
	var coins_after_run: int = GameManager.coins
	var unlocked_before: int = GameManager.unlocked_skills.size()
	var summary_next_button: Button = station_summary.get_node("Root/Center/Panel/Margin/VBox/Buttons/NextStationButton") as Button
	station.duracao = 12.0
	GameManager.line_station = 6
	summary_next_button.pressed.emit()
	await get_tree().process_frame
	_check(station_summary.visible == false and main_menu.visible == false, "Próxima Estação continua sem menu")
	var next_station_background: StationBackground = main.get_node("StationBackground") as StationBackground
	_check(next_station_background.get_current_texture() == CityBackgrounds.get_texture(6), "nova estação aplica o fundo da cidade 2")
	_check((station.get_node("StationLabel") as Label).text.contains("ESTAÇÃO 6") and (station.get_node("StationLabel") as Label).text.contains(CityBackgrounds.get_city_name(6).to_upper()), "nova estação atualiza número e cidade no rótulo")
	_check(station.get_active_passenger_count() == 4, "nova estação: 4 passageiros esperando o trem")
	_check(station.is_active() == false, "nova estação também espera a chegada")
	_check(GameManager.coins == coins_after_run and GameManager.unlocked_skills.size() == unlocked_before, "progresso preservado")
	_check(GameManager.xp == 0 and GameManager.level == 1 and GameManager.active_passives.is_empty(), "nova estação reseta run")
	_check(is_equal_approx(station.tempo_total, 12.0 * 0.67), "nova estação usa 12s x0,67")
	await get_tree().create_timer(main.TRAIN_ENTER_DURATION + 0.15).timeout
	_check(station.is_active() == true and train.position.is_equal_approx(main.TRAIN_TOP_POSITION), "nova estação libera com o trem parado")
	balance_ref.station_duration_min = 3.0
	main.queue_free()
	await get_tree().process_frame


func _test_boss_unlock_flow() -> void:
	print("== Boss e modal de desbloqueio de tier ==")
	SaveSystem.delete_save()
	GameManager.reset_progress()
	GameManager.line_station = 10
	GameManager.stations_completed = 9
	GameManager.best_station = 9
	var balance_ref: BalanceData = GameManager.balance
	var old_crit: float = balance_ref.chance_critico
	balance_ref.chance_critico = 0.0
	var main_scene: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main: Node = main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	var station: Station = main.get_node("Station") as Station
	var main_menu: MainMenu = main.get_node("MainMenu") as MainMenu
	var station_summary: StationSummary = main.get_node("StationSummary") as StationSummary
	var tier_unlock: TierUnlock = main.get_node("TierUnlock") as TierUnlock
	var start_button: Button = main_menu.get_node("Root/Center/Panel/Margin/VBox/StartButton") as Button
	start_button.pressed.emit()
	await get_tree().process_frame
	_check(station.is_boss_station() and station.get_active_passenger_count() == 1, "estação 10 é boss com 1 passageiro")
	await get_tree().create_timer(main.TRAIN_ENTER_DURATION + 0.15).timeout
	_check(station.is_active() == true, "boss liberado com o trem parado")
	var boss: Passenger = null
	for child in station.get_node("Passengers").get_children():
		if child is Passenger:
			boss = child as Passenger
			break
	_check(boss != null and boss.is_boss == true, "boss instanciado com is_boss")
	if boss == null:
		main.queue_free()
		balance_ref.chance_critico = old_crit
		return
	_check(is_equal_approx(boss.hp_max, GameManager.get_passenger_hp_max(boss.data.cliques_base) * balance_ref.boss_hp_multiplier), "HP do boss x20")
	_check(boss.bilhetes_recompensa == roundi(float(GameManager.get_ticket_reward(boss.data.bilhetes)) * balance_ref.boss_ticket_multiplier), "recompensa do boss x5")
	var guard: int = 0
	while boss.hp_atual > 0.0 and guard < 500:
		station.process_click_at(boss.global_position)
		guard += 1
	_check(boss.is_boarding(), "boss derrotado caminha até o trem")
	await get_tree().process_frame
	_check(station.is_closing() == true, "boss derrotado fecha a estação com apito")
	var summary_shown: bool = false
	for _attempt in 100:
		await get_tree().create_timer(0.05).timeout
		if station_summary.visible:
			summary_shown = true
			break
	_check(summary_shown, "resumo aparece após vencer boss")
	_check(GameManager.bosses_defeated.has(10) and GameManager.line_station == 11, "boss vencido registra recorde e avança linha")
	_check(not GameManager.unlocked_tiers.has(2), "tier não desbloqueia automaticamente")
	# Compra Linha Regular e testa modal TierUnlock (via fechamento da árvore).
	GameManager.coins = 1000
	GameManager.conductor_level = 9
	GameManager.unlocked_skills = ["forca_1", "forca_2", "forca_3", "raio_1", "tempo_1", "valor_1", "fluxo_1"]
	_check(GameManager.purchase_skill(GameManager.skills_by_id["linha_regular"]) == true, "compra Linha Regular após boss")
	_check(GameManager.unlocked_tiers.has(2), "Tier 2 desbloqueado pela linha")
	var summary_menu_button: Button = station_summary.get_node("Root/Center/Panel/Margin/VBox/Buttons/MenuButton") as Button
	summary_menu_button.pressed.emit()
	await get_tree().process_frame
	_check(main_menu.visible == true, "Menu Principal volta ao menu")
	main._on_skill_tree_closed()
	await get_tree().process_frame
	_check(tier_unlock.visible == true, "modal 'Novo passageiro na plataforma!' aparece com tier pendente")
	var unlock_title: Label = tier_unlock.get_node("Root/Center/Panel/Margin/VBox/Title") as Label
	var unlock_subtitle: Label = tier_unlock.get_node("Root/Center/Panel/Margin/VBox/Subtitle") as Label
	var unlock_passengers: Label = tier_unlock.get_node("Root/Center/Panel/Margin/VBox/PassengersLabel") as Label
	_check(unlock_title.text == "Novo passageiro na plataforma!", "título do modal correto")
	_check(unlock_subtitle.text.contains("Tier 2"), "subtítulo mostra Tier 2")
	_check(unlock_passengers.text.contains("Viajante"), "modal lista passageiros do Tier 2")
	var continue_button: Button = tier_unlock.get_node("Root/Center/Panel/Margin/VBox/ContinueButton") as Button
	continue_button.pressed.emit()
	await get_tree().process_frame
	_check(tier_unlock.visible == false, "Continuar fecha o modal de desbloqueio")
	var album_panel: AlbumPanel = main_menu.get_node("Root/AlbumPanel") as AlbumPanel
	_check(album_panel.visible == true, "página do álbum abre após desbloquear o tier")
	var album_content: Label = album_panel.get_node("Center/Panel/Margin/VBox/Scroll/ContentLabel") as Label
	_check(album_content.text.contains("Novo Tier 2 desbloqueado"), "álbum destaca o novo tier")
	balance_ref.chance_critico = old_crit
	main.queue_free()
	await get_tree().process_frame


func _test_menu_reset() -> void:
	print("== Reset de progresso pelas configurações ==")
	GameManager.reset_progress()
	SaveSystem.delete_save()
	GameManager.add_coins(100)
	GameManager.conductor_level = 3
	GameManager.purchase_skill(GameManager.skills_by_id["raio_1"] as SkillData)
	GameManager.add_tickets(2)
	GameManager.add_xp(120)
	GameManager.apply_passive(GameManager.passives_by_id["raio_foco_leve"] as PassiveData)
	GameManager.add_conductor_xp(100)
	GameManager.seals = 3
	GameManager.album_counts["Comum"] = 10
	GameManager.save_game()
	_check(SaveSystem.has_save(), "progresso e save existem antes do reset")
	Settings.set_master_volume(0.42)
	var menu_scene: PackedScene = load("res://scenes/MainMenu.tscn") as PackedScene
	var main_menu: MainMenu = menu_scene.instantiate() as MainMenu
	add_child(main_menu)
	await get_tree().process_frame
	var settings_button: Button = main_menu.get_node("Root/Center/Panel/Margin/VBox/SettingsButton") as Button
	var panel: SettingsPanel = main_menu.get_node("SettingsPanel") as SettingsPanel
	settings_button.pressed.emit()
	await get_tree().process_frame
	_check(panel.is_open(), "botão Configurações abre o painel")
	var reset_button: Button = panel.find_child("ResetProgressButton", true, false) as Button
	_check(reset_button != null, "reset mora dentro das configurações")
	reset_button.pressed.emit()
	await get_tree().process_frame
	_check(panel._first_dialog.visible == true, "reset pede a primeira confirmação")
	_check(GameManager.coins > 0, "primeira confirmação ainda não apaga nada")
	panel._first_dialog.confirmed.emit()
	await get_tree().process_frame
	_check(panel._second_dialog.visible == true, "reset pede a segunda confirmação")
	_check(GameManager.coins > 0, "segunda confirmação pendente ainda não apaga")
	panel._second_dialog.confirmed.emit()
	await get_tree().process_frame
	_check(GameManager.coins == 0 and GameManager.tickets == 0 and GameManager.xp == 0, "reset zera moedas/bilhetes/XP")
	_check(GameManager.level == 1 and GameManager.conductor_level == 1 and GameManager.stations_completed == 0, "reset zera níveis/estações")
	_check(GameManager.unlocked_skills.is_empty() and GameManager.active_passives.is_empty(), "reset apaga habilidades/passivas")
	_check(GameManager.unlocked_tiers == [1] and GameManager.seals == 0 and GameManager.album_counts.is_empty() and GameManager.contracts.is_empty(), "reset limpa tiers/selos/álbum/contratos")
	_check(is_equal_approx(GameManager.ticket_value, 5.0), "reset restaura ticket_value base")
	_check(SaveSystem.has_save() == false, "reset apaga o save")
	_check(FileAccess.file_exists(SaveSystem.get_pre_reset_backup_path()), "backup pré-reset guardado antes de apagar")
	_check(SaveSystem.load_game().is_empty(), "backup pré-reset não ressuscita o progresso no load")
	_check(is_equal_approx(Settings.master_volume, 0.42), "reset não toca nas configurações")
	var coins_label: Label = main_menu.get_node("Root/Center/Panel/Margin/VBox/Stats/CoinsLabel") as Label
	_check(coins_label.text == "Moedas: 0", "menu exibe progresso zerado")
	main_menu.queue_free()
	await get_tree().process_frame


func _test_settings() -> void:
	print("== Configurações (áudio, janela, visual, pausa) ==")
	Settings.set_master_volume(0.5)
	Settings.set_music_volume(0.25)
	Settings.set_sfx_volume(0.75)
	Settings.set_muted(true)
	_check(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("SFX") >= 0, "buses Music e SFX existem")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master")), linear_to_db(0.5)), "volume geral aplicado no bus Master")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), linear_to_db(0.25)), "volume de música aplicado no bus Music")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")), linear_to_db(0.75)), "volume de SFX aplicado no bus SFX")
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "mudo aplicado no Master")
	Settings.set_muted(false)
	Settings.set_resolution_index(3)
	Settings.set_fullscreen(true)
	Settings.set_vsync(false)
	Settings.set_fps_limit(60)
	_check(Settings.RESOLUTIONS[Settings.resolution_index] == Vector2i(1920, 1080), "resolução 1920x1080 selecionada")
	_check(Engine.max_fps == 60, "limite de FPS aplicado")
	Settings.set_particle_quality(0)
	_check(Settings.scale_particle_amount(42) == 15, "partículas baixas escalam a fumaça (42 -> 15)")
	Settings.set_particle_quality(2)
	_check(Settings.scale_particle_amount(42) == 42, "partículas altas mantêm a quantidade")
	Settings.set_reduce_animations(true)
	_check(Settings.get_particle_multiplier() <= 0.35, "reduzir animações limita partículas")
	Settings.set_reduce_animations(false)
	Settings.set_show_names(false)
	# Persistência separada: recarregar do arquivo mantém os valores.
	Settings.master_volume = 1.0
	Settings.load_settings()
	_check(is_equal_approx(Settings.master_volume, 0.5) and Settings.fullscreen and Settings.fps_limit == 60 and not Settings.show_names, "settings persistem em arquivo separado do save")
	_check(FileAccess.file_exists(Settings.settings_path), "arquivo de settings existe")
	# Restaura padrões para não vazar para outros testes/rodadas.
	Settings.set_master_volume(1.0)
	Settings.set_music_volume(0.8)
	Settings.set_sfx_volume(1.0)
	Settings.set_resolution_index(1)
	Settings.set_fullscreen(false)
	Settings.set_vsync(true)
	Settings.set_fps_limit(0)
	Settings.set_show_names(true)
	# Pausa: overlay abre/fecha e configurações acessíveis durante a estação.
	GameManager.reset_progress()
	SaveSystem.delete_save()
	var main_scene: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main: Node = main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	main.start_run()
	await get_tree().create_timer(1.2).timeout
	main._on_pause_requested()
	await get_tree().process_frame
	_check(get_tree().paused and main._pause_layer.visible, "pausa abre overlay e pausa a árvore")
	var pause_settings: Button = main._pause_layer.find_child("PauseSettingsButton", true, false) as Button
	pause_settings.pressed.emit()
	await get_tree().process_frame
	_check(main._settings_panel.is_open(), "configurações acessíveis pela pausa")
	main._settings_panel.hide_settings()
	var resume: Button = main._pause_layer.find_child("ResumeButton", true, false) as Button
	resume.pressed.emit()
	await get_tree().process_frame
	_check(not get_tree().paused and not main._pause_layer.visible, "continuar despausa e fecha overlay")
	main.queue_free()
	await get_tree().process_frame
	get_tree().paused = false
