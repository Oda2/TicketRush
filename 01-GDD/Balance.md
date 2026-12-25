# Balance - TicketRush

This document describes the shipped balance for the v3 plan (issue #3), including the 12 s base station duration and the remaining issue adjustments, and the output of `scripts/sim.py`.

## Base Conversion and Rewards

- `1 ticket = 5 coins` base (`ticket_value_base = 5`).
- Effective ticket value: `5 × valor_multiplier × (1 + passive_valor)` (float; coins round at station end). Valor ranks give +4%/rank (multiplicative), Magnata Valor I/II +10%/+20%.
- Ticket reward for a passenger: `max(1, round(base_tickets × 1.01^stations_completed × income_multiplier × rule_multipliers))`.
  - `income_multiplier = (1 + 0.05 × meta_renda) × (1 + 0.01 × album_milestones) × 1.5^(colecionador & album_complete)`.
  - Rule multipliers: Trem Expresso ×2; boss ×5. Golden ×10 and shiny ×5 do **not** apply station scaling (`get_special_ticket_reward`).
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
- **Station scaling**: HP `×1.04^stations_completed`; ticket rewards `×1.01^stations_completed`.
- **Rule cards**: listed in `Passive-Abilities.md` (Domino 30% max HP neighbor damage, Apito Final ×2 last 3 s, Turma groups of 4 with −40% HP, Trem Expresso −30% duration + ×2 tickets, Plataforma Lotada ×2 spawn + +30% HP, Ímã drift, Segunda Chance +5 s once, VIP Ultimate guaranteed, Combo Eterno, Mão Pesada, Bilhete Premiado +1 run level at growing thresholds (20, 60, 120, … tickets)).

## Station Duration and Timing

- Base duration: `12 s` (`Station.duracao`), lowered from 30 s so the first purchases/tree unlocks happen quickly.
- Effective duration: `max(3.0, (12.0 + bonus_tempo) × (1 + passive_tempo) × 0.70^(regra_trem_expresso))`.
- Tempo indicator adds `+2 s` per rank (12 s at rank 0 → 32 s at rank X before passives).
- Base spawn interval `1.2 s`; Fluxo indicator −0.10 s and +1 initial passenger per rank; base initial wave `4 + Fluxo`.
- Basic pace at 3 clicks/s, 12 s base, first station: ~14 tickets / 70 coins, enough for Fluxo I (15) + Força I (20) on the first visit; Tempo I (20) needs Nv. 2, Raio/Valor I (25/30) need Nv. 3 (staggered gates).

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

| Indicator | Effect per rank (I–X) | Cost formula | Rank I / V / X / XV |
|-----------|------------------------|--------------|---------------------|
| Força | +25% click damage (multiplicative) | `round5(20 × 1.75^(r−1))` | 20 / 190 / 3,080 / 50,530 |
| Raio | +15 px hit radius | `round5(25 × 1.75^(r−1))` | 25 / 235 / 3,850 / 63,165 |
| Tempo | +2 s station duration (base 12 s) | `round5(20 × 1.75^(r−1))` | 20 / 190 / 3,080 / 50,530 |
| Valor | +4% ticket value (multiplicative) | `round5(30 × 1.75^(r−1))` | 30 / 280 / 4,620 / 75,795 |
| Fluxo | −0.10 s spawn interval and +1 initial passenger | `round5(15 × 1.75^(r−1))` | 15 / 140 / 2,310 / 37,900 |

- One full rank line costs: I=110, V=1,035, X=16,940, XV=277,920 coins.
- **Staggered level gates** (ranks I–X): Fluxo/Força `2r−1`, Tempo `2r`, Raio/Valor `2r+1` — a level-up opens 1–2 nodes, never the whole line. Raio X / Valor X require Nv. 21 (post-prestige).
- **Mastery ranks XI–XV** (post-prestige, diminishing returns): gates Nv. 21/23/25/27/29; Força +15%/rank, Raio +10 px, Tempo +1 s, Valor +2.5%, Fluxo −0.05 s spawn (no extra initial passenger).
- Foundation points from other indicators `[0,3,6,10,14,19,24,29,33,36,40,44,48,52,56]` (each other indicator contributes `min(rank, r)`), plus width checks (rank IV: ≥3 others at rank ≥II; rank VII: ≥4 others at rank ≥III). The originally proposed steeper foundation was mathematically unreachable (rank X would need 42 of a possible 40), so the shipped curve is the steepest reachable one.
- Respec removes all indicator ranks and refunds `100%` for the **first respec per prestige cycle**, then `90%` of the price actually paid (`skill_paid_costs`; legacy saves use current cost). Rule and line nodes are kept. Migration never confiscates coins or bought nodes.

### Passageiros (Line Nodes — Coins + Boss)

| Node | Tier | Conductor level | Foundation | Cost | Boss required | Tickets/passenger gain |
|------|------|-----------------|------------|------|---------------|-----------------------|
| `linha_regular` | 2 | 5 | 6 | 300 | station 10 | +40% (1.00 → 1.40) |
| `linha_premium` | 3 | 9 | 12 | 900 | station 20 | +42% (1.40 → 1.98) |
| `linha_elite` | 4 | 13 | 19 | 2,500 | station 30 | +51% (1.98 → 2.98) |
| `linha_lendaria` | 5 | 17 | 23 | 7,000 | station 40 | (T5 tickets flattened, avg 8.0) |

- The **Passageiros** section is the first/top section of the skill tree, with silhouettes of the 5 new passengers and `+% bilhetes/passageiro` (computed from `get_tier_ticket_gain_percent`).
- All line nodes cost `10,700` coins total; buying one unlocks the tier permanently (`unlocked_tiers`), triggers the unlock modal, and refreshes contracts for the new tier's board-tier pool. Prestige keeps line nodes and unlocked tiers.

### Rule Branches (1 specialization point per node)

- **Punho de Ferro** (levels 2,4,6,10,12,16 + capstone 18): Punho I (+25% damage, mult.), Crítico I (+10% crit), Impacto (knockback ×2), Punho II (+25% damage, mult.), Splash (100% overkill), Crítico II (crit ×4, +1 ticket per crit kill); capstone **Terremoto** (every 10 hits wave) or **Executor** (≤30% HP instant board).
- **Maestro da Plataforma** (levels 2,4,6,10,12,16 + capstone 18): Raio I (+20 px), Cadência (−0.15 s spawn), Combo (+2%/stack, +25 cap), Raio II (+20 px), Condutor Automático (1 NPC click/s), Combo Eterno (no miss reset); capstone **Hora do Rush** (last 30% of station: spawn ×3, tickets ×2) or **Orquestra** (3 auto conductors).
- **Magnata** (levels 2,4,6,10,12,16 + capstone 18): Valor I (+10% ticket value), XP +25%, Contratos (+1 slot / early unlock), Valor II (+20% ticket value), Passageiro Dourado (every 5 s, ×10 tickets), Contratos Pagam Selo (+1 Seal); capstone **Império** (offline ×2 + auto collect) or **Colecionador** (shiny ×5 chance, complete album +50% income).
- Capstones within a branch are mutually exclusive; all 30 rule nodes (24 + 6 post-prestige coin sinks) require 30 points total, while a level-20 cycle provides 10 points (players choose a path/capstone; meta `pontos`/prestiges add more).

### Sinks (post-prestige rule nodes, point + coins)

- Punho: **Fúria Final** (Nv. 22, 2,000) crit +10% and crit multiplier +1; **Abalo Sísmico** (Nv. 26, 6,000) overkill splash 125%.
- Maestro: **Metrônomo** (Nv. 22, 2,000) +1 auto conductor; **Encore** (Nv. 26, 6,000) spawn −0.10 s.
- Magnata: **Juros Compostos** (Nv. 22, 2,500) ticket income +10%; **Cofre da Linha** (Nv. 26, 8,000) offline +50% (before the cap).
- **Infinite upgrades** (all 5 indicators, tree section + MainMenu Força): cost `round(100 × 1.25^level)`; effect +3% (Força/Valor), +3 px (Raio), +0.25 s (Tempo), −0.02 s spawn (Fluxo); reset on prestige.
- **Passive reroll**: 50 coins, doubling per reroll within the same station.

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

- **Contracts**: unlock at Conductor lv4 or `magnata_3`; 3 slots (4 with `magnata_3`), one daily; 15 templates; rewards `max(20, 30 + 5 × line_station)` coins (×2 daily), capped at 25% of the average income of the last 5 stations when history exists, Conductor XP `max(3, 5 + floor(line_station/2))` (×2 daily), plus 1 Seal for daily and +1 Seal with `magnata_6`. Daily reroll once per day.
- **Album + shiny (Nv. 8)**: unlock at Conductor level 8 (`album_unlock_level = 8`). Milestones 100/1,000 per passenger type give +1% income each; complete 25-type album with `magnata_colecionador` ×1.5. Album counts every boarding; the UI highlights the newly unlocked tier after the `TierUnlock` modal.
- **Prestige**: available at `best_station >= 50` or `conductor_level >= cap`; reward `max(1, floor(best_station/10) + floor(conductor_level/2))` Seals; resets coins/indicators/rules/infinite/line/bosses/contracts and `conductor_xp`; keeps level/tiers/line nodes/album/meta/seals; raises cap by +5; restores points to `floor(level/2) + meta_pontos`; resets `respec_free_used`.
- **Meta upgrades** (Seal costs `[1,2,3,5]`, capped at 5 per key): `renda` +5% income/level, `pontos` +1 point, `condutor` +1 level (up to cap), `offline` +25%/level.
- **Offline**: requires auto conductors; `rate/h = 120 × 0.25 × conductors × (1 + 0.25 × (stage−1)) × (1 + 0.25 × meta_offline) × 2^(magnata_imperio)`; elapsed clamped to `[0, 8h]`; result floored; backward clock gives 0; capped at 30% of estimated active income/hour when recent income history exists.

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
- 5 indicators × 15 ranks with staggered level/foundation gates, formula prices, line nodes, coin sinks;
- prestige/Seals/meta upgrades and auto-prestige (`--prestiges`, default 1) to measure cycle 2;
- offline calculation.

Run from the project root:

```bash
python3 scripts/sim.py --scenario atual --stations 50 --rates 3
python3 scripts/sim.py --stations 50 --rates 2,3,4
python3 scripts/sim.py --stations 200 --rates 3 --prestiges 1
```

### Results: 50 stations, seed 1234, current scenario (after balance rework)

| Click rate | First purchase | First boss win | Nv. 20 / first prestige | Ranks/line nodes cycle 1 | Tiers final | Cycle 2 to boss 1 | Boarded avg 1–50 |
|------------|----------------|----------------|--------------------------|--------------------------|-------------|-------------------|------------------|
| 3 clicks/s | station 1 | station 10 (2.4 min) | station 38 (15.6 min) | 38/79 + 12 rules | 4 | 3.5 min (1.46× cycle 1) | 97.6% |

Pacing (cycle 1, optimal bot): **1.00 coin nodes/station** average (max 4 in one station when a gate opens), bank/income ratio **0.40×** average (max 2.12×, target < 4×). Before the rework the same bot finished cycle 1 with 53/54 coin skills and station 35 alone paid ~1.15M coins; now the tree does not close in cycle 1 (38/79) and mastery ranks XI–XV + sinks carry progression across prestiges. The bot plays perfectly (optimal cards, no pauses), so human pacing is slower than these numbers.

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

## Capacidade, tempo e árvore livre (save v4)

- **Assentos**: base 30, trem parte ao lotar (HUD `🚂 n/30`); boss fora do teto e isento do corte de duração; família = 3 assentos (não embarca sem lugar). Vagões +10 (gates/preços em `Skill-Tree.md`), resetam no prestígio, respec devolve pelo preço pago.
- **Cartas de capacidade**: Banco Extra +5 normal (teto +15), Vagão Reserva +10 rara (2x), Trem Longo +20 épica (retorno decrescente), Corredor em Pé +50% assentos/bilhetes −15% lendária, Classe Executiva −10 assentos/bilhetes ×2 lendária, Trem Infinito mítica sem teto.
- **Tempo**: duração total ×0,67 (boss isento); relógios viraram % (Apito Final últimos 25%, Hora do Rush últimos 30%, Segunda Chance +30%, dourado/fantasma proporcionais); Relógio Quebrado dura até lotar. Tempo +1 s/rank; boss HP ×14.
- **Árvore livre**: sem fundação/nível no ciclo 1; regra paga `300 × 1,35^n`; ponto de especialização aposentado vira desconto do Condutor (−1%/nível, teto 20% + meta). Sink infinito +3%, `100 × 1,25^n`.
- **XP/contratos/migração**: XP do Condutor +1/10 embarques e +25% ao lotar; contratos de embarque ≤30; save v3 migra com vagões retroativos pelo recorde (20→I … 70→VI) e pontos não gastos a 150 moedas/ponto.
- **Simulação** (`scripts/sim.py`, 60 estações, 4 sementes): a 3 cliques/s skills 76–81, saldo 0,3–1,4× renda, compras/est. 2,1–3,9, sem compra 4, boss 5–6/6, level-ups/est. 4,8–7,5, sessão 13,8–14,9 min, embarques estágio médio 55–59. A 2 cliques/s o bot fica abaixo (skills 43–64, boss 0–2/8) — limite já previsto na análise §7.4 para humano lento sem seleção.
