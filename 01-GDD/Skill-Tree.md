# Skill Tree v3 - TicketRush

## Structure (109 Nodes)

The permanent tree is built around **Conductor level (1–20)** and has three node types:

- **Indicators**: 5 categories × 15 ranks (I–X + mastery XI–XV post-prestige) (Força, Raio, Tempo, Valor, Fluxo) — bought with coins.
- **Passageiros (line nodes)**: 4 nodes that unlock passenger Tiers 2–5 — bought with coins after defeating the corresponding boss. They appear in a dedicated **Passageiros** section at the top of the tree with silhouettes of the 5 new passengers and `+% bilhetes/passageiro`.
- **Rule nodes**: 3 branches × (6 nodes + 2 exclusive capstones + 2 post-prestige sinks) = 30 nodes — bought with specialization points (sinks also cost coins).

XP was removed from the tree; the XP category no longer exists. **Fluxo** merges the old Spawn + Início categories. Rule nodes are not available at game start; the UI shows every node with its lock reason.

## Conductor Level (1–20)

- Persistent across runs and prestige; XP comes from completed stations, boss victories/attempts (50% on failure) and completed contracts.
- Curve: per-level requirement from accumulated `25 × lv^1.7`; catch-up bonus `+50%` when below expected level.
- Staggered gates (ranks I–X): Fluxo/Força `2r−1`, Tempo `2r`, Raio/Valor `2r+1`; mastery XI–XV at Nv. 21/23/25/27/29.
- Even levels grant `+1` specialization point (10 total up to level 20).
- Prestige keeps the Conductor level and raises the cap by `+5` per prestige.

## Indicators

| Indicator | Effect per rank | Ranks I–X cost (coins) | Payback (stations) |
|-----------|-----------------|------------------------|--------------------|
| Força (`forca`) | +25% click damage (multiplicative; +15% XI–XV) | `round5(20 × 1.75^(r−1))`: 20 … 3,080 (X) … 50,530 (XV) | 2.0 → 7.0 |
| Raio (`raio`) | +15 px cursor hit radius (+10 px XI–XV) | `round5(25 × 1.75^(r−1))`: 25 … 3,850 … 63,165 | 2.0 → 7.0 |
| Tempo (`tempo`) | +2 s station duration (+1 s XI–XV) | `round5(20 × 1.75^(r−1))`: 20 … 3,080 … 50,530 | 2.0 → 7.0 |
| Valor (`valor`) | +4% ticket value (multiplicative; +2.5% XI–XV) | `round5(30 × 1.75^(r−1))`: 30 … 4,620 … 75,795 | 2.0 → 7.0 |
| Fluxo (`fluxo`) | -0.10 s spawn +1 initial (−0.05 s XI–XV) | `round5(15 × 1.75^(r−1))`: 15 … 2,310 … 37,900 | 2.0 → 7.0 |

Effects are flat per rank; Força is multiplicative (`1.25^rank`). Force nodes show breakpoint tooltips such as `Comum: 3 → 2 cliques · Elite: 12 → 8 cliques`, computed against the actual station-scaled HP.

### Foundation Gate (Cross-Tree)

To buy indicator rank `r`, the player needs foundation points from the **other four** indicators:

| Target rank | I | II | III | IV | V | VI | VII | VIII | IX | X | XI | XII | XIII | XIV | XV |
|-------------|---|---|-----|----|---|----|-----|------|----|---|----|-----|------|-----|----|
| Foundation required | 0 | 3 | 6 | 10 | 14 | 19 | 24 | 29 | 33 | 36 | 40 | 44 | 48 | 52 | 56 |

- Each other indicator contributes at most `r` points (teto por indicador).
- Extra width checks: rank IV needs ≥3 other indicators at rank ≥II; rank VII needs ≥4 other indicators at rank ≥III.
- No specific indicator is ever required; any combination works.
- Rank `r > 1` also requires rank `r−1` of the same indicator.

## Line Nodes (Tier Unlocks)

| Node | Unlocks | Conductor level | Foundation | Cost | Boss required |
|------|---------|-----------------|------------|------|---------------|
| `linha_regular` | Tier 2 | 5 | 6 | 300 | station 10 |
| `linha_premium` | Tier 3 | 9 | 12 | 900 | station 20 |
| `linha_elite` | Tier 4 | 13 | 19 | 2500 | station 30 |
| `linha_lendaria` | Tier 5 | 17 | 23 | 7000 | station 40 |

Line nodes require all three locks (level, foundation, boss defeated) plus coins. Buying one unlocks the tier permanently and opens the `TierUnlock` modal after closing the tree.

## Rule Branches (Specialization Points)

Each branch has 6 sequential nodes (levels 2, 4, 6, 10, 12, 16) plus 2 mutually exclusive capstones (level 18). Each node costs 1 specialization point; capstones share an `exclusivo_grupo` so only one can be bought.

### Punho de Ferro

1. Punho de Ferro I — +25% click damage (multiplicative)
2. Crítico I — +10% crit chance
3. Impacto — knockback ×2
4. Punho de Ferro II — +25% click damage (multiplicative)
5. Splash — overkill splash becomes 100%
6. Crítico II — crit becomes ×4 and grants +1 ticket per crit kill
7. Capstone (choose 1): **Terremoto** (every 10 clicks, a screen-wide wave) or **Executor** (passengers below 30% HP board instantly)

### Maestro da Plataforma

1. Raio I — +20 px hit radius
2. Cadência — spawn interval -0.15 s
3. Combo — +2% extra combo per stack and +25 stack cap
4. Raio II — +20 px hit radius
5. Condutor Automático — 1 NPC clicks 1×/s on the most valuable passenger
6. Combo Eterno — combo does not reset on empty clicks
7. Capstone (choose 1): **Hora do Rush** (last 5 s: spawn ×3, tickets ×2) or **Orquestra** (3 auto conductors)

### Magnata

1. Valor I — +10% ticket value
2. XP +25% — +25% run XP
3. Contratos — +1 active contract (4 total) and unlocks contracts early
4. Valor II — +20% ticket value
5. Passageiro Dourado — a golden passenger spawns every 5 s (×10 tickets)
6. Contratos Pagam Selo — completed contracts also grant +1 Seal
7. Capstone (choose 1): **Império** (offline ×2 and automatic collection) or **Colecionador** (shiny 5× more likely and complete album grants +50% permanent income)

## Respec and Infinite Upgrade

- **Respec ranks** (`respec_ranks()`): removes all indicator ranks and refunds 90% of the price actually paid; rule nodes and line nodes are preserved. The **first respec in each prestige cycle is free (100% refund)** (`respec_free_used`); prestige resets it. The button shows `Respec (grátis)` when the free respec is available.
- **Infinite upgrades** (all indicators, tree section; Força also in MainMenu): cost `round(100 × 1.35^level)`, effect +2%/+3 px/+0.25 s/−0.02 s spawn. Reset on prestige.
- **Post-prestige sinks**: 6 rule nodes (2 per branch, Nv. 22/26) cost 1 point + 2,000–8,000 coins.

## UI (4 Locks)

Each node shows one of four states via `GameManager.get_skill_lock_reason()`:

- **Level lock**: `Nv. X` (gray)
- **Foundation/prerequisite lock**: `Fundação X/Y`, `Requer nó anterior`, `Boss da estação N`, `Capstone exclusivo` (purple/dark)
- **No coins/points**: cost in red (`Custo: N` / `Pontos: 0/1`)
- **Buyable**: bright with gold cost and pulse/available color

Tooltips include effect, Force breakpoints, rank/level/foundation, estimated payback and, for line nodes, `Tier N: +X% bilhetes/passageiro`, the 5 new passengers as `???` silhouettes while locked (names after unlock), and the lock reason. The **Passageiros** line section is rendered first/top of the Scroll content, followed by the 5×15 indicator grid and the 3 branch columns. The header shows Conductor level/XP, coins, special points and the foundation bar with per-indicator ranks; the footer has the Respec button (`Respec (grátis)` / `Respec (90%)`). Closing the tree after a line purchase shows `TierUnlock` ("Novo passageiro na plataforma!"); afterwards the album opens highlighting the new tier when Nv. 8 is reached.

## Migration

Balance-rework migration never confiscates coins or bought nodes; prices/gates apply only to unpurchased nodes, and respec refunds use the price actually paid. Legacy saves (pre-v3 tree) migrate on load: old categories map proportionally to indicator ranks (cap 10), Spawn+Início are merged into Fluxo, 100% of coins spent on the XP category are refunded, Conductor level is estimated from progress, and retroactive tiers/line nodes are granted from the station record.

## Persistence

`unlocked_skills` stores all purchased node IDs (indicator, line and rule). `conductor_level`, `conductor_xp`, `special_points`, `prestige_count`, `seals`, `meta_upgrades`, `infinite_levels`, `skill_paid_costs`, `recent_station_income`, `respec_free_used` and `bosses_defeated` are persisted in save v3.
