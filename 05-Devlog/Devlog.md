# Devlog - TicketRush Development Log

## Sprint 1 - Core Mechanics Foundation (2026-12-24)

### Main Achievement

The complete Sprint 1 structure was implemented with 7 main files:

- `GameManager.gd` (autoload) - economic and progression state with reactive signaling
- `PassengerData.gd` - Resource for passenger type definitions
- `SkillData.gd` - Resource for skill tree nodes
- `Passenger.gd` - clickable `Area2D` with visual feedback and boarding
- `Station.gd` - station timer, spawn cycle, `station_ended` signal
- `HUD.gd` + `HUD.tscn` - Coins, Tickets, XP, Level, Timer interface
- `Main.gd` + `Main.tscn` - main scene orchestration

### Technical Challenges

- Migrated `BALANCE` from a preload constant to a `_ready()`-loaded variable to avoid resource duplication in GDScript.
- Ensured save/load correctly preserved skill bonuses and `ticket_value`.
- Made `GameManager.reset_progress()` reset runtime state cleanly.

## Sprint 2 - Persistence and Resources (2026-12-24)

- Added `SaveSystem` autoload with JSON save at `user://save.json`.
- Added `BalanceData` resource and `resources/balance.tres`.
- Added 42 skill resources and 25 passenger resources.
- Regenerated passenger resources from `tools/gen_resources.py` to fix malformed `.tres` headers, invalid color literals, and accented sprite paths.

## Sprint 3 - Skill Tree UI (2026-12-24)

- Added `SkillTree.tscn` + `SkillTree.gd` grid UI (6 categories x 7 tiers).
- Added `SkillNode.tscn` + `SkillNode.gd` purchase button with locked/available/unlocked states and deny feedback.
- Connected purchases and prerequisites to `GameManager` with immediate auto-save.

## Sprint 4 - Polish, Balancing, and Tooling (2026-12-24)

- Added click/board/station-end audio (`assets/audio/*.wav`).
- Added procedural SVG icons (`assets/icons/*.svg`) and WAV generation in `tools/gen_assets.py`.
- Added Python balance simulation in `scripts/sim.py` and documented results in `01-GDD/Balance.md`.
- Wired all 25 passenger resources into `Station.tscn`.

## Stabilization and CI (2026-12-24)

### Godot Startup Fixes

- Fixed `Main.gd` parse error and removed references to the non-existent `MainMenu` scene/variables.
- Added missing `class_name Passenger` so typed references resolve.
- Fixed `Passenger.gd` undefined references and removed the HP refresh bug that restored remaining clicks on every click.
- Fixed `Station.gd` boarding callback so it frees the temporary connector instead of the station itself, and corrected the spawn ring local position.
- Updated the project feature tag from `4.8` to `4.3` to match the supported Godot version.
- Removed obsolete broken menu test files that referenced a missing `MainMenu` scene.

### CI and Release Pipeline

- Replaced the broken `egorcw/godot-install-action` workflow with official Godot 4.3 stable downloads, binary/template caching, project import validation, startup check, and smoke tests.
- Added `.github/workflows/release.yml` with a reusable CI test gate, Web export template installation, Web export to `build/`, and `gh-pages` deployment. The deploy job now runs only on tag pushes.
- Added `export_presets.cfg` with a `Web` preset (no threads/extensions, 1280x720 canvas resize policy).
- Updated `.gitignore` for Godot builds and local workspace files.

### Documentation

- Translated and consolidated the knowledge base into English.
- Renamed documentation files and folders to English names:
  - `01-GDD/Mechanics.md`, `01-GDD/Passenger-Types.md`, `01-GDD/Skill-Tree.md`, `01-GDD/Design-Summary.md`
  - `01-GDD/Balance.md`
  - `02-Code/Scripts.md`
  - `05-Devlog/Devlog.md`
- Moved all GDD notes (`Design-Summary.md`, `Mechanics.md`, `Passenger-Types.md`, `Skill-Tree.md`) into `01-GDD/` so the root only keeps `README.md`.
- Corrected stale documentation (flat skill effects, actual cost totals, 25 active passenger pool, no main menu, 97 smoke checks).

### Verification

- `godot --headless --path . --import` completes without script or resource errors.
- `godot --headless --path . --quit-after 5` starts the main scene cleanly.
- `godot --headless --path . res://tests/SmokeTest.tscn` reports `97 checks, 0 falhas`.

## Menu, Cursor Hit Radius, and Train Animation (2026-12-24)

### Gameplay Changes

- Added `MainMenu` (`scenes/MainMenu.tscn`, `scripts/MainMenu.gd`) with **Iniciar Jogo**, **Habilidades**, and current progress (coins, level, completed stations).
- Game now opens on the main menu; station, HUD, and train start hidden.
- Skills are purchased only from the main menu; the HUD skills button was removed and requests during a station are ignored.
- Station end now converts tickets, auto-saves, animates the train leaving upward, and returns to the main menu instead of auto-starting the next station. Progress and unlocked skills persist across runs.
- Ray skill now controls the cursor hit radius: base `55 px`, `+15 px` per node (max `160 px`). A visible `HitRing` follows the mouse, and clicks/taps hit all passengers inside the ring.
- Force bonus is applied to passenger clicks at spawn (`max(1, cliques_base - bonus_forca)`); removed stale per-passenger input handling so `Station` owns click handling.
- Train now sits at the top of the screen (`Vector2(640, 190)`) and animates in from above on station start (`0.5 s`) and out upward on station end (`0.6 s`, after `0.35 s` delay).

### Documentation and Tests

- Updated GDD, README, balance notes, and script docs for the menu flow, cursor hit radius, fixed spawn radius, and train animations.
- Updated `scripts/sim.py` to use a fixed spawn disc and document that the cursor hit radius is not modeled.
- Added **Reiniciar Progresso** to the main menu with a confirmation dialog that calls `GameManager.reset_progress()` and deletes `user://save.json`.
- Expanded smoke tests to 125 checks (and later 135 after the Start skill and initial wave): menu-first flow, skills from menu only, train entrance/exit, hit/miss cursor clicks, Force applied at spawn, progress preservation, auto-save, and progress reset.

## Bottom Spawn Area, Initial Wave, and Start Skill (2026-12-24)

### Gameplay Changes

- Moved `Station` to the lower center of the screen (`Vector2(640, 520)`) with a `300 px` spawn radius clipped to the visible lower region (`spawn_top_limit = 360`, `spawn_margin = 64`), below the train.
- Stations now start with an initial wave of `4` passengers (configurable via `passageiros_iniciais`) instead of a single passenger.
- Added a new skill category **Start** (`inicio`) with 7 tiers; each node adds `+1` passenger to the initial wave (`+7` max, `11` passengers with base 4). Skill tree now has 49 nodes across 7 categories and a resized 7-column layout.
- Train scene root now uses `z_index = 100`, keeping it above station/passengers/effects and at the top of the screen.

### Tooling, Simulation, and Docs

- Added `assets/icons/skill_inicio.svg` generation and 7 `resources/skills/inicio_*.tres` resources.
- Updated `scripts/sim.py` to model the initial wave, new Start category, 300 px spawn disc, and lower-area bounds; refreshed balance results.
- Updated GDD, README, and script docs (including a guide for replacing passenger sprites with external 2D character assets).
- Expanded smoke tests to 135 checks.

## 2D Character and Train Sprites (2026-12-24)

- Replaced passenger SVG visuals with pixel-art character frames extracted from the provided `temp/` pack into `assets/sprites/passengers/`: `soldier_idle.png`, `soldier_attack.png`, `orc_idle.png`, `orc_attack.png`.
- Mapped all 25 passenger resources to the four character variants in `tools/gen_resources.py` (`PASSENGER_SPRITES`) and regenerated `resources/passengers/*.tres`.
- Passenger `Sprite2D` now uses nearest filtering at `1.9x` scale; the colored circular body remains behind as a type badge.
- Replaced the polygon train art with a `Sprite2D` using a blue locomotive cropped from the provided `trains.png` into `assets/sprites/train.png` (`5x` nearest scale, centered boarding label).
- Kept `temp/` ignored by Git; only extracted sprite assets under `assets/sprites/` are tracked.
- Updated docs; smoke tests now report 138 checks, 0 failures.

## Force Multiplier and Run-Only Passive Abilities (2026-12-24)

### Force Rebalance

- Changed Force from flat `-1 click` per node to percentage click power: tier 1 `+10%`, tiers 2-7 `+20%` each (max `+130%` / `2.3x`).
- New formula: `click_power = 1.0 + bonus_forca + passive_forca`; `cliques = max(1, ceil(cliques_base / click_power))`. Three nodes give `1.5x`, so a 3-click passenger dies in 2 hits.
- Updated Force `.tres` resources, descriptions, simulation formulas, tests, and docs.

### Run-Only XP and Passives

- XP, level, tickets, and active passives now reset at the start and end of every station; only coins, completed stations, and permanent skill unlocks persist.
- Added `PassiveData` resources (24 abilities, 5 rarity grades: comum/incomum/raro/epico/lendario) in `resources/passives/*.tres`, generated by `tools/gen_resources.py`.
- Time passives are Rare/Epic/Legendary with low weights (18/14/7/3) so they appear less often; other categories cover common/uncommon/rare effects for Ray (+4%..+16%), Force (+15%..+40% click damage), Value (+10%..+40%), Spawn (+4%..+16%), and XP (+5%..+20%).
- Every level up emits `level_up_gained`; `Main` pauses the station and opens `PassiveChoice.tscn` showing 3 distinct weighted options with rarity-colored cards. Selecting a card applies/stacks the passive for the rest of the station and resumes; multiple level-ups queue choices.
- HUD now shows `Passivas: N` (total active stacks).
- Updated save/load behavior (run fields loaded zeroed), documentation (`01-GDD/Passive-Abilities.md`), and smoke tests to 171 checks, 0 failures (later 197 in issue #1 phase 1, 257 in issue #3 blocks 1–4).

## Phase 1 (Issue #1): Continuous Combat, Crit/Combo/Knockback, Summary Flow

- HP is now continuous (`cliques_base × 10`, plus +1%/completed station scaling); Passenger has `hp_max`/`hp_atual`, HP bar, floating damage numbers, crit text, and knockback; ticket rewards also scale +1%/completed station.
- Force was recalibrated to multiplicative `+25%` per node (`multiplicador_forca = 1.25^rank`, max `4.77x`), with click breakpoints shown on Force skill nodes (e.g. `Comum 3→2`, `Elite 12→10`).
- Added critical hits (`5%` chance, `×3` damage), combo (`+2%` damage per stack, cap `25` stacks / `+50%`, reset on empty click), and grouping knockback toward the click center. HUD shows `Combo: +X% (Nx)`.
- Base station duration raised to `30 s`; new `StationSummary` screen appears at station end with **Próxima Estação** (continuous run without menu) and **Menu Principal**.
- New `BalanceData` fields: `hp_scale`, `escala_hp_por_estacao`, `escala_recompensa_por_estacao`, `dano_base_clique`, `chance_critico`, `multiplicador_critico`, `combo_bonus_por_stack`, `combo_max_stacks`.
- Updated `scripts/sim.py` for continuous HP/damage, multiplicative Force, 30s stations, and station scaling; refreshed balance results.
- Docs updated across README/GDD/Scripts/Devlog; smoke tests now report 197 checks, 0 failures.

## Issue #3 Blocks 1–4: Technical Debts, Passenger Tiers, Ramp, and Bosses

- **Block 1 (debts)**: `project.godot` feature back to `4.3`; `SaveSystem` now writes atomically (`save.json.tmp` + rename), keeps `save.json.bak`, falls back to backup on corrupt primary, and supports `set_save_path()` for isolated tests; smoke test uses `user://smoke_test_save.json`; Force skill breakpoints now include station HP scaling.
- **Block 2 (tier data/mix)**: `PassengerData.tier` added (5 tiers × 5 types, mapping generated by `PASSENGER_TIERS`); `BalanceData` gains `tier_mix` (5 stages × 5 tiers), `tier_starting_share = 0.08`, `tier_ramp_stations = 8`, `tier_unlock_stations = [10,20,30,40]`, `boss_hp_multiplier = 20`, `boss_ticket_multiplier = 5`, and light scaling `escala_hp_por_estacao = 0.04` / `escala_recompensa_por_estacao = 0.05`.
- **Block 3 (spawn/ramp/unlock)**: two-step spawn (tier via mix/ramp, then type by `spawn_weight`); new saves start with Tier 1 only; `GameManager.get_tier_spawn_weights()` models 8%→target over 8 stations and proportional shrinking; `TierUnlock` modal ("Novo passageiro na plataforma!") appears before the station summary; `unlocked_tiers`/`tier_unlock_stations` persisted.
- **Block 4 (scaling/boss/line)**: `line_station` and `best_station` persisted; boss station every 10 line stations spawns the strongest passenger of the highest unlocked tier with HP ×20 and tickets ×5 (single boss, ends early on defeat); boss victory unlocks Tiers 2–5 at stations 10/20/30/40 provisionally; boss defeat moves line back 5; station scaling updated to ×1.04 HP / ×1.05 tickets (multiplicative) with continuous HP use.
- **Migration**: legacy saves without `unlocked_tiers` migrate with retroactive tiers (record ≥10/20/30/40) at steady-state and `line_station = record + 1`.
- **Simulation/docs/tests**: `sim.py` updated for ×1.04/×1.05 scaling and continuous HP/damage (Tier 1 only, no boss/tiers yet); docs updated including `01-GDD/Line-and-Tiers.md`; smoke tests now report 257 checks, 0 failures.

## Issue #3 Blocks 5–15: Conductor, Tree v3, Rule Cards, Contracts, Prestige, Album, and Offline

- **Block 5 (Conductor lv1–20)**: added persistent `conductor_level`/`conductor_xp`, curve `round(25×((lv+1)^1.7−lv^1.7))` (4,046 cumulative XP to 20), station XP `20+2×line_station` with 50% boss-loss and +50% catch-up, +1 specialization point on even levels (10 by 20), +5 cap per prestige. Shown in HUD, MainMenu, StationSummary, and SkillTree header.
- **Block 6 (tree data/gates/pricing/migration/respec)**: regenerated `resources/skills/` as 78 nodes (50 indicators = 5 categories × 10 ranks with level `2r−1`, foundation `[0,2,4,6,9,12,15,19,23,27]` with per-indicator cap and width checks at IV/VII, price-per-value costs, payback; 4 line nodes `linha_*`; 24 rule nodes = 3 branches × 6 + 2 exclusive capstones). XP category removed and Spawn+Início merged into Fluxo (`−0.10 s` +1 initial passenger). Line nodes require boss 10/20/30/40 + level/foundation + coins and unlock Tiers 2–5 (replacing blocks 1–4 auto-unlock). Respec refunds 80% of indicator coins and preserves rule/line nodes; Infinite Força upgrade outside the tree.
- **Block 7 (tree UI)**: rebuilt `SkillTree.tscn`/`SkillTree.gd`/`SkillNode.gd` with header (Conductor/coins/points), foundation footer, 5×10 indicator grid, line row, 3 branch columns, 4 lock states, tooltips (breakpoints, payback, tier passengers), Respec, and pending `TierUnlock` modal after tree close.
- **Block 8 (overkill splash)**: `overkill_splash_ratio = 0.5`; excess damage splashes to other passengers inside click radius without recursion; raised to 100% by `punho_5` or `regra_mao_pesada`. `BalanceData` gained `overkill_splash_ratio`.
- **Block 9 (branches/capstones/auto conductors/infinite)**: implemented Punho (damage/crit/knockback/splash/Terremoto/Executor), Maestro (ray/spawn/combo/auto conductors/Hora do Rush/Orquestra), and Magnata (valor/XP/contracts/golden passenger/seals/Império/Colecionador), plus Infinite Força (`+10%/level`, cost `50×1.6^level`). `GameManager` exposes branch helpers and `Station` runs auto conductors/golden spawns.
- **Block 10 (12 rule cards)**: added `PassiveData.tipo`, 12 `regra_*` resources (rarity `regra`, gold `CARTA DE REGRA` label), roll rule guaranteeing at most 1 percentage passive per 3-choice offer and unowned rule cards for the rest; rule cards never stack. Implemented Domino, Apito Final, Turma da Escola, Gorjeta Generosa, Trem Expresso, Plataforma Lotada, Ímã, Segunda Chance, VIP na Plataforma, Combo Eterno, Mão Pesada, Bilhete Premiado.
- **Block 11 (contracts + daily)**: 15-template contract pool unlocked at Conductor lv4 or `magnata_3` (+1 slot); 3 active contracts (4 with node) including one daily, daily reroll 1×/day, progress hooks in `GameManager`/`Station`, coin/Seal rewards (`magnata_6`/daily), main menu contract list and reroll button.
- **Block 12 (prestige/Seals/meta/re-ramp/cap)**: **Nova Linha** at best 50 or level cap grants Seals, resets coins/indicators/rules/infinite/line/bosses/contracts/`conductor_xp`, keeps level/tiers/line nodes/album/meta/seals, restores points to `floor(level/2)+meta_pontos`, raises cap +5, and re-ramps tier mix at half thresholds/4-station ramp. Added `MetaPanel` with `renda`/`pontos`/`condutor`/`offline` upgrades costing `[1,2,3,5]` capped at 5.
- **Block 13 (album/shiny)**: `album_counts` per passenger persisted; milestones 100/1,000 grant +1% income each; complete 25-type album ×1.5 with Colecionador; shiny 1/200 (×5 chance with Colecionador) gives ×5 tickets and visual; `AlbumPanel` lists locked tiers as `???`.
- **Block 14 (idle/offline)**: offline calculation from auto conductors (`maestro_5` = 1, `maestro_orquestra` = 3), rate `120/h × 0.25 × conductors × tier × meta × Império`, 8 h clamp, backwards clock = 0; `load_game()` computes pending tickets, `OfflineCollection` modal collects into coins at `ticket_value`; `magnata_imperio` doubles/auto-collects.
- **Block 15 (sim/docs/tests)**: rewrote `scripts/sim.py` for the v3 model (continuous combat, tiers/ramp/boss line, Conductor curve, v3 indicators/foundation/line nodes, scenarios); expanded smoke test to **300 checks, 0 failures** (catalog, Conductor, tree gates/capstones/respec, migration, rule cards/splash, contracts, prestige/meta persistence, album/shiny, offline, UI/integration); rewrote README, Mechanics, Skill-Tree, Line-and-Tiers, Passive-Abilities, Balance, Design-Summary, Scripts, and added `01-GDD/Conductor-Tree-and-Meta.md`. Also added `assets/icons/skill_fluxo.svg` and moved `SAVE_VERSION` to 3.
- **Validation**: Godot 4.3 headless import clean, 5-frame startup clean, smoke test `300 checks, 0 falhas`, Python compile and simulation run, YAML parse clean, `git diff --check` clean.

## Issue #3 Follow-up: 12 s Base, Passageiros Section, and Remaining Acceptance Items

- **Base station duration lowered to 12 s** (`Station.duracao`, `StationTimer`): the player starts with short stations and grows duration via the Tempo indicator (+2 s/rank) and time passives/rule cards; first station at 3 clicks/s yields ~14 tickets/70 coins, enough to buy the first tree nodes immediately.
- **Passengers unlock visible in the skill tree**: the **Passageiros** line section is now the first/top section of the skill tree, with a hint, the 4 line nodes, a silhouettes/names label per tier and `+% bilhetes/passageiro` computed from the real mix (`get_tier_ticket_gain_percent`: +40%, +42%, +51%, +92%). Tooltips show silhouettes `???` while locked and names after unlock. `unlock_tier()` refreshes contracts; after the `TierUnlock` modal closes from the tree, the album opens highlighting the new tier when Nv. 8 is reached.
- **Free respec 1×/prestige**: `respec_free_used` persisted in save v3; first respec per cycle refunds 100%, later ones 80%; prestige/reset renew it; SkillTree button shows `Respec (grátis)`/`Respec (80%)`.
- **Contract Conductor XP**: generated contracts carry `recompensa_xp = max(3, 5 + floor(line/2))` (daily ×2); completion calls `add_conductor_xp` and replaces the slot.
- **Album + shiny Nv. 8 gate**: added `BalanceData.album_unlock_level = 8`, `GameManager.can_use_album()`, menu button `Álbum (Nv. 8)` disabled before Nv. 8, `get_shiny_chance()` returns 0 before Nv. 8.
- **Pre-migration backup**: `SaveSystem.backup_current()` copies a valid primary save to `.bak` before migrating saves missing `conductor_level` or older than v3.
- **Complete simulation**: `scripts/sim.py` now models crit/combo/knockback/splash/Terremoto/Executor, 24 percentage passives + 12 rule cards, branch nodes/capstones, auto conductors/golden/VIP/shiny, contracts with Conductor XP, prestige/Seals/meta/auto-prestige, album, offline and reports acceptance metrics. Current results at 3 clicks/s/50 stations: first boss station 10 (2.5 min), Nv. 20/first prestige station 39 (15.9 min), 53/54 coin ranks in cycle 1, Tiers 4, cycle 2 boss 1 in 4.8 min (1.95× cycle 1), 97.7% boarded average. The complete model confirms the 12 s base shifts the old 45–60 min target and exposes economy/cycle-2 targets for later tuning (documented in `Balance.md`).
- **Tests/docs**: smoke test expanded to **317 checks, 0 failures** (new checks for 12 s duration, top Passageiros section/silhouettes/tooltips, free+paid respec, contract XP, Nv. 8 album/shiny gate, album auto-open highlight, migration backup). README, GDD, Scripts and Balance updated.

## Next Steps

- Add desktop export presets if native builds are needed alongside Web.
- Expand automated tests for additional passenger/station edge cases.
- Playtest the balance rework pacing with a human player (sim bot is optimal) and tune card-driven income if late-cycle stations still spike.

## Balance Rework (progression/tree pacing)

- **Anti-compounding cuts**: ticket reward scale 5%→1%/station; Valor +1 coin/rank → +4%/rank multiplicative (Magnata Valor +10%/+20%); T4/T5 tickets flattened (avg ~4/~8); golden/shiny no longer apply station scale; contract coin reward capped at 25% of last-5-stations average income; offline capped at 30% of estimated active income/h; Bilhete Premiado thresholds grow (20, 60, 120, …).
- **Formula prices**: `round5(base × 1.75^(rank−1))`, bases Fluxo 15, Força/Tempo 20, Raio 25, Valor 30; line nodes 300/900/2,500/7,000. One rank line: I=110, V=1,035, X=16,940.
- **Staggered gates**: Fluxo/Força `2r−1`, Tempo `2r`, Raio/Valor `2r+1` (Raio/Valor X post-prestige); foundation `[0,3,6,10,14,19,24,29,33,36,40,44,48,52,56]` (steepest reachable curve).
- **Mastery XI–XV** post-prestige (Nv. 21–29, diminishing returns) and **6 coin sinks** (point + 2,000–8,000 coins, Nv. 22/26); infinite upgrades for all indicators (`100 × 1.35^level`, +2%); passive reroll 50 coins doubling per station; paid respec refunds 90% of price actually paid.
- **Migration**: nothing confiscated — bought nodes/coins stay, new prices/gates only for unpurchased nodes.
- **Validation**: smoke test 373 checks, 0 failures (isolated HOME); sim 3 clicks/s: cycle 1 ends 38/79 coin skills (was 53/54), pacing 1.00 coin nodes/station, bank/income 0.40× avg (max 2.12×).

## Settings Menu + Pause

- **Settings autoload**: player settings in `user://settings.cfg`, separate from the progress save and applied on boot — audio (Master/Music/SFX buses created if missing, mute), desktop window (resolution 960×540–2560×1440 centered, fullscreen, VSync, FPS limit; skipped on web/mobile), particle quality (train smoke/bursts), reduce animations (passenger wander/bob, doors, menu background), show passenger names.
- **Settings panel** from the main menu and from the new pause overlay (Esc/P/HUD pause button during a station: Continuar / Configurações / Voltar ao Menu abandoning the station without end reward). Station SFX players moved to the `SFX` bus.
- **Reset moved into Settings** with double confirmation; `SaveSystem.backup_before_reset()` keeps `save.json.pre-reset.bak` (never auto-loaded, so progress does not resurrect) before `reset_progress()` + `delete_save()`. Settings survive the reset.
- **Validation**: smoke test 396 checks, 0 failures (isolated HOME; new settings/pause/reset checks).

## Card Rarities (Normal/Rara/Épica/Lendária/Mítica)

- Unified card system: each slot rolls rarity (62/24/9/3.5/0.25%) then the
  card; pool of 50 (36 reclassified + 5 epic percentages + 5 legendary and
  4 mythic rule cards). Mythic locks (Nv. 10, 1/station, first 6 choices,
  5-station cooldown), persistent pity (30/120/400-soft/800-hard slots),
  epic diminishing stacks, fragments, lock-card reroll (+50%), card album
  with titles, visual cards with sequential flip reveal.
- Validation: smoke 437 checks, 0 failures (isolated HOME); sim 3 clicks/s
  60 stations: offers Normal 64.3% / Rara 23.7% / Épica 8.6% / Lendária
  3.2% / Mítica 0.15%, chosen-card power avg 61.9.

## CraftPix Metro Train Assets and Animated Doors (2026-12-25)

- Replaced the old single-sprite train with CraftPix metro pack assets copied
  to `assets/sprites/`: carriage module `train_carriage.png`, locomotive module
  `train_locomotive.png`, and 6-frame door sheets `train_door_double.png`
  (Door1) and `train_door_single.png` (Door2).
- `Train.tscn` now composes a two-car train (600×162 at 2× nearest); the double
  doors on the carriage and single door on the locomotive animate in sync via
  `Train.gd` (`DoorDouble`/`DoorSingle` frames 0–5).
- Boarding target moved to the carriage double door (`Station.PORTA_TREM` and
  `Passenger.boarding_target` = `(440, 215)`), with narrower queue spread to
  stay inside the door; removed the old polygon doors and `train.png`.
- Applied the same CraftPix assets to the main-menu animated background
  (`MenuBackground.gd`), replacing the procedural rectangle train: the
  two-car train now crosses the rails with both doors cycling 0–5 frames.
- Added CraftPix credits in `CREDITS.md`; smoke tests updated for the animated
  doors, two-car setup, and menu train: 439 checks, 0 failures.

## CraftPix Chibi Passenger Sprites and Animations (2026-12-25)

- Replaced the old 4-variant glyph sheets (Soldier & Orc pack, now marked
  `NOT USE` in `temp/`) with 25 unique chibi characters from 9 CraftPix packs
  (`Golems`, `Reaper Man`, `Fallen Angel`, `Skeleton Crusader`, `Valkyrie`,
  `Minotaur`, `Forest Ranger`, `Dark Oracle`, `Bloody Alchemist`, 3 palette
  variants each; 2 variants reserved).
- Added `tools/build_passenger_sprites.gd` to compose three 100×100-frame
  horizontal sheets per passenger from the packs' 900×900 PNG sequences:
  `<id>_idle.png` (18 frames), `<id>_walk.png` (24 frames) and
  `<id>_hurt.png` (12 frames), cropped and downscaled with Lanczos.
- `PassengerData` now exposes `sprite` (idle), `walk_sprite` and
  `hurt_sprite`; `tools/gen_resources.py` references all three per passenger.
- `Passenger.gd` plays idle while waiting, walk while wandering/boarding and
  a one-shot hurt animation on non-lethal clicks, freezing on idle frame 0
  with reduce animations; procedural feet are hidden when a sprite exists.
  Sprites are displayed at 1.0× with linear filtering (smooth chibi art).
- Updated credits/docs; smoke tests now verify 25 unique sprites, all three
  animation sheets, and the idle/hurt/walk state transitions: 445 checks,
  0 failures.

## CraftPix Futuristic City Backgrounds and Rotating Stations (2026-12-25)

- Added the 4 full-size (2304×1296) backdrops from CraftPix *Free Futuristic
  City Pixel Art Backgrounds* to `assets/sprites/backgrounds/city_1.png`–
  `city_4.png`.
- Added `scripts/CityBackgrounds.gd`: static catalog with the 4 textures,
  city names (`Distrito Neon`, `Vila Synth`, `Torre Ciano`, `Subúrbio Âmbar`)
  and `STATIONS_PER_CITY = 5`; stations 1–5 use city 1, 6–10 city 2, 11–15
  city 3, 16–20 city 4, then the cycle repeats (configurable by one constant).
- Added `scripts/StationBackground.gd` + `StationBackground` CanvasLayer in
  `Main.tscn` (layer -10) drawing the city cover-fit behind the platform with
  a subtle dark tint. `Station.tscn` platform is now translucent (alpha 0.66)
  so the city shows through, and `Station.prepare_station()` updates the
  station label to `ESTAÇÃO N · CITY`.
- `Main.gd` applies the current `line_station` background on station start
  and on time-train repeats; `MenuBackground.gd` now draws the next station's
  city backdrop behind the CraftPix train/rails (with `MainMenu.refresh()`
  redrawing it when progress changes).
- Updated credits/docs; smoke tests cover the city cycle, distinct textures,
  layer/platform/label/menu wiring and the station 6 city switch: 462 checks,
  0 failures.

## Capacidade do trem + árvore livre (save v4)

- Assentos base 30 com partida ao lotar e HUD `🚂 n/30`; tronco Vagões (6 + 4 pós-prestígio, gate de Condutor); cartas de capacidade nas 5 raridades incl. Trem Infinito mítica.
- Duração total ×0,67 (boss isento), relógios em %/assentos, Tempo +1 s/rank, boss HP ×14.
- Árvore livre: fundação e nível-requisito fora do ciclo 1 (linear, tier atrás do boss e capstone mantidos); regra paga em moeda com custo crescente; ponto de especialização vira desconto do Condutor.
- XP por embarque + bônus trem lotado, contratos recalibrados, sink infinito +3% `100 × 1,25^n`, migração v3 com vagões retroativos e pontos→moedas.
- `sim.py` espelhado com métricas §7.4; smoke com testes novos de assentos/cartas/migração/lotação.
