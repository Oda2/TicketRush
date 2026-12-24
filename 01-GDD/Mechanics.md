# Mechanics - TicketRush Core Gameplay

## Core Game Loop

1. **Main menu**: the game opens on the main menu with **Iniciar Jogo**, **Habilidades**, and **Reiniciar Progresso** (plus current coins, level, and completed stations).
2. **Station starts**: pressing **Iniciar Jogo** shows the station/HUD and starts the station timer with the effective duration (`30 s` base, modified by Time skills, minimum `3 s`). The train enters from above the screen to the top position.
3. **Passengers spawn**: an initial wave of `4 + bonus_inicio` passengers spawns immediately; further passengers spawn at the effective interval within the bottom spawn area. Spawning rolls the tier first (unlocked tiers, mix/ramp) then the type by `spawn_weight`. HP scales ×1.04 and ticket rewards ×1.05 per completed station. Boss stations (multiples of 10) spawn only the boss.
4. **Player clicks**: the cursor has a circular hit radius; clicking/tapping deals continuous damage to every passenger inside that radius (with combo, critical hits, and knockback).
5. **Passenger boards**: when HP reaches 0, the passenger emits `passenger_boarded`, grants tickets and XP, plays feedback effects, and is removed.
6. **Station ends**: when the timer expires, remaining passengers are removed without reward and `station_ended` is emitted.
7. **Coins convert and save**: `GameManager.end_station(boss_won)` converts `tickets * ticket_value` into coins, increments `stations_completed`, advances the line (or moves back 5 on boss defeat), unlocks the next tier on boss victory, resets run state, and auto-saves atomically.
8. **Unlock + summary**: after the train exits, any newly unlocked tier shows `TierUnlock` ("Novo passageiro na plataforma!"), then `StationSummary` appears with **Próxima Estação** (starts a new station directly, preserving coins/permanent skills) or **Menu Principal** (returns to the main menu).

## Detailed Systems

### Clicking, Force, Crit, Combo, and Ray

- **Continuous HP**: passenger HP is `cliques_base × 10 × 1.04 ^ stations_completed`. Damage is a float, so every percentage bonus matters (no click quantization). Passengers show an HP bar and a numeric HP label.
- **Base damage**: `10` per click (`dano_base_clique`), multiplied by Force/passives/combo and critical hits.
- **Force**: each node multiplies click damage by `1.25` (`+25%` multiplicative). `click_power = multiplicador_forca × (1 + passive_forca)`; `click_damage = dano_base_clique × click_power`. Three nodes = `1.25^3 ≈ 1.95x`; full category = `1.25^7 ≈ 4.77x`. Skill nodes show breakpoints such as `Comum 3→2` / `Elite 12→10` in the tooltip.
- **Critical**: base `5%` chance for `×3` damage (`chance_critico`, `multiplicador_critico`); critical hits show a golden `CRIT N` floating number.
- **Combo**: each click that hits at least one passenger adds one stack (`+2%` damage per stack, cap `25` stacks = `+50%`); clicking empty space resets combo to 0. Current combo is shown in the HUD (`Combo: +X% (Nx)`).
- **Knockback/grouping**: each hit pulls surviving passengers slightly toward the click center (`min(distance × 0.35, 6 + 4 × sqrt(click_power))`), grouping them for area clicks.
- **Floating damage numbers**: every hit spawns a rising/fading damage `Label` (added to the passengers parent so it survives boarding).
- **Hit radius (Ray)**: base `raio_acerto = 55 px`; effective radius is `max(10.0, (raio_acerto + bonus_raio) * (1 + passive_raio))`. Each Ray skill node adds `+15 px` (full category: `+105 px`, total `160 px` before passive multipliers).
- A visible ring (`HitRing`) follows the mouse cursor and shows the current hit radius.
- Every left click or touch press calls `Station.process_click_at(world_position)`, which applies damage to every active passenger whose center is within the hit radius.
- Each hit also triggers a quick scale tween and a small particle burst; defeat triggers a larger particle burst. The click sound plays once per click that hits at least one passenger.
- Touch positions are converted through the inverse canvas transform; mouse clicks use the global mouse position.
- Input is handled by `Station._unhandled_input()` so UI buttons (menus, skill tree) consume their own clicks.

### Tickets and Coins

- Base ticket value: `ticket_value_base = 5` coins.
- Effective ticket value: `ticket_value = ticket_value_base + bonus_valor`.
- Each Value skill node adds 1 coin per ticket.
- End of station: `coins_earned = tickets * ticket_value`; tickets reset to 0.
- Coins are clamped to a minimum of 0.

### Experience and Leveling

- XP per ticket: `round(bilhetes * xp_per_ticket * (1 + bonus_xp) * (1 + passive_xp))`, where `xp_per_ticket = 10`.
- Each XP skill node adds `0.1` (`+10%`) to `bonus_xp`.
- Level requirement formula: `max(1, round(xp_base_per_level * level ^ xp_level_exponent))`.
- Defaults: `xp_base_per_level = 100`, `xp_level_exponent = 1.0` (linear curve).
- **Run-only XP**: XP, level, tickets, and passives always start at zero/level 1 when a station starts and reset when the station ends. They are not restored from the save file.
- On level up, the requirement is subtracted from current XP; multiple levels can be gained in one call. `level_changed` and `xp_changed` update the HUD, and each new level emits `level_up_gained` to open the passive choice.
- **Passive choices**: every level up pauses the station and shows `PassiveChoice` with 3 distinct weighted options from the 24 passive abilities; selecting one stacks its percentage bonus for the rest of the station. See `Passive-Abilities.md`.

### Station Timer, Spawning, and Scaling

- Base duration: `30 s`; effective duration: `max(3.0, (30.0 + bonus_tempo) * (1 + passive_tempo))`.
- Base spawn interval: `1.2 s`; effective interval: `max(0.4, (1.2 - bonus_spawn) / (1 + passive_spawn))`.
- Station scaling: HP multiplier `1.04 ^ stations_completed` and ticket reward multiplier `1.05 ^ stations_completed` (from `BalanceData`).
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

- Save file: `user://save.json` (JSON, `SAVE_VERSION = 2`), written atomically via `save.json.tmp` + rename, keeping the previous file as `save.json.bak`; `load_game()` falls back to `.bak` if the primary is missing/corrupt.
- Persisted progress: `coins`, `unlocked_skills`, `stations_completed`, `line_station`, `best_station`, `unlocked_tiers`, `tier_unlock_stations` (the schema still writes `tickets`/`xp`/`level`, but they are always reset to 0/1 on load and at station end).
- Auto-save occurs at the end of each station and immediately after purchasing a permanent skill.
- Legacy saves without `unlocked_tiers` migrate retroactively: record `stations_completed ≥ 10/20/30/40` unlocks Tiers 2/3/4/5 at steady-state (no ramp); `line_station = record + 1`.
- Load occurs in `GameManager._ready()` after the catalogs are loaded; unknown skill IDs in older saves are ignored and bonuses are recomputed. XP, level, tickets, and active passives always start at zero/level 1.
- Starting a new station from the menu never resets coins/permanent skills/stations/tiers, but resets XP, level, tickets, and passives for the new run. `GameManager.reset_progress()` only clears in-memory state for tests/development.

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
- **XP** (current run XP / XP needed for next level)
- **Nível** (current run level)
- **Passivas** (total stacks of run passives acquired)
- **Combo** (current bonus and stack count)
- **Timer** (remaining station time plus progress bar)

There is no skills button in the HUD; skills are accessed from the main menu.

### Passive Choice (during game)

- `PassiveChoice.tscn` is a modal overlay (layer 50) that appears whenever the player levels up during a station.
- Shows 3 cards with rarity label, name, and effect; cards are colored by rarity (`comum`, `incomum`, `raro`, `epico`, `lendario`).
- While visible, the scene tree is paused; choosing a card applies its passive immediately, closes/hides the modal, and resumes the station (or opens the next queued choice if multiple levels were gained at once).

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
5. Reaching a new level opens the 3-choice passive modal and pauses the station until a card is chosen.
6. The player cannot open the permanent skill tree during this phase.

### End of Station

1. Timer reaches 0; remaining passengers are removed without rewards; combo resets.
2. Tickets convert to coins; station count increments; run XP/level/tickets/passives reset; progress is saved.
3. After `0.35 s`, the train animates upward off-screen over `0.6 s`.
4. `StationSummary` appears with station number, tickets, coins earned, run level, and total coins.
5. **Próxima Estação** starts the next station immediately without the menu; **Menu Principal** returns to the main menu. Coins, completed stations, and permanent skills persist across both options.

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
