# First time in Studio

Everything so far was tested without the real engine. Go in this order. For anything that looks wrong, send a screenshot, the red lines from the Output window, and the step number.

**Open it**
1. `rojo build -o AntColony.rbxl`, then open the file in Studio. Good: no errors, and an almost empty Workspace (the yard is built when the game starts).
2. Publish it privately once (File > Publish), then turn on Game Settings > Security > *Enable Studio Access to API Services*. Saves need both.
3. Press Play. Good: the loading screen fades into the opening film (7 seconds: the Picnic, a flight over the yard, down to your mound), it ends behind your avatar without a jump, and Output has no red lines. Press Play again and skip it halfway. To see it again after that, type `/fresh` in the chat and rejoin.

**First five minutes**
4. Do only what the arrow shows, with the sound off. Good: the tutorial takes about a minute and you never wonder "now what?". Report: every moment you did, and the words on the card at the time.
5. Place, turn and move a building. Good: the ghost follows the mouse, green where it fits and red where it doesn't.
6. Reset the avatar (Esc > Reset). Good: the labels over buildings and flags are still there afterwards. Report: any that vanish.
7. Upload the sound files first (`docs/AUDIO.md`), then click every kind of button once and listen. Good: each makes a sound, music plays, and it changes when a boss arrives. Report: silent ones, and any that are too loud or get annoying.
8. Walk to the Market Log, the Picnic and another plot. Good: no flickering ground, no holes, stalls answer to E.
9. Send Army 1 to the Twig Camp. Good: soldiers walk smoothly, the ring fills and your flag goes up.
10. Stop, press Play again. Good: your colony is as you left it, with a welcome-back summary.

**Late game.** Type `/dev` in the chat (its button is at the top left) for the Studio cheats, such as `/sugar 5m`, `/land`, `/learn`.
11. `/item war_table`, place it, and use Overhead in the War Room. Good: you can pan, zoom and click flags. Q brings you back.
12. `/event mantis`. Good: the light changes, the boss appears, and everything goes back to normal after `/event stop`.
13. `/bots 3`, then watch a neighbouring plot for two minutes. Good: a "Wild ... Colony" digs, hatches ants and takes the camp in front of it. `/bots raid` ends your protection, so one may come for your land after some minutes. `/bots 0` leaves bare soil and no stray ants or flags; `/bots auto` goes back to normal.

**Robux** (after filling in ids, see `docs/PRODUCTS.md`; Studio purchases are free tests)
- Buy a boost, a Sugar pack and a sold-out building. Good: each arrives within a few seconds and the boost counts down at the bottom left.
- Prices should show the Robux sign, not an empty box.

**Two players**
14. Test tab > Clients and Servers > *2 players* > Start. Good: each sees the other's buildings and soldiers. Try an alliance, then an attack.

**Phone and controller**
15. Test > Device > pick a phone, then Play. Good: the thumbstick works in the empty space beside the left buttons, the jump button is not covered, and nothing sits under the notch.
16. On the phone, drag a ghost and use Overhead. Good: dragging moves only the ghost or the view, never the avatar.
17. With a controller: DPad up opens the shop, the stick moves between buttons, B closes. Report: anywhere you get stuck.

**Speed**
18. Shift+F5 shows FPS. Ctrl+F6 opens the MicroProfiler; Ctrl+P pauses it. Hover a normal frame and read its milliseconds.
    Good: under 16 ms on a computer and under 33 ms on a real phone, with a big colony and a war going on.
    Report: the frame time and the names of the widest bars.
19. Dev Console (F9) > Memory, once at the start and again after 15 minutes. Good: it levels off. Report: both numbers if it keeps climbing.

**Known unknowns, worth a close look**
- Round pills and toasts should hug their text; text should not be tiny or cut off, also on a 4K screen.
- You may bump into the invisible corners of round things: their collision shape is a box.
- Glowing parts and water: report anything that shines too much or shows through things it should be behind.
