# 04 Map and territory

## Map size and layout

| Topic | What is known | Tag |
| --- | --- | --- |
| Map size | UNKNOWN (no source gives studs or a full overhead image) | UNKNOWN |
| Look | Bright, stylized, toy-scale scenery with a stepped green ground plane and a blue outdoor backdrop | [CONFIRMED] [V1-0029] |
| Structure | 6 player plots, a shared contested area of neutral territories, and a market hub with NPC kiosks | Plots and hub [CONFIRMED] [ROL] [TW-npc] [V1-0129]; arrangement [LIKELY] |
| Territory rings | City at the centre; Military Bases in the inner ring near the City; Labs and Garrisons in the middle ring; Camps on the outer ring | [LIKELY] [MWC] |
| Coast | A beach area with Oil Rigs (territory) near it | [LIKELY] [TW-npc] [AT-oil] |
| Plot positions relative to the ring | UNKNOWN; we assume plots sit outside the outer ring, nearest the Camps [GUESS] | [GUESS] |
| Easter eggs | 5 hidden buttons trigger map easter eggs; an "Easter Egg Soldier" stands on the beach and does nothing yet | [LIKELY] [MWW] [TW-npc] |

## Plots (player bases)

| Topic | What is known | Tag |
| --- | --- | --- |
| Ownership | One plot per player, called a country; carries a flag (from login region, or Custom Country pass) | [LIKELY] [PCG] [ROL] |
| Building space | Tile grid; starting size UNKNOWN; grows by buying land rows with cash and by Bigger Plot research | [CONFIRMED] [AT-cap] [TW-beg] [TW-res] |
| Defense | Your plot can be attacked by other players; guides advise early defenses and alliances | [CONFIRMED] [RDB] [AT-cap] |
| Effect of losing your plot | UNKNOWN | UNKNOWN |
| Spawn location | You spawn on or near your plot [GUESS]; the Buy/Sell button teleports you to the market hub | Teleport [LIKELY] [AT-bm] |

## Territories

| Territory | Count per server | Civilians | Money | Extra | Difficulty | Tag |
| --- | --- | --- | --- | --- | --- | --- |
| City | 1 | +30 | +25% | Event bosses spawn here; quests "Conquer City", "Hold City 5 min" | Hardest | [CONFIRMED] [AT-oil] [MWC] |
| Military Base | 6 | +15 | +20% | | Easy near City | [CONFIRMED] [AT-oil] [MWC] |
| Lab | 6 per [MWC]; "three labs" per [TW-atk] | +15 | +20% | +5% research speed | Medium | Bonus [CONFIRMED]; count conflict |
| Oil Rig | 6 | +20 | +15% | | Mid-game contest | [LIKELY] [AT-oil] |
| Garrison | 6 | +10 | +15% | | Easy | [CONFIRMED] [AT-oil] [MWC] |
| Camp | 6 | +5 | +5% | | Very easy | [CONFIRMED] [AT-oil] [MWC] |
| Other players' bases | 5 (the other players) [GUESS] | UNKNOWN | UNKNOWN | Quest "Conquer a Player Base"; one guide says "you can conquer up to 10 bases" | | Attackable [LIKELY] [AT-quest] [AT-cap] |

Total neutral territories: about 31 if Labs = 6 and Oil Rigs are counted separately [GUESS]; mini-war.com does not list Oil Rigs at all, so it may describe an older version [GUESS].

### Territory cap

| Source | Default cap | Max | Date | Tag |
| --- | --- | --- | --- | --- |
| [MWC] | 5 | 7 (Conqueror +1, Emperor +1) | read Dec 22, 2026 | [LIKELY] |
| [AT-win] | 5 | 10 | read Dec 21, 2026 | [LIKELY] |
| [AT-oil] | 8 | 10 | read Dec 5, 2026 | [LIKELY] |
| [AT-cap] | n/a | "up to 10 bases" | read Dec 21, 2026 | [LIKELY] |

We trust a default of 5 (two sources). Generals add +1 to +5 and clan research +2 [LIKELY] [TW-gen] [TW-clan], which explains a max above 7.

## Capture mechanics

| Step | Detail | Tag |
| --- | --- | --- |
| 1 | Pick the target on the Country tab of the map; send an army | [LIKELY] [TW-atk] |
| 2 | Clear the current holder's units (neutral defenders or a player's army) | [CONFIRMED] [AT-oil] [TW-atk] |
| 3 | Occupy the point until ownership flips; the territory shows as yours and your civilian cap and money multiplier rise | [CONFIRMED] [AT-oil] [TW-atk] |
| 4 | If you're at your territory cap, the capture doesn't complete | [LIKELY] [AT-oil] |
| Capture time | UNKNOWN; Faster Conquer research +25%; Dark Lord General +50% | [LIKELY] [TW-res] [TW-gen] |
| Simultaneous points | Some Generals let you "capture 1 additional point at once", so the number of points being captured at once is capped (default UNKNOWN, probably 1 [GUESS]) | [LIKELY] [TW-gen] |
| Holding | Bonuses pay only while held; contested territory pays less | [LIKELY] [MWC] [AT-win] |
| Defense of captured points | Construction Yard trucks build turrets, surface-to-air and rocket defenses; Titan Turret via Titan Construction Yard; Control Construction research picks where | [LIKELY] [TW-spec] [TW-res] [TW-toxic] |
| Neutral re-garrison | Whether neutral defenders respawn after a capture is UNKNOWN | UNKNOWN |

## Terrain effects

None found. No source mentions terrain, elevation, roads or water slowing units. UNKNOWN.

## NPCs

| NPC | Where | Does | Tag |
| --- | --- | --- | --- |
| Shopkeeper | Market hub; also via Buy/Sell button | Sells factories, houses, military, special items for cash or Robux | [CONFIRMED] [TW-npc] [PGG] [V1-0100] |
| Premium Shop Owner | Via Buy/Sell button | Robux only: crates, gamepasses, Gem and money packs | [LIKELY] [TW-npc] |
| Tradesman | Market hub, next to the Market Board | Buys materials | [CONFIRMED] [TW-npc] [PGG] [AT-win] |
| Black Market Salesman | Helipad left of the leaderboard, near the Shopkeeper; arrives by green helicopter | Gem-only stock | [CONFIRMED] [TW-bm] [AT-bm] [BXI] |
| General Roll stall | Left of the market, near the Control Update platform | Roll Generals (E) | [LIKELY] [TW-gen] |
| Builders | Your plot | Construct buildings | [LIKELY] [TW-spec] |
| Civilians / workers | Your plot | Staff factories; zombies during Nuclear Fallout (cosmetic) | [LIKELY] [AT-wx] |
| Easter Egg Soldier | Beach near Oil Rig | Nothing (TBA) | [LIKELY] [TW-npc] |

## Server events

| Event | Chance / schedule | Duration | Effect | Tag |
| --- | --- | --- | --- | --- |
| Storm | 15% | 15 min (buff 2.6 to 4.9 min) | +30% farm output, +20% military damage, lightning | [LIKELY] [AT-wx] |
| Nuclear Fallout | 5% | 15 min | +50% farm output, higher prices, zombie NPCs | [CONFIRMED] exists [AT-wx] [MWW] [TW-gen]; values [LIKELY] |
| Riot | 5% | 15 min | -50% farm output, prices +20% to 30%, fires; Riot Outposts give Riot Cases; Riot Boss at City | [LIKELY] [AT-wx] |
| Invasion | UNKNOWN chance | 15 min | Night; enemy General and helicopters take outposts; capture outposts (E) for Invasion Crates; defeat General Boss; +50% factories for 2 min | [CONFIRMED] exists [RBX] [AT-inv]; details [LIKELY] |
| Raids | xx:00 and xx:30, 50% each | 15 min | Source of Worker Statue V2 | [LIKELY] [AT-win] |
| Toxic Zone | Up to hourly | 15 min | King of the Hill at an event base defended by Special Forces; reward wheel | [LIKELY] [TW-toxic] |
| Beast Breach | Limited-time | UNKNOWN | Mech Beast boss in City; rewards by damage rank | [LIKELY] [TW-beast] |
| Black Market | Every 60 min, open 20 | 20 min | Gem shop | [CONFIRMED] [TW-bm] [AT-bm] [MWW] |
| Cargo Storm, Alien event, Christmas event | UNKNOWN | UNKNOWN | Named only | [LIKELY] [TW-hub] [TW-house] [ABT] |

## What resets and when

| Thing | Reset | Tag |
| --- | --- | --- |
| Market prices | Every few minutes (interval UNKNOWN) | [CONFIRMED] [TW-mkt] [PGG] |
| Shop stock | Countdown, about 4 to 5 min after research | [CONFIRMED] countdown [V1-0100]; values [LIKELY] [TW-res] |
| Quests | Every 24 h | [CONFIRMED] [AT-quest] [AT-bm] |
| Black Market | 60-min cycle | [CONFIRMED] |
| Territories | No scheduled reset found; ownership changes only by capture [GUESS] | [GUESS] |
| Player progress | Never reset; no rebirth system found | [LIKELY] |
| Server | No server reset/wipe found | UNKNOWN |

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
