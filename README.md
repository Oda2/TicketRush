# TicketRush - Clicker/Idle Game

TicketRush is a Godot 4.3 idle/clicker game where players click passengers arriving at a train station to earn tickets and coins. The project has a fully implemented gameplay loop, a 42-node skill tree, 25 passenger types, JSON save persistence, automated smoke tests, and a GitHub Actions pipeline that exports and deploys a Web build.

## Gameplay

- **Main menu** with **Iniciar Jogo** (start a station), **Habilidades** (buy upgrades between runs), and **Reiniciar Progresso** (reset coins, skills, level, and stations with confirmation).
- **Click/tap around passengers**: every click hits all passengers inside the cursor's circular hit radius (the ring follows the mouse).
- **Force skills** reduce the number of clicks needed to defeat each passenger; **Ray skills** increase the cursor hit radius.
- **Earn tickets and XP** when a passenger boards the train.
- **End each station** to convert tickets into coins (`1 ticket = 5 base coins`), auto-save, and return to the main menu with your progress preserved.
- **Train animation**: the train enters from above the screen when a station starts and leaves upward when the station ends.

### Skill Tree (42 nodes, 6 categories)

| Category | Effect per node | Cap at tier 7 |
|----------|-----------------|---------------|
| Ray (`raio`) | +15 px cursor hit radius | +105 px (160 px total) |
| Force (`forca`) | -1 click required per passenger (minimum 1) | -7 clicks |
| Time (`tempo`) | +2 s station duration | +14 s |
| Value (`valor`) | +1 coin per ticket | +7 coins/ticket |
| Spawn (`spawn`) | -0.1 s spawn interval (minimum 0.4 s) | -0.7 s |
| XP (`xp`) | +10% XP per ticket | +70% XP |

### Passenger Types

- **25 passenger types** defined as `.tres` resources and wired into the station spawn pool.
- Each type has base clicks, ticket reward, spawn weight, color, and an SVG sprite.
- Spawn weights determine how often each type appears; rare passengers give more tickets but require more clicks.

## Requirements

- [Godot 4.3 stable](https://godotengine.org/download/archive/4.3-stable/) for running, importing, and testing the project.
- Python 3 (optional) for the balance tools in `tools/` and `scripts/sim.py`.

## Running Locally

```bash
git clone https://github.com/oda2/TicketRush.git
cd TicketRush
```

Open `project.godot` in Godot 4.3 and press **F5**, or run from the command line:

```bash
godot --path . --import
godot --path .
```

## Tests

The smoke test covers the skill catalog, economy/XP, skill purchases and effects, save/load, and Main/Station/HUD/SkillTree integration:

```bash
godot --headless --path . --import
godot --headless --path . res://tests/SmokeTest.tscn
```

The smoke test writes to and deletes the real save file at `user://save.json`.

## CI/CD

GitHub Actions workflows use Godot 4.3 stable:

- **`.github/workflows/ci.yml`**: imports the project, fails on script/resource errors, verifies startup of the main scene, and runs the 125-check smoke test.
- **`.github/workflows/release.yml`**: runs only when a tag is pushed (for example `v1.0.0`). It runs the CI tests, exports the Web build using the `Web` preset in `export_presets.cfg`, and deploys `build/` to the `gh-pages` branch.

To enable GitHub Pages, configure the repository to serve from the `gh-pages` branch (`/` root). The deployed build lives at `https://<user>.github.io/TicketRush/`.

To publish a new Web build:

```bash
git tag v0.1.0
git push origin v0.1.0
```

Local Web export (requires Godot 4.3 Web export templates):

```bash
godot --headless --path . --export-release "Web" build/index.html
```

## Controls

- **Mouse**: move the cursor to position the hit radius ring; **left click** hits all passengers inside the ring.
- **Touch**: tap to hit all passengers inside the hit radius around the touch position.
- **Main menu**: **Iniciar Jogo** starts a station; **Habilidades** opens the skill tree (unavailable during a station); **Reiniciar Progresso** asks for confirmation and wipes the save/progress.

## Project Structure

```text
.
├── 01-GDD/                 # Balance and design documentation
├── 02-Code/                # Script and test documentation
├── 05-Devlog/              # Development log
├── assets/
│   ├── audio/              # Generated WAV sound effects
│   └── icons/              # Generated SVG sprites and skill icons
├── resources/
│   ├── balance.tres        # BalanceData resource
│   ├── passengers/         # 25 PassengerData resources
│   └── skills/             # 42 SkillData resources (6 categories x 7 tiers)
├── scenes/                 # Main, MainMenu, Station, Train, Passenger, SkillTree, UI
├── scripts/                # GDScript game logic and simulation tool
├── tests/                  # SmokeTest scene and script
├── tools/                  # Procedural asset and resource generators
├── export_presets.cfg      # Web export preset
└── project.godot           # Godot 4.3 project configuration
```

## Documentation

- [Design Summary](01-GDD/Design-Summary.md): knowledge base index and architecture overview.
- [Mechanics](01-GDD/Mechanics.md): core loop, station flow, UI, save system.
- [Passenger Types](01-GDD/Passenger-Types.md): full passenger table and spawning rules.
- [Skill Tree](01-GDD/Skill-Tree.md): categories, tiers, costs, and effects.
- [Balance](01-GDD/Balance.md): formulas, constants, and simulation results.
- [Scripts](02-Code/Scripts.md): script responsibilities and test coverage.
- [Devlog](05-Devlog/Devlog.md): chronological development notes.

## Notes

- In-game UI strings and domain identifiers currently use Portuguese terms (for example `bilhetes`, `cliques_base`, `Moedas`), while the documentation is maintained in English.
- Balance values live in `resources/balance.tres`, passenger values in `resources/passengers/*.tres`, and skill values in `resources/skills/*.tres`. Regenerate them with `python3 tools/gen_resources.py`; regenerate icons and audio with `python3 tools/gen_assets.py`.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
