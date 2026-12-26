# Trailer, fourth edition: plan and preparation

Written on December 26, 2026. The third edition (`TRAILER_DESKTOP_HANDOFF.md`) stays online until this one is ready.
**Film nothing until the owner says the new interface is merged into the game.** Setup and filming are as described there.

## Settled with the owner

- Look: the cut letters, dark earth and amber light of the loading screen and the new interface, for words and transitions.
- The Attack button and the view of the army from above are the main new things to show. No Amber Rain, raids or lessons.
- Drawn transitions of our own; plain cuts for the Ant Games and other very short clips.
- ElevenLabs may be used; list what was made with it. None was used for the rough cut.

## The film: 29.56 s, lengths in `cut.ps1`

| From | Scene | Seen | Way into it |
| --- | --- | --- | --- |
| 0.00 | crumb | drawn ant and sun, then the real ant | the sun opens (`light`) |
| 1.60 | build | building by hand, then the colony fills up | flight |
| 4.14 | grow | flight through the colony | flight |
| 6.68 | collect | gameplay | cut |
| 7.70 | tree_colony | skill tree | through the chamber |
| 8.96 | storm | the storm queen hatches | through the chamber |
| 11.76 | tree_swarm | skill tree | through the chamber |
| 12.96 | attack | **new take**: Attack is pressed, the army leaves | through the chamber |
| 13.76 | watch | **new take**: the army from above, a queen's spell lands | cut |
| 15.36 | clash, flag (16.16) | the fight, the flag | cut |
| 16.96 | market | the Night Market in the new bowl, ending above the hole of the Ant Games | the flag's cloth |
| 18.96 | race, dash (19.76) | Ant Games | down the hole (`tunnel`), then a cut |
| 20.56 | arena, trial (21.36) | Last Ant Standing | cuts |
| 22.16 | boss | the Mantis, smash at 24.57 | cut |
| 25.36 | prestige | **new take**: the colony turns to gold (`World/PrestigeFilm`) | the picture cracks (`shatter`) |
| 27.36 | empire | the yard, the name fills with light | a star (`star`) |

## What is ready

- `tools/trailer/draw.ps1` draws the words, opening, end card and transitions (`draw/draw.mjs`; letters and ant are
  `draw/kit.mjs`, copied from `tools/preview/drafts` of the interface drafts). They are kept in
  `Videos\AntColony_Trailer\edition4\drawn`. `captions.ps1` is only for the third edition.
- `cut.ps1 -Captions <that folder>` cuts the fourth edition; `-Keep` makes trying things out quicker. To cut the third
  edition again, use commit `2f84403`. A scene without its take is shown with an old clip and marked in the picture.

## To do once the game is merged

1. Merge the game into `trailer` (never the other way), run the trailer tests, and read the new changelogs.
2. Write the scenes `attack`, `watch` and `prestige`; aim the market's camera at the new bowl.
3. The skill tree move finds its chambers by colour and place: check `Tree.luau` and `$tree` if the tree looks different.
4. Build a fresh place and film all scenes, wide and tall. Set `$SMASH`, `$STRIKE` and `hits.ps1` by the new takes.
5. New sounds for the sun, the spell, the cracks and the star.
