# Balance - TicketRush

## Base Conversion

- `1 ticket = 5 coins` (`ticket_value_base = 5`).
- Effective value in `GameManager`: `ticket_value = ticket_value_base + bonus_valor`.

## Force Formula

- `click_power = 1.0 + bonus_forca + passive_forca`.
- `cliques_necessarios = max(1, ceil(cliques_base / click_power))`.
- `bonus_forca` is the sum of `efeito_valor` from unlocked `forca` skills: `0.10` for tier 1 and `0.20` for tiers 2-7 (cumulative `1.10` to `2.30` click power; 3 nodes = 1.5x, so 3 base clicks become 2).
- Minimum of 1 click is always required, even with excessive bonuses.
- Passive Força abilities add percentage click power during the current station.

## XP Level Curve

- Base XP for level 1 to level 2: `100` points.
- Formula: `xp_para_proximo = max(1, round(xp_base_per_level * nivel ^ xp_level_exponent))`.
- `resources/balance.tres` values: `xp_base_per_level = 100`, `xp_level_exponent = 1.0` (linear).
- On level up, the requirement is subtracted from XP and `level_changed` is emitted; `xp_changed` emits after processing.

## Skill Tree Cost Curve

- Tier 1 node cost: `20` coins.
- Cost curve: `20 -> 50 -> 120 -> 300 -> 750 -> 1800 -> 4500`.
- Costs by tier (1 to 7): `[20, 50, 120, 300, 750, 1800, 4500]`.
- Prerequisites: each node at tier `i` requires the tier `i-1` node of the same category (tier 1 has no prerequisite).
- Each category costs `7540` coins to complete; all 49 nodes cost `52780` coins.

## Effects by Category

All tiers in a category apply the same flat effect value; see `Skill-Tree.md` for per-tier tables.

### Ray (`bonus_raio`)

- Each node adds `15 px` to the cursor hit radius.
- Example: 4 unlocked nodes -> `bonus_raio = 60 px`.
- Effective hit radius: `max(10.0, 55.0 + bonus_raio)`; each click hits all passengers inside this radius.
- Spawn radius stays fixed at `300 px` around the lower-center station area (clipped to the visible lower region below the train).

### Force (`bonus_forca`)

- Each node adds click power: tier 1 `+10%`, tiers 2-7 `+20%` each.
- Example: 3 unlocked nodes -> `bonus_forca = 0.50` (`1.5x` click power).
- Example: passenger with `cliques_base = 3` needs `ceil(3 / 1.5) = 2` clicks with 3 Force upgrades; `cliques_base = 12` needs `8`.
- Full category: `bonus_forca = 1.30` (`2.3x` click power).

### Time (`bonus_tempo`)

- Each node adds `2` seconds to station duration.
- Example: 2 unlocked nodes -> `bonus_tempo = 4.0 s`.
- Effective duration: `max(3.0, 10.0 + bonus_tempo)`.

### Value (`bonus_valor`)

- Each node adds `1` coin per ticket.
- Example: 2 unlocked nodes -> `bonus_valor = 2`.
- `ticket_value = 5 + bonus_valor`.

### Spawn (`bonus_spawn`)

- Each node reduces the spawn interval by `0.10 s`.
- Example: 5 unlocked nodes -> `bonus_spawn = 0.5 s`.
- Effective interval: `max(0.4, 1.2 - bonus_spawn)`.

### Start (`bonus_inicio`)

- Each node adds `1` passenger to the initial wave at station start.
- Example: 2 unlocked nodes -> `bonus_inicio = 2`, initial wave = `4 + 2 = 6` passengers.
- Effective initial passengers: `max(1, passageiros_iniciais_base + bonus_inicio)` with base `4`.

### XP (`bonus_xp`)

- Each node adds `10%` XP per ticket.
- Example: 3 unlocked nodes -> `bonus_xp = 0.3` (`30%`).
- XP per ticket: `round(10 * (1 + bonus_xp))`.

## Balance Simulation (`scripts/sim.py`)

The simulation reads the real `.tres` resources and models clicks, spawn placement, initial passenger wave, station timing, skill purchases, XP, and leveling. It uses the fixed 300 px spawn disc clipped to the visible lower region, the new multiplicative Force formula, and assumes one passenger hit per click (the cursor hit-radius multi-hit from Ray is not modeled). Run-only passive choices are not modeled, so the real game is faster than the conservative simulation results below.

Run from the project root:

```bash
python3 scripts/sim.py --scenario atual --stations 300 --rates 3
```

### Results: 3 clicks/s, 300 stations, seed 1234 (current scenario)

- Skill progression:
  - First skill purchased: station 1.
  - All seven tier-1 nodes (`20` coins each): station 3.
  - All tier-2 nodes (`50` coins each): station 6.
  - All tier-4 nodes (`300` coins each): station 16.
  - First category completed (7 nodes): station 79.
  - Entire tree (49 nodes): station 127.
- Income:
  - Average first 10 stations: `113.6` coins/station.
  - Average last 20 stations: `585.0` coins/station.
  - Growth factor: `x5.1`.
- Effective values at the end:
  - Station duration: `10 s -> 24 s` (`+14 s` from Time).
  - Spawn interval: `1.2 s -> 0.5 s` (`-0.7 s` from Spawn).
  - Ticket value: `5 -> 12` coins (`+7` from Value).
  - Cursor hit radius: `55 px -> 160 px` (`+105 px` from Ray; not modeled in simulation).
  - Initial wave: `4 -> 11` passengers (`+7` from Start).
  - Click power: `1.0x -> 2.3x` (`+130%` from Force).
  - Level at station 300: `65` (XP accumulation under the linear curve; passives not modeled).

### Alternative scenarios

- `custos_2x`: costs changed to `[20, 40, 80, 160, 320, 640, 1280]` for slower progression.
- `ajuste`: doubled-growth costs plus tier-scaling effects:
  - Ray: `[15, 15, 15, 15, 20, 20, 20]` px
  - Force: `[1, 1, 1, 1, 2, 2, 2]` clicks
  - Time: `[2, 2, 2, 2, 3, 3, 3]` s
  - Value: `[1, 1, 1, 2, 2, 3, 3]` coins/ticket
  - Spawn: `[0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1]` s
  - XP: `[0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1]`
- These scenarios are simulation-only proposals; the shipped resources use the current flat curve.

## Passenger Summary

| Group | IDs | Clicks (base) | Tickets | Weight |
|-------|-----|---------------|---------|--------|
| Base | `comum`, `forte`, `elite`, `lendario` | 3-24 | 1-15 | 60-2 |
| Common variants | `comum_veloz`, `comum_solteiro`, `comum_pacifico`, `estudante` | 2-5 | 1 | 50-80 |
| Worker variants | `trabalhador`, `viajante`, `negociador`, `turista` | 4-7 | 2-3 | 25-45 |
| Elite variants | `empresario`, `celebridade`, `atleta`, `artista` | 8-11 | 4-5 | 12-20 |
| Legendary variants | `gancho_principal`, `vip_ultimate`, `lenda_viva`, `high_roller` | 15-30 | 8-20 | 2-8 |
| Specials | `mega_sorte`, `peregrino`, `empreendedor`, `artista_plastico`, `digital_nomad` | 3-50 | 1-30 | 1-48 |

- Full stats and spawn probabilities are in `Passenger-Types.md`.
- Rare passengers award more tickets but require more clicks; total spawn weight across all 25 types is `695`.

## Related Documentation

- [Mechanics.md](Mechanics.md): core loop and station flow.
- [Passenger-Types.md](Passenger-Types.md): detailed passenger definitions.
- [Skill-Tree.md](Skill-Tree.md): permanent categories, tiers, costs, and effects.
- [Passive-Abilities.md](Passive-Abilities.md): run-only level-up passives and formulas.
- [Scripts.md](../02-Code/Scripts.md): implementation details and tests.
- [Devlog.md](../05-Devlog/Devlog.md): development log.
- `scripts/sim.py`: balance simulation tool.
