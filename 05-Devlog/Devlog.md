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
- Expanded smoke tests to 125 checks: menu-first flow, skills from menu only, train entrance/exit, hit/miss cursor clicks, Force applied at spawn, progress preservation, auto-save, and progress reset.

## Next Steps

- Add desktop export presets if native builds are needed alongside Web.
- Expand automated tests for additional passenger/station edge cases.
- Continue balance iterations using `scripts/sim.py`.
