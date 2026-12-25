# Asset Credits

All audio below is **CC0 (Creative Commons Zero)** — free for personal and
commercial use, credit not required, recorded here as good practice.

## Music

- `assets/audio/music_menu.ogg` — "Town Theme RPG", by **cynicmusic**
  (pixelsphere.org), via OpenGameArt:
  https://opengameart.org/content/town-theme-rpg — CC0.
  Converted from MP3 to OGG.
- `assets/audio/music_station.ogg` — "Shopping Time!", by
  **SkyleTheFrench**, via OpenGameArt:
  https://opengameart.org/content/shopping-time — CC0
  (file `shopping_time_loop.ogg`, loopable).

## Sound Effects (Kenney)

Official packs from https://kenney.nl — CC0 license
(https://creativecommons.org/publicdomain/zero/1.0/), credit to
Kenney / www.kenney.nl appreciated, not required:

- `assets/audio/sfx_click.ogg` — Interface Sounds (`click_002.ogg`)
- `assets/audio/sfx_board.ogg` — Interface Sounds (`confirmation_002.ogg`)
- `assets/audio/sfx_coin.ogg` — Interface Sounds (`pluck_001.ogg`)
- `assets/audio/sfx_unlock.ogg` — Interface Sounds (`open_002.ogg`)
- `assets/audio/sfx_levelup.ogg` — Music Jingles
  (`jingles_PIZZI07.ogg`, pizzicato)
- `assets/audio/sfx_boss.ogg` — Music Jingles (`jingles_HIT07.ogg`)

The train whistle (`WhistlePlayer`) is still synthesized in the game itself.

## Train Sprites (CraftPix)

**Free Metro Station and Trains Pixel Art Asset Pack**, from
CraftPix.net (https://craftpix.net/freebies/), under the CraftPix free
file license (https://craftpix.net/file-licenses/). Assets
extracted to `assets/sprites/`:

- `assets/sprites/train_carriage.png` — `3 Objects/1 Trains & Modules/2.png`
- `assets/sprites/train_locomotive.png` — `3 Objects/1 Trains & Modules/1.png`
- `assets/sprites/train_door_double.png` — `4 AnimatedObjects/Door1.png`
  (6 frames of 32×42)
- `assets/sprites/train_door_single.png` — `4 AnimatedObjects/Door2.png`
  (6 frames of 32×42)

## City Backgrounds (CraftPix)

**Free Futuristic City Pixel Art Backgrounds** pack, from CraftPix.net
(https://craftpix.net/freebies/), under the CraftPix free file license
(https://craftpix.net/file-licenses/). Four 16:9 scenes
(2304×1296) were copied to `assets/sprites/backgrounds/`:

- `assets/sprites/backgrounds/city_1.png` — `city 1/11.png`
- `assets/sprites/backgrounds/city_2.png` — `city 2/10.png`
- `assets/sprites/backgrounds/city_3.png` — `city 3/9.png`
- `assets/sprites/backgrounds/city_4.png` — `city 4/10.png`

They are used as station backgrounds (one city every 5 stations,
cycling) and as the main menu backdrop.

## Passenger Sprites (CraftPix)

Chibi characters from CraftPix.net free packs
(https://craftpix.net/freebies/), under the CraftPix free file license
(https://craftpix.net/file-licenses/). The sheets in
`assets/sprites/passengers/` (`<id>_idle.png` with 18 frames, `<id>_walk.png`
with 24 frames and `<id>_hurt.png` with 12 frames, all 100×100) were generated
by `tools/build_passenger_sprites.gd` from the `Idle`,
`Walking` and `Hurt` sequences (900×900 PNGs) of these packs, extracted only locally
into `temp/` (ignored by Git):

- **Free Golems Chibi 2D Game Sprites** (`Golem_1..3`)
- **Free Reaper Man Chibi 2D Game Sprites** (`Reaper_Man_1..3`)
- **Free Fallen Angel Chibi 2D Game Sprites** (`Fallen_Angels_1..3`)
- **Free Chibi Skeleton Crusader Character Sprites** (`Skeleton_Crusader_1..3`)
- **Free Chibi Valkyrie Character Sprites** (`Valkyrie_1..3`)
- **Free Minotaur Chibi Character Sprites** (`Minotaur_1..3`)
- **Free Forest Ranger Chibi Character Sprites** (`Forest_Ranger_1..3`)
- **Free Chibi Dark Oracle Character Sprites** (`Dark_Oracle_1..3`)
- **Free Bloody Alchemist Chibi Character Sprites** (`Bloody_Alchemist_1..3`)

The 25 passengers use distinct characters (9 packs × 3 palette
variations = 27 characters; 2 variations are kept in reserve). The old
*Tiny RPG Character Asset Pack 01 - Free Soldier & Orc* pack is no longer used
(marked as `NOT USE` in `temp/`): its sprites were too small and had no
usable walking/hurt animations.
