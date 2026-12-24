extends Node
## Teste de fumaça (smoke test) do TicketRush.
## Executa com:  godot --headless --path . res://tests/SmokeTest.tscn
## Cobre GameManager, SaveSystem, Station/Passenger, HUD e SkillTree.
## Atenção: usa (e apaga) o save real em user://save.json.

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Isola o smoke test do save real do jogador.
	SaveSystem.set_save_path("user://smoke_test_save.json")
	SaveSystem.delete_save()
	await get_tree().process_frame
	await _run_all()
	print("")
	print("SMOKE TEST: %d checks, %d falhas" % [_checks, _failures])
	SaveSystem.delete_save()
	SaveSystem.reset_save_path()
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

	_test_catalog()
	_test_passive_catalog()
	_test_economy_and_xp()
	_test_combat_and_scaling()
	_test_tiers_and_ramp()
	_test_save_atomic_backup_and_migration()
	_test_line_and_boss_rules()
	_test_skill_purchase_and_effects()
	_test_end_station_and_save()
	_test_load_restores_state()
	await _test_main_scene_integration()
	await _test_station_end_and_autosave()
	await _test_boss_unlock_flow()
	await _test_menu_reset()

	SaveSystem.delete_save()
	get_tree().paused = false


func _test_catalog() -> void:
	print("== Catálogo ==")
	_check(GameManager.skill_catalog.size() == 49, "catálogo deve ter 49 habilidades (7 categorias x 7 tiers)")
	_check(GameManager.skills_by_id.has("raio_1"), "raio_1 presente no catálogo")
	_check(GameManager.skills_by_id.has("inicio_1"), "inicio_1 presente no catálogo")
	_check(GameManager.skills_by_id.has("xp_7"), "xp_7 presente no catálogo")
	_check(GameManager.get_category_order() == ["raio", "forca", "tempo", "valor", "spawn", "inicio", "xp"], "ordem das categorias")
	_check(GameManager.get_skills_by_category("forca").size() == 7, "categoria forca tem 7 nós")
	_check(GameManager.get_skills_by_category("inicio").size() == 7, "categoria inicio tem 7 nós")
	_check(GameManager.get_skills_by_category("forca")[0].id == "forca_1", "nós ordenados por custo/tier")
	_check(GameManager.get_min_spawn_interval() == 0.4, "intervalo mínimo de spawn do balance.tres")
	_check(GameManager.ticket_value == 5, "ticket_value inicial = 5")


func _test_passive_catalog() -> void:
	print("== Habilidades passivas ==")
	_check(GameManager.passive_catalog.size() == 24, "catálogo deve ter 24 passivas (mínimo 20)")
	_check(GameManager.passives_by_id.has("tempo_turno_eterno"), "passiva de tempo presente")
	_check(GameManager.passives_by_id.has("forca_furia"), "passiva de força presente")
	var rarities: Dictionary = {}
	var max_time_weight: float = 0.0
	for passive in GameManager.passive_catalog:
		rarities[passive.raridade] = true
		if passive.categoria == "tempo":
			max_time_weight = maxf(max_time_weight, passive.peso)
	_check(rarities.has("comum") and rarities.has("incomum") and rarities.has("raro") and rarities.has("epico") and rarities.has("lendario"), "passivas cobrem 5 graus de raridade")
	_check(max_time_weight < 50.0, "passivas de tempo são raras (peso baixo)")

	var options: Array[PassiveData] = GameManager.roll_passive_options(3)
	_check(options.size() == 3, "level up sorteia 3 opções de passiva")
	var seen_ids: Dictionary = {}
	for option in options:
		seen_ids[option.id] = true
	_check(seen_ids.size() == 3, "3 opções sorteadas são distintas")

	GameManager.reset_progress()
	var tempo_passive: PassiveData = GameManager.passives_by_id["tempo_hora_extra"] as PassiveData
	var raio_passive: PassiveData = GameManager.passives_by_id["raio_foco_leve"] as PassiveData
	var forca_passive: PassiveData = GameManager.passives_by_id["forca_furia"] as PassiveData
	GameManager.apply_passive(tempo_passive)
	GameManager.apply_passive(raio_passive)
	GameManager.apply_passive(forca_passive)
	_check(is_equal_approx(GameManager.get_passive_bonus("tempo"), 0.08), "passiva de tempo aplica +8%")
	_check(is_equal_approx(GameManager.get_passive_bonus("raio"), 0.04), "passiva de raio aplica +4%")
	_check(is_equal_approx(GameManager.get_passive_bonus("forca"), 0.40), "passiva de força aplica +40%")
	_check(GameManager.get_total_active_passives() == 3, "3 passivas ativas na estação")
	GameManager.apply_passive(forca_passive)
	_check(is_equal_approx(GameManager.get_passive_bonus("forca"), 0.80), "passivas acumulam stacks")
	GameManager.start_run_state()
	_check(GameManager.active_passives.is_empty() and GameManager.xp == 0 and GameManager.level == 1, "iniciar estação zera passivas, XP e nível")


func _test_economy_and_xp() -> void:
	print("== Economia e XP ==")
	GameManager.add_tickets(2)
	_check(GameManager.tickets == 2, "add_tickets soma bilhetes")
	_check(GameManager.xp == 20, "2 bilhetes = 20 XP (10 por bilhete)")

	GameManager.add_coins(20)
	_check(GameManager.coins == 20, "add_coins soma moedas")
	_check(GameManager.spend_coins(50) == false and GameManager.coins == 20, "spend_coins recusa saldo insuficiente")
	_check(GameManager.spend_coins(5) == true and GameManager.coins == 15, "spend_coins desconta moedas")

	GameManager.add_xp(85)
	_check(GameManager.level == 2 and GameManager.xp == 5, "105 XP: sobe para o nível 2 (100) e sobram 5")
	_check(GameManager.get_xp_para_proximo_nivel() == 200, "nível 2 exige 200 XP")

	GameManager.add_xp(650)
	_check(GameManager.level == 4 and GameManager.xp == 155, "655 XP: 200+300=500 -> nível 4, sobram 155")

	_check(GameManager.get_cliques_necessarios(5) == 5, "sem bônus, cliques = cliques_base")
	_check(GameManager.get_cliques_necessarios(1) == 1, "cliques nunca abaixo de 1")


func _test_combat_and_scaling() -> void:
	print("== Combate contínuo, crítico, combo e escala ==")
	GameManager.reset_progress()
	_check(is_equal_approx(GameManager.balance.hp_scale, 10.0), "HP escala x10")
	_check(is_equal_approx(GameManager.get_passenger_hp_max(3), 30.0), "Comum base HP = 30")
	_check(is_equal_approx(GameManager.get_click_damage(), 10.0), "dano base por clique = 10")
	_check(is_equal_approx(GameManager.balance.chance_critico, 0.05), "chance de crítico base = 5%")
	_check(is_equal_approx(GameManager.balance.multiplicador_critico, 3.0), "crítico multiplica dano x3")
	_check(is_equal_approx(GameManager.balance.combo_bonus_por_stack, 0.02) and GameManager.balance.combo_max_stacks == 25, "combo: +2% por stack, teto 25 stacks (+50%)")
	var base_hp: float = GameManager.get_passenger_hp_max(3)
	GameManager.stations_completed = 10
	_check(is_equal_approx(GameManager.get_passenger_hp_max(3), base_hp * pow(1.04, 10)), "HP escala x1.04 por estação (10 estações)")
	_check(GameManager.get_ticket_reward(10) == roundi(10.0 * pow(1.05, 10)), "recompensa escala x1.05 por estação (10 estações)")
	GameManager.reset_progress()


func _test_tiers_and_ramp() -> void:
	print("== Tiers de passageiros, mix e rampa ==")
	GameManager.reset_progress()
	var tier_counts: Dictionary = {}
	for passenger in GameManager.passenger_catalog:
		tier_counts[passenger.tier] = int(tier_counts.get(passenger.tier, 0)) + 1
	_check(GameManager.passenger_catalog.size() == 25, "catálogo de passageiros tem 25 tipos")
	_check(tier_counts.size() == 5 and tier_counts.get(1, 0) == 5 and tier_counts.get(5, 0) == 5, "25 passageiros em 5 tiers de 5")

	var weights: Array[float] = GameManager.get_tier_spawn_weights()
	var sum: float = 0.0
	for w in weights:
		sum += w
	_check(absf(sum - 1.0) < 0.0001, "mix de spawn soma 100% no estágio 1")
	_check(is_equal_approx(weights[0], 1.0) and is_equal_approx(weights[1], 0.0), "save novo começa só com Tier 1")
	_check(not GameManager.is_tier_unlocked(2), "Tier 2 começa bloqueado")

	# Desbloqueio do Tier 2 no estágio 2: 8% -> 45% em 8 estações, T1 encolhe proporcionalmente.
	GameManager.unlocked_tiers = [1, 2]
	GameManager.stations_completed = 10
	GameManager.tier_unlock_stations[2] = 10
	weights = GameManager.get_tier_spawn_weights()
	_check(absf(weights[0] + weights[1] - 1.0) < 0.0001, "mix soma 100% durante a rampa")
	_check(is_equal_approx(weights[1], 0.08) and is_equal_approx(weights[0], 0.92), "rampa 0 estações: Tier 2 = 8%, Tier 1 = 92%")
	_check(weights[2] == 0.0 and weights[3] == 0.0 and weights[4] == 0.0, "tiers travados nunca recebem peso")
	GameManager.stations_completed = 12
	weights = GameManager.get_tier_spawn_weights()
	_check(absf(weights[1] - (0.08 + (0.45 - 0.08) * 2.0 / 8.0)) < 0.0001, "rampa 2 estações: Tier 2 = 17.25%")
	GameManager.stations_completed = 14
	weights = GameManager.get_tier_spawn_weights()
	_check(absf(weights[1] - (0.08 + (0.45 - 0.08) * 4.0 / 8.0)) < 0.0001, "rampa 4 estações: Tier 2 = 26.5%")
	GameManager.stations_completed = 18
	weights = GameManager.get_tier_spawn_weights()
	_check(is_equal_approx(weights[1], 0.45) and is_equal_approx(weights[0], 0.55), "rampa 8 estações: Tier 2 atinge o alvo 45%")

	# Mix-alvo de todos os estágios soma 100% e T1 cai monotonicamente.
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
		_check(row_ok, "estágio %d usa mix-alvo esperado" % stage)
		_check(weights[0] <= previous_t1 + 0.0001, "Tier 1 cai monotonicamente no estágio %d" % stage)
		previous_t1 = weights[0]
	GameManager.reset_progress()


func _test_save_atomic_backup_and_migration() -> void:
	print("== Save atômico, backup e migração ==")
	SaveSystem.delete_save()
	_check(SaveSystem.save_game({"marker": 1}) == true, "primeiro save atômico funciona")
	_check(SaveSystem.has_save() and not FileAccess.file_exists(SaveSystem.get_temp_path()), "save primário existe e .tmp foi removido")
	_check(SaveSystem.save_game({"marker": 2}) == true, "segundo save funciona")
	_check(SaveSystem.has_backup(), "segundo save cria backup .bak")
	_check(int(SaveSystem.load_game().get("marker", -1)) == 2, "load lê o save primário atual")
	var corrupt_file: FileAccess = FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	corrupt_file.store_string("{corrompido")
	corrupt_file.close()
	_check(int(SaveSystem.load_game().get("marker", -1)) == 1, "load usa backup quando o primário está corrompido")

	# Migração de save legado (sem unlocked_tiers/line_station) com recorde 25.
	SaveSystem.delete_save()
	SaveSystem.save_game({
		"coins": 123,
		"tickets": 0,
		"xp": 0,
		"level": 1,
		"unlocked_skills": ["raio_1"],
		"stations_completed": 25,
	})
	GameManager.reset_progress()
	_check(GameManager.load_game() == true, "load de save legado funciona")
	_check(GameManager.coins == 123 and GameManager.is_skill_unlocked("raio_1"), "migração preserva moedas e habilidades")
	_check(GameManager.unlocked_tiers == [1, 2, 3], "migração desbloqueia tiers retroativos (recorde 25 -> T2/T3)")
	_check(GameManager.line_station == 26 and GameManager.best_station == 25, "migração estima linha/recorde")
	var migrated_weights: Array[float] = GameManager.get_tier_spawn_weights()
	_check(is_equal_approx(migrated_weights[0], 0.30) and is_equal_approx(migrated_weights[1], 0.40) and is_equal_approx(migrated_weights[2], 0.30), "migração começa no steady-state do maior tier (sem rampa)")
	SaveSystem.delete_save()
	GameManager.reset_progress()


func _test_line_and_boss_rules() -> void:
	print("== Linha, boss e recorde ==")
	GameManager.reset_progress()
	_check(GameManager.line_station == 1 and not GameManager.is_boss_station(), "linha começa na estação 1 (não-boss)")
	GameManager.line_station = 9
	GameManager.end_station()
	_check(GameManager.line_station == 10 and GameManager.is_boss_station(), "avançar da 9 para a 10 entra em estação de boss")
	GameManager.line_station = 10
	GameManager.stations_completed = 9
	GameManager.best_station = 9
	GameManager.end_station(false)
	_check(GameManager.line_station == 5, "derrota no boss volta 5 estações")
	_check(GameManager.best_station == 10, "recorde de linha permanece após derrota")
	_check(not GameManager.unlocked_tiers.has(2), "derrota no boss não desbloqueia o próximo tier")
	GameManager.reset_progress()
	GameManager.line_station = 10
	GameManager.stations_completed = 9
	GameManager.best_station = 9
	GameManager.end_station(true)
	_check(GameManager.unlocked_tiers.has(2), "vitória no boss da estação 10 desbloqueia Tier 2")
	_check(GameManager.line_station == 11, "vitória no boss avança a linha")
	_check(GameManager.take_pending_tier_unlocks() == [2], "desbloqueio de tier gera evento para a UI")
	GameManager.reset_progress()


func _test_skill_purchase_and_effects() -> void:
	print("== Habilidades ==")
	GameManager.reset_progress()
	var raio_1: SkillData = GameManager.skills_by_id["raio_1"] as SkillData
	var raio_2: SkillData = GameManager.skills_by_id["raio_2"] as SkillData
	var raio_3: SkillData = GameManager.skills_by_id["raio_3"] as SkillData
	var raio_4: SkillData = GameManager.skills_by_id["raio_4"] as SkillData

	_check(GameManager.purchase_skill(raio_1) == false, "não compra sem moedas")
	GameManager.add_coins(20)
	_check(GameManager.purchase_skill(raio_1) == true, "compra raio_1 com 20 moedas")
	_check(GameManager.coins == 0 and GameManager.bonus_raio == 15, "raio_1: -20 moedas, +15 de raio")
	_check(GameManager.purchase_skill(raio_1) == false, "não recompra a mesma habilidade")

	GameManager.add_coins(1000)
	_check(GameManager.purchase_skill(raio_4) == false, "raio_4 bloqueado sem raio_3 (pré-requisito)")
	_check(GameManager.purchase_skill(raio_2) == true and GameManager.purchase_skill(raio_3) == true, "compra raio_2 e raio_3 em sequência")
	_check(GameManager.bonus_raio == 45, "raio total = 45 (3 x 15)")
	_check(GameManager.coins == 1000 - 50 - 120, "custos descontados: 50 + 120")

	for skill_id in ["valor_1", "tempo_1", "forca_1", "spawn_1", "inicio_1", "xp_1"]:
		GameManager.purchase_skill(GameManager.skills_by_id[skill_id] as SkillData)
	_check(GameManager.ticket_value == 6, "valor_1: ticket_value 5 -> 6")
	_check(GameManager.bonus_tempo == 2.0, "tempo_1: +2s")
	_check(is_equal_approx(GameManager.multiplicador_forca, 1.25), "forca_1: dano x1.25 (+25% multiplicativo)")
	_check(GameManager.bonus_spawn == 0.1, "spawn_1: -0,10s no intervalo")
	_check(GameManager.bonus_inicio == 1, "inicio_1: +1 passageiro inicial")
	_check(GameManager.get_passageiros_iniciais(4) == 5, "passageiros iniciais = base 4 + 1 de início")
	_check(GameManager.bonus_xp == 0.1, "xp_1: +10% de XP")
	_check(is_equal_approx(GameManager.get_click_power(), 1.25), "poder de clique = 1.25 com forca_1")
	_check(is_equal_approx(GameManager.get_click_damage(), 12.5), "dano por clique = 10 * 1.25 = 12.5")
	_check(GameManager.get_cliques_necessarios(12) == 10, "forca_1: 12 cliques base -> ceil(12/1.25) = 10")
	_check(GameManager.get_cliques_necessarios(1) == 1, "cliques nunca abaixo de 1")

	# Exemplo de balanceamento: 3 nós de Força = 1.25^3 ≈ 1.95x poder de clique.
	_check(GameManager.purchase_skill(GameManager.skills_by_id["forca_2"] as SkillData) == true, "compra forca_2")
	_check(GameManager.purchase_skill(GameManager.skills_by_id["forca_3"] as SkillData) == true, "compra forca_3")
	_check(is_equal_approx(GameManager.multiplicador_forca, pow(1.25, 3)), "força total = 1.25^3 (≈1.95x multiplicativo)")
	_check(GameManager.get_cliques_necessarios(3) == 2, "com 3 nós de Força, passageiro de 3 cliques morre em 2")
	_check(GameManager.get_cliques_necessarios(12) == 7, "com 3 nós de Força, passageiro de 12 cliques morre em 7")

	GameManager.add_tickets(1)
	_check(GameManager.tickets == 1 and GameManager.xp == 11, "XP com bônus: 10 * 1,1 = 11")


func _test_end_station_and_save() -> void:
	print("== Fim de estação e save ==")
	var coins_before: int = GameManager.coins
	var tickets_before: int = GameManager.tickets
	var value: int = GameManager.ticket_value
	var earned: int = GameManager.end_station()
	_check(earned == tickets_before * value, "end_station: ganho = bilhetes * ticket_value")
	_check(GameManager.tickets == 0, "end_station zera bilhetes")
	_check(GameManager.coins == coins_before + earned, "end_station soma moedas")
	_check(GameManager.stations_completed == 1, "end_station incrementa estações completadas")
	_check(GameManager.xp == 0 and GameManager.level == 1 and GameManager.active_passives.is_empty(), "end_station zera XP, nível e passivas da estação")
	_check(SaveSystem.has_save(), "auto-save criou user://save.json")

	var raw: Dictionary = SaveSystem.load_game()
	_check(raw.has("coins") and raw.has("tickets") and raw.has("xp") and raw.has("level"), "save contém coins/tickets/xp/level")
	_check(raw.has("unlocked_skills") and raw.has("stations_completed"), "save contém unlocked_skills/stations_completed")
	_check(int(raw.get("stations_completed", -1)) == 1, "save gravou estações completadas")
	var saved_unlocked: Array = raw.get("unlocked_skills", [])
	_check(saved_unlocked.has("raio_1") and saved_unlocked.has("inicio_1") and saved_unlocked.has("xp_1"), "save gravou habilidades desbloqueadas")
	_check(str(raw.get("saved_at", "")) != "", "save contém timestamp")


func _test_load_restores_state() -> void:
	print("== Load ==")
	var expected_coins: int = GameManager.coins
	var expected_ticket_value: int = GameManager.ticket_value
	var expected_bonus_raio: int = GameManager.bonus_raio
	GameManager.reset_progress()
	_check(GameManager.coins == 0 and GameManager.ticket_value == 5, "reset_progress limpa o estado em memória")
	_check(GameManager.load_game() == true, "load_game retorna true com save existente")
	_check(GameManager.coins == expected_coins, "load restaura moedas")
	_check(GameManager.ticket_value == expected_ticket_value, "load reaplica ticket_value (valor_1)")
	_check(GameManager.bonus_raio == expected_bonus_raio, "load reaplica bônus de raio")
	_check(GameManager.bonus_tempo == 2.0 and is_equal_approx(GameManager.multiplicador_forca, pow(1.25, 3)), "load reaplica tempo e força (1.25^3)")
	_check(GameManager.bonus_inicio == 1, "load reaplica bônus de início")
	_check(GameManager.xp == 0 and GameManager.level == 1 and GameManager.tickets == 0, "load inicia XP, nível e bilhetes zerados")
	_check(GameManager.stations_completed == 1, "load restaura estações completadas")
	_check(GameManager.line_station == 2 and GameManager.unlocked_tiers == [1], "load restaura linha e tiers")
	_check(GameManager.is_skill_unlocked("raio_1") and GameManager.is_skill_unlocked("valor_1"), "load restaura habilidades")
	_check(GameManager.unlocked_skills.size() == 11, "11 habilidades restauradas")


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
	_check(station != null and hud != null and skill_tree != null and train != null and main_menu != null and passive_choice != null and station_summary != null and tier_unlock != null, "Main instancia Station, Train, HUD, SkillTree, MainMenu, PassiveChoice, StationSummary e TierUnlock")
	_check(main_menu.visible == true and station.visible == false and hud.visible == false and train.visible == false, "menu principal aparece primeiro (jogo oculto)")
	_check(skill_tree.visible == false, "SkillTree começa oculta")
	_check(station.get_active_passenger_count() == 0, "nenhum passageiro antes de iniciar o jogo")
	var menu_coins_label: Label = main_menu.get_node("Root/Center/Panel/Margin/VBox/Stats/CoinsLabel") as Label
	var menu_level_label: Label = main_menu.get_node("Root/Center/Panel/Margin/VBox/Stats/LevelLabel") as Label
	var menu_stations_label: Label = main_menu.get_node("Root/Center/Panel/Margin/VBox/Stats/StationsLabel") as Label
	_check(menu_coins_label.text.begins_with("Moedas:"), "menu exibe Moedas")
	_check(menu_level_label.text.begins_with("Nível:"), "menu exibe Nível")
	_check(menu_stations_label.text.begins_with("Estações:"), "menu exibe Estações")

	# --- Árvore de habilidades pelo menu (pausa + compra) ---
	GameManager.add_coins(20)
	var menu_skills_button: Button = main_menu.get_node("Root/Center/Panel/Margin/VBox/SkillsButton") as Button
	menu_skills_button.pressed.emit()
	await get_tree().process_frame
	_check(skill_tree.visible == true and get_tree().paused == true, "botão Habilidades do menu abre a árvore e pausa o jogo")
	_check(skill_tree._nodes_by_id.size() == 49, "SkillTree monta 49 nós")

	var node_raio_1: SkillNode = skill_tree._nodes_by_id["raio_1"] as SkillNode
	var node_raio_2: SkillNode = skill_tree._nodes_by_id["raio_2"] as SkillNode
	_check(node_raio_1.disabled == false, "raio_1 comprável (sem pré-requisito)")
	_check(node_raio_2.disabled == true, "raio_2 bloqueado (pré-requisito raio_1)")
	var cost_raio_2: Label = node_raio_2.get_node("Content/Row/Texts/CostLabel") as Label
	_check(cost_raio_2.text == "Bloqueado", "nó bloqueado mostra 'Bloqueado'")
	_check(node_raio_1.modulate.is_equal_approx(SkillNode.COR_DISPONIVEL), "nó com moedas suficientes fica disponível")

	node_raio_1.pressed.emit()
	_check(GameManager.is_skill_unlocked("raio_1"), "clique no nó compra a habilidade via GameManager")
	_check(GameManager.coins == 0 and GameManager.bonus_raio == 15, "compra desconta moedas e aplica bônus")
	_check(node_raio_1.disabled == true and node_raio_2.disabled == false, "estado dos nós atualiza após compra")
	_check(node_raio_1.modulate.is_equal_approx(SkillNode.COR_DESBLOQUEADO), "nó desbloqueado fica verde")

	# Compra negada sem moedas (sem travar o jogo).
	GameManager.add_coins(40)
	node_raio_2.pressed.emit()  # custa 50, só há 40 -> negado
	_check(GameManager.is_skill_unlocked("raio_2") == false, "compra negada sem moedas")
	_check(GameManager.coins == 40, "moedas intactas após compra negada")
	skill_tree.close()
	await get_tree().process_frame
	_check(skill_tree.visible == false and get_tree().paused == false, "SkillTree.close retoma o menu")

	# Compra forca_1 e inicio_1 para validar efeitos no spawn/quantidade inicial.
	var node_forca_1: SkillNode = skill_tree._nodes_by_id["forca_1"] as SkillNode
	_check(node_forca_1.tooltip_text.contains("cliques"), "nó de Força mostra breakpoint de cliques no tooltip")
	GameManager.add_coins(20)
	_check(GameManager.purchase_skill(GameManager.skills_by_id["forca_1"] as SkillData) == true, "compra forca_1")
	_check(is_equal_approx(GameManager.multiplicador_forca, 1.25), "forca_1 aplica x1.25 de dano")
	_check(GameManager.purchase_skill(GameManager.skills_by_id["inicio_1"] as SkillData) == true, "compra inicio_1")
	_check(GameManager.bonus_inicio == 1, "inicio_1 aplica +1 passageiro inicial")

	# Sem estação ativa, os raios efetivos refletem o bônus de raio (acerto) e o spawn fixo.
	_check(is_equal_approx(station.get_effective_spawn_radius(), 300.0), "raio base de spawn = 300")
	_check(is_equal_approx(station.get_effective_hit_radius(), 70.0), "raio de acerto base = 55 + 15 do raio_1")
	_check(is_equal_approx(station.get_effective_spawn_interval(), 1.2), "intervalo base de spawn = 1,2s")
	_check(station.get_effective_initial_passengers() == 5, "passageiros iniciais = 4 base + 1 início")

	# --- Iniciar Jogo pelo menu ---
	var menu_start_button: Button = main_menu.get_node("Root/Center/Panel/Margin/VBox/StartButton") as Button
	GameManager.add_coins(7)
	menu_start_button.pressed.emit()
	await get_tree().process_frame
	_check(main_menu.visible == false and station.visible == true and hud.visible == true, "Iniciar Jogo abre a estação e o HUD")
	_check(train.visible == true, "trem aparece ao iniciar a estação")
	_check(train.z_index == 100, "trem fica acima de tudo (z_index = 100)")
	var train_art: Node = train.get_node("Art")
	_check(train_art is Sprite2D and (train_art as Sprite2D).texture != null, "trem usa sprite 2D (trains.png)")
	_check(station.get_active_passenger_count() == 5, "estação começa com 5 passageiros (4 base + 1 início)")
	_check(is_equal_approx(station.tempo_total, 30.0), "duração base da estação = 30s")
	_check(skill_tree.visible == false, "SkillTree não abre durante a partida")
	main._on_main_menu_skills_requested()
	_check(skill_tree.visible == false, "pedido de habilidades é ignorado durante a estação")

	await get_tree().create_timer(main.TRAIN_ENTER_DURATION + 0.1).timeout
	_check(train.position.is_equal_approx(main.TRAIN_TOP_POSITION), "trem termina a animação de entrada no topo")

	var coins_label: Label = hud.get_node("Root/TopBar/Margin/Row/CoinsLabel") as Label
	var tickets_label: Label = hud.get_node("Root/TopBar/Margin/Row/TicketsLabel") as Label
	var xp_label: Label = hud.get_node("Root/TopBar/Margin/Row/XpLabel") as Label
	var level_label: Label = hud.get_node("Root/TopBar/Margin/Row/LevelLabel") as Label
	var passives_label: Label = hud.get_node("Root/TopBar/Margin/Row/PassivesLabel") as Label
	var combo_label: Label = hud.get_node("Root/TopBar/Margin/Row/ComboLabel") as Label
	var timer_label: Label = hud.get_node("Root/TopBar/Margin/Row/StationTimer/VBox/TimerLabel") as Label
	_check(coins_label.text.begins_with("Moedas:"), "HUD exibe Moedas")
	_check(tickets_label.text.begins_with("Bilhetes:"), "HUD exibe Bilhetes")
	_check(xp_label.text.begins_with("XP:"), "HUD exibe XP")
	_check(level_label.text.begins_with("Nível:"), "HUD exibe Nível")
	_check(passives_label.text.begins_with("Passivas:"), "HUD exibe Passivas")
	_check(combo_label.text.begins_with("Combo:"), "HUD exibe Combo")
	_check(timer_label.text.begins_with("Timer:"), "HUD exibe Timer")

	# --- Clique por raio ao redor do cursor ---
	var passengers_root: Node2D = station.get_node("Passengers") as Node2D
	var passenger: Passenger = null
	var all_in_spawn_area: bool = true
	for child in passengers_root.get_children():
		if child is Passenger:
			passenger = child as Passenger
			var gp: Vector2 = passenger.global_position
			if gp.x < 64.0 or gp.x > 1216.0 or gp.y < 360.0 or gp.y > 656.0:
				all_in_spawn_area = false
			break
	_check(all_in_spawn_area, "spawn fica na área inferior da tela (abaixo do trem)")
	_check(passenger != null, "passageiro instanciado dentro de Passengers")
	if passenger == null:
		return

	_check(passenger._sprite.texture != null and passenger._sprite.visible, "passageiro usa sprite de personagem 2D")
	_check(passenger._body.visible, "corpo colorido permanece como fundo do personagem")
	_check(is_equal_approx(passenger.hp_max, GameManager.get_passenger_hp_max(passenger.data.cliques_base)), "HP máximo = cliques_base x10 (escala da estação)")
	_check(is_equal_approx(passenger.hp_atual, passenger.hp_max), "HP atual começa cheio")
	_check(passenger.bilhetes_recompensa == GameManager.get_ticket_reward(passenger.data.bilhetes), "bilhetes do passageiro usam escala de recompensa")
	var bilhetes_do_passageiro: int = passenger.bilhetes_recompensa
	var tickets_before: int = GameManager.tickets
	var xp_before: int = GameManager.xp

	var balance_ref: BalanceData = GameManager.balance
	var original_crit: float = balance_ref.chance_critico
	balance_ref.chance_critico = 0.0

	# Clique fora do raio: não causa dano e não incrementa combo.
	var miss_click: Vector2 = passenger.global_position + Vector2(600.0, 400.0)
	station.process_click_at(miss_click)
	_check(is_equal_approx(passenger.hp_atual, passenger.hp_max), "clique fora do raio não atinge o passageiro")
	_check(station.get_combo_stacks() == 0, "clique vazio mantém combo zerado")

	# Clique normal: dano contínuo + combo + knockback + número flutuante.
	var hp_before_click: float = passenger.hp_atual
	var click_pos: Vector2 = passenger.global_position + Vector2(40.0, 0.0)
	var distance_before: float = passenger.global_position.distance_to(click_pos)
	station.process_click_at(click_pos)
	_check(is_equal_approx(passenger.hp_atual, hp_before_click - GameManager.get_click_damage()), "clique aplica dano contínuo de Força (12.5)")
	_check(station.get_combo_stacks() == 1 and is_equal_approx(station.get_combo_bonus(), 0.02), "clique com acerto incrementa combo (+2%)")
	_check(combo_label.text.begins_with("Combo: +2%"), "HUD atualiza Combo em tempo real")
	_check(passenger.global_position.distance_to(click_pos) < distance_before, "knockback aproxima o passageiro do centro do clique")
	var damage_label_found: bool = false
	for child in passengers_root.get_children():
		if child is Label:
			damage_label_found = true
			break
	_check(damage_label_found, "número de dano flutuante é criado")

	# Clique vazio zera o combo.
	station.process_click_at(miss_click)
	_check(station.get_combo_stacks() == 0 and combo_label.text.begins_with("Combo: +0%"), "clique vazio zera o combo")
	_check(is_equal_approx(passenger.hp_atual, hp_before_click - GameManager.get_click_damage()), "clique vazio não causa dano extra")

	# Crítico forçado: dano x3 e texto CRIT.
	balance_ref.chance_critico = 1.0
	passenger.hp_max = 500.0
	passenger.hp_atual = 500.0
	passenger._refresh_hp_display()
	station.process_click_at(passenger.global_position)
	_check(is_equal_approx(passenger.hp_atual, 500.0 - GameManager.get_click_damage() * 3.0), "crítico aplica dano x3")
	balance_ref.chance_critico = original_crit

	# Derruba o passageiro até embarcar.
	var guard: int = 0
	while not passenger.is_queued_for_deletion() and passenger.hp_atual > 0.0 and guard < 200:
		station.process_click_at(passenger.global_position)
		guard += 1
	_check(passenger.is_queued_for_deletion(), "passageiro é liberado ao zerar o HP")
	_check(GameManager.tickets == tickets_before + bilhetes_do_passageiro, "passenger_boarded soma bilhetes no GameManager")
	_check(GameManager.xp == xp_before + bilhetes_do_passageiro * 10, "embarque concede 10 XP por bilhete")
	_check(tickets_label.text == "Bilhetes: %d" % GameManager.tickets, "HUD atualiza Bilhetes em tempo real")
	_check(xp_label.text == "XP: %d / %d" % [GameManager.xp, GameManager.get_xp_para_proximo_nivel()], "HUD atualiza XP em tempo real")

	await get_tree().process_frame
	_check(station.get_active_passenger_count() == 4, "passageiro removido após embarque (restam 4 da onda inicial)")

	# --- Level up durante a estação: 3 opções de passivas e pausa ---
	GameManager.start_run_state()
	GameManager.add_xp(100)
	await get_tree().process_frame
	_check(passive_choice.visible == true and get_tree().paused == true, "level up abre a escolha de passivas e pausa a estação")
	_check(passive_choice._current_options.size() == 3, "escolha de level up mostra 3 opções")
	var option1: Button = passive_choice.get_node("Root/Center/Panel/Margin/VBox/Options/Option1") as Button
	var option2: Button = passive_choice.get_node("Root/Center/Panel/Margin/VBox/Options/Option2") as Button
	var option3: Button = passive_choice.get_node("Root/Center/Panel/Margin/VBox/Options/Option3") as Button
	_check(option1.visible and option2.visible and option3.visible, "3 cards de passiva ficam visíveis")
	var chosen_passive: PassiveData = passive_choice._current_options[0]
	option1.pressed.emit()
	await get_tree().process_frame
	_check(passive_choice.visible == false and get_tree().paused == false, "escolher passiva fecha a tela e retoma a estação")
	_check(GameManager.active_passives.has(chosen_passive.id) and GameManager.get_total_active_passives() == 1, "passiva escolhida é aplicada na run")
	_check(passives_label.text == "Passivas: 1", "HUD atualiza contador de passivas")

	# Passivas percentuais afetam os valores efetivos da estação (delta independente do sorteio).
	var radius_before: float = station.get_effective_hit_radius()
	var raio_passive: PassiveData = GameManager.passives_by_id["raio_foco_leve"] as PassiveData
	GameManager.apply_passive(raio_passive)
	_check(is_equal_approx(station.get_effective_hit_radius() - radius_before, 70.0 * 0.04), "passiva de raio aumenta o raio de acerto em 4%")
	var duration_before: float = station.get_effective_duration()
	var tempo_passive: PassiveData = GameManager.passives_by_id["tempo_hora_extra"] as PassiveData
	GameManager.apply_passive(tempo_passive)
	_check(is_equal_approx(station.get_effective_duration() - duration_before, (30.0 + GameManager.bonus_tempo) * 0.08), "passiva de tempo aumenta a duração em 8%")
	_check(passives_label.text == "Passivas: 3", "HUD atualiza contador com 3 passivas")

	main.queue_free()
	await get_tree().process_frame


func _test_station_end_and_autosave() -> void:
	print("== Fim de estação (integração), retorno ao menu e auto-save ==")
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
	station.duracao = 0.4
	_check(is_equal_approx(station.get_effective_duration(), 3.0), "duração mínima de 3s do balance.tres é respeitada")
	# Reduz o mínimo apenas neste teste para não esperar 3s reais.
	var balance_ref: BalanceData = GameManager.balance
	balance_ref.station_duration_min = 0.2
	var menu_start_button: Button = main_menu.get_node("Root/Center/Panel/Margin/VBox/StartButton") as Button
	menu_start_button.pressed.emit()
	await get_tree().process_frame
	GameManager.apply_passive(GameManager.passives_by_id["tempo_ritmo_leve"] as PassiveData)

	# Derruba o primeiro passageiro para garantir bilhetes > 0.
	var passengers_root: Node2D = station.get_node("Passengers") as Node2D
	for child in passengers_root.get_children():
		if child is Passenger:
			var passenger: Passenger = child as Passenger
			var guard: int = 0
			while passenger.hp_atual > 0.0 and not passenger.is_queued_for_deletion() and guard < 200:
				station.process_click_at(passenger.global_position)
				guard += 1
			break
	var tickets_esperados: int = GameManager.tickets
	_check(tickets_esperados > 0, "houve bilhetes antes do fim da estação")

	# Aguarda o fim da estação (0,2s) e o processamento do Main.
	await get_tree().create_timer(0.45).timeout
	_check(GameManager.stations_completed == completed_before + 1, "station_ended -> GameManager.end_station()")
	_check(GameManager.tickets == 0, "bilhetes zerados no fim da estação")
	_check(GameManager.coins == coins_before + tickets_esperados * 5, "moedas = bilhetes * 5")
	_check(GameManager.coins > 0, "moedas creditadas")
	_check(GameManager.xp == 0 and GameManager.level == 1 and GameManager.active_passives.is_empty(), "fim da estação zera XP, nível e passivas")
	_check(SaveSystem.has_save(), "auto-save gravado no fim da estação")
	var saved: Dictionary = SaveSystem.load_game()
	_check(int(saved.get("stations_completed", 0)) == 1, "save pós-estação contém stations_completed = 1")
	_check(int(saved.get("tickets", -1)) == 0, "save pós-estação contém tickets = 0")
	_check(saved.has("line_station") and saved.has("unlocked_tiers") and saved.has("tier_unlock_stations"), "save contém linha e tiers")

	# Aguarda o trem partir e o resumo da estação aparecer.
	var summary_shown: bool = false
	for _attempt in 60:
		await get_tree().create_timer(0.05).timeout
		if station_summary.visible:
			summary_shown = true
			break
	_check(summary_shown, "fim da estação exibe o resumo da estação")
	_check(main_menu.visible == false, "menu principal não aparece imediatamente após a estação")
	_check(station.visible == false and hud.visible == false and train.visible == false, "elementos da estação ocultos no resumo")
	_check(train.position.is_equal_approx(main.TRAIN_HIDDEN_POSITION), "trem fica escondido acima da tela após sair")
	_check(GameManager.coins > coins_before, "progresso permanece após retornar ao resumo")
	var summary_title: Label = station_summary.get_node("Root/Center/Panel/Margin/VBox/Title") as Label
	var summary_coins: Label = station_summary.get_node("Root/Center/Panel/Margin/VBox/Stats/CoinsLabel") as Label
	_check(summary_title.text.begins_with("Estação 1 concluída"), "resumo exibe o número da estação concluída")
	_check(summary_coins.text == "Moedas ganhas: %d" % (tickets_esperados * 5), "resumo exibe moedas ganhas")

	var coins_after_run: int = GameManager.coins
	var unlocked_before: int = GameManager.unlocked_skills.size()
	var summary_next_button: Button = station_summary.get_node("Root/Center/Panel/Margin/VBox/Buttons/NextStationButton") as Button
	station.duracao = 30.0
	summary_next_button.pressed.emit()
	await get_tree().process_frame
	_check(station_summary.visible == false and main_menu.visible == false, "Próxima Estação continua a run sem passar pelo menu")
	_check(station.get_active_passenger_count() == 4, "Próxima Estação inicia nova estação (onda inicial de 4)")
	_check(GameManager.coins == coins_after_run and GameManager.unlocked_skills.size() == unlocked_before, "progresso é preservado ao iniciar nova estação")
	_check(GameManager.xp == 0 and GameManager.level == 1 and GameManager.active_passives.is_empty(), "nova estação reseta XP, nível e passivas")
	_check(is_equal_approx(station.tempo_total, 30.0), "nova estação usa duração base de 30s")

	balance_ref.station_duration_min = 3.0
	main.queue_free()
	await get_tree().process_frame


func _test_boss_unlock_flow() -> void:
	print("== Fluxo de boss e tela de desbloqueio de tier ==")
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
	_check(station.is_boss_station() == true, "estação 10 é marcada como boss")
	_check(station.get_active_passenger_count() == 1, "estação de boss começa só com o boss")
	var boss: Passenger = null
	for child in station.get_node("Passengers").get_children():
		if child is Passenger:
			boss = child as Passenger
			break
	_check(boss != null and boss.is_boss == true, "passageiro de boss é instanciado com is_boss")
	if boss == null:
		main.queue_free()
		balance_ref.chance_critico = old_crit
		return
	_check(is_equal_approx(boss.hp_max, GameManager.get_passenger_hp_max(boss.data.cliques_base) * balance_ref.boss_hp_multiplier), "HP do boss = HP normal x20")
	_check(boss.bilhetes_recompensa == roundi(float(GameManager.get_ticket_reward(boss.data.bilhetes)) * balance_ref.boss_ticket_multiplier), "recompensa do boss = bilhetes x5")
	var guard: int = 0
	while not boss.is_queued_for_deletion() and boss.hp_atual > 0.0 and guard < 500:
		station.process_click_at(boss.global_position)
		guard += 1
	_check(boss.is_queued_for_deletion(), "boss é derrotado")
	await get_tree().process_frame
	var unlock_shown: bool = false
	for _attempt in 60:
		await get_tree().create_timer(0.05).timeout
		if tier_unlock.visible:
			unlock_shown = true
			break
	_check(unlock_shown, "tela 'Novo passageiro na plataforma!' aparece após vencer o boss")
	_check(GameManager.unlocked_tiers.has(2), "Tier 2 é desbloqueado ao vencer o boss da estação 10")
	_check(GameManager.line_station == 11 and GameManager.stations_completed == 10, "boss vencido avança linha e contagem")
	var unlock_title: Label = tier_unlock.get_node("Root/Center/Panel/Margin/VBox/Title") as Label
	var unlock_subtitle: Label = tier_unlock.get_node("Root/Center/Panel/Margin/VBox/Subtitle") as Label
	var unlock_passengers: Label = tier_unlock.get_node("Root/Center/Panel/Margin/VBox/PassengersLabel") as Label
	_check(unlock_title.text == "Novo passageiro na plataforma!", "título do desbloqueio correto")
	_check(unlock_subtitle.text.contains("Tier 2"), "subtítulo mostra Tier 2")
	_check(unlock_passengers.text.contains("Viajante"), "tela de desbloqueio lista passageiros do Tier 2")
	var continue_button: Button = tier_unlock.get_node("Root/Center/Panel/Margin/VBox/ContinueButton") as Button
	continue_button.pressed.emit()
	await get_tree().process_frame
	_check(tier_unlock.visible == false and station_summary.visible == true, "Continuar fecha desbloqueio e mostra o resumo")
	balance_ref.chance_critico = old_crit
	main.queue_free()
	await get_tree().process_frame


func _test_menu_reset() -> void:
	print("== Reset de progresso pelo menu ==")
	GameManager.reset_progress()
	SaveSystem.delete_save()
	GameManager.add_coins(100)
	GameManager.purchase_skill(GameManager.skills_by_id["raio_1"] as SkillData)
	GameManager.purchase_skill(GameManager.skills_by_id["inicio_1"] as SkillData)
	GameManager.add_tickets(2)
	GameManager.add_xp(120)
	GameManager.apply_passive(GameManager.passives_by_id["raio_foco_leve"] as PassiveData)
	_check(SaveSystem.has_save(), "progresso e save existem antes do reset")
	_check(GameManager.unlocked_skills.has("raio_1") and GameManager.unlocked_skills.has("inicio_1"), "habilidades desbloqueadas antes do reset")

	var menu_scene: PackedScene = load("res://scenes/MainMenu.tscn") as PackedScene
	var main_menu: MainMenu = menu_scene.instantiate() as MainMenu
	add_child(main_menu)
	await get_tree().process_frame
	var reset_button: Button = main_menu.get_node("Root/Center/Panel/Margin/VBox/ResetButton") as Button
	var reset_dialog: ConfirmationDialog = main_menu.get_node("ResetDialog") as ConfirmationDialog
	reset_button.pressed.emit()
	_check(reset_dialog.visible == true, "botão Reiniciar Progresso abre confirmação")
	reset_dialog.confirmed.emit()
	await get_tree().process_frame
	_check(GameManager.coins == 0 and GameManager.tickets == 0 and GameManager.xp == 0, "reset zera moedas, bilhetes e XP")
	_check(GameManager.level == 1 and GameManager.stations_completed == 0, "reset zera nível e estações")
	_check(GameManager.unlocked_skills.is_empty() and GameManager.bonus_raio == 0 and GameManager.bonus_inicio == 0, "reset apaga habilidades e bônus")
	_check(GameManager.active_passives.is_empty(), "reset apaga passivas da run")
	_check(GameManager.ticket_value == 5, "reset restaura ticket_value base")
	_check(SaveSystem.has_save() == false, "reset apaga o save")
	var coins_label: Label = main_menu.get_node("Root/Center/Panel/Margin/VBox/Stats/CoinsLabel") as Label
	_check(coins_label.text == "Moedas: 0", "menu exibe progresso zerado após o reset")
	main_menu.queue_free()
	await get_tree().process_frame
