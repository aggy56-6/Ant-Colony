# Architecture

Working title: **Ant Colony**. A persistent six-player yard: dig a mound, forage, sell at the Market Log, hatch soldiers, and hold territories around the Picnic. Mechanics follow Mini War (see `docs/research/`); names, art, map, UI and code are original.

## Rules of the codebase

- `--!strict` everywhere. Data is in `src/shared/Config`; code never hard-codes a balance number.
- **The server decides, the client draws.** Clients send intents (`Net/Remotes.luau`); the server validates ownership, price, state and rate. Collecting and selling work from anywhere on purpose.
- **No Instances for simulation.** Units, buildings and workers are plain data on the server. Clients build the visuals from `src/shared/Models`.
- **One modifier stack.** Research, queens, territories, passes and events only change stats through `colony:setSource(key, modifiers)` and are read through `colony:stat(name, tag)`.
- **Time is timestamps.** Production, digs, research and crafting are computed from `Clock.now()`, so offline progress is the same code path.
- Saved and replicated maps use **string keys** (`"1"`, user ids as strings) and arrays are dense. Mixed or sparse tables break Roblox remotes.
- Services talk down by `require` and up or sideways through `Bus`. The order is in `Main.server.luau`.
- Comments explain why, not what. No dead code, no placeholder functions.

## Layout

| Path | What |
| --- | --- |
| `src/shared/Types.luau` | Every shared type: config rows, saved profile, replicated world state |
| `src/shared/Config/` | Catalogue and balance. `Game.luau` holds constants and modifier bases |
| `src/shared/Logic/` | Pure functions used by both sides (`Modifiers`, `Grid`, `Pick`) |
| `src/shared/Net/` | `Remotes` (the full network surface), `Guard` validators, `Patch` replication, `UnitCodec` packets |
| `src/shared/Models/` | 3D built in code from `Kit` primitives |
| `src/server/Data/` | `ProfileStore` (session-locked saves), `Template` (defaults, migrations) |
| `src/server/Services/` | One module per system, `Init()` then `Start()` |
| `src/server/Sim/` | Pure combat simulation, no Roblox services |
| `src/server/World.luau`, `Bus.luau` | Public state; server events |
| `src/client/State.luau` | Read-only mirror with `observe("me.sugar", fn)` |
| `src/client/Controllers/`, `UI/` | Input, rendering, screens |
| `tests/` | `lune run tests/run [filter]`; `harness/` is a headless Roblox on virtual time |
| `tools/` | `setup.sh`, `check.sh`, type checker, fit scanner, 3D and UI previews |

## State flow

`ColonyService` loads a profile, assigns a plot slot and exposes a `Colony`. Writes go through `colony:set({"sugar"}, n)` or mutate-then-`touch`. Every 0.1 s, changes are batched into patches: private state to its owner, `World` state to everyone. On `Ready` the client gets a full snapshot first. `derived` (caps, counts) is sent but never saved.

## World frame

Everything stands on y = 0; the flat ground around that height collides, so avatars stand on what they see. Sector 1 points to -Z; plots sit 620 studs out facing the centre, 64x64 tiles of 3 studs. `Territories.plotCFrame(slot) * Grid.localCFrame(def, x, z, rot)` is a building's ground CFrame. Models face -Z with their pivot at the ground centre.

The yard is built by code, but a place can keep a saved copy in Workspace > World (`Map.save()`, see `docs/STUDIO_SETUP.md`), which then wins. After any change to the yard raise `VERSION` in `Models/World/init.luau`; `map.spec` fails until you do, and Studio warns owners of an old copy.

Classic studs: `studs = "top" | "all" | "inlet"` in a Kit `Look` on parts, none in the interface. Use them on built or toy-like things seen from near; keep creatures, plants, wood grain, cloth and most of the lawn smooth.

The yard may hold 10,000 parts (a test counts them). Parts that only decorate go in a model's `Fine` folder (`Props.fine`), which `DetailController` hides in low-detail mode.

**A player's mound grows with the colony.** The mound behind every plot is part of the yard and never changes; `World/ColonyMounds` adds a piece of `Models/ColonyMound` for each stage of `Config/MoundGrowth` (0, 5, 10, 20, 35 finished buildings), like `World/WildMounds` does with thorns for wild colonies.
- Every client works it out from `world.plots`, so there is no remote and nothing is saved. Moving changes nothing, and after a loss the size stays for `KEEP` seconds, because things from the Stash are often put back at once. A prestige shrinks it immediately.
- The owner gets one toast, a sound and some dust for each stage per visit; never in the tutorial, and only once no window, film or game is in front. Reduced motion leaves only the toast and the sound.
- The pieces stand on the mound's own storeys, so they take no ground, and don't collide or answer rays. Preview: scene `colony_mound`, or `colony_mound yard <stage> <color>`.

## Fitting pieces together
Two surfaces that face the same way flicker when they are too close: the further away, the bigger the gap they need (about 0.13 studs from the War Table's furthest zoom, 0.03 from its usual height).
- Everything flat on the ground takes its height from `Models/World/Layers`; a new carpet or floor gets a name there. Pieces on one layer lie side by side, never across each other.
- Soil under a building is `Soil.pad`; what stands on it starts above `Soil.PAD`. Props reach `Props.ROOT` below their origin, because the grass is drawn a little under y = 0.
- `lune run tools/fit [filter]` builds the yard, packed plots, every building, creature, flag and icon, and lists flicker, floating pieces and pieces over the edge of their tiles, with the line that made each. `--all` adds overlaps of one look and hidden parts. The `fit_*` specs keep all of it clean; an exception there needs a reason.

## Daily rewards and the Index

`Config/Daily` and `Config/Index` hold the rules and are read by both sides; `DailyService` and `IndexService` apply them. The calendar runs on UTC days, waits when a day is missed, and repeats. Days with a `star` (2 and 4) give a building found nowhere else, with a picture of its own from day 1: the Peacock Stage and the Rainbow Falls. Each is a set of three (the building's `limit`, placed and stashed); whoever has the set gets the day's `full` Amber instead, decided by the server at the claim (`Daily.instead`). They sell for nothing, so giving one up to get another earns nothing. `Daily.nextStar` is what the calendar, the welcome window and the window after a claim tease. `UI/Loot` lays out what a pack or a day holds, for the cards and for the window that shows it once it is yours. `Bus.itemGained` marks a building as discovered; each full page of the Index gives a permanent income bonus. What only prestige gives has a page of its own, so the rarity pages can be filled without it; ask `Index.pageOf(def)`, not the rarity.

## Play gifts

`Config/PlayGifts` is a row of eight gifts for the minutes played today (3 to 120), made for visits of half an hour. `PlayGiftService` counts every `TICK` seconds once the tutorial is over and the client is ready, in `data.playGifts`: the day, the seconds, and what each opened gift held. A new UTC day starts the row again; what was earned but not opened is handed over first, also when the player comes back a day later. The row survives a prestige. What is inside follows the player (`PlayGifts.haul`, read by both sides): Sugar by their income, a forager by `shop.tier`, never better than Legendary and only what they can build, and for somebody without a queen a silver egg after an hour. Which forager it is depends on the day alone, so the picture keeps its word. On the main screen one button of the Gifts column counts down and opens the row (`Screens/gifts`); when a gift is ready a bright "Claim!" opens it on the spot. `UI/GiftClock` runs the countdown between the server's steps.

## Ways to earn Amber

- Hourly quests (`Config/Hourly`, `HourlyService`): the clock's hour picks three themes for everybody; the targets come from the colony's income, goods and army. A task that isn't possible is never given. What was finished but not claimed is paid when the hour turns, or at the next visit.
- Challenges (`Config/Challenges`, `ChallengeService`): tracks of five steps, paid once each. `challenges.best` only ever rises, so losing something takes no step away.
- Drops and the first capture of the day (`Config/Bonus`, `BonusService`): the server picks a drop's time, tile and amount, and wants the avatar beside it. `derived.drop` shows it to its owner, `World/AmberDrop` draws it.
- The Amber Rain (the `shower` event, `Config/Rain`, `Logic/Rain`, `RainService`): a minigame for the whole yard. Waves of tokens fall around every player; the server makes them as rows in a table and sends 7 bytes each (`Rain` event). `World/AmberRain` draws them from a pool, shows a pick-up at once and sends the numbers in bundles (`TakeRain`); the server wants the right moment, the avatar near by and not anchored, and hands a small token to the first who asks, a jackpot to everybody. Tokens are points. Only `RainService` turns them into Amber: `each * tokens ^ power`, so a stroller gets about 7, an ordinary runner 12 and only the very best the most (23), plus 5 when the yard reaches its goal; whoever leaves early is paid at once. `UI/RainCard` is the counter and the card at the end.
- Ant Games and Last Ant Standing: see their sections below.
- Amber Seep: `Game.AMBER_SEEP`. It drips while its owner plays (`drip` effect) and fills up to `pool` while they are away; two at most. About 160 Amber a day each for an active player (4 h) and 60 for a casual one (1 h), so it pays for itself in 1 to 3 days.
- These count `Bus.feat`, not `Bus.metric`: feats leave out whatever could be repeated for nothing. A place counts once an hour, soldiers of players up to `Hourly.DUELS` an hour, goods collected for time away not at all. Placing a stashed building again fires no "build" metric.
- `lune run tools/amber [days] [seed] [army]` measures Amber a day by source for a casual and an active player. Run it after changing any reward.

## Interface

`UI/Motion` is the one driver behind every idle and hover animation; it stops for reduced motion. `UI/Ui` has the kit, `UI/Window` the frame every screen in `UI/Screens` sits in. `UI/Ranking` is the leaderboard at the top right (people by Sugar from `World.leaders`, then wild colonies with their land only); it folds away while a window or a building card is open; on phones the Rank button opens it. `UI/Letters`, `UI/Earth` and `UI/Marks` draw titles, ground and flat icons. Look, rules and the three kinds of window: `docs/UI_PLAN.md`. The previewer warns about cut text and about buttons under 44 px on a phone (about 32 px inside a window).

**Clicks.** `Active` on a Frame keeps clicks from the world, not from a button under it. Every panel that lies over something therefore calls `Ui.floor(panel)`, an invisible button that takes what misses the rest. The shade behind a window only closes it when a press begins and ends beside the window. `tests/support/pointer` sends clicks the way Roblox does and `clicks.spec` tries every window, question and the minigame's door.

**Upright phones.** `StarterGui.ScreenOrientation` is Sensor (set in `default.project.json`, and again for each player by the loading script). `View.upright` is a phone that is narrow and tall: 640 virtual pixels wide whatever its real width, so nothing there may be wider than about 616, and `View.touch` grows to stay at 44 real pixels. An upright tablet keeps the usual layout. Turning rebuilds the interface; `UIController` opens the window again with its tab and as far down its list. The Ant Games move the camera back (`Scene.widest`), Last Ant Standing raises it (`View.camera`), and `World/Film` widens the view, always back to the game's own by the end. The loading picture goes along with the ant, with the name over it.

**Text that can be read.** `View.least` is the smallest text size that still gives 9 real pixels on this screen; `Ui.label`, `Ui.fit` and `Ui.body` never ask for less. `Ui.room(text, width)` says how high a box must be for that on a phone, so a long name gets a second line instead of small letters. `reading.spec` lays out the real screens at 667x375 with everything at its longest and names each text that is cut off, hidden or too small, with its box and size. `tools/readable.sh [names]` does it for every screen at ten sizes, `lune run tools/readable <names> <sizes>` for a few; neither needs a browser. A new screen needs a shot in `tools/preview/ui/shots.luau` to be looked at.

A counter whose second number is not something to buy up to says it in words (`Facts.diggers`, `Facts.workforce`: "11, 2 free").

The skill tree, called Skills in the game (`Screens/research`, `UI/Tree`) is three nests on a canvas. `Config/ResearchLayout` says where each chamber lies and how its tunnel winds; a new instinct needs a place there, and `research_layout.spec` checks that nothing runs through anything else. `Tree/Canvas` is the view: drag, flick, pinch, wheel, stick, soft edges. `Tree/Nest` builds what comes near the view, rests what is out of it and shows the state as light. Nothing on the canvas is ever turned, because `ClipsDescendants` does not cut turned things: tunnels are rows of blocks, and slanted edges are squares half faded by a gradient (`Tree/Shapes`). The tree keeps its own colours, a world for each nest and a background that moves; the rest of the interface is quieter.

## Members and the group's gift

- **Members** (`Config/Members`, `MemberService`, `UI/Members`): Roblox Plus and the older Premium count the same. 10% more Sugar from sales, 10% more offline storage, 25 Amber a day (claimed on the card on top of Passes, or with the calendar) and the Premium symbol by the name (`Members.SIGN`). Never better queen odds, soldiers or digging. Studio always says no: `/member on`.
- **The group's gift** (`Config/GroupGift`, `GroupGiftService`, `World/GroupGift`, `UI/GroupCard`): a small stand with a present and its keeper beside each player's own gate, drawn on their device alone, from the end of the tutorial. The keeper is built like those of the Market Log (`Models/Keeper`, `World/Keepers/Rig`); `World/GiftPoses` holds his moods: dozing or polishing, showing off a present that rattles and hops, waving, cheering. Five minutes to the first gift, then half an hour, also while away. The server checks the group, the wait and the avatar's place. Roblox tells no game who liked it, so the card asks for the like and doesn't claim to know.
- Without `GROUP` the gift uses the group that owns the game, and if a person owns it there is none in the published game. In Studio there always is one: `/gift` makes it ready.

## The first minutes

**Loading** (`src/first/Loading.client.luau`) uses nothing that has to load. It fills the whole glass (`ScreenInsets.None`), with its words inside the safe area, and stays at least 3 s. There are two pictures, both one light with flat dark shapes in front of it: the tunnel, and the moonlit ridge for who comes back while it is night in the yard (the Night Market is open). The server says which with the player attribute `Visit` (`first`, `day` or `night`) as soon as it has read the save; until then, 1.5 s at most, there is only the name on the dark, and not knowing means the tunnel. The name of the game is drawn from frames in a CanvasGroup of its own, and is the loading bar: only the Offset of its UIGradient moves; someone who has finished the tutorial may tap it away as soon as the game is ready (`Main.client` sets the player attributes `ClientReady` and `Returning`). When it starts to fade it sets `Entering`; the film stands still on its first picture until then, and the tutorial waits too.

**The opening film** (`World/Cutscene`, 5 s, played by `World/Film`; a tap anywhere skips it) never plays for someone who has played or uses reduced motion. It ends on the game camera's own view and melts into it; skipping closes its bars like an eye and opens them at home.

**The tutorial** spares every press that teaches nothing, but not the reading: 14 steps, about 60 s for someone who never stops to read. Its big buttons wait `Facts.READ` seconds (`Ui.wakes`: grey while they fill up), and one card after the first camp says what land is good for (`learn_conquered`, setting 50). The building of a step is in the player's hand by itself (`Escort` `help`, `PlacementController.hand`), beside the avatar, with one Build! button, which alone builds (A on a gamepad); a tap in the yard only puts it there, on the nearest free spot, and the camera frames it between card and button. The stall of a step opens by itself, and the view goes along with the first army unasked. Until the first camp is taken the two soldiers hatch one after the other, 4 s each, with a bar on the card (`Step.fills`, `derived.hatching`), run faster, and the flag goes up faster (`Territories.FIRST_HATCH`, `FIRST_RUN`, `FIRST_FLAG`). Halfway the usual two reinforcements come, from nearer by; the flag waits until they are beaten (`PublicTerritory.wave`, 20 s at most) and the card says what they are. About 20 s from Attack! to the flag. It teaches three things by letting them happen: a forager stands still because nobody works there, a chamber brings the workers, barracks hatch the soldiers who take a camp, and the camp's workers staff more foragers. The first fight is watched from above (step `march`, `Bridge.watch`; there the bar only has Stop): nobody has to walk to the camp, and the view comes back when it is taken. So a new player owns no chamber at first but has one in the Stash; only wild colonies start with `Game.START_BUILDINGS` standing.

- `Facts.tutorial` works out the current step from saved state alone, so it survives leaving halfway and can never be out of order. The `tutorial` setting is 100 once it is over; 50 means that the card about the camp was read; 10 to 45 are answers and cards of older versions and mean nothing now. `Tracking.tutorial` keeps their names: steps that are no longer shown count as passed. Saves from the older tutorial skip what they don't need. Who has none of a kind and can't buy one gets it (`TutorialGive`).
- `Facts.kinds` has the name, colour, picture and role of foragers, chambers and barracks: on the card and in the shop. A step with an `answer` asks a question with the three as cards; none does today.
- `UI/Kinds` says the kind of every building (`Kinds.of`: name, colour, icon, what it does) and draws the coloured tag (`Kinds.tag`) on the hotbar, cards, loot, index and building card. A new special `tag` that opens something needs a line in its `BY_TAG`; the others are Helpers.
- **Nothing inside a button is `Active`.** On a touch screen Roblox gives a tap to the topmost Active thing, so an Active frame within a button takes the tap and `Activated` never comes; a mouse gets through ([engine bug report](https://devforum.roblox.com/t/inconsistent-guiobject-input-mouse-vs-touch/4044311)). Every card button of the main screen was dead on phones for that reason until December 28. `HudParts.card` may lie in a button, `HudParts.panel` is for what one only reads. `tests/support/pointer` sends a finger the same way, and `tests/support/deaf` looks at every screen for it (`reading.spec`, `ui.spec`).
- **One touch, one press** (`UI/Tap`). On phones a tap can arrive a second time, as another press or as a mouse click on whatever lies there by then: windows closed as they opened, Run switched itself off. Every `Ui.pressable` asks `Tap.fresh()` before it acts, and so must any button with an `Activated` of its own that opens, closes or toggles something. In `ui.spec`, `boot({ touch = true })` is a real touch screen.
- `client/Escort` leads through a course, the tutorial's (`TutorialController`) or a walkthrough's (`WalkController`), and decides what is lit: `Guide.light` darkens everything around one marked button (`Guide.mark`) or one building. Around a button the dark takes the presses that miss; around a building it lets them through, since one has to walk. It lifts when there is nothing to show, during a dialog or placing, and stops taking presses after 25 s on one step. A gamepad's selection goes to the target. `World/Beacon` shows the way in the yard.
- The light and the arrow wait until the button has come to rest in view (`settle`). While the game itself brings a beginner home or is about to hand them the building, there is no card, light or arrow (`bringing`).
- `World/Closeup` takes the camera to the building a step is about and gives it back as soon as the player walks; to a building in the hand it comes back when they stand still (`again`). Only that building shows its label (`Stores.only`). When the next thing to do is at home, the player is brought there.
- `UI/Lesson` is the card. It moves out of the way of what is lit. Skip sits alone in the corner (on an upright phone on the card) and asks a second time; the last button wants to be held (or pressed three times). Where the view is what matters it is a slim strip with Skip beside it: at the top edge, off Roblox's buttons, while watching, casting or with the building in the hand (`UIController` hides the whole `Hud` for that), and low in a window, off the title, the first row and what there is to press. `tests/integration/first_view.spec.luau` measures all that on four phones.
- `Hud` keeps everything hidden until its part (`from(part, instance)`), offers and the shop included. Right after the tutorial only the first menus are there; `Facts.met` (first goals claimed, or minutes played) brings the rest in three groups. During the tutorial only bad news makes a toast. After the tutorial `Config/Goals` always has one next thing to do, paid by `GoalService`. Its panel in `Hud` folds into a pill (setting `goalSmall`); a finished goal always unfolds itself to be claimed.

The numbers that make it work: `Game.QUICK_DIGS`, `Game.FIRST_HAUL` (ready with the first staffed forager), and the Soldier Den in `Shop.welcomeGift`, without which the first battle is lost. `tests/integration/tutorial.spec.luau` plays it with a player who only does what is lit; `tools/preview/ui/walk.sh <dir> [WxH[t]]` turns that into a picture and the exact words for each step. `FunnelService` reports to Roblox's onboarding funnel, `Tracking.tutorial` each card; never renumber either: a changed funnel gets a new name. Most specs start with workers; `Harness.new({ fresh = true })` starts like a new player.

- The hotbar's tools arrive one by one: `Facts.tools` says how many (Move, Army), and buildings take the free places from slot 2 on, for `Hud` and `InputController` alike.

## The first two hours
- Until that first lesson has ended nothing else asks for attention: `Walkthroughs.opening(me)` (`Calm.opening()` on the client) holds back Amber drops, badges, the group's gift, the small cards and toasts that are no answer. It ends after `OPENING` seconds of play whatever happens.
- The end of the tutorial fires `Bus.tutorialDone`: `ResearchService` tops the Sugar up to the price of the first skill (claim `first_skill`), and the `skills` lesson (`first = true`) begins at once, without an invitation.
- The first delivery after it always has the cheapest Uncommon forager (`ShopService.firstFind`, claim `first_find`).
- The second place taken (`Territories.EGG_AT`) brings a queen egg, once (`QueenService`, claim `second_flag`); the goal `capture_2` says so, and the `queen` lesson hatches it. Whoever has met two queens gets none.
- **The first fort is a beginner's fight** (`Territories.first`): the garrison in front of a player who never took one has three guards and one small wave, and one Soldier Den after the tutorial wins it. `TerritoryService.kindNow` decides, the public state says `easy`, and `Territories.kindOf(id, land)` is what to ask for a place's garrison. Afterwards it is a fort like any other. The goal `capture_2` comes right after the first skill and leads to the barracks while the army is too small.
- The goal bar shows the reason for a goal and "Next: ..." in turns (`Goals.following`).
- The tips `tomorrow` (after 25 minutes, names the next daily prize) and `prestige` (at 4% of the way) say what is worth staying for. A tip with `say` speaks about the player's own things.
- **Only a real win is celebrated.** A finished step or lesson makes a soft sound; the big word is for the first camp.

- **Free Sugar grows with the time played** (`Economy.prizeMinutes`, `Game.PRIZES`): prizes are told in minutes of income, and in the first two hours pay at most 1 minute plus 15% of the time played; running boosts don't count. What is bought with Robux (`paidSugar`) is never cut. `lune run tools/early` plays the first 40 minutes with every gift, prize and Ant Game.

## Walkthroughs

`Config/Walkthroughs` holds short lessons ("How do I get a queen?"), each with a `goal` that stays on the card, the moment to offer it (`ready`), one line saying why, and steps that say what they wait for in the saved state. So a lesson can be left and taken up again, and a part already done is skipped.

- `WarController` and `Config/WarLessons` accompany the first fights for wild land, until something bigger than a camp is taken: one card about the first wave, and "Keep attacking or retreat?" when the server says `beaten` (nearly all who were sent have fallen while guards still stand; `TerritoryService.grieve`, once per attack). Asked twice at most; the setting `warCards` remembers. Move and Army are on the hotbar right after the tutorial (`Facts.tools`).
- `WalkController` offers one at a time at a quiet moment (`client/Calm`), at least `GAP` apart. The invitation starts by itself after ten seconds. "Later" brings it back once. Only `urgent` ones (land under attack, and the Army lesson once the army can win a fort) skip the queue, and only `fight` ones go on during a battle.
- **Attacking on foot.** `AttackController` puts a ProximityPrompt before whoever walks up to a place they may attack: "Attack!" with the odds sends the best free army there, "Retreat" calls it back. `UI/March` has the rules (`may` mirrors `TerritoryService.canTarget`; `army`, `offer`) and the question before one's own protection ends, for the Army map too. It is hidden while a window, a film, the tutorial, the Army lesson or the card after a defeat has the floor.
- `wait` says how many seconds are left: a short wait counts down on the card, a long one lets the lesson sleep. A step with `leave` lets it sleep too, until its `done` holds.
- No step may ask for what the player can't do: whoever owns it already passes (`done`), and whoever lacks money or finds nothing on the shelf meets a `leave` step first. `walkthroughs.spec` plays every lesson with a very rich and a very poor save.
- Once on, a lesson is not broken off: windows, films and games only hide it, raid cards and toasts of the kind `war` are held back, and `RaidService` keeps attacks waiting for up to `LESSON` seconds. When it has to wait longer than `SHORT`, or the player left, it sleeps, and asks before it goes on; no answer ends it.
- Saved in three settings: `walk` (the letter of the one that is on and its last step done by reading), `walksDone`, `walksLater`. Letters are never reused.
- Help behind the "Help & More" button on the left (Settings > Help) starts any of them (`Bridge.walk`), and so does pressing a goal with a `walk`. In this mode the dark lets presses through after eight seconds, and "Stop" is always there.
- To point at something new: `Guide.mark` it. `Guide.wish` tells a window what to show when its button is pressed; `Guide.item` puts a building first on the hotbar.
- **The free Granary.** The lesson `granary` comes when goods can't be made any more for lack of room, or with five foragers to empty by hand. Its button sends `TakeGranary`: one Granary, a permanent one, already dug so that it stands at once, for whoever never had one (`Walkthroughs.freeGranary`, claim `granary`, the Index). After a prestige it is not offered, but Help still gives it once. A step with `send` and `done` waits for what the request brings.
- **The first queen.** `royal_court` is cheap and quick on purpose, and `QueenService.giveCourt` gives the Queen's Court once (`claims.queens_court`), also to old saves without one. It is `keep`: never sold, only stashed, and dug before everything else. Where Roblox forbids paid random items (`derived.noInvites`) the lesson is not offered.

## Prestige

A player who sold enough goods since the last time may start over for lasting boosts. `Config/Prestige` has the numbers, `Logic/Prestige` the rules for both sides, `lune run tools/prestige 10` plays through the first ten (8 to 10 h of play for the first, 6 to 17 h for each of the others).

- `Data/Rebirth.fate` decides for every field of the save: "keep", "new" or "some". A new saved field needs a line there; `prestige.spec` fails without.
- `PrestigeService.perform` does it: `ColonyService.startOver` fires `vacating`, rewrites the data without a pause and settles the colony in again, so everything in the yard cleans up as if the player had left. Then it is saved at once. A service that keeps something of its own per colony from `joined` to `leaving` must cope with buildings, goods and land being gone in between.
- What stays in the Stash: buildings nobody can buy for Sugar or craft (`Prestige.always`), and as many of the others as `data.kept` counts. **Whatever hands out a building for Robux or as a reward passes `gift = true` to `BuildingService.addItem`.** **The permanent stash** is this set. `Logic/Permanent` has its rules for both sides: `copies` (how many are permanent, where they are, how many stand at once), `choices` (what a prestige may add), `loses` (whether giving copies up costs a permanent one; the interface then warns before selling or crafting) and `settle` (after copies are gone). The `Prestige` request carries the pick, or `Permanent.NOTHING`; without either it is refused while there is something to choose. `UI/KeepPicker` asks, the Stash has the tab. A placed permanent copy has `stays`; `data.dug` counts the copies, permanent or not, that were ever finished, and that many stand at once when placed again (`data.everBuilt` remembers every id ever finished, ordinary copies too, so that a pick out of the Stash counts as dug): no digger, no quick dig used up, no "build" metric. The finished copies in the Stash are placed first, as permanent ones while there are any; sold or used up are the unfinished first (`Permanent.settle`), and a finished one sold where it stands takes its count along (`Permanent.count`). Barracks taken away hatch only after a full interval when they are back, or stashing would be the quickest way to a fresh soldier. Older saves get their count from `Prestige.fromOldSave`: gifts exactly, and one building for each purchase, the dearest first.
- Boosts are the modifier source "prestige". Queen luck goes through `queen.luck`, so the odds on the screen stay the real ones. The rarer a queen, the more luck helps (`Config/Queens.luck`): Primordia comes with 0.02% of the invites at first and 1.0 to 1.6% at prestige 10, where queen luck ends, or refunds would pay for the next invite. The perks are shown in percent.
- **The roadmap** (`Config/Prestige.ROADMAP`): each of the first ten levels brings something of its own, a building from `Config/Rebirths` or a queen egg. `PrestigeService` hands it out in the same step as the prestige and counts in `prestige.paid`; whoever had levels before there was a roadmap is paid when they next join.
- **Queen eggs** (`Config/Eggs`, `data.eggs`, request `HatchEgg`): a normal guest with every rarity below `least` left out (`Court.eggChances`). They want a built Queen's Court, leave Royal Favour alone, and a duplicate is refunded at her selling price only. They are earned and never sold, so they are allowed where paid random items are not. Keep it so. Studio: `/egg golden`.
- **The film** (`UI/Ascend`, `World/PrestigeFilm`, 8.4 s): `World/Film` plays it, like the opening, and gives camera, controls and interface back whatever happens. The `prestige` effect is sent before anything changes, so the client can copy the buildings that are about to vanish. The server never waits. Reduced motion gets a golden fade. Preview scene `prestige_film <seconds> [level]`, shot `prestige_film`.
- `Config/Rebirths` holds the buildings only prestige gives (`def.prestige` = the level): one copy each, never lost. Workers there earn what they earn at a good forager of its rarity; the glow around each (`aura`) keeps it worth its tiles late in a life. Their foragers are `kind = "special"`, so the shop's tier rules leave them alone. Models in `Models/Buildings/Rebirths`, ants in `Models/Ants/Reborn`; their moving parts are named `Orbit`, `Float`, `Flap` and `Strike` (see `Models/Buildings`).
- `Models/Eggs` builds the silver, golden and diamond queen egg and moves them (`pose(model, seconds, crack)`). Preview: `eggs [idle|crack] [frames] [kind ...]`, buildings in motion: `anim_yard <id> 6 idle 4`.
- The window opens from the bar over the wallet ("Prestige: 1.2B / 5B"), which is there once the whole interface is (`Facts.WHOLE`), or from a quarter of the way on: roadmap, changes, then the pick for the permanent stash and a button to hold. Studio: `/prestige`.

## Tips

Conveniences are taught after the tutorial, each once, when they help. `Config/Tips` has the words for each device, the trigger (`ready`) and what counts as having learned it (`learn`, `done`); `Controllers/TipsController` waits for a quiet moment (no window, card, mode, film or fight) and shows one `UI/TipCard`, at least `Tips.GAP` apart. `Bridge.did` tells it what the player did by themselves: every request sent through `Actions.send`, and small things such as `"label"` or `"key:home"`. A new shortcut fires it too. The save holds two settings, `tipsDone` and `tipsShown`, one letter per tip (a to z, then A to Z), so a letter is never reused. Settings > Tips lists all of them. One with `again`, a second letter, may come twice: the one that points at Help after `Tips.STUCK` seconds without progress in the first hour.

## Land, tiles and collecting

The shop restocks every `Game.SHOP_RESTOCK` seconds of the wall clock, so at the same moment for everyone; `ShopService` tells the yard about that and about the Night Market.

`Logic/Stock` decides what comes, with the numbers in `Config/Rarity`. The player's tier (`shop.tier`, best forager owned or easily earned, never goes back) and luck lean on the odds. Finds up to Epic share the `shop.slots`, with luck as `luck ^ 0.3`, at most 2.5 times. On them `Rarity.level` makes the shop keep up: the player's own tier comes more often, lower ones fade, and what they can pay for now or in ten minutes is `means` times as likely as its neighbours. Legendary and better are treasures, rolled apart, at most one per restock and in at most 8 of 10 (`together`): luck multiplies their chance and flattens only close to a limit of each rarity. With every luck skill and ten prestiges (luck 300) a Titan comes 1.3 times an hour for a Divine colony, twice for a Titan one. A better forager than the best one here is sure to come within `better` restocks (3 before the first prestige, 6 after it) while the colony can pay for one, and so is a better chamber and better barracks, each with a count of its own (`Stock.kinds`; `shop.since.better`, `betterChamber`, `betterBarracks`). The last two come beside the treasure and never take its place. Every rarity up to the next tier is promised within `sure` restocks (`shop.since` counts them); a wish (`shop.wish`) has a count of its own. Counts are saved and move only with a restock the player is there for, so rejoining gains nothing. The shop shows both on one line. `lune run tools/stock` prints how often each rarity comes, by tier and luck, and the waits.

A wish (`Stock.wishPace`) moves up to 2.5 times as far per restock the closer the player is to the price (purse and an hour of income). What it has come stays when the Sugar is spent.

A tile is 2 studs and a plot 96 x 96 of them, sold in chunks of 12 x 12. Building models are drawn at 3 studs per tile and shrunk by `Models/Buildings`. Saves from before (version 1) are converted in `Data/Template`.

Foragers are emptied by hand (`World/Stores`): a tap, or the `collect` key within reach. Haulers bring what is in reach of a Granary into it (`building.goods`), where one tap empties it all. Only the Auto Collect pass collects by itself; it also gives its owner room for half as much again. The reach of a building is a square (`Grid.distance`).

There is one limit for each kind of goods, for all a colony has of it: carried, in foragers and in granaries together. So one round empties everything, one trip sells it, and nothing is ever lost.

- **The limit** (`Production.carry`, `Economy.limit`): `CARRY_SECONDS` of the catalogue output of every built forager that makes it, plus `storage.cap` for every granary, shared between the foragers it reaches by their output; all of that times `goods.carry`. Goods nobody here makes get as much room as the best of the others.
- **Foragers stop at it.** `ProductionService.settle` gives each a whole `output.cap`; those of one kind add up to exactly the room left and are reached at the same moment (`Production.caps`). Collecting and hauling lower a cap by what they take, so only a sale, crafting, gifts, and changed rates or limits need settling again (`Bus.goodsChanged`, `refresh`). A label then says "Full: sell Crumbs".
- `BuildingService.addMaterial` is the only way into the player's hands. Goods from the colony's own buildings always fit; pass `outside` for others, of which only what there is room for comes. A save with more than the limit keeps it, and work goes on once enough is sold.
- Crafting uses goods in granaries too (`Economy.owned`). `tests/integration/stores.spec` checks that every recipe fits into a colony of its time.
- Goods that Auto Sell sells are gone in the same haul that brought them.

**Diggers add up.** `Digging.speed` is the number of diggers times `build.speed`: five on a site are five times as fast. Nobody stands idle while anything is left to dig; the queue shares them evenly, the first sites getting the odd ones. Countdowns show the work left (`Facts.digLeft`), so it runs down five a second with five diggers; `doneAt` stays the real time. `Digging.crews` works out on the client who is where, for the label over the site, the building's card and Army > Digs.

Move mode (the hammer, and a building in the hand) looks like building: the tile grid, `World/RarityOutlines`, and `World/Tags` with name, rarity and kind over each building through the same `Crowding`; the one pointed at or held has a full card. The labels of `World/Stores` rest meanwhile.

Labels over the player's buildings (`World/Labels`, decided five times a second by `World/Stores`) grow and shrink with distance only between two limits. `World/Crowding` picks who shows whole (nearest first), who shrinks to a round picture and who gives way, with some hold so nothing flips. Round pictures show from the whole plot, from above (War Table), and full ones from the market. What can be fetched and is over `Facts.NEAR` of its limit also gets a pillar of light (`World/Glow`, ten at most, moved by TweenService). `walk.sh <dir> <size> colony` draws a grown base.

The screen stays calm (`UI/Hud`): four menus and "Help & More" at the left (a phone on its side keeps Quests behind More once Prestige is there, and every phone the leaderboard), whose panel (`UI/More`) is built when it opens and holds the rest; its badges add up on the button. `Guide.find("menu:craft")` leads to that button until the panel is open (`Guide.behind`), so lessons and tips need nothing special. Pills compete for few places, two on a phone, in the order in `Hud`. Cards over the hotbar end at `View.dock`, one at a time, and a phone shows one gift or offer and none beside a card. A new thing on the screen has to fit into one of these. The verb of the HUD is the Attack button: `March.plan` decides what it does, always with every army that is not fighting, guards too (attack the best place that can be beaten, retreat, or what is missing), `March.order` sends; "Watch" beside it fires `Bridge.watch`. Under the three places at the top stands the one next thing to do, with `why` from `Config/Goals`; its Amber comes by itself, and after the last goal the bar shows the way to prestige.

`UI/Chat` keeps Roblox's chat clear: closed at the start, narrowed to the room beside the top buttons, hidden while a window is open. While it is open on a computer the wallet stands in the bar over it, right of Roblox's buttons, the menus under it in two columns and the pills beside them; on phones menus, goal and pills leave until the chat is closed.

`derived.carry` and `derived.storageCap` tell the client; `Facts.fill` and `Facts.stash` turn them into the text, the bar and the colour used everywhere. After a change to caps, rates or offline time run `lune run tools/pacing`: its goods/s column says how long a cap lasts.

The interface sells goods only at the Market Log (`UI/Market`): the Sell button leads there, and the window opened anywhere else only shows the way. The strip of goods (`UI/Goods`) shows their worth and sells nothing, which leaves Auto Sell its purpose.

**Stalls.** `Config/Kiosks` lists the stalls of the market: what their prompts say, where they stand (`Kiosks.SPOTS`, a bowl whose stalls all face `Kiosks.MIDDLE`) and which window they have. Buttons for the shop, the sale and the Night Market never open a window from afar: `Market.go(id, detail)`, or `Market.lead(screen, detail)` for any window, sends the `Teleport` request, and `Market.visit(id)` opens the stall once the player presses its prompt, its plate or the stall itself (`World/Stalls`), at the page the button was about. Every button sets the player down in the middle (`Kiosks.stand`), facing its stall, with the camera turned only a little (`Kiosks.view`) so that the bowl stays in view; that one prompt then reaches through the market (`Market.called`) until the player walks up to another. `World.renew` rebuilds the market, the well and the booth of yards saved by an older version. New ways into these windows must use `Market.lead`, not `Bridge.open`. `Escort` knows it too: a step with `open` points at the button, then at the stall ("Press E to talk to the shopkeeper!"), then at the thing in the window. The pass booth (`Models/World/Booth`) is a model of its own beside the market, like the mound and the well, and `WorldService` adds it to saved yards; it opens `Screens/premium` at Passes; the Shop button at the left opens the same window.

The interface says **Remove** where a building is sold, never Sell: that word is for goods, or children sell their first forager. Buildings are sold at the building itself, at the merchant (`Screens/sell`, tab `buildings`) or with the quick keys: F, C and X move, stash and sell the open or pointed-at building (`PlacementController.quick`). `SellItem` sells out of the Stash. `UI/Selling` asks before a dear one goes (`Game.SELL_ASK`, `Facts.dear`), everywhere the same; "Don't ask again" holds for the session, never for permanent copies. A building still being dug can be stashed too: nothing of the digging is kept or counted, and above `Game.STASH_ASK` of lost work the interface asks first.

## Workers

Every forager has `jobs` (2 for the first Commons, 40 to 77 for Epics, 1900 for the Titan) and makes `crew / jobs` of its full rate, so nothing without workers. `Production.outputs` fills the jobs that bring in most per worker first. `derived.output` has every built forager; the crew is mirrored in `World.plots[slot].buildings[uid].crew`, so everyone sees how busy a place is. The curve is steep so that one needs chambers of about the rarity of one's foragers: rarer chambers house far more for their size, each kind has a `limit`, and land, queens and research add little by themselves (land up to 80 a place; queens, Bunk Beds and the supercolony a share of what chambers house, `workers.mult`). The cap (`workers.cap`, the Crowd research) should lie above what a colony of its time wants. Every forager brings in more per worker than the one before it (`tests/unit/economy.spec`), so an upgrade never hurts.

A colony from before these numbers gets fitting chambers once (`housingGift`, `claims.housing2`; a further change of the numbers needs a new claim), shown in the welcome window. `Facts.chamber` tells what a chamber would do for this player's goods (`Production.gain`); the shop, the counter, the labels and the building's card all say how many workers are missing and to build a chamber. After changing `jobs` or what chambers house, run `tools/pacing`: "staffed" should be close to "workers". `FocusDig` sends all diggers to one site; `QueueResearch` lines up research that starts, and is paid, when a slot is free.

## Away and back

- **Digging.** Only buildings that had diggers when the player left are finished, at the time their countdown said; those diggers then rest. What waited in the queue starts at the return (`BuildingService.digAway`). It reads the saved `doneAt` alone, so after a crash it continues from the last autosave. Wild colonies never leave.
- **Research** works alike: what was being learned finishes, the queue goes on (and is paid) at the return.
- **Foragers** work until the limit for their goods is reached, one dug meanwhile from the moment it was finished (`ProductionService.onOpen`). The limit counts `offline.room` times for that (instincts). They take it slowly (`slacken`): an empty colony is full after `Game.AWAY_SECONDS`, four hours, whatever its skills, granaries and passes; those change how much that is. With Auto Collect and Auto Sell together goods are sold as they are made and at the usual speed, for `offline.minutes`. The Night Shift pass doubles both.
- **The welcome window** (`UI/Welcome`) greets everyone who was away for `AWAY_GREET` seconds, in the tutorial too. What it says is state, `derived.away`, and stays until claimed: it used to be a one-shot effect, which arrived together with the first snapshot, before the interface existed, and was dropped. Never send news of joining as an effect. Its Claim button (`ClaimAway`) empties every forager and granary into the player's hands; closed any other way, the goods wait where they are and are offered again next time. Services add to `ProductionService.away(colony)` in `Bus.joined`. It is the only window that opens by itself at joining: the daily reward is a button in it.
- `OfflineController` puts YOUR COLONY WORKS OFFLINE around Roblox's own menu while that is open. How big the menu is can only be assumed; the numbers are at its top.

## Ants in the base

- The ants at a forager are its workers: `World/Crews` draws all of a small crew and a share of a large one, ten at most (`WorkSpots.places`; 0 = the building stands still, smoke and lamps out). Where they stand and walk is read off the model by `World/WorkSpots`, once per building id, so a new forager needs nothing extra; `crews.spec` checks that everyone drawn finds room. Their place follows from the clock, so out of view they cost nothing.
- Queens: `Models/Queens` builds and poses them by id (`Body` is shared; `Court` and `Throne` hold the twenty looks; `Gestures` the habits, entrances and the crowning). A new queen in `Config/Queens` needs a look, a habit and a place in `PictureNames`; `queens.spec` says what is missing. Lists show `Icons.queen`, a stage shows a live `UI/QueenView` (few at a time). `World/Court` stands the crowned ones at every Queen's Court nearby, from `plots.<slot>.queens`. Look at them with the preview scenes `queens` and `court`.
- `World/Walkers` are strollers, 4 to 14 by the size of the colony; they find their way over free tiles round the buildings.
- Both borrow their models from `World/Workers`. Only the nearest dozen or so have moving legs.
- `World/Reach` shows an aura's square and what is inside it; the rule is `Production.inReach`.
- A Mutation Pool (`Config/Mutations`, `ProductionService`) changes foragers and barracks in reach, each once and for good. All its texts and numbers come from there through `Facts` and `UI/MutationTable`, the table in its panel and the card behind "What?" in the shop.

## Wishing well

Beside the shop (`Models/World/WishingWell`, added at boot to saved yards without one). A sink for late Sugar: coins for Sugar or Amber make the next restock luckier for the whole server.
- Rules in `Logic/Well`, numbers in `Config/Well`. Amber: always 4. Sugar: the first coin costs 3.5% of an hour's income, but always between 1% and 3.5% of the purse, and at least 0.7% of an hour's income and 2,000; each further one 15% more until the restock. The first price is saved in `data.well.base`, with the count, so neither spending, storing buildings nor rejoining makes a coin cheaper; a prestige forgets it.
- `WellService` counts the yard's coins in `World.well`; `ShopService` empties it once per restock and hands the luck to `Stock.restock(..., boost)`. It multiplies the chances after the limits on luck, or a player with much luck would gain nothing: +14% for one coin, +100% for ten, +300% at the very most. A sign over the well says so (`WishingWell.draw`). It touches no promise.
- Amber is refused and not shown where Roblox restricts paid random items (`derived.noInvites`), because Amber can be bought.
- `World/WishingWell` (client) moves the camera and shows everybody's coins; `UI/WellCard` is the counter. It ends by itself when the avatar respawns or is teleported.

## Night Market

Cards that come by themselves (a boss beaten, a rival, the rain's end, the group gift) go through `soon` in `UIController`: one at a time, in order, once `Calm.free` (no window, no question, nothing in the hand). `Calm.trading` keeps lessons and tips away from whoever carries goods to the merchant. "Stop" on a lesson that has begun is for good.

**Placing** (`PlacementController`): `fromAbove` is the view of More Land, of placing and of moving with a finger (the Hud is off meanwhile); mouse and controller keep the avatar's view and can walk. `snap` finds the nearest free spot, turned if need be. `World/Crowding` keeps the labels of buildings clear of the marks in `Guide.BARS`. `Market.lead` with a section opens it on arrival, `Market.go` only leads to the stall. `Bus.drivenOut`: a wild colony won its mound back, the army's order there ends.

`UI/BossFight`: the bar of a boss says how strong it is, how long it stays and where, and is a button: it asks, sends every free army to the Picnic, then shows the fight; without soldiers it leads to the barracks. Armies sent that way come home when the boss is gone. `World/Fetch` leads from an empty Sell window to the fullest forager. `UI/Crew` asks before a forager is bought or placed that the workers are too few for. `March.on` asks once a session before each wild place where the odds are "bad". More Land is picked from above (`CameraController.eagle`) with the main screen hidden.

`EventController` announces events, bosses and the Night Market with one big card in the middle (`UI/EventPopup`). It watches `World`, so who joins later is not told; cards queue, wait for windows, films, games and lessons, and are dropped when stale. A boss event has one card, a termite invasion one for the outposts and one for the king. Look and icon of a new event: `LOOKS`.

While `world.nightMarket.open`, `World/Weather` uses the `night` sky (`Models/World/Sky`); an event at night only adds its rain, embers or lightning, except the Amber Rain, whose sky has a `night` of its own (`amberNight`). `World/Keepers` moves the five shopkeepers (the fifth in the pass booth) and flies the moth in and out. The yard's `Models/World/Market` gives them named, hinged pieces; an older saved yard still opens, but its keepers stand still.

- **Stock.** `Shop.nightMarket.shelves`: each night draws a fixed number from every shelf (one great hunter, two hunters, one helper, mound upgrades, a curio), so there is something to want at every stage. A row missed `wait` nights in a row goes first (counted per server). The stock is the yard's, first come, first served. Prices: `lune run tools/amber`.
- **Powers.** Its ants can each do one thing nobody else can. Numbers and the sentence on the card are in `Units.powers`; `Sim/Combat` acts on `kind`. Web and raising work little or not at all on bosses (`BOSS_TIER`).
- A raised enemy really died, so kills, garrisons and barracks see nothing new. What gets up is a second unit with a `master`: it fills no barracks and no soldier cap, is never saved, and leaves when its time is up or its owner goes.
- A `champion` (Peacock Spider) has at least `share` times the health and damage of its colony's best other soldier, so a daily reward is strong at any stage. Champions are left out when the best is looked for, so two never lift each other. They keep their place at the cap like supports.
- Supports have at least `SUPPORT_SHARE` of the health of their colony's toughest soldier and never make room for a fighter at the cap.
- On screen: `World/Spells` (web, bubble, raised), `UnitRenderer` (hidden, grounded, the rig's `special` move), `EffectsController.power`. `night_fight` and `night_spells` are the preview scenes. The ants of prestige use the same machinery: hot ash (`burn`: no healing while it lasts, does not add up), rising again (`reborn`), a dark sun that drags enemies in (`pull`, not bosses).

## Queens' spells

Every queen in `Config/Queens` has a spell in `Config/Spells` (a spec insists), put together from a few acts. Army > Spells lists those of the crowned queens; all share one wait (`data.spells.readyAt`, a moment on the clock, so it goes on while away).

- **Strength.** Damage is a share of an army as strong as the caster's (`UnitService.strength`), spread over everybody it hits; healing and shields are shares of each soldier's health. A spec keeps the damage of one spell, at the highest level, under a quarter of such an army. Bosses and the guards of the Picnic feel much less, and one spell alone never earns a boss reward.
- **Server.** `SpellService` turns the parts into moments after `DELAY`; `Combat.prey` asks the same `hostile` as for soldiers sent to the place aimed at, so allies, new players and calm wild colonies are safe by the same rules. An attack on a player asks before it ends one's own protection (`Protection.ENDS`). Called helpers are `conjured`: no barracks, no cap, no land, no reward for beating them.
- **Client.** `Bridge.aim` starts it. `SpellController` runs the mode in `PlacementController`, so windows, death and Cancel end it like any other, and `CameraController.eagle` borrows the overhead view. The circle is always the middle of the view; a tap brings the view there. `Effects/Casts` shows the warning and the spell to the whole yard from the same parts. Preview: the scene `spells`, the shots `colony_spells` and `spell_aim`.

**Watching an army.** `Bridge.watch` (an army's key, or nil) starts `WatchController`, the mode `watch`: the same view, which follows the biggest group of the army's soldiers (`CameraController.follow`; a drag looks elsewhere for a while). A spell cast from there borrows the view (`WatchController.lend`) and gives it back. A beginner's view turns to the camp ahead of the soldiers (`framed`), and the card's words follow the fight (`fight` of the step, `WatchController.fighting`).

## Ant Games

The mound beside the Night Market is a hub of small games, open to everybody who has finished the tutorial. `Config/Minigames` holds the games, their cooldowns, the scores for one to five stars and the wheel for each number of stars.

- **Who may play.** `MinigameService.enter` answers for every game, Last Ant Standing included: tutorial done, enough Power (`Minigames.POWER`, against `stats.power`, the most a colony ever had, so it stays open; whoever has a score from before may go on), a queen where the game asks for one (`queen`), rested, standing at the mound, one run at a time. It anchors the avatar; `leave` frees it. `data.minigames.ready[id]` is a moment on the clock, so a game also rests while the player is away. The three games with a wheel share one rest: always ask `Minigames.readyAt`, which takes the latest of the three, and `Minigames.runs` for what is to be had now. The small games count from their first tick, Last Ant Standing from the first enemy.
- **A small game** is `Config/Games/<id>` (tiers, seconds), `Logic/Games/<id>` (`new`, `step`, `score`, `done`; whole numbers only, one byte a tick) and `client/Games/<id>` (`start(run, host)`, see `Games/Host`). The device plays at once and sends its inputs (`GameMoves`); the server plays them again no faster than the clock and only its score counts. There are no corrections, so the rules must not depend on rounding.
- **The visit.** Menu `UI/Screens/games` -> `Bridge.game` -> `GameController` (curtain, camera, keys, pause, sending) or `TrialController`. `Games/Result` shows the stars and the wheel.
- **The wheel.** `Logic/Wheel.slices` turns a tier into eight slices for this player: Sugar by minutes of income, goods, a boost, Amber, buildings of the player's own tier (`Wheel.rank`: the best rarity of which the colony has three, or the shop's tier if higher) or one below, and one rare prize from the tier above. Only buildings that are unlocked and below their limit; a slice that can't be had is Sugar. The server draws at the end of the run and keeps it in `minigames.spin`; `SpinWheel` hands it over. A spin nobody turned is paid at the next visit or the next game. `AMBER_PER_DAY` caps wheel Amber. Spins can't be bought.
- **In the yard.** `client/World/GameHost` lays the plug aside, brings the host and switches the prompt on; its sign counts for this player. `NoticeController` shows `UI/GamesNotice` when all this player may play is ready, at most every 40 minutes, `OpenedNotice` once when the Power for them is reached, and `GiftNotice` each time the group's gift is ready, both with a Teleport button; the chip in `Hud` exists only while one is. In Studio `/games` makes all of them ready.

## Last Ant Standing

One of the Ant Games: a single-player survival fight. The player steers one of their queens; copies of their soldiers fight beside her. Numbers: `Config/Trial`.

- **One fight, played twice.** `Logic/Trial` is a pure simulation at 30 ticks a second: one byte of input a tick, its own random numbers, no `math.sin`, positions rounded after every step. `TrialController` runs it at once; `TrialService` replays the inputs (`TrialMoves`, every half second) no faster than the clock allows, and only its state counts. Each batch carries a mark of the state; if it differs, the server's whole state comes back and the client goes on from there. So the state must stay plain data without holes, and `Trial.step` must not read anything but its arguments and the config.
- **Who goes in.** `Trial.entry(queen, strength, squads)` turns the army (`UnitService.squads`, nobody leaves the yard) into at most 14 ants that share its strength, once, on the server; it travels with the seed. Health and damage grow with `strength ^ army.weight` and enemies by `wave.grow` a wave, so twice the strength is worth two waves at any stage. Strong armies begin in a later wave.
- **Abilities.** `Config/Trial.abilities`, one for each queen in `Config/Queens` (a spec insists), put together from the acts in `Logic/Trial` (`nova`, `field`, `bolt`...). A new queen needs a row there and a cast in `Models/Trial/Moves`.
- **Without a queen** nobody gets in; the menu shows the game locked, with the way to the queen lesson. `Trial.helpers` fight beside a queen without an army.
- **Pay.** One run each cooldown, which begins when the first enemy comes, not when the card is opened. `Trial.amber(wave)`, up to `PER_DAY` a day. Any end pays what was reached: death, leaving, a reset, a lost connection. `data.trial` remembers.
- **The avatar** is anchored at the mound by the server for as long as a run lasts. `Bridge.play` hides the yard's interface; toasts go to `Bridge.aside` meanwhile. `CameraController.lend` keeps the controls and lets go of the camera.
- **Drawing.** `client/Trial/View` builds the arena far from the yard, only during a visit, glides between two ticks and reuses creatures; `client/Trial/Screen` is the interface and `client/Trial/Door` the card where one picks a queen.
- **Models.** `Models/Trial`: `rig` (foes, the host), `queen`, `soldier`, all moved by one `pose`; a disc under each says whose side it is on, the queen has a ring. Abilities are seven shapes in `Trial/Powers`, shown like the warnings in `Trial/Pieces` with `show(cf, k)`.
- `lune run tools/trial [runs]` lets scripted players take armies of seven ages in (`queens` after it compares the queens); run it after changing a number, and `tools/amber` after changing the pay. Pictures: the scene `trial_live` and the interface shots `trial_*`.

## The owner's console

`Screens/admin` sends `Admin(what, user id, with what)`; `AdminService` checks the sender against `game.CreatorId` (or rank 255 of the group) at every request and prints it to the server's log. `derived.admin` only decides whether the buttons show, in the HUD and in Settings. Most actions are `DevService` commands run on the chosen player's colony. A new one needs a line in its `COMMANDS` or `ACTIONS`. `TRUSTED` holds the user ids of others who may use it. Messages go through Roblox's text filter.

**Reset by username** (`reset`): `ColonyService.forget` for somebody here (kicked, and nothing of the visit is saved), a message to the other servers (`OwnerWipes`) for somebody there, `ColonyService.wipe` on the save itself for anybody else. The next visit is a first one in every way, loading screen included.

**Watching a player's screen** (`spectate`, `SpectateService`, `client/Spectate`): the watched client's `Sender` reads its whole `PlayerGui`, its camera, its pointer and the parts only it has in the yard (`Codec.personal`), and sends them 12 times a second, only what changed; the server passes them on; `Screen` builds them again for the owner, at the player's proportions. The yard itself is the owner's own. About 50 KB at first, then 4 KB a second, and nothing at all while nobody watches. A new kind of interface object or property has to be added to `Codec.classes`; a new folder of parts that only the player's client makes, to `Codec.personal`. Typed text goes out as dots. Not shown: Roblox's own menus and chat, sound, particles, and the colours by which units are friend or foe, which are the owner's.

## Sound

Avatars appear on an invisible pad at their gate (`CharacterService`); the engine places a new character only after `CharacterAdded`, so never move one in that event. The server owns the walking speed (`walk.speed`, sent as the `Walk` attribute); `SprintController` multiplies it by `Game.SPRINT` on the player's own device.

The war map (`Screens/colony`, first tab) lies on a `Tree/Canvas` like the skill tree, so dragging, pinching, the wheel and the stick work the same, with `Tree/Controls` for the buttons. Nothing on it may be turned. Places grow and shrink half as much as the ground; "YOU" at the player's base and the blue dot where the avatar stands keep their size.

"Go there" on a card of the war map (`UI/Travel`, request `Visit`) takes the avatar to any place, base or termite outpost once the tutorial is over; `Game.TRAVEL` holds the pause and the distance. The client sends only an id. `CharacterService.arrival` picks the spot: outside the ring, on a trail, looking in, the same in every sector; `travel.spec` checks that each is free, so run it after changing the yard. `Bridge.arrived` makes the camera look where the avatar looks. Every teleport refuses while the avatar is anchored, which only a run of the Ant Games does.

`SoundController` is the only code that plays anything. A game asks for its own tune with `Bridge.tune:Fire("race")` and ends it with nil; events have theirs in `PARTIES`. The Amber Rain's tune comes before all others, games and battles too, and cuts in at once. A sound with `stand` lives in `effects_more.ogg` or `effects_new.ogg` and borrows an older one until that file is there. Roblox does not say when it refuses a file, so each is tried out at the start: only what has loaded is used, the rest is stood in for and named in one line in the output. Tunes fall back the same way (`INSTEAD`, then the day's). The interface asks with `Bridge.sound:Fire(name, pitch?)` and the world with `Bridge.soundAt:Fire(name, position)`; its `CLIPS` table holds every name with its volume and how often it may repeat. A clip may borrow another's `slice` and play it as a few `notes`, like `restock`, which `Hud` rings with the Buy button (that toast has the kind `quiet`, so nothing sounds twice). Fighting near the camera builds up "heat", which starts the battle music. Effects are slices of three uploaded files (`Config/SoundMap`, written by `tools/audio/build.py`); ids live in `Config/SoundIds`, 0 = not uploaded. Uploading and licence: `docs/AUDIO.md`.

## Supercolonies

Cross-server groups. One shared document per group (`Data/GroupStore`) decides everything; `Logic/Supercolony` holds every change to it as a pure function run inside `UpdateAsync`. Profiles only remember where to look.

- Donations, trophies and quest progress wait in numbered batches in the member's profile. A batch is sealed, saved, then added to the document, which remembers the last number seen. So a crash, a retry or a second server can't lose or double one.
- Founding and joining save their intent (`op`) first; the next visit settles a crash half way.
- Servers hear about changes through MessagingService, or at the latest from a poll every 60 s.
- `Config/Supercolony.ways` lists every way to win trophies, with what the Trophies tab says about it. The rules are pure functions in `Logic/Supercolony` (`winSoldier`, `winLand`, `winBoss`), so `tools/trophies` uses the same ones. The counts live in the member's profile (`supercolony.day/won/extra/victims/places`), so a rejoin or another server changes nothing.
- Friends must not be able to trade trophies. Every rival is a purse (`VICTIM_CAP`) that fills up slowly (`VICTIM_REFILL` a day) and pays for their soldiers and their land alike; a stranger's is full. A day pays `DAY_CAP` in all, `EXTRA_CAP` of it from land and bosses, and a place pays once a day. Former members and their old group are worth nothing to each other for `PARTED` seconds (`doc.left[uid].mate`; clients see `derived.parted`).
- `Bus.conquered` tells when land was fought for: its garrison was beaten, or a holder lost it by force, with the number of soldiers they lost there. Land from a player pays at most one trophy for each of those. Land that lay open (given up, its holder gone: `territories.<id>.bare`) pays nothing until its garrison has been back.
- The weekly group quests count kills and captures from `Bus.feat`, not `Bus.metric`, so a place counts once an hour.
- Changed trophies, soldiers or land? Run `lune run tools/trophies`: a group of five active players should need two to four weeks for 1,000, a full one several days.
- `UI/TrophyHunt` reads who and what in the yard is worth trophies (`plots.<slot>.tag` and `crest`, the player's own `supercolony`), for the Trophies tab, the war map and the notices.

## Units

The server simulates at 10 Hz and sends:

`World/Sides` marks whose soldiers are whose: a disc under each one (blue = the player's own, gold = allies, red = everyone else) and a gem over the player's own. Health bars use the same colours.

- `Units` (reliable): spawns, deaths, and marks: units whose status bits changed (`UnitCodec.STATUS`: pinned, hidden, shielded, raised). On `Bus.ready`, a new client gets every live unit as spawns.
- `UnitMoves` (unreliable, 5 Hz): changed units plus a slow rotating refresh, at most `UnitCodec.MAX_MOVES` per packet.
- `UnitShots` (unreliable): attacker and target ids, for effects only. A unit that shoots itself uses its power.

Slots in packets: 1-6 = player plots, 0 = neutral defenders, 7 = event enemies.

## Wild garrisons and reinforcements

`Logic/Lineup` turns a base line-up into one of any strength, for both sides; all numbers are in `Config/Territories`. Strength is `UnitService.strength` (damage per second times health, rooted). Every wild soldier stands on a ladder of species: a stronger line-up keeps its head count, climbs the ladder and gets the rest as a `boost`, drawn bigger and dark red (`ELITE`). To give a new unit to the wild, put its id on a ladder; `lineup.spec` checks the order.

- **The Picnic** (`matches`) is measured against the strongest player's colony of the last quarter of an hour, never below its written line-up. It changes only while it stands complete with nobody near. During the fight one fallen guard is replaced every `relief` seconds, so a trickle of soldiers can't wear it down. `World.territories.picnic.guards` tells everyone what stands there.
- **Waves**: the head count is written per place, the strength is `share` of the army ordered there (allies of the attacker included, and at least three quarters of the most there has been in this siege). Against fliers, that share of the wave is swapped for species that reach them.
- Wild colonies judge a place by `TerritoryService.worth`, the war room by `Facts.odds`; both are `Lineup.worth`.
- `lune run tools/war [seeds] [stage] [place]` fights real sieges at thirteen stages of the game. Run it after changing units, barracks, unit research or these numbers. Aim: the strongest colony takes the Picnic with a mixed army in 5 to 10 minutes and several armies' worth of losses; one kind of soldier rarely manages (only Emperor Moths do).

## New-player protection
`ProtectionService` runs it, `Logic/Protection` answers questions about it on both sides, numbers are in `Game.PROTECTION`.

- **Time.** `data.protection` is seconds of play left (0 = never again). It goes down only while the player is here and past the tutorial; `TUTORIAL_MAX_PLAY` keeps anyone from hiding in the tutorial. `protectedUntil` (derived, plot, territory) is the moment it ends, 0 while the tutorial holds the clock.
- **Apart, both ways.** `sim.shielded`: soldiers and turrets of a protected colony and of other players ignore each other everywhere. Wild colonies, garrisons and bosses fight as usual (wild ones have `calm`).
- **Kept land.** `KINDS` next to the plot (home, Twig Camp, Pebble Garrison) can't be targeted or captured by others. The camp goes back to a newcomer; a garrison somebody already holds stays theirs until it is wild again.
- **No blocking.** On all other land protected soldiers are onlookers as soon as other players are there: they count for nothing in the circle. What a newcomer holds out there can be taken, and is the one place where they do fight. Their medics and drummers don't serve other colonies.
- **Ending it.** Marching on another player's land is refused unless `SendArmy`/`QueueConquest` say `true`, which the map sends after a question. That, or the badge in the HUD, ends it for good. The server never ends it as a side effect.
- **No gain.** Neither trophies nor hourly duels from or by a protected colony.
- **Afterwards.** Nobody over `BULLY` times stronger can take the front camp a player holds; everything else is open.

## Coming back to one's land

Land still goes free when its holder leaves. `LandService` remembers what flew (`data.landBack.held`, written while they play, so a crash loses nothing) and offers it once at the next visit: `derived.landBack`, the card `UI/LandBack`, shown by `LandController` after the welcome, once nothing else is going on.

- **What is free** decides `TerritoryService.unfree`: nobody's flag, nobody raising one, nobody else's soldiers there, no boss, not kept for a new player, not somebody's mound. The card says for every other place why not. What was under attack at the moment of leaving is lost: leaving is no way out of a fight.
- **How much**: at most what one can hold, and at most as many places as flew at the end of the last visit, the most valuable first.
- **Another plot, another server**: camps and garrisons belong to a sector and turn with the plot (`LandService.near`); forts, labs, wells and the Picnic are the same for everybody.
- **No gain.** `takeBack` counts as no capture: no metric, feat, trophy, egg, goal or quest, and `Bus.territoryChanged` carries `true` as its fourth argument. Whatever pays for a new flag has to look at it.
- **An end.** `Territories.BACK`: 15 minutes to answer, then it is gone; `REST` between two offers, so that hopping between servers is no use; after a week, "No thanks" or a prestige there is none. X puts it off, and the card comes back once. An offer nobody could answer waits for the next visit unless new land was taken meanwhile.
- The tip `land_free` says once, after the first place, that land goes free and can be had again.

## Bot colonies

"Wild" colonies fill free plots while a yard is quiet: three for one or two players, then one fewer per player, always leaving a plot empty. Numbers: `Config/Bots`.

- **A wild colony is a `Colony` without a player**, not a lighter object. It is in the same maps, so building, digging, hatching, fighting and capturing have no second code path. `ColonyService.addWild` makes it, with `wild = true`, an id like `wild_3`, no session, no client and nothing recorded.
- **Two registries.** `ColonyService.get`, `all` and `byId` return people only, and stay what economy, social, saving and ranking code uses. `everyone`, `resident(id)` and `bySlot` return whoever lives here, for the yard itself (units, land, armies, digs, events). Likewise `Bus.settled` / `vacating` fire for everyone, `Bus.joined` / `ready` / `leaving` / `left` / `metric` for people. In a new service, use the people's half unless it is about what stands in the yard.
- `BotService` decides how many there are, whom they leave alone and what beating them pays; `Bots/Builder` what they dig; `Bots/Warlord` where their one army goes (rest, expand, defend, raid). Buildings cost them nothing: they come on a schedule, and `Builder` tunes the soldiers to a share of the players' `UnitService.strength`.
- **Peace.** `sim.calm` holds players with new-player protection or in the tutorial. Wild soldiers neither target their land nor fight their soldiers, except on wild land those soldiers were sent to. The one army of a wild colony raids only other wild colonies; players get war parties, see below.
- **They learn** (`Raids.level`). A mound or land taken from one and a raid of it beaten give points, points give levels I to V (`ranks`: strength, colour, word): a stronger army, new tricks in big pushes, more Sugar for beating it. I and II are well below a fair fight, IV and V a hard one. The level is in the name, and `UI/WildBadge` shows it over the base (`World/HomeSigns`), on the map, in the ranking, among the neighbours and on raid cards; `Models/WildMound` grows thorns on the mound. Raids it wins take levels away. `BotService` remembers it by name for as long as the server lives, and one that was driven out is the next to move in.
- **Wiped out** (`Bots.wiped`). When a player takes the mound of a colony of level V it is removed at once and its name never returns to that server. Everybody hears who did it. Its plot stays free of wild colonies for half an hour and there is one fewer of them meanwhile; then a stranger of level I may come.
- **People come first.** `PlayerAdded` makes room before the save has loaded, and `ColonyService` evicts one itself should every plot be taken.
- On clients the plot has `wild = true` and an owner id that is not a number.
- **A wild mound is never empty** (`Bots/Keepers`, `keepers` in `Config/Bots`): Guard Ants that never leave it, 8 to 16 by level, on top of the army and outside barracks and soldier cap (`unit.keeper`). While somebody else stands there, and for 25 seconds after, no new ones come. The army stays home when an army is on its way (`Warlord.threatened`). `zone.host` lets both sides fight for the mound even under a new player's flag, whom wild ants leave alone otherwise.
- **Watch** is offered on a card whenever an army sets out for a wild mound, from whatever button (`WarController`).
- **The rival** (`RivalService`, `rival` in `Config/Bots`). After ten minutes of play somebody who never beat a wild colony gets one of those here as a rival: `derived.rival`, a card once (`EventController`), the goal `rival`. Beating it is taking its mound, for Sugar, Amber and a Pebble Mine, once in a life (`stats.rival`); everyone whose rival it was with soldiers on the mound counts. Until then `BotService.soften` keeps its army at a fifth of the player's strength, less the longer it takes, and `Bots/Keepers` puts a horde of 18 weak Guard Ants on its mound (about 1.5 times that army together): many to cut through, easy to beat. It is there only while a wild colony is: in a full server, or when the plot is needed or somebody else takes the mound, it ends without a word and another follows if there is one. The goal's `when` says "skip" meanwhile, and "side" after `PATIENCE`, so nobody is stuck on it. `Goal.fill` puts the name in.

## Bosses

Attackers sent to a wild home stay near its flag (`limits` in `Sim/Combat`): with the residents' reach they chased defenders to the barracks, the flag sank again and a fight that was won took five minutes and more.

`EventService` sizes a boss by the living soldiers of all players. A strong yard gets 60 s of its damage as health; one under `Events.boss.full` less (`Events.bossSeconds`), and weaker termite outposts, because a small army spends most of its time marching. For somebody who never won (`stats.boss`): no blow takes more than a quarter of a soldier's health (`sim.spared`), the boss tires halfway once they have hit it and falls a minute before it would leave, and the first win pays extra (`Events.firstBoss`). Everyone who dealt five seconds of their own army's damage (`Events.bossShare`; the army at its best during the fight) is paid 15 Amber, and up to 45 more by their share of its health, in full from 35% on. `derived.bossShare` shows it under the boss's bar while it is fought, the window after it says it again; who hit it too briefly hears why there is nothing. Whoever has played 25 minutes and met none (`stats.bossMet`) makes the next event a boss. `first_boss.spec` and `rival.spec` fight with real armies.

## Raids and spoils

Numbers: `Config/Raids`, and `retake` per kind of land in `Config/Territories`.

- `RaidService` has a clock for every player past the peace: one raid every 4 to 8 minutes, always on land, each fourth a big push, two at once only for strong ones, sized as a share of the victim's strength (`Raids.share`). After a loss comes a long pause and weaker raids. Not during a run in the mound; nobody offline is ever raided.
- **From the first prestige on** (`Raids.bold`) raids of wild colonies come sooner, are 15% stronger, each third is a big push, and about a third go for the player's own mound. If it falls, its taker skims `HOME_TRIBUTE` of the sales and leaves after `keep` seconds, or as soon as it is driven out. After each prestige there are ten minutes of peace.
- **A war party** consists of units with `raider = true`: they march from the mound of a wild colony and are owned by it, but belong to no barracks. Beating a colony's mound stops its parties. With no wild colony free, wild ants (`neutral`) climb out of the ground at the place instead.
- **Winning back.** The Picnic and the Stump Forts have a clock each while a player holds them. `TerritoryService.assault` spawns wild ants there, stronger after every attempt that was beaten; alone in the ring they lower the flag (`reclaim`) and the garrison returns.
- `World.raids` is what clients know. `RaidController` shows a card ("Defend!", which is the request `Defend` and sends every army with living soldiers, and "Go there") and a mark over the place; the war map lists it too.
- `SpoilsService`: beating another player's base brings Sugar for a share of the goods waiting there, capped by the winner's own income, and better sales for a while. Nothing for undefended, much weaker, allied or lately beaten bases, or for the same pair over and over. The loser gets the right to one revenge, which pays more. `Facts.spoils` says so on the map before the attack.

## The Queen's Court

Numbers: `Config/Queens`. Rules: `Logic/Court`, read by both sides. Amber can be bought, so an invite is a paid random item: the chances on screen come from `Court.chances`, the same table the server draws from, with luck and Royal Favour in it. Never change one without the other; where Roblox forbids paid random items `QueenService` refuses.

- **Royal Favour.** Every 10th invite is Epic or better, every 30th Legendary, every 90th Mythic, every 180th Secret, every 360th Divine, every 720th the Titan. Each number is a multiple of the one before, so `queens.rolls` is the only counter. On such an invite queens the player doesn't own come first within their rarity.
- **A queen who comes again** waits in `queens.pending` until `AnswerQueen` keeps or refunds her, also over a lost connection. Inviting the next one keeps her. A refund is a share of the Amber that invite cost. With every level reached it is paid at once.
- **Levels.** `queens.owned[id]` is the number of copies kept and her level, 1 to 5. `Court.modifiers` and `Court.words` give boosts and text for a level; there is no text to write by hand. Counts of slots don't grow.
- **Selling** takes one copy, for less than a refund. The last copy steps down first. `queens.met` remembers everybody who ever came: goals, challenges and badges count that, the crown and Last Ant Standing want `owned`.
- `lune run tools/queens` prints the days until the first queen of each rarity. Run it after changing chances, refunds or what Amber pays.

## Performance

- **What nobody sees does not move.** `World/Sight` answers "is this ball in view?"; soldiers, walkers, animated buildings and flags ask it before they are posed. A walker out of view is parked far away, because it walks on and its old picture must not stay behind. Things that move ask with room for their shadow. In the interface `Motion.add` effects rest while they are hidden, switched off or scrolled away: any write makes Roblox draw that whole ScreenGui again.
- **Windows open in pieces.** A screen builds what fits its height at once and hands the rest to `ctx.later`, a few jobs a frame. 3D pictures in lists exist only near the visible part (`Model3D`).
- **Slow devices** get help from `client/Pace`: after six seconds under 27 frames a second, distant creatures and interface decoration update less often and fewer soldiers are jointed. Three levels, one step at a time, back up after a while, and ever more patiently if that was too early. Nothing disappears, and phones capped at 30 are left alone. "Low detail" is the player's own switch: it also hides the yard's "Fine" parts and turns shadows off.
- **Observe narrowly.** `world.plots` changes with every building anybody places; compare what you need before redrawing.
- `lune run tools/perf` prints what a frame, a window, the server and half an hour cost; `tests/integration/perf.spec.luau` holds the budgets. Both count, so they cannot see drawing time: that needs Studio's MicroProfiler (`docs/STUDIO_CHECKLIST.md`, Speed).

## Analytics and badges

- `FunnelService` keeps the onboarding funnel. `TrackService` sends everything else: funnels with conditions polled from the save (`Config/Tracking.funnels`, highest step sent in `data.track`), the Robux shop (a run for each visit), custom events, and where each session ended. The client's `TrackController` only watches and sends one word through the `Track` remote when it changes. A new screen or tutorial step must be added to `Config/Tracking`; a test fails until it is.
- Passes are a tab of the Shop (`UI/Passes`); open one from anywhere with `Bridge.open:Fire("shop", { pass = key })`. `PassController` suggests one now and then with a card over the hotbar: what fits when and how rarely is in `Config/PassCards`, moments when it must not come in `client/Calm`. `UI/Plus` is the + beside a counter.
- `Bus.asked` tells of every request and its answer; TrackService keeps the last deed and the last trouble from it for `LastMoments`. A client controller reports with `Bridge.track:Fire("walk" | "card", text)`. In tests every product and badge id is 0 until the test sets one.
- Money: `colony:give` and `spend` fire `Bus.wallet` with the calling service, or with the `why` passed to them. Amounts are added up and sent every five minutes and on leaving. All events share one limiter below Roblox's limit.
- `BadgeService` polls `Config/Badges` against the save, so badges reach old saves; awarded ones are in `data.badges`. During the opening (see Walkthroughs) one is only noted there as `false`, because Roblox's notice covers a phone's buttons, and awarded afterwards, one every `PAUSE` seconds, also after a rejoin. `stats` also counts by kind (`capture:Picnic`, `boss:<unit>`) and Night Market purchases (`night`).
- `LaunchCheck` is run from Studio's command bar and compares ids, prices, server size and the saved map with the code.

## Design decisions (owner's answers and defaults)

- Barracks in the shop, by rarity: 2 Common, 2 Uncommon, 3 Rare, 4 Epic, 4 Legendary, 4 Mythic, 2 Secret (read from the owner's list), then our own 3 Divine and 1 Titan. A test pins this. Ten more hatch the Night Market's ants, for Amber only, and the Peacock Stage comes from the calendar only; they count for the Index like any building. Three more come from prestige.
- Robux can buy any shop building, sold out or not, as long as its research is done. Prices start in single digits; the full list is in `docs/PRODUCTS.md`.

| Topic | Decision | Source |
| --- | --- | --- |
| Capturing wild land | Clear the garrison, then hold the circle: 20 s (camp) to 150 s (Picnic), up to 1.5x faster with more soldiers. Waves of reinforcements, as heavy as the attacking army, arrive at even steps of the flag and stop it while they stand in the circle (`Config/Territories`) | Owner |
| Area damage | Spitters splash a little, bombardiers a lot; both guard outposts so that swarms of cheap soldiers melt | Owner |
| Capturing a held territory | The old flag is lowered and the new owner's flag raised | Owner |
| New-player protection | 50 minutes of play after the tutorial, both ways: home, front camp and nearest garrison are kept for the newcomer. See "New-player protection" | Owner asked for it; design ours |
| Territories after leaving | Released; on return, what nobody owns can be taken back without a fight | Owner |
| Army control | Pick a territory, "Send Army 1". Barracks are assigned to armies | Owner |
| Giving up territories | From the war room (My Land, weakest first, or a place's card). `TerritoryService.giveUp` calls that colony's armies home and bars it from the place for `Game.GIVE_UP_PAUSE`, also across a rejoin; anyone else may take it at once, but a friend of whoever gave it up gets no "capture" metric until its garrison has been back. `derived.leftLand` tells the client | Owner's request; details by default |
| Unit stats | Damage, speed and range rise along the progression curve | Owner |
| HUD, starting values | $500, 5 builders, 20 soldiers, 50 workers, 7 territories, hotbar, side buttons | Owner's screenshot |
| Home mound captured | Occupier's flag flies and skims 15% of sale income until retaken; nothing is destroyed | Default |
| Shop stock | Per player, so rare stock can't be sniped | Default |
| Market prices | Per server, shared by everyone | Default |
| Swarm visuals | One model per unit; no humanoids | Default |
| Late game | Giant insects, no machines | Default |

## Verified how

Type-checked against the Roblox API, unit- and integration-tested headlessly, models rendered with three.js. **Not yet run in Roblox Studio**: physics, real rendering, input feel, performance and DataStores need a Studio pass.

## The small games

Ant Race, Leaf Catch and Tunnel Dash, one-thumb games of about a minute at the ant mound. Who may play when, and what it earns: `Config/Minigames`.

- **Rules.** `Logic/Games/<id>`, numbers in `Config/Games/<id>`. Pure like `Logic/Trial` but in whole numbers only (a stud is 1000), so device and server cannot disagree and nothing needs correcting. Bytes: 1 left, 2 right, 4 the button.
- **Drawing.** `client/Games/<id>` builds a scene from `Models/Games`; `client/Games/Stage` does the rest for all three: ticks, controls, countdown and picture of what to do, score, banners, light, shake. All of it lives far from the yard and is gone after `stop`.
- **Tunnel Dash** is seen through a cut roof. Things are met along her whole body (`MOUTH` to `REAR`): a late hop still eats a find, and turning into the side of a rock is a bump. `dig` therefore never asks for a hop in the short gap between two rows; `minigames.spec` walks through every row to prove it. The client carves the soft earth (`Slice.from`/`to` for each column) as she bites, from pooled parts; layers and what is buried in them are in `Models/Games/Tunnel.LAYERS`. Nothing is taken away before it is behind the camera (`minigames_client.spec` checks four shapes of screen). Its light and darkness come from `Weather.lend`, which holds the yard's weather back until the game ends; a scene with `dim` gets no lamps from Stage.
- **Trying them.** `lune run tools/games [runs] [id]` for scores by skill (scripted players in `tests/support/gamers`), `tools/preview/ui/games.sh` for pictures.
- **A fourth one** needs those four files, a row in `Config/Minigames` and a scripted player.
