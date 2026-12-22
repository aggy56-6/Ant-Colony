# 01 Core loop

## Second to second

| Activity | Detail | Tag |
| --- | --- | --- |
| Walk the avatar | Third-person avatar walks between the plot, NPC kiosks and landmarks. Walk speed is upgradable (+5, +15). | [CONFIRMED] [V1-0029] [TW-res] |
| Place buildings | Pick a card from the shop or Items menu, move a ghost over the grid, rotate with R, confirm when all tiles are green. | [CONFIRMED] [AT-wm] [NC] |
| Collect output | Factories stack a material; the player collects it (exact trigger UNKNOWN: walk-over, click or prompt), or a Storage Center / Magnet collects nearby output automatically. | Stacking and auto-collectors [CONFIRMED] [TW-spec] [AT-win]; manual trigger UNKNOWN |
| Watch units fight | Units spawned by military buildings move and fight on their own. | [LIKELY] [AT-wm] |
| Interact | Press E at NPCs (Black Market, General Roll) and event outposts; F at Crafting and Clans Hub. | [CONFIRMED] [AT-bm] [TW-gen] [AT-inv] [TW-craft] [TW-clan] |

## Minute to minute

| Loop step | Timing | Tag |
| --- | --- | --- |
| Factory production | Most factories +6 units per 10 s; higher tiers +12 to +48 per 10 s | [LIKELY] [TW-fac] |
| Sell at the market board | Prices re-roll "every few minutes"; exact interval UNKNOWN. Players wait for a positive % before selling. | [CONFIRMED] [TW-mkt] [PGG] [TW-beg]; interval UNKNOWN |
| Buy from the shop | Stock is random by rarity with a visible restock countdown; research shortens restock to 4 min 30 s then 4 min, which implies a longer default (UNKNOWN, probably about 5 min [GUESS]). | Countdown [CONFIRMED] [V1-0100]; research values [LIKELY] [TW-res] |
| Construction | Builders finish buildings in 5 s (Farm House) up to 120 h (Anomaly Facility) | [CONFIRMED] [AT-house] [TW-fac] |
| Military spawning | Buildings spawn units on a timer until the cap; War Machine Facility 1 per 10 s; Military Cloner 3 per 10 s; other intervals UNKNOWN | [LIKELY] [AT-wm] [TW-mil] |
| Attacks | Send an army to a territory, clear defenders, occupy until it flips; replacements stream in from spawners. Capture time UNKNOWN. | [LIKELY] [TW-atk] [AT-oil] |
| Research | Queue nodes that take 30 s to 5 days of real time | [LIKELY] [TW-res] |

## Session to session

| Hook | Cadence | Tag |
| --- | --- | --- |
| Offline production | Runs until storage fills; Passive Earnings research adds 30 min of offline time | [CONFIRMED] [BXI] [AT-win]; +30 min [CONFIRMED] [TW-res] [AT-win] |
| Long builds and research | Late items take 24 to 120 h, so players return to finish them | [LIKELY] [TW-fac] [TW-res] |
| Daily quests | 5 (or 6) quests every 24 h for Gems | [CONFIRMED] [AT-quest] [AT-bm] |
| Black Market | Open 20 min, then 40 min away (60 min cycle) | [CONFIRMED] [TW-bm] [AT-bm] [MWW] |
| Server events | Random 15-minute events; raid rolls at xx:00 and xx:30 at 50% | Events [CONFIRMED] [AT-wx] [AT-inv]; raid timing [LIKELY] [AT-win] |
| Weekly updates and admin events | New content most Saturdays at 2 PM ET; "admin abuse" style boost weekends | [LIKELY] [AT-sched] [SG-gen]; admin events [LIKELY] [ABT] (conflicts with [PCG], see file 09) |

## A new player's first 10 minutes

No continuous fresh-session footage was verified (Codex's sampled video is an edited 2:03 guide) [CONFIRMED that it's unverified] [V1-0002]. The walkthrough below is assembled from written guides; times are [GUESS] unless tagged.

| Approx. time | What happens | Tag |
| --- | --- | --- |
| 0:00 | Spawn on a small starting plot with a few civilians; a short tutorial runs. Starting cash UNKNOWN. | Plot + tutorial [LIKELY] [AT-win]; cash UNKNOWN |
| 0:30 | Buy Farm Houses ($150, +2 civilians, 5 s build) and Wheat Farms ($150, 7 s build) and split starting money between them. | Prices [CONFIRMED] [TW-house] [TW-fac] [AT-win]; build times [LIKELY] [AT-house] [TW-fac] |
| 1:00 | Each farm gets one civilian worker; farms make +6 wheat per 10 s. | Worker rule [CONFIRMED] [AT-win] [PGG]; rate [LIKELY] [TW-fac] |
| 2:00 | Collect wheat, walk or teleport (Buy/Sell button) to the market hub, sell to the Tradesman, check the % board. | [CONFIRMED] [TW-npc] [PGG] [V1-0029] |
| 3:00 to 6:00 | Reinvest: Corn Farm, Coal Cave ($500), Tree Farm ($1K), Windmill ($1.8K); replace Farm Houses with Small Houses. | [LIKELY] [TW-fac] [AT-win] |
| about 6:00 | First research: Army Training ($1K, 30 s) or Fast Workers ($5K, 30 s). | [LIKELY] [TW-res] |
| 6:00 to 10:00 | Save to $10K for the Workshop (+1 builder); first Border Tower ($150) or Barracks ($750) for defense. | [CONFIRMED] [PGG] [AT-win] [TW-spec] |
| after 10:00 | Tank Base at $25K; first attack on an outer Camp (+5 civilians, +5% money). One guide suggests testing a Camp at 8 to 12 min. | Prices [CONFIRMED] [PGG] [AT-win]; timing [LIKELY] [MWC] |

## Start and end of a session

| Event | What happens | Tag |
| --- | --- | --- |
| Joining | Matchmade into a 6-slot server; a plot is assigned. How plots are assigned to slots is UNKNOWN. Pro and Elite server types exist. | 6 slots [CONFIRMED]; server types [LIKELY] [RDB] |
| Country identity | A real-world country/flag, reportedly from the login region; the Custom Country pass (99 Robux) lets you design your own | [LIKELY] [PCG] [ROL] |
| Win condition | None. No source describes a victory, round end or reset. | [LIKELY] (absence across all sources) |
| Loss condition | None found. Your plot can be invaded by other players; what you lose is UNKNOWN. | Invasion [LIKELY] [RDB] [AT-cap]; consequence UNKNOWN |
| Unit death | Units die and the building respawns replacements on its timer; no per-unit permanence found. | [LIKELY] [AT-cap] |
| Defeat at a territory | The attacking army is destroyed; the territory stays with its holder. | [LIKELY] [AT-cap] |
| Leaving | Plot keeps producing offline until storage fills (computed on return). What happens to your territories and units on the server is UNKNOWN. | Offline [CONFIRMED]; rest UNKNOWN |
| Rejoining | Plot, buildings, cash, research restored; offline output is waiting to be collected. Whether you return to the same server or plot position is UNKNOWN. | [LIKELY] [BXI] |
| Resets | No rebirth or prestige system found. Daily quest reset every 24 h. | [LIKELY] [AT-quest] |

The written-source summary also lives in the [DOC].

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
