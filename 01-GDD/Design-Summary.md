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
| [Balance.md](Balance.md) | Formulas, balance constants, and Python simulation results |
| [Scripts.md](../02-Code/Scripts.md) | Script responsibilities, scene wiring, and smoke test coverage |
| [Devlog.md](../05-Devlog/Devlog.md) | Chronological development notes |

## Architecture

### Autoloads

- **`scripts/SaveSystem.gd`** (`SaveSystem`): reads/writes `user://save.json` as JSON. It only serializes dictionaries and emits `game_saved` / `game_loaded`; it contains no game rules.
- **`scripts/GameManager.gd`** (`GameManager`): owns all player state, economy, run-only XP/levels and passive stacks, permanent skill catalog, passive catalog, purchases, bonus recomputation, and save data assembly. Loads `resources/balance.tres`, all `resources/skills/*.tres`, all `resources/passives/*.tres`, and the existing save in `_ready()`.

### Gameplay nodes

- **`scripts/Main.gd` + `scenes/Main.tscn`**: wires `MainMenu`, `Station`, `Train`, `HUD`, `SkillTree`, and `PassiveChoice`. Opens on the main menu; `Iniciar Jogo` resets run state (XP/level/tickets/passives) and starts a station; level ups open the 3-option passive choice and pause the station; station end converts tickets to coins and returns to the menu after the train exit animation.
- **`scripts/Station.gd` + `scenes/Station.tscn`**: station timer, initial passenger wave (`4 + bonus_inicio`), weighted passenger spawning in a 300 px disc clipped to the lower visible area, mouse/touch click handling with cursor hit radius (`HitRing`), and audio feedback. Loads all 25 passenger resources.
- **`scripts/Passenger.gd` + `scenes/Passenger.tscn`**: clickable `Area2D` that applies the Force bonus at spawn, shows a pixel-art character sprite over its colored body badge, plays scale/particle feedback when hit by `Station.process_click_at()`, and emits `passenger_boarded` when defeated.
- **`scripts/Train.gd` + `scenes/Train.tscn`**: pixel-art `Sprite2D` locomotive (`assets/sprites/train.png`) with entrance/exit tweens at the top of the screen (`z_index = 100`, above game elements) plus boarding feedback (`+N bilhete(s)` pulse/float animation).

### UI nodes

- **`scripts/MainMenu.gd` + `scenes/MainMenu.tscn`**: main menu with **Iniciar Jogo**, **Habilidades**, and **Reiniciar Progresso** (confirmation dialog), plus current coins, level, and completed stations.
- **`scripts/HUD.gd` + `scenes/UI/HUD.tscn`**: listens to `GameManager` signals and displays coins, tickets, XP, level, and station timer during a station.
- **`scripts/StationTimer.gd` + `scenes/UI/StationTimer.tscn`**: timer label and progress bar with a low-time warning color.
- **`scripts/SkillTree.gd` + `scenes/SkillTree.tscn`**: builds the 49-node / 7-column grid from the `GameManager` catalog, pauses the tree while open, and handles purchases/feedback.
- **`scripts/SkillNode.gd` + `scenes/UI/SkillNode.tscn`**: purchase button with unlocked/locked/available states and cost display.
- **`scripts/PassiveChoice.gd` + `scenes/UI/PassiveChoice.tscn`**: run-only level-up modal showing 3 rarity-colored passive cards; pauses the game while choosing.

### Resources and data

- **`resources/balance.tres`** (`BalanceData`): `ticket_value_base`, `xp_per_ticket`, `xp_base_per_level`, `xp_level_exponent`, `spawn_interval_min`, `station_duration_min`.
- **`resources/passengers/*.tres`** (`PassengerData`): 25 passenger definitions with `nome`, `cliques_base`, `bilhetes`, `spawn_weight`, `cor`, `sprite`.
- **`resources/skills/*.tres`** (`SkillData`): 49 skill definitions (7 categories x 7 tiers) with `id`, `nome`, `categoria`, `custo`, `efeito_valor`, `pre_requisito`, `icone`, `descricao`.
- **`resources/passives/*.tres`** (`PassiveData`): 24 run-only passive definitions with `id`, `nome`, `descricao`, `categoria`, `raridade`, `peso`, `efeito_valor`, `icone`.
- **`assets/sprites/passengers/`**: 4 character PNG sprites (`soldier_idle`, `soldier_attack`, `orc_idle`, `orc_attack`) extracted from the provided Tiny RPG character pack.
- **`assets/sprites/train.png`**: pixel-art locomotive cropped from the provided `trains.png` sheet.
- **`assets/icons/`**: 7 skill category SVGs generated by `tools/gen_assets.py` (legacy passenger SVGs remain unused).
- **`assets/audio/`**: `click.wav`, `board.wav`, `station_end.wav` generated by `tools/gen_assets.py`.

## Key Rules

- Base conversion: `1 ticket = 5 coins` (`ticket_value_base`), plus `bonus_valor` from the Value skill category; passive Valor multiplies the result.
- Force formula: `click_power = 1.0 + bonus_forca + passive_forca`; `cliques = max(1, ceil(cliques_base / click_power))`. Force nodes give `+10%` (tier 1) and `+20%` (tiers 2-7), so tier 3 gives `1.5x` (3 clicks -> 2) and full category gives `2.3x`.
- Cursor hit radius (Ray): `max(10.0, (55.0 + bonus_raio) * (1 + passive_raio))`; each click hits all passengers inside the ring.
- Spawn area: fixed `300 px` around the lower-center station area, clipped to the visible lower region below the train.
- Initial wave: `4 + bonus_inicio` passengers (Start skill category adds `+1` per node, up to `11`).
- Station duration: `max(3.0, (10.0 + bonus_tempo) * (1 + passive_tempo))`.
- Spawn interval: `max(0.4, (1.2 - bonus_spawn) / (1 + passive_spawn))`.
- Skill costs by tier: `20 -> 50 -> 120 -> 300 -> 750 -> 1800 -> 4500` coins.
- Each tier above 1 requires the previous tier of the same category to be unlocked.
- XP per ticket: `round(10 * (1 + bonus_xp) * (1 + passive_xp))`; level requirement: `round(100 * level^1.0)`.
- Run state: XP, level, tickets, and active passives start at zero/level 1 every station and reset at station end; coins, completed stations, and unlocked permanent skills persist.
- Level up: each new level opens `PassiveChoice` with 3 distinct weighted passive options; choosing one stacks its bonus for the rest of the station.
- Game flow: main menu -> Iniciar Jogo -> station (level-up passive choices) -> train animation out -> main menu (permanent skills purchased only from the menu; progress persists).

## Persistence

- File: `user://save.json` (`SAVE_VERSION = 1`).
- Persisted fields: `coins`, `tickets`, `xp`, `level`, `unlocked_skills`, `stations_completed`, plus `version` and `saved_at`.
- Auto-save happens at the end of each station and immediately after buying a skill.
- `GameManager.load_game()` runs at startup, ignores unknown skill IDs, and recomputes all bonuses.

## Tests and CI

- Smoke test: `res://tests/SmokeTest.tscn` (171 checks, 0 failures).
- CI workflow: `.github/workflows/ci.yml` imports the Godot project, checks for parse/resource errors, verifies main-scene startup, and runs the smoke test.
- Release workflow: `.github/workflows/release.yml` runs CI, exports the `Web` preset to `build/`, and deploys to the `gh-pages` branch.

## Conventions

- Static typing in GDScript (`var value: int = 0`).
- One script per responsibility; UI observes `GameManager` through signals.
- Balance data lives in `.tres` resources rather than hardcoded logic.
- Documentation is written in English; existing Portuguese identifiers and UI strings are retained for compatibility with the scripts, tests, and resources.

## Project Status

- Core gameplay loop: implemented with main menu, cursor hit-radius clicking, bottom spawn area with initial wave, and top train animations (train above game elements).
- Passenger resource set: 25 types wired into `Station.tscn`.
- Skill tree: 49 permanent nodes across 7 categories, prerequisites, purchase persistence, pause behavior.
- Passive abilities: 24 run-only passives across 5 rarity grades; 3 choices on every level up; XP/level/passives reset each station.
- Save/load: implemented and covered by smoke tests (persistent coins/skills/stations; run state always starts zeroed).
- Godot startup/import: clean under Godot 4.3 stable.
- Web export and GitHub Pages deployment: configured through CI.
