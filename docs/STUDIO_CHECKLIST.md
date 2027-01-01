# First time in Studio

Everything so far was tested without the real engine. Go in this order. For anything that looks wrong, send a screenshot, the red lines from the Output window, and the step number.

**Open it**
1. Follow `docs/STUDIO_SETUP.md` up to the map command. Good: no errors, and the yard stands in Workspace > World.
2. Turn on Game Settings > Security > *Enable Studio Access to API Services*. Saves need both.
   Also look at StarterGui > ScreenOrientation: it has to say Sensor. If it does not, set it and publish.
3. Press Play. Good: the loading screen stays about five seconds and can be read (Forage, Sell, Grow, Conquer), then melts into the opening film (7 seconds: the Picnic, a flight over the yard, down to your mound). The film ends behind your avatar without a jump, the bars leave and the first card comes up; Output has no red lines. Press Play again and skip it halfway: the bars close and open again at your mound, never a hard cut. To see it again after that, type `/fresh` in the chat and rejoin.

**First five minutes**
   After your first haul a slim strip at the edge shows your goods and what they are worth. It sells nothing: the Sell button at the top takes you to the market, where the window opens on arrival. The tutorial darkens everything but the thing to press, and asks two questions with three cards to choose from.
   Your avatar's face, "YOUR BASE" and your name should stand over your base, seen from the gate and from the far side of the yard, and disappear once you walk into the middle of it. (In a local two-player test the made-up players have no picture, only their initial.)
4. Do only what is lit, with the sound off. Good: the hole in the dark sits exactly on the button, also beside a phone's notch and while a window slides in, with no bright lines between the dark plates; a press on the dark does nothing; around a building you can still walk. Your first forager stands still until the Egg Chamber is up, then ants start to work. With a controller A always presses what is lit, and holding A fills the last button. Skip asks "Really skip?". The tutorial takes three to four minutes and you never wonder "now what?". Report: every moment you did, and the words on the card at the time.
5. Stand by a forager. Good: its panel shows its name and a bar filling from left to right; nothing is taken by walking past; E (or a tap) empties it and the goods fly to you.
   Walk to the edge of your land. Good: a "Buy Land" sign with a price stands there; More Land at the right shows every patch for sale.
   Place, turn and move a building. Good: your other buildings have a thin outline in their rarity's colour, gone when you stop;
   point at a building and press F (move), C (stash) or X (sell: a cheap one wants X twice, a dear one asks in a window); and sell a spare one at the merchant's Buildings tab. Good: each acts on the building named; the ghost follows the mouse, green where it fits and red where it doesn't.
6. Hold Shift while walking. Good: you speed up at once and the view widens a little. On a phone: the Run button sits left of the jump button and does not touch it. Then reset the avatar (Esc > Reset). Good: you come back at your own gate, and the labels over buildings and flags are still there afterwards. Report: any that vanish.
7. Click every kind of button once and listen. Good: each makes a sound, music plays, and it changes when a boss arrives. Report: silent ones, red "Failed to load sound" lines (then add the game under the sound's Permissions on create.roblox.com), and any that are too loud or get annoying.
8. Walk to the Market Log, the Picnic and another plot. Good: no flickering ground, no holes, stalls answer to E.
   Open the Swarm map, pick a far place and press Go there; then somebody's base, then your own (Go home). Good: a short dark moment with the place's name, then you stand on solid ground just outside it, with the camera behind you looking at it, and nothing pops in late. Once more from the War Table's overhead view, on a phone and with a controller. Report: a camera that looks the wrong way, or falling through the ground.
9. Send Army 1 to the Twig Camp. Good: soldiers walk smoothly, the ring fills, one more guard climbs out of the ground and stops it until your army beats it, and your flag goes up. Later, at a Dew Well or Stump Fort: bombardiers hit whole groups, and three waves come with a warning and a horn.
10. Stop, press Play again. Good: your colony is as you left it, and if you were away a minute or more, a "Welcome back!" window.

**Late game.** Type `/dev` in the chat (its button is at the top left) for the Studio cheats, such as `/sugar 5m`, `/land`, `/learn`.
11. `/item war_table`, place it, and use Overhead in the War Room. Good: you can pan, zoom and click flags. Q brings you back.
12. `/event mantis`. Good: the light changes, the boss appears, and everything goes back to normal after `/event stop`.
13. `/bots 3`, then watch a neighbouring plot for two minutes. Good: a "Wild ... Colony" digs, hatches ants and takes the camp in front of it. `/bots raid` ends your protection, so one may come for your land after some minutes. `/bots 0` leaves bare soil and no stray ants or flags; `/bots auto` goes back to normal.

**Workers, night and notices** (save the map again first, see `docs/STUDIO_SETUP.md`: the Picnic and the shopkeepers changed)
- Build foragers until workers run out. Good: a fuller crew shows more ants (ten at most), and one without workers stands still and makes nothing.
- Point at a Granary, then at a Forage Marker. Good: a gold square, and gold frames round what it helps. Collect the Granary by hand.
- Place something. Good: every building stands on a tile in its rarity colour. Report: if the outlines are too strong or too weak.
- Tap a building being dug and press "All diggers here", then again. Good: all diggers go there, then spread out.
- Queue three researches. Good: the next starts by itself and is paid only then; "Waiting for Sugar" shows when you can't afford it.
- Drag, flick and zoom the skill tree (Skills) with the mouse, on a phone (one finger, two fingers) and with a controller (right stick, triggers). Good: it glides like a map, never opens a chamber by accident, a tap always does, and the yard behind it stays still. Report: anything sticking out over the window's edge, gaps in the pointed chambers, or a hitch while dragging.
- Wait for the Night Market. Good: it gets dark, the moth spirals down, the sign counts down from 20 minutes; when it ends the moth flies off and day returns. Report: if the night is too dark or too bright, with a screenshot of your mound.
- Watch the notices. Good: small, see-through, and never wide or blocky for a moment.

**Limits, land, sides and amber** (pull request 4; no need to save the map again)
- Keep collecting from one Crumb Pile without selling. Good: it stops at 360 Crumbs, a notice says so, and the stash card turns orange, then red. A second pile makes it 720.
- On a phone, after the picture ids are filled in (`docs/PICTURES.md`): icons are sharp everywhere. At night the ground and your avatar are easy to see.
- War Room > My Land > give up a place. Good: it asks first, the flag goes, and you can take it back only after 5 minutes.
- Press C on a building that is still being dug. Good: it goes back to your items; after about a minute of digging it asks first.
- Fight beside another colony. Good: blue discs are yours, gold are allies, red are enemies. Report: if they are too strong or too weak on grass.
- Look at the leaderboard and hover over the worth card. Good: medals, avatars, and the number stays in place.
- Open Quests. Good: three hourly quests with a countdown, and challenges to claim. Amber pieces appear on your land now and then; walk over one.

**Launch patch** (pull request 5; the map does not have to be saved again for it)

- [ ] Tutorial and menus in a small and a big window: no sentence is cut off
- [ ] Ant Games: go to the mound, press Play; `/games` makes all of them ready. The menu, each game with keyboard, thumbstick and controller, the wheel turning (round, its letters upright at the top, ticking), the prize in the Stash, "Ready in" afterwards, also after rejoining
- [ ] Last Ant Standing from that menu: locked without a queen, with one the queen is always visible, the Amber arrives
- [ ] The Buy button's chime after a restock is pleasant; the quest bar folds and unfolds
- [ ] Trophies tab with two supercolonies in one yard; ending an alliance with and without telling
- [ ] War map with two supercolonies in one yard (two test clients). A rival's place says "Up to 4 trophies if defended": take it while their army stands there and trophies come, take it empty and none do
- `/sugar 5m`, `/learn`, place strong barracks, then open War Room > The Picnic. Good: its guards are bigger species than before, elite ones dark red, and the card compares your power with theirs. Send everything: it is a long, close fight, and guards never change in the middle of it.
- Send a strong army to a Twig Camp. Good: two heavy helpers climb out of the ground with a horn and a shake. Report: if it is too easy or no fun.
- `/amber 9000`, wait for the Night Market or use `/item bolas_den`, `ambush_log`, `vampire_roost`, `jewel_spire`, `acid_crypt`, `eclipse_hall`. Good: you can see each power in a fight (webs, a hidden bug, healing, risen enemies, acid, a shield). Report: any you can't make out.
- Queue four buildings, leave for a minute and come back. Good: only those with diggers went on, and the window says how many start now. Rejoin at once. Good: the window opens then too.
- Open Queens, tap several, roll one, crown one. Good: each moves in her own way, and the crowned one stands at your Queen's Court, also for a second player. Report: FPS beside her.

**Queens** (Royal Favour, levels, selling)
- `/amber 9000`, then invite queens until one comes again. Good: the reveal asks "Keep her" or "Refund", also with a controller (A never invites a second one behind it). Leave at that question and rejoin. Good: a "!" on Queens, and the question waits in the Invite tab.
- Look at the bars of Royal Favour. Good: "Epic in 3" counts down with every invite, and on the last one the chances below show only Epic and better.
- My Queens: keep a copy, crown her, sell one. Good: the dots and her boosts go up and down, a rare or last one asks first, and the crowned one leaves her court when the last copy is sold.

**Tips**
- On a phone, tap the label over a forager, also one some way off. Good: it empties at once, no card opens, and the label is easy to hit. Report: labels that cover each other.
- After the tutorial, open a forager's card three times and close it. Good: a small tip comes up after a few seconds with an arrow over a forager; it goes away with a tap, by itself, or with a cheer once you do it. Settings > Tips lists all of them for your device.

**Robux** (after filling in ids, see `docs/PRODUCTS.md`; Studio purchases are free tests)
- Buy a boost, a Sugar pack and a sold-out building. Good: each arrives within a few seconds and the boost counts down at the bottom left.
- Prices should show the Robux sign, not an empty box.

**Two players**
14. Test tab > Clients and Servers > *2 players* > Start. Good: each sees the other's buildings and soldiers. Try an alliance, then an attack.
- New-player protection, with 2 players: type `/shield 10` on one and `/shield off` on the other. Good: the first has a shield with minutes above the Amber, a small shield on the face over the base and see-through domes over the camp and garrison; the other is told "New here: safe for ..." when attacking there; both armies at one wild camp ignore each other. Attack the other from the protected one. Good: it asks first, then shield and domes go. Report: domes that are too bright.

**Phone and controller**
15. Test > Device > pick a phone, then Play. Good: the thumbstick works in the empty space beside the left buttons, the jump button is not covered, and nothing sits under the notch.
16. On the phone, drag a ghost and use Overhead. Good: dragging moves only the ghost or the view, never the avatar.
17. With a controller: DPad up opens the shop, the stick moves between buttons, B closes. Report: anywhere you get stuck.

**Speed**
Measure in a busy yard: `/dev`, then `/sugar 5m`, `/land`, `/bots 3`, place about 30 buildings, send Army 1 to the Picnic. Close other programs. The first Play after opening Studio is always slower, so use the second one.
18. Press Ctrl+Shift+F5 for the FPS line (Shift+F5 in the Roblox app). Look at (a) your mound, (b) the Picnic during the fight, (c) the Overhead view, ten seconds each. Good: 60 on a computer, never under 45. Report: the three numbers.
19. Press Ctrl+F6 for the MicroProfiler, Ctrl+P to pause it, and click a normal bar at the top. Good: under 16 ms in all three places. Report: a screenshot with the widest bars readable. `PreRender` is our creatures, `Render` and `Gpu` are drawing.
20. Press Ctrl+Shift+F2 for the render numbers. Good: under about 1,000 draw calls at your mound. Report: draw calls and triangles.
21. Open the Shop and click through all its tabs, then scroll to the bottom fast. Good: no visible hitch when it opens, and no empty cards while scrolling. Report: the tallest bar in the MicroProfiler at that moment.
22. Turn round quickly at your mound, several times. Good: windmills, smoke, flags and walking ants are all in place and moving at once; no ant stands frozen or appears from nowhere.
23. Settings > Low detail, on and off. Good: clearly faster on a weak device, still pretty without shadows, and everything returns.
24. A real phone (publish privately, open it in the app) is what counts; Studio's phone view runs at computer speed. Play ten minutes. Good: 30 or more, and the phone gets warm, not hot. On a slow phone distant ants may step less smoothly: that is `Pace` helping. Report: the phone's name, and FPS from Settings > Performance Stats.
25. Dev Console (F9) > Memory, at the start and after 15 minutes. Good: it levels off. Server Stats: Heartbeat 60. Report: both memory numbers if they keep climbing.

**Known unknowns, worth a close look**
- Classic studs on owned land, stone steps, the gnome's hat and some roofs: they should show as round bumps, about one per stud. Report: a screenshot, also if they are missing.
- Round pills and toasts should hug their text; text should not be tiny or cut off, also on a 4K screen.
- You may bump into the invisible corners of round things: their collision shape is a box.
- Glowing parts and water: report anything that shines too much or shows through things it should be behind.


## The new look
- Letters are Denk One everywhere in the interface: angular, not Roblox's round default. Prices show the Robux sign, not an empty box.
- Corners are cut straight, not round, and no outline sticks out at a corner.
- On a real phone: nothing under the notch, every button easy to hit, all words readable at arm's length, three cards across in the shop.
- Skills: the background drifts and ants walk, in all three nests, without stutter on a phone.
- A new save: play the tutorial once on a phone and once on a computer. The light always sits on the button it means. Skip works.
- Report whatever looks odd with a screenshot.

## Coming back

- Play until foragers run, leave for two minutes or more, come back. Good: "Welcome back!" opens once the loading screen is gone, also in the middle of the tutorial.
- Press Claim. Good: the goods are in your hands, every forager and granary is empty, and one visit to the market sells everything.
- Let a forager fill up, collect it and do not sell. Good: its label says "Full: sell Crumbs" and it starts again right after the sale.

## Clicks and text (after the screens fixes)

- Instinct Tree with a mouse: click and drag on empty ground, on tunnels and on chambers. The window stays open and the ground follows. Then flick, wheel, pinch, both sticks. Let go of a drag outside the window: it stays open. A click beside the window closes it.
- The same on an empty spot of every other window, of a question ("Remove building?") and of the welcome: beside a question it closes the question and presses nothing under it.
- On a small phone (device emulator, iPhone SE): shop cards, Index names, leaderboard with a long name, a long notice on two lines.
- Counters at the right: "Diggers: 6, 4 free", "Workers: 12, 10 free" or, in orange, "4 needed".

## Good times and the shop's promises

- `/event digging`, `lucky`, `helpers`, `sugar`, `shower`. Good: each has its own light and its own things in the air (brown clods, green and gold sparks, seeds, white sugar, falling amber), and the day looks normal afterwards.
- `/event shower`: the sky turns amber, coins rain in waves for two and a half minutes, a beam shows where a jackpot lands, and a card at the end turns tokens into Amber (28 at most). Report any that can't be reached, and whether a phone stays smooth in the finale. The output must not name a sound file.
- Shop: tap "Wish" on something that is not there. The line under the clock names it and counts down; tapping the line goes to its tab.

## The small games (Ant Race, Leaf Catch, Tunnel Dash)

- Each with keyboard, finger and gamepad: a tap answers at once, holding makes the race jump longer, the basket follows a sliding finger (and a held mouse button) without trembling, no yard key opens a window.
- At night: the scenes are still bright. On a phone: 60 frames, the pause button covers nothing.
- Your own ant is found at a glance; the names over the rivals can be read.
- Reduced motion: no shake, no zoom, still playable. Pause in the middle, wait a minute, go on.

## Raids

- `/bots 2`, build a barracks, then `/bots raid` and `/bots push`. Good: a small card (you need land of your own for one to come) says who is coming and for what, with a countdown; a red mark bounces over the place and can be found from anywhere; the raiders walk out of the wild mound and arrive about when the countdown ends.
- Tap "Defend!" and "Go there". Good: the army sets out, the card leaves; you land beside the fight. Report: whether the card or the mark is in the way on a phone, and whether raids feel too many or too hard.
- Hold the Picnic for ten minutes. Good: wild ants climb out of the ground and fight for it.

## Labels, glow and chat

- Walk through a full base, turn the camera and zoom: labels keep a steady size, never lie over each other, don't blink. From the edge of the plot and from the War Table there are round pictures; a tap on one collects.
- A forager over 80% has a soft gold pillar of light, a full one a stronger orange one, by day and by night; it goes right after collecting. If it is too strong or too weak: `LOOKS` in `World/Glow`.
- Open Roblox's chat on a computer: Sugar and Amber move into the bar beside Roblox's buttons, the menus under the chat in two columns, the timers beside them. On a phone they leave until it is closed. Buy starts right of Roblox's round buttons. The chat must not cover Buy or the goal (`UI/Chat` guesses its size until Roblox tells it).
- With the chat open, open the Shop: the chat hides and comes back afterwards, also with a half-written message.

## Owner console and new sounds

- The red Owner button beside the menus (or Settings > Owner console): give yourself Sugar, start an Amber Rain, write to this server. In the published game: it is there for you and for nobody else. "All servers", kick and ban only work in the published game.
- With a second account in the same published server: Owner console, pick them, "Watch screen". Good: you see their view, their buttons, windows and pointer, and Stop (or Q) brings yours back. Let them open the shop, place something, open the War Table and play an Ant Game. Report: anything that is on their screen and not on yours, a camera that jerks, and anything of your own that stays hidden afterwards.
- Owner console, "Make somebody a new player", with the second account's username: once while it is in your server, once in another, once offline. Good: at its next visit it gets the opening film and the tutorial.
- After uploading (`AUDIO.md`): each Ant Game, the events and a boss have their own tune, which starts and stops with them. Report a tune that jumps where it loops, or is too loud: the volumes are in `SoundController`.

## Walkthroughs

- With 25K Sugar, wait a quiet minute: the queen invitation comes, starts by itself and leads to a crowned queen, on a phone, with a mouse and with a controller.
- "Later", "Stop", Settings > Help, and leaving the game in the middle and coming back.
- Let a wild colony attack your land: the invitation to defend comes during the fight and does not block walking or the camera.
- The bigger arrow and card never cover what they point at.
- Economy: stand by an Amber Seep for its drip: "+10" rises from it with sparks, and its card counts down. An old save is welcomed with a gift of chambers. A chamber's card in the shop says how much more goods it means for you, and it fits on a phone.

**Prestige, stash, games and rain** (pull request 12)
- `/prestige`. Good: the film plays for about 8 seconds (buildings turn to gold and fly into the mound, the level's number and the reward show), then camera and buttons are back. Again with Skip, and with a reset avatar in the middle. Report: any stutter on a phone.
- Open Prestige. Good: the roadmap opens at your next level, slides, and a tap shows each reward. Place every prestige building and hatch its ants (`/item ember_garden`, `ashwing_roost`, `sunheart_forge`, `phoenix_nest`, `starfall_well`, `umbra_gate`, `eternal_crown`). Good: all of them move, nothing flickers.
- `/egg silver`, `/egg golden`, `/egg diamond`, then Queens > Eggs. Good: the egg cracks and a queen comes out.
- Walk against the mound behind a base from every side, and jump up its storeys. Good: it is solid everywhere, nobody gets stuck, and the camera stays calm.
- Stash: place a building, let it finish, stash it, place it again. Good: the second time it stands at once. Remove it, buy a new one: that one is dug.
- Stash > Permanent: place something there, let it finish, stash it, place it again. Good: the second time it stands at once.
- `/event shower`, once by day and once at night. Good: everything turns amber with fog, its tune replaces the one before, tokens are easy to see, and all of it goes back afterwards.
- Press Esc, on a computer and on a phone. Good: "YOUR COLONY WORKS OFFLINE" can be read around Roblox's menu. **The menu's size was guessed**, so send a screenshot of both; the numbers are at the top of `OfflineController`.
- Play one of the three small Ant Games. Good: all three rest for 25 minutes together. Without a queen, Last Ant Standing is locked and says why.
- `/gift`, then walk to your gate. Good: the keeper waves and the box hops.
- `/bots 3`. Good: a badge with a number stands over each wild base, on the map and in the ranking.
- When your land is attacked, press Defend. Good: every army goes.

## Wishing well and the fixes around it

- Walk to the well beside the shop and press the prompt. Good: the camera glides to the water, every coin flies in with a splash, fast throwing pulls the camera closer, the tenth coin lights the well up. Leave: camera and buttons are back. Report: anything that stays hidden, or a camera that is stuck.
- Throw ten Sugar coins, then wait for the restock. Good: each one is dearer, the message says how much luckier the shop is, and the price starts over.
- Open the Night Market, the shop and the Stash five times each and scroll at once. Report: any list that doesn't move.
- Play the Ant Race. Good: some ants are always near you, and you can still win.
- Last Ant Standing with helpers: you hear their bites. Group gift: a chime and a card with Teleport when it is ready, a thump at each hop, a cheer when it opens.
- Placing and moving a building, on a phone both ways: the view goes above your land, a drag or a tap moves the building, on another building the first button says "Free spot" and one press moves it, afterwards the thumbstick works again. With a mouse and with a controller: walking works while placing, a press on a taken spot moves the building to the nearest free one.
- More Land, on a phone both ways: the view goes above the plot, all green patches are in view with their price, a tap buys, Done brings the view back.
- While a boss is there, tap its bar: it asks, sends every free army, and the next tap shows the fight.
