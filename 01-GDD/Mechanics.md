# Mechanics - TicketRush Core Gameplay

## Core Game Loop

1. **Station starts**: a station timer begins with the effective duration (`10 s` base, modified by Time skills, minimum `3 s`).
2. **Passengers spawn**: the first passenger spawns immediately; further passengers spawn at the effective interval within a circular area around the station.
3. **Player clicks**: clicking/tapping a passenger reduces `cliques_restantes` by 1 (minimum 1 click per spawn due to Force bonus formula).
4. **Passenger boards**: when clicks reach 0, the passenger emits `passenger_boarded`, grants tickets and XP, plays feedback effects, and is removed.
5. **Station ends**: when the timer expires, remaining passengers are removed without reward and `station_ended` is emitted.
6. **Coins convert**: `GameManager.end_station()` converts `tickets * ticket_value` into coins, increments `stations_completed`, and auto-saves.
7. **Next station**: `Main` waits `RESTART_DELAY` (`0.75 s`) and starts the next station automatically.

## Detailed Systems

### Clicking and Force

- Formula: `cliques_necessarios = max(1, cliques_base - bonus_forca)`.
- Applied when the passenger spawns (`GameManager.get_cliques_necessarios(data.cliques_base)`).
- Each Force skill node adds 1 to `bonus_forca` (maximum 7 with the full category), but required clicks never fall below 1.
- Input support: left mouse button (`InputEventMouseButton`) and touch (`InputEventScreenTouch`).
- Each valid click emits `passenger_clicked` (Station plays the click sound) and triggers a quick scale tween plus a small particle burst.
- Defeat triggers a larger particle burst and boarding sound (played by `Station`).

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
- On level up, the requirement is subtracted from current XP; multiple levels can be gained in one call. `level_changed` and `xp_changed` signals update the HUD.

### Station Timer and Spawning

- Base duration: `10 s`; effective duration: `max(station_duration_min, duracao + bonus_tempo)` = `max(3.0, 10.0 + bonus_tempo)`.
- Base spawn interval: `1.2 s`; effective interval: `max(spawn_interval_min, intervalo_spawn - bonus_spawn)` = `max(0.4, 1.2 - bonus_spawn)`.
- Base spawn radius: `150 px`; effective radius: `max(10.0, raio_spawn + bonus_raio)`.
- Spawn positions are uniform within the disc (`sqrt(rand) * radius`), must be at least `distancia_minima = 74 px` from other passengers, and use up to `max_tentativas_spawn = 24` attempts. If no free spot is found, that spawn tick is skipped.
- Weighted selection uses `spawn_weight` from each `PassengerData`.
- `station_time_changed(remaining, total)` is emitted every frame while the station is active; `station_started(total)` fires on start; `station_ended` fires on timeout.

### Save System

- Save file: `user://save.json` (JSON, `SAVE_VERSION = 1`).
- Persisted fields: `coins`, `tickets`, `xp`, `level`, `unlocked_skills`, `stations_completed`, plus `version` and `saved_at`.
- Auto-save occurs at the end of each station and immediately after purchasing a skill.
- Load occurs in `GameManager._ready()` after the skill catalog is loaded; unknown skill IDs in older saves are ignored and bonuses are recomputed.
- `reset_progress()` clears in-memory progress; `Main._reset_progress()` also deletes the save file.

## User Interface

### HUD

The HUD (`scenes/UI/HUD.tscn`) displays, in real time:

- **Moedas** (coins)
- **Bilhetes** (tickets)
- **XP** (current XP / XP needed for next level)
- **Nível** (player level)
- **Timer** (remaining station time plus progress bar)
- **Habilidades** button that emits `skill_tree_requested` and opens the skill tree

### Skill Tree

- Grid of 6 categories x 7 tiers built dynamically from `GameManager.skill_catalog`.
- Shows each node as **Desbloqueado** (unlocked), **Bloqueado** (locked by prerequisites), or a cost with available/insufficient coin colors.
- Opening the skill tree pauses the scene tree; closing resumes it (`SkillTree` uses `process_mode = ALWAYS` so the UI still receives input).
- Failed purchases flash the node red without changing state.
- Successful purchases deduct coins, apply bonuses immediately, emit `skills_changed`, and save.

## Game Flow

### Start

1. `Main.tscn` opens directly into an active station (there is no main menu in the current build).
2. `GameManager` loads the balance resource, skill catalog, and existing save.
3. The first station starts and immediately spawns one passenger.

### During a Station

1. Passengers spawn within the spawn ring and float gently.
2. The player clicks/taps passengers; the HUD and timer update continuously.
3. Defeated passengers board the train, granting tickets and XP and updating the HUD.
4. The player can open the skill tree at any time to buy available skills.

### End of Station

1. Timer reaches 0.
2. Remaining passengers are removed without rewards.
3. Tickets convert to coins; station count increments; progress is saved.
4. After `0.75 s`, a new station starts automatically.

## Error Handling

- **No passengers spawning**: check `spawn_weight` values and `passageiros_disponiveis` in `Station.tscn`.
- **Station never ends**: check `station_duration_min` in `resources/balance.tres` and the station timer.
- **Cannot buy skills**: check coin balance, prerequisites, and `resources/skills/*.tres` costs.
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
