# Balance - TicketRush

## Base Conversion

- `1 ticket = 5 coins` (`ticket_value_base = 5`).
- Effective value in `GameManager`: `ticket_value = ticket_value_base + bonus_valor`.

## Combat and Force Formula (Phase 1)

- Continuous HP: `hp = cliques_base × 10 × 1.04 ^ stations_completed` (scaled from `BalanceData`).
- Damage per click: `dano = 10 × multiplicador_forca × (1 + passive_forca) × (1 + combo_bonus)`.
- `multiplicador_forca = 1.25 ^ forca_rank` (`+25%` multiplicative per node): `1.25x` ... `4.77x`.
- Breakpoint estimate: `cliques_necessarios = max(1, ceil(hp / click_damage))`. With 3 Force nodes (`1.25^3 ≈ 1.95x`), a Comum (30 HP at station 1) dies in 2 clicks; 5 nodes (`3.05x`) one-shot it.
- Critical: base `5%` chance for `×3` damage.
- Combo: `+2%` per stack up to `25` stacks (`+50%`); empty clicks reset combo to 0.
- Knockback pulls survivors toward the click center (grouping for area clicks).
- Station scaling: HP `× 1.04 ^ stations_completed`; ticket rewards `× 1.05 ^ stations_completed`.
- Tiers: 5 tiers × 5 passengers; mix/ramp targets in `BalanceData.tier_mix`; `tier_starting_share = 0.08` over `tier_ramp_stations = 8`.
- Boss: every 10 line stations; HP ×20, tickets ×5; boss win unlocks next tier (stations 10/20/30/40), defeat moves line back 5.
- Passive Força abilities add percentage click damage during the current station (`+15%/+20%/+25%/+40%`).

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

### Force (`multiplicador_forca`)

- Each node multiplies click damage by `1.25` (`+25%` multiplicative).
- Example: 3 unlocked nodes -> `1.25^3 ≈ 1.95x` damage (`10 -> 19.5`); `cliques_base = 3` (30 HP) dies in `2` clicks; `cliques_base = 12` (120 HP) dies in `7`.
- Full category: `1.25^7 ≈ 4.77x` damage (`10 -> 47.7`); Mega Sorte (500 HP) dies in 11 clicks.

### Time (`bonus_tempo`)

- Each node adds `2` seconds to station duration.
- Example: 2 unlocked nodes -> `bonus_tempo = 4.0 s`.
- Effective duration: `max(3.0, (30.0 + bonus_tempo) * (1 + passive_tempo))`.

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

The simulation reads the real `.tres` resources and models continuous HP/damage, spawn placement, initial passenger wave, 30 s station timing, ×1.04/×1.05 station scaling, multiplicative Force, skill purchases, XP, and leveling. It uses the fixed 300 px spawn disc clipped to the visible lower region and assumes one passenger hit per click. Crit, combo, knockback, cursor multi-hit (Ray), run-only passive choices, passenger tier mix/ramp, bosses, and future infinite upgrades are not modeled yet, so this is a conservative Tier-1-only simulation.

Run from the project root:

```bash
python3 scripts/sim.py --scenario atual --stations 50 --rates 3
```

### Results: 3 clicks/s, 50 stations, seed 1234 (current scenario)

- Skill progression:
  - First skill purchased: station 1.
  - All seven tier-1 nodes (`20` coins each): station 1.
  - All tier-2 nodes (`50` coins each): station 3.
  - All tier-4 nodes (`300` coins each): station 9.
  - First category completed (7 nodes): station 24.
  - Entire tree (49 nodes): station 34.
- Income:
  - Average first 10 stations: `513.9` coins/station.
  - Average last 20 stations (stations 31–50): `3597.0` coins/station.
  - Growth factor: `x7.0`.
- Effective values at the end:
  - Station duration: `30 s -> 44 s` (`+14 s` from Time).
  - Spawn interval: `1.2 s -> 0.5 s` (`-0.7 s` from Spawn).
  - Ticket value: `5 -> 12` coins (`+7` from Value).
  - Cursor hit radius: `55 px -> 160 px` (`+105 px` from Ray; not modeled in simulation).
  - Initial wave: `4 -> 11` passengers (`+7` from Start).
  - Click damage: `10 -> 47.7` (`1.25^7`, multiplicative Force).
  - Note: beyond ~100 stations, the Tier-1-only model stalls because future blocks add tier progression and infinite upgrades to keep pace with ×1.04 HP growth.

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
