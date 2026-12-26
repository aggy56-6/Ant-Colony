# Trailer: where it stands, for a new session on another computer

Written on 24 December 2026, when the work moved from the owner's laptop to the desktop. `TRAILER_HANDOFF.md` is the
original brief; where the two differ, this file is right.

**This describes the third edition.** The fourth is filmed and cut: its scenes, sounds and files are in `TRAILER_EDITION4.md`.
Setup and filming below still hold.

## Paste-in prompt

> Read docs/TRAILER_DESKTOP_HANDOFF.md on the `trailer` branch of the Ant-Colony repository. The third edition of the
> trailer is finished. Set this computer up as described there, tell me what is missing, and then wait for my feedback.

## State

- The third edition is finished: 29.76 s, 60 fps, -14.2 LUFS, peak -0.9 dB, in four versions. The owner
  asked for better transitions than dirt and dust and for stronger easing in the skill tree; both were done by editing. Then the tree move was filmed again as one arc with in-out easing.
- They were checked through still frames, a search for black frames and sound measurements. Nobody has reported listening
  to them: the mix has only been measured.
- Everything is on branch `trailer`; the filming code is in commit `ef05672`. No pull request, on purpose.
- Tests: `lune run tests/run trailer` gave 7 passed, 0 failed on the final code. The whole suite was not run again after
  the last camera changes. Before them it gave 667 passed, 1 failed: `sound.spec`, only because of Windows line endings.
  The type checker was not installed on the laptop, so the types of the trailer code are unchecked.

## Only on the laptop: copy before it is needed

In `Videos\AntColony_Trailer` (nothing of it is in Git):

| Folder | Size | What for |
| --- | --- | --- |
| `final` | 340 MB | the four videos and 14 thumbnails |
| `slow` | 840 MB | the takes in slow motion. **With these the film can be cut again without filming** |
| `captions` | 1 MB | the caption pictures; `captions.ps1` draws them again |
| `raw` | 650 MB | untrimmed recordings; optional |
| `edition1`, `edition2` | 2.1 GB | the earlier editions; optional |

`test`, `staged`, `work` and the `rough_*` files are leftovers. `slow` also holds old takes that the film no longer uses
(`march`, `research`, `queen`, `crumb_giant`, `crumb_reveal`). `final\Three_Openings.mp4` is an old extra.

Without `slow`, every take has to be filmed again: 18 wide and 18 tall ones, about 30 seconds each.

## Setting the computer up (Windows)

1. Clone the repository twice, or use a worktree, so that the game and the trailer stay apart:
   `git worktree add ..\Ant-Colony-Trailer trailer` inside the main checkout (branch `research/mini-war`).
2. Install rokit and run `rokit install` in the trailer folder (rojo, lune, stylua), and put ffmpeg on the PATH.
3. Install Roblox Studio, turn its MCP server on and connect it to Claude Code. `studio-mcp.ps1` starts the same server
   through `%LOCALAPPDATA%\Roblox\mcp.bat`.
4. For new sounds, connect ElevenLabs. About 4,400 credits were left on 24 December 2026.

## Filming

- Build a place with `rojo build -o .out/film_e.rbxl` and open that file in Studio. Use a new name for every build. Rojo
  does not need to be connected. `AntColony_Trailer.rbxl` in the repository is the same place, built from `ef05672`.
- Film, in PowerShell, from the trailer folder:
  `.\tools\trailer\film.ps1 -Out "$env:USERPROFILE\Videos\AntColony_Trailer" -Place film_e.rbxl -Scenes race,'tall:race'`
- Scenes: crumb, build, grow, collect, tree_colony, storm, tree_swarm, send, clash, flag, market, race, catch, dash, arena,
  trial, boss, empire. `tall:<name>` films for the vertical video.
- **The screen has to stay unlocked and the Studio window visible.** On a locked computer Studio draws nothing and the
  recorder times out. Do not render video while filming.
- The film runs at a quarter of real speed (`-Rate 0.25`), because the laptop only drew about 20 to 45 fps at the highest
  quality. A faster computer may manage 0.5; the script prints the frame rate in the film, which should stay above 60. The
  cut works from the length of each take, but look at the result before filming everything that way.
- The takes appear in `slow` when all scenes of the call are done. Look at a sheet of frames of each one.

## Cutting

`.\tools\trailer\cut.ps1 -Clips "$v\slow" -Captions "$v\captions" -Out "$v\final\<name>.mp4" -Show all`, where `$v` is the
video folder. About three minutes each; two at a time worked.

| File | Options |
| --- | --- |
| `AntColony_Trailer.mp4` | `-Show all` |
| `AntColony_Trailer_NoCaptions.mp4` | `-Show none` |
| `AntColony_Trailer_RobloxPage.mp4` | `-Show name` |
| `AntColony_Trailer_Vertical.mp4` | `-Show all -Tall` |

- `-Part collect,tree_colony,storm` renders only those clips, to look at a transition. `-Film <mp4>` keeps a finished picture
  and makes only the sound again (use the same `-Show` and `-Tall`).
- The crumb, dirt and dust that cover the ends of some takes are cut off (`$veiled`); the film zooms through those cuts
  instead (`$fly`). The skill tree move is one arc (up until half way,
  then down, `arc` in `Tree.luau`), filmed at an even pace with `-Rate 0.23` (the recorder stops after 30 s). `cut.ps1` knows the same arc and gives it its
  in-out easing: slow at both chambers, fastest half way (`$EASE`). The owner wants no slowing down in the middle and a zoom
  that never stands still. Change the arc in both files together, and film the four tree takes again.
- Lengths, order and captions are at the top of `cut.ps1`; the sound effects and their times are in `hits.ps1`.
- `$SMASH` is the moment the Mantis hits the ground, `$STRIKE` the lightning on the egg. They fit the present takes. After
  filming `boss` or `storm` again, compare them with the frames.
- The passing workers in `grow` (`PASSES` in `Acts.luau`) and their sounds (`hits.ps1`) hold the same times. Change both.

| Where | What |
| --- | --- |
| `src/client/World/Trailer/` | cameras (`Shots`), what happens in a scene (`Acts`), and the scenes themselves |
| `src/server/Services/TrailerService/` | puts the yard into the state a scene needs |
| `tools/trailer/sounds/` | the effects; 12 were made with ElevenLabs for this edition: smash, feet, flap, crack, bolt, dirt, cloth, slash, stomp, tree, power, fall |

## The film, in order

| From | Scene | What is seen |
| --- | --- | --- |
| 0.00 | crumb | a worker with a crumb |
| 1.60 | build | building by hand, then the colony fills up |
| 4.14 | grow | flight through the colony, workers pass left and right |
| 6.68 | collect | gameplay |
| 7.70 | tree_colony | out into the skill tree, across, into the next clip |
| 8.96 | storm | the storm queen hatches |
| 11.76 | tree_swarm | the second skill tree move |
| 12.96 | send | gameplay: leading the army |
| 13.76 | clash, flag (15.36) | the fight, the flag goes up |
| 16.16 | market | the Night Market, moth wings in time with the sound |
| 18.96 | race, catch (19.76), dash (20.56) | the Ant Games in quick cuts |
| 21.36 | arena, trial (22.16) | Last Ant Standing |
| 23.76 | boss | the Mantis; near silence, then the smash at 26.57 |
| 27.36 | empire | the whole yard and the name |

## What the owner asked for

- Film in the copy, never in the real game. `trailer` is never merged into the main game; game updates may be merged into
  `trailer`.
- Always the highest quality (Level21). If the computer is too slow, film slower; never lower the quality.
- Under 30 seconds. "Build an Ant Colony!" (the name of the game) on the end card. No raids, lessons or new events.
- Transitions matter most: the skill tree move where it is needed, plain cuts where it has to be quick.
- Scripted scenes mixed with real gameplay. Precise sound is important, and ElevenLabs may be used freely; say what was
  made with it.
- Ask before pushing, opening a pull request or publishing anything.

## Next

1. Get the owner's feedback on the third edition, above all on the sound and the transitions.
2. Upload nothing by yourself: which video and thumbnails go on the Roblox page is the owner's choice. The storm
   queen (`Thumbnail_9_StormQueen.jpg`) was suggested as the first thumbnail.
3. After a game update, check which scenes show something that has changed, and film only those again.
