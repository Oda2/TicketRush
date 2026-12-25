<div align="center">

[![CI](https://github.com/Oda2/TicketRush/actions/workflows/ci.yml/badge.svg)](https://github.com/Oda2/TicketRush/actions/workflows/ci.yml)
[![Release](https://github.com/Oda2/TicketRush/actions/workflows/release.yml/badge.svg)](https://github.com/Oda2/TicketRush/actions/workflows/release.yml)
[![Play in browser](https://img.shields.io/badge/▶_play-GitHub_Pages-2ea44f)](https://oda2.github.io/TicketRush/)
[![Godot 4.3](https://img.shields.io/badge/Godot-4.3-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org/download/archive/4.3-stable/)
[![MIT License](https://img.shields.io/badge/license-MIT-yellow.svg)](LICENSE)
[![Last commit](https://img.shields.io/github/last-commit/Oda2/TicketRush)](https://github.com/Oda2/TicketRush/commits/main)

# 🚂 TicketRush

**Train station clicker/idle** — click passengers, fill the train,
collect rare cards and grow the line station after station.

<img src="assets/sprites/train_locomotive.png" width="300" alt="TicketRush locomotive">
<img src="assets/sprites/train_carriage.png" width="300" alt="TicketRush carriage">


🎮 **[Play now in your browser](https://oda2.github.io/TicketRush/)** · 📱 Android via Google Play (in preparation)

</div>

---

## 🎯 The game

You're the conductor. Passengers arrive at the platform, you click them to
sell tickets and get them aboard — but the train has **limited seats**
(30 at first) and departs when full or when time runs out. Tickets become
coins, coins become skills, and every 10 stations a **boss** guards the
next passenger line.

## ✨ Highlights

- 🪑 **Train capacity** — 30 base seats, the **Wagons** branch (+10 per node)
  and capacity cards; the train departs when full.
- 🌳 **Free skill tree (119 nodes)** — 5 stats × 15 ranks,
  passenger lines, wagons and coin-paid rules; no foundation gates
  in cycle 1, you choose the order.
- 🃏 **Passive cards with rarity** — Normal, Rare, Epic, Legendary and
  **Mythic** (0.25%), with persistent pity, a collection album and fragments.
- 👥 **25 passengers in 5 tiers** — from Common to VIP Ultimate, with
  behaviors (hurried ⏰, shielded 🛡, family 👨‍👩‍👧, thief 💰),
  shinies ✨ and a boss every 10 stations.
- 🌦️ **Station events** — Rush Hour, Rain, Delayed Train, Festival
  and Crowded Platform.
- 🎖️ **Conductor, contracts and prestige** — permanent level, daily
  contracts, "New Line" with Seals and meta-upgrades, offline income.
- 🎵 **CC0 music and sounds**, animated menu, train smoke and doors,
  passengers walking around the platform.
- ⚙️ **Settings** — volumes, window/fullscreen on PC, particles,
  reduced animations, pause (Esc/P) and save reset with backup.

<div align="center">
<img src="assets/sprites/backgrounds/city_1.png" width="720" alt="Futuristic city, station background">
<br><em>One of the 4 cities on the route — scenery changes every 5 stations.</em>
</div>

## 🕹️ How to play

| Action | Control |
|---|---|
| Sell ticket / board | Click or tap — hits every passenger inside the cursor ring |
| Pause | `Esc` or `P` (or the ❚❚ HUD button) |
| Choose a card | Click one of 3 cards when leveling up in a station |
| Buy a skill | Menu → **Skills** |
| Prestige | Menu → **New Line** (from station 50) |

On your first run, a 5-step **guided tutorial** follows your actions
(skippable, and replayable in Settings → Help).

## 👥 Passengers

Each passenger has its own animation (idle, walking and hurt) in
`assets/sprites/passengers/`. Below, each one's portrait:

**⭐ Tier 1 — Common**

| <img src="assets/readme/comum.png" width="110" alt="Comum"><br>**Comum** | <img src="assets/readme/comum_solteiro.png" width="110" alt="Comum Solteiro"><br>**Comum Solteiro** | <img src="assets/readme/comum_veloz.png" width="110" alt="Comum Veloz"><br>**Comum Veloz** | <img src="assets/readme/estudante.png" width="110" alt="Estudante"><br>**Estudante** | <img src="assets/readme/peregrino.png" width="110" alt="Peregrino"><br>**Peregrino** |
| :---: | :---: | :---: | :---: | :---: |

**⭐⭐ Tier 2 — Regular**

| <img src="assets/readme/comum_pacifico.png" width="110" alt="Comum Pacífico"><br>**Comum Pacífico** | <img src="assets/readme/digital_nomad.png" width="110" alt="Digital Nomad"><br>**Digital Nomad** | <img src="assets/readme/negociador.png" width="110" alt="Negociador"><br>**Negociador** | <img src="assets/readme/trabalhador.png" width="110" alt="Trabalhador"><br>**Trabalhador** | <img src="assets/readme/viajante.png" width="110" alt="Viajante"><br>**Viajante** |
| :---: | :---: | :---: | :---: | :---: |

**⭐⭐⭐ Tier 3 — Premium**

| <img src="assets/readme/atleta.png" width="110" alt="Atleta"><br>**Atleta** | <img src="assets/readme/empreendedor.png" width="110" alt="Empreendedor"><br>**Empreendedor** | <img src="assets/readme/empresario.png" width="110" alt="Empresário"><br>**Empresário** | <img src="assets/readme/forte.png" width="110" alt="Forte"><br>**Forte** | <img src="assets/readme/turista.png" width="110" alt="Turista"><br>**Turista** |
| :---: | :---: | :---: | :---: | :---: |

**⭐⭐⭐⭐ Tier 4 — Elite**

| <img src="assets/readme/artista.png" width="110" alt="Artista"><br>**Artista** | <img src="assets/readme/artista_plastico.png" width="110" alt="Artista Plástico"><br>**Artista Plástico** | <img src="assets/readme/celebridade.png" width="110" alt="Celebridade"><br>**Celebridade** | <img src="assets/readme/elite.png" width="110" alt="Elite"><br>**Elite** | <img src="assets/readme/gancho_principal.png" width="110" alt="Gancho Principal"><br>**Gancho Principal** |
| :---: | :---: | :---: | :---: | :---: |

**👑 Tier 5 — Legendary**

| <img src="assets/readme/high_roller.png" width="110" alt="High Roller"><br>**High Roller** | <img src="assets/readme/lenda_viva.png" width="110" alt="Lenda Viva"><br>**Lenda Viva** | <img src="assets/readme/lendario.png" width="110" alt="Lendário"><br>**Lendário** | <img src="assets/readme/mega_sorte.png" width="110" alt="Mega Sorte"><br>**Mega Sorte** | <img src="assets/readme/vip_ultimate.png" width="110" alt="VIP Ultimate"><br>**VIP Ultimate** |
| :---: | :---: | :---: | :---: | :---: |

## 🚀 Running locally

Requires [Godot 4.3 stable](https://godotengine.org/download/archive/4.3-stable/)
(Python 3 is optional, for the balancing tools).

```bash
git clone https://github.com/Oda2/TicketRush.git
cd TicketRush
godot --path . --import
godot --path .
```

Or open `project.godot` in the Godot editor and press **F5**. Audio files
(`.ogg`) are already in the repo — no extra step needed.

## 🧪 Tests

Headless smoke suite (isolated save, doesn't touch your progress):

```bash
godot --headless --path . --import
godot --headless --path . res://tests/SmokeTest.tscn
```

CI runs import + startup + smoke on every push/PR
([`.github/workflows/ci.yml`](.github/workflows/ci.yml)).

## ⚖️ Balancing

- Values in `resources/balance.tres`, passengers in
  `resources/passengers/*.tres`, skills in `resources/skills/*.tres` and
  cards in `resources/passives/*.tres` — regenerable with
  `python3 tools/gen_resources.py`.
- `scripts/sim.py` simulates the economy (income, purchase pacing, boss,
  prestige) to validate balance changes before they enter the game.
- Decisions and numbers are documented in [`01-GDD/`](01-GDD/), starting
  with the [design summary](01-GDD/Design-Summary.md) and
  [balancing](01-GDD/Balance.md).

## 🏗️ Architecture

```text
.
├── 01-GDD/          # 📐 Design, balancing and systems
├── 02-Code/         # 📝 Script documentation
├── 05-Devlog/       # 🗒️ Development diary
├── assets/
│   ├── audio/       # 🎵 Music and SFX (CC0)
│   ├── icons/       # 🎨 Skill/stat icons
│   └── sprites/     # 🚂 Train, passengers and city backgrounds
├── resources/       # ⚖️ balance.tres + passengers, cards and skills
├── scenes/          # 🎬 Main, menu, station, train, tree, panels
├── scripts/         # 💻 GDScript logic + Python simulation
├── tests/           # 🧪 Smoke test headless
├── tools/           # 🔧 Asset and resource generators
└── project.godot    # Godot 4.3
```

The save is versioned JSON with atomic writes, automatic backup and
migration between versions — old progress is never confiscated.

## 📦 Releases

- **Web**: pushing a tag (e.g. `0.1.0`) runs tests, exports and publishes to
  [GitHub Pages](https://oda2.github.io/TicketRush/).
- **Android**: the same workflow builds a signed `.aab`
  (`com.oda2.ticketrush`) attached to the GitHub Release, for manual upload
  to Play Console — the tag does **not** publish directly to the store.
  Details and required secrets in [`.github/workflows/release.yml`](.github/workflows/release.yml).

## 📚 Documentation

- [Design summary](01-GDD/Design-Summary.md) · [Mechanics](01-GDD/Mechanics.md)
- [Skill tree](01-GDD/Skill-Tree.md) · [Passive cards](01-GDD/Passive-Abilities.md)
- [Line, tiers and bosses](01-GDD/Line-and-Tiers.md) · [Passengers](01-GDD/Passenger-Types.md)
- [Balancing](01-GDD/Balance.md) · [Scripts](02-Code/Scripts.md) · [Devlog](05-Devlog/Devlog.md)

## 🙏 Credits

Music and sound effects **CC0** (Kenney and OpenGameArt); train,
passenger and city sprites by **CraftPix**. Full sources and licenses in
[`CREDITS.md`](CREDITS.md).

## 📄 License

[MIT](LICENSE) © 2026 TicketRush.