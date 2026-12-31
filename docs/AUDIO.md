# Sound files

The first eight were uploaded on 22 December 2026 and their ids are in `src/shared/Config/SoundIds.luau`.

The eleven newer ones (`effects_more` and ten `music_` files) followed on 24 December 2026.

`effects_new.ogg` followed on 25 December 2026, and `effects_tunnel.ogg` on 26 December, so every file up to then is uploaded. **`effects_land.ogg` (31 December 2026) still has to be**: until then an older sound plays instead.

The game's music, ambience and effects go in `assets/audio`. Roblox only plays audio that has been uploaded to it, so each needs uploading once. While an id is 0, or Roblox does not load the file, another sound plays instead: an effect from a file that works, one of Roblox's own clips, or the day's music.

## When something is silent, or the output says "[Sound] Roblox did not load ..."

About 20 seconds after joining, the game writes one line in the Output (in the live game: F9 > Client log) that names every file Roblox refused, with its id. On 24 December 2026 the Ant Games, the prize wheel and the Amber event were silent though the ids were in the game. All of those sounds are in `effects_more`, so that file most likely does not load. For each file in that line:

1. Open [create.roblox.com](https://create.roblox.com) with the account that uploaded the files. Go to **Creations > Development Items > Audio** and open the file. The number in its address must be the id in `src/shared/Config/SoundIds.luau`; if it isn't, put the right one there.
2. Look for a moderation note. Still in review: wait. Rejected: appeal, or upload the same file from `assets/audio` again and use the new id.
3. Open **Permissions**. Under **Experiences** add the game (its universe id is in the game's own page address on the dashboard) and save. A file belongs to one account: if the game belongs to a group, upload the file as that group, or give the group's game permission here.
4. Stop and start the play test, and wait 20 seconds. If the line is gone, or no longer names the file, it works.

`effects_more` and all `music_` files need the same check, since they were uploaded together.

1. Open [create.roblox.com](https://create.roblox.com) and go to **Creations > Development Items > Audio**. Use the same account or group that owns the game, so it is allowed to play them.
2. Upload each file from `assets/audio`.
3. Copy each asset id into `src/shared/Config/SoundIds.luau`, replacing the number beside the name of the file. The files that begin with `effects` hold every effect in the game.
4. If a sound stays silent in the game, open it on the same page, go to **Permissions**, and add the game.

| File | Where it plays |
| --- | --- |
| `effects.ogg` | Every button, purchase, dig, bite, slam and fanfare |
| `music_day1.ogg`, `music_day2.ogg` | Take turns while nothing special is going on |
| `music_battle.ogg` | A lot of fighting near you |
| `music_night.ogg` | While the Night Market is open |
| `effects_more.ogg` | The Ant Games, the prize wheel, falling Amber, big raids, lessons, wild colonies getting stronger |
| `effects_new.ogg` | The Amber Rain, footsteps, stars and the end of a game, the wheel's push and stop, big news, spells, prestige and its film, queen eggs |
| `effects_tunnel.ogg` | Tunnel Dash: the digging, and the mole close behind |
| `effects_land.ogg` | Land given back, the free Granary and a Granary put down, Amber from a boss |
| `music_race.ogg`, `music_catch.ogg`, `music_dash.ogg`, `music_trial.ogg` | Ant Race, Leaf Catch, Tunnel Dash, Last Ant Standing |
| `music_amber.ogg` | Amber Rain |
| `music_digging.ogg`, `music_lucky.ogg`, `music_sugar.ogg` | Digging Day, Lucky Shop, Sugar Rush |
| `music_helpers.ogg` | Helping Hands and Great Bloom |
| `music_boss.ogg` | A boss in the yard |
| `ambience_meadow.ogg` | Birds and breeze, most of the time |
| `ambience_rain.ogg` | Rain and storm events, and the Amber Rain |
| `ambience_night.ogg` | Crickets, at dusk and during the Night Market |

Players have separate Music and Sounds volumes in Settings.

## Licence

All of it was made with ElevenLabs on the owner's Starter plan. Going by search excerpts of its [music terms](https://elevenlabs.io/music-terms) (the full page has not been read), in October 2026 they allowed that plan to use music in an "Indie Game": under $500,000 earned in total, made by someone with under $1,000,000 a year from games. Past that, a bigger plan is needed within 60 days. Read the terms yourself before launch. The tunes are original; nothing was copied from another game.

## Changing a sound

Put the raw takes in a folder, named `click_1.mp3`, `click_2.mp3`, `music_day1.mp3` and so on, and run `python3 tools/audio/build.py <folder>`. It picks the cleanest take, evens out the volume, makes the music loop, and rewrites `src/shared/Config/SoundMap.luau`. Give it the takes of every effect of a file, since they share it, then upload that file again and update its id. For the newer effects: `python3 tools/audio/build.py <folder> effects_more`, or `effects_new`. A new effect in a file means making that whole file again and uploading it, so a few new ones are better put in a file of their own: any name that begins with `effects`, a line in `SoundIds`, and the name in `SHEETS` and `maps` in the SoundController. Every effect of a newer file needs a `stand` there: the older one that plays while the file is missing.

How loud each sound is, and what triggers it, is in `src/client/Controllers/SoundController.luau`.
