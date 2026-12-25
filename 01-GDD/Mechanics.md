# Mechanics - TicketRush Core Gameplay

## Core Game Loop

1. **Main menu**: the game opens on the main menu showing coins, **Condutor: Nv. X**, completed stations, Seals, active contracts (or "Contratos: desbloqueia no Nv. 4"), **Iniciar Jogo**, **Habilidades**, **Álbum**, **Meta**, **Nova Linha**, **Força Infinita**, and **Reiniciar Progresso**.
2. **Station starts**: pressing **Iniciar Jogo** resets run-only state, shows the station/HUD, starts the train entrance tween, and starts the timer with the effective duration (`12 s` base + Tempo indicator, modified by passives/rule cards, minimum `3 s`).
3. **Passengers spawn**: an initial wave of `4 + bonus_inicio` passengers spawns immediately (Fluxo adds `+1` initial passenger per rank); further passengers spawn at the effective interval within the bottom spawn area. Spawning rolls the tier first (unlocked tiers, mix/ramp) then the type by `spawn_weight` within that tier. HP scales ×1.04 and ticket rewards ×1.01 per completed station. Boss stations (multiples of 10) spawn only the boss.
4. **Player clicks**: the cursor has a circular hit radius; clicking/tapping deals continuous damage to every passenger inside it, with combo, critical hits, knockback, and overkill splash. Branch rule nodes and rule cards add further effects (Terremoto/Executor, auto conductors, golden passenger, etc.).
5. **Passenger boards**: at 0 HP the passenger emits `passenger_boarded`, grants tickets and XP (including crit-ticket bonuses, golden/shiny multipliers, Trem Expresso, Hora do Rush), updates contracts and album counts, plays feedback effects, and is removed. Domino rule may damage nearby passengers.
6. **Level ups**: new run levels pause the station and show 3 passive/rule-card options; the game resumes after selection (or after the next queued choice for multi-level-ups).
7. **Station ends**: when the timer expires, remaining passengers are removed without reward and `station_ended` emits. **Segunda Chance** (rule card) extends once by +5 s before the station ends.
8. **Coins convert and save**: `GameManager.end_station(boss_won)` converts `tickets * ticket_value` into coins, increments `stations_completed`, updates line/boss state (boss victory records the boss and advances; boss defeat moves back 5), grants Conductor XP, resets run state, refreshes contracts, and auto-saves atomically.
9. **Unlock + summary**: after the train exits, `TierUnlock` ("Novo passageiro na plataforma!") appears for tiers unlocked by line-node purchases (triggered when the skill tree closes), then `StationSummary` appears with **Próxima Estação** (starts a new station directly) or **Menu Principal**.

## Detailed Systems

### Clicking, Force, Crit, Combo, Splash, and Ray

- **Continuous HP**: passenger HP is `cliques_base × 10 × 1.04 ^ stations_completed`, multiplied by `1.30` with Plataforma Lotada rule card and `0.60` with Turma da Escola. Damage is a float, so every percentage bonus matters. Passengers show an HP bar and a numeric HP label.
- **Base damage**: `10` per click (`dano_base_clique`).
- **Force and click power**: `multiplicador_forca = 1.25 ^ forca_rank` (rank 0–10). `click_power = multiplicador_forca × (1 + passive_forca) × 1.25^(punho_1) × 1.25^(punho_4) × 1.10^(infinite_forca_level)`; `click_damage = dano_base_clique × click_power`. Three Force ranks = `1.25^3 ≈ 1.95x`; ten ranks = `1.25^10 ≈ 9.31x`. Skill tooltips show breakpoints such as `Comum 3→2` / `Elite 12→10` against actual scaled HP.
- **Critical**: base `5%` chance for `×3` damage (`chance_critico`, `multiplicador_critico`). `punho_2` adds `+10%` chance; `punho_6` raises damage to `×4` and grants `+1` ticket per crit kill (`regra_gorjeta_generosa` adds `+2` more). Critical hits show a golden `CRIT N` floating number.
- **Combo**: each click that hits at least one passenger adds one stack (`+2%` damage per stack, cap `25` stacks = `+50%`); empty clicks reset combo unless **Combo Eterno** (`maestro_6` or rule card `regra_combo_eterno`) is active. `maestro_3` adds `+2%` per stack and `+25` cap (50 stacks = +200%). Current combo is shown in the HUD (`Combo: +X% (Nx)`).
- **Overkill splash**: when a click kills a passenger, excess damage (`applied − hp_before`) × `overkill_splash_ratio` (0.5 base; 1.0 with `punho_5` or `regra_mao_pesada`) is applied to other passengers inside the same click radius, without recursive splashing.
- **Executor** (`punho_executor`): any clicked passenger at ≤30% max HP is boarded instantly.
- **Terremoto** (`punho_terremoto`): every 10th click that hits at least one passenger triggers a screen-wide wave dealing `click_damage × combo_multiplier`.
- **Knockback/grouping**: each hit pulls surviving passengers toward the click center (`min(distance × 0.35, (6 + 4 × sqrt(click_power)) × knockback_multiplier)`), grouping them for area clicks. `punho_3` multiplies knockback by 2; `regra_mao_pesada` multiplies by 3.
- **Floating damage numbers**: every hit spawns a rising/fading damage `Label` (added to the passengers parent so it survives boarding).
- **Hit radius (Ray)**: base `raio_acerto = 55 px`; effective radius is `max(10.0, (raio_acerto + bonus_raio) × (1 + passive_raio))`. Each Raio indicator rank adds `+15 px`; `maestro_1`/`maestro_4` each add `+20 px`.
- A visible ring (`HitRing`) follows the mouse cursor and shows the current hit radius.
- Every left click/touch calls `Station.process_click_at(world_position)`, which hits every active passenger within the hit radius. Input is handled by `Station._unhandled_input()` so UI buttons consume their own clicks.
- Each hit also triggers a quick scale tween, floating number, and a small particle burst; defeat triggers a larger burst. Click/board/station-end audio plays via `AudioStreamPlayer`s.

### Tickets, Coins, and Income

- Base ticket value: `ticket_value_base = 5` coins. Effective value is `max(1, round((5 + bonus_valor) × (1 + passive_valor)))`, where `bonus_valor` comes from Valor indicator ranks (`+1` each) and rule nodes `magnata_1` (`+1`) / `magnata_4` (`+2`).
- Passenger ticket rewards already include station scaling and global income multipliers: `get_ticket_reward(base) = max(1, round(base × 1.01^stations_completed × income_multiplier × rule multipliers))`. Trem Expresso multiplies ×2; golden passengers ×10; shiny ×5; bosses ×5.
- `income_multiplier = (1 + 0.05 × meta_renda_level) × album_multiplier`, where `album_multiplier = 1 + 0.01 × milestones_achieved` and is multiplied by `1.5` when `magnata_colecionador` is owned and the album is complete. Hora do Rush grants an extra copy of the ticket reward for boardings in the last 5 seconds.
- End of station: `coins_earned = tickets * ticket_value`; tickets reset to 0. Coins are clamped to a minimum of 0.
- Offline collection converts pending offline tickets to coins at the current `ticket_value`.

### Experience, Passives, and Rule Cards

- **Run XP**: each ticket grants `round(bilhetes × 10 × (1 + bonus_xp) × (1 + passive_xp))` XP, where `bonus_xp` comes from `magnata_2` (+25%). Level requirement is `max(1, round(100 × level^1.0))`.
- **Run-only state**: XP, level, tickets, and active passives always start at zero/level 1 at station start and reset at station end; they are not restored from save.
- On level up, requirement is subtracted, `level_changed`/`xp_changed` update HUD, and `level_up_gained` queues `PassiveChoice`.
- **Passive choice**: shows 3 options. `roll_passive_options(3)` fills up to 2 slots with unowned rule cards (weighted by `peso`, each card available once per station) and at most 1 slot with a percentage passive; if fewer rule cards remain, percentage passives fill the remaining slots. Percentage passives stack; rule cards do not stack and leave the pool once active.
- Percentage passives (24) modify `passive_tempo`, `passive_raio`, `passive_forca`, `passive_valor`, `passive_spawn`, or `passive_xp`. Rule cards (12) apply mechanical effects in `GameManager`/`Station`/`Passenger` (see `Passive-Abilities.md`).
- **Bilhete Premiado** (`regra_bilhete_premiado`): every 20 tickets earned in a station grants `+1` run level instantly (threshold advances by 20 each time).
- **Run state** is also reset by `GameManager.start_run_state()`. Selecting Time/Spawn cards updates current station timers via `Station.apply_passive_timers()`.

### Conductor Level

- Persistent `conductor_level`/`conductor_xp`, shown in HUD (`Condutor: Nv. X`), MainMenu, StationSummary, and SkillTree header.
- Cap starts at 20 and increases by +5 per prestige (`prestige_level_cap_increment`).
- XP per completed station: `base = 20 + 2 × line_station`; boss loss gives 50%; if `conductor_level < 1 + stations_completed / 4`, base is multiplied by `1.5` (catch-up). XP stops at the cap (XP resets to 0 at cap).
- Per-level requirement: `round(25 × ((lv+1)^1.7 − lv^1.7))` derived from cumulative `25 × lv^1.7`.
- Even levels grant `+1` specialization point (10 total to level 20). Meta `pontos` and prestige restore add extra points.

### Station Timer, Spawning, and Scaling

- Base duration: `12 s` (`Station.duracao`); effective duration: `max(3.0, (12.0 + bonus_tempo) × (1 + passive_tempo) × 0.70^(regra_trem_expresso))`. Tempo indicator adds `+2 s` per rank (12 s → 32 s at rank X before passives).
- Base spawn interval: `1.2 s`; effective interval: `max(0.4, (1.2 - bonus_spawn) / (1 + passive_spawn) / 2^(plataforma_lotada) / 3^(hora_rush_last_5s))`. Fluxo adds `-0.10 s` per rank; `maestro_2` subtracts `0.15 s`.
- Station scaling: HP multiplier `1.04 ^ stations_completed` (plus rule-card modifiers) and ticket reward multiplier `1.01 ^ stations_completed` (× global income multiplier).
- Spawn area: disc of `raio_spawn = 300 px` centered at the lower center (`Vector2(640, 520)`), constrained to the visible lower region (`spawn_top_limit = 360`, `spawn_margin = 64`) below the train. Ray does not change this radius.
- Initial wave: `passageiros_iniciais = 4` base plus `bonus_inicio` from Fluxo indicator ranks (`get_passageiros_iniciais(base)`). `regra_vip_plataforma` additionally spawns one VIP Ultimate at start. `regra_turma_escola` makes normal spawn ticks spawn groups of 4.
- Spawn positions are uniform within the disc (`sqrt(rand) × radius`), inside the visible lower bounds, at least `distancia_minima = 74 px` from other passengers, with up to `max_tentativas_spawn = 24` attempts; if none succeeds, the tick is skipped.
- Auto conductors (`maestro_5`: 1; `maestro_orquestra`: 3) click the most valuable active passenger once per second each (by `bilhetes_recompensa`).
- Golden passengers (`magnata_5`) spawn every `golden_interval = 5 s` on non-boss stations with ×10 tickets and a golden visual.
- `station_time_changed(remaining, total)` emits every frame while active; `station_started(total)` fires on start; `station_ended` fires on timeout.

### Tiers, Line, and Bosses

- `line_station` starts at 1; multiples of 10 (`tier_unlock_stations = [10, 20, 30, 40]`) are boss stations.
- Bosses spawn as a single passenger: strongest (`cliques_base`) type of the highest unlocked tier, HP ×20, tickets ×5, scaled 1.35×, named `BOSS <name>`. A `Station` timer continues; defeating the boss ends the station early (`call_deferred`), otherwise timeout counts as boss loss.
- Boss victory records `bosses_defeated` and advances `line_station` by 1; boss defeat moves back 5 (`max(1, line - 5)`). `best_station` tracks the highest station reached.
- Tiers are unlocked by purchasing line nodes in the skill tree: `linha_regular/premium/elite/lendaria` require boss 10/20/30/40 defeated, Conductor level 5/9/13/17, foundation 6/12/19/23, and 120/350/900/3500 coins. Buying one unlocks the tier permanently (`unlocked_tiers`) and opens `TierUnlock` when the tree closes.
- Tier spawn mix uses `get_tier_spawn_weights()`: stage = highest unlocked tier (or after prestige, stage advances at half thresholds 5/10/15/20), target mix from `BalanceData.tier_mix`, new tiers start at 8% share and ramp linearly over 8 stations (4 after prestige: half thresholds and half ramp length); locked tiers always have weight 0.

### Contracts and Daily

- Unlock at Conductor level 4, or early via `magnata_3` (which also raises active contract slots from 3 to 4).
- `refresh_contracts_if_needed()` maintains 3 (or 4) active contracts including one daily. On a date change the daily is regenerated and reroll permission resets. `reroll_daily_contract()` replaces the daily once per day.
- 15-template pool: board specific tier (only unlocked tiers), total boardings, tickets, stations, combo, bosses, spend coins, clicks on passengers. Progress is notified from `GameManager` (`tickets`, `spend`, `stations`, `boss`) and `Station` (`board`, `combo`, `hit`). Completed contracts pay coins, **Conductor XP** (`max(3, 5 + floor(line_station/2))`, doubled on daily contracts), plus Seals when `magnata_6` or daily bonus applies, and are replaced.
- Contract rewards scale with `line_station`; daily contracts double coin reward and add +1 Seal.

### Album, Shiny, and Prestige/Meta

- **Album (Nv. 8)**: `can_use_album()` requires `conductor_level >= balance.album_unlock_level` (8). `album_counts[nome]` increments on every boarding (normal, golden, shiny, boss). Milestones `100` and `1,000` per type grant `+1%` permanent income each; all 25 types boarded makes the album complete. The menu button shows `Álbum (Nv. 8)` and stays disabled until Nv. 8.
- **Shiny (Nv. 8)**: `shiny_chance = 0.005` (1/200), ×5 with `magnata_colecionador`, returns 0 before Nv. 8; rolled on spawn for non-boss/non-golden passengers, gives ×5 tickets and a golden-tinted visual/name.
- **Prestige ("Nova Linha")**: requires `best_station >= 50` or `conductor_level >= cap`. Grants `max(1, floor(best_station/10) + floor(conductor_level/2))` Seals, increments `prestige_count`, resets coins, indicator ranks, rule nodes, infinite upgrade, line/bosses/contracts, active passives, and `conductor_xp`; keeps Conductor level, `unlocked_tiers`, line nodes, album, meta upgrades, and seals; restores specialization points to `floor(level/2) + meta pontos`; raises cap by +5; re-ramps tier mix at half thresholds and half ramp length.
- **Meta upgrades** (`buy_meta_upgrade`, costs `[1,2,3,5]` capped at 5): `renda` +5% income per level, `pontos` +1 specialization point, `condutor` +1 Conductor level (up to cap), `offline` +25% offline per level.
- **Infinite Força**: `buy_infinite_forca()` outside the tree, cost `round(50 × 1.6^level)`, +10% click damage per level (multiplicative); reset on prestige.

### Idle / Offline

- `calculate_offline_tickets(elapsed_seconds)`: requires auto conductors (`maestro_5` = 1, `maestro_orquestra` = 3); clamps elapsed to `[0, 8h]` (negative/clock-back yields 0); rate = `120/h × 0.25 × conductors × (1 + 0.25 × (stage−1)) × (1 + 0.25 × meta_offline) × 2^(magnata_imperio)`; result is floored to tickets. Stage is the current effective tier stage (higher unlocked tier => more tickets).
- On `load_game()`, elapsed time since `last_seen_at` produces `pending_offline_tickets`; with `magnata_imperio` they are auto-collected as coins at the current `ticket_value`. Otherwise Main shows `OfflineCollection` at the main menu ("Enquanto você estava fora") and **Coletar** calls `collect_offline()`, converting pending tickets to coins at `ticket_value`.

### Train Animations

- The train sits at the top (`TRAIN_TOP_POSITION = Vector2(640, 190)`) with `z_index = 100`.
- Starting a station animates the train from `TRAIN_HIDDEN_POSITION = Vector2(640, -240)` to the top over `0.5 s`.
- Ending a station waits `0.35 s`, then animates upward over `0.6 s` before showing unlocks and the summary.
- `Train.notify_boarding` pulses the train and floats `+N bilhete(s)`.

### Save System

- Save file: `user://save.json` JSON with `SAVE_VERSION = 3`, written atomically (`save.json.tmp` + rename), keeping previous file as `save.json.bak`; `load_game()` falls back to `.bak` if primary is missing/corrupt. `SaveSystem.set_save_path()` allows isolated tests.
- Persisted fields (v3): `coins`, `tickets` (always reset on load), `xp`/`level` (always reset), `unlocked_skills`, `stations_completed`, `line_station`, `best_station`, `unlocked_tiers`, `tier_unlock_stations`, `bosses_defeated`, `conductor_level`, `conductor_xp`, `special_points`, `prestige_count`, `seals`, `meta_upgrades`, `infinite_forca_level`, `respec_free_used`, `contracts`, `daily_contract_date`, `daily_contract_rerolled`, `contract_seq`, `album_counts`, `last_seen_at`, plus `version` and `saved_at`.
- Auto-save occurs at station end and after purchases (skills, infinite upgrade, meta, respec, prestige, offline collection).
- `SaveSystem.backup_current()` copies a valid primary save to `.bak` before migration (`legacy_version < SAVE_VERSION` or missing `conductor_level`).
- Migration:
  - Legacy saves without `unlocked_tiers` get retroactive tiers at steady-state (record ≥10/20/30/40), `line_station = record + 1`, and matching `bosses_defeated`/line nodes.
  - Legacy skill IDs map to v3 indicator ranks proportionally (cap 10): Spawn+Início merge into Fluxo (max 14), old XP category is refunded 100% of old tier costs `[20,50,120,300,750,1800,4500]`.
  - Conductor level is estimated from record + skill count (`round((record×30 + skills×50)/25)^(1/1.7)` clamped to cap), specialization points = `floor(level/2)`.
  - v1/v2 saves with `unlocked_tiers` also infer `bosses_defeated` and line nodes for those tiers.
- Unknown skill IDs are ignored on v3 load; bonuses recompute. Run fields always start zeroed.

## User Interface

### Main Menu

`scenes/MainMenu.tscn` is the first screen:

- Displays **Moedas**, **Condutor: Nv. X**, **Estações · Selos**, active contracts (including `[Diário]` prefix and `progress/target`), and **Rerolar Contrato Diário** (disabled after daily reroll or before unlock).
- **Iniciar Jogo** starts a station (`Main.start_run()`).
- **Habilidades** opens the skill tree (ignored during a station).
- **Álbum** opens `AlbumPanel` once Nv. 8 is reached (before that the button reads `Álbum (Nv. 8)` and is disabled); **Meta** opens `MetaPanel`; **Nova Linha** prestiges when available (shows pending reward or requirement); **Força Infinita** buys the next infinite Force upgrade when affordable.
- **Reiniciar Progresso** opens `ConfirmationDialog`; confirming calls `GameManager.reset_progress()` and `SaveSystem.delete_save()`, clears panels, and refreshes the menu.

### HUD

`scenes/UI/HUD.tscn` is visible only during a station and updates live:

- **Moedas**, **Bilhetes**, **XP** (current / next), **Nível** (run level), **Passivas** (total active stacks), **Combo** (bonus % and stacks), **Condutor: Nv. X**, and **Timer** (remaining time plus progress bar).

### City Backgrounds

- Each station is set in one of 4 CraftPix futuristic cities (`CityBackgrounds`): `Distrito Neon`, `Vila Synth`, `Torre Ciano`, `Subúrbio Âmbar`.
- The city changes every `STATIONS_PER_CITY = 5` line stations and cycles after the 4th city (stations 1–5 city 1, 6–10 city 2, 11–15 city 3, 16–20 city 4, 21+ city 1 again). It follows `GameManager.line_station`, so a boss loss that moves the line back also revisits the earlier city.
- The station background (`StationBackground`, CanvasLayer -10) draws the city cover-fit behind the translucent platform; the station label reads `ESTAÇÃO N · CITY`. The main menu previews the city of the next station. Backgrounds are purely visual and never change gameplay.

### Panels and Modals

- `PassiveChoice.tscn`: layer 50, `process_mode = ALWAYS`; displays 3 rarity/card cards (`comum`, `incomum`, `raro`, `epico`, `lendario`, `regra`) and pauses the tree while visible; selection applies and shows next queued choice or resumes.
- `SkillTree.tscn`: tree v3 (see `Skill-Tree.md`): header shows Conductor Nv/XP, coins, specialization points; foundation footer shows per-indicator ranks; **Passageiros** line section is first (4 line nodes with silhouettes/names and `+% bilhetes/passageiro`), then indicators grid 5×15 and 3 branch columns; 4 lock states; tooltips; Respec button (`Respec (grátis)` once per prestige, then `Respec (90%)`); opening pauses the tree, closing resumes it. Closing after a line purchase shows `TierUnlock` and, if album is unlocked, opens the album highlighting the new tier.
- `StationSummary.tscn`: layer 35, shows station number, tickets, coins earned, run level, Conductor level/XP, total coins, and **Próxima Estação** / **Menu Principal**.
- `TierUnlock.tscn`: layer 38 modal "Novo passageiro na plataforma!" listing the 5 newly unlocked passengers; **Continuar** closes it.
- `AlbumPanel.tscn`: counts per unlocked tier, locked tiers as `???`, milestone stars, shiny/milestone summary.
- `MetaPanel.tscn`: buys meta upgrades with Seals, showing levels and costs.
- `OfflineCollection.tscn`: "Enquanto você estava fora" modal showing pending tickets and coin equivalent; **Coletar** triggers collection.

## Game Flow

### Start

1. `Main.tscn` opens with `MainMenu` visible; station, HUD, and train are hidden. Offline modal appears if there are pending offline tickets.
2. `GameManager` loads balance, catalogs, and save at startup.
3. Player may open **Habilidades**/**Álbum**/**Meta**, buy upgrades/meta/prestige, then press **Iniciar Jogo**.

### During a Station

1. Train animates in; initial wave spawns; more passengers spawn over time.
2. Moving the mouse moves the hit ring; clicking/tapping hits passengers inside.
3. Boarded passengers grant tickets/XP, update HUD/contracts/album, and may trigger board effects (Domino, Hora do Rush, boss finish).
4. Level ups open the passive/rule-card choice and pause; choosing resolves it.
5. Auto conductors/golden spawns update every frame when unlocked.
6. Permanent skill tree cannot be opened during a station.

### End of Station

1. Timer expires (or **Segunda Chance** extends once; boss defeated ends early); remaining passengers are removed.
2. Tickets convert to coins; station count/line/boss/Conductor/contracts update; run state resets; save occurs.
3. Train leaves upward; pending tier unlocks (from line-node purchases) show `TierUnlock`; `StationSummary` appears.
4. **Próxima Estação** starts the next station without menu; **Menu Principal** returns to menu (offline modal may show if pending).

## Error Handling

- **No passengers spawning**: check `spawn_weight` values and `passageiros_disponiveis` in `Station.tscn`, and verify `get_tier_spawn_weights()` for unlocked tiers.
- **Station never ends**: check `station_duration_min` and `StationTimer`.
- **Cannot buy skills**: check Conductor level, foundation points, previous rank, boss defeat, Capstone exclusivity, coins or specialization points; see `get_skill_lock_reason()`.
- **Boss station**: boss stations ignore normal spawn timer; if the boss is not killed within the timer, line moves back 5.
- **Corrupt save**: delete `user://save.json` and restart; `SaveSystem` tries `.bak` and treats invalid JSON as empty.
- **Test isolation**: smoke tests use `user://smoke_test_save.json` and delete it; real `user://save.json` is untouched.

## Key Balance Properties (`resources/balance.tres`)

| Property | Default | Meaning |
|----------|---------|---------|
| `ticket_value_base` | 5 | Base coins per ticket |
| `xp_per_ticket` | 10 | Base run XP per ticket |
| `xp_base_per_level` / `xp_level_exponent` | 100 / 1.0 | Run level curve |
| `spawn_interval_min` | 0.4 | Minimum spawn interval (s) |
| `station_duration_min` | 3.0 | Minimum station duration (s) |
| `hp_scale` / `escala_hp_por_estacao` / `escala_recompensa_por_estacao` | 10 / 0.04 / 0.05 | HP base and per-station scaling |
| `tier_mix` / `tier_starting_share` / `tier_ramp_stations` / `tier_unlock_stations` | 5×5 mix / 0.08 / 8 / [10,20,30,40] | Tier mix, ramp, boss stations |
| `boss_hp_multiplier` / `boss_ticket_multiplier` | 20 / 5 | Boss scaling |
| `dano_base_clique` / `chance_critico` / `multiplicador_critico` | 10 / 0.05 / 3 | Base click damage and crit |
| `combo_bonus_por_stack` / `combo_max_stacks` | 0.02 / 25 | Combo scaling |
| `overkill_splash_ratio` | 0.5 | Overkill splash fraction |
| `conductor_level_cap` / `conductor_xp_base` / `conductor_xp_exponent` / `conductor_catchup_bonus` | 20 / 25 / 1.7 / 0.5 | Conductor curve |
| `prestige_level_cap_increment` / `respec_refund_ratio` | 5 / 0.8 | Prestige cap and respec |
| `foundation_requirements` | [0,2,4,6,9,12,15,19,23,27] | Indicator foundation gates |
| `line_costs` / `line_required_levels` / `line_foundation_requirements` | [120,350,900,3500] / [5,9,13,17] / [6,12,19,23] | Tier line nodes |
| `meta_upgrade_costs` | [1,2,3,5] | Seal costs per meta level |
| `auto_conductor_interval` / `golden_interval` / `golden_ticket_multiplier` | 1.0 / 5.0 / 10 | Branch spawns |
| `shiny_chance` / `shiny_ticket_multiplier` | 0.005 / 5 | Shiny |
| `album_milestones` / `album_milestone_bonus` / `album_unlock_level` | [100,1000] / 0.01 / 8 | Album bonuses and Nv. 8 unlock |
| `offline_cap_hours` / `offline_base_tickets_per_hour` / `offline_active_fraction` / `offline_tier_bonus` | 8 / 120 / 0.25 / 0.25 | Offline formula |

## Comportamentos especiais e eventos de estação

Comportamentos são rolados no spawn comum (nunca boss/dourado/shiny), liberados
por estações concluídas, com parâmetros em `balance.tres`:

| Comportamento | Desde | Chance | Efeito |
|---------------|-------|--------|--------|
| ⏰ Apressado | 2 estações | 6% | Recompensa ×2, anda 2,2× mais rápido, vai embora após 6s sem embarcar |
| 🛡 Escudo | 5 estações | 5% | Escudo de 50% do HP absorve dano primeiro, recompensa ×1,5 |
| 👨‍👩‍👧 Família | 8 estações | 4% | Grupo de 3 do mesmo tipo; todos embarcando = bônus de 1 membro |
| 💰 Ladrão | 12 estações | 3% | Recompensa ×3; após 8s foge roubando até 5 bilhetes da run |

Eventos aleatórios (35%, a partir de 2 estações concluídas, nunca no boss),
anunciados em banner ao começar a estação: **Hora do Rush** (spawn /1,5,
bilhetes +10%), **Chuva** (raio de clique +15%, spawn ×1,25), **Trem
atrasado** (+5s, bilhetes −10%), **Festival** (+2 iniciais, shiny ×5) e
**Plataforma cheia** (+4 iniciais, −3s). Multiplicador de recompensa do
evento não se aplica a boss/dourado/shiny (anti-composição).

## Tutorial de primeira vez

Cartão inferior não-modal com 5 passos guiados pela ação real (iniciar →
clicar → combo → resumo → árvore de habilidades), botão **Pular tutorial**
sempre visível. `tutorial_done` persiste no save; save antigo com progresso
dispensa o tutorial, reset de progresso reativa, e Configurações → Ajuda →
**Rever tutorial** mostra de novo ao voltar ao menu.
