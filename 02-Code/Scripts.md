# Scripts - TicketRush Godot Implementation

## Autoloads

### `scripts/SaveSystem.gd` (`SaveSystem`)

- Persists and loads a `Dictionary` as JSON at `user://save.json`.
- Constants: `SAVE_PATH = "user://save.json"`, `SAVE_VERSION = 1`.
- Signals: `game_saved`, `game_loaded`.
- API: `has_save() -> bool`, `save_game(data: Dictionary) -> bool`, `load_game() -> Dictionary`, `delete_save() -> bool`.
- Adds `version` and `saved_at` metadata when saving; returns an empty dictionary for missing/invalid files. Contains no gameplay rules.

### `scripts/GameManager.gd` (`GameManager`)

- Owns player state: `coins`, `tickets`, `xp`, `level`, `stations_completed`, `ticket_value`, `unlocked_skills`.
- Run-only state: `xp`, `level`, `tickets`, `active_passives` (id -> stacks); resets at start and end of every station.
- Derived bonuses: `bonus_forca` (fraction click power), `bonus_raio`, `bonus_tempo`, `bonus_valor`, `bonus_spawn`, `bonus_inicio`, `bonus_xp`.
- Signals: `coins_changed(value)`, `tickets_changed(value)`, `xp_changed(value)`, `level_changed(value)`, `skills_changed()`, `passives_changed()`, `level_up_gained(new_level)`.
- Loads `resources/balance.tres`, `resources/skills/*.tres`, and `resources/passives/*.tres` in `_ready()` (supports `.remap` files in exported builds).
- Economy API: `add_tickets`, `add_coins`, `spend_coins`, `end_station`, `add_xp`, `get_xp_para_proximo_nivel`, `get_passageiros_iniciais(base)`, `start_run_state`.
- Force API: `get_click_power()` and `get_cliques_necessarios(base)` using `ceil(base / (1 + bonus_forca + passive_forca))`.
- Passive API: `get_passive_bonus(category)`, `get_total_active_passives()`, `roll_passive_options(count=3)`, `apply_passive(passive)`.
- Skill API: `get_category_order`, `get_skills_by_category`, `is_skill_unlocked`, `are_prerequisites_met`, `can_purchase_skill`, `purchase_skill`, plus bonus recomputation.
- Save API: `get_save_data`, `save_game`, `load_game`, `reset_progress`. Persistent: coins, unlocked skills, stations; XP/level/tickets/passives load zeroed.
- `purchase_skill()` and `end_station()` auto-save.

## Data Resources

### `scripts/BalanceData.gd` (`BalanceData extends Resource`)

- `@export`: `ticket_value_base`, `xp_per_ticket`, `xp_base_per_level`, `xp_level_exponent`, `spawn_interval_min`, `station_duration_min`.

### `scripts/PassengerData.gd` (`PassengerData extends Resource`)

- `@export`: `nome`, `cliques_base`, `bilhetes`, `spawn_weight`, `cor`, `sprite`.

### `scripts/SkillData.gd` (`SkillData extends Resource`)

- `@export`: `id`, `nome`, `categoria`, `custo`, `efeito_valor`, `pre_requisito`, `icone`, `descricao`.

### `scripts/PassiveData.gd` (`PassiveData extends Resource`)

- `@export`: `id`, `nome`, `descricao`, `categoria`, `raridade`, `peso`, `efeito_valor`, `icone`.
- 24 passive resources live in `resources/passives/*.tres` (5 rarities: comum, incomum, raro, epico, lendario).

## Gameplay Scripts

### `scripts/Main.gd` (`Main`, attached to `scenes/Main.tscn`)

- Wires signals from `MainMenu`, `Station`, `Train`, `HUD`, and `SkillTree`.
- Starts on the main menu with station/train/HUD hidden.
- `start_run()` clears pending level-ups/choice UI, calls `GameManager.start_run_state()` (resets XP/level/tickets/passives), hides the menu, shows station/HUD, plays the train entrance tween, and starts a station while preserving coins/permanent skills.
- `_on_main_menu_start_requested()` -> `start_run()`; `_on_main_menu_skills_requested()` opens the skill tree only while not in a station.
- `GameManager.level_up_gained` queues levels; `_try_show_next_passive_choice()` pauses the tree and calls `_passive_choice.show_choice(options, level)`; `_on_passive_selected()` applies the passive and either shows the next queued choice or unpauses.
- `station_ended` -> `GameManager.end_station()` (which resets run XP/level/tickets/passives and saves), resets timer HUD, waits `RETURN_TO_MENU_DELAY = 0.35`, plays the train exit tween (`TRAIN_LEAVE_DURATION = 0.6`), then returns to the menu.
- Train positions: `TRAIN_TOP_POSITION = Vector2(640, 190)`, `TRAIN_HIDDEN_POSITION = Vector2(640, -240)`; entrance duration `0.5 s`.
- `_show_main_menu()` restores hidden/visible flags and refreshes menu labels.

### `scripts/Station.gd` (`Station`, attached to `scenes/Station.tscn`)

- Exports: `duracao = 10.0`, `raio_spawn = 300.0`, `intervalo_spawn = 1.2`, `passenger_scene`, `passageiros_disponiveis`, `passageiros_iniciais = 4`, `distancia_minima = 74.0`, `max_tentativas_spawn = 24`, `spawn_top_limit = 360.0`, `spawn_margin = 64.0`, `raio_acerto = 55.0`.
- Signals: `station_started(total)`, `station_time_changed(remaining, total)`, `station_ended`, `passenger_boarded(bilhetes, global_position)`.
- Effective values: duration `max(3.0, (duracao + bonus_tempo) * (1 + passive_tempo))`, spawn radius `max(10.0, raio_spawn)` (fixed 300), hit radius `max(10.0, (raio_acerto + bonus_raio) * (1 + passive_raio))`, interval `max(0.4, (intervalo_spawn - bonus_spawn) / (1 + passive_spawn))`, initial passengers `GameManager.get_passageiros_iniciais(passageiros_iniciais)` (`4 + bonus_inicio`).
- `start_station()` spawns the initial wave of `get_effective_initial_passengers()` passengers immediately.
- `_find_spawn_position()` uses `_is_position_in_bounds()` to keep passengers inside the visible lower region (`y >= spawn_top_limit`, margins from viewport edges) below the train.
- `_unhandled_input()` handles left mouse/touch presses and calls `process_click_at(world_position)`.
- `process_click_at()` hits every active passenger within `get_effective_hit_radius()` once, emits click sound if any hit.
- Visible `HitRing` (`Line2D`) follows the mouse cursor and displays the effective hit radius.
- Weighted passenger selection, uniform disc positioning with minimum distance.
- Connects spawned passenger `passenger_boarded` to `GameManager.add_tickets`; handles click/board/station-end audio.
- `Station.tscn` references all 25 passenger `.tres` resources.

### `scripts/Passenger.gd` (`Passenger`, attached to `scenes/Passenger.tscn`)

- Signals: `passenger_boarded(bilhetes)`.
- Receives `data: PassengerData` before entering the tree; `_ready()` applies `GameManager.get_cliques_necessarios(data.cliques_base)`.
- `receber_clique()` decrements `cliques_restantes`, updates the HP label, plays scale tween and particle bursts.
- On zero clicks, emits `passenger_boarded` and calls `queue_free()`.
- `_apply_data()` shows the character `Sprite2D` (nearest filtering, `1.9x` scale) while keeping the colored `Polygon2D` body visible as a badge; sprites come from `assets/sprites/passengers/*.png`.
- Input is centralized in `Station`, not handled per-passenger.

### `scripts/Train.gd` (`Train`, attached to `scenes/Train.tscn`)

- Scene root uses `z_index = 100`, keeping the train above station/passengers/effects.
- `Art` is a `Sprite2D` using `assets/sprites/train.png` (46x26 pixel-art locomotive) at `5x` scale with nearest filtering; `BoardingLabel` is centered above it.
- `enter_station(target_position, offscreen_position, duration = 0.5)` moves the train down from above the screen.
- `leave_station(offscreen_position, duration = 0.6)` moves the train up off-screen.
- `notify_boarding(bilhetes)` animates a bump on the train art and a rising `+N bilhete(s)` label.

## UI Scripts

### `scripts/MainMenu.gd` (`MainMenu`, attached to `scenes/MainMenu.tscn`)

- Signals: `start_game_requested`, `skills_requested`.
- Displays current **Moedas**, **Nível**, and **Estações** from `GameManager`.
- `refresh()` updates labels; connected to `coins_changed`/`level_changed`.
- **Iniciar Jogo** and **Habilidades** buttons emit the corresponding signals.
- **Reiniciar Progresso** opens a `ConfirmationDialog`; confirming calls `GameManager.reset_progress()` and `SaveSystem.delete_save()`, then refreshes the labels.

### `scripts/HUD.gd` (`HUD`, attached to `scenes/UI/HUD.tscn`)

- Connects to `GameManager` state signals and refreshes coins, tickets, XP, level, and passive-stack count labels.
- `update_station_timer(remaining, total)` forwards time to `StationTimer`.
- Visible only during a station; has no skills button.

### `scripts/PassiveChoice.gd` (`PassiveChoice`, attached to `scenes/UI/PassiveChoice.tscn`)

- CanvasLayer 50 with `process_mode = ALWAYS`, hidden until a level up occurs.
- `show_choice(options, new_level)` shows 3 cards with rarity label, passive name, description, and rarity color.
- `hide_choice()` hides the modal; pressing a card emits `passive_selected(passive)`.

### `scripts/StationTimer.gd` (`StationTimer`, attached to `scenes/UI/StationTimer.tscn`)

- `set_time(remaining, total)` updates the `Timer: X.Xs` label, progress bar, and red alert state under 3 seconds.

### `scripts/SkillTree.gd` (`SkillTree`, attached to `scenes/SkillTree.tscn`)

- Builds a 6-column grid (categories x tiers) from `GameManager` data.
- Opening pauses the scene tree; closing resumes it.
- Handles purchase requests, coin display, state refresh, and deny feedback.
- Signal: `closed`.

### `scripts/SkillNode.gd` (`SkillNode`, attached to `scenes/UI/SkillNode.tscn`)

- `setup(skill)` fills name/icon/tooltip.
- `refresh_state(unlocked, prerequisites_met, can_afford)` updates disabled state, colors, and cost text.
- Emits `purchase_requested(skill)` on press; `play_deny_feedback()` flashes red.

## Tests

### `tests/smoke_test.gd` + `tests/SmokeTest.tscn`

Run with:

```bash
godot --headless --path . res://tests/SmokeTest.tscn
```

Coverage (171 checks, 0 failures):

- Skill catalog: 49 nodes across 7 categories, category order, tier ordering, default balance values.
- Passive catalog: 24 passives, 5 rarities, low Time weights, 3 distinct weighted options, stacking, bonus sums, run reset.
- Economy and XP: tickets, coins, spending, level curve, click requirements.
- Skills: purchase validation, prerequisites, bonuses, XP bonus, effective values, Force 10%/20% tiers (1.5x example: 3 -> 2 clicks).
- Station end and save: coin conversion, counters, JSON fields, timestamp.
- Load: state restoration, bonus recomputation, unlocked skills.
- Main integration: menu-first flow, menu skills/purchase/deny, hidden game state, start run, train sprite/z-order and entrance to top, initial wave of 5 (4 base + 1 Start), spawn bounds in the lower screen area, character sprite and body badge on passengers, cursor hit-radius click (hit and miss), Force click power at spawn, HUD updates (including Passivas), passenger boarding, level-up passive modal (pause, 3 visible cards, selection, resume, Effects on radius/duration), return to menu after station end, run state reset, train hidden above screen, progress preservation on next run, auto-save.
- Progress reset: confirmation dialog, zeroing coins/tickets/XP/level/stations/skills/bonuses, restoring base ticket value, deleting the save, and refreshing the menu.

The smoke test uses and deletes the real `user://save.json`.

## Tools

- `tools/gen_resources.py`: regenerates `resources/balance.tres`, 25 passenger resources (with `PASSENGER_SPRITES` choosing `assets/sprites/passengers/*.png`), 49 skill resources (with per-tier Force overrides), and 24 passive resources from structured data.
- `tools/gen_assets.py`: regenerates skill SVG icons, legacy passenger SVGs, and WAV audio files. Character and train PNGs live in `assets/sprites/`.
- `scripts/sim.py`: Python balance simulation reading the real resources; scenarios `atual`, `custos_2x`, `ajuste` (fixed 300 px spawn disc clipped to the lower region, initial wave modeled; cursor multi-hit not modeled).

## Engine and CI Notes

- Project targets **Godot 4.3 stable** (`config/features=PackedStringArray("4.3", "GL Compatibility")`).
- `.github/workflows/ci.yml` imports the project, fails on `SCRIPT ERROR`/parse/resource errors, runs a 5-frame startup check, and runs the smoke test.
- `.github/workflows/release.yml` runs CI, exports the `Web` preset from `export_presets.cfg` to `build/`, and deploys to `gh-pages`.
