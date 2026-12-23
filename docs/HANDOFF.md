# Handoff

Read this first in a new chat, then `ARCHITECTURE.md`. The [Miro board](https://miro.com/app/board/uXjVEAV8j68=/) shows the same with the roadmap and ideas.

## What this is

A Roblox game where every player runs an ant colony in a shared yard for six. Inspired by Mini War, with original names, art, text and code. The owner tests in Roblox Studio on Windows; code is written in the cloud and arrives through GitHub and Rojo.

## Where it stands (December 23, 2026)

- Merged into `research/mini-war`: pull requests 1 to 4.
- Pull request 5 (check whether it is merged), the launch patch: Picnic as strong as the best colony, reinforcements that follow the attacker, six Night Market hunters, twenty new queens, only what had diggers is dug while away, steeper worker needs, a welcome window at every return, one-time tips, funnels, badges, a launch check.
- Also in pull request 5: buildings in every pack, star rewards on days 2 and 4 of the calendar (three of each at most), a quest bar that folds away, a chime when the shop restocks, the minigame "Last Ant Standing" (own queen and a copy of the army, one run per opening, `Config/Trial`), more ways to win trophies and a tab that explains them, a box for telling an ally when an alliance ends, text that sizes itself (`UI/TextFit`).
- Open: on the smallest phones (667x375) long names in the leaderboard, Index and tiles are under 8 pixels, and there is no automatic test yet that every text fits (`tools/preview/ui/render.mjs --check` finds them by hand). The minigame's difficulty and Amber were only measured with scripted players.
- Checked by automatic tests and preview pictures. Look, feel and frame rate can only be judged in Studio: `STUDIO_CHECKLIST.md`.
- Picture sheets 1 to 7, 9 and 10 are uploaded. Sheets 8 (queens, Night Market barracks) and 11 (two icons) wait for the owner; phones draw those live until then (`PICTURES.md`).
- Release: `LAUNCH.md` is the owner's list. Prices are the owner's decision, `PRODUCTS.md` has our advice beside each. Badges: `BADGES.md`. Reading the numbers afterwards: `ANALYTICS.md`. Trailer: `TRAILER_HANDOFF.md`, for an agent on the owner's computer.
- Not done: Robux products (`PRODUCTS.md`, every id is still 0), a longer test on a real phone (the owner has tried it once), a public release.

## How the owner likes to work

- Sends short lists while playing. Everything on a list ships in one pull request; new requests join the open one.
- Likes several agents at once to save time, and pictures of what changed.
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
