# Créditos de assets

Todos os áudios abaixo são **CC0 (Creative Commons Zero)** — uso pessoal e
comercial liberado, crédito não obrigatório, registrado aqui por boa prática.

## Música

- `assets/audio/music_menu.ogg` — "Town Theme RPG", de **cynicmusic**
  (pixelsphere.org), via OpenGameArt:
  https://opengameart.org/content/town-theme-rpg — CC0.
  Convertido de MP3 para OGG.
- `assets/audio/music_station.ogg` — "Shopping Time!", de
  **SkyleTheFrench**, via OpenGameArt:
  https://opengameart.org/content/shopping-time — CC0
  (arquivo `shopping_time_loop.ogg`, loopável).

## Efeitos sonoros (Kenney)

Pacotes oficiais de https://kenney.nl — licença CC0
(https://creativecommons.org/publicdomain/zero/1.0/), crédito a
Kenney / www.kenney.nl apreciado, não obrigatório:

- `assets/audio/sfx_click.ogg` — Interface Sounds (`click_002.ogg`)
- `assets/audio/sfx_board.ogg` — Interface Sounds (`confirmation_002.ogg`)
- `assets/audio/sfx_coin.ogg` — Interface Sounds (`pluck_001.ogg`)
- `assets/audio/sfx_unlock.ogg` — Interface Sounds (`open_002.ogg`)
- `assets/audio/sfx_levelup.ogg` — Music Jingles
  (`jingles_PIZZI07.ogg`, pizzicato)
- `assets/audio/sfx_boss.ogg` — Music Jingles (`jingles_HIT07.ogg`)

O apito do trem (`WhistlePlayer`) continua sintetizado no próprio jogo.

## Sprites do trem (CraftPix)

Pacote **Free Metro Station and Trains Pixel Art Asset Pack**, de
CraftPix.net (https://craftpix.net/freebies/), sob a licença de arquivos
gratuitos do CraftPix (https://craftpix.net/file-licenses/). Assets
extraídos para `assets/sprites/`:

- `assets/sprites/train_carriage.png` — `3 Objects/1 Trains & Modules/2.png`
- `assets/sprites/train_locomotive.png` — `3 Objects/1 Trains & Modules/1.png`
- `assets/sprites/train_door_double.png` — `4 AnimatedObjects/Door1.png`
  (6 quadros de 32×42)
- `assets/sprites/train_door_single.png` — `4 AnimatedObjects/Door2.png`
  (6 quadros de 32×42)

## Fundos de cidade (CraftPix)

Pacote **Free Futuristic City Pixel Art Backgrounds**, de CraftPix.net
(https://craftpix.net/freebies/), sob a licença de arquivos gratuitos do
CraftPix (https://craftpix.net/file-licenses/). Quatro cenários 16:9
(2304×1296) foram copiados para `assets/sprites/backgrounds/`:

- `assets/sprites/backgrounds/city_1.png` — `city 1/11.png`
- `assets/sprites/backgrounds/city_2.png` — `city 2/10.png`
- `assets/sprites/backgrounds/city_3.png` — `city 3/9.png`
- `assets/sprites/backgrounds/city_4.png` — `city 4/10.png`

Eles são usados como fundo das estações (uma cidade a cada 5 estações,
em ciclo) e como pano de fundo do menu principal.

## Sprites dos passageiros (CraftPix)

Personagens chibi dos pacotes gratuitos da CraftPix.net
(https://craftpix.net/freebies/), sob a licença de arquivos gratuitos do
CraftPix (https://craftpix.net/file-licenses/). As folhas em
`assets/sprites/passengers/` (`<id>_idle.png` com 18 quadros, `<id>_walk.png`
com 24 quadros e `<id>_hurt.png` com 12 quadros, todos 100×100) foram geradas
por `tools/build_passenger_sprites.gd` a partir das sequências `Idle`,
`Walking` e `Hurt` (PNG 900×900) destes pacotes, extraídos apenas localmente
em `temp/` (ignorado pelo Git):

- **Free Golems Chibi 2D Game Sprites** (`Golem_1..3`)
- **Free Reaper Man Chibi 2D Game Sprites** (`Reaper_Man_1..3`)
- **Free Fallen Angel Chibi 2D Game Sprites** (`Fallen_Angels_1..3`)
- **Free Chibi Skeleton Crusader Character Sprites** (`Skeleton_Crusader_1..3`)
- **Free Chibi Valkyrie Character Sprites** (`Valkyrie_1..3`)
- **Free Minotaur Chibi Character Sprites** (`Minotaur_1..3`)
- **Free Forest Ranger Chibi Character Sprites** (`Forest_Ranger_1..3`)
- **Free Chibi Dark Oracle Character Sprites** (`Dark_Oracle_1..3`)
- **Free Bloody Alchemist Chibi Character Sprites** (`Bloody_Alchemist_1..3`)

Os 25 passageiros usam personagens distintos (9 pacotes × 3 variações de
paleta = 27 personagens; 2 variações ficam reservadas). O pacote antigo
*Tiny RPG Character Asset Pack 01 - Free Soldier & Orc* não é mais usado
(marcado como `NOT USE` em `temp/`): seus sprites eram pequenos demais e não
tinham animações de caminhada/dano utilizáveis.
