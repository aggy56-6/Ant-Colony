# Handoff

Read this first in a new chat, then `ARCHITECTURE.md`. The [Miro board](https://miro.com/app/board/uXjVEAV8j68=/) shows the same with the roadmap and ideas.

## What this is

A Roblox game where every player runs an ant colony in a shared yard for six. Inspired by Mini War, with original names, art, text and code. The owner tests in Roblox Studio on Windows; code is written in the cloud and arrives through GitHub and Rojo.

## Where it stands (December 26, 2026)

Pull requests 1 to 18 are merged into `research/mini-war`. **The game is live; the ads are off until the owner clears the launch** (December 29); a trailer is under review at Roblox. **The owner has played it for hours nearly every day since the first version**, so it is well tested by hand, although nobody reported each check back.

Pull request 17 brought the owner's new Robux prices and the **new interface** (see "Interface redesign" below). Not tried in Roblox itself yet.

**Playtest of December 31, 2026** (six simulated children and teenagers; fixes on the same branch, `tests/integration/playtest.spec`): every dialog can be left; buildings are "removed", with Keep as the bright button; an empty Sell window leads to the goods; a boss says where it is and sends the army at a press; cards wait for each other; Amber and Sugar explain themselves; a boost stands in the sum of a sale and on the main screen; placing says what is in the way and More Land is picked from above; far too strong places ask once; a siege of a wild mound no longer drags on (a real bug); missing workers are named before a forager is bought; Learn says what and how much. A last tester ("Leo") the same day: on a phone buildings are placed and moved from above like More Land, start on a free spot, and a blocked Place button becomes "Free spot"; closing the welcome card takes its goods too; whoever is driven out of a wild mound gets the army back instead of marching on the next level; a watched fight says who is winning; "Get more soldiers" and the like open the section; labels keep clear of the goal, the boss and the gifts. With a mouse or a controller the view while placing is still the avatar's. **For the owner to decide**: what happens to land when a player leaves, collecting by hand, the "thumbs up" line of the group gift, Buy and Sell only leading to the stall. Seen in rendered pictures, not in Roblox itself.

Pull request 16 answers the first live feedback (details in `ARCHITECTURE.md`):
- **Goal**: new players said the game was fun but they did not know the goal. The tutorial says it first and last, the goal bar says what and why and pays by itself, Prestige is a main button with its progress, its window has one simple page.
- **Screen**: four menus and "Help & More" (`UI/More`), at most two pills and one card on phones.
- **War**: a big Attack button that picks the target (`UI/March`), an Attack prompt at every place (`AttackController`), Watch from above with spells (`WatchController`). The tutorial's first fight is watched. The first camp's flag goes up faster (`Territories.FIRST_FLAG`).
- **Market**: a bowl around the arrival spot, with a pass booth. Buy, Sell and the moon teleport and open nothing; whatever leads to a stall uses `Market.lead`. Yards saved before `VERSION` 8 get the new market at boot.
- **Luck**: a promised better forager (4 restocks, 8 after the first prestige), much stronger prestige luck, a stronger well. By simulation at prestige 10: Titans 1.4 to 2 an hour, Primordia 1 to 1.6% of invites; the first prestige takes about 8.5 h.
- **Balance**: Sugar packs a third to half of before, Amber Rain 10 to 28 by skill, the first five chambers a quarter to a third fewer workers.
- **Stash**: sorted by kind; every finished building stands at once when placed again (`data.dug`, `DATA_VERSION` 4); selling something dear asks first (`UI/Selling`).
- Fifteen of twenty badges have their ids.

**Numbers to compare with** (December 25, 143 new players, old version): 69% made a first sale; 64 watched the first fight and 46 stayed to its end; 12 of 52 who took a place took a fort; 24 of 46 claimed a first goal (the step now means "reached it"); 12 of 54 played 30 minutes. Ads: 11.55 credits, 115 plays, 0.10 a play; best 0.076 (06:25AM), worst 0.171 (06:29AM, now switched off). On December 26: 12.35 credits, 37.9k views, 128 plays, 0.096 a play; 06:25AM 0.075, 06:32AM 0.078, 06:31AM 0.111. Later on December 26 (178 new players in all, data until 1:00 AM, so from before pull request 16 was merged at 1:14 AM): 75% sold, 52% sent an army, 38% took the camp, 32% bought a building, 14% learned a skill (57 to 25, the largest drop), 13% stayed 10 minutes. Ads: 13.93 credits, 41.7k views, 658 clicks, 157 plays, 0.089 a play; 06:25AM 0.067, 06:32AM 0.076, 06:31AM 0.099.

**Changed because of these numbers** (pull request 17; compare after about 100 new players on it): "Learn a skill" is the first goal after the tutorial and pays 10 Amber, its skill Brisk Foragers costs 400 Sugar and 10 s instead of 5,000 and 30 s, and Skills is on the screen from then on (`Goals`, `Facts.MEET`). The first camp sends no second wave and its flag goes up three times as fast, so the watched fight takes about 18 s instead of 32 (`TerritoryService`, `FIRST_FLAG`). The same pull request brings the new interface, so a change in the numbers can come from either.

**Pull request 18** answers what the owner found when playing 17, and can move the same numbers: the main screen is cards instead of bars (menus left, land and auto buttons stacked right, an amber goods card); the Attack button leads a new colony to its own camp, then its own garrison, and stays within `NEARBY` for its first `NEW` places (`UI/March`); after a lost attack "Keep attacking or retreat?" only comes where the place is "Too strong for you"; the garrison lesson has a Watch button, and watching shows the army's count; waves about 15% weaker; wishes are shorter the closer one is to the price (`Stock.wishLength`); land in More Land is bought with one tap. **Workers**: foragers from Uncommon on want more (up to 1,900), larger chambers cost about twice as much, the Crowd skills raise the cap further, and colonies from before get the chambers they lack once (`claims.housing2`). `tests/support/contrast.luau` finds dark text on dark ground.

**The pull request after 18**: Attack sends every army that is not fighting, guards too (`March.free`); better chambers and barracks are promised like better foragers (`Stock.kinds`); coins of the wishing well cost about 30% less Sugar and 4 Amber; the main screen makes room for Roblox's taller chat; from the first prestige on wild colonies raid more often, harder, and the player's own mound too (`Raids.bold`). Icon 4 of `docs/icons/round-2` is the owner's choice.

**The rebalance of December 27** (same pull request), after 490 new players: 143 of 466 who saw "place your first building" never did, 40 of 139 left during the first fight, 77 of 114 never learned a skill. The first 178 of them played until 1 AM on December 26, before pull request 16; pull request 18 went live that day at 8:21 AM. So the worse numbers of the later 312 can come from the newer versions, from the ads' cheaper clicks, or both; not known. The owner's brief: nobody plays longer than two hours, most 30 to 40 minutes; more luck; the shop keeps up with the player's level, less strongly than the first version did.
- **Pace** (bots, before to after): first Rare forager 26-37 to 14-20 min, Epic 1.6-3.5 h to 32-42 min, Legendary 4-4.5 h to about 2 h, first prestige 8-10 h to about 2 h. Up to Mythic buildings are cheaper and dug several times faster, skills up to 50M learned in half the time or less, chambers from Uncommon on house a third more.
- **Shop**: restocks every 3 minutes, base luck 1.5, own level more often on the shelves (`Rarity.level`), what can be paid for within ten minutes comes first, Secret and better per hour about as before or slightly more often.
- **Prestige** needs 200M, 2.5B, 20B, 70B, 300B, 5T, then as before from the eighth on.
- **Tutorial**: about 31 s instead of 60 and 14 presses (simulated). Every building is in the hand by itself with one Build! button, a tap anywhere builds, no question cards, the first fight takes 12 s. The cards left out count as passed in the FirstMinutes funnel.
- **December 28**: the owner found that on a phone the tools, Attack, Run and others make their sound and do nothing. `UI/Tap` (one tap arriving twice) did not cure it. Cause: the dark rim of those buttons was `Active`, and on touch screens an Active frame inside a button takes its taps ("Nothing inside a button is `Active`" in `ARCHITECTURE.md`). Fixed; still to be confirmed on a real phone. The owner also wants the tutorial a little slower and not to be tapped through: only Build! builds, big buttons wait a moment, one card about the camp is back, the first soldiers hatch one by one with a bar, and the first camp sends its reinforcements, explained on the card.
- **Main screen out of the way** (December 28, the owner's wish; `UI_PLAN.md`, "The main screen"): no cards on phones, one slim column at each side, Buy / My Mound / Sell in Roblox's own row, a one-line goal. It covers about half of what it did on a phone on its side. The same screen has a layout for a phone held upright. Seen only in rendered pictures so far; to be tried on a real phone.
- **Phones held upright, and a tutorial that keeps out of the way** (December 29; `ARCHITECTURE.md`, `UI_PLAN.md`): every window, dialog, film and Ant Game has an upright layout, and the phone may be turned at any time. The tutorial card is a slim strip where the view matters, the first fight is in clear sight, and badges, gifts and news wait for the first lesson to end. Simulated only: turning, the notch, the thumbstick and how the 3D games look upright need a real phone.
- **First two hours** (December 28; `ARCHITECTURE.md`, "The first two hours"): first skill paid for and shown right after the tutorial, a queen egg for the second place, an Uncommon in the first delivery, "Next: ..." in the goal bar, tips about tomorrow's prize and prestige, a mound that grows, a rival colony (only when a wild colony stands in the server), a first boss that beginners can beat, four small luck skills. The owner finds cheers for pressing tutorial buttons cheesy: keep celebrations for real wins.
- **Away, the ants are slow** (December 28, the owner's wish): the room for goods is as before, but takes four hours to fill instead of about twenty minutes. Who has both Auto passes still earns at full speed for two hours, since that is what they paid for.
- **First playtest of that** (December 28, on a PC): the rival's mound was empty and its late ants did not fight, fixed with a horde that always stays there; Sugar came too easily with gifts and Ant Games (4M in 5 minutes for the owner), so prizes now grow with the time played and the first group gift holds an Aphid Ranch instead of a Pebble Mine and 15 minutes of Double Sugar instead of 30. An eager simulated player (`tools/early`) went from 0.5-0.8M earned at 8 minutes to 0.2M, and from 10-12M at 30 minutes to 5-8M.
- **Ads of December 29 and 30** (pull request 23 was live; 24 came after): 204 new players, 95% placed a forager, 89% sold, 70% took the camp, 50% learned a skill, 21% played 10 minutes (until December 26: 70, 50, 27, 8 and 7%). FirstHour: 142 finished the tutorial, 101 learned a skill, **30 took a second place**, 25 played 30 minutes, 14 an hour. Ads: 20 credits, 223 plays, 35.2 h, 0.57 credits an hour played. By thumbnail (clicks, credits a play, credits an hour): +2/s 2.8%, 0.061, 0.57; Grow your colony 2.6%, 0.091, 0.41; Ant War 2.2%, 0.098, 0.71; Attack 1.9%, 0.143, 0.68.
- **Changed because of it**: the second place wanted an army about ten times as strong as the one from the tutorial (669 against 71). The first fort is now a beginner's fight and comes right after the first skill. Compare second_place in FirstHour (30 of 101).
- **Play gifts** (`Config/PlayGifts`): eight a day for minutes played, from 3 minutes to 2 hours. Details of both in `ARCHITECTURE.md`. Events every 13 minutes instead of 18.

- **After six playtesters** (December 31): land that went free while one was away is offered back on return (one card, no fight, no prizes); bosses pay by damage done and show the share (15 Amber for helping, up to 45 more; two equal armies get 60 each as before, six together 216 instead of 180); the lesson about room gives a free Granary, usually between minutes 6 and 20. Details in `ARCHITECTURE.md`. Not tried in Roblox itself yet.

**Open with the owner**: whether later prestiges should cost more (ten take about 100 h by simulation; eight took 112 h before); black shapes of prestige buildings in each base as an idea; whether the repeatable packs should cost more, now that single buildings do (Forager and Digger Pack 19 with a Rare worth 49 inside, Mega Pack 79 with a Legendary worth 199). Not tried in Roblox itself yet: the bowl, solid mounds, pinch and gamepad while watching, the loading screen on a weak phone.

Pull request 15 brought: plain words in every description; two silhouette loading screens with a drawn "Build an Ant Colony" logo that is the loading bar (tunnel on the first join, moonlight when the Night Market is open); the Army button right after the tutorial, a "Keep attacking or retreat?" card after a lost early attack and lessons about waves (`Config/WarLessons`); **Power** on the yard's leaderboard, in the tutorial and as the key to the Ant Games (500, `Config/Minigames`).

Pull request 13 brought 29 of the 31 Robux product ids (the last two came in the next one), the Owner button and thumbnails, and removed Full Shelves.

The pull request after 13 brings: the **wishing well** beside the shop (`Config/Well`), prestige on every leaderboard, a Teleport card and sounds for the group gift, bites of the helper ants in Last Ant Standing, race rivals that stay within reach (`near`, `wait`, `hurry` in `Config/Games/ant_race`), "super workers" instead of "majors", a token icon in the Amber Rain, save version 3 (Mythics that had been guessed into the permanent stash become ordinary), lists that write down their own length (`Ui.scroll`), about 15% more workers wanted by every forager after the first Commons, and larger small print (`Ui.room` now also counts on computers, at 17 pixels; `reading.spec` checks 1920x1080). **Publish the save change before anyone can buy with Robux**: it cannot tell a bought Mythic from a guessed one.

Pull request 12 brought (details in `ARCHITECTURE.md`):
- **Prestige roadmap** (`Config/Prestige.NEEDS`, `ROADMAP`): ten levels from 5B to 25 Quadrillion Sugar, about 140 h of play in all by simulation, each with a reward of its own: seven buildings nobody else has (`Config/Rebirths`) and queen eggs (`Config/Eggs`: Silver = Rare or better, Golden = Epic, Diamond = Legendary). A film plays (`World/PrestigeFilm`). `/prestige` and `/egg golden` in Studio.
- **Permanent stash** (`Logic/Permanent`, `UI/KeepPicker`): a tab in the Stash. One building may be picked at each prestige; what was built once stands at once.
- **Shop**: Legendary and better come one at a time and rarely, whatever the player's tier; luck multiplies their chance up to a limit (`lune run tools/stock`). A better forager one can pay for comes within 20 minutes before the first prestige.
- **Ant Games**: Last Ant Standing needs a queen; the other three share one rest of 25 minutes. The wheel gives more Sugar and Amber, half as many buildings. The race's other ants keep up.
- **Amber Rain**: an amber sky and fog, its own tune over all others, 110 seconds.
- **Wild colonies**: levels I to III are weaker, IV and V as before. A badge shows the level everywhere (`UI/WildBadge`).
- "YOUR COLONY WORKS OFFLINE" around Roblox's own menu (`OfflineController`), Defend sends every army, smaller circles on the yard map, the Mutation Pool explains itself, a new keeper for the group's gift.
- The group's id is set. Codes: `CODES.md`.

Pull request 10 brought (details in `ARCHITECTURE.md`):
- **Prestige** (`Config/Prestige`, `PrestigeService`, `Data/Rebirth`): start over for lasting boosts. Skills, queens, Amber and everything paid for or given stay. Each level multiplies shop luck by 1.5 and queen luck by 1.56, shown in percent. `/prestige` in Studio. New saved fields need a line in `Rebirth.fate`; new gifts of buildings pass `gift = true` to `BuildingService.addItem`.
- **Spells** (`Config/Spells`, `SpellService`, `SpellController`): one for each queen, 4 minutes of rest for all together.
- **Amber Rain** (`Config/Rain`, `RainService`, `World/AmberRain`): tokens for the whole yard, at most 28 Amber for a player, 12 to 19 for most.
- Events, bosses and the Night Market have a big popup (`EventController`). Raids and their notices wait for lessons; every lesson has a `goal`, and a spec plays all of them on a poor and a rich save.
- Wild colonies and wild ants never attack a home (since changed: from the first prestige on they do). One raid every 4 to 8 minutes, on land only. A level V colony that is beaten is gone from that server; its plot stays empty for 30 minutes.
- N diggers on one site work N times as fast, without a limit.
- The yard map drags and zooms like Skills. Move mode shows names, rarities and types.
- A Passes tab in the shop, cards that suggest a fitting pass now and then, + buttons beside Sugar and Amber, Night Shift doubles offline storage. All passes and five badges have their ids.
- Benefits for Roblox Plus and Premium members, and a gift beside the gate for members of the Roblox group.
- Funnels for the first hour and the passes, and what a player last ran into before quitting: `ANALYTICS.md`.
- A sound file that fails to load is replaced by stand-ins, and Studio's Output names it.

Before that, pull request 7 brought:
- First minutes: a new loading picture (at least 4.6 s), a film that flows into the tutorial, a darkened screen with a hole round the thing to press, lessons by doing (a forager stands still until a chamber is built, three-card questions), menus that arrive in groups. Three playtesters were simulated; the main findings are fixed.
- Coming back: the welcome was sent before the interface existed and was lost, and nobody who had not finished the tutorial got one. It is state now (`derived.away`) and waits for Claim.
- One limit per kind of goods for the whole colony: carried, in foragers and in granaries together. Foragers stop there. Claiming empties everything into the inventory. The Night Shift pass (not on sale yet) has a new effect.
- Queens: new odds, a guarantee ("Royal Favour"), refund or keep a second copy (levels), selling, stronger boosts. `lune run tools/queens`.
- New player protection (`ProtectionService`): 50 minutes of play, both ways. `/shield 10`, `/shield off` in Studio.
- "Go there" on every place and base of the field map.
- Clicks on empty spots of any window went through to the shade and closed it (seen in the research tree). Fixed and tested in `clicks.spec`.
- Counters say how many are free; up to three Digger Dens. `reading.spec` checks that every text can be read at 667x375; `tools/readable` does all sizes.
- Trophies: 15 from each rival, then 3 a day, 20 a day in all; land pays only if it was defended. `lune run tools/trophies`.
- Walkthroughs (`Config/Walkthroughs`, `WalkController`): 15 short lessons offered at a quiet moment, also in Settings > Help. The queen lesson leads from Royal Court (25K Sugar, 2 min) over a free Queen's Court to a crowned first queen. Plain words: Skills, Army, Move, Craft, clan.
- Workers: Rare and higher foragers need many more, chambers are worth buying at every stage; old saves get fitting chambers once.
- Shop: stock follows the player's tier, guaranteed rarities, one wish (`Logic/Stock`). Five good-time events (`/event digging|lucky|helpers|sugar|shower`).
- Ant Games at the mound: Last Ant Standing, Ant Race, Leaf Catch, Tunnel Dash, each with a cooldown that also runs offline; a prize wheel by score, its buildings by the player's tier (`/games` in Studio).
- Raids by wild ants, bots that evolve when beaten, the Picnic is fought for again, beating a player's base pays (`/bots raid`, `/bots push`).
- Kind tags, farm labels from far away, a glow on nearly full farms, room for Roblox's chat.
- Amber Seep: 10 Amber every 30 minutes of play, 40 while away, two at most.
- Music for the Ant Games, the good-time events and bosses, and 23 new effects, made with ElevenLabs. The owner uploaded them; the ids are in `SoundIds`. Nobody has listened to them in the game yet.
- An owner console (the red Owner button beside the menus, or Settings > Owner console): gifts, events, raids, messages to one or all servers, kick, ban, watching a player's screen, resetting anybody by username. `AdminService` checks every request against the owner of the game on Roblox; in Studio everybody may use it.
- The changelog for testers: `docs/changelogs/2026-12-24.md`.

**The newest parts, pull requests 10 and 12, have not been confirmed one by one in Studio or on a phone**: `STUDIO_CHECKLIST.md`.

Waiting for the owner:
- Sound: `effects_more` and the newer music stay silent in the game although their ids are in. Probably a missing permission on Roblox: steps in `AUDIO.md`. `effects_new.ogg` is uploaded.
- Pictures: all twelve sheets are uploaded. Look once at the queens on a phone: no black boxes. The sheets must not change (`PICTURES.md`).
- Ads: the plan and the budget are in `ADS.md`.
- Create the last five badges and fill in their ids (`PRODUCTS.md` has our price advice, `BADGES.md`). Release steps: `LAUNCH.md`. Afterwards: `ANALYTICS.md`.
- The trailer: `TRAILER_HANDOFF.md`, for an agent on the owner's computer.

Not finished:
- The Ant Games, raids and worker numbers were measured with scripted players only. Free Amber was estimated at about 530 a day for an active player before the Seep was doubled, so with two Seeps nearer 690. `tools/amber` was not run on the merged game.
- Of the 15 walkthroughs only the queen's was played to its end by a test. Where Roblox forbids paid random items she can't be invited, so that lesson isn't offered there.
- Pace of queens and trophies comes from simulations with assumed play times (the tools print them). A casual player may need 16 months for Primordia.
- An army of Night Market moths alone takes the Picnic in about 3 minutes.
- Never tried with a real controller: the tutorial's darkened screen, the field map's "Go there", the challenge notice, the quest bar's buttons, the Trophies tab.
- Turning a phone while the field map is open forgets the selected place.

## Interface redesign

The owner found that the interface looked like every other Roblox game and asked for one in the manner of the loading screen: blocky, no ovals, blunt, not crowded on phones, nothing that looks made by AI. From three drafts (`docs/ui-drafts`, Miro frame 7) a mix was chosen on December 26 and built:
- **Tunnel** for whatever runs the colony: the main screen, prestige, quests, skills, the yard, settings.
- **Underground** for whatever sells something: shop, Robux shop, Night Market, selling, crafting.
- **Matchbox** for what is collected or won: queens, index, daily rewards, games, reveals. It keeps the menus from looking all the same.

Rules and pieces: `docs/UI_PLAN.md`. Settled: buildings and queens keep their real 3D models (viewports on computers, pictures on phones); flat icons only for menus and currencies; the middle of the main screen stays clear. Nothing of it needs an upload. The drafts themselves: `tools/preview/drafts`.

New thumbnails in the same style: `docs/thumbnails/round-6`.

## How the owner likes to work

- Sends short lists while playing. Everything on a list ships in one pull request; new requests join the open one.
- Likes several agents at once to save time, and pictures of what changed.
- Implementation comes before long simulations and test runs; keep those short. Commit often, usage limits can stop all agents at once.
- Merges pull requests personally. Finish one only when all agents are done and every test passes.
- After a merge: GitHub Desktop, Fetch origin, Pull origin, with Rojo connected. Say clearly when the map command from `STUDIO_SETUP.md` is needed.
- Wants plain, short explanations. No hourly scheduled tasks.

## Look and feel

- Menus fill the middle of the screen on computers and all of it on phones. Lively, never plain dark; rarity is visible everywhere (`docs/UI_PLAN.md`).
- Nothing may be in the way: small see-through notices, few cards on screen, buttons grouped at the edges.
- Phone and controller matter as much as the computer.
- Ants are blocky but finely jointed, with a real walk. All models are built in code. No flickering faces. At most 10,000 parts in the yard.
- Night looks like night. Shopkeepers are alive. Bases have ants walking and working in them.
- Music in the spirit of Bee Swarm Simulator; every action has a sound.
- Thumbnails like the first two of round one: one big face, few words, strong contrast.

## Game rules the owner asked for

- Players must feel why workers matter: no workers, no goods.
- Goods are collected and sold by hand, so that Auto Collect and Auto Sell are worth buying.
- Every forager lets you carry a set amount of its goods, so everyone has to sell now and then. Granaries are limited too, and storage research is worth buying.
- Every building with a range has a square range, shown on hover.
- Outposts are hard: area attacks, long captures, waves of reinforcements. Wave size follows the difficulty, wave strength the attacking army.
- The Picnic follows the strongest colony in the server: just barely beatable to nearly impossible for that colony (`Territories` `matches`, measured with `lune run tools/war`).
- Night Market ants have a power nobody else has, and stay worth buying to the end.
- While a player is away only buildings that already had diggers are finished; the queue waits.
- Foragers need many workers: 15 and more from Epic on.
- Hidden conveniences are taught once, briefly, when they help. A returning player is always welcomed with what was earned.
- It is always clear which base and which ants are yours.
- The tutorial teaches by doing, darkens the screen to show where to press, and can't be clicked through; its button says "Skip tutorial". Players must understand foragers, chambers and barracks.
- Nobody should need several trips to empty their base: what lies there never exceeds what one can carry.
- Even the rarest queen must be within reach of a dedicated player in under a year.
- New players are protected.
- Start at your own base; sprint to cross the yard.
- Robux prices start in single digits, with many small offers.
- Never copy names, text, art or assets of Mini War.

## To watch

- The interface that is always on screen is close to its limit of 3,500 objects.
- Auto Collect owners carry half as much again, as the owner agreed. Both passes together still work best.
- The random-play test that failed once in a while was the test's own mistake and is fixed.
- A new power for a unit needs a `worth` in `Config/Units`, or the Picnic underrates armies that use it.
