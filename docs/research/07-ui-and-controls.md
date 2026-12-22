# 07 UI and controls

Written sources describe the UI only in passing, and Codex sampled about 2 minutes of edited footage. Layouts below are reconstructed from those mentions; exact positions are UNKNOWN unless stated.

## HUD

| Element | Position | Shows / does | Tag |
| --- | --- | --- | --- |
| Buy/Sell button | Top of screen | Teleports to the market hub; opens Shopkeeper, Premium Shop and Tradesman | [CONFIRMED] [TW-npc] [AT-bm] |
| Cash counter | Bottom-left | Current cash | [LIKELY] [AT-bm] [AT-quest] |
| Gem counter | Just above Cash, bottom-left | Current Gems | [CONFIRMED] [AT-bm] [AT-quest] |
| Quests button | Right side, scroll icon | Opens quest list and claim buttons | [LIKELY] [AT-quest] |
| Market Board | Physical board beside the Tradesman (Codex) or side of the screen (TechWiser) | Material prices with green/red % | Conflict; see file 03 |
| Country / map button | UNKNOWN position | Opens the Country screen | [LIKELY] [TW-atk] |
| Alliance button | UNKNOWN position; appears after Alliances research | Ally list with an Ally button per player | [LIKELY] [AT-cap] |
| Event timers | UNKNOWN position | Black Market countdown and event countdowns | [LIKELY] [MWW] |
| Construction timers | Over each building site | Time left; Robux skip prompt | [LIKELY] [AT-wm] |
| World buttons | Colorful kiosks and landmarks with high-contrast controls in the hub | Economy interactions | [CONFIRMED] [V1-0029] |

## Screens and menus

| Screen | How to reach it | Contents | Tag |
| --- | --- | --- | --- |
| Shop (Shopkeeper) | Buy/Sell button or walk to NPC | Tabs: Factories, Houses, Military, Special. Cards show rarity, remaining stock, cash price beside a visibly different premium (Robux) option, and a restock countdown. Code box at the bottom. | [CONFIRMED] [V1-0100] [TW-npc] [BXI] [PCG] |
| Premium Shop | Buy/Sell button | Crates, gamepasses, Gems, money packs (Robux only) | [LIKELY] [TW-npc] |
| Sell (Tradesman) | Buy/Sell button or NPC | Sell materials; Auto Sell option with a threshold | [LIKELY] [TW-npc] [NC] |
| Items menu (inventory) | UNKNOWN button | Bought, unplaced buildings as cards with rarity and count; pick one to enter placement | [CONFIRMED] [V1-0129] [AT-wm] |
| Placement mode | From a shop or Items card | Ghost follows cursor/camera over the grid; green tiles valid; R rotates; confirm | [LIKELY] [AT-wm] [NC] |
| Inspect | Hammer tool on a placed building | Building stats; sell option [GUESS] | [LIKELY] [AT-wm] |
| Country screen | Country tab | Territories and countries to pick as targets; Army button lists armies at your base | [LIKELY] [TW-atk] [AT-wm] |
| Research | UNKNOWN button | Tree with three branches, node cost and time, slots | [LIKELY] [TW-res] |
| General Roll | E at the stall | Roll, 2x luck option, auto-equip | [LIKELY] [TW-gen] |
| Crafting | F at the Crafting building | Recipe list with time, inputs, effects; slots | [LIKELY] [TW-craft] |
| Clans | F at the Clans Hub | My Clan, browse, search by tag, invite, emblem editor, Research tab, leaderboard | [LIKELY] [TW-clan] [MWW] |
| Black Market | E at the salesman | Gem-priced cards; greyed out when unaffordable or sold out | [LIKELY] [AT-bm] |
| Military menu at outposts | E at an event outpost | Deploy army | [LIKELY] [AT-inv] |
| Settings | UNKNOWN | Empire naming box (Custom Country) | [LIKELY] [PCG] |
| Reward wheel | After Toxic Zone win | Spins and lands on one reward | [LIKELY] [TW-toxic] |

## Controls

| Platform | Input | Action | Tag |
| --- | --- | --- | --- |
| PC | WASD + mouse camera | Walk the avatar in third person | [CONFIRMED] third person [V1-0029]; keys [GUESS] (Roblox default) |
| PC | E | Interact (NPCs, stalls, outposts, Beast Breach) | [CONFIRMED] [AT-bm] [TW-gen] [AT-inv] |
| PC | F | Open Crafting, Clans Hub | [LIKELY] [TW-craft] [TW-clan] |
| PC | R | Rotate building in placement | [LIKELY] [NC] |
| PC | Mouse click | Shop cards, map targets, Auto Conquer click order | [LIKELY] [TW-res] |
| Mobile | UNKNOWN | Game is listed for mobile play [GUESS]; no mobile controls documented | UNKNOWN |
| Console | UNKNOWN | | UNKNOWN |

## Camera

| Mode | Detail | Tag |
| --- | --- | --- |
| Third person | Default Roblox avatar camera | [CONFIRMED] [V1-0029] |
| Overhead army control | Command Center: "control your armies from the skies" | [LIKELY] [TW-spec] |
| Map view | Country screen (2D map or 3D overview UNKNOWN) | [LIKELY] [TW-atk] |

## Feedback and audio

| Item | Detail | Tag |
| --- | --- | --- |
| Visual style | Bright, stylized, toy-scale; blocky R6 avatars | [CONFIRMED] [V1-0029]; R6 [LIKELY] [PCG] |
| Event visuals | Lightning, fires, night, fallout haze, zombie NPCs, green Black Market helicopter | [LIKELY] [AT-wx] [AT-inv] [TW-bm] |
| Music | One source names Grieg's "Morning" from Peer Gynt (written "Morning Wood", likely "Morning Mood") | [LIKELY] [PCG]; Codex did not verify audio |
| Sound effects | UNKNOWN | UNKNOWN |
| Floating text, notifications | UNKNOWN | UNKNOWN |

---

<!-- Shared source list. Dates: "pub" = publish/update date shown by the page; "read" = when the page was read for this research. -->
[RBX]: https://www.roblox.com/games/131346454575416/Mini-War "Official Roblox listing; read via stored copy Oct 14 2026; in-game update log dated 04.07.2026"
[ROL]: https://www.rolimons.com/game/131346454575416 "Rolimons stats mirror; read Dec 22 2026"
[RTR]: https://www.rotrends.com/game/9837612476/Mini-War "RoTrends stats; read Dec 22 2026"
[VEX]: https://www.vexu.gg/game/9837612476/upd-mini-war "vexu.gg stats; read Dec 22 2026"
[PSH]: https://www.playscouthq.com/games/mini-war "PlayScout HQ; read Dec 22 2026"
[ABT]: https://abusetime.dev/games/mini-war "abusetime.dev event tracker; read Dec 22 2026"
[BXC]: https://bloxcontrol.com/guides/mini-war-roblox-guide-for-parents-and-players/ "BloxControl; pub May 8 2026, updated Nov 19 2026"
[RDB]: https://robloxdatabase.com/games/mini-war/ "RobloxDatabase; read Dec 22 2026"
[MWW]: https://miniwarroblox.wiki/ "miniwarroblox.wiki fan wiki; updated Sep 23 2026"
[BXI]: https://bloxinformer.com/wikis/mini-war/ "BloxInformer wiki; modified Jun 11 2026"
[TW-hub]: https://techwiser.com/roblox-mini-war-wiki/ "TechWiser wiki hub; pub May 14 2026, updated Aug 9 2026"
[TW-fac]: https://techwiser.com/factories-mini-war/ "TechWiser factories; read Dec 2026"
[TW-mil]: https://techwiser.com/roblox-mini-war-military-buildings/ "TechWiser military buildings; read Dec 2026"
[TW-house]: https://techwiser.com/roblox-mini-war-all-houses/ "TechWiser houses; read Dec 2026"
[TW-spec]: https://techwiser.com/special-items-mini-war/ "TechWiser special items; read Dec 2026"
[TW-res]: https://techwiser.com/mini-war-research-tree/ "TechWiser research tree; read Dec 21 2026"
[TW-bm]: https://techwiser.com/mini-war-black-market/ "TechWiser black market; read Dec 2026"
[TW-atk]: https://techwiser.com/mini-war-roblox-how-to-attack/ "TechWiser how to attack; read Dec 2026"
[TW-gen]: https://techwiser.com/mini-war-generals/ "TechWiser generals; updated Sep 21 2026"
[TW-craft]: https://techwiser.com/mini-war-crafting-guide/ "TechWiser crafting; read Dec 21 2026"
[TW-tier]: https://techwiser.com/mini-war-tier-list/ "TechWiser tier list; read Dec 2026"
[TW-mkt]: https://techwiser.com/mini-war-market-system/ "TechWiser market; read Dec 2026"
[TW-npc]: https://techwiser.com/mini-war-npcs/ "TechWiser NPCs; read Dec 2026"
[TW-clan]: https://techwiser.com/mini-war-clans/ "TechWiser clans; read Dec 2026"
[TW-toxic]: https://techwiser.com/mini-war-toxic-zone/ "TechWiser toxic zone; read Dec 2026"
[TW-beast]: https://techwiser.com/mini-war-beast-breach/ "TechWiser beast breach; read Dec 17 2026"
[TW-beg]: https://techwiser.com/mini-war-beginners-guide/ "TechWiser beginner guide; read Dec 21 2026"
[AT-win]: https://allthings.how/how-to-build-a-winning-country-in-mini-war-on-roblox/ "AllThings winning country guide; read Dec 21 2026"
[AT-cap]: https://allthings.how/mini-war-roblox-build-a-military-and-capture-land/ "AllThings build a military; read Dec 21 2026"
[AT-milb]: https://allthings.how/mini-war-military-buildings-costs-rarity-and-units-roblox/ "AllThings military buildings; read Dec 17 2026"
[AT-house]: https://allthings.how/mini-war-houses-guide-cost-rarity-and-civilian-capacity/ "AllThings houses; read Dec 21 2026"
[AT-wm]: https://allthings.how/mini-war-roblox-war-machine-facility-stats-and-how-to-place-it/ "AllThings War Machine; read Nov 19 2026"
[AT-oil]: https://allthings.how/capturing-oil-rigs-in-mini-war-roblox-bonuses-and-the-best-setup/ "AllThings oil rigs; read Dec 5 2026"
[AT-bm]: https://allthings.how/mini-war-black-market-spawn-timer-items-and-gem-costs/ "AllThings black market; read Dec 21 2026"
[AT-inv]: https://allthings.how/mini-war-invasion-event-how-it-works-and-all-crate-rewards/ "AllThings invasion event; read Dec 2026"
[AT-wx]: https://allthings.how/all-weather-events-in-mini-war-and-how-each-one-works/ "AllThings weather events; read Dec 20 2026"
[AT-quest]: https://allthings.how/every-mini-war-quest-and-gem-reward-explained-roblox/ "AllThings quests; read Dec 5 2026"
[AT-sched]: https://allthings.how/mini-war-events-schedule/ "AllThings update schedule; updated Nov 24 2026"
[PGG]: https://progameguides.com/roblox/mini-war-beginners-guide/ "ProGameGuides beginner guide; read Dec 2026"
[NC]: https://nerdschalk.com/how-to-progress-faster-in-mini-war-roblox/ "NerdsChalk progress guide; read Dec 22 2026"
[MWC]: https://mini-war.com/guides/territory/ "mini-war.com territory guide; read Dec 22 2026"
[PCG]: https://www.pcgamesn.com/mini-war/codes "PCGamesN codes; updated Jul 17 2026"
[SG-gen]: https://stealthygaming.com/mini-war-general-update/ "StealthyGaming General Update (Jun 27 2026)"
[SG-city]: https://stealthygaming.com/mini-war-bigger-cities-update-release-date/ "StealthyGaming Bigger Cities (Jun 20 2026)"
[SG-clan]: https://stealthygaming.com/roblox-mini-war-clan-update/ "StealthyGaming Clan Update (Jun 13 2026)"
[FAN-upd]: https://miniwar-topsgame-org.pages.dev/updates/may-2026-tech-tree-alliances/ "Fan update tracker, May 9 2026 update"
[V1-0002]: https://www.youtube.com/watch?v=i6fqLBI-cu8&t=2s "50k Points, uploaded Dec 10 2026, 00:02 (Codex)"
[V1-0029]: https://www.youtube.com/watch?v=i6fqLBI-cu8&t=29s "50k Points, uploaded Dec 10 2026, 00:29 (Codex)"
[V1-0100]: https://www.youtube.com/watch?v=i6fqLBI-cu8&t=60s "50k Points, uploaded Dec 10 2026, 01:00 (Codex)"
[V1-0129]: https://www.youtube.com/watch?v=i6fqLBI-cu8&t=89s "50k Points, uploaded Dec 10 2026, 01:29 (Codex)"
[DOC]: https://claude.ai/artifact/UpGDyhbonUdQLm6tjAoRBG "Claude research doc, Dec 22 2026 (written-source research)"
