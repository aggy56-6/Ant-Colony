# 03 Economy and buildings

## Currencies

| Currency | Earned by | Spent on | Tag |
| --- | --- | --- | --- |
| Cash | Selling materials to the Tradesman; codes; events | Buildings, research, land, crafting tiers | [CONFIRMED] [PGG] [AT-win] [TW-npc] |
| Gems | Daily quests (about 34/day), quest tiers (25 each), Gem Mine (4 per 30 min), Transport Pad trades, event rewards, codes, Robux packs, duplicate Generals | Black Market, General rolls (125), Gem-priced special buildings, clan creation (1,000) | [CONFIRMED] [TW-bm] [AT-bm] [AT-quest] |
| Robux | Real money | Gamepasses, building alternates, crates, Gem packs, skips | [CONFIRMED] [ROL] [RDB] [V1-0100] |
| Materials | Factories | Sold for Cash; also crafting inputs | [CONFIRMED] [TW-fac] [TW-craft] |
| Civilians | Houses (up to cap) | Staffing factories (1 per factory) | [CONFIRMED] [AT-win] [PGG] |
| Clan Funds, Clan XP, Clan Trophies | Donations, weekly clan quests, killing other clans' troops | Clan research, Clan Chest, member cap | [LIKELY] [TW-clan] |

## Income rates

| Item | Value | Tag |
| --- | --- | --- |
| Base factory rate | +6 units per 10 s for most factories | [LIKELY] [TW-fac] |
| Late factory rates | Uranium Cave 15, Nuclear Reactor 12, Data Center 16, Blackhole 48, Area 51 30, Mega Drill 256 per 10 s | [LIKELY] [TW-fac] |
| Nuclear Reactor and Data Center | "About 1K per cycle"; cycle length UNKNOWN | [CONFIRMED] [TW-beg] [AT-cap] [AT-win] |
| Epic/Legendary/Mythic factories | "Each generates more than 1K in revenue" | [LIKELY] [PGG] |
| Sale price per material | UNKNOWN (no source lists base prices) | UNKNOWN |
| Territory multiplier | Income = base x (1 + sum of territory money bonuses); example: +145% turns $1,000/min into $2,450/min [GUESS that base was $1,000/min, derived from the example] | [LIKELY] [MWC] |
| Generals and passes | +5% to +10% income per cycle per General; 2x Money gamepass | [LIKELY] [TW-gen] [ROL] |

## Market

| Rule | Detail | Tag |
| --- | --- | --- |
| Display | A board shows each material with a % above or below normal, green for up, red for down (example: Corn -16%). Codex saw the board as a physical object in the world near the market. | [CONFIRMED] [TW-mkt] [V1-0029] |
| Location | Board beside the Tradesman; one source says "on the side of the screen" (UI panel) | Conflict: world object [CONFIRMED] [V1-0029] [PGG] vs screen panel [LIKELY] [TW-npc] |
| Refresh | "Every few minutes"; exact interval UNKNOWN | [CONFIRMED] vague value [TW-mkt] [PGG]; interval UNKNOWN |
| Range | UNKNOWN; players aim to sell at +30% early, +40% late; Auto Sell set to about 120% to 135% | [LIKELY] [AT-win] [NC] |
| Global or per player | UNKNOWN; one shared board in the hub suggests server-wide [GUESS] | [GUESS] |
| Research boosts | Financier +2%, Trader +5% sell price | [LIKELY] [TW-res] |
| Event effects | Nuclear Fallout raises prices; Riot +20% to 30%; Invasion and Beast Breach shuffle them | [LIKELY] [AT-wx] [AT-inv] [TW-beast] |

## Storage and collection

| Rule | Detail | Tag |
| --- | --- | --- |
| Per-building stack | Factories hold output until collected; production stops when full | [CONFIRMED] [AT-win] [AT-oil] |
| Per-building cap | UNKNOWN | UNKNOWN |
| Farm Capacity research | Bigger Crates +25%, Cargo Expansion +25% | [LIKELY] [TW-res] |
| Storage Center | $50K, 3 min 45 s build, collects nearby factories, 5,000 material cap; research to 15,000 then 45,000 | [LIKELY] [TW-spec] [TW-res] |
| Big Magnet / Logistics Center | 75 Gems (2x storage) / 300 Gems (4x) | [CONFIRMED] [TW-spec] [TW-bm] |
| Auto Collect gamepass | 49 Robux; stops storage stalls | [CONFIRMED] [ROL] [RDB] |

## Builders and construction

| Rule | Detail | Tag |
| --- | --- | --- |
| Starting builders | 1 [GUESS from "Workshop adds a builder"] | [GUESS] |
| Workshop | $10K or 39 Robux, instant, +1 builder | [CONFIRMED] [TW-spec] [AT-win] [AT-cap] |
| Upgraded Workshop | 500 Gems, robot builder at 2x speed | [CONFIRMED] [TW-spec] [TW-bm] |
| Research | Builders I to IV: +1, +2, +3, +2 | [LIKELY] [TW-res] |
| Queue | Buildings placed higher and further left in the queue get builder priority; several builders on one building helps with falling returns | [LIKELY] [NC] |
| Builder Control | $25M building / $50M research: manage the queue | [LIKELY] [TW-spec] [TW-res] |
| Skip | Robux skip prompt on the construction timer; price UNKNOWN | [LIKELY] [AT-wm] |
| 2x Building Speed gamepass | 179 Robux | [CONFIRMED] [ROL] [RDB] |

## Placement rules

| Rule | Detail | Tag |
| --- | --- | --- |
| Grid | Tile grid on the player's plot; footprint must be on green (valid) tiles | [CONFIRMED] [AT-wm] [AT-house] |
| Rotation | R key | [LIKELY] [NC] |
| Footprints | Farm House 4x4 up to Double Turbo Tower 17x12; War Machine Facility large, castle-shaped | [LIKELY] [AT-house] [AT-wm] |
| Inventory | Bought items wait in an Items menu as cards until placed | [CONFIRMED] [AT-wm] [V1-0129] |
| Selling | Sell menu; resale is always 10% of build cost | [LIKELY] [AT-house] [TW-beg] |
| Caps by type | At the cap you can't place more of a building type | [LIKELY] [AT-win] |
| Plot growth | Buy more land with cash; Bigger Plot research ($200M) adds rows on each side; starting size UNKNOWN | [CONFIRMED] [AT-cap] [TW-beg] [TW-res] |
| Radius buffs | Statues buff buildings in a radius; at least half the footprint must be inside; same statues don't stack | [LIKELY] [AT-win] [NC] |

## Factories

Rates are units per 10 s. Rarity is not listed by the source; build times and costs from [TW-fac] unless noted. All [LIKELY] except where a second source agrees.

| Factory | Cost | Build time | Output | Rate | Notes | Tag |
| --- | --- | --- | --- | --- | --- | --- |
| Wheat Farm | $150 | 7 s | Wheat | 6 | Starter | [CONFIRMED] cost [AT-win] [TW-fac] |
| Corn Farm | $150 | 8 s | Corn | 6 | | [LIKELY] |
| Coal Cave | $500 (19 Robux) | 13 s | Coal | 6 | | [LIKELY] [TW-fac] [RDB] |
| Tree Farm | $1,000 | 16 s | Wood | 6 | | [LIKELY] |
| Windmill | $1,800 | 19 s | Flour | 6 | Wheat to Flour chain | [CONFIRMED] chain [AT-cap] [AT-win] |
| Carrot Farm | $6,500 | 21 s | Carrot | 6 | | [LIKELY] |
| Library | $9,000 | 27 s | Books | 6 | | [LIKELY] |
| Oil Rig (factory) | $13,000 | 30 s | Oil | 6 | Not the Oil Rig territory | [LIKELY] |
| Wood Plant | $1,000 (as listed; looks wrong for a 5 min build) | 5 min | Wood / Lumber | 20 | Wood to Logs/Lumber chain | [LIKELY]; cost suspect |
| Iron Cave | $80K (199 Robux) | 20 min | Iron | 6 | | [LIKELY] [TW-fac] [RDB] |
| Cement Plant | $180K | 30 min | Cement | 6 | | [LIKELY] |
| Gold Cave | $450K (349 Robux) | 45 min | Gold | 6 | | [LIKELY] [TW-fac] [RDB] |
| Bank | $1M | 1 h | Coin Bag | 6 | Craft to Capital Bank (3x) | [LIKELY] [TW-fac] [TW-craft] |
| Research Lab | $5M | 1 h 15 min | Research | 6 | | [LIKELY] |
| Diamond Cave | $7.5M (799 Robux) | 1 h 30 min | Diamond | 6 | | [LIKELY] [TW-fac] [RDB] |
| Uranium Cave | $10M (1,299 Robux) | 2 h | Uranium Ore | 15 | Required by reactor | [LIKELY] [TW-fac] [RDB] [AT-cap] |
| Nuclear Reactor | $20M | 3 h | Stable Uranium | 12 | Craft to Fusion Reactor (2x) | [LIKELY] |
| Data Center | $50M | 3 h | Data Cube | 16 | Craft to Super Computer (2x) | [LIKELY] |
| Blackhole Generator | $1B | 24 h | Dark Matter | 48 | | [LIKELY] |
| Area 51 Lab | $7.5B | 48 h | Alien Essence | 30 | Research unlock | [LIKELY] |
| Antimatter Reactor | $50B | 48 h | Antimatter | 16 | Research unlock | [LIKELY] |
| Quantum Core Generator | $250B | 72 h | Quantum Core | 18 | Research unlock | [LIKELY] |
| Supernova Accelerator | $1T | 72 h | Supernova Charge | 21 | Research unlock | [LIKELY] |
| Gamma Ray Accelerator | $50T | 72 h | Gamma Ray | 21 | Research unlock | [LIKELY] |
| Anomaly Facility | $100T | 120 h | Anomaly Cores | 32 | | [LIKELY] |
| Mega Drill | Veteran Crate | 1 h | Oil | 256 | | [LIKELY] |
| Robo Lab | Prototype Crate | 6 h | Robo Heads | 9 | | [LIKELY] |
| Gem Mine | 220 Gems (+15% or +18.75% per copy, cap 5,000) | UNKNOWN | Gems | 4 per 30 min | Conflict on price step | [CONFIRMED] output [TW-bm] [AT-bm] |
| Clone Facility / V2 / Prototype Facility | 950 / 1.2K / 2.5K Gems | UNKNOWN / UNKNOWN / 72 h | Copies your best factory | n/a | +10% price per copy, cap 10,000 | [LIKELY] [TW-bm] [AT-bm] |
| Anomaly Laboratory | $1M | 12 h | Chance every 60 s of a positive mutation on nearby buildings; 25% Supercharged units nearby | n/a | | [LIKELY] [TW-fac] |
| UFO Research Lab | $15M (Alien event only) | 12 h | Mutation chance every 60 s | n/a | | [LIKELY] [TW-fac] |

## Houses

| House | Rarity | Cash | Robux | Civilians | Super Workers (max) | Footprint | Tag |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Farm House | Common | $150 | 2 | +2 | | 4x4 | [CONFIRMED] [TW-house] [PGG] [AT-win] |
| Small House | Common | $300 | 4 | +3 | | 4x4 | [LIKELY] |
| House | Common | $700 | 8 | +4 | | 6x4 | [LIKELY] |
| Villa | Uncommon | $3K | 19 | +5 | | 8x8 | [LIKELY] |
| Apartment Building | Uncommon | $7.5K | 35 | +6 | | 8x6 | [LIKELY] |
| Modern Block | Rare | $40K | 55 | +8 | | 8x6 | [LIKELY] |
| Skyscraper | Epic | $400K | 99 | +10 | | 8x8 | [LIKELY] |
| Helix Tower | Legendary | $2.5M | 159 | +13 | 3 | 8x8 | [LIKELY] |
| The Manor | Mythic | $10M | 239 | +14 | 4 | 8x8 | [LIKELY] |
| Hotel | Mythic | $50M | 399 | +20 | 5 | 14x14 | [LIKELY] |
| Giant Skyscraper | Secret | $1B | 599 | +30 | 7 | 14x14 | [LIKELY] |
| Double Turbo Tower | Secret | $25B | 799 | +55 | 10 | 17x12 | [LIKELY] |
| Grand Hotel | Divine | $125B | 2,499 | +75 | 12 | UNKNOWN | [LIKELY] |
| Alien Skyscraper | Cosmic | Alien Case only | n/a | +60 | Elite Super Workers | UNKNOWN | [LIKELY] |

Sources: [TW-house], footprints [AT-house]. Build times run from 5 s to 48 h [LIKELY] [AT-house]. Civilian cap: 50 at start [CONFIRMED] [AT-win] [TW-beg]; maximum 260 free / 310 with 2x Civilians [LIKELY] [AT-win] [NC] vs 185 / 235 [LIKELY] [MWC] (conflict, probably different versions). Super Worker effect: UNKNOWN.

## Military buildings

See [02-units-and-combat.md](02-units-and-combat.md) for the full table with costs, Robux prices and units.

## Special buildings

| Building | Cost | Build time | Effect | Tag |
| --- | --- | --- | --- | --- |
| Workshop | $10K | Instant | +1 builder | [CONFIRMED] [TW-spec] [AT-win] |
| Storage Center | $50K | 3 min 45 s | Auto-collects nearby; 5,000 cap | [CONFIRMED] existence [AT-win] [AT-cap]; numbers [LIKELY] [TW-spec] |
| Soldier Statue | $100K | 10 min | Military damage in radius (+10%) | [CONFIRMED] [TW-spec] [AT-win] |
| Worker Statue | $100K | 10 min | -10% production time in radius | [CONFIRMED] [TW-spec] [AT-win] |
| Worker Statue V2 | Raid / Invasion crate | 8 min | -20% | [CONFIRMED] [TW-spec] [AT-win] [AT-inv] |
| General Residence | $1M (360 Robux) | 10 min | Enables Generals | [CONFIRMED] [TW-spec] [TW-gen] [MWW] |
| Clans Hub | $250K | 12 h (one source: about 1 h) | Clan HQ; press F | [LIKELY] [TW-spec] [TW-clan] |
| Crafting | $250K | 15 min | Crafting menu; press F | [LIKELY] [TW-spec] [TW-craft] |
| Shopping Center | $5M | 30 min | Auto-buys from shop | [LIKELY] [TW-spec] |
| Command Center | $10M | 15 min | Control armies from the sky | [LIKELY] [TW-spec] |
| Builder Control | $25M | 24 h | Build queue management | [LIKELY] [TW-spec] |
| Construction Yard | Nuclear Crate; Black Market 300 / 1,000 / 2,500 Gems | 12 h | Trucks build defenses (incl. surface-to-air, rocket defense) on captured territories | [LIKELY] [TW-spec] [TW-bm] [TW-toxic] |
| Titan Construction Yard | 1K Gems | 48 h | One Titan Turret on a captured territory | [CONFIRMED] [TW-spec] [TW-bm] |
| Research Booster | 125 Gems | UNKNOWN | +4% to 12% research speed (max 36%) | [LIKELY] [TW-bm] |
| Transport Pad | 180 Gems | UNKNOWN | Trade resources with allies by helicopter; Gem chance | [CONFIRMED] [TW-bm] [AT-bm] |
| Shield Generator | Crafted (500K Dark Matter) | 12 h craft | Intercepts rockets for 5 min | [LIKELY] [TW-craft] |
| Decorations | $200 (Grass) to $20K (Statue); Gem decor 10 to 100 Gems | Instant | Cosmetic; quests ask for some | [CONFIRMED] [TW-spec] [TW-bm] [AT-quest] |

## Rarity ladder

Common, Uncommon, Rare, Epic, Legendary, Mythic, Secret, Divine; special tiers Cosmic/Alien, Limited, Titan [CONFIRMED] [AT-milb] [TW-tier] [TW-mil]. Shop rarity odds UNKNOWN; research adds +20%, +100%, +300% "shop luck" [LIKELY] [TW-res]. Codex saw rarity labels and remaining-stock counts on shop and inventory cards [CONFIRMED] [V1-0100] [V1-0129].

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
