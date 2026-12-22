# 09 Gaps and open questions

Ranked by how much the answer could change the architecture. "How to answer" assumes someone can play Mini War for a few minutes or watch a continuous video. Design suggestions are at the end, labelled.

## Answers from the project owner (Dec 22, 2026)

The owner has played Mini War and supplied these answers and a fresh-account screenshot. They override anything below that conflicts.

| Gap | Answer |
| --- | --- |
| 1. A base you hold is captured | Your flag is lowered and replaced by the capturer's. New players are protected only at the single outpost in front of their home turf, for a set time. |
| 2. Territories after leaving | They do not stay yours. |
| 3, 4. Commanding units | Every unit type has its own DPS, speed and range, mostly rising with progression. You go to a territory and press "Send army 1 here"; everyone assigned to army 1 goes. Units can be split between armies or all put in one. |
| 10. Fresh account | $500 cash, 0 gems, 2 houses (4 civilians), inventory of 2 Wheat Farms and 1 Border Tower. |
| Counters at start | Conquered 0/7, Builders 0/5, Military 0/20, Civilians 4/50. So the default territory cap is 7 and there are 5 starting builders. |
| HUD | Top: Buy, Country, Sell. Left: Shop, Research, Settings, event timer, gems, cash, Friend Boost. Right: player money list, Starter Pack timer, Like Reward, Auto Sell, Auto Collect, counters. Bottom hotbar: 1 Items, 2 Hammer, 3 Army, then pinned items. A boss health bar sits under the top buttons. |

## What the video pass added and what it didn't

The Codex agent sampled one 2:03 edited video ([V1-0002]) and listed 13 more by metadata without watching them. It confirmed: 6 players per server, a third-person walking avatar, a bright stylized world, an in-world market board with changing values, and a shop with categories, rarity, limited stock, a restock countdown and a separate premium option. It verified no numbers beyond the 6-player cap, no combat, no capture, no timings. Its unwatched video list (in its report, Section 1) is the best place to start closing the gaps below.

## Ranked unknowns

| Rank | Unknown | Why it matters for architecture | How to answer |
| --- | --- | --- | --- |
| 1 | What happens when a player's own plot is captured (buildings lost? income lost? only bonus lost?) and is there new-player protection | Decides whether plot state can be damaged by others, which drives save design, anti-grief and server authority | Watch "Building Bases and Raiding Friends" (https://www.youtube.com/watch?v=JdTUueww2Sc) or play two accounts on one private server and attack one |
| 2 | Do captured territories and live units persist after the owner leaves the server | Decides whether territory state is per-server only and what clean-up runs on leave | Capture a Camp, leave, rejoin the same server via a friend; check ownership |
| 3 | How units are commanded: number of starting army slots, whether "army size" is per army or the military cap, any per-unit or drag selection, whether armies can be recalled | Core of the command system and network messages | Open the Country / Army screens for 10 minutes on a fresh account |
| 4 | Combat model: per-unit damage, range, attack speed, move speed, target filters, projectile vs hitscan | Decides server simulation cost and whether combat can be abstracted | Record a fight at 60 fps; count shots per kill against the known HP table |
| 5 | Most units on screen and server-wide totals | Sets the performance budget for unit simulation and replication | Watch an Invasion or Beast Breach event with 6 players; count |
| 6 | Capture rules: timer length, capture bar, contested state, how many points at once, defender counts and respawn | Territory state machine | Time 3 captures of different territory types |
| 7 | Territory cap default (5 vs 8) and Lab count (6 vs 3) | Config values, low architectural impact | Check the cap display in-game after the first capture |
| 8 | Market: base prices, % range, refresh interval, whether prices are per server or global | Market service design (server vs global) | Watch the board across two servers for 15 minutes |
| 9 | Collection trigger and per-building storage cap | Affects interaction and offline-calculation code | Walk up to a full farm on a fresh account |
| 10 | Starting cash, starting plot size, land expansion cost and shape | Plot grid size and expansion code | First 2 minutes of a fresh account |
| 11 | Military spawn interval per building; how the cap counts units | Spawner scheduler | Time 3 buildings |
| 12 | Shop: number of slots, rarity odds, per-item stock, default restock interval; per-player or shared stock | Shop service and whether stock is server-wide | Watch two players open the shop at the same time |
| 13 | Mutations, Supercharged units, Super Workers: effects | Modifier system scope | Inspect a mutated building with the hammer tool |
| 14 | Leaderboard columns and the "Strength" stat formula | Stat tracking | Look at the hub leaderboard and the clan join screen |
| 15 | Map size, plot positions, distances, travel times | World layout and pathing | Fly the camera over the full map once |
| 16 | Mobile and console controls; camera in Command Center | Input layer | Play on a phone for 5 minutes |
| 17 | Audio and feedback | Low | Any continuous video with sound |

## Unresolved conflicts

| Topic | Version A | Version B | Which we trust |
| --- | --- | --- | --- |
| Default territory cap | 5 ([MWC], [AT-win], read Dec 21 to 22) | 8 ([AT-oil], read Dec 5) | 5: two sources |
| Labs per server | 6 ([MWC]) | 3 ([TW-atk]) | Neither; check in game |
| Max civilians | 260 free / 310 with pass ([AT-win], [NC]) | 185 / 235 ([MWC]) | 260/310: two sources and newer content |
| Market board location | Physical board in the world ([V1-0029], [PGG]) | "Side of the screen" ([TW-npc]) | Physical board: video evidence |
| General's Base units | 5 B2 Bombers ([TW-mil]) | 82 bombers ([AT-cap]) | 5: the table source; 82 looks like a typo |
| War Machine HP | 47,500 ([AT-wm]) | 25,000 ([TW-mil]) | Neither; check in game |
| Gem Mine price step | +15% per copy ([TW-bm], [AT-bm]) | +18.75% ([AT-win]) | +15%: two sources |
| Wood Plant | $1,000 with a 5 min build ([TW-fac]) | none | Probably a typo; check |
| Clans Hub build time | 12 h ([TW-spec]) | about 1 h ([TW-clan]) | Neither |
| Admin events | "No admin abuse events" ([PCG], Jul 2026) | Winter Admin Abuse Dec 19 to 21 ([ABT]) | [ABT]: newer |
| Research count | "62 upgrades" ([AT-win]) | about 110 nodes listed ([TW-res]) | 110: newer, itemized |
| Peak players | 126.3K ([RTR]) | 107.6K ([VEX]) | Neither; both say over 100K |
| Last update date | Oct 5 ([RTR]) | Oct 25 ([ABT]), Dec 20 ([VEX]) | Unclear; the Christmas update suggests December |
| Rounds | Short rounds inferred by [BXC] from metadata | Persistent per every gameplay guide | Persistent |

## Low-confidence areas

- Unit stats (file 02) rest on one fan site; damage, range and speed are missing entirely.
- Factory rates, house build times and the research tree each rest on one fan site ([TW-fac], [TW-res]).
- Sentiment (file 08) has no direct player reviews.
- Event chances (Storm 15%, Fallout 5%, Riot 5%) rest on one page.

## Design suggestions for the ant colony spinoff

Everything below is a suggestion, not a fact about Mini War.

### Mechanics vs presentation

Mirroring Mini War's mechanics, loop and system structure is fine; those are genre conventions. Keep everything players see and hear original: names, building and unit art, UI look, map layout, music, text. The ant theme already does most of this. Codex's report argues for going further and designing an original nest simulation; its ideas are included below as options, not as a replacement for the one-to-one loop.

### System mapping (from the written-source research)

| Mini War system | Ant colony version |
| --- | --- |
| Country plot | Colony mound with chambers on the grid |
| Civilians / Super Workers | Worker ants / major workers |
| Houses | Brood chambers (egg chamber, nursery, pupa hall, queen's chamber) |
| Factories and processing | Food sources: aphid ranch (honeydew), seed cache, leaf-cutter fungus garden, crumb pile, nectar well; rarer finds later |
| Cash / Gems | Food or sugar / royal jelly or amber |
| Tradesman + Market Board | Beetle merchant with a % board |
| Shopkeeper | Beetle or snail shop with random rarity stock |
| Black Market | Wasp or moth that lands on a timer, royal jelly only |
| Builders / Workshop | Digger ants / digger den |
| Statues | Pheromone markers (radius buff) |
| Research tree | Evolution tree with Soldier, Foraging, Colony branches |
| Military buildings | Caste chambers: guard post, soldier barracks, acid sprayer nest, beetle stable, bullet-ant den, flying-ant nest, wasp hive, bombardier beetle battery, medic ants, spider den, giant beetle/mantis at the top |
| Armies | Raiding parties |
| Territories | Yard landmarks: picnic blanket (centre), rotten log, flower bed (research bonus), puddle (civilian bonus), rock, twig camp |
| Generals | Queens or champion ants from a gacha |
| Events | Rain flood, pesticide spray, rival raid, army-ant invasion, anteater or lizard boss, ant-lion pit |
| Clans / alliances | Supercolonies / pheromone treaties |

### Options from the Codex report (its "Ant Colony proposal" sections)

- Backyard world: soil chambers, roots, leaf litter, pebbles, damp shade, sunlight shafts; natural browns, moss greens, amber, plus contrasting colony colours.
- Visible logistics: carrying ants, stockpile meters, trail traffic; food sources with tradeoffs (distance, spoilage, replenishment, predator exposure).
- A below-ground cross-section view for tunnel building; a pheromone trail tool.
- Queen lineages with distinct adaptations instead of a straight copy of General rolls.
- Audio: leaf rustle, soil movement, mandible clicks, ambient yard sound.
- Monetization: cosmetics and convenience; a fair free path; clear purchase confirmation.
- Original map sketch with four nests around seed clearing, fallen log, puddle crossing, nectar patch and compost heap.
- Validation plan: continuous playtests measuring first collection, first hatch, first expedition; readability on mobile; traffic and pathing stress tests; multiplayer latency; paying vs non-paying progression.

### Decisions the team needs to make

1. Surface-only plots (closest to Mini War, simplest) or real tunnels (more ant-like, more work).
2. Individual ant units vs swarm counts per army (Roblox performance favours fewer, bigger models).
3. Keep the sci-fi end game (mechs, titans) or replace it with giant insects.
4. Persistent 6-player servers like Mini War, or larger servers after load testing.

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

## Settled by the owner's phone screenshots (Dec 22, 2026)

- Shop restock takes 5 minutes: the header read "4min 59s" as "Shop has been restocked!" appeared.
- Military tab by rarity (owner's count): 2 Common, 2 Uncommon, 3 or 4 Rare, 4 Epic, 4 Legendary, 4 Mythic, 2 Secret.
- Sold-out items stay in the list, dimmed, and can still be bought with Robux. Items behind research show "Research Needed!".
- Shop shows stock per item (both Commons had 3 left) and a paid Restock button.
- Buildings without a civilian show a large "No Civilians!" sign; working ones show "Producing..." with a bar and "+4".
- Phone layout: three large menu icons on the left, calendar, settings and badges as round buttons at the top right.
