# TicketRush - Knowledge Base and Architecture Summary

## Project Overview

- Godot 4.3 idle/clicker game using GDScript and the GL Compatibility renderer.
- Main scene: `res://scenes/Main.tscn`.
- Autoloads: `SaveSystem`, `GameManager`.
- Documentation in this repository is maintained in English. In-game UI strings and domain identifiers still use Portuguese names.

## Documentation Map

| File | Contents |
|------|----------|
| [Mechanics.md](Mechanics.md) | Core loop, station lifecycle, HUD/skill tree UI, save system, error handling |
| [Passenger-Types.md](Passenger-Types.md) | All 25 passenger types, stats, probabilities, spawning and boarding rules |
| [Skill-Tree.md](Skill-Tree.md) | 7 categories x 7 tiers, cost curve, effects, prerequisites, persistence |
| [Passive-Abilities.md](Passive-Abilities.md) | Run-only level-up passives: 24 abilities, 5 rarities, weights, formulas |
| [Line-and-Tiers.md](Line-and-Tiers.md) | Passenger tiers, mix/ramp, bosses, line record, save v2/migration |
| [Balance.md](Balance.md) | Formulas, balance constants, and Python simulation results |
| [Scripts.md](../02-Code/Scripts.md) | Script responsibilities, scene wiring, and smoke test coverage |
| [Devlog.md](../05-Devlog/Devlog.md) | Chronological development notes |

## Architecture

### Autoloads

- **`scripts/SaveSystem.gd`** (`SaveSystem`): reads/writes `user://save.json` as JSON with atomic write (`.tmp` + rename), `.bak` backup, fallback load from backup, and configurable path for isolated tests. Emits `game_saved` / `game_loaded`; contains no game rules.
- **`scripts/GameManager.gd`** (`GameManager`): owns all player state, economy, run-only XP/levels and passive stacks, permanent skill catalog, passenger/passive catalogs, tier mix/ramp, line/boss progression, tier unlocks/migration, purchases, bonus recomputation, and save data assembly. Loads `resources/balance.tres`, all `resources/skills/*.tres`, `resources/passengers/*.tres`, all `resources/passives/*.tres`, and the existing save in `_ready()`.

### Gameplay nodes

- **`scripts/Main.gd` + `scenes/Main.tscn`**: wires `MainMenu`, `Station`, `Train`, `HUD`, `SkillTree`, `PassiveChoice`, `StationSummary`, and `TierUnlock`. Opens on the main menu; `Iniciar Jogo` resets run state (XP/level/tickets/passives) and starts a station; level ups open the 3-option passive choice; station end converts tickets, applies boss win/loss and tier unlocks, animates the train out, shows `TierUnlock` if a tier unlocked, then shows the station summary (**Próxima Estação** / **Menu Principal**).
- **`scripts/Station.gd` + `scenes/Station.tscn`**: 30s base station timer, initial passenger wave (`4 + bonus_inicio`), two-step tier→type spawning (mix/ramp in `GameManager.get_tier_spawn_weights`), boss station mode (single boss, ends early on defeat), spawn in a 300 px disc clipped to the lower visible area, cursor hit radius (`HitRing`), continuous damage with crit/combo/knockback, and audio feedback.
- **`scripts/Passenger.gd` + `scenes/Passenger.tscn`**: clickable `Area2D` with continuous `hp_max`/`hp_atual`, HP bar, floating damage numbers, pixel-art character sprite over its colored body badge, knockback, particle feedback, and `passenger_boarded(bilhetes)` using scaled ticket rewards; boss passengers get ×20 HP, ×5 tickets, 1.35x scale, and a `BOSS` name prefix.
- **`scripts/Train.gd` + `scenes/Train.tscn`**: pixel-art `Sprite2D` locomotive (`assets/sprites/train.png`) with entrance/exit tweens at the top of the screen (`z_index = 100`, above game elements) plus boarding feedback (`+N bilhete(s)` pulse/float animation).

### UI nodes

- **`scripts/MainMenu.gd` + `scenes/MainMenu.tscn`**: main menu with **Iniciar Jogo**, **Habilidades**, and **Reiniciar Progresso** (confirmation dialog), plus current coins, level, and completed stations.
- **`scripts/HUD.gd` + `scenes/UI/HUD.tscn`**: listens to `GameManager` signals and displays coins, tickets, XP, level, and station timer during a station.
- **`scripts/StationTimer.gd` + `scenes/UI/StationTimer.tscn`**: timer label and progress bar with a low-time warning color.
- **`scripts/SkillTree.gd` + `scenes/SkillTree.tscn`**: builds the 49-node / 7-column grid from the `GameManager` catalog, pauses the tree while open, and handles purchases/feedback.
- **`scripts/SkillNode.gd` + `scenes/UI/SkillNode.tscn`**: purchase button with unlocked/locked/available states and cost display.
- **`scripts/PassiveChoice.gd` + `scenes/UI/PassiveChoice.tscn`**: run-only level-up modal showing 3 rarity-colored passive cards; pauses the game while choosing.
- **`scripts/StationSummary.gd` + `scenes/UI/StationSummary.tscn`**: end-of-station summary with tickets, coins earned, run level, total coins, and **Próxima Estação** / **Menu Principal** buttons.
- **`scripts/TierUnlock.gd` + `scenes/UI/TierUnlock.tscn`**: modal (layer 38) "Novo passageiro na plataforma!" listing the 5 passengers of a newly unlocked tier.

### Resources and data

- **`resources/balance.tres`** (`BalanceData`): `ticket_value_base`, `xp_per_ticket`, `xp_base_per_level`, `xp_level_exponent`, `spawn_interval_min`, `station_duration_min`.
- **`resources/passengers/*.tres`** (`PassengerData`): 25 passenger definitions with `nome`, `cliques_base`, `bilhetes`, `spawn_weight`, `tier` (1-5, 5 per tier), `cor`, `sprite`.
- **`resources/skills/*.tres`** (`SkillData`): 49 skill definitions (7 categories x 7 tiers) with `id`, `nome`, `categoria`, `custo`, `efeito_valor`, `pre_requisito`, `icone`, `descricao`.
- **`resources/passives/*.tres`** (`PassiveData`): 24 run-only passive definitions with `id`, `nome`, `descricao`, `categoria`, `raridade`, `peso`, `efeito_valor`, `icone`.
- **`assets/sprites/passengers/`**: 4 character PNG sprites (`soldier_idle`, `soldier_attack`, `orc_idle`, `orc_attack`) extracted from the provided Tiny RPG character pack.
- **`assets/sprites/train.png`**: pixel-art locomotive cropped from the provided `trains.png` sheet.
- **`assets/icons/`**: 7 skill category SVGs generated by `tools/gen_assets.py` (legacy passenger SVGs remain unused).
- **`assets/audio/`**: `click.wav`, `board.wav`, `station_end.wav` generated by `tools/gen_assets.py`.

## Key Rules

- Base conversion: `1 ticket = 5 coins` (`ticket_value_base`), plus `bonus_valor` from the Value skill category; passive Valor multiplies the result.
- Continuous combat: HP = `cliques_base × 10 × 1.04 ^ stations_completed`; click damage = `10 × multiplicador_forca × (1 + passive_forca) × (1 + combo_bonus)`; crit chance `5%` × `3` damage; combo `+2%` per stack up to `+50%` (25 stacks), reset on empty click; knockback groups passengers toward click center.
- Force: `multiplicador_forca = 1.25^forca_rank` (multiplicative `+25%` per node; `1.25x` to `4.77x`); nodes show breakpoints `Comum 3→2` / `Elite 12→10`.
- Cursor hit radius (Ray): `max(10.0, (55.0 + bonus_raio) * (1 + passive_raio))`; each click hits all passengers inside the ring.
- Spawn area: fixed `300 px` around the lower-center station area, clipped to the visible lower region below the train.
- Initial wave: `4 + bonus_inicio` passengers (Start skill category adds `+1` per node, up to `11`).
- Station duration: `max(3.0, (30.0 + bonus_tempo) * (1 + passive_tempo))`.
- Spawn interval: `max(0.4, (1.2 - bonus_spawn) / (1 + passive_spawn))`.
- Station scaling: HP `× 1.04 ^ stations_completed`; ticket rewards `× 1.05 ^ stations_completed`.
- Tiers: 5 tiers × 5 passengers; new saves start with Tier 1 only; two-step spawn rolls tier via mix/ramp (`tier_mix`, 8% start over 8 stations) then type by `spawn_weight`; locked tiers have zero weight.
- Line/boss: `line_station` starts at 1; multiples of 10 are boss stations (strongest type of highest unlocked tier, HP ×20, tickets ×5); boss victory ends station early and unlocks tiles 2-5 at stations 10/20/30/40; boss defeat moves line back 5 stations; `best_station` persists.
- Save v2: atomic `.tmp` + rename + `.bak` backup, fallback load from backup; legacy saves migrate with retroactive tiers at steady-state and estimated line/record.
- Skill costs by tier: `20 -> 50 -> 120 -> 300 -> 750 -> 1800 -> 4500` coins.
- Each tier above 1 requires the previous tier of the same category to be unlocked.
- XP per ticket: `round(10 * (1 + bonus_xp) * (1 + passive_xp))`; level requirement: `round(100 * level^1.0)`.
- Run state: XP, level, tickets, and active passives start at zero/level 1 every station and reset at station end; coins, completed stations, and unlocked permanent skills persist.
- Level up: each new level opens `PassiveChoice` with 3 distinct weighted passive options; choosing one stacks its bonus for the rest of the station.
- Game flow: main menu -> Iniciar Jogo -> station (level-up passive choices) -> train animation out -> main menu (permanent skills purchased only from the menu; progress persists).

## Persistence

- File: `user://save.json` (`SAVE_VERSION = 1`).
- Persisted fields: `coins`, `tickets`, `xp`, `level`, `unlocked_skills`, `stations_completed`, `line_station`, `best_station`, `unlocked_tiers`, `tier_unlock_stations`, plus `version` and `saved_at`.
- SaveSystem writes atomically (`save.json.tmp` → rename), backs up previous save to `save.json.bak`, and falls back to `.bak` on corrupt/missing primary.
- Auto-save happens at the end of each station and immediately after buying a skill.
- `GameManager.load_game()` runs at startup, ignores unknown skill IDs, recomputes bonuses, and migrates legacy saves without tier/line fields (retroactive tiers at steady-state).

## Tests and CI

- Smoke test: `res://tests/SmokeTest.tscn` (257 checks, 0 failures, isolated save path).
- CI workflow: `.github/workflows/ci.yml` imports the Godot project, checks for parse/resource errors, verifies main-scene startup, and runs the smoke test.
- Release workflow: `.github/workflows/release.yml` runs CI, exports the `Web` preset to `build/`, and deploys to the `gh-pages` branch.

## Conventions

- Static typing in GDScript (`var value: int = 0`).
- One script per responsibility; UI observes `GameManager` through signals.
- Balance data lives in `.tres` resources rather than hardcoded logic.
- Documentation is written in English; existing Portuguese identifiers and UI strings are retained for compatibility with the scripts, tests, and resources.

## Project Status

- Core gameplay loop: implemented with main menu, continuous HP/damage combat (crit, combo, knockback, floating numbers), cursor hit-radius clicking, bottom spawn area with initial wave, top train animations, 30s stations, station summary with Próxima Estação, and per-station scaling.
- Passenger resource set: 25 types wired into `Station.tscn`.
- Skill tree: 49 permanent nodes across 7 categories, prerequisites, purchase persistence, pause behavior (v3 lv20 tree is a later block).
- Passive abilities: 24 run-only passives across 5 rarity grades; 3 choices on every level up; XP/level/passives reset each station.
- Tiers/bosses/line: 5 passenger tiers (5 each), two-step mix/ramp spawn, boss every 10 line stations, tier unlock modal, boss defeat moves back 5, light ×1.04/×1.05 station scaling, save v2 atomic/backup/migration.
- Save/load: implemented and covered by smoke tests (persistent coins/skills/stations; run state always starts zeroed).
- Godot startup/import: clean under Godot 4.3 stable.
- Web export and GitHub Pages deployment: configured through CI.
