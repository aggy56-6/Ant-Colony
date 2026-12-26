# Trailer, fourth edition

Filmed and cut on December 26, 2026, on the game of PR 17 (`13e8a04`). PR 18 is merged into this branch up to `3920dc8`: nothing
in it is seen in the film but the 10 Amber for "Learn a skill" (5 in the takes). Its changes to the tunnel game were not in it
yet; once they are, film `dash` and `tall:dash` again. The third edition
(`TRAILER_DESKTOP_HANDOFF.md`) stays online until the owner uploads this one. Setup and filming are as described there.

## Settled with the owner

- Look: the cut letters, dark earth and amber light of the loading screen and the new interface, for words and transitions.
- The Attack button and the view of the army from above are the main new things to show. No Amber Rain, raids or lessons.
- Drawn transitions of our own; plain cuts for the Ant Games and other very short clips.
- ElevenLabs may be used; list what was made with it.

## The film: 29.96 s, lengths in `cut.ps1`

| From | Scene | Seen | Way into it |
| --- | --- | --- | --- |
| 0.00 | crumb | drawn ant and sun, then the real ant | the sun opens (`light`) |
| 1.60 | build | building by hand, then the colony fills up | flight |
| 4.14 | grow | flight through the colony | flight |
| 6.68 | collect | gameplay | cut |
| 7.70 | tree_colony | skill tree | through the chamber |
| 8.96 | storm | the storm queen hatches; the counter over the egg stops at her odds, 1 in 714 (`Odds.luau`) | through the chamber |
| 11.76 | tree_swarm | skill tree | through the chamber |
| 12.96 | attack | Attack is pressed at 13.24, the army leaves | through the chamber |
| 14.16 | watch | the army from above, a queen's Thunderhead lands at 14.33 | cut |
| 15.76 | clash, flag (16.56) | the fight, the flag | cut |
| 17.36 | market | the Night Market and its bowl, ending above the hole of the Ant Games | the flag's cloth |
| 19.36 | race, dash (20.16) | Ant Games | down the hole (`tunnel`), then a cut |
| 20.96 | arena, trial (21.76) | Last Ant Standing | cuts |
| 22.56 | boss | the Mantis, smash at 24.67 | cut |
| 25.76 | prestige | the colony turns to gold, the star bursts at 27.33 (`World/PrestigeFilm`) | the picture cracks (`shatter`) |
| 27.76 | empire | the yard, the name fills with light | a star (`star`) |

## Where things are

- On the laptop only, in `Videos\AntColony_Trailer\edition4`: `final` (the four videos), `slow` (the takes in slow motion:
  with them the film can be cut again without filming), `raw`, `drawn` (words and transitions), `sounds_new` (all versions
  of the new sounds). The takes of the third edition are untouched in `Videos\AntColony_Trailer\slow`.
- New sounds from ElevenLabs, in `tools/trailer/sounds`: sun, press, spell, shatter, gold, count, rare.
- `tools/trailer/draw.ps1` draws the words, opening, end card and transitions (`draw/draw.mjs`; letters and ant are
  `draw/kit.mjs`, copied from `tools/preview/drafts`). `captions.ps1` is only for the third edition.
- `cut.ps1 -Clips <slow> -Captions <drawn>` cuts it; `-Keep` makes trying things out quicker. To cut the third edition
  again, use commit `2f84403`.

## Filming again

- The view in Studio has to be about 16:9 and at least 1200 wide, or `film.ps1` refuses: maximise the window, turn on
  View > Full Screen, fold the ribbon with a double click on its tab, and leave only the Explorer open. That gave 1244 x 655.
- If PR 17 changes before it is merged: merge it into `trailer` (never the other way), look at which scenes show the change,
  and film only those again, wide and `tall:`. Trees with `-Rate 0.23`.
- `$SMASH`, `$STRIKE`, `$PRESS`, `$SPELL`, `$SETTLE` and `$BURST` in `cut.ps1` are moments in these takes; compare them after filming
  `boss`, `storm`, `attack`, `watch` or `prestige` again.
- The vertical film has no game buttons; the Attack button in it is cut out of the wide take of `attack` (`cut.ps1`), so film
  both, and check the place of the button when the interface moves.
- The counter shows the chance the server draws the queen by, without luck (`Court.chances`): when the odds in `Config/Queens`
  change, film `storm` and `tall:storm` again. `tall:` scenes are filmed with the camera on its side, so what is drawn on the
  screen has to be turned too.
