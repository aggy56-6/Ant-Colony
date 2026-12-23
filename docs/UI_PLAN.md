# UI overhaul plan

The owner supplied screenshots of current viral games (shop, index, daily rewards, upgrades, loading screen, HUD) and asked us to "go all out on UI". The work list below is the source of truth: tick items as they land, so any session can resume from here.

## Look (take the style, never the art, names or text)
- Dark, slightly see-through panel bodies; a bright header strip per screen in its own colour, with a faint dot pattern and a diagonal sheen.
- Thick dark outlines, chunky rounded type in white, titles and key numbers filled with a moving gradient.
- Cards filled with their rarity colour, a light burst behind the picture, a rainbow edge on the best ones.
- Square, colourful HUD tiles with big icons; timed offers on the right with a halo.

## Motion (the owner: "everything moves")
- Idle: gradients drift, sheens sweep, halos turn, icons bob, badges pulse.
- Hover or gamepad focus: grow, tilt the icon, sweep a sheen. Press: sink, then spring back.
- Screens pop in, cards arrive one after another, money rolls up instead of jumping.
- One shared driver (`UI/Motion.luau`) runs all of it. It stops for `ReducedMotionEnabled`, and does no work for things that are not on screen.
- `ClipsDescendants` ignores rounded corners and rotated children, so sheens are gradients on a rounded overlay, and burst rays fade out instead of being clipped.

## Work list
- [x] Motion driver, theme and kit (buttons, cards, bars, window header, tabs)
- [x] HUD tiles, offers, rolling wallet
- [x] Offline earnings greeting: total worth, count-up, sell-all button; HUD line with earnings while away
- [x] Loading screen: ants marching across, in ReplicatedFirst
- [x] Console: LB/RB change tabs, B closes, focus ring, focus lands in the content, a way into the HUD
- [x] Phone: every screen checked at 812x375; HUD touch targets of at least 44 px, most inside windows about 35 px
- [x] Windows take only the middle of the screen, as in the owner's reference screenshots: about two thirds of the width, between the side columns, under the top buttons and above the hotbar. `View.windowWidth`, `windowHeight` and `windowZoom` (phones draw the inside at 80%) set this for every screen
- [x] Shop front page: animated banners for packs, passes with big art
- [x] Daily rewards, seven days, day 7 the big one (server, save field, screen)
- [x] Colony Index: silhouettes until discovered, progress bar and a small bonus per finished set (server, save field, screen)
- [x] Every screen re-rendered and looked at, on desktop and phone
- [x] Springs for every hover, press, window, tab, toast and bar; buttons lean to the pointer and 3D icons turn with it
- [x] Moving textures: honey drips, drifting glow and specks in every window, candy stripes on bars, sparkles on rare cards
- [x] Sparks on press, a shake on "no", sugar cubes flying into the wallet, the HUD swinging in
- [x] Robux store in five tabs, Robux prices on shop cards, running boosts on the HUD
- [x] Instinct Tree: three nests to drag and zoom through, lit by what is learned, with ants on the tunnels

`lune run tools/preview/ui/shots .out/film.json "^film" 1920x1080` exports a short film of the motion, one shot per frame; `^research_film` shows a nest opening and an instinct being learned.
