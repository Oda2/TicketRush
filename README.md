# TicketRush - Clicker/Idle Game

TicketRush is a Godot 4.3 idle/clicker game where players click passengers arriving at a train station to earn tickets and coins. The project has a fully implemented gameplay loop, a 49-node skill tree, 25 passenger types, JSON save persistence, automated smoke tests, and a GitHub Actions pipeline that exports and deploys a Web build.

## Gameplay

- **Main menu** with **Iniciar Jogo** (start a station), **Habilidades** (buy upgrades between runs), and **Reiniciar Progresso** (reset coins, skills, level, and stations with confirmation).
- **Click/tap around passengers**: every click hits all passengers inside the cursor's circular hit radius (the ring follows the mouse).
- **Continuous combat**: passengers have continuous HP (`cliques_base × 10`) with HP bars and floating damage numbers; **Force skills** multiply click damage by `+25%` per node (multiplicative) and the skill nodes show breakpoints (e.g. `Comum 3→2`).
- **Crit, combo, and knockback**: every click has a 5% chance for a ×3 critical hit; consecutive hits build a combo (+2% damage per stack up to +50%, reset on an empty click); hits gently group passengers toward the click center. **Ray skills** increase the cursor hit radius.
- **Earn tickets and XP** when a passenger boards the train. XP starts at 0 every station; each level up pauses the station and offers **3 passive ability choices**.
- **Passive abilities** are run-only upgrades (24 variations across 5 rarity grades); they stack during the station and reset when the station ends.
- **Station flow**: stations last `30 s` base; ending a station shows a summary with **Próxima Estação** (continue the run without the menu) or **Menu Principal**.
- **Passenger tiers and bosses**: the 25 passengers are split into 5 tiers of 5. New saves start with Tier 1 only; each tier unlocks at the boss on stations 10/20/30/40 with a "Novo passageiro na plataforma!" screen, enters at 8% spawn share and ramps to its stage mix over 8 stations. Bosses have ×20 HP and ×5 tickets; losing to a boss moves the line back 5 stations. HP scales ×1.04 and ticket rewards ×1.05 per completed station.
- **Save**: atomic writes (`.tmp` + rename), automatic `.bak` backup, fallback load from backup, and v1→v2 migration with retroactive tiers.
- **Initial wave**: each station starts with 4 passengers at once (plus the Start/`inicio` skill bonus).
- **Bottom spawn area**: passengers spawn in a 300 px radius around the lower center of the screen, kept inside the visible area below the train.
- **End each station** to convert tickets into coins (`1 ticket = 5 base coins`), auto-save, and return to the main menu with your progress preserved.
- **Train animation**: the train stays on top of the game (`z_index = 100`) at the top of the screen, enters from above when a station starts, and leaves upward when the station ends.

### Skill Tree (49 nodes, 7 categories)

| Category | Effect per node | Cap at tier 7 |
|----------|-----------------|---------------|
| Ray (`raio`) | +15 px cursor hit radius | +105 px (160 px total) |
| Force (`forca`) | +25% click damage (multiplicative) | ×4.77 damage (1.25^7) |
| Time (`tempo`) | +2 s station duration | +14 s |
| Value (`valor`) | +1 coin per ticket | +7 coins/ticket |
| Spawn (`spawn`) | -0.1 s spawn interval (minimum 0.4 s) | -0.7 s |
| Start (`inicio`) | +1 passenger in the initial wave | +7 passengers (11 total) |
| XP (`xp`) | +10% XP per ticket | +70% XP |

### Passenger Types

- **25 passenger types** defined as `.tres` resources and wired into the station spawn pool.
- Each type has base clicks, ticket reward, spawn weight, color, and a 2D character sprite (Soldier/Orc pixel-art variants from `assets/sprites/passengers/`).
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

- **`.github/workflows/ci.yml`**: imports the project, fails on script/resource errors, verifies startup of the main scene, and runs the 257-check smoke test.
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
- **Station summary**: **Próxima Estação** starts the next station immediately; **Menu Principal** returns to the main menu.

## Project Structure

```text
.
├── 01-GDD/                 # Balance and design documentation
├── 02-Code/                # Script and test documentation
├── 05-Devlog/              # Development log
├── assets/
│   ├── audio/              # Generated WAV sound effects
│   ├── icons/              # Generated skill icons (and legacy passenger SVGs)
│   └── sprites/            # Character PNGs and train sprite
├── resources/
│   ├── balance.tres        # BalanceData resource
│   ├── passengers/         # 25 PassengerData resources
│   ├── passives/           # 24 run-only PassiveData resources
│   └── skills/             # 49 SkillData resources (7 categories x 7 tiers)
├── scenes/                 # Main, MainMenu, Station, Train, Passenger, SkillTree, UI (HUD, SkillNode, StationTimer, PassiveChoice, StationSummary)
├── scripts/                # GDScript game logic and simulation tool
├── tests/                  # SmokeTest scene and script
├── tools/                  # Procedural asset and resource generators
├── export_presets.cfg      # Web export preset
└── project.godot           # Godot 4.3 project configuration
```

## Documentation

- [Design Summary](01-GDD/Design-Summary.md): knowledge base index and architecture overview.
- [Line and Tiers](01-GDD/Line-and-Tiers.md): passenger tiers, spawn mix/ramp, bosses, save v2/migration.
- [Mechanics](01-GDD/Mechanics.md): core loop, station flow, UI, save system.
- [Passenger Types](01-GDD/Passenger-Types.md): full passenger table and spawning rules.
- [Skill Tree](01-GDD/Skill-Tree.md): permanent coin-based categories, tiers, costs, and effects.
- [Passive Abilities](01-GDD/Passive-Abilities.md): run-only level-up passives, rarities, weights, and formulas.
- [Balance](01-GDD/Balance.md): formulas, constants, and simulation results.
- [Scripts](02-Code/Scripts.md): script responsibilities and test coverage.
- [Devlog](05-Devlog/Devlog.md): chronological development notes.

## Replacing Passenger Sprites

Passenger visuals already support any `Texture2D` through `PassengerData.sprite`:

- Put a transparent PNG or SVG in `assets/sprites/passengers/` (or another `res://` folder).
- Point the passenger `.tres` `sprite = ExtResource(...)` to the imported texture, or update `tools/gen_resources.py` (`PASSENGER_SPRITES`) and rerun `python3 tools/gen_resources.py`.
- The current character sprites are 100x100 pixel-art frames displayed at `1.9x` with nearest filtering; the colored circular body remains behind the character as a visual badge. The passenger collision circle is `36 px` radius.
- The train uses `assets/sprites/train.png` (a cropped locomotive from `trains.png`) on a `Sprite2D` scaled `5x` with nearest filtering.

License-safe places to download 2D character assets:

- **Kenney** (https://kenney.nl/assets): free CC0 packs such as Toon Characters, Mini Characters, and Platformer packs; no attribution required.
- **OpenGameArt** (https://opengameart.org): many CC0/CC-BY/CC-BY-SA character sprites; always check the specific asset license.
- **itch.io** (https://itch.io/game-assets/free/tag-2d/tag-characters): free 2D character packs; check each page's license and attribution terms.
- **CraftPix Freebies** (https://craftpix.net/freebies/): free 2D character packs; free assets often require attribution or have usage limits.

## Notes

- In-game UI strings and domain identifiers currently use Portuguese terms (for example `bilhetes`, `cliques_base`, `Moedas`), while the documentation is maintained in English.
- Balance values live in `resources/balance.tres`, passenger values in `resources/passengers/*.tres`, and skill values in `resources/skills/*.tres`. Regenerate them with `python3 tools/gen_resources.py`; regenerate icons and audio with `python3 tools/gen_assets.py`.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
