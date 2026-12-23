# Handoff

Read this first in a new chat, then `ARCHITECTURE.md`. The [Miro board](https://miro.com/app/board/uXjVEAV8j68=/) shows the same with the roadmap and ideas.

## What this is

A Roblox game where every player runs an ant colony in a shared yard for six. Inspired by Mini War, with original names, art, text and code. The owner tests in Roblox Studio on Windows; code is written in the cloud and arrives through GitHub and Rojo.

## Where it stands (December 23, 2026)

Pull requests 1 to 5 are merged into `research/mini-war`. Nothing is open. The game is not released; the owner wants to launch within days.

Pull request 5, the launch patch, brought:
- War: the Picnic follows the strongest colony, reinforcements follow the attacker. Six Night Market hunters, twenty queens.
- Economy: only what had diggers is dug while away, foragers need many workers, a welcome window at every return.
- "Last Ant Standing" (`Config/Trial`, `Logic/Trial`): a mound beside the Night Market opens 8 minutes in every 40. Own queen with her own ability and a copy of the army, one run per opening, at most 160 Amber a day. `/trial` opens it in Studio.
- Buildings in all four packs; star rewards on days 2 and 4 of the calendar, three of each at most.
- Quest bar that folds away, a chime on Buy after a restock, one-time tips.
- Trophies from rivals, captures and bosses (`Config/Supercolony.ways`) with a tab that explains them; a "Tell them" box when an alliance ends.
- Text that sizes itself (`UI/TextFit`), funnels, badges, a launch check.

All 511 tests passed. **Nothing of it has been confirmed in Studio or on a phone**: `STUDIO_CHECKLIST.md`, "Launch patch".

Waiting for the owner:
- Upload picture sheets 8 (queens, Night Market barracks) and 11 (two icons) and send the ids; put them in `Config/Pictures`. Until then those are drawn live (`PICTURES.md`). Uploaded sheets must not change: new pictures start a new sheet.
- Create passes, products and badges and fill in their ids (`PRODUCTS.md` has our price advice, `BADGES.md`). Release steps: `LAUNCH.md`. Afterwards: `ANALYTICS.md`.
- The trailer: `TRAILER_HANDOFF.md`, for an agent on the owner's computer.

Not finished:
- Text: on the smallest phones (667x375) long names in the leaderboard, Index and tiles and the rarity ribbons are under 8 pixels, and toasts stay on one line. The newest screens (minigame, trophies, packs) were not checked for cut text. Long shop descriptions are tiny there too. At 1920x1080 only the tutorial card was checked. `tools/preview/ui/render.mjs --check` finds it; no test does yet. Planned: a spec that every tutorial, tip, quest and name text fits its box.
- The minigame was only measured with scripted players. It raises an active player's free Amber from about 293 to 441 a day; `PER_DAY` and `pay` lower it.
- Trophies: two friends who are neither allies nor in one supercolony can still swap land for trophies, up to the 40 a day. How fast groups reach 1,000 was only estimated by hand.
- Never tried with a real controller: the challenge notice, the quest bar's buttons, the Trophies tab.
- Three Peacock Stages let a Night Market army take the Picnic in just under 5 minutes.

## How the owner likes to work

- Sends short lists while playing. Everything on a list ships in one pull request; new requests join the open one.
- Likes several agents at once to save time, and pictures of what changed.
- Has limited usage: keep simulations and repeated full test runs to a minimum, and commit often.
- Merges pull requests personally. Finish one only when all agents are done and every test passes.
- After a merge: GitHub Desktop, Fetch origin, Pull origin, with Rojo connected. Say clearly when the map command from `STUDIO_SETUP.md` is needed.
- Wants plain, short explanations. No hourly scheduled tasks.

## Look and feel

- Menus fill the middle of the screen, never all of it, and are lively: springs, shine, depth, studs here and there but not on everything.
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
- The tutorial teaches the mechanics but stays short; its button says "Skip tutorial".
- Start at your own base; sprint to cross the yard.
- Robux prices start in single digits, with many small offers.
- Never copy names, text, art or assets of Mini War.

## To watch

- The interface that is always on screen is close to its limit of 3,500 objects.
- Auto Collect owners carry half as much again, as the owner agreed. Both passes together still work best.
- The random-play test that failed once in a while was the test's own mistake and is fixed.
- A new power for a unit needs a `worth` in `Config/Units`, or the Picnic underrates armies that use it.
