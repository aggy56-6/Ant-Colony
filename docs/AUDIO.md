# Sound files

The first eight were uploaded on 22 December 2026 and their ids are in `src/shared/Config/SoundIds.luau`.

**Eleven new files are waiting to be uploaded** (24 December 2026): `effects_more.ogg` and the ten `music_` files whose id is still 0. Until then the older sounds and tunes play in their place, so nothing is broken or silent. Roblox limits how many sounds an account may upload a month; an account without a verified ID may have to spread them over two months. `effects_more`, `music_amber` and the four games' tunes first.

The game's music, ambience and effects go in `assets/audio`. Roblox only plays audio that has been uploaded to it, so each needs uploading once. While an id is 0 the game uses a few of Roblox's own built-in clips, and there is no music.

1. Open [create.roblox.com](https://create.roblox.com) and go to **Creations > Development Items > Audio**. Use the same account or group that owns the game, so it is allowed to play them.
2. Upload each file from `assets/audio`.
3. Copy each asset id into `src/shared/Config/SoundIds.luau`, replacing the number beside the name of the file. `effects` and `effects_more` hold every effect in the game.
4. If a sound stays silent in the game, open it on the same page, go to **Permissions**, and add the game.

| File | Where it plays |
| --- | --- |
| `effects.ogg` | Every button, purchase, dig, bite, slam and fanfare |
| `music_day1.ogg`, `music_day2.ogg` | Take turns while nothing special is going on |
| `music_battle.ogg` | A lot of fighting near you |
| `music_night.ogg` | While the Night Market is open |
| `effects_more.ogg` | The Ant Games, the prize wheel, falling Amber, big raids, lessons, wild colonies getting stronger |
| `music_race.ogg`, `music_catch.ogg`, `music_dash.ogg`, `music_trial.ogg` | Ant Race, Leaf Catch, Tunnel Dash, Last Ant Standing |
| `music_amber.ogg` | Amber Shower |
| `music_digging.ogg`, `music_lucky.ogg`, `music_sugar.ogg` | Digging Day, Lucky Shop, Sugar Rush |
| `music_helpers.ogg` | Helping Hands and Great Bloom |
| `music_boss.ogg` | A boss in the yard |
| `ambience_meadow.ogg` | Birds and breeze, most of the time |
| `ambience_rain.ogg` | Rain and storm events |
| `ambience_night.ogg` | Crickets, at dusk and during the Night Market |

Players have separate Music and Sounds volumes in Settings.

## Licence

All of it was made with ElevenLabs on the owner's Starter plan. Going by search excerpts of its [music terms](https://elevenlabs.io/music-terms) (the full page has not been read), in October 2026 they allowed that plan to use music in an "Indie Game": under $500,000 earned in total, made by someone with under $1,000,000 a year from games. Past that, a bigger plan is needed within 60 days. Read the terms yourself before launch. The tunes are original; nothing was copied from another game.

## Changing a sound

Put the raw takes in a folder, named `click_1.mp3`, `click_2.mp3`, `music_day1.mp3` and so on, and run `python3 tools/audio/build.py <folder>`. It picks the cleanest take, evens out the volume, makes the music loop, and rewrites `src/shared/Config/SoundMap.luau`. Give it the takes of every effect of a file, since they share it, then upload that file again and update its id. For the newer effects: `python3 tools/audio/build.py <folder> effects_more`.

How loud each sound is, and what triggers it, is in `src/client/Controllers/SoundController.luau`.
