# TicketRush - Clicker/Idle Game

TicketRush is a Godot 4.3 idle/clicker game where players click passengers arriving at a train station to earn tickets and coins. The project includes the full issue #3 feature set: a 78-node v3 skill tree gated by Conductor level 1–20, 25 passenger types in 5 tiers, 36 run-only passives (24 percentage passives + 12 rule cards), contracts with a daily contract, prestige/Seals/meta upgrades, album/shiny collection, idle/offline income, JSON save v3 with atomic writes and migration, a balance simulation, and an automated smoke test suite.

## Gameplay

- **Main menu** with **Iniciar Jogo** (start a station), **Habilidades** (skill tree), **Álbum**, **Meta**, **Nova Linha** (prestige), **Força Infinita**, contract list + daily reroll, and **Reiniciar Progresso** (confirmation dialog). Shows coins, **Condutor: Nv. X**, completed stations, and Seals.
- **Click/tap around passengers**: every click hits all passengers inside the cursor's circular hit radius (the ring follows the mouse).
- **Continuous combat**: passengers have continuous HP (`cliques_base × 10 × 1.04^stations_completed`) with HP bars and floating damage numbers. Damage is `10 × multiplicador_forca × rule/passive/ infinite bonuses × combo`; **Força** indicator ranks multiply click damage by `+25%` each (multiplicative, up to `1.25^10`). Force tooltips show breakpoints against real station-scaled HP.
- **Crit, combo, overkill splash, and knockback**: base 5% crit chance for ×3 damage; consecutive hits build combo (+2% damage per stack, cap 25 = +50%, reset on an empty click); hits group passengers toward the click center. Killing a passenger with excess damage splashes 50% of the excess onto other passengers inside the click radius (100% with branch node `punho_5` or rule card `regra_mao_pesada`), without recursion.
- **Conductor level (1–20)**: persistent across runs and prestige. Stations grant `20 + 2 × line_station` Conductor XP (50% on boss loss, +50% catch-up) plus performance XP (`+1` per 10 boardings, `+25%` of base when the train fills). Specialization points were retired: each Conductor level above 1 gives a **1% discount** (cap 20%) on indicator/rule nodes.
- **Skill tree (119 nodes, free)**: 75 indicator ranks (5 × 15, mastery XI–XV post-prestige), 4 **Passageiros** line nodes (tier behind its boss), 10 **Vagões** nodes (+10 seats each, Conductor-gated at Nv. 2/5/8/11/14/17 + 21/23/25/27 post-prestige, 400→45,000 coins) and 30 rule nodes across 3 branches paid in coins with growing cost (`300 × 1.35^rules_owned`). No foundation or level gate on cycle-1 indicators/rules — only linear prerequisites and exclusive capstones. Respec refunds indicators+wagons (90%, first free per prestige); rule/line nodes are preserved. **Infinite upgrades** cost `100 × 1.25^level` for +3%/level (reset on prestige).
- **Train capacity**: 30 seats base; the train **departs when full** (HUD `🚂 n/30`), boss outside the cap, family passengers take 3 seats. Capacity cards in every rarity (Banco Extra +5, Vagão Reserva +10, Trem Longo +20, Corredor em Pé +50% seats/−15% tickets, Classe Executiva −10 seats/×2 tickets, Trem Infinito mythic = no cap). Station duration is **×0.67** (boss exempt); clock effects are percentages of duration.
- **Earn tickets and XP** when a passenger boards. Run XP/level are per station; every level up pauses and offers **3 choices**: at most 1 percentage passive, and the rest from unowned rule cards (rule cards stack only once and leave the pool).
- **Run-only passives**: 24 percentage passives across 5 rarity grades plus 12 rule cards (`CARTA DE REGRA`), all listed in `01-GDD/Passive-Abilities.md`.
- **Station flow**: stations start at `12 s × 0.67` and grow with the **Tempo** indicator (`+1 s`/rank) and passives/rule cards, or end early when the train fills; ending a station shows a summary with **Próxima Estação** (continue without the menu) or **Menu Principal**. Each station uses a CraftPix city backdrop: 4 cities rotate every 5 line stations (`Distrito Neon`, `Vila Synth`, `Torre Ciano`, `Subúrbio Âmbar`) and the station label shows the current station and city; the main menu previews the next station's city.
- **Passenger tiers, line, and bosses**: 25 passengers split into 5 tiers of 5. New saves start with Tier 1 only. Boss stations every 10 line stations (10/20/30/40) spawn a single boss (strongest passenger of the highest unlocked tier, HP ×14, tickets ×5); victory records the boss and advances the line, defeat moves the line back 5 stations. Tiers are unlocked by buying the corresponding **line node** in the skill tree after defeating that boss, which opens the "Novo passageiro na plataforma!" modal; a new tier enters at 8% spawn share and ramps to its stage mix over 8 stations (after prestige: half thresholds and 4-station ramp). Ticket rewards scale ×1.01 per completed station.
- **Contracts and daily**: unlock at Conductor level 4 (or early via `magnata_3`, which adds a 4th slot). Three active contracts including one daily; pool covers boarding tiers/totals, tickets, stations, combo, bosses, spending coins, and clicks. Rewards are coins, Conductor XP (`max(3, 5 + floor(line/2))`, doubled on daily) and Seals (daily/+`magnata_6`). Daily contract can be rerolled once per day.
- **Album and shiny (Nv. 8)**: unlock at **Condutor Nv. 8** (button shows `Álbum (Nv. 8)` before that). Every boarding increments the passenger's album counter; milestones at 100/1,000 grant +1% permanent income each; complete album (all 25 types) grants ×1.5 income with capstone `magnata_colecionador`. Shiny chance is 1/200 (×5 with `magnata_colecionador`) for ×5 tickets, only after Nv. 8. Locked tiers appear as `???` in the album; unlocking a tier highlights it in the album after the modal.
- **Prestige ("Nova Linha")**: available at best station 50 or Conductor level cap. Grants Seals (`max(1, floor(best/10) + floor(level/2))`), resets coins/indicator ranks/rule nodes/infinite upgrade/line/bosses/contracts, keeps Conductor level/XP, tiers and line nodes, resets wagons too, raises the Conductor cap by +5, and re-ramps the tier mix twice as fast. Meta upgrades bought with Seals: `renda` (+5% income/level), `pontos` (+2% tree discount/level), `condutor` (+1 Conductor level), `offline` (+25% offline/level).
- **Idle/offline**: auto conductors from `maestro_5` (1) / `maestro_orquestra` (3) generate offline tickets: `120/h × 25% × conductors × (1 + 0.25 × (stage−1)) × (1 + 0.25 × meta offline)` (×2 with `magnata_imperio`), clamped to 8 hours; backwards clock yields 0. On load, pending offline tickets are collected via the "Enquanto você estava fora" modal (or automatically with `magnata_imperio`); collecting converts them to coins at the current ticket value.
- **Save**: v4 JSON (v3 saves migrate with retroactive wagons by best station and unspent specialization points converted at 150 coins/point; nothing confiscated) with atomic writes (`.tmp` + rename), automatic `.bak` backup, fallback load from backup, 8-hour offline timestamp handling, and migration of v1/v2 saves (old skill IDs mapped to indicator ranks, Spawn+Início merged into Fluxo, 100% XP-category refund, estimated Conductor level, retroactive tiers/bosses/line nodes).
- **Initial wave**: each station starts with `4 + Fluxo ranks` passengers (Fluxo also reduces spawn interval by 0.10 s per rank).
- **Full-width play area**: passengers spawn uniformly across the whole platform below the train (`Rect2(64, 320, 1152, 336)` on the 1280×720 screen — full width, from just under the train to the bottom margin), and knockback/magnet drift keep them inside that rectangle.
- **End each station** to convert tickets into coins, auto-save, and return to the summary/menu with progress preserved.
- **Train & boarding animations**: passengers wait on the platform while the train arrives from the left and brakes to a stop; only then do the timer, spawning, and clicks unlock, so the arrival never eats station time. A passenger whose HP reaches zero pays the ticket immediately and walks to the train door (shrinking/fading as they enter) instead of vanishing. When time runs out — or the boss falls — a synthesized whistle blows (two blasts, generated in code, no audio asset), clicks/spawning stop, and the train waits until everyone already boarding has entered before departing to the right; passengers left on the platform stay visible until it leaves. The summary appears after departure.

### Skill Tree v3 (78 nodes)

| Group | Count | Cost | Notes |
|-------|-------|------|-------|
| Indicators | 5 × 15 ranks = 75 | Coins by formula `round5(base × 1.75^(r−1))` (bases Fluxo 15, Força/Tempo 20, Raio 25, Valor 30) | Effects: Força +25% dmg (mult.), Raio +15 px, Tempo +2 s, Valor +4% ticket value, Fluxo −0.10 s spawn +1 initial. Staggered gates: Fluxo/Força `2r−1`, Tempo `2r`, Raio/Valor `2r+1`; mastery XI–XV at Nv. 21–29. |
| Line nodes | 4 | 120 / 350 / 900 / 3,500 | Unlock Tiers 2–5; require boss 10/20/30/40, level 5/9/13/17 and foundation 6/12/19/23. |
| Rule branches | 3 × 8 = 24 | 1 specialization point each | Punho de Ferro (damage/crit/knockback/splash/Terremoto or Executor), Maestro (ray/spawn/combo/auto conductors/Hora do Rush or Orquestra), Magnata (valor/XP/contracts/golden passenger/Império or Colecionador). |

Foundation thresholds for indicator ranks I–XV: `[0, 3, 6, 10, 14, 19, 24, 29, 33, 36, 40, 44, 48, 52, 56]` points from the other four indicators (each capped at target rank), plus width checks at ranks IV and VII. See `01-GDD/Skill-Tree.md` for full tables and migration details.

### Passenger Types

- **25 passenger types** defined as `.tres` resources, grouped into 5 tiers of 5 and wired into the station spawn pool.
- Each type has base clicks, ticket reward, spawn weight, tier, color, and its own animated 2D character (idle, walk and hurt sheets in `assets/sprites/passengers/`).
- Tier selection uses the mix/ramp weights; type selection uses `spawn_weight` normalized within the chosen tier. Bosses, golden passengers (`magnata_5`, ×10 tickets every 5 s), and shinies (1/200, ×5 tickets) modify spawning/rewards.

## Requirements

- [Godot 4.3 stable](https://godotengine.org/download/archive/4.3-stable/) for running, importing, and testing the project.
- Python 3 (optional) for the balance tools in `tools/` and `scripts/sim.py`.

## Running Locally

```bash
git clone https://github.com/oda2/TicketRush.git
cd TicketRush
```

**Before opening the project in Godot**, decode the audio assets. The
`.ogg` files travel in the repo as base64 text (`assets/audio/*.ogg.b64`,
split into `.partNN` files when large), so rebuild and verify them first:

```bash
python3 tools/decode_audio.py
```

This writes every `assets/audio/*.ogg` and checks its size and SHA-256
against the manifest in the script (use `--check` to verify without
writing). The decoded `.ogg` files stay in the working tree; re-run the
script whenever the `.b64` files change. Skipping this step leaves the
music/SFX missing and scenes that reference them fail to load.

Open `project.godot` in Godot 4.3 and press **F5**, or run from the command line:

```bash
godot --path . --import
godot --path .
```

## Tests

The smoke test covers the full feature set (catalog, economy/combat, Conductor curve, tree v3 gates/respec/rules/capstones, save atomic/backup/migration, tiers/ramp, line/boss rules, rule cards/splash, contracts/prestige/album/shiny/offline, and Main/Station/HUD/SkillTree/menu integration):

```bash
godot --headless --path . --import
godot --headless --path . res://tests/SmokeTest.tscn
```

The smoke test uses an isolated save path (`user://smoke_test_save.json`) and deletes it, so the real save at `user://save.json` is untouched.

## CI/CD

GitHub Actions workflows use Godot 4.3 stable:

- **`.github/workflows/ci.yml`**: imports the project, fails on script/resource errors, verifies startup of the main scene, and runs the 462-check smoke test.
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
- **Main menu**: **Iniciar Jogo** starts a station; **Habilidades** opens the skill tree (unavailable during a station; the **Passageiros** line section is at the top); **Álbum** (Nv. 8)/**Meta** open their panels; **Nova Linha** prestiges when available; **Força Infinita** buys the infinite upgrade; **Reiniciar Progresso** asks for confirmation and wipes the save/progress.
- **Station summary**: **Próxima Estação** starts the next station immediately; **Menu Principal** returns to the main menu.

## Project Structure

```text
.
├── 01-GDD/                 # Design, balance, systems, and tree documentation
├── 02-Code/                # Script and test documentation
├── 05-Devlog/              # Development log
├── assets/
│   ├── audio/              # Generated WAV sound effects
│   ├── icons/              # Generated skill/indicator icons
│   └── sprites/            # Passenger animation sheets, train sprites, city backgrounds
├── resources/
│   ├── balance.tres        # BalanceData resource
│   ├── passengers/         # 25 PassengerData resources (5 tiers)
│   ├── passives/           # 36 run-only PassiveData resources (24 % + 12 rule cards)
│   └── skills/             # 78 SkillData resources (50 indicators + 4 line + 24 rule)
├── scenes/                 # Main, MainMenu, Station, Train, Passenger, SkillTree, UI panels
├── scripts/                # GDScript game logic and Python balance simulation
├── tests/                  # SmokeTest scene and script (462 checks)
├── tools/                  # Procedural asset, icon, and resource generators
├── export_presets.cfg      # Web export preset
└── project.godot           # Godot 4.3 project configuration
```

## Documentation

- [Design Summary](01-GDD/Design-Summary.md): knowledge base index and architecture overview.
- [Mechanics](01-GDD/Mechanics.md): core loop, station flow, combat, UI, save system.
- [Skill Tree](01-GDD/Skill-Tree.md): v3 indicators, foundation gates, line nodes, rule branches, respec, migration.
- [Conductor, Tree, Rule Cards, Contracts, Prestige, Album, Offline](01-GDD/Conductor-Tree-and-Meta.md): blocks 5–15 summary.
- [Line and Tiers](01-GDD/Line-and-Tiers.md): passenger tiers, spawn mix/ramp, bosses, re-ramp, save v3/migration.
- [Passive Abilities](01-GDD/Passive-Abilities.md): percentage passives, rule cards, rarities, weights, selection rules.
- [Passenger Types](01-GDD/Passenger-Types.md): full passenger table, tiers, and spawning rules.
- [Balance](01-GDD/Balance.md): formulas, constants, and simulation results.
- [Scripts](02-Code/Scripts.md): script responsibilities and test coverage.
- [Devlog](05-Devlog/Devlog.md): chronological development notes.

## Passenger and Train Sprites

- Each of the 25 passenger types has a unique chibi character from 9 CraftPix packs (3 palette variants each): `assets/sprites/passengers/<id>_idle.png` (18 frames), `<id>_walk.png` (24 frames) and `<id>_hurt.png` (12 frames), all 100×100 per frame. `Passenger.gd` plays idle while waiting, walk while wandering/boarding and a one-shot hurt animation on non-lethal clicks (`reduce animations` freezes idle frame 0).
- The sheets are generated from the CraftPix PNG sequences in `temp/` (ignored by Git) by `tools/build_passenger_sprites.gd`:
  ```bash
  godot --headless --path . --script tools/build_passenger_sprites.gd
  ```
  Then run `python3 tools/gen_resources.py` to rewrite the `.tres` files (they reference each passenger's idle, walk and hurt sheets). Credits and pack names are listed in `CREDITS.md`.
- `PassengerData` accepts any `Texture2D` through `sprite` (idle), `walk_sprite` (walk/boarding) and `hurt_sprite` (damage); `walk_sprite` falls back to `sprite` when omitted and `hurt_sprite` is optional. The current sprites are smooth chibi art displayed at `1.0x` with linear filtering; the colored circular body remains behind the character as a badge and the passenger collision circle is `36 px` radius.
- The train uses `train_carriage.png` + `train_locomotive.png` (CraftPix metro pack) at `2x` with nearest filtering, plus the 6-frame door sheets `train_door_double.png` (Door1) and `train_door_single.png` (Door2) animated by `scripts/Train.gd`. The main-menu animated background (`scripts/MenuBackground.gd`) draws the same two-car train crossing the rails with its doors cycling open/closed.
- The station and menu city backdrops are `assets/sprites/backgrounds/city_1.png`–`city_4.png` (CraftPix *Free Futuristic City Pixel Art Backgrounds*), stored in full 2304×1296 and drawn cover-fit with nearest filtering. `scripts/CityBackgrounds.gd` holds the 4-city cycle and `STATIONS_PER_CITY = 5`; `StationBackground.gd` applies the city for the current `line_station` behind the translucent platform. Change `STATIONS_PER_CITY` to adjust how often the city changes.

License-safe places to download 2D character assets:

- **Kenney** (https://kenney.nl/assets): free CC0 packs such as Toon Characters, Mini Characters, and Platformer packs; no attribution required.
- **OpenGameArt** (https://opengameart.org): many CC0/CC-BY/CC-BY-SA character sprites; always check the specific asset license.
- **itch.io** (https://itch.io/game-assets/free/tag-2d/tag-characters): free 2D character packs; check each page's license and attribution terms.
- **CraftPix Freebies** (https://craftpix.net/freebies/): free 2D character packs; free assets often require attribution or have usage limits.

## Notes

- In-game UI strings and domain identifiers use Portuguese terms (for example `bilhetes`, `cliques_base`, `Moedas`, `Condutor`), while the documentation is maintained in English.
- Balance values live in `resources/balance.tres`, passenger values in `resources/passengers/*.tres`, and skill values in `resources/skills/*.tres`. Regenerate them with `python3 tools/gen_resources.py`; regenerate icons and audio with `python3 tools/gen_assets.py`.


## Android build & Google Play asset

The `Android` export preset (Gradle build, AAB format, target SDK 36,
package `com.oda2.ticketrush`) is built by `.github/workflows/release.yml`.
Google Play requires new apps to target API 36 since 31 August 2026, and
Godot 4.3/4.4 refuse to export above their default target SDK 34, so the
release workflow exports with Godot 4.6.3 (the first release whose Android
template targets SDK 36 natively) while day-to-day development and CI stay
on Godot 4.3. Exporting Android locally likewise needs Godot 4.6.3:

- Pushing a tag (e.g. `0.1.0`) runs the smoke tests, deploys the Web build
  to GitHub Pages, and generates a **signed `.aab`** attached to the GitHub
  Release for that tag (also kept as the `android-aab` run artifact).
- The tag does **not** publish to Google Play: download the `.aab` asset
  and upload it in Play Console when the release is ready to go out.
- `workflow_dispatch` (Actions → Release → Run workflow) generates the
  same asset without a tag, with optional `version_name` / `version_code`
  inputs. Without an explicit `version_code`, the workflow run number is
  used so Play always sees an increasing code.

Signing secrets (Settings → Secrets and variables → Actions), required for
a Play-uploadable bundle:

- `ANDROID_KEYSTORE_BASE64` — base64 of the upload keystore (`.jks`)
- `ANDROID_KEY_ALIAS` — key alias inside the keystore
- `ANDROID_KEY_PASSWORD` — key password (use the same password for the
  keystore itself; Godot receives a single release password)

The package name `com.oda2.ticketrush` is permanent once the first bundle
is uploaded to Play Console — confirm it before the first upload.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
