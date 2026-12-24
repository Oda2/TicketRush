# Mechanics - TicketRush Core Gameplay

## Core Game Loop

1. **Main menu**: the game opens on the main menu with **Iniciar Jogo**, **Habilidades**, and **Reiniciar Progresso** (plus current coins, level, and completed stations).
2. **Station starts**: pressing **Iniciar Jogo** shows the station/HUD and starts the station timer with the effective duration (`10 s` base, modified by Time skills, minimum `3 s`). The train enters from above the screen to the top position.
3. **Passengers spawn**: an initial wave of `4 + bonus_inicio` passengers spawns immediately; further passengers spawn at the effective interval within the bottom spawn area.
4. **Player clicks**: the cursor has a circular hit radius; clicking/tapping hits every passenger inside that radius once (minimum 1 click per passenger due to Force bonus formula).
5. **Passenger boards**: when clicks reach 0, the passenger emits `passenger_boarded`, grants tickets and XP, plays feedback effects, and is removed.
6. **Station ends**: when the timer expires, remaining passengers are removed without reward and `station_ended` is emitted.
7. **Coins convert and save**: `GameManager.end_station()` converts `tickets * ticket_value` into coins, increments `stations_completed`, and auto-saves.
8. **Return to menu**: the train leaves upward off-screen and `Main` returns to the main menu. Coins, XP, level, completed stations, and unlocked skills are preserved. The player can buy skills and start another station.

## Detailed Systems

### Clicking, Force, and Ray

- **Hit radius (Ray)**: base `raio_acerto = 55 px`; effective radius is `max(10.0, raio_acerto + bonus_raio)`. Each Ray skill node adds `+15 px` (full category: `+105 px`, total `160 px`).
- A visible ring (`HitRing`) follows the mouse cursor and shows the current hit radius.
- Every left click or touch press calls `Station.process_click_at(world_position)`, which gives one click to every active passenger whose center is within the hit radius. Multiple passengers inside the same ring are hit in the same click.
- **Force**: formula `cliques_necessarios = max(1, cliques_base - bonus_forca)`, applied when the passenger spawns. Each Force skill node adds 1 to `bonus_forca` (maximum 7), but required clicks never fall below 1.
- Each hit triggers a quick scale tween and a small particle burst; defeat triggers a larger particle burst. The click sound plays once per click that hits at least one passenger.
- Touch positions are converted through the inverse canvas transform; mouse clicks use the global mouse position.
- Input is handled by `Station._unhandled_input()` so UI buttons (menus, skill tree) consume their own clicks.

### Tickets and Coins

- Base ticket value: `ticket_value_base = 5` coins.
- Effective ticket value: `ticket_value = ticket_value_base + bonus_valor`.
- Each Value skill node adds 1 coin per ticket.
- End of station: `coins_earned = tickets * ticket_value`; tickets reset to 0.
- Coins are clamped to a minimum of 0.

### Experience and Leveling

- XP per ticket: `round(bilhetes * xp_per_ticket * (1 + bonus_xp))`, where `xp_per_ticket = 10`.
- Each XP skill node adds `0.1` (`+10%`) to `bonus_xp`.
- Level requirement formula: `max(1, round(xp_base_per_level * level ^ xp_level_exponent))`.
- Defaults: `xp_base_per_level = 100`, `xp_level_exponent = 1.0` (linear curve).
- On level up, the requirement is subtracted from current XP; multiple levels can be gained in one call. `level_changed` and `xp_changed` signals update the HUD/menu.

### Station Timer and Spawning

- Base duration: `10 s`; effective duration: `max(station_duration_min, duracao + bonus_tempo)` = `max(3.0, 10.0 + bonus_tempo)`.
- Base spawn interval: `1.2 s`; effective interval: `max(spawn_interval_min, intervalo_spawn - bonus_spawn)` = `max(0.4, 1.2 - bonus_spawn)`.
- Spawn area: disc of `raio_spawn = 300 px` centered on the station at the bottom center of the screen (`Vector2(640, 520)`). Candidates are constrained to the visible lower region (`spawn_top_limit = 360`, `spawn_margin = 64`), below the train. Ray does not change this radius; it increases the cursor hit radius.
- Initial wave: `passageiros_iniciais = 4` base, plus `bonus_inicio` from the Start (`inicio`) skill category (`get_passageiros_iniciais(base)`), so each tier adds +1 passenger at station start (maximum 11 with the full category).
- Spawn positions are uniform within the disc (`sqrt(rand) * radius`), must be inside the visible lower bounds and at least `distancia_minima = 74 px` from other passengers, and use up to `max_tentativas_spawn = 24` attempts. If no free spot is found, that spawn tick is skipped.
- Weighted selection uses `spawn_weight` from each `PassengerData`.
- `station_time_changed(remaining, total)` is emitted every frame while the station is active; `station_started(total)` fires on start; `station_ended` fires on timeout.

### Train Animations

- The train sits at the top of the screen during a station (`TRAIN_TOP_POSITION = Vector2(640, 190)`) and is drawn above game elements (`z_index = 100`).
- Starting a station animates the train from above the screen (`TRAIN_HIDDEN_POSITION = Vector2(640, -240)`) to the top position over `0.5 s`.
- Ending a station waits `0.35 s`, then animates the train upward off-screen over `0.6 s` before returning to the main menu.
- Boarding feedback (`Train.notify_boarding`) still pulses the train and floats `+N bilhete(s)`.

### Save System

- Save file: `user://save.json` (JSON, `SAVE_VERSION = 1`).
- Persisted fields: `coins`, `tickets`, `xp`, `level`, `unlocked_skills`, `stations_completed`, plus `version` and `saved_at`.
- Auto-save occurs at the end of each station and immediately after purchasing a skill.
- Load occurs in `GameManager._ready()` after the skill catalog is loaded; unknown skill IDs in older saves are ignored and bonuses are recomputed.
- Starting a new station from the menu never resets progress. `GameManager.reset_progress()` only clears in-memory state for tests/development.

## User Interface

### Main Menu

`scenes/MainMenu.tscn` is the first screen shown:

- Displays current **Moedas**, **Nível**, and **Estações**; values update automatically through `GameManager` signals.
- **Iniciar Jogo**: starts a station with the current progression (`Main.start_run()`).
- **Habilidades**: opens the skill tree. Skills cannot be opened during a station.
- **Reiniciar Progresso**: opens a `ConfirmationDialog`; confirming calls `GameManager.reset_progress()` and `SaveSystem.delete_save()`, zeroing coins, tickets, XP, level, completed stations, and unlocked skills/bonuses, and refreshes the menu.

### HUD

The HUD (`scenes/UI/HUD.tscn`) is visible only during a station and displays in real time:

- **Moedas** (coins)
- **Bilhetes** (tickets)
- **XP** (current XP / XP needed for next level)
- **Nível** (player level)
- **Timer** (remaining station time plus progress bar)

There is no skills button in the HUD; skills are accessed from the main menu.

### Skill Tree

- Grid of 7 categories x 7 tiers built dynamically from `GameManager.skill_catalog`.
- Shows each node as **Desbloqueado** (unlocked), **Bloqueado** (locked by prerequisites), or a cost with available/insufficient coin colors.
- Opening the skill tree pauses the scene tree; closing resumes it (`SkillTree` uses `process_mode = ALWAYS` so the UI still receives input).
- Failed purchases flash the node red without changing state.
- Successful purchases deduct coins, apply bonuses immediately, emit `skills_changed`, and save.

## Game Flow

### Start

1. `Main.tscn` opens with `MainMenu` visible; station, HUD, and train are hidden.
2. `GameManager` loads the balance resource, skill catalog, and existing save at startup.
3. The player may open **Habilidades** to spend coins and then press **Iniciar Jogo**.

### During a Station

1. The train animates in from above the screen to the top.
2. An initial wave spawns in the lower spawn area; more passengers spawn at intervals and float gently.
3. Moving the mouse moves the hit radius ring; clicking/tapping hits every passenger inside the ring.
4. Defeated passengers board the train, granting tickets and XP and updating the HUD.
5. The player cannot open the skill tree during this phase.

### End of Station

1. Timer reaches 0; remaining passengers are removed without rewards.
2. Tickets convert to coins; station count increments; progress is saved.
3. After `0.35 s`, the train animates upward off-screen over `0.6 s`.
4. The main menu appears with updated coins/level/stations; the player can buy skills and start again with all progress and unlocks preserved.

## Error Handling

- **No passengers spawning**: check `spawn_weight` values and `passageiros_disponiveis` in `Station.tscn`.
- **Station never ends**: check `station_duration_min` in `resources/balance.tres` and the station timer.
- **Cannot buy skills**: check coin balance, prerequisites, and `resources/skills/*.tres` costs; skills are only purchasable from the main menu.
- **Corrupt save**: delete `user://save.json` and restart; `SaveSystem` treats invalid JSON as an empty save.
- **Test isolation**: the smoke test writes to and deletes `user://save.json`; avoid running it while you care about local progress.

## Global Configuration (`resources/balance.tres`)

| Property | Default | Meaning |
|----------|---------|---------|
| `ticket_value_base` | 5 | Base coins per ticket |
| `xp_per_ticket` | 10 | Base XP per ticket |
| `xp_base_per_level` | 100 | XP multiplier base for level curve |
| `xp_level_exponent` | 1.0 | Level curve exponent |
| `spawn_interval_min` | 0.4 | Minimum spawn interval in seconds |
| `station_duration_min` | 3.0 | Minimum station duration in seconds |
