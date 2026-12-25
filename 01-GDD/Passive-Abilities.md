# Passive Abilities and Rule Cards - TicketRush

## Overview

XP and levels are **run-only** progression: at the start of every station, `xp = 0`, `level = 1`, `tickets = 0`, and all passive/rule cards are cleared. During a station, tickets grant XP; whenever the player reaches a new level, the game pauses and shows **3 cards** (`PassiveChoice.tscn`) that flip over in sequence. Choosing applies the effect for the rest of the station and resumes. At station end everything resets; coins and the permanent skill tree remain saved.

- Permanent upgrades come from the 109-node tree in `Skill-Tree.md`.
- Temporary upgrades are **50 cards** in `resources/passives/`: **29 percentage passives + 21 rule cards**, in one unified rarity system.

## Card Rarities (unified system)

Each of the 3 slots rolls **rarity first, then the card** inside that rarity
(weighted by `peso`, no repeated card, no repeated percentage category,
owned rule cards leave the pool; empty pool drops one rarity):

| Rarity | Chance/slot | Pool | Power target |
|--------|------------:|-----:|-------------:|
| Normal | 62% | 19 | ~30 |
| Rara | 24% | 12 | ~55 |
| Épica | 9% | 7 | ~85 |
| Lendária | 3.5% | 8 | ~120 |
| **Mítica** | **0.25%** | 4 | ~170 |

- Pure percentage only up to Épica (new epic percentages: Força/Valor +60%,
  Raio/Spawn +24%, XP +30%); Lendária/Mítica are always rule cards
  (Turno Eterno is the Tempo exception).
- **Mythic locks**: Conductor Nv. 10+, max 1 offered per station, only in the
  first 6 choices, 5-station cooldown after taking one, max 1 active.
- **Pity** (persistent, per slot): Épica+ every 30 slots, Lendária+ every
  120, Mítica soft pity from 400 (+0.25pp/50 slots) and hard pity at 800.
  Rerolls feed pity.
- **Stacking**: Normal/Rara percentage stacks additively; Épica percentage
  has diminishing returns (100/70/50/30%); rule cards never stack — a
  forced duplicate becomes **Fragments** (also +5 for Normal beyond 5
  stacks). 100 Fragments = free reroll or guaranteed Rara next choice.
- **Reroll**: 50 coins doubling per station, no rarity kept; locking 1 card
  costs +50% and keeps it in the offer.
- **Card album** (in the Album panel): seen = silhouette, chosen = unlocked,
  grouped by rarity, cosmetic titles (all 4 Míticas = "Maquinista Mítico").
- **New legendary rules**: Condutor Fantasma (auto-board every 2s), Bilhete
  Dourado Eterno (+2% golden chance), Plataforma Infinita (no simultaneous
  passenger cap; default cap 16), Relógio Quebrado (no timer — ends at 25
  boarded, 60s safety cap, tickets −30%), Eco do Apito (25% board nearest).
- **Mythic rules**: Trem do Tempo (repeat the station with the same cards,
  tickets ×0.5, once per sequence), Coração da Linha (click hits the whole
  platform, costs 1 ticket/click), Estação Lendária (all passengers max
  unlocked tier, HP ×2), Pacto do Maquinista (tickets ×2, duration ×0.5).
- Visual: 240×340 cards drawn in code, frame/particles/sound per rarity,
  sequential flip reveal (Mythic: prism frame, darkened screen, bigger
  card); respects "reduce animations".

## Percentage Passive Catalog (29, legacy table)

| ID | Name | Category | Rarity | Weight | Effect |
|----|------|----------|--------|--------|--------|
| `tempo_ritmo_leve` | Ritmo Constante | Tempo | Rara | 18 | +3% station duration |
| `tempo_fluxo_estavel` | Fluxo Estável | Tempo | Rara | 14 | +5% station duration |
| `tempo_hora_extra` | Hora Extra | Tempo | Épica | 7 | +8% station duration |
| `tempo_turno_eterno` | Turno Eterno | Tempo | Lendária | 3 | +12% station duration |
| `raio_foco_leve` | Foco Leve | Raio | Normal | 100 | +4% cursor hit radius |
| `raio_alcance_amplo` | Alcance Amplo | Raio | Normal | 85 | +6% cursor hit radius |
| `raio_onda_expansiva` | Onda Expansiva | Raio | Normal | 50 | +10% cursor hit radius |
| `raio_dominio_total` | Domínio Total | Raio | Rara | 18 | +16% cursor hit radius |
| `forca_punho_firme` | Punho Firme | Força | Normal | 100 | +15% click damage |
| `forca_golpe_preciso` | Golpe Preciso | Força | Normal | 85 | +20% click damage |
| `forca_impacto_brutal` | Impacto Brutal | Força | Normal | 50 | +25% click damage |
| `forca_furia` | Fúria | Força | Rara | 16 | +40% click damage |
| `valor_moeda_extra` | Moeda Extra | Valor | Normal | 100 | +10% ticket value |
| `valor_gorjeta` | Gorjeta | Valor | Normal | 85 | +15% ticket value |
| `valor_mercado` | Mercado Aquecido | Valor | Normal | 48 | +25% ticket value |
| `valor_fortuna` | Fortuna | Valor | Rara | 14 | +40% ticket value |
| `spawn_fluxo_rapido` | Fluxo Rápido | Spawn | Normal | 100 | +4% spawn speed |
| `spawn_onda_extra` | Onda Extra | Spawn | Normal | 85 | +6% spawn speed |
| `spawn_cadencia` | Cadência | Spawn | Normal | 50 | +10% spawn speed |
| `spawn_torrente` | Torrente | Spawn | Rara | 18 | +16% spawn speed |
| `xp_aprendizado` | Aprendizado | XP | Normal | 100 | +5% XP gain |
| `xp_foco` | Foco | XP | Normal | 85 | +8% XP gain |
| `xp_experiencia` | Experiência | XP | Normal | 50 | +12% XP gain |
| `xp_maestria` | Maestria | XP | Rara | 18 | +20% XP gain |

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
