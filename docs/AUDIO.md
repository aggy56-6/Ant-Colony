# Sound files to upload

> **Not ready yet:** the files are still being generated, so `assets/audio` does not exist. Wait for them before following these steps.

The game's music, ambience and effects go in `assets/audio`. Roblox only plays audio that has been uploaded to it, so they need uploading once. Until then the game uses a few of Roblox's own built-in clips, and there is no music.

1. Open [create.roblox.com](https://create.roblox.com) and go to **Creations > Development Items > Audio**. Use the same account or group that owns the game, so it is allowed to play them.
2. Upload each file from `assets/audio`.
3. Copy each asset id into `src/shared/Config/SoundIds.luau`, replacing the 0 beside the name of the file. Start with `effects`: that one file holds every effect in the game.
4. If a sound stays silent in the game, open it on the same page, go to **Permissions**, and add the game.

| File | Where it plays |
| --- | --- |
| `effects.ogg` | Every button, purchase, dig, bite, slam and fanfare |
| `music_day1.ogg`, `music_day2.ogg` | Take turns while nothing special is going on |
| `music_battle.ogg` | A boss, or a lot of fighting near you |
| `music_night.ogg` | While the Night Market is open |
| `ambience_meadow.ogg` | Birds and breeze, most of the time |
| `ambience_rain.ogg` | Rain and storm events |
| `ambience_night.ogg` | Crickets, at dusk and during the Night Market |

Players have separate Music and Sounds volumes in Settings.

## Licence

All of it was made with ElevenLabs on the owner's Starter plan. Going by search excerpts of its [music terms](https://elevenlabs.io/music-terms) (the full page has not been read), in October 2026 they allowed that plan to use music in an "Indie Game": under $500,000 earned in total, made by someone with under $1,000,000 a year from games. Past that, a bigger plan is needed within 60 days. Read the terms yourself before launch. The tunes are original; nothing was copied from another game.

## Changing a sound

Put the raw takes in a folder, named `click_1.mp3`, `click_2.mp3`, `music_day1.mp3` and so on, and run `python3 tools/audio/build.py <folder>`. It picks the cleanest take, evens out the volume, makes the music loop, and rewrites `src/shared/Config/SoundMap.luau`. Give it the takes of every effect, since they share one file, then upload `effects.ogg` again and update its id.

How loud each sound is, and what triggers it, is in `src/client/Controllers/SoundController.luau`.
