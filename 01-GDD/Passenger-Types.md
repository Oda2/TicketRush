# Passenger Types - TicketRush

## Overview

The game defines **25 passenger types** as `PassengerData` resources in `resources/passengers/*.tres`, grouped into **5 tiers of 5** (`tier = 1..5`).

Each passenger has:

- `nome`: display name shown below the passenger.
- `cliques_base`: base HP unit (`HP = cliques_base × 10 × 1.04 ^ stations_completed`).
- `bilhetes`: tickets granted on boarding.
- `spawn_weight`: relative weight in weighted random selection inside its tier.
- `tier`: passenger tier (1 = Comum, 2 = Regular, 3 = Premium, 4 = Elite, 5 = Lendário).
- `cor`: fallback/particle color.
- `sprite`: idle character sheet from `assets/sprites/passengers/` (PNG, 100×100 frames).
- `walk_sprite`: walk/boarding sheet (falls back to `sprite` when omitted).
- `hurt_sprite`: damage sheet (optional; played once on non-lethal clicks).

## Passenger Tiers

New saves start with only Tier 1 unlocked; Tiers 2-5 unlock by buying the corresponding line node in the skill tree after defeating bosses on line stations 10/20/30/40 (see `Line-and-Tiers.md` and `Skill-Tree.md`). Spawning is two-step: tier by mix/ramp first, then type by `spawn_weight` inside the tier.

| Tier | Name | Types | Avg HP (weighted) | Avg Tickets | Tickets/HP |
|------|------|-------|-------------------|-------------|------------|
| 1 | Comum | `comum_veloz`, `comum`, `estudante`, `peregrino`, `comum_solteiro` | 2.95 | 1.00 | 0.34 |
| 2 | Regular | `viajante`, `comum_pacifico`, `digital_nomad`, `negociador`, `trabalhador` | 4.98 | 1.88 | 0.38 |
| 3 | Premium | `forte`, `turista`, `empreendedor`, `empresario`, `atleta` | 7.25 | 3.09 | 0.43 |
| 4 | Elite | `artista_plastico`, `celebridade`, `artista`, `elite`, `gancho_principal` | 10.92 | 5.13 | 0.47 |
| 5 | Lendário | `vip_ultimate`, `lendario`, `lenda_viva`, `high_roller`, `mega_sorte` | 25.62 | 15.77 | 0.62 |

## Passenger Table

Total spawn weight across all 25 passengers: **695**. The "Spawn Chance" column is the nominal share when all types in the pool are weighted globally; in v3 the actual chance is `tier_weight × (spawn_weight / total_weight_in_tier)` and locked tiers have 0 weight.

| ID | Display Name | Base Clicks | Tickets | Spawn Weight | Nominal Chance |
|----|--------------|-------------|---------|--------------|--------------|
| `comum` | Comum | 3 | 1 | 60 | 8.63% |
| `forte` | Forte | 6 | 2 | 28 | 4.03% |
| `elite` | Elite | 12 | 5 | 10 | 1.44% |
| `lendario` | Lendário | 24 | 15 | 2 | 0.29% |
| `comum_veloz` | Comum Veloz | 2 | 1 | 80 | 11.51% |
| `comum_solteiro` | Comum Solteiro | 4 | 1 | 65 | 9.35% |
| `comum_pacifico` | Comum Pacífico | 5 | 1 | 55 | 7.91% |
| `estudante` | Estudante | 3 | 1 | 50 | 7.19% |
| `trabalhador` | Trabalhador | 6 | 2 | 40 | 5.76% |
| `viajante` | Viajante | 4 | 2 | 45 | 6.47% |
| `negociador` | Negociador | 5 | 3 | 30 | 4.32% |
| `turista` | Turista | 7 | 3 | 25 | 3.60% |
| `empresario` | Empresário | 8 | 4 | 20 | 2.88% |
| `celebridade` | Celebridade | 10 | 5 | 15 | 2.16% |
| `atleta` | Atleta | 9 | 4 | 18 | 2.59% |
| `artista` | Artista | 11 | 5 | 12 | 1.73% |
| `gancho_principal` | Gancho Principal | 15 | 8 | 8 | 1.15% |
| `vip_ultimate` | VIP Ultimate | 20 | 12 | 5 | 0.72% |
| `lenda_viva` | Lenda Viva | 25 | 15 | 3 | 0.43% |
| `high_roller` | High Roller | 30 | 20 | 2 | 0.29% |
| `mega_sorte` | Mega Sorte | 50 | 30 | 1 | 0.14% |
| `peregrino` | Peregrino | 3 | 1 | 48 | 6.91% |
| `empreendedor` | Empreendedor | 7 | 3 | 22 | 3.17% |
| `artista_plastico` | Artista Plástico | 9 | 4 | 16 | 2.30% |
| `digital_nomad` | Digital Nomad | 5 | 2 | 35 | 5.04% |

## Attribute Details

### Base HP (`cliques_base`)

- Base HP unit for the passenger; actual continuous HP is `cliques_base × 10 × 1.04 ^ stations_completed × rule HP modifiers`.
- Damage per click = `10 × click_power × (1 + combo) × crit/apito multipliers`; click breakpoints use `ceil(hp / click_damage)`.
- Range: 2 (`comum_veloz`, 20 HP at station 1) to 50 (`mega_sorte`, 500 HP at station 1; bosses ×20).

### Tickets (`bilhetes`)

- Tickets granted when the passenger boards the train.
- Range: 1 to 30 tickets.
- Converted to coins at station end: `coins = tickets * ticket_value`.

### Spawn Weight (`spawn_weight`)

- Relative frequency in the weighted random pick.
- Probability of a type = `weight / total_weight` (with all 25 types active, `total_weight = 695`).
- Higher weight means more frequent appearances; rare high-value passengers have very low weights.

### Visuals

- Every passenger has a color badge (circular `Polygon2D` body) and its own animated chibi character from CraftPix (9 packs × 3 palette variants = 27 characters; 25 used, 2 reserved). The mapping lives in `tools/build_passenger_sprites.gd`:
  - Tier 1: `comum` Forest Ranger 1, `comum_veloz` Forest Ranger 2, `comum_solteiro` Forest Ranger 3, `estudante` Dark Oracle 1, `peregrino` Valkyrie 1.
  - Tier 2: `viajante` Valkyrie 2, `comum_pacifico` Fallen Angel 1, `digital_nomad` Dark Oracle 2, `negociador` Dark Oracle 3, `trabalhador` Golem 1.
  - Tier 3: `forte` Minotaur 1, `turista` Valkyrie 3, `empreendedor` Bloody Alchemist 1, `empresario` Golem 2, `atleta` Minotaur 2.
  - Tier 4: `artista_plastico` Bloody Alchemist 2, `celebridade` Fallen Angel 2, `artista` Fallen Angel 3, `elite` Skeleton Crusader 1, `gancho_principal` Reaper Man 1.
  - Tier 5: `vip_ultimate` Skeleton Crusader 2, `lendario` Skeleton Crusader 3, `lenda_viva` Minotaur 3, `high_roller` Reaper Man 2, `mega_sorte` Reaper Man 3.
- Each character has three 100×100-frame horizontal sheets in `assets/sprites/passengers/`: `<id>_idle.png` (18 frames, 12 fps), `<id>_walk.png` (24 frames, 24 fps) and `<id>_hurt.png` (12 frames, 24 fps, one-shot on non-lethal clicks). They are generated from the CraftPix PNG sequences in `temp/` by `tools/build_passenger_sprites.gd`.
- `Passenger.gd` plays idle while waiting, walk while wandering/boarding, and hurt on damage before returning to idle/walk; `reduce animations` freezes on idle frame 0. Without a sprite the passenger falls back to the colored body badge + procedural feet.
- `PassengerData` accepts any Godot `Texture2D` in `sprite`, `walk_sprite` and `hurt_sprite`; see the README for replacing them. Current chibi sprites use linear filtering at `1.0x` scale; the colored body stays behind as a badge.

## Spawning Rules

- Two-step selection: roll tier by `GameManager.get_tier_spawn_weights()` (only unlocked tiers; mix/ramp), then roll type by `spawn_weight` within the chosen tier.
- New saves only spawn Tier 1; locked tiers have zero weight.
- Boss stations (line station multiple of 10) spawn a single boss: strongest type of the highest unlocked tier, HP ×20, tickets ×5, 1.35× scale, `BOSS` name; no normal spawn timer.
- Spawn area: disc of `raio_spawn = 300 px` centered on the station at the lower center of the screen (`Vector2(640, 520)`), constrained to the visible lower region (`spawn_top_limit = 360`, `spawn_margin = 64`), below the train. Ray does not change this radius.
- Initial wave: `4 + bonus_inicio` passengers spawn immediately at normal station start; Fluxo indicator ranks add `+1` initial passenger and `-0.10 s` spawn interval each (rank 10 gives +10 initial). Rule `regra_vip_plataforma` also guarantees one VIP Ultimate.
- Subsequent spawns follow the effective interval `max(0.4, (1.2 - bonus_spawn) / (1 + passive_spawn) / 2^(plataforma_lotada) / 3^(hora_rush_last_5s))`.
- `regra_turma_escola` makes normal spawn ticks spawn groups of 4 passengers (with global HP ×0.60); `maestro_hora_rush` triples spawn rate in the last 5 s.
- Golden passengers (`magnata_5`) spawn every 5 s on non-boss stations with ×10 tickets; shiny rolls happen per spawned passenger after Nv. 8 (1/200, ×5 chance with `magnata_colecionador`) giving ×5 tickets.
- Uniform position in the disc via `sqrt(rand) * radius`, clipped by the visible lower bounds.
- Minimum distance between simultaneous passengers: `74 px` (`distancia_minima`).
- Placement attempts per spawn: `24` (`max_tentativas_spawn`); if none succeed, that tick is skipped.

## Boarding and Removal

When a passenger's HP reaches 0:

1. `Passenger` emits `passenger_boarded(bilhetes)`.
2. `Station` connects that signal to `GameManager.add_tickets`, which adds tickets and grants XP.
3. `Station` plays the boarding sound and emits `passenger_boarded(bilhetes, global_position)`.
4. `Main` forwards the event to `Train.notify_boarding(bilhetes)` for visual feedback.
5. Particle effects play and the passenger is freed with `queue_free()`.

When the station timer expires:

1. `Station` stops spawning and removes all remaining passengers without rewards.
2. `station_ended` triggers `GameManager.end_station()` in `Main`.
3. Tickets convert to coins, station count increments, and progress auto-saves.

## Strategy Notes

- Low-click, low-ticket passengers provide steady early income.
- Mid-tier passengers (Elite variants and Workers) improve ticket flow as click speed and Force bonuses grow.
- Legendary and Special passengers give large ticket payouts but need significant click investment; Force skills, crit/combo, and overkill splash are most valuable on them.
- Early saves spawn only Tier 1 (Comum) types; as line nodes unlock Tiers 2–5 the stage mix shifts toward higher-tier passengers, raising both HP and ticket payouts.
- `regra_turma_escola` cuts passenger HP by 40% and multiplies spawns by 4, while `regra_plataforma_lotada` doubles spawn speed but raises HP by 30%; both change income per second during that station.
- Special spawns/bonuses: golden (×10 tickets), shiny (×5 tickets), VIP Ultimate guaranteed by `regra_vip_plataforma`, and boss variants.
