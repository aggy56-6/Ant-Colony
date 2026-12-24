# Trailer handoff, for an agent on the owner's Windows computer

**The trailer has been made. For the present state and how to go on, read `TRAILER_DESKTOP_HANDOFF.md`; this is the original brief.**

Make a cinematic 30 second trailer of this game. It has to be filmed in Roblox Studio with its real renderer, so it needs the owner's computer; the cloud can only render still previews. Start with the paste-in prompt, the rest is the brief.

## Paste this into the local agent

> Read docs/TRAILER_HANDOFF.md, docs/HANDOFF.md and docs/ARCHITECTURE.md in the Ant-Colony repository. Build the trailer director described there on a new branch `trailer`, film it in Studio with me, and cut a 30 second video. Work through the milestones in order and show me each one before going on.

## What to deliver

1. `AntColony_Trailer.mp4`: 1920x1080, 60 frames a second, 30.0 seconds or a little less, H.264, sound at about -14 LUFS.
2. The same without captions, and a vertical 1080x1920 cut for Shorts and TikTok (reframe each shot, don't just crop).
3. Three still frames that would work as thumbnails.
4. The director code on branch `trailer`, in its own pull request. It must never run in the live game.

Before the final export, check on Roblox's help pages what a game's video may be today: length, size, format, whether it costs Robux, and that it has to show real gameplay. The rules change.

## Rules

- Everything on screen is the real game: its models, menus, effects. Staging is fine, showing things players can't do is not.
- Style: see "Look and feel" in `HANDOFF.md`. Bright, lively, toy-like, a tiny world filmed as if it were huge.
- Nothing from Mini War. No other game's names, no Roblox logo, no player's name or avatar without their consent. Hide the chat, the player list, the top bar and Studio's own interface.
- Captions are single words in the game's own title style (`Ui.title`, tone "gold", thick dark edge), at most one at a time, inside the middle 80% of the picture.

## The film

One idea: from one crumb to an empire. Every shot is bigger than the one before. Cut on the beat of `assets/audio/music_battle.ogg` from FIGHT onwards; before that `music_day1.ogg`.

| Time | Caption | Picture | Camera |
| --- | --- | --- | --- |
| 0.0-2.5 | none | One worker lifts a crumb and walks towards us. Behind it the Picnic towers out of focus. Only meadow sound, then the first beat. | Ground level, 4 studs from the ant, wide lens (FOV 50 to 65), creeping back and up |
| 2.5-6.0 | BUILD | First person at an empty plot: the ghost of a building turns green, click, it lands with a thud. Two more. On the third the camera lifts off and the whole base digs itself up in fast motion. | Player's eyes with the real menus, then a rising arc |
| 6.0-10.0 | GROW | Through the finished base between working ants: windmills, smoke, a hauler, basket taps with goods flying out, then a sale with the Sugar counter rolling up. | Low glide at ant height, one unbroken move, banking round two buildings |
| 10.0-13.0 | RESEARCH, then UPGRADE | A flick across the Instinct Tree, a chamber lights up; cut to the Queen's Court and the reveal of a rare queen (Tempest, Solstice or Primordia look best). | Screen-filling menu shot, then a slow push in on the queen |
| 13.0-18.5 | FIGHT | The gate from behind the marching column. Smash cut: two colonies collide at Stump Fort, bombardiers hit a crowd, reinforcements burst out of the ground, the flag goes up. | Follow behind, whip pan, side tracking shot at 6 studs height, hold on the flag |
| 18.5-22.0 | PROSPER | Night falls in one second. The moth lands, lanterns light, the Bolas Spider webs a wasp out of the air and the Moon Roller raises its shield (`bolas_den`, `eclipse_hall`). | Descend with the moth, then a half circle |
| 22.0-27.0 | none | Storm. The Old Mantis rises over the Picnic, a slam scatters soldiers, a full army of beetles charges, the last blow. | From an ant's height straight up at the boss, shake on the slam, slow motion at 40% on the last blow |
| 27.0-30.0 | game name, then "Play now" | From the boss's fall straight up until all six colonies are visible under a sunrise. | Fast rise, soft stop. Last half second still, for the loop |

If a shot does not work, a longer FIGHT is better than a weak extra. The first two seconds decide whether anyone keeps watching: try three versions of shot one.

## How to stage it

Build a Studio-only director instead of filming by hand, so that every take can be repeated.

- Server half, `src/server/Services/TrailerService.luau`, in the style of `DevService.luau`: return at once unless `RunService:IsStudio()` and the attribute `Trailer` on Workspace is true. A chat command per scene (`/scene build`, `/scene war`) puts the yard into a known state. Everything needed exists already:
  - `/dev` lists the cheats: `/sugar 5m`, `/amber`, `/land`, `/learn`, `/rush` (instant digging), `/item <building id> <n>`, `/bots 3`, `/bots raid`, `/event mantis`, `/event wasps`, `/event termites`, `/event stop`.
  - `BuildingService` for a scripted base from a list of `{ id, x, z, rot }`; keep that list in one table so the base is the same in each take.
  - `ArmyService` and `UnitService` to send armies; wild colonies as the opponents. `UnitService.spawnNpc` places single creatures.
  - `EventService.begin("mantis")` for the boss, `World.set({ "nightMarket" }, ...)` or `ShopService` for the night.
- Client half, `src/client/World/Trailer.luau`: copy the approach of `World/Cutscene.luau`. It already has keyed spline cameras (`{ t, at, look, fov }`), a marching column, a hold on the game camera (`CameraController.hold(true)`, `Bridge.cinema:Fire(true)`) and captions. Give each scene its own keys, a fixed length, a fixed step of 1/60 so that a slow computer makes the take longer and not jerky, and a slate frame at the start for syncing.
- For the menu shots move a drawn cursor along keys and call the same functions the buttons call. Real menus, no mock-ups.
- Slow motion: record at 60 while the director runs its clock at 40%; the soldiers are posed by the client from the clock, so check `UnitRenderer` first. Otherwise slow the clip when cutting.
- Distances: plots are 620 studs from the centre, the Picnic is at the origin, Twig Camps at 415, Stump Forts at 155 (`Config/Territories`). Models face -Z.
- Make sure all sounds play: some ids may need the game's permission (`docs/AUDIO.md`).

## Filming

1. Studio > File > Studio Settings > Rendering: highest quality level, and Graphics Mode Direct3D11. Close other programs.
2. Play Solo with the window at 1920x1080 or larger, menus of Studio hidden (F11, and collapse the ribbon).
3. Record with OBS Studio (free): Game or Window Capture, 1920x1080, 60 frames, CQP 16 to 18, game sound on a separate track.
4. Film every scene three times. Keep the takes in a folder outside the repository.
5. Cut with DaVinci Resolve (free) or with ffmpeg from a script. Colour: a little more contrast and warmth in the day, blue in the night; no heavy filters.

## Milestones, each shown to the owner

1. All eight camera moves in grey, without captions, as one rough video.
2. Scenes staged with armies and menus.
3. First full cut with music and captions.
4. Final cut, vertical cut, stills.

## Done when

- Watched on a phone with the sound off, it is still clear what one does in this game.
- No Studio interface, no error text, no popping or missing models, no frame under 50 per second in the takes.
- The branch passes `tools/check.sh`, and with the attribute missing the game behaves exactly as before.

## Rights

Music and sounds were made with ElevenLabs on the owner's plan; `docs/AUDIO.md` has the licence note. Check that the plan also covers advertising use before posting the video outside Roblox.
