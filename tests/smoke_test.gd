extends Node
## Teste de fumaça (smoke test) do TicketRush.
## Executa com:  godot --headless --path . res://tests/SmokeTest.tscn
## Cobre GameManager, SaveSystem, Station/Passenger, HUD e SkillTree.
## Atenção: usa (e apaga) o save real em user://save.json.

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	await _run_all()
	print("")
	print("SMOKE TEST: %d checks, %d falhas" % [_checks, _failures])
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
	_test_economy_and_xp()
	_test_skill_purchase_and_effects()
	_test_end_station_and_save()
	_test_load_restores_state()
	await _test_main_scene_integration()
	await _test_station_end_and_autosave()

	SaveSystem.delete_save()
	get_tree().paused = false


func _test_catalog() -> void:
	print("== Catálogo ==")
	_check(GameManager.skill_catalog.size() == 42, "catálogo deve ter 42 habilidades (6 categorias x 7 tiers)")
	_check(GameManager.skills_by_id.has("raio_1"), "raio_1 presente no catálogo")
	_check(GameManager.skills_by_id.has("xp_7"), "xp_7 presente no catálogo")
	_check(GameManager.get_category_order() == ["raio", "forca", "tempo", "valor", "spawn", "xp"], "ordem das categorias")
	_check(GameManager.get_skills_by_category("forca").size() == 7, "categoria forca tem 7 nós")
	_check(GameManager.get_skills_by_category("forca")[0].id == "forca_1", "nós ordenados por custo/tier")
	_check(GameManager.get_min_spawn_interval() == 0.4, "intervalo mínimo de spawn do balance.tres")
	_check(GameManager.ticket_value == 5, "ticket_value inicial = 5")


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

	for skill_id in ["valor_1", "tempo_1", "forca_1", "spawn_1", "xp_1"]:
		GameManager.purchase_skill(GameManager.skills_by_id[skill_id] as SkillData)
	_check(GameManager.ticket_value == 6, "valor_1: ticket_value 5 -> 6")
	_check(GameManager.bonus_tempo == 2.0, "tempo_1: +2s")
	_check(GameManager.bonus_forca == 1, "forca_1: +1 de força")
	_check(GameManager.bonus_spawn == 0.1, "spawn_1: -0,10s no intervalo")
	_check(GameManager.bonus_xp == 0.1, "xp_1: +10% de XP")
	_check(GameManager.get_cliques_necessarios(3) == 2, "força reduz cliques necessários (3 -> 2)")
	_check(GameManager.get_cliques_necessarios(1) == 1, "força nunca zera os cliques (mínimo 1)")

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
	_check(SaveSystem.has_save(), "auto-save criou user://save.json")

	var raw: Dictionary = SaveSystem.load_game()
	_check(raw.has("coins") and raw.has("tickets") and raw.has("xp") and raw.has("level"), "save contém coins/tickets/xp/level")
	_check(raw.has("unlocked_skills") and raw.has("stations_completed"), "save contém unlocked_skills/stations_completed")
	_check(int(raw.get("stations_completed", -1)) == 1, "save gravou estações completadas")
	var saved_unlocked: Array = raw.get("unlocked_skills", [])
	_check(saved_unlocked.has("raio_1") and saved_unlocked.has("xp_1"), "save gravou habilidades desbloqueadas")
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
	_check(GameManager.bonus_tempo == 2.0 and GameManager.bonus_forca == 1, "load reaplica tempo e força")
	_check(GameManager.stations_completed == 1, "load restaura estações completadas")
	_check(GameManager.is_skill_unlocked("raio_1") and GameManager.is_skill_unlocked("valor_1"), "load restaura habilidades")
	_check(GameManager.unlocked_skills.size() == 8, "8 habilidades restauradas")


func _test_main_scene_integration() -> void:
	print("== Integração Main/Station/HUD/SkillTree ==")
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

	_check(station != null and hud != null and skill_tree != null and train != null, "Main instancia Station, Train, HUD e SkillTree")
	_check(skill_tree.visible == false, "SkillTree começa oculta")
	_check(station.get_active_passenger_count() == 1, "estação começa com 1 passageiro")
	_check(is_equal_approx(station.tempo_total, 10.0), "duração base da estação = 10s")
	_check(is_equal_approx(station.get_effective_radius(), 150.0), "raio base de spawn = 150")
	_check(is_equal_approx(station.get_effective_spawn_interval(), 1.2), "intervalo base de spawn = 1,2s")

	var coins_label: Label = hud.get_node("Root/TopBar/Margin/Row/CoinsLabel") as Label
	var tickets_label: Label = hud.get_node("Root/TopBar/Margin/Row/TicketsLabel") as Label
	var xp_label: Label = hud.get_node("Root/TopBar/Margin/Row/XpLabel") as Label
	var level_label: Label = hud.get_node("Root/TopBar/Margin/Row/LevelLabel") as Label
	var timer_label: Label = hud.get_node("Root/TopBar/Margin/Row/StationTimer/VBox/TimerLabel") as Label
	_check(coins_label.text.begins_with("Moedas:"), "HUD exibe Moedas")
	_check(tickets_label.text.begins_with("Bilhetes:"), "HUD exibe Bilhetes")
	_check(xp_label.text.begins_with("XP:"), "HUD exibe XP")
	_check(level_label.text.begins_with("Nível:"), "HUD exibe Nível")
	_check(timer_label.text.begins_with("Timer:"), "HUD exibe Timer")

	# --- Clique em passageiro ---
	var passengers_root: Node2D = station.get_node("Passengers") as Node2D
	var passenger: Passenger = null
	for child in passengers_root.get_children():
		if child is Passenger:
			passenger = child as Passenger
			break
	_check(passenger != null, "passageiro instanciado dentro de Passengers")
	if passenger == null:
		return

	_check(passenger.cliques_restantes == GameManager.get_cliques_necessarios(passenger.data.cliques_base), "HP inicial do passageiro usa get_cliques_necessarios")
	var bilhetes_do_passageiro: int = passenger.data.bilhetes
	var cliques_para_derrubar: int = passenger.cliques_restantes
	var tickets_before: int = GameManager.tickets
	var xp_before: int = GameManager.xp

	# Simula um clique via input_event (botão esquerdo pressionado).
	var click_event: InputEventMouseButton = InputEventMouseButton.new()
	click_event.button_index = MOUSE_BUTTON_LEFT
	click_event.pressed = true
	passenger._on_input_event(passenger.get_viewport(), click_event, 0)
	_check(passenger.cliques_restantes == cliques_para_derrubar - 1, "input_event decrementa cliques_restantes")

	for _i in range(cliques_para_derrubar - 1):
		passenger.receber_clique()
	_check(passenger.is_queued_for_deletion(), "passageiro é liberado ao zerar os cliques")
	_check(GameManager.tickets == tickets_before + bilhetes_do_passageiro, "passenger_boarded soma bilhetes no GameManager")
	_check(GameManager.xp == xp_before + bilhetes_do_passageiro * 10, "embarque concede 10 XP por bilhete")
	_check(tickets_label.text == "Bilhetes: %d" % GameManager.tickets, "HUD atualiza Bilhetes em tempo real")
	_check(xp_label.text == "XP: %d / %d" % [GameManager.xp, GameManager.get_xp_para_proximo_nivel()], "HUD atualiza XP em tempo real")

	await get_tree().process_frame
	_check(station.get_active_passenger_count() == 0, "passageiro removido após embarque")

	# --- Árvore de habilidades (pausa + compra) ---
	GameManager.add_coins(20)
	GameManager.add_coins(0)
	skill_tree.open()
	_check(skill_tree.visible == true and get_tree().paused == true, "SkillTree.open exibe a tela e pausa o jogo")
	_check(skill_tree._nodes_by_id.size() == 42, "SkillTree monta 42 nós")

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

	skill_tree.close()
	_check(skill_tree.visible == false and get_tree().paused == false, "SkillTree.close retoma o jogo")

	# Com bônus de raio ativo, a estação passa a usar raio efetivo maior.
	_check(is_equal_approx(station.get_effective_radius(), 165.0), "raio efetivo da estação = 165 após raio_1")

	# --- Árvore de habilidades denega compra sem moedas (sem travar o jogo) ---
	GameManager.add_coins(40)
	skill_tree.open()
	node_raio_2.disabled = false
	node_raio_2.pressed.emit()  # custa 50, só há 40 -> negado
	_check(GameManager.is_skill_unlocked("raio_2") == false, "compra negada sem moedas")
	_check(GameManager.coins == 40, "moedas intactas após compra negada")
	skill_tree.close()

	main.queue_free()
	await get_tree().process_frame


func _test_station_end_and_autosave() -> void:
	print("== Fim de estação (integração) e auto-save ==")
	SaveSystem.delete_save()
	GameManager.reset_progress()
	var coins_before: int = GameManager.coins
	var completed_before: int = GameManager.stations_completed

	var main_scene: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main: Node = main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	var station: Station = main.get_node("Station") as Station
	station.duracao = 0.4
	_check(is_equal_approx(station.get_effective_duration(), 3.0), "duração mínima de 3s do balance.tres é respeitada")
	# Reduz o mínimo apenas neste teste para não esperar 3s reais.
	var balance_ref: BalanceData = GameManager.balance
	balance_ref.station_duration_min = 0.2
	station.start_station()
	await get_tree().process_frame

	# Derruba o primeiro passageiro para garantir bilhetes > 0.
	var passengers_root: Node2D = station.get_node("Passengers") as Node2D
	for child in passengers_root.get_children():
		if child is Passenger:
			var passenger: Passenger = child as Passenger
			while passenger.cliques_restantes > 0:
				passenger.receber_clique()
			break
	var tickets_esperados: int = GameManager.tickets
	_check(tickets_esperados > 0, "houve bilhetes antes do fim da estação")

	# Aguarda o fim da estação (0,4s) e o processamento do Main.
	await get_tree().create_timer(0.7).timeout
	_check(GameManager.stations_completed == completed_before + 1, "station_ended -> GameManager.end_station()")
	_check(GameManager.tickets == 0, "bilhetes zerados no fim da estação")
	_check(GameManager.coins == coins_before + tickets_esperados * 5, "moedas = bilhetes * 5")
	_check(GameManager.coins > 0, "moedas creditadas")
	_check(SaveSystem.has_save(), "auto-save gravado no fim da estação")
	var saved: Dictionary = SaveSystem.load_game()
	_check(int(saved.get("stations_completed", 0)) == 1, "save pós-estação contém stations_completed = 1")
	_check(int(saved.get("tickets", -1)) == 0, "save pós-estação contém tickets = 0")

	# Main inicia a próxima estação após RESTART_DELAY (0,75s): aguarda um passageiro surgir.
	var restarted: bool = false
	for _attempt in 40:
		await get_tree().create_timer(0.05).timeout
		if station.get_active_passenger_count() >= 1:
			restarted = true
			break
	_check(restarted, "próxima estação iniciou automaticamente")
	balance_ref.station_duration_min = 3.0
	main.queue_free()
	await get_tree().process_frame
