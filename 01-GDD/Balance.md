# Balance - TicketRush

This document describes the shipped balance for the v3 plan (issue #3), including the 12 s base station duration and the remaining issue adjustments, and the output of `scripts/sim.py`.

## Base Conversion and Rewards

- `1 ticket = 5 coins` base (`ticket_value_base = 5`).
- Effective ticket value: `max(1, round((5 + bonus_valor) × (1 + passive_valor)))`.
- Ticket reward for a passenger: `max(1, round(base_tickets × 1.05^stations_completed × income_multiplier × rule_multipliers))`.
  - `income_multiplier = (1 + 0.05 × meta_renda) × (1 + 0.01 × album_milestones) × 1.5^(colecionador & album_complete)`.
  - Rule multipliers: Trem Expresso ×2; golden ×10; shiny ×5; boss ×5.
- End of station: `coins_earned = tickets × ticket_value` (run tickets reset to 0).
- Offline collection converts pending offline tickets to coins at the current `ticket_value`.

## Combat Formulas

- **Continuous HP**: `hp = cliques_base × 10 × 1.04^stations_completed × 1.30^(plataforma_lotada) × 0.60^(turma_escola)`.
- **Click power**: `multiplicador_forca × (1 + passive_forca) × 1.25^(punho_1) × 1.25^(punho_4) × 1.10^infinite_forca_level`.
- **Multiplicador Força**: `1.25^forca_rank` (rank 0–10: `1.00x` to `9.31x`, multiplicative).
- **Click damage**: `10 × click_power × (1 + combo_bonus) × 2^(apito_final_last_3s) × crit_multiplier`.
- **Breakpoint estimate**: `cliques_necessarios = max(1, ceil(hp / click_damage))`; Force tooltips compare before/after on Comum (base 3) and Elite (base 12) using current scaled HP.
- **Critical**: base `5%` for `×3`; `punho_2` adds `+10%`; `punho_6` makes it `×4` and grants `+1` ticket per crit kill; `regra_gorjeta_generosa` grants `+2` extra tickets per crit kill.
- **Combo**: `+2%` per stack, cap `25` stacks (`+50%`); `maestro_3` => `+4%` per stack, cap `50` stacks (`+200%`); empty clicks reset unless `maestro_6` or `regra_combo_eterno`.
- **Overkill splash**: `excess × 0.5` (base) to other passengers in click radius; `1.0` with `punho_5` or `regra_mao_pesada`; no recursion.
- **Knockback**: `min(distance × 0.35, (6 + 4 × sqrt(click_power)) × multiplier)`; `punho_3` ×2, `regra_mao_pesada` ×3.
- **Terremoto** (`punho_terremoto`): every 10th click with a hit deals `click_damage × combo_multiplier` to all passengers.
- **Executor** (`punho_executor`): clicked passengers at ≤30% HP board instantly.
- **Auto conductors**: `maestro_5` = 1, `maestro_orquestra` = 3; each clicks once per second for `click_damage` (no crit/splash) on the highest-ticket active passenger.
- **Golden passenger**: `magnata_5` spawns one every 5 s on non-boss stations; ×10 tickets.
- **Shiny (Nv. 8)**: base `0.5%` (1/200), ×5 chance with `magnata_colecionador`; ×5 tickets; chance is 0 before Conductor Nv. 8.
- **Station scaling**: HP `×1.04^stations_completed`; ticket rewards `×1.05^stations_completed`.
- **Rule cards**: listed in `Passive-Abilities.md` (Domino 30% max HP neighbor damage, Apito Final ×2 last 3 s, Turma groups of 4 with −40% HP, Trem Expresso −30% duration + ×2 tickets, Plataforma Lotada ×2 spawn + +30% HP, Ímã drift, Segunda Chance +5 s once, VIP Ultimate guaranteed, Combo Eterno, Mão Pesada, Bilhete Premiado +1 run level per 20 tickets).

## Station Duration and Timing

- Base duration: `12 s` (`Station.duracao`), lowered from 30 s so the first purchases/tree unlocks happen quickly.
- Effective duration: `max(3.0, (12.0 + bonus_tempo) × (1 + passive_tempo) × 0.70^(regra_trem_expresso))`.
- Tempo indicator adds `+2 s` per rank (12 s at rank 0 → 32 s at rank X before passives).
- Base spawn interval `1.2 s`; Fluxo indicator −0.10 s and +1 initial passenger per rank; base initial wave `4 + Fluxo`.
- Basic pace at 3 clicks/s, 12 s base, first station: ~14 tickets / 70 coins, enough to buy Fluxo I (10), Força I (12), Tempo I (24) on the first visit to the tree.

## Run XP and Levels

- XP per ticket: `round(tickets × 10 × (1 + bonus_xp) × (1 + passive_xp))`, with `bonus_xp = 0.25` if `magnata_2`.
- Level requirement: `max(1, round(100 × level^1.0))` (linear: 100, 200, 300, ...).
- XP/level/tickets/passive/rule-card stacks reset every station and on `start_run_state()`.
- Every level grants a 3-choice offer; at most 1 pure percentage passive per offer, the rest are unowned rule cards (12-card pool, max 1 stack each).

## Conductor Level (1–20+)

- Per-level requirement: `round(25 × ((lv+1)^1.7 − lv^1.7))`; cumulative XP to reach level 20 is `round(25 × (20^1.7 − 1)) = 4,046`.
- Level-up requirements (Nv 1→2 ... 19→20): `56, 81, 102, 122, 140, 158, 174, 190, 205, 220, 235, 249, 263, 276, 289, 302, 315, 328, 340`.
- Station Conductor XP: `base = 20 + 2 × line_station`; boss loss gives `50%`; if `conductor_level < 1 + floor(stations_completed / 4)` multiplies by `1.5` (catch-up); clamped at cap; reaching cap sets XP to 0.
- Contract Conductor XP: `max(3, 5 + floor(line_station / 2))` on completion, doubled for daily contracts (stored in `recompensa_xp`).
- Cap: `20 + 5 × prestige_count`.
- Specialization points: +1 on every even level (10 by Nv. 20), restored/added by meta `pontos`; prestige restores `floor(level/2) + meta_pontos`.

## Skill Tree v3 Costs and Gates

### Indicators (Coins)

| Indicator | Effect per rank | Ranks I–X cost | Total per indicator |
|-----------|-----------------|----------------|---------------------|
| Força | +25% click damage (multiplicative) | 12, 30, 55, 110, 220, 400, 850, 1500, 2800, 5700 | 11,677 |
| Raio | +15 px hit radius | 31, 58, 95, 160, 270, 450, 720, 1150, 1900, 3150 | 7,984 |
| Tempo | +2 s station duration (base 12 s) | 24, 47, 80, 140, 235, 400, 660, 1050, 1750, 2850 | 7,236 |
| Valor | +1 coin per ticket | 28, 55, 95, 165, 290, 500, 850, 1400, 2300, 3800 | 9,483 |
| Fluxo | −0.10 s spawn interval and +1 initial passenger | 10, 25, 50, 100, 200, 380, 780, 1350, 2500, 4700 | 10,095 |

- All 50 indicator ranks cost `46,475` coins total.
- Rank `r` requires Conductor level `2r−1`, the previous rank, foundation points from other indicators `[0,2,4,6,9,12,15,19,23,27]` (each other indicator contributes `min(rank, r)`), plus width checks (rank IV: ≥3 other indicators at rank ≥II; rank VII: ≥4 others at rank ≥III).
- Respec removes all indicator ranks and refunds `100%` for the **first respec per prestige cycle** (`respec_free_used = false`), then `80%` (`round(cost × 0.8)` per node); prestige resets the free respec. Rule and line nodes are kept.

### Passageiros (Line Nodes — Coins + Boss)

| Node | Tier | Conductor level | Foundation | Cost | Boss required | Tickets/passenger gain |
|------|------|-----------------|------------|------|---------------|-----------------------|
| `linha_regular` | 2 | 5 | 6 | 120 | station 10 | +40% (1.00 → 1.40) |
| `linha_premium` | 3 | 9 | 12 | 350 | station 20 | +42% (1.40 → 1.98) |
| `linha_elite` | 4 | 13 | 19 | 900 | station 30 | +51% (1.98 → 2.98) |
| `linha_lendaria` | 5 | 17 | 23 | 3,500 | station 40 | +92% (2.98 → 5.74) |

- The **Passageiros** section is the first/top section of the skill tree, with silhouettes of the 5 new passengers and `+% bilhetes/passageiro` (computed from `get_tier_ticket_gain_percent`).
- All line nodes cost `4,870` coins total; buying one unlocks the tier permanently (`unlocked_tiers`), triggers the unlock modal, and refreshes contracts for the new tier's board-tier pool. Prestige keeps line nodes and unlocked tiers.

### Rule Branches (1 specialization point per node)

- **Punho de Ferro** (levels 2,4,6,10,12,16 + capstone 18): Punho I (+25% damage, mult.), Crítico I (+10% crit), Impacto (knockback ×2), Punho II (+25% damage, mult.), Splash (100% overkill), Crítico II (crit ×4, +1 ticket per crit kill); capstone **Terremoto** (every 10 hits wave) or **Executor** (≤30% HP instant board).
- **Maestro da Plataforma** (levels 2,4,6,10,12,16 + capstone 18): Raio I (+20 px), Cadência (−0.15 s spawn), Combo (+2%/stack, +25 cap), Raio II (+20 px), Condutor Automático (1 NPC click/s), Combo Eterno (no miss reset); capstone **Hora do Rush** (last 5 s: spawn ×3, tickets ×2) or **Orquestra** (3 auto conductors).
- **Magnata** (levels 2,4,6,10,12,16 + capstone 18): Valor I (+1 coin/ticket), XP +25%, Contratos (+1 slot / early unlock), Valor II (+2 coins/ticket), Passageiro Dourado (every 5 s, ×10 tickets), Contratos Pagam Selo (+1 Seal); capstone **Império** (offline ×2 + auto collect) or **Colecionador** (shiny ×5 chance, complete album +50% income).
- Capstones within a branch are mutually exclusive; all 24 rule nodes require 24 points total, while a level-20 cycle provides 10 points (players choose a path/capstone; meta `pontos`/prestiges add more).

### Infinite Upgrade

- **Força Infinita** (MainMenu): +10% click damage per level (multiplicative); cost `round(50 × 1.6^level)`; reset on prestige.

## Tiers, Mix, Ramp, and Re-ramp

- 5 tiers × 5 passengers. New saves start with Tier 1 only.
- Target mix by stage (`tier_mix`):

| Stage | T1 | T2 | T3 | T4 | T5 |
|-------|----|----|----|----|----|
| 1 | 100% | — | — | — | — |
| 2 | 55% | 45% | — | — | — |
| 3 | 30% | 40% | 30% | — | — |
| 4 | 15% | 25% | 35% | 25% | — |
| 5 | 5% | 15% | 30% | 32% | 18% |

- Stage = highest unlocked tier; new tiers enter at `tier_starting_share = 8%` and ramp linearly to target over `tier_ramp_stations = 8` stations; remaining tiers shrink proportionally and weights renormalize to 100%; locked tiers have weight 0.
- Boss stations at line 10/20/30/40: single boss = strongest type of highest unlocked tier; HP ×20, tickets ×5; win records boss + advances; loss moves back 5. Boss victory does not auto-unlock tiers (buy the line node).
- After prestige (`prestige_count > 0`): stage advances at half thresholds (`ceil(threshold/2)` = 5/10/15/20) and ramp length halves to 4 stations.

## Contracts, Album, Records, and Prestige/Meta

- **Contracts**: unlock at Conductor lv4 or `magnata_3`; 3 slots (4 with `magnata_3`), one daily; 15 templates; rewards `max(20, 30 + 5 × line_station)` coins (×2 daily), Conductor XP `max(3, 5 + floor(line_station/2))` (×2 daily), plus 1 Seal for daily and +1 Seal with `magnata_6`. Daily reroll once per day.
- **Album + shiny (Nv. 8)**: unlock at Conductor level 8 (`album_unlock_level = 8`). Milestones 100/1,000 per passenger type give +1% income each; complete 25-type album with `magnata_colecionador` ×1.5. Album counts every boarding; the UI highlights the newly unlocked tier after the `TierUnlock` modal.
- **Prestige**: available at `best_station >= 50` or `conductor_level >= cap`; reward `max(1, floor(best_station/10) + floor(conductor_level/2))` Seals; resets coins/indicators/rules/infinite/line/bosses/contracts and `conductor_xp`; keeps level/tiers/line nodes/album/meta/seals; raises cap by +5; restores points to `floor(level/2) + meta_pontos`; resets `respec_free_used`.
- **Meta upgrades** (Seal costs `[1,2,3,5]`, capped at 5 per key): `renda` +5% income/level, `pontos` +1 point, `condutor` +1 level (up to cap), `offline` +25%/level.
- **Offline**: requires auto conductors; `rate/h = 120 × 0.25 × conductors × (1 + 0.25 × (stage−1)) × (1 + 0.25 × meta_offline) × 2^(magnata_imperio)`; elapsed clamped to `[0, 8h]`; result floored; backward clock gives 0.

## Balance Simulation (`scripts/sim.py`)

The simulation reads the real `.tres` resources and models:
- continuous HP/damage, crit, combo, knockback, overkill splash, Terremoto/Executor;
- 12 s base stations, dynamic duration/spawn interval, initial wave, spawn disc clipped to lower visible region;
- 24 percentage passives + 12 rule cards, weighted offers (2 rule cards + 1 percentage), level ups reset per station;
- branch rule nodes/capstones, auto conductors, golden/VIP/shiny, album milestones;
- contracts (coins, Conductor XP, Seals), daily bonus, Spend/tickets/board/clicks/combo/boss/stations events;
- two-step tier→type spawning with mix/ramp/stage/re-ramp after prestige;
- bosses every 10 line stations (HP ×20, tickets ×5, win/lose line movement), line nodes/boss gates;
- Conductor curve, even-level points, catch-up XP, cap, contracts XP;
- 5 indicators × 10 ranks with level/foundation gates, price-per-value, line nodes;
- prestige/Seals/meta upgrades and auto-prestige (`--prestiges`, default 1) to measure cycle 2;
- offline calculation.

Run from the project root:

```bash
python3 scripts/sim.py --scenario atual --stations 50 --rates 3
python3 scripts/sim.py --stations 50 --rates 2,3,4
python3 scripts/sim.py --stations 200 --rates 3 --prestiges 1
```

### Results: 50 stations, seed 1234, current scenario

| Click rate | First purchase | First boss win | Nv. 20 / first prestige | Ranks/line nodes cycle 1 | Tiers final | Cycle 2 to boss 1 | Boarded avg 1–50 |
|------------|----------------|----------------|--------------------------|--------------------------|-------------|-------------------|------------------|
| 2 clicks/s | station 1 | station 10 (2.6 min) | station 32 (12.4 min) | 53/54 + 14 rules | 4 | 4.7 min (1.79× cycle 1) | 89.4% |
| 3 clicks/s | station 1 | station 10 (2.5 min) | station 39 (15.9 min) | 53/54 + 13 rules | 4 | 4.8 min (1.95× cycle 1) | 97.7% |
| 4 clicks/s | station 1 | station 10 (2.6 min) | Nv. 20 station 32 (12.0 min) / prestige station 31 (11.8 min) | 53/54 + 12 rules | 4 | 4.5 min (1.76× cycle 1) | 97.3% |

At 3 clicks/s: station 1 buys 3 nodes (`fluxo_1`, `forca_1`, `tempo_1`), first boss at station 10 (2.5 min), first prestige at station 39 (15.9 min), cycle 2 reaches boss 1 in 4.8 min, final state after 50 iterations is cycle 2 line 11, Condutor Nv. 22, Tiers 4, 53 coin skills + 15 rules. Offline 1h with 1 auto conductor/T1 = 30 tickets. Payback field is present and positive for every indicator/line node.

> Note: with the new `12 s` base and the passives/rule-card model now simulated, the bot reaches Nv. 20/prestige much earlier than the original 45–60 min target, completes the coin tree in cycle 1 (53/54 instead of ~30), and cycle 2 takes longer than cycle 1 to beat boss 1 because prestige preserves the highest unlocked tier while resetting indicators/rules. These are real balance observations from the complete simulation and should be tuned in `balance.tres` if the original acceptance targets remain mandatory.

### Alternative scenarios

- `custos_2x`: doubles all indicator and line costs (rule nodes untouched). At 3 clicks/s / 50 stations: 53/54 coin skills, first prestige station 33 (12.9 min), cycle 2 boss 1 in 4.2 min (1.65×), tiers final 4, final line 17.
- `ajuste`: indicator costs ×1.5 and effects ×1.25. At 3 clicks/s / 50 stations: 53/54 coin skills, first prestige station 32 (13.6 min), cycle 2 boss 1 in 4.6 min (1.69×), tiers final 4, final line 18.

These scenarios are simulation-only proposals; the shipped resources use the `atual` values.

## Passenger Summary

| Group | IDs | Clicks (base) | Tickets | Weight |
|-------|-----|---------------|---------|--------|
| Base | `comum`, `forte`, `elite`, `lendario` | 3-24 | 1-15 | 60-2 |
| Common variants | `comum_veloz`, `comum_solteiro`, `comum_pacifico`, `estudante` | 2-5 | 1 | 50-80 |
| Worker variants | `trabalhador`, `viajante`, `negociador`, `turista` | 4-7 | 2-3 | 25-45 |
| Elite variants | `empresario`, `celebridade`, `atleta`, `artista` | 8-11 | 4-5 | 12-20 |
| Legendary variants | `gancho_principal`, `vip_ultimate`, `lenda_viva`, `high_roller` | 15-30 | 8-20 | 2-8 |
| Specials | `mega_sorte`, `peregrino`, `empreendedor`, `artista_plastico`, `digital_nomad` | 3-50 | 1-30 | 1-48 |

- Full stats, tiers, and spawn rules are in `Passenger-Types.md`.
- Rare passengers award more tickets but require more clicks; total spawn weight across all 25 types is `695`.

## Related Documentation

- [Mechanics.md](Mechanics.md): core loop and station flow.
- [Passenger-Types.md](Passenger-Types.md): detailed passenger definitions.
- [Skill-Tree.md](Skill-Tree.md): v3 tree structure, gates, costs, payback, migration, UI.
- [Conductor-Tree-and-Meta.md](Conductor-Tree-and-Meta.md): blocks 5–15 implementation summary.
- [Passive-Abilities.md](Passive-Abilities.md): percentage passives, rule cards, selection rules.
- [Scripts.md](../02-Code/Scripts.md): implementation details and tests.
- [Devlog.md](../05-Devlog/Devlog.md): development log.
- `scripts/sim.py`: balance simulation tool.
