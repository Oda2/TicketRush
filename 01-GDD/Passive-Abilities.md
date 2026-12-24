# Passive Abilities and Rule Cards - TicketRush

## Overview

XP and levels are **run-only** progression: at the start of every station, `xp = 0`, `level = 1`, `tickets = 0`, and all passive/rule cards are cleared. During a station, tickets grant XP; whenever the player reaches a new level, the game pauses and shows **3 choices** (`PassiveChoice.tscn`). Choosing applies the effect for the rest of the station and resumes. At station end everything resets; coins and the permanent skill tree remain saved.

- Permanent upgrades come from the 78-node v3 tree in `Skill-Tree.md`.
- Temporary upgrades are **36 resources** in `resources/passives/`: **24 percentage passives** across 5 rarities plus **12 rule cards** (`tipo = "regra"`, rarity `regra`, label `CARTA DE REGRA`).

## Selection Rules

- `roll_passive_options(3)` picks up to `count - 1` (2) distinct unowned **rule cards** weighted by `peso`, then at most **1 percentage passive** weighted by `peso`. Remaining slots (if rule cards are exhausted) are filled with percentage passives from the full pool. Within one offer options are distinct.
- **Rule cards never stack**: once active (`active_passives` has the id), they leave the rule pool and cannot appear again during that station. `apply_passive` ignores a duplicate rule card.
- **Percentage passives stack**: the same percentage passive can be offered and chosen again on later level-ups, adding another stack (`active_passives[id] += 1`).
- On a fresh station there are 12 rule cards available, so a typical offer is **2 rule cards + 1 percentage passive**. After all rule cards are owned, offers become percentage passives.
- Time and Spawn percentage passives update current station timers immediately when chosen (`Station.apply_passive_timers()`): the current duration increases if the new total is higher, and the spawn timer shortens if the new interval is lower. Rule cards with persistent spawn/duration multipliers apply through the effective formulas.

## Formulas With Passives

| System | Formula |
|--------|---------|
| Time | `max(3.0, (12.0 + bonus_tempo) × (1 + passive_tempo) × 0.70^(regra_trem_expresso))` |
| Ray (hit radius) | `max(10.0, (55.0 + bonus_raio) × (1 + passive_raio))` |
| Force / click damage | `click_power = multiplicador_forca × (1 + passive_forca) × 1.25^(punho_1) × 1.25^(punho_4) × 1.10^infinite`; `click_damage = 10 × click_power × (1 + combo) × 2^(apito_final_low_time)` |
| Value / ticket value | `ticket_value = max(1, round((5 + bonus_valor) × (1 + passive_valor)))`; ticket rewards scale `× 1.05^stations_completed` and global income multipliers |
| Spawn | `max(0.4, (1.2 - bonus_spawn) / (1 + passive_spawn) / 2^(plataforma_lotada) / 3^(hora_rush_last_5s))` |
| XP | `xp_gained = round(bilhetes × 10 × (1 + bonus_xp) × (1 + passive_xp))` |
| HP | `cliques_base × 10 × 1.04^stations_completed × 1.30^(plataforma_lotada) × 0.60^(turma_escola)` |

Additional rule-card modifiers: Trem Expresso ×2 tickets; golden ×10; shiny ×5; boss ×5; crit kill `+1` (punho_6) / `+2` (Gorjeta Generosa); overkill splash 100% (Mão Pesada / punho_5); knockback ×3 (Mão Pesada); second chance +5 s once; VIP Ultimate guaranteed at start; Bilhete Premiado +1 level per 20 tickets.

## Rarity and Weights (Percentage Passives)

Each level-up percentage slot uses weighted sampling (`peso`):

| Rarity | Label | Typical weight | Meaning |
|--------|-------|----------------|---------|
| Common | COMUM | 85–100 | Appears most often |
| Uncommon | INCOMUM | 48–50 | Moderate frequency |
| Rare | RARO | 14–20 | Less frequent |
| Epic | ÉPICO | 7 | Rare |
| Legendary | LENDÁRIO | 3 | Very rare |
| Rule | CARTA DE REGRA | 25–50 (rule pool) | Mechanical rule card, max 1 stack |

Time passives are intentionally rare (Rare/Epic/Legendary with weights 18, 14, 7, 3). Rule cards have their own weights in the table below and are drawn from the separate unowned rule pool.

## Percentage Passive Catalog (24)

| ID | Name | Category | Rarity | Weight | Effect |
|----|------|----------|--------|--------|--------|
| `tempo_ritmo_leve` | Ritmo Constante | Tempo | Raro | 18 | +3% station duration |
| `tempo_fluxo_estavel` | Fluxo Estável | Tempo | Raro | 14 | +5% station duration |
| `tempo_hora_extra` | Hora Extra | Tempo | Épico | 7 | +8% station duration |
| `tempo_turno_eterno` | Turno Eterno | Tempo | Lendário | 3 | +12% station duration |
| `raio_foco_leve` | Foco Leve | Raio | Comum | 100 | +4% cursor hit radius |
| `raio_alcance_amplo` | Alcance Amplo | Raio | Comum | 85 | +6% cursor hit radius |
| `raio_onda_expansiva` | Onda Expansiva | Raio | Incomum | 50 | +10% cursor hit radius |
| `raio_dominio_total` | Domínio Total | Raio | Raro | 18 | +16% cursor hit radius |
| `forca_punho_firme` | Punho Firme | Força | Comum | 100 | +15% click damage |
| `forca_golpe_preciso` | Golpe Preciso | Força | Comum | 85 | +20% click damage |
| `forca_impacto_brutal` | Impacto Brutal | Força | Incomum | 50 | +25% click damage |
| `forca_furia` | Fúria | Força | Raro | 16 | +40% click damage |
| `valor_moeda_extra` | Moeda Extra | Valor | Comum | 100 | +10% ticket value |
| `valor_gorjeta` | Gorjeta | Valor | Comum | 85 | +15% ticket value |
| `valor_mercado` | Mercado Aquecido | Valor | Incomum | 48 | +25% ticket value |
| `valor_fortuna` | Fortuna | Valor | Raro | 14 | +40% ticket value |
| `spawn_fluxo_rapido` | Fluxo Rápido | Spawn | Comum | 100 | +4% spawn speed |
| `spawn_onda_extra` | Onda Extra | Spawn | Comum | 85 | +6% spawn speed |
| `spawn_cadencia` | Cadência | Spawn | Incomum | 50 | +10% spawn speed |
| `spawn_torrente` | Torrente | Spawn | Raro | 18 | +16% spawn speed |
| `xp_aprendizado` | Aprendizado | XP | Comum | 100 | +5% XP gain |
| `xp_foco` | Foco | XP | Comum | 85 | +8% XP gain |
| `xp_experiencia` | Experiência | XP | Incomum | 50 | +12% XP gain |
| `xp_maestria` | Maestria | XP | Raro | 18 | +20% XP gain |

## Rule Card Catalog (12)

All rule cards have `tipo = "regra"`, `raridade = "regra"`, `categoria = "regra"`, and `efeito_valor = 0` (effects are mechanical, handled in `GameManager`/`Station`/`Passenger`).

| ID | Name | Weight | Effect / Implementation |
|----|------|--------|--------------------------|
| `regra_domino` | Efeito Dominó | 50 | On boarding, other passengers within 100 px take 30% of the boarded passenger's max HP; non-recursive (`_domino_running` guard) |
| `regra_apito_final` | Apito Final | 50 | Click damage ×2 during the last 3 s of the station |
| `regra_turma_escola` | Turma da Escola | 45 | Normal spawn ticks spawn groups of 4; passenger HP ×0.60 while active |
| `regra_gorjeta_generosa` | Gorjeta Generosa | 45 | Critical kills grant +2 extra tickets |
| `regra_trem_expresso` | Trem Expresso | 35 | Station duration ×0.70 (minimum 3 s); ticket rewards ×2 |
| `regra_plataforma_lotada` | Plataforma Lotada | 35 | Spawn interval ÷2 (minimum 0.4 s); passenger HP ×1.30 |
| `regra_ima_passageiros` | Ímã de Passageiros | 40 | Active passengers drift toward the screen center at 14 px/s |
| `regra_segunda_chance` | Segunda Chance | 30 | Once per station, when time would expire, adds +5 s and keeps the station running |
| `regra_vip_plataforma` | VIP na Plataforma | 25 | Guarantees 1 extra VIP Ultimate at station start |
| `regra_combo_eterno` | Combo Eterno | 35 | Empty clicks do not reset combo |
| `regra_mao_pesada` | Mão Pesada | 30 | Knockback ×3 and overkill splash becomes 100% |
| `regra_bilhete_premiado` | Bilhete Premiado | 30 | Every 20 tickets earned in the station grants +1 run level instantly (thresholds 20, 40, 60, ...) |

Hora do Rush (`maestro_hora_rush`) additionally gives an extra copy of ticket rewards for boardings in the last 5 s (in addition to spawn ×3).

## UI and Data

- Data resources: `resources/passives/*.tres` (`PassiveData`, fields `tipo`, `categoria`, `raridade`, `peso`, `efeito_valor`), generated by `tools/gen_resources.py`.
- Selection UI: `scenes/UI/PassiveChoice.tscn` + `scripts/PassiveChoice.gd` (CanvasLayer 50, `process_mode = ALWAYS`), pausing the scene tree while visible. Rule cards use label `CARTA DE REGRA` and gold color.
- HUD shows total active stacks in **Passivas** (percentage stacks + rule card count).
- `GameManager`: `roll_passive_options(3)`, `apply_passive(passive)`, `get_passive_bonus(category)`, `get_total_active_passives()`, `has_rule_card(id)`.
- `level_up_gained(new_level)` is emitted on each level reached during a station; `Main` queues and displays choices.
- Rule nodes in the permanent tree use the same `unlocked_skills` list and are checked by `GameManager.has_rule_node(id)` (e.g. `maestro_6` also prevents combo reset).
