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
- Derived bonuses: `bonus_forca`, `bonus_raio`, `bonus_tempo`, `bonus_valor`, `bonus_spawn`, `bonus_xp`.
- Signals: `coins_changed(value)`, `tickets_changed(value)`, `xp_changed(value)`, `level_changed(value)`, `skills_changed()`.
- Loads `resources/balance.tres` and `resources/skills/*.tres` in `_ready()` (supports `.remap` files in exported builds).
- Economy API: `add_tickets`, `add_coins`, `spend_coins`, `end_station`, `add_xp`, `get_xp_para_proximo_nivel`.
- Skill API: `get_category_order`, `get_skills_by_category`, `is_skill_unlocked`, `are_prerequisites_met`, `can_purchase_skill`, `purchase_skill`, plus bonus recomputation.
- Save API: `get_save_data`, `save_game`, `load_game`, `reset_progress`.
- `purchase_skill()` and `end_station()` auto-save.

## Data Resources

### `scripts/BalanceData.gd` (`BalanceData extends Resource`)

- `@export`: `ticket_value_base`, `xp_per_ticket`, `xp_base_per_level`, `xp_level_exponent`, `spawn_interval_min`, `station_duration_min`.

### `scripts/PassengerData.gd` (`PassengerData extends Resource`)

- `@export`: `nome`, `cliques_base`, `bilhetes`, `spawn_weight`, `cor`, `sprite`.

### `scripts/SkillData.gd` (`SkillData extends Resource`)

- `@export`: `id`, `nome`, `categoria`, `custo`, `efeito_valor`, `pre_requisito`, `icone`, `descricao`.

## Gameplay Scripts

### `scripts/Main.gd` (`Main`, attached to `scenes/Main.tscn`)

- Wires signals from `Station` and `HUD`.
- Starts the first station in `_ready()`.
- `station_ended` -> `GameManager.end_station()`, resets timer HUD, waits `RESTART_DELAY = 0.75`, starts the next station.
- Provides helpers `start_new_game()`, `toggle_skill_tree()`, `pause_game(paused)`, and `_reset_progress()`.

### `scripts/Station.gd` (`Station`, attached to `scenes/Station.tscn`)

- Exports: `duracao = 10.0`, `raio_spawn = 150.0`, `intervalo_spawn = 1.2`, `passenger_scene`, `passageiros_disponiveis`, `distancia_minima = 74.0`, `max_tentativas_spawn = 24`.
- Signals: `station_started(total)`, `station_time_changed(remaining, total)`, `station_ended`, `passenger_boarded(bilhetes, global_position)`.
- Effective values: duration `max(3.0, duracao + bonus_tempo)`, radius `max(10.0, raio_spawn + bonus_raio)`, interval `max(0.4, intervalo_spawn - bonus_spawn)`.
- Weighted passenger selection, uniform disc positioning with minimum distance, first spawn immediately on station start.
- Connects spawned passenger `passenger_boarded` to `GameManager.add_tickets`; handles click/board/station-end audio.
- `Station.tscn` references all 25 passenger `.tres` resources.

### `scripts/Passenger.gd` (`Passenger`, attached to `scenes/Passenger.tscn`)

- Signals: `passenger_boarded(bilhetes)`, `passenger_clicked`.
- Receives `data: PassengerData` before entering the tree; `_ready()` applies `GameManager.get_cliques_necessarios(data.cliques_base)`.
- Handles mouse/touch input, decrements `cliques_restantes`, updates the HP label, plays scale tween and particle bursts.
- On zero clicks, emits `passenger_boarded` and calls `queue_free()`.

### `scripts/Train.gd` (`Train`, attached to `scenes/Train.tscn`)

- `notify_boarding(bilhetes)` animates a bump on the train art and a rising `+N bilhete(s)` label.

## UI Scripts

### `scripts/HUD.gd` (`HUD`, attached to `scenes/UI/HUD.tscn`)

- Connects to `GameManager` state signals and refreshes labels.
- Emits `skill_tree_requested` from the **Habilidades** button.
- `update_station_timer(remaining, total)` forwards time to `StationTimer`.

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

Coverage (97 checks, 0 failures):

- Skill catalog: 42 nodes, category order, tier ordering, default balance values.
- Economy and XP: tickets, coins, spending, level curve, click requirements.
- Skills: purchase validation, prerequisites, bonuses, XP bonus, effective values.
- Station end and save: coin conversion, counters, JSON fields, timestamp.
- Load: state restoration, bonus recomputation, unlocked skills.
- Main integration: scene wiring, HUD labels, passenger input/boarding, skill tree pause/purchase/deny, station restart, auto-save.

The smoke test uses and deletes the real `user://save.json`.

## Tools

- `tools/gen_resources.py`: regenerates `resources/balance.tres`, 25 passenger resources, and 42 skill resources from structured data.
- `tools/gen_assets.py`: regenerates SVG icons and WAV audio files.
- `scripts/sim.py`: Python balance simulation reading the real resources; scenarios `atual`, `custos_2x`, `ajuste`.

## Engine and CI Notes

- Project targets **Godot 4.3 stable** (`config/features=PackedStringArray("4.3", "GL Compatibility")`).
- `.github/workflows/ci.yml` imports the project, fails on `SCRIPT ERROR`/parse/resource errors, runs a 5-frame startup check, and runs the smoke test.
- `.github/workflows/release.yml` runs CI, exports the `Web` preset from `export_presets.cfg` to `build/`, and deploys to `gh-pages`.
