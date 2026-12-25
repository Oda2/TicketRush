# TicketRush - Knowledge Base and Architecture Summary

## Project Overview

- Godot 4.3 idle/clicker game using GDScript and the GL Compatibility renderer.
- Main scene: `res://scenes/Main.tscn`.
- Autoloads: `SaveSystem`, `GameManager`.
- Documentation in this repository is maintained in English. In-game UI strings and domain identifiers still use Portuguese names.

## Documentation Map

| File | Contents |
|------|----------|
| [Mechanics.md](Mechanics.md) | Core loop, station lifecycle, combat/rules, Conductor, UI, save system, error handling |
| [Passenger-Types.md](Passenger-Types.md) | All 25 passenger types, tiers, stats, spawning and boarding rules |
| [Skill-Tree.md](Skill-Tree.md) | v3 tree: 50 indicator ranks, foundation gates, 4 line nodes, 24 rule nodes, respec, UI, migration |
| [Conductor-Tree-and-Meta.md](Conductor-Tree-and-Meta.md) | Issue #3 blocks 5–15 summary: Conductor, rule cards, contracts, prestige/meta, album/shiny, offline |
| [Passive-Abilities.md](Passive-Abilities.md) | Run-only passives: 24 percentage passives + 12 rule cards, rarities, weights, selection rules, formulas |
| [Line-and-Tiers.md](Line-and-Tiers.md) | Passenger tiers, mix/ramp, bosses, line unlock nodes, prestige re-ramp, save v3/migration |
| [Balance.md](Balance.md) | Formulas, balance constants, cost tables, and Python simulation results |
| [Scripts.md](../02-Code/Scripts.md) | Script responsibilities, scene wiring, resources, tools, and smoke test coverage |
| [Devlog.md](../05-Devlog/Devlog.md) | Chronological development notes |

## Architecture

### Autoloads

- **`scripts/SaveSystem.gd`** (`SaveSystem`): reads/writes `user://save.json` as JSON with atomic write (`.tmp` + rename), `.bak` backup, fallback load from backup, and configurable path for isolated tests. `SAVE_VERSION = 3`. Emits `game_saved` / `game_loaded`; contains no game rules.
- **`scripts/GameManager.gd`** (`GameManager`): owns all player state, economy, run-only XP/levels and passive/rule-card stacks, Conductor level/XP/specialization points, permanent v3 skill catalog/purchases/gates/respec, infinite upgrade, passenger/passive catalogs, tier mix/ramp and effective stage, line/boss progression, boss records, contracts/daily, album/shiny, prestige/Seals/meta upgrades, offline calculation/collection, save data assembly, and migration. Loads `resources/balance.tres`, all `resources/skills/*.tres`, `resources/passengers/*.tres`, `resources/passives/*.tres`, and the existing save in `_ready()`.

### Gameplay nodes

- **`scripts/Main.gd` + `scenes/Main.tscn`**: wires `MainMenu`, `StationBackground`, `Station`, `Train`, `HUD`, `SkillTree`, `PassiveChoice`, `StationSummary`, `TierUnlock`, and `OfflineCollection`. Opens on the main menu (showing offline modal if pending); `Iniciar Jogo` resets run state, applies the current city background, and starts a station; level ups open the 3-option passive choice; station end converts tickets, applies Conductor XP/boss/line updates, animates the train out, shows pending `TierUnlock` modals, then `StationSummary`; closing the skill tree shows pending tier unlocks and refreshes the menu.
- **`scripts/CityBackgrounds.gd` + `scripts/StationBackground.gd`**: 4 CraftPix city backgrounds cycling every `STATIONS_PER_CITY = 5` line stations (`Distrito Neon`, `Vila Synth`, `Torre Ciano`, `Subúrbio Âmbar`). `StationBackground` (CanvasLayer -10) applies the city texture for `GameManager.line_station` behind the translucent platform; `Main` refreshes it on station start/time-train repeat.
- **`scripts/Station.gd` + `scenes/Station.tscn`**: 12 s base station timer, initial wave (`4 + Fluxo`), two-step tier→type spawning, boss station mode (single boss, ends early on defeat), spawn disc clipped to the lower visible area, cursor hit radius (`HitRing`), continuous damage with crit/combo/knockback/overkill splash, rule-node/card effects (Terremoto, Executor, auto conductors, golden passenger, school group spawns, Domino, Segunda Chance, VIP), contract event notifications, audio feedback, and a label showing the current station number and city.
- **`scripts/Passenger.gd` + `scenes/Passenger.tscn`**: clickable `Area2D` with continuous HP, animated chibi character (idle 18 frames, walk 24, hurt 12) over a colored body badge, knockback, particle feedback, shiny/golden rolls and visuals, boss scaling, Domino boarding signal, and ticket rewards including shiny/golden/boss/crit bonuses.
- **`scripts/Train.gd` + `scenes/Train.tscn`**: two-car pixel-art metro train from the CraftPix pack (carriage `assets/sprites/train_carriage.png` + locomotive `assets/sprites/train_locomotive.png`) with 6-frame animated doors (`train_door_double.png`, `train_door_single.png`), entrance/exit tweens at the top (`z_index = 100`), and boarding feedback.

### UI nodes

- **`scripts/MainMenu.gd` + `scenes/MainMenu.tscn`**: main menu with **Iniciar Jogo**, **Habilidades**, **Álbum**, **Meta**, **Nova Linha** (prestige), **Força Infinita**, contract list + **Rerrolar Contrato Diário**, **Reiniciar Progresso** (confirmation), and stats (coins, **Condutor: Nv. X**, stations, Seals). `MenuBackground` draws the next station's CraftPix city backdrop with the CraftPix two-car metro train and cycling 6-frame doors.
- **`scripts/HUD.gd` + `scenes/UI/HUD.tscn`**: displays coins, tickets, XP, run level, passive count, combo, Conductor level, and station timer.
- **`scripts/StationTimer.gd` + `scenes/UI/StationTimer.tscn`**: timer label and progress bar with low-time warning color.
- **`scripts/SkillTree.gd` + `scenes/SkillTree.tscn`**: builds the 78-node v3 tree (5×10 indicators, top **Passageiros** line section (4 nodes + silhouettes/names + `+% bilhetes/passageiro`), indicators, 3 branch columns), header with Conductor/coins/points, foundation footer, respec button, pause/resume behavior, and purchase feedback.
- **`scripts/SkillNode.gd` + `scenes/UI/SkillNode.tscn`**: node button with 4 lock states, tooltips including effect, Force breakpoints, rank/level/foundation, payback and tier passenger list; emits `purchase_requested`.
- **`scripts/PassiveChoice.gd` + `scenes/UI/PassiveChoice.tscn`**: run-only level-up modal showing 3 rarity/rule cards; pauses while choosing.
- **`scripts/StationSummary.gd` + `scenes/UI/StationSummary.tscn`**: end-of-station summary with tickets, coins, run level, Conductor level/XP, total coins, and **Próxima Estação** / **Menu Principal**.
- **`scripts/TierUnlock.gd` + `scenes/UI/TierUnlock.tscn`**: modal (layer 38) "Novo passageiro na plataforma!" listing the 5 passengers of a newly unlocked tier.
- **`scripts/AlbumPanel.gd` + `scenes/UI/AlbumPanel.tscn`**: album per tier with counts, milestone stars, locked tiers `???`, shiny/milestone summary.
- **`scripts/MetaPanel.gd` + `scenes/UI/MetaPanel.tscn`**: meta-upgrade shop spending Seals (renda, pontos, condutor, offline).
- **`scripts/OfflineCollection.gd` + `scenes/UI/OfflineCollection.tscn`**: "Enquanto você estava fora" modal showing pending offline tickets and coin equivalent with **Coletar**.

### Resources and data

- **`resources/balance.tres`** (`BalanceData`): all core coefficients — economy/XP, station/spawn, scaling, tier mix/ramp/bosses, combat/splash, Conductor curve/cap/prestige/respec, foundation/line/meta costs, auto conductor/golden/shiny/album/offline parameters, and `album_unlock_level = 8`.
- **`resources/passengers/*.tres`** (`PassengerData`): 25 definitions with `nome`, `cliques_base`, `bilhetes`, `spawn_weight`, `tier` (1–5, 5 per tier), `cor`, `sprite` (idle), `walk_sprite` and `hurt_sprite`.
- **`resources/skills/*.tres`** (`SkillData`): 78 definitions:
  - 50 indicators (`tipo = "indicador"`): `categoria` in `forca/raio/tempo/valor/fluxo`, `rank` 1–10, `nivel_requisito`, `fundacao_requisito`, `custo`, `payback_estacoes`, `pre_requisito`, `icone`, `descricao`.
  - 4 line nodes (`tipo = "linha"`): `tier_desbloqueado`, `nivel_requisito`, `fundacao_requisito`, `custo`.
  - 24 rule nodes (`tipo = "regra"`): `ramo`, `rank`, `nivel_requisito`, `custo_pontos`, `exclusivo_grupo`, `pre_requisito`.
- **`resources/passives/*.tres`** (`PassiveData`): 24 percentage passives (`tipo = "percentual"`, 5 rarities) + 12 rule cards (`tipo = "regra"`, rarity `regra`), with `categoria`, `peso`, `efeito_valor`, `icone`.
- **`assets/sprites/passengers/`**: 75 animation sheets (25 unique CraftPix chibi characters × `idle` 18 frames / `walk` 24 frames / `hurt` 12 frames, 100×100 per frame), generated by `tools/build_passenger_sprites.gd`.
- **`assets/sprites/train_*.png`**: CraftPix metro pack carriage/locomotive modules and 6-frame door sprite sheets (double door for boarding, single locomotive door).
- **`assets/sprites/backgrounds/city_1.png`–`city_4.png`**: 4 CraftPix futuristic city backdrops (2304×1296), assigned to stations by `CityBackgrounds` (5 stations per city, cycling) and previewed in the main menu.
- **`assets/icons/`**: skill/indicator SVGs generated by `tools/gen_assets.py` (includes `skill_fluxo.svg`).
- **`assets/audio/`**: `click.wav`, `board.wav`, `station_end.wav`.

## Key Rules

- **Economy**: base `1 ticket = 5 coins`; `ticket_value = max(1, round((5 + bonus_valor) × (1 + passive_valor)))`; end of station converts `tickets × ticket_value`; income multipliers from meta/album apply to ticket rewards.
- **Combat**: continuous HP `cliques_base × 10 × 1.04^stations × rule HP modifiers`; click damage `10 × click_power × (1 + combo) × apito_final × crit`; base crit 5% ×3; combo +2%/stack cap 25 (reset on empty click); overkill splash 50% (100% with Splash/Mão Pesada); knockback groups passengers; branch effects add Terremoto/Executor/auto conductors/golden/shiny/VIP/Domino.
- **Run progression**: XP/level/tickets/active passives reset every station and on `start_run_state()`; XP per ticket `round($bilhetes × 10 × (1 + bonus_xp) × (1 + passive_xp))`; level requirement `round(100 × level)`; every level opens 3 choices (≤1 percentage passive, rest unowned rule cards, rule cards max 1 stack).
- **Conductor**: lv1–20 base cap; XP `20 + 2 × line_station` per station (50% boss loss, 1.5× catch-up), curve `round(25 × ((lv+1)^1.7 − lv^1.7))`; +1 specialization point on even levels; cap +5 per prestige; shown in HUD/menu/summary/tree.
- **Tree**: 75 indicators ×15 ranks with staggered gates (Fluxo/Força `2r−1`, Tempo `2r`, Raio/Valor `2r+1`; mastery XI–XV Nv. 21–29), foundation `[0,3,6,10,14,19,24,29,33,36,40,44,48,52,56]`, formula costs `round5(base × 1.75^(r−1))`; 4 line nodes (300/900/2,500/7,000) unlock Tiers 2–5; 30 rule nodes (6 post-prestige sinks cost point + coins); respec refunds 90% of price paid (first per cycle free); infinite upgrades all indicators `100 × 1.35^level`.
- **Tiers/line/bosses**: 5 tiers × 5 passengers, new save Tier 1 only; two-step tier/type spawn; stage = highest unlocked tier; new tier 8% ramp over 8 stations; boss every 10 line stations (strongest of highest tier, HP ×20, tickets ×5); boss win records boss + advances, loss moves back 5; tier unlock happens by buying line node; after prestige re-ramp at half thresholds (5/10/15/20) and 4-station ramp; `best_station` persists.
- **Contracts**: unlock at Conductor lv4 or `magnata_3`; 3 slots (4 with `magnata_3`), one daily; 15 templates; rewards coins + Conductor XP (`max(3, 5 + floor(line/2))`, doubled daily) + seals (daily/+magnata_6); daily reroll 1×/day; board-tier contracts only request unlocked tiers.
- **Album/shiny (Nv. 8)**: unlock at Condutor Nv. 8 (menu button `Álbum (Nv. 8)`, shiny chance 0 before Nv. 8); album counts per passenger; milestones 100/1,000 give +1% income each; complete album ×1.5 with Colecionador; shiny 1/200 (×5 chance with Colecionador) ×5 tickets.
- **Prestige/meta**: available at best 50 or level cap; seals `max(1, floor(best/10)+floor(level/2))`; resets coins/indicators/rules/infinite/line/bosses/contracts and `conductor_xp` to 0, keeps Conductor level, tiers, line nodes, album, meta upgrades, seals; points `floor(level/2)+meta_pontos`; cap +5; meta upgrades costs `[1,2,3,5]` capped at 5.
- **Offline**: requires auto conductors; rate `120/h × 0.25 × conductors × (1 + 0.25 × (stage−1)) × (1 + 0.25 × meta_offline) × 2^(magnata_imperio)`; elapsed clamped `[0, 8h]`; pending tickets collected via modal or auto with Império; converts to coins at `ticket_value`.
- **Game flow**: main menu → Iniciar Jogo → station (level-up choices) → train animation out → pending tier unlocks → summary (Próxima Estação / Menu Principal); skills/album/meta/prestige/infinite only from menu.

## Persistence

- File: `user://save.json` (`SAVE_VERSION = 3`).
- Persisted fields: `coins`, `tickets`, `xp`, `level`, `unlocked_skills`, `stations_completed`, `line_station`, `best_station`, `unlocked_tiers`, `tier_unlock_stations`, `bosses_defeated`, `conductor_level`, `conductor_xp`, `special_points`, `prestige_count`, `seals`, `meta_upgrades`, `infinite_forca_level`, `respec_free_used`, `contracts`, `daily_contract_date`, `daily_contract_rerolled`, `contract_seq`, `album_counts`, `last_seen_at`, plus `version` and `saved_at`.
- `SaveSystem` writes atomically (`save.json.tmp` → rename), backs up previous save to `save.json.bak`, and falls back to `.bak` on corrupt/missing primary.
- Auto-save happens at station end and immediately after skill/infinite/meta/respec/prestige/offline collection purchases. `SaveSystem.backup_current()` snapshots a valid primary save to `.bak` before migration.
- `GameManager.load_game()` runs at startup, migrates legacy saves (v1/v2 skill mapping, XP refund, retroactive tiers/bosses/line nodes, estimated Conductor level), ignores unknown v3 skill IDs, recomputes bonuses, and computes pending offline tickets.

## Tests and CI

- Smoke test: `res://tests/SmokeTest.tscn` (**462 checks, 0 failures**, isolated save path `user://smoke_test_save.json`).
- Coverage highlights: catalog counts (78 skills/36 passives/25 passengers), city background cycle and station/menu switching, economy/combat/scaling, Conductor curve/cap/points, tree v3 locks/costs/foundation/capstones/respec/line unlocks/pending modal, save atomic/backup/migration, tiers/ramp/re-ramp, line/boss rules, rule cards/overkill splash, contracts/daily/reroll + Conductor XP, album/shiny Nv. 8 gate/milestones, free respec per prestige, pre-migration backup, offline formula/clamping/clock/collection/auto, prestige/seals/meta, Main/Menu/HUD/SkillTree (Passageiros top/silhouettes/tooltips)/Station/Summary integration, album auto-open, and reset flow.
- CI workflow: `.github/workflows/ci.yml` imports the Godot project, checks for parse/resource errors, verifies main-scene startup, and runs the smoke test.
- Release workflow: `.github/workflows/release.yml` runs CI, exports the `Web` preset to `build/`, and deploys to the `gh-pages` branch.

## Conventions

- Static typing in GDScript (`var value: int = 0`).
- One script per responsibility; UI observes `GameManager` through signals.
- Balance data lives in `.tres` resources rather than hardcoded logic.
- Documentation is written in English; existing Portuguese identifiers and UI strings are retained for compatibility with the scripts, tests, and resources.

## Project Status

- Core gameplay loop: implemented with main menu, CraftPix city station backgrounds (4 cities, change every 5 stations), continuous HP/damage combat (crit, combo, knockback, overkill splash, floating numbers), cursor hit-radius clicking, bottom spawn area with initial wave, top train animations, 12s base stations (growing with Tempo indicator/passives), station summary with Próxima Estação, and per-station scaling.
- Passenger resource set: 25 types in 5 tiers of 5 wired into `Station.tscn`, with golden/shiny/boss variants.
- Skill tree: full 109-node tree with Conductor 1–20 gates, foundation thresholds, price-per-value costs, 4 line nodes, 3 rule branches/capstones, respec (first free per prestige, then 90%), infinite upgrade, UI lock states/tooltips with top Passageiros section, and v1/v2 migration.
- Passive abilities: 24 percentage passives + 12 rule cards; 3 choices per level up; rule cards non-stacking; mechanics wired in Station/Passenger/GameManager.
- Tiers/bosses/line: 5 passenger tiers, two-step mix/ramp spawn, boss every 10 line stations, tier unlock via line nodes + modal, boss defeat moves back 5, prestige re-ramp, ×1.04/×1.01 scaling.
- Meta systems: contracts + daily reroll + Conductor XP, album/milestones/shiny (Nv. 8), prestige/Seals/meta upgrades + free respec, idle/offline collection and auto-collect.
- Save/load: v3 atomic/backup/fallback and migration; run state always starts zeroed.
- Godot startup/import: clean under Godot 4.3 stable; smoke test 462 checks/0 failures.
- Balance simulation and documentation updated for issue #3; Web export/GitHub Pages deployment configured through CI.
