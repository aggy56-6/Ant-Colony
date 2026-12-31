# The interface

Made of what the loading screen is made of: dark earth, amber light, slabs cut a little crooked. The owner's rules: blocky, not ovals; simple and blunt; not crowded on phones; nothing that looks made by AI; nothing copied from other games.

## Three kinds of window
A screen names its `style`, `UI/Window` draws the rest.
- `tunnel` (the default) runs the colony. The content stands in a tunnel full of light, the tabs lie in the ground below it.
- `shop` sells. Sky and a line of earth on top, tabs are rooms down a shaft on the left, things stand in dens lit from above (`Art.den`).
- `matchbox` is for what is collected or won. No frame, tabs are index cards, the things are printed labels in two inks (`Art.label`, `Art.print`).

On phones a window fills the screen and the main screen hides behind it.

On a phone held upright (`View.upright`) every window has the same shape: its header below Roblox's buttons, the content over the whole width, the tabs in a row at the foot, under the thumb (index cards stay on top of their box). What stands side by side elsewhere stands one under the other there, cards go two to a row, dialogs are 600 wide. A new screen needs both: `if View.upright then ... else <the usual>`, and a look at `360x800t` and `375x667t`.

## Rules
- Flat colours from `UI/Theme` only. No gradients, gloss, glow, wallpaper, rounded corners. `Ui.round` is for light alone.
- One cream button on a card or screen: what to do. Everything else is dark; Robux dark red; what leaves or destroys rust. See `Theme.buttons`.
- Every dialog can be left: an X in its corner, a tap beside it, Escape or B (`Popups.dialog`; `back` = what leaving does, `firm` = only for results that must be read). Where yes gives something up (`tone = "berry"`), No is the bright button. A button that spends says on what and how much.
- One typeface, Denk One. Cream on dark, ink on cream. Outlined letters only over the 3D world.
- Buildings and queens are shown as they are. Flat pictures (`UI/Marks`) are for menus and currencies.
- The middle of the main screen stays free: 20% to 80% of the height.
- Nothing big and plainly dark: behind things there is light in rings, layers of earth or printed rays (`Art.paper`).
- The Shop: one large "Best you can buy" (or "Save up for this") on top, then a shelf for each rarity, best in stock first, what is not here today after it and "Not learned yet" last. The row of rarities above the list stays in place and jumps to a shelf.
- The player's luck stands where it counts: `Cards.luck` in the shop (well included) and at the court.
- Rarity shows wherever a building, soldier or queen shows: its colour (`Cards.tint`, printed `Theme.prints`) and, where it fits, its word (`Cards.word`).
- What sort of building it is shows wherever sorts are mixed: `Kinds.tag` under the rarity, or its word across from it on small labels (`Loot.tile`). A tab or shelf that says so already is enough. The floor of a den has the one number that counts for its sort (`Cards.floor`), the building on top of the Shop all of them.
- Rewards have an order: what somebody comes back for is large (days 2, 4 and 7), the rest is quiet.
- No boxes in boxes. A name needs no plate and a number no pill.

## The main screen
- It stands in the way of the game, so it is small, at the edges and without boxes: a mark on a small plate with a dark edge (`bare` in `HudParts.button`, `HudParts.note`) and outlined words straight on the yard. Slabs are for what one presses all the time: Buy / My Mound / Sell and Attack, only as wide as their words. Only a computer has cards, for the goods, the counts, the leaderboard and the hotbar.
- What one sees is slim, what one can press is not: 44 real pixels on a phone (`View.touch`, `HudParts.slim`).
- On its side: Buy / My Mound / Sell in Roblox's row right after its buttons, the wallet at the other end. Under it one line with the goal, as long as its words, and the reason or what comes next in small letters. Left edge: one column of menus that ends over the thumbstick; four fit, so Quests moves behind More when Prestige comes, and the leaderboard is always there. Up to two notes on what runs out beside it. Right edge: goods, More Land, Auto Sell, Auto Collect, one gift. Bottom: tools, buildings and Attack between the thumbs, Run beside the jump button.
- Upright: the wallet beside Roblox's buttons, the three places in a row of their own, the same columns at the sides. The hotbar and Run stand over the thumbs, Attack between them.
- A computer has the same with more room: the wallet on the left, the counts at the bottom left.
- `tests/integration/ui.spec` holds phones to it: no button over the middle, the thumbstick, the jump button or Roblox's buttons.
- Nothing of ours lies where Roblox has its own buttons: `View.bar` is their width. Roblox says 0 at the very start, so a usual width stands in, and the interface is built anew once the real one is known.
- A building on the hotbar shows its key, model, rarity, count, name and kind (`Kinds.tag`).
- What the interface before the redesign told a player, the new one tells too: compare with commit `a915e9f` before dropping anything.
- `HudParts.measure()` says how far all this reaches (`ceiling`, `goal`, `ground`) and `View.dock` where a card over the hotbar ends; lessons and notices keep clear of that.
- In a window the lesson is a slim strip with the way out beside it, off the title, the first row and the thing to press. Its blocks have a light outline within a dark one.

## Exceptions the owner asked for
- The skill tree keeps its own worlds, bright colours and moving backgrounds.
- Places on the map of the yard are circles.

## Pieces
- Corners are cut by the outline: `Ui.stroke` joins with a bevel, so an outline `n` thick cuts `n` pixels off. `Ui.slab` is a flat piece with an outline of its own colour.
- `UI/Letters`: the titles of windows, blocks like the name of the game while it loads. Letters, apostrophe and nothing else; other titles fall back to the typeface.
- `UI/Earth`: light in rings, ragged edges, roots, ants.
- Roblox does not clip what is turned (`Rotation`). Earth, letters and most marks are turned: never in a scrolling list (`Marks.straight`).

## Motion
Buttons grow a little under the pointer and sink when pressed, cards arrive one after another, money rolls up. The main screen is alive: what can be claimed rattles, ants walk over the card with the counts, and marks move under the pointer. `UI/Motion` runs all of it, stops for `ReducedMotionEnabled` and rests while something is out of sight.

`lune run tools/preview/ui/shots .out/film.json "^film" 1920x1080` exports a short film of the motion, one shot per frame.
