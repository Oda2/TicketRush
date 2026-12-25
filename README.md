<div align="center">

# 🚂 TicketRush

**Clicker/idle de estação de trem** — clique nos passageiros, encha o trem,
coleccione cartas raras e faça a linha crescer estação após estação.

<img src="assets/sprites/train_locomotive.png" width="300" alt="Locomotiva do TicketRush">
<img src="assets/sprites/train_carriage.png" width="300" alt="Vagão do TicketRush">

[![CI](https://github.com/Oda2/TicketRush/actions/workflows/ci.yml/badge.svg)](https://github.com/Oda2/TicketRush/actions/workflows/ci.yml)
[![Release](https://github.com/Oda2/TicketRush/actions/workflows/release.yml/badge.svg)](https://github.com/Oda2/TicketRush/actions/workflows/release.yml)
[![Jogar no navegador](https://img.shields.io/badge/▶_jogar-GitHub_Pages-2ea44f)](https://oda2.github.io/TicketRush/)
[![Godot 4.3](https://img.shields.io/badge/Godot-4.3-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org/download/archive/4.3-stable/)
[![Licença MIT](https://img.shields.io/badge/licença-MIT-yellow.svg)](LICENSE)
[![Último commit](https://img.shields.io/github/last-commit/Oda2/TicketRush)](https://github.com/Oda2/TicketRush/commits/main)

🎮 **[Jogar agora no navegador](https://oda2.github.io/TicketRush/)** · 📱 Android via Google Play (em preparação)

</div>

---

## 🎯 O jogo

Você é o condutor. Passageiros chegam à plataforma, você clica neles para
vender bilhetes e fazê-los embarcar — mas o trem tem **assentos limitados**
(30 no início) e parte quando lota ou quando o tempo acaba. Bilhetes viram
moedas, moedas viram habilidades, e a cada 10 estações um **boss** guarda a
próxima linha de passageiros.

## ✨ Destaques

- 🪑 **Capacidade do trem** — 30 assentos base, tronco **Vagões** (+10 por nó)
  e cartas de capacidade; o trem parte ao lotar.
- 🌳 **Árvore de habilidades livre (119 nós)** — 5 indicadores × 15 ranks,
  linhas de passageiros, vagões e regras pagas em moedas; sem travas de
  fundação no ciclo 1, você escolhe a ordem.
- 🃏 **Cartas de passiva com raridade** — Normal, Rara, Épica, Lendária e
  **Mítica** (0,25%), com pity persistente, álbum de coleção e fragmentos.
- 👥 **25 passageiros em 5 tiers** — do Comum ao VIP Ultimate, com
  comportamentos (apressado ⏰, escudo 🛡, família 👨‍👩‍👧, ladrão 💰),
  shiny ✨ e boss a cada 10 estações.
- 🌦️ **Eventos de estação** — Hora do Rush, Chuva, Trem Atrasado, Festival
  e Plataforma Cheia.
- 🎖️ **Condutor, contratos e prestígio** — nível permanente, contratos
  diários, "Nova Linha" com Selos e meta-upgrades, renda offline.
- 🎵 **Música e sons CC0**, menu animado, fumacinha e portas do trem,
  passageiros andando pela plataforma.
- ⚙️ **Configurações** — volumes, janela/tela cheia no PC, partículas,
  reduzir animações, pausa (Esc/P) e reset do save com backup.

<div align="center">
<img src="assets/sprites/backgrounds/city_1.png" width="720" alt="Cidade futurista, fundo das estações">
<br><em>Uma das 4 cidades do trajeto — o cenário muda a cada 5 estações.</em>
</div>

## 🕹️ Como jogar

| Ação | Controle |
|---|---|
| Vender bilhete / embarcar | Clique ou toque — atinge todos os passageiros dentro do anel do cursor |
| Pausar | `Esc` ou `P` (ou botão ❚❚ no HUD) |
| Escolher carta | Clique numa das 3 cartas ao subir de nível na estação |
| Comprar habilidade | Menu → **Habilidades** |
| Prestigiar | Menu → **Nova Linha** (a partir da estação 50) |

Na primeira vez, um **tutorial guiado** de 5 passos acompanha suas ações
(dá para pular e rever em Configurações → Ajuda).

## 👥 Passageiros

Cada passageiro tem animação própria (idle, andando e machucado) em
`assets/sprites/passengers/`. Abaixo, a folha de idle de cada um:

**⭐ Tier 1 — Comum**

| <img src="assets/sprites/passengers/comum_idle.png" width="170" alt="Comum"><br>**Comum** | <img src="assets/sprites/passengers/comum_solteiro_idle.png" width="170" alt="Comum Solteiro"><br>**Comum Solteiro** | <img src="assets/sprites/passengers/comum_veloz_idle.png" width="170" alt="Comum Veloz"><br>**Comum Veloz** | <img src="assets/sprites/passengers/estudante_idle.png" width="170" alt="Estudante"><br>**Estudante** | <img src="assets/sprites/passengers/peregrino_idle.png" width="170" alt="Peregrino"><br>**Peregrino** |
| :---: | :---: | :---: | :---: | :---: |

**⭐⭐ Tier 2 — Regular**

| <img src="assets/sprites/passengers/comum_pacifico_idle.png" width="170" alt="Comum Pacífico"><br>**Comum Pacífico** | <img src="assets/sprites/passengers/digital_nomad_idle.png" width="170" alt="Digital Nomad"><br>**Digital Nomad** | <img src="assets/sprites/passengers/negociador_idle.png" width="170" alt="Negociador"><br>**Negociador** | <img src="assets/sprites/passengers/trabalhador_idle.png" width="170" alt="Trabalhador"><br>**Trabalhador** | <img src="assets/sprites/passengers/viajante_idle.png" width="170" alt="Viajante"><br>**Viajante** |
| :---: | :---: | :---: | :---: | :---: |

**⭐⭐⭐ Tier 3 — Premium**

| <img src="assets/sprites/passengers/atleta_idle.png" width="170" alt="Atleta"><br>**Atleta** | <img src="assets/sprites/passengers/empreendedor_idle.png" width="170" alt="Empreendedor"><br>**Empreendedor** | <img src="assets/sprites/passengers/empresario_idle.png" width="170" alt="Empresário"><br>**Empresário** | <img src="assets/sprites/passengers/forte_idle.png" width="170" alt="Forte"><br>**Forte** | <img src="assets/sprites/passengers/turista_idle.png" width="170" alt="Turista"><br>**Turista** |
| :---: | :---: | :---: | :---: | :---: |

**⭐⭐⭐⭐ Tier 4 — Elite**

| <img src="assets/sprites/passengers/artista_idle.png" width="170" alt="Artista"><br>**Artista** | <img src="assets/sprites/passengers/artista_plastico_idle.png" width="170" alt="Artista Plástico"><br>**Artista Plástico** | <img src="assets/sprites/passengers/celebridade_idle.png" width="170" alt="Celebridade"><br>**Celebridade** | <img src="assets/sprites/passengers/elite_idle.png" width="170" alt="Elite"><br>**Elite** | <img src="assets/sprites/passengers/gancho_principal_idle.png" width="170" alt="Gancho Principal"><br>**Gancho Principal** |
| :---: | :---: | :---: | :---: | :---: |

**👑 Tier 5 — Lendário**

| <img src="assets/sprites/passengers/high_roller_idle.png" width="170" alt="High Roller"><br>**High Roller** | <img src="assets/sprites/passengers/lenda_viva_idle.png" width="170" alt="Lenda Viva"><br>**Lenda Viva** | <img src="assets/sprites/passengers/lendario_idle.png" width="170" alt="Lendário"><br>**Lendário** | <img src="assets/sprites/passengers/mega_sorte_idle.png" width="170" alt="Mega Sorte"><br>**Mega Sorte** | <img src="assets/sprites/passengers/vip_ultimate_idle.png" width="170" alt="VIP Ultimate"><br>**VIP Ultimate** |
| :---: | :---: | :---: | :---: | :---: |

## 🚀 Rodando localmente

Requer [Godot 4.3 stable](https://godotengine.org/download/archive/4.3-stable/)
(Python 3 é opcional, para as ferramentas de balanceamento).

```bash
git clone https://github.com/Oda2/TicketRush.git
cd TicketRush
godot --path . --import
godot --path .
```

Ou abra `project.godot` no editor do Godot e aperte **F5**. Os arquivos de
áudio (`.ogg`) já estão no repositório — nenhum passo extra é necessário.

## 🧪 Testes

Suite smoke headless (save isolado, não toca no seu progresso):

```bash
godot --headless --path . --import
godot --headless --path . res://tests/SmokeTest.tscn
```

O CI roda import + startup + smoke a cada push/PR
([`.github/workflows/ci.yml`](.github/workflows/ci.yml)).

## ⚖️ Balanceamento

- Valores em `resources/balance.tres`, passageiros em
  `resources/passengers/*.tres`, habilidades em `resources/skills/*.tres` e
  cartas em `resources/passives/*.tres` — regeneráveis com
  `python3 tools/gen_resources.py`.
- `scripts/sim.py` simula a economia (renda, pacing de compras, boss,
  prestígio) para validar mudanças de balance antes de entrar no jogo.
- Decisões e números estão documentados em [`01-GDD/`](01-GDD/), começando
  pelo [resumo de design](01-GDD/Design-Summary.md) e pelo
  [balanceamento](01-GDD/Balance.md).

## 🏗️ Arquitetura

```text
.
├── 01-GDD/          # 📐 Design, balanceamento e sistemas
├── 02-Code/         # 📝 Documentação dos scripts
├── 05-Devlog/       # 🗒️ Diário de desenvolvimento
├── assets/
│   ├── audio/       # 🎵 Música e SFX (CC0)
│   ├── icons/       # 🎨 Ícones de habilidades/indicadores
│   └── sprites/     # 🚂 Trem, passageiros e fundos de cidade
├── resources/       # ⚖️ balance.tres + passageiros, cartas e habilidades
├── scenes/          # 🎬 Main, menu, estação, trem, árvore, painéis
├── scripts/         # 💻 Lógica GDScript + simulação em Python
├── tests/           # 🧪 Smoke test headless
├── tools/           # 🔧 Geradores de assets e resources
└── project.godot    # Godot 4.3
```

O save é JSON versionado com escrita atômica, backup automático e migração
entre versões — progresso antigo nunca é confiscado.

## 📦 Releases

- **Web**: push de tag (ex.: `0.1.0`) roda os testes, exporta e publica no
  [GitHub Pages](https://oda2.github.io/TicketRush/).
- **Android**: o mesmo workflow gera um `.aab` assinado
  (`com.oda2.ticketrush`) anexado à GitHub Release, para upload manual no
  Play Console — a tag **não** publica direto na loja. Detalhes e secrets
  necessários em [`.github/workflows/release.yml`](.github/workflows/release.yml).

## 📚 Documentação

- [Resumo de design](01-GDD/Design-Summary.md) · [Mecânicas](01-GDD/Mechanics.md)
- [Árvore de habilidades](01-GDD/Skill-Tree.md) · [Cartas passivas](01-GDD/Passive-Abilities.md)
- [Linha, tiers e bosses](01-GDD/Line-and-Tiers.md) · [Passageiros](01-GDD/Passenger-Types.md)
- [Balanceamento](01-GDD/Balance.md) · [Scripts](02-Code/Scripts.md) · [Devlog](05-Devlog/Devlog.md)

## 🙏 Créditos

Música e efeitos sonoros **CC0** (Kenney e OpenGameArt); sprites do trem,
passageiros e cidades do **CraftPix**. Fontes e licenças completas em
[`CREDITS.md`](CREDITS.md).

## 📄 Licença

[MIT](LICENSE) © 2026 TicketRush.
