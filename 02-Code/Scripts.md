# Scripts - TicketRush Godot Implementation

## Autoloads

### `scripts/Settings.gd` (`Settings`)

- Player settings, separate from progress save: persisted in `user://settings.cfg` (ConfigFile), survive progress reset, applied on boot (`_ready` → `load_settings()` + `apply_all()`).
- Audio: `master_volume`/`music_volume`/`sfx_volume` (0–1) + `muted`; creates `Music`/`SFX` buses sending to `Master` if missing; Station players use the `SFX` bus.
- Window (desktop only; web/mobile/headless skip): `resolution_index` into `RESOLUTIONS` (960×540…2560×1440, centered), `fullscreen`, `vsync`, `fps_limit` (`Engine.max_fps`, 0 = unlimited).
- Visual: `particle_quality` (0/1/2 → ×0.35/×0.65/×1 via `scale_particle_amount()`), `reduce_animations`, `show_names`.
- Setters apply + save + emit `settings_changed`; `set_settings_path()`/`reset_settings_path()` isolate tests.

### `scripts/SaveSystem.gd` (`SaveSystem`)

- Persists and loads a `Dictionary` as JSON at `user://save.json` (default).
- Constants: `SAVE_PATH = "user://save.json"`, `SAVE_VERSION = 3`.
- Signals: `game_saved`, `game_loaded`.
- Atomic write: writes `save.json.tmp`, copies current primary to `save.json.bak`, then renames temp into place; falls back to loading `.bak` when primary is missing/corrupt.
- API: `set_save_path(path)`, `reset_save_path()`, `has_save()`, `has_backup()`, `get_backup_path()`, `get_temp_path()`, `backup_current()` (copies a valid primary to `.bak` before migration), `backup_before_reset()` (copies valid primary to `save.json.pre-reset.bak`, never read by `load_game`, kept by `delete_save`), `save_game(data)`, `load_game()`, `delete_save()` (removes primary/backup/temp).
- `save_game` adds `version = 3` and `saved_at` automatically. Smoke tests set `user://smoke_test_save.json` so the real save is never touched. Contains no gameplay rules.

### `scripts/GameManager.gd` (`GameManager`)

- Owns all player state:
  - Persistent: `coins`, `unlocked_skills`, `stations_completed`, `line_station`, `best_station`, `unlocked_tiers`, `tier_unlock_stations`, `pending_tier_unlocks`, `bosses_defeated`, `conductor_level`, `conductor_xp`, `special_points`, `prestige_count`, `seals`, `meta_upgrades`, `infinite_forca_level`, `respec_free_used`, `contracts`, `daily_contract_date`, `daily_contract_rerolled`, `contract_seq`, `album_counts`, `last_seen_at`, `pending_offline_tickets`.
  - Run-only: `tickets`, `xp`, `level`, `active_passives` (`id -> stacks`; rule cards max 1); reset by `start_run_state()` and `end_station()`.
  - Derived: `ticket_value`, `multiplicador_forca`, `bonus_raio`, `bonus_tempo`, `bonus_valor`, `bonus_spawn`, `bonus_inicio`, `bonus_xp`.
- Signals: `coins_changed`, `tickets_changed`, `xp_changed`, `level_changed`, `skills_changed`, `passives_changed`, `level_up_gained`, `tier_unlocked`, `conductor_changed`, `contracts_changed`, `album_changed`, `seals_changed`.
- Catalogs loaded in `_ready()` (supports `.remap`): `skill_catalog` (78 SkillData sorted indicators→line→rule), `passenger_catalog` (25), `passive_catalog` (36).
- Economy/run API: `add_tickets` (XP, contracts, Bilhete Premiado), `add_coins`, `spend_coins` (contract `spend`), `end_station(boss_won)`, `add_xp`, `get_xp_para_proximo_nivel(for_level)`, `start_run_state`, `get_passageiros_iniciais(base)`, `get_min_spawn_interval()`, `get_min_station_duration()`.
- Combat API: `get_click_power()` (Força × passives × punho_1/punho_4 × infinite), `get_click_power_with_skill(skill)`, `get_click_damage()`, `get_cliques_necessarios(base)`, `get_crit_chance()` (base + punho_2), `get_crit_multiplier()` (×4 with punho_6), `get_crit_ticket_bonus()`, `get_knockback_multiplier()` (punho_3 ×2, Mão Pesada ×3), `get_overkill_splash_ratio()` (punho_5/Mão Pesada 100%), `get_combo_bonus_per_stack()` / `get_combo_max_stacks()` (maestro_3), `get_auto_conductor_count()` (maestro_5 = 1, maestro_orquestra = 3), `get_hp_multiplier()` (×1.04 scaling + Plataforma Lotada ×1.3 + Turma ×0.6), `get_reward_multiplier()` (×1.01), `get_passenger_hp_max(base)`, `get_ticket_reward(base)` (income multipliers + Trem Expresso), `get_shiny_chance()` (0 before Nv. 8).
- Conductor API: `get_conductor_level_cap()` (20 + 5×prestige), `get_conductor_xp_required(for_level)` (`round(25×((lv+1)^1.7−lv^1.7))`), `add_conductor_xp(amount)` (levels, even-level +1 point, cap, contract refresh, emit).
- Tree v3 API: `get_skill_category_order()`, `get_branch_order()`, `get_category_order()`, `get_skills_by_category()`, `get_indicator_nodes()`, `get_line_nodes()`, `get_branch_nodes()`, `get_indicator_rank()`, `get_foundation_points(exclude, cap)`, `get_foundation_points_total()`, `_foundation_extra_met()`, `get_skill_lock_reason()` (Nv./Fundação/Requer/Boss/Capstone exclusivo/Custo/Pontos), `are_prerequisites_met()`, `can_purchase_skill()`, `purchase_skill()` (coins for indicator/line, points for rule; line unlocks tier; magnata_6 adds +1 Seal to active contracts; refresh contracts), `respec_ranks()` (first respec per prestige cycle is 100% via `respec_free_used`, then 90% of price paid; keeps rule/line), `get_infinite_forca_cost()`, `buy_infinite_forca()`.
- Passive API: `get_passive_bonus(category)`, `get_total_active_passives()`, `has_rule_node(id)`, `has_rule_card(id)`, `roll_passive_options(count, locked)` (unified rarity roll Normal/Rara/Épica/Lendária/Mítica with pity + mythic locks, then card; locked card returns on reroll), `apply_passive(passive)` (rule max 1 stack, forced duplicate = fragments; percentage stacks, epic diminishing), card album/fragments/pity persisted in save.
- Tier/line API: `is_tier_unlocked`, `get_highest_unlocked_tier`, `get_effective_tier_stage` (highest tier; after prestige stage by half thresholds), `get_tier_spawn_weights()` (5-float mix/ramp/re-ramp normalized to 1), `unlock_tier(tier)` (records unlock station + pending modal + signal), `take_pending_tier_unlocks()`, `is_boss_station()`, `get_boss_passenger_data()` (strongest of highest tier), `get_passenger_names_for_tier`, `find_passenger_by_name`.
- Contracts API: `can_use_contracts()` (Conductor lv4 or magnata_3), `get_max_contracts()` (3 or 4), `refresh_contracts_if_needed()` (keeps active contracts, rotates daily by date, emits), `_generate_contract(daily)`, `reroll_daily_contract()` (1×/day), `notify_contract_event(type, data)` (tracks/completes/replaces, pays coins + Conductor XP + seals; generated contracts include `recompensa_xp = max(3, 5 + floor(line/2))`, daily ×2). `unlock_tier()` refreshes contracts so new tiers enter the board-tier pool.
- Album/prestige/meta/offline API: `record_boarding(passenger)`, `can_use_album()` / `get_album_unlock_level()` (Nv. 8), `get_album_milestones_achieved()`, `is_album_complete()`, `get_album_income_multiplier()`, `get_tier_avg_tickets(tier)`, `get_stage_avg_tickets(stage)`, `get_tier_ticket_gain_percent(tier)`, `get_income_multiplier()`, `get_meta_level`, `get_meta_income_multiplier()`, `get_prestige_reward()`, `can_prestige()`, `prestige()`, `get_meta_upgrade_cost(key)`, `buy_meta_upgrade(key)`, `calculate_offline_tickets(elapsed_seconds)` (8h clamp, conductors only, tier/meta/Império multipliers), `collect_offline()` (tickets → coins at `ticket_value`).
- Save API: `get_save_data()` (updates `last_seen_at`), `save_game()`, `load_game()` (v3 restore, migration of v1/v2 fields and skills, inferred bosses/line nodes, offline calculation with bonuses recomputed first, auto-collect with Império), `reset_progress()`, `_emit_all()`.
- `purchase_skill()`, `respec_ranks()`, `buy_infinite_forca()`, `buy_meta_upgrade()`, `prestige()`, `collect_offline()`, `end_station()` auto-save.

## Data Resources

### `scripts/BalanceData.gd` (`BalanceData extends Resource`)

- Economy/XP: `ticket_value_base` (5), `xp_per_ticket` (10), `xp_base_per_level` (100), `xp_level_exponent` (1.0).
- Station: `spawn_interval_min` (0.4), `station_duration_min` (3.0), `hp_scale` (10), `escala_hp_por_estacao` (0.04), `escala_recompensa_por_estacao` (0.05).
- Tiers/bosses: `tier_mix` (25 floats), `tier_starting_share` (0.08), `tier_ramp_stations` (8), `tier_unlock_stations` ([10,20,30,40]), `boss_hp_multiplier` (20), `boss_ticket_multiplier` (5).
- Combat: `dano_base_clique` (10), `chance_critico` (0.05), `multiplicador_critico` (3), `combo_bonus_por_stack` (0.02), `combo_max_stacks` (25), `overkill_splash_ratio` (0.5).
- Conductor/tree: `conductor_level_cap` (20), `conductor_xp_base` (25), `conductor_xp_exponent` (1.7), `conductor_catchup_bonus` (0.5), `prestige_level_cap_increment` (5), `foundation_requirements` ([0,2,4,6,9,12,15,19,23,27]), `respec_refund_ratio` (0.8), `line_costs`, `line_required_levels`, `line_foundation_requirements`, `meta_upgrade_costs` ([1,2,3,5]).
- Branch/collection/offline: `auto_conductor_interval` (1.0), `golden_interval` (5.0), `golden_ticket_multiplier` (10), `shiny_chance` (0.005), `shiny_ticket_multiplier` (5), `album_milestones` ([100,1000]), `album_milestone_bonus` (0.01), `album_unlock_level` (8), `offline_cap_hours` (8), `offline_base_tickets_per_hour` (120), `offline_active_fraction` (0.25), `offline_tier_bonus` (0.25).

### `scripts/PassengerData.gd` (`PassengerData extends Resource`)

- `@export`: `nome`, `cliques_base`, `bilhetes`, `spawn_weight`, `tier`, `cor`, `sprite` (idle sheet), `walk_sprite` (walk/boarding sheet), `hurt_sprite` (damage sheet).

### `scripts/SkillData.gd` (`SkillData extends Resource`)

- `@export`: `id`, `nome`, `categoria`, `tipo` (`indicador`/`linha`/`regra`), `rank`, `nivel_requisito`, `fundacao_requisito`, `custo_pontos`, `ramo`, `tier_desbloqueado`, `payback_estacoes`, `exclusivo_grupo`, `custo`, `efeito_valor`, `pre_requisito`, `icone`, `descricao`.
- 78 resources in `resources/skills/*.tres`.

### `scripts/PassiveData.gd` (`PassiveData extends Resource`)

- `@export`: `id`, `nome`, `descricao`, `categoria`, `tipo` (`percentual`/`regra`), `raridade`, `peso`, `efeito_valor`, `icone`.
- 36 resources in `resources/passives/*.tres` (24 percentage across 5 rarities + 12 rule cards with rarity `regra`).

## Gameplay Scripts

### `scripts/Main.gd` (`Main`, attached to `scenes/Main.tscn`)

- Wires `MainMenu`, `StationBackground`, `Station`, `Train`, `HUD`, `SkillTree`, `PassiveChoice`, `StationSummary`, `TierUnlock`, and `OfflineCollection`.
- `_ready()` connects signals, shows main menu (and offline modal if `pending_offline_tickets > 0`).
- `start_run()` guards against doubles, clears pending level-ups/UI modals, calls `GameManager.start_run_state()`, applies the city background for `GameManager.line_station`, hides menu, shows station/HUD, plays train entrance, starts station. Time-train repeat also refreshes the background before preparing the next station.
- `_on_main_menu_skills_requested()` opens SkillTree only when not in a station; `_on_skill_tree_closed()` awaits `_show_pending_tier_unlocks()` then refreshes menu.
- `_show_pending_tier_unlocks()` takes pending tiers, shows each `TierUnlock` modal, awaits `continue_requested`, hides it.
- `_on_offline_collect_requested()` calls `GameManager.collect_offline()`, hides offline modal, refreshes menu.
- `_on_station_ended()` captures tickets/level/boss result, calls `GameManager.end_station(boss_won)`, updates HUD timer, waits `RETURN_TO_MENU_DELAY = 0.35`, awaits train exit tween (`TRAIN_LEAVE_DURATION = 0.6`), hides game nodes, awaits pending tier unlocks, shows `StationSummary`.
- Summary buttons call `start_run()` (**Próxima Estação**) or `_show_main_menu()` (**Menu Principal**).
- `_on_level_up_gained` queues levels; `_try_show_next_passive_choice` pauses tree and calls `PassiveChoice.show_choice(options, level)`; `_on_passive_selected` applies passive, updates station timers, hides modal, shows next queued or unpauses.
- Train positions: `TRAIN_TOP_POSITION = Vector2(640, 190)`, `TRAIN_HIDDEN_POSITION = Vector2(640, -240)`; entrance `0.5 s`.

### `scripts/CityBackgrounds.gd` (`CityBackgrounds`)

- Static catalog of the 4 CraftPix city backdrops (`CITY_TEXTURES`: `assets/sprites/backgrounds/city_1.png`–`city_4.png`), city names (`Distrito Neon`, `Vila Synth`, `Torre Ciano`, `Subúrbio Âmbar`), and `STATIONS_PER_CITY = 5`.
- `get_city_index(station_number)` = `int((max(0, station - 1)) / 5) % 4`; helpers `get_city_number`, `get_city_name`, `get_texture`, `get_station_in_city`, `get_city_count`. Changing `STATIONS_PER_CITY` changes how often the city rotates.

### `scripts/StationBackground.gd` (`StationBackground`, CanvasLayer in `scenes/Main.tscn`)

- Layer -10 behind gameplay; `Texture` TextureRect (cover-fit 1280×720, nearest filter) + `Tint` ColorRect dark overlay for contrast.
- `_ready()` calls `apply_station(GameManager.line_station)`; `apply_station(station_number)` switches the texture via `CityBackgrounds`; exposes `get_station_number()`, `get_city_index()`, `get_city_name()`, `get_current_texture()`.

### `scripts/Station.gd` (`Station`, attached to `scenes/Station.tscn`)

- Exports: `duracao = 12.0`, `raio_spawn = 300.0`, `intervalo_spawn = 1.2`, `passenger_scene`, `passageiros_disponiveis`, `passageiros_iniciais = 4`, `distancia_minima = 74.0`, `max_tentativas_spawn = 24`, `spawn_top_limit = 360.0`, `spawn_margin = 64.0`, `raio_acerto = 55.0`.
- Signals: `station_started`, `station_time_changed`, `station_ended`, `passenger_boarded`, `combo_changed`.
- Combat: `process_click_at(world_position)` computes radius, combo mult, click damage, Apito Final ×2, rolls crit (`get_crit_chance`, `get_crit_multiplier`), knockback strength, splash ratio; loops targets inside radius; Executor instant board at ≤30% max HP; applies damage; crit kill bonus tickets (punho_6 / Gorjeta Generosa); overkill splash without recursion; knockback survivors; increments combo (cap from GameManager) and Terremoto wave every 10 hits; contract events `hit`/`combo`; combo reset on empty click unless Combo Eterno (`regra_combo_eterno` or `maestro_6`).
- `_terremoto_wave(damage)` hits all passengers for click damage × combo mult.
- Effective values: duration `max(3.0, (12.0 + bonus_tempo) × (1 + passive_tempo) × 0.70^(regra_trem_expresso))`; spawn radius fixed 300; initial passengers `GameManager.get_passageiros_iniciais` (4 + Fluxo); hit radius `(55 + bonus_raio) × (1 + passive_raio)` (min 10); spawn interval `max(0.4, (1.2 - bonus_spawn) / (1 + passive_spawn) / 2^(plataforma_lotada) / 3^(hora_rush_last_5s))`.
- `start_station()` clears passengers, resets per-station state, starts timers, emits `station_started`/time, spawns boss or initial wave + VIP if `regra_vip_plataforma`.
- `_on_station_timer_timeout(force_end)` handles Segunda Chance once (+5 s) before ending; stop spawns, clear passengers, reset combo, play sound, emit `station_ended`; boss defeat calls `_finish_boss_station()` deferred with `force_end=true`.
- Spawn: `_pick_passenger_data()` rolls tier via `get_tier_spawn_weights()` then type by `spawn_weight`; `_spawn_boss()` strongest type of highest tier at `(0,40)`; `_spawn_passenger(allow_group_rule)` supports Turma da Escola groups of 4; `_spawn_golden_passenger()` from `_process_golden` every 5 s with `magnata_5`; `_spawn_passenger_with_data` configures Passenger flags, connects `passenger_boarded` to `GameManager.add_tickets` and `_on_passenger_boarded`, adds to `Passengers`.
- `_process_conductors(delta)` accumulates `delta × get_auto_conductor_count()` and calls `_auto_conductor_click()` every 1 s; picks target with highest `bilhetes_recompensa` and applies `get_click_damage()`.
- `_on_passenger_boarded`: records album, contract `board` event, marks boss defeated/deferred finish, Hora do Rush extra tickets, Domino neighbor damage (100 px, 30% max HP, non-recursive), plays sound, emits boarded signal, creates floating train connector tween.
- `_process` emits time, updates hit ring, runs conductors/golden timers; `_unhandled_input` handles left click/touch; `_find_spawn_position` / `_is_position_in_bounds` / `_is_position_free` enforce 300 px disc, lower-screen bounds, and 74 px spacing with 24 attempts.
- `Station.tscn` references all 25 passenger `.tres` resources; `Platform` uses a translucent dark fill (alpha 0.66) so the city background remains visible, and `prepare_station()` calls `_update_station_label()` to set `ESTAÇÃO N · CITY NAME` via `CityBackgrounds`.

### `scripts/Passenger.gd` (`Passenger`, attached to `scenes/Passenger.tscn`)

- Signals: `passenger_boarded(bilhetes)`.
- Flags: `is_boss`, `is_golden`, `is_shiny`.
- `_ready()` computes `hp_max = GameManager.get_passenger_hp_max(cliques_base)` (including rule HP modifiers), `bilhetes_recompensa = GameManager.get_ticket_reward(data.bilhetes)`; rolls shiny for non-boss/non-golden (`< get_shiny_chance()`); applies shiny ×5 and golden ×10; boss HP ×20, tickets ×5, scale 1.35×, `BOSS` prefix; applies visuals/colors/names.
- `receber_dano(dano, is_crit)` subtracts continuous damage, plays click feedback, triggers `_play_hurt_animation()` when HP remains, refreshes HP display, boards at 0 HP (`_entrar_no_trem` emits signal, disables input, switches to walk, frees).
- `aplicar_knockback(world_position, intensidade)` pulls passenger toward click center (`min(distance × 0.35, intensidade)`).
- `_process(delta)` runs the sprite state machine (`_advance_sprite_animation`: idle 12 fps / walk 24 fps while boarding or `_walking` / hurt 24 fps one-shot, frozen on idle frame 0 with reduce animations), idle bob, and `regra_ima_passageiros` drift toward viewport center (14 px/s).
- `_apply_data()` sets body color, idle/walk/hurt sheets (horizontal hframes from texture width / 100; linear filtering 1.0×), hides procedural feet when a sprite exists, fallback body badge, name/color.
- `receber_clique()` compatibility wrapper using `GameManager.get_click_damage()`.
- Input is centralized in `Station`.

### `scripts/Train.gd` (`Train`, attached to `scenes/Train.tscn`)

- Scene root `z_index = 100`; `Art` (offset `(0, -6)`) holds `Carriage` and `Locomotive` Sprite2Ds at 2× nearest, plus `DoorDouble`/`DoorSingle` Sprite2Ds (`hframes = 6`, 32×42 frames from `train_door_double.png`/`train_door_single.png`); `BoardingLabel` floats `+N bilhete(s)`.
- `open_doors()` / `close_doors(instant)` tween `_door_progress` (linearly mapped to the 6 door frames; base dur `0.38 s`), updated by `_set_doors(open_amount)`; `Station.PORTA_TREM = (440, 215)` aligns passenger boarding with the carriage double door.
- `enter_station(target_position, offscreen_position, duration = 0.5)`, `leave_station(offscreen_position, duration = 0.6)`, `notify_boarding(bilhetes)`.

## UI Scripts

### `scripts/MainMenu.gd` (`MainMenu`, attached to `scenes/MainMenu.tscn`)

- `scripts/MenuBackground.gd` (`MenuBackground`, on `Root/AnimatedBackground`) draws the CraftPix city backdrop for the next station (`get_background_texture()` via `CityBackgrounds`, cover-fit) plus a dark tint, rails and the CraftPix `train_carriage.png` + `train_locomotive.png` crossing in a 14 s loop at 2× nearest; `DoorDouble`/`DoorSingle` sheets draw frame 0–5 from `get_door_frame()` (5.2 s open/close cycle, stays closed with reduced animations). `MainMenu.refresh()` queues a redraw so the menu preview follows `line_station`.
- Signals: `start_game_requested`, `skills_requested`.
- Displays `Moedas`, `Condutor: Nv. X`, `Estações · Selos`, contracts list (`Contratos: desbloqueia no Nv. 4` or active with `[Diário]` and progress), reroll button, extra buttons (Álbum, Meta, Nova Linha, Força Infinita). Album button is disabled with `Álbum (Nv. 8)` until `GameManager.can_use_album()`; `show_album_for_tier(tier)` opens `AlbumPanel` highlighting a new tier.
- `refresh()` updates labels/buttons, refreshes visible AlbumPanel/MetaPanel, calls `GameManager.refresh_contracts_if_needed()` when contracts unlocked.
- Connected to `coins_changed`, `level_changed`, `contracts_changed`, `album_changed`, `seals_changed`, `conductor_changed`.
- Buttons emit start/skills, open Album/Meta/Settings panels, buy prestige/infinite/reroll. Progress reset lives in Settings (double confirmation); on `reset_requested`: `SaveSystem.backup_before_reset()` → `GameManager.reset_progress()` → `SaveSystem.delete_save()`, hides panels, refreshes. Settings are untouched.

### `scripts/SettingsPanel.gd` (`SettingsPanel`, attached to `scenes/UI/SettingsPanel.tscn`)

- Code-built UI (layer 60, `PROCESS_MODE_ALWAYS`): audio sliders + mute, desktop window (resolution/fullscreen/VSync/FPS; disabled with note off-desktop), particle quality, reduce animations, show names, danger zone with double-confirmation reset emitting `reset_requested`; `show_settings()`/`hide_settings()`/`show_status(text)`.
- Instanced in `MainMenu.tscn` and `Main.tscn` (pause overlay: Esc/P/HUD ❚❚ → Continuar/Configurações/Voltar ao Menu abandoning the station via `Station.abandon_station()`).

### `scripts/HUD.gd` (`HUD`, attached to `scenes/UI/HUD.tscn`)

- Connects to coins/tickets/xp/level/passives/conductor signals and refreshes labels: `Moedas`, `Bilhetes`, `XP: a / b`, `Nível`, `Passivas`, `Condutor: Nv. X`. Pause button emits `pause_requested`.
- `update_station_timer` forwards to `StationTimer`; `update_combo(stacks, bonus)` updates `Combo: +X% (Nx)`.

### `scripts/StationTimer.gd` (`StationTimer`, attached to `scenes/UI/StationTimer.tscn`)

- `set_time(remaining, total)` updates label, progress bar, and red warning under 3 s.

### `scripts/PassiveChoice.gd` (`PassiveChoice`, attached to `scenes/UI/PassiveChoice.tscn`)

- CanvasLayer 50, `process_mode = ALWAYS`, hidden until a level up.
- Visual cards 240×340 by rarity (`normal`/`rara`/`epica`/`lendaria`/`mitica`): frame, particles and sound per rarity, sequential flip reveal, hover lift, lock-1-card checkbox for reroll (+50%), pity/fragments info line; respects reduce-animations.
- `show_choice(options, new_level)` fills up to 3 cards; `hide_choice()` hides/clears; pressing emits `passive_selected(passive)`; reroll emits `reroll_requested(locked)`.

### `scripts/StationSummary.gd` (`StationSummary`, attached to `scenes/UI/StationSummary.tscn`)

- CanvasLayer 35 summary: title `Estação N concluída`, tickets, coins earned, run level, `Condutor: Nv. X (xp/req XP)`, total coins; signals `next_station_requested` / `menu_requested`.

### `scripts/TierUnlock.gd` (`TierUnlock`, attached to `scenes/UI/TierUnlock.tscn`)

- CanvasLayer 38 modal (`process_mode = ALWAYS`), `show_unlock(tier)` fills title "Novo passageiro na plataforma!", tier subtitle, 5 passenger names, emits `continue_requested` on **Continuar**.

### `scripts/AlbumPanel.gd` + `scenes/UI/AlbumPanel.tscn`

- `AlbumPanel extends Control`: shows per-tier header or `Tier N — ??? (bloqueado)`, passenger counts with `★` when milestones reached, creates summary line for shiny/milestones; `show_album()`, `show_album_for_tier(tier)` (adds `★ Novo Tier N desbloqueado! ★`), `hide_album()`, `refresh()`.

### `scripts/MetaPanel.gd` + `scenes/UI/MetaPanel.tscn`

- `MetaPanel extends Control`: 4 buttons (`renda`, `pontos`, `condutor`, `offline`) with level/cost text, `Selos` label, `show_panel()`/`hide_panel()`/`refresh()`; calls `GameManager.buy_meta_upgrade(key)` and refreshes.

### `scripts/OfflineCollection.gd` + `scenes/UI/OfflineCollection.tscn`

- CanvasLayer modal with reward label and `Coletar` button; `show_offline(tickets, coins)`, `hide_offline()`, emits `collect_requested`.

### `scripts/SkillTree.gd` (`SkillTree`, attached to `scenes/SkillTree.tscn`)

- Builds v3 layout: **Passageiros** line section first at the top (4 line nodes in cards with a silhouettes/names label showing `+% bilhetes/passageiro`), then indicator grid (5 categories × 10 ranks, 5 columns) and 3 branch columns (8 nodes each); 78 nodes stored in `_nodes_by_id`; `_line_silhouette_labels` refreshed on state changes.
- `open()` refreshes, shows, pauses tree; `close()` hides and resumes; emits `closed` from header close button.
- Header shows coins, Conductor Nv/XP/req, points; footer shows foundation total + per-indicator ranks and Respec button (disabled when no ranks; text `Respec (grátis)` when `respec_free_used` is false, else `Respec (90%)`). Respec calls `GameManager.respec_ranks()`.
- Purchase request calls `GameManager.purchase_skill`; failure plays node deny feedback; refreshes all nodes.

### `scripts/SkillNode.gd` (`SkillNode`, attached to `scenes/UI/SkillNode.tscn`)

- `setup(skill)`, `refresh_skill(unlocked)` (compat `refresh_state`): unlocked green/disabled; otherwise uses `can_purchase_skill` and `get_skill_lock_reason` for 4 lock visuals (Nv./Fundação/Requer/Boss/Capstone; Custo/Pontos red when unaffordable; gold buyable).
- Force tooltips show before→after click counts for Comum/Elite using actual scaled HP; indicator tooltips show Rank/Nv./Fundação; line tooltips show `Tier N: +X% bilhetes/passageiro`, the 5 new passengers as `???` silhouettes while locked (names after unlock), and lock reason; rule tooltips show branch/points/level; payback shown when >0; status line when locked.
- Emits `purchase_requested(skill)`; `play_deny_feedback()` flashes red.

## Tests

### `tests/smoke_test.gd` + `tests/SmokeTest.tscn`

Run with:

```bash
godot --headless --path . res://tests/SmokeTest.tscn
```

Coverage (**462 checks, 0 failures**, isolated save path `user://smoke_test_save.json`):

- **Catalog/data**: 109 skill nodes (75 indicators + 4 line + 30 rule), category order `forca/raio/tempo/valor/fluxo`, indicator rank 10, line/branch/capstone presence, formula prices (Força I 20, Raio I 25, Linha Regular 300/Nv5/fundação6), staggered gates, mastery XV, contract/offline caps, reroll, infinite all indicators, coin sinks, migration, 25 passengers in 5 tiers of 5 with 25 unique sprites and idle/walk/hurt sheets, 36 passives (12 rule cards), rarities, minimum spawn interval/duration, base ticket value.
- **City backgrounds**: 4 distinct CraftPix textures, 5 stations per city, station→city mapping (1–5/6–10/11–15/16–20), cycle reset at station 21, station-in-city helper, distinct city names.
- **Economy/combat/scaling**: tickets/coins/spend, XP/levels without XP category, click needs, HP scale ×10, base damage 10, crit 5% ×3, splash 50%, combo +2%/25, ×1.04 HP/×1.01 rewards.
- **Conductor**: starts Nv.1/cap20, curve requirement, level up, even-level point, cap at 20 (10 points).
- **Tree v3 gates/rules/respec**: no coins denial, Força I cost/effect, level lock then foundation lock, Raio/Fluxo effects, foundation release, multiplicative ranks, breakpoints, rule branch purchases (Punho I–VI + Terremoto), stats/crit/knockback/splash effects, capstone exclusivity, line node boss/level/foundation/coins requirements, pending tier unlock modal queue, free first respec (100%) and paid second respec (90%), rule/line preservation, infinite upgrade cost progression/effect.
- **Branch effects**: Maestro nodes (Raio I/II +40 px, Cadência -0.15 s, Combo +4%/50 cap, 1 auto conductor, Hora do Rush vs Orquestra exclusivity and 3 conductors), Magnata nodes (Valor +3, XP +25%, 4 contract slots early, Contratos Pagam Selo updates active contracts, golden passenger, Império vs Colecionador exclusivity).
- **Save atomic/backup/migration**: atomic temp cleanup, `.bak` creation, load primary, corrupt primary fallback, pre-migration backup snapshot, legacy save migration (XP refund, skill mapping, tiers/bosses/line nodes, line/best estimate, Conductor estimate, steady-state weights).
- **Tiers/ramp**: new save Tier 1 only, ramp at 0/2/8 stations, locked tiers zero, all 5 stage mixes sum 100% and T1 declines monotonically.
- **Line/boss rules**: station 10 boss, loss back 5 + record kept + no tier unlock, win records boss + advances, tier only via line purchase.
- **Rule cards/splash**: 3 distinct options, ≤1 percentage + ≥2 rules, rule applies once/no stack/removed from pool, Trem Expresso ×2 tickets, Plataforma Lotada HP +30%, Mão Pesada knockback ×3/splash 100%, Bilhete Premiado level bonus, real Station overkill splash 50% on neighbor without recursion.
- **Contracts/prestige/album/offline**: locked before Nv4, 3 active incl. daily, no locked tier requested, daily reroll once, completion pays coins+Seals+Conductor XP and replaces slot; generated contracts carry `recompensa_xp`; album/shiny locked before Nv8 and unlocked at Nv8; album counts/milestone bonus/complete+1.5; shiny forced ×5 tickets at Nv8; offline conductors required, 0/negative elapsed, 1h/8h/24h cap, collect converts to coins and clears; load from old timestamp creates pending; prestige requirement/reward/reset/keeps/cap+5/points/re-ramp and resets `respec_free_used`; meta renda/pontos/offline purchases and effects, meta pontos persists through another prestige.
- **Main integration**: menu-first flow, labels (Moedas/Condutor/Estações/Selos, contracts locked Nv4, album button locked at Nv8), station background layer < 0 with city 1 texture, translucent platform, station label number/city, menu city backdrop, skills tree opens/pauses, 78 nodes, Passageiros section first at top with silhouettes label, line tooltip `% bilhetes/passageiro` + `???`, tooltip breakpoints/payback, purchase raio_1 and foundation updates, close resumes, forca_1/fluxo_1 effects, radii/initial wave, start run (12 s base duration), train z/entrance, passenger bounds/sprite/badge/HP, idle 18-frame sheet + hidden procedural feet, empty click/miss combo, damage, hurt 12-frame animation, combo HUD, knockback, floating number, crit ×3, boarding tickets/XP/HUD, walk 24-frame boarding animation, level-up passive choice (3 cards, pause, selection, bonuses, HUD), passives radius/time effects; station end summary, coin conversion, counters, save v3 fields, Conductor XP, hidden elements, train hidden, summary labels, next station (station 6) switches background/label to city 2, resets run/preserves progress; boss flow (boss stats/kill, boss record/line advance/no auto tier, line purchase unlock, TierUnlock modal content/continue, album auto-opens highlighting new tier at Nv9 in test); menu reset confirmation wipes everything and deletes save.

## Tools

- `tools/gen_resources.py`: regenerates `resources/balance.tres` (all v3 coefficients), 25 passenger resources (referencing `<id>_{idle,walk,hurt}.png` and `PASSENGER_TIERS`), 78 skill resources (5×10 indicators with price/foundation/level/payback; 4 line nodes; 24 rule nodes with prerequisites and exclusive groups), and 36 passive resources (24 percentage + 12 rule cards). Removes stale skill `.tres` files before generating.
- `tools/build_passenger_sprites.gd`: Godot headless generator that builds the 25×3 passenger sheets (`<id>_idle.png` 18 frames, `<id>_walk.png` 24, `<id>_hurt.png` 12; 100×100 frames, square crop from 900×900) from the CraftPix chibi packs in `temp/` (ignored by Git), mapping each passenger to a unique character variant.
- `tools/gen_assets.py`: regenerates skill/indicator SVG icons (including `skill_fluxo.svg`), legacy passenger SVGs, and WAV audio files. Passenger animation sheets and train PNGs live in `assets/sprites/`.
- `scripts/sim.py`: Python balance simulation reading the real resources; models continuous HP/damage, 12 s base station timing, crit, combo, knockback, splash, Terremoto/Executor, 24 percentage passives + 12 rule cards, branch rules/capstones, auto conductors, golden/VIP/shiny, contracts + Conductor XP, tier mix/ramp/re-ramp, bosses/line, Conductor curve/points, indicators/ranks/foundation/line nodes, infinite upgrade, prestige/Seals/meta, album milestones, offline calculation, and acceptance metrics (boss/level-cap/prestige times, cycle 2 ratio, income drop, boarded %, ranks, payback); `--prestiges` default 1; scenarios `atual`, `custos_2x`, `ajuste`.

## Engine and CI Notes

- Project targets **Godot 4.3 stable** (`config/features=PackedStringArray("4.3", "GL Compatibility")`).
- `.github/workflows/ci.yml` imports the project, fails on `SCRIPT ERROR`/parse/resource errors, runs a 5-frame startup check, and runs the smoke test.
- `.github/workflows/release.yml` runs CI, exports the `Web` preset from `export_presets.cfg` to `build/`, and deploys to `gh-pages`.
- `temp/` is ignored by Git and must not be committed.
