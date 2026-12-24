# Skill Tree v3 - TicketRush

## Structure (78 Nodes)

The permanent tree is built around **Conductor level (1–20)** and has three node types:

- **Indicators**: 5 categories × 10 ranks (Força, Raio, Tempo, Valor, Fluxo) — bought with coins.
- **Passageiros (line nodes)**: 4 nodes that unlock passenger Tiers 2–5 — bought with coins after defeating the corresponding boss. They appear in a dedicated **Passageiros** section at the top of the tree with silhouettes of the 5 new passengers and `+% bilhetes/passageiro`.
- **Rule nodes**: 3 branches × (6 nodes + 2 exclusive capstones) = 24 nodes — bought with specialization points.

XP was removed from the tree; the XP category no longer exists. **Fluxo** merges the old Spawn + Início categories. Rule nodes are not available at game start; the UI shows every node with its lock reason.

## Conductor Level (1–20)

- Persistent across runs and prestige; XP comes from completed stations, boss victories/attempts (50% on failure) and completed contracts.
- Curve: per-level requirement from accumulated `25 × lv^1.7`; catch-up bonus `+50%` when below expected level.
- Rank `r` of any indicator unlocks at Conductor level `2r − 1`.
- Even levels grant `+1` specialization point (10 total up to level 20).
- Prestige keeps the Conductor level and raises the cap by `+5` per prestige.

## Indicators

| Indicator | Effect per rank | Ranks I–X cost (coins) | Payback (stations) |
|-----------|-----------------|------------------------|--------------------|
| Força (`forca`) | +25% click damage (multiplicative) | 12, 30, 55, 110, 220, 400, 850, 1500, 2800, 5700 | 2.0 → 7.0 |
| Raio (`raio`) | +15 px cursor hit radius | 31, 58, 95, 160, 270, 450, 720, 1150, 1900, 3150 | 2.0 → 7.0 |
| Tempo (`tempo`) | +2 s station duration (base 12 s) | 24, 47, 80, 140, 235, 400, 660, 1050, 1750, 2850 | 2.0 → 7.0 |
| Valor (`valor`) | +1 coin per ticket | 28, 55, 95, 165, 290, 500, 850, 1400, 2300, 3800 | 2.0 → 7.0 |
| Fluxo (`fluxo`) | -0.10 s spawn interval and +1 initial passenger | 10, 25, 50, 100, 200, 380, 780, 1350, 2500, 4700 | 2.0 → 7.0 |

Effects are flat per rank; Força is multiplicative (`1.25^rank`). Force nodes show breakpoint tooltips such as `Comum: 3 → 2 cliques · Elite: 12 → 8 cliques`, computed against the actual station-scaled HP.

### Foundation Gate (Cross-Tree)

To buy indicator rank `r`, the player needs foundation points from the **other four** indicators:

| Target rank | I | II | III | IV | V | VI | VII | VIII | IX | X |
|-------------|---|---|-----|----|----|---|-----|------|----|---|
| Foundation required | 0 | 2 | 4 | 6 | 9 | 12 | 15 | 19 | 23 | 27 |

- Each other indicator contributes at most `r` points (teto por indicador).
- Extra width checks: rank IV needs ≥3 other indicators at rank ≥II; rank VII needs ≥4 other indicators at rank ≥III.
- No specific indicator is ever required; any combination works.
- Rank `r > 1` also requires rank `r−1` of the same indicator.

## Line Nodes (Tier Unlocks)

| Node | Unlocks | Conductor level | Foundation | Cost | Boss required |
|------|---------|-----------------|------------|------|---------------|
| `linha_regular` | Tier 2 | 5 | 6 | 120 | station 10 |
| `linha_premium` | Tier 3 | 9 | 12 | 350 | station 20 |
| `linha_elite` | Tier 4 | 13 | 19 | 900 | station 30 |
| `linha_lendaria` | Tier 5 | 17 | 23 | 3500 | station 40 |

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

1. Valor I — +1 coin per ticket
2. XP +25% — +25% run XP
3. Contratos — +1 active contract (4 total) and unlocks contracts early
4. Valor II — +2 coins per ticket
5. Passageiro Dourado — a golden passenger spawns every 5 s (×10 tickets)
6. Contratos Pagam Selo — completed contracts also grant +1 Seal
7. Capstone (choose 1): **Império** (offline ×2 and automatic collection) or **Colecionador** (shiny 5× more likely and complete album grants +50% permanent income)

## Respec and Infinite Upgrade

- **Respec ranks** (`respec_ranks()`): removes all indicator ranks and refunds 80% of their coin cost; rule nodes and line nodes are preserved. The **first respec in each prestige cycle is free (100% refund)** (`respec_free_used`); prestige resets it. The button shows `Respec (grátis)` when the free respec is available.
- **Infinite Força upgrade** (outside the tree): `buy_infinite_forca()` gives +10% click damage per level; cost starts at 50 coins and grows ×1.6 per level (`get_infinite_forca_cost()`). Reset on prestige.

## UI (4 Locks)

Each node shows one of four states via `GameManager.get_skill_lock_reason()`:

- **Level lock**: `Nv. X` (gray)
- **Foundation/prerequisite lock**: `Fundação X/Y`, `Requer nó anterior`, `Boss da estação N`, `Capstone exclusivo` (purple/dark)
- **No coins/points**: cost in red (`Custo: N` / `Pontos: 0/1`)
- **Buyable**: bright with gold cost and pulse/available color

Tooltips include effect, Force breakpoints, rank/level/foundation, estimated payback and, for line nodes, `Tier N: +X% bilhetes/passageiro`, the 5 new passengers as `???` silhouettes while locked (names after unlock), and the lock reason. The **Passageiros** line section is rendered first/top of the Scroll content, followed by the 5×10 indicator grid and the 3 branch columns. The header shows Conductor level/XP, coins, special points and the foundation bar with per-indicator ranks; the footer has the Respec button (`Respec (grátis)` / `Respec (80%)`). Closing the tree after a line purchase shows `TierUnlock` ("Novo passageiro na plataforma!"); afterwards the album opens highlighting the new tier when Nv. 8 is reached.

## Migration

Legacy saves (pre-v3 tree) migrate on load: old categories map proportionally to indicator ranks (cap 10), Spawn+Início are merged into Fluxo, 100% of coins spent on the XP category are refunded, Conductor level is estimated from progress, and retroactive tiers/line nodes are granted from the station record.

## Persistence

`unlocked_skills` stores all purchased node IDs (indicator, line and rule). `conductor_level`, `conductor_xp`, `special_points`, `prestige_count`, `seals`, `meta_upgrades`, `infinite_forca_level`, `respec_free_used` and `bosses_defeated` are persisted in save v3.
