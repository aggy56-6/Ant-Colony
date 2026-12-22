# 00 Overview: Mini War research handoff

Research cut-off: Dec 22, 2026. Mini War ships updates about weekly, so every number here is a snapshot.

**Tags.** [CONFIRMED] = seen in gameplay footage, stated by an official source (the Roblox listing or Roblox's own stats as mirrored by Rolimons/RoTrends), or backed by two independent sites. [LIKELY] = one credible source. [GUESS] = our inference. UNKNOWN = no value found.

**Inputs merged.** (1) Written-source research: about 35 fan-wiki, guide and stats pages, summarized in the [DOC]. (2) A Codex video pass (report "Ant Colony — Gameplay reference research", Dec 22, 2026). Codex visually sampled one 2:03 edited video ([V1-0002]) and listed 13 more videos by metadata only; it did not watch them. Its findings are cited by video timestamp. Its design proposals were moved to file 09.

## Game identity

| Field | Value | Tag |
| --- | --- | --- |
| Title | Mini War (listing title carries changing emoji prefixes such as [💥], [X2❄️], [🎃], [UPD]) | [CONFIRMED] [RBX] [ROL] [VEX] |
| Creator | M&M Community (Roblox group, about 1.3M members) | [CONFIRMED] [RBX] [ROL]; member count [LIKELY] [RDB] |
| Roblox link | https://www.roblox.com/games/131346454575416/Mini-War | [CONFIRMED] [RBX] |
| Place ID | 131346454575416 | [CONFIRMED] [RBX] [ROL] |
| Universe ID | 9837612476 (used by RoTrends and vexu.gg) | [LIKELY] [RTR] [VEX] |
| Created | Mar 5, 2026 | [CONFIRMED] [RTR] [ROL] |
| Genre on Roblox | Simulation / Tycoon | [CONFIRMED] [RTR] [RDB] |
| Status label | "Beta, bugs expected" | [CONFIRMED] [RBX] [PSH] |
| Max players per server | 6 | [CONFIRMED] [ROL] [V1-0002] |
| Visits / favorites | about 386M / 1.3M (Dec 2026) | [CONFIRMED] [RTR] [VEX] |
| Rating | 96.4% of about 870K votes | [CONFIRMED] [RTR] [VEX] |
| Peak concurrent players | 126.3K (RoTrends) vs 107.6K (vexu.gg); date of peak UNKNOWN | [CONFIRMED] that peak was over 100K; exact value conflicts |
| Current concurrent players | about 5.8K to 8.3K (Dec 2026) | [CONFIRMED] [RTR] [VEX] [PSH] |

**Excluded as different games** (similar names or themes; no data from them is used): Merge a Mini Army, Mini Empires, Mini Wars (itch.io), Make a Army, Roll Army to Fight, War Tycoon, Military Base Tycoon, Base Wars, Nuclear Land. Also excluded: the "Mini War Trading Hub" place, which is a separate place in the same experience family [LIKELY] [RDB]; nothing about it is described here.

## One-page summary

Mini War is a persistent, idle-leaning country-building tycoon with real-time army conquest [CONFIRMED] [RBX] [BXI] [TW-hub]. Six players share a server [CONFIRMED]. Each player owns a fixed, grid-based plot (their "country") [CONFIRMED] [AT-wm] [AT-house]. The player has a walking avatar in third person [CONFIRMED] [V1-0029] [TW-res].

The economy is a chain: houses raise the civilian cap, each factory needs one civilian worker, factories stack a material over time, the player collects it and sells it at a shared market board whose prices swing by a percentage every few minutes [CONFIRMED] [AT-win] [PGG] [TW-mkt] [V1-0029]. Cash buys more buildings from a shop whose stock is random by rarity and restocks on a countdown [CONFIRMED] [V1-0100] [TW-res] [AT-win]. Every building is constructed by builder NPCs on a timer that grows from seconds to days [CONFIRMED] [TW-fac] [AT-house].

Military buildings spawn units on their own up to a military cap (20 at start) [CONFIRMED] [AT-cap] [TW-beg] [AT-wm]. Units are grouped into armies and sent from a map screen to territories or other players' bases; they fight automatically [LIKELY] [TW-atk] [AT-wm]. Capturing one of about 31 neutral territories, laid out in rings around a central City, adds civilians and a money multiplier, up to a territory cap [CONFIRMED] [AT-oil] [MWC].

Long-term hooks: a ~110-node timed research tree, a gacha of passive-buff "Generals", crafting, daily quests for Gems, a Gem-only Black Market every 40 to 60 minutes, 15-minute server events, clans, crates and 9 gamepasses [CONFIRMED across files 03 and 06].

## Seven priority facts

| # | Question | Answer | Tag |
| --- | --- | --- | --- |
| 1 | Round-based or persistent? What survives a leave? | Persistent. There is no round end or win screen in any source. Factories keep producing while offline until storage fills, so the player's plot state, cash, research and items are saved. Whether captured territories stay owned after you leave is UNKNOWN (we guess they are released). | Persistent and offline production [CONFIRMED] [BXI] [AT-win] [AT-oil]; save contents [LIKELY]; territory after leave [GUESS] |
| 2 | Players per server; units per player and total | 6 players. Military cap starts at 20 units per player and rises through research (Army Size I to IV adds +2, +3, +5, +5) and Generals. Civilians start capped at 50. Server total UNKNOWN; 6 x 20 = 120 player units at start, plus neutral defenders and event enemies. Most units seen on screen at once: UNKNOWN. | 6 and 20 [CONFIRMED] [ROL] [AT-cap] [TW-beg]; research increments [LIKELY] [TW-res]; total [GUESS] |
| 3 | Individual, group or automatic command? | Group. Units belong to "armies" (army slots are a research path); the player picks a target territory or base on the Country map and sends an army; units engage automatically. No evidence of per-unit orders. Late research "Auto Conquer" captures points in the order clicked. | [LIKELY] [TW-atk] [TW-res] [AT-wm] |
| 4 | Physical character, top-down camera, or both? | Both. A walking third-person avatar visits NPCs and buildings (walk-speed research exists). The map/Country screen picks targets, and a Command Center building lets you "control your armies from the skies". | Avatar [CONFIRMED] [V1-0029] [TW-res]; overhead control [LIKELY] [TW-spec] |
| 5 | Combat per unit in real time or simplified? | Per unit in real time, as far as sources show: each unit type has its own HP, units shoot, rockets have flight times and blast radii, kills are counted per troop. The exact damage formula is UNKNOWN. | [LIKELY] [TW-mil] [AT-wm] [AT-quest] |
| 6 | Bases placed freely, on a grid, or on fixed plots? | Fixed plot per player, with buildings placed on a tile grid inside it. Footprints are in tiles (4x4 to 17x12); the preview must sit on green tiles; R rotates. The plot grows by buying land and by the Bigger Plot research. | [CONFIRMED] [AT-wm] [AT-house] [NC] [AT-cap] |
| 7 | What is saved permanently? | Cash, Gems, placed buildings and their stored output, research progress, Generals, crafted items and inventory, quest progress (daily reset), clan membership and trophies. Taken from what persists across logins in the guides; no source lists the save schema. | [LIKELY] [BXI] [TW-gen] [AT-quest] [TW-clan] |

## Ten facts that matter most for architecture

1. **Persistent per-player state, shared 6-player world.** Save per player; servers are sandboxes with no match lifecycle [CONFIRMED] [ROL] [BXI].
2. **Offline production with a storage cap.** Production must be computable from timestamps (elapsed time x rate, clamped to storage), not only ticked live [CONFIRMED] [AT-win] [AT-oil].
3. **Grid plots with tile footprints and rotation.** A placement system with footprint validation and plot expansion rows [CONFIRMED] [AT-wm] [AT-house].
4. **Timed construction by visible builder NPCs, with a build queue and builder count** (1 at start, up to about 10+ with upgrades); timers from 5 s to 120 h; Robux skip [CONFIRMED] [TW-spec] [TW-res] [AT-house].
5. **Workers bound to factories.** A factory without a civilian does nothing; civilian cap comes from houses, research, territories and Generals [CONFIRMED] [AT-win] [PGG].
6. **Autonomous unit spawners with a military cap,** grouped into a small number of armies sent to targets; real-time per-unit combat with air/ground distinctions (camo tanks can't be hit by air) [LIKELY] [TW-mil] [TW-bm] [TW-res].
7. **Territory ownership as a server-wide state** with capture-by-occupation, a per-player territory cap, and per-territory bonuses that stack into a money multiplier [CONFIRMED] [AT-oil] [MWC].
8. **A big data-driven catalogue.** About 30 factories, 14 houses, 45+ military buildings, 30 special items, about 110 research nodes, 29 Generals, rarities Common to Titan. Everything should be config tables [CONFIRMED] [TW-fac] [TW-mil] [TW-res] [TW-gen].
9. **Server-wide timed systems:** market price re-rolls (minutes), shop restock (about 4 to 5 min), Black Market (40 to 60 min cycle), random 15-minute events, half-hourly raid rolls [CONFIRMED] [TW-mkt] [TW-res] [TW-bm] [AT-wx] [AT-win].
10. **Global modifier stack.** Research, Generals, statues (radius buffs that don't stack), territories, clan research, events and gamepasses all modify the same stats (production speed, income, HP, damage, range, speed, caps). A central modifier system is needed [CONFIRMED] [TW-res] [TW-gen] [AT-win].

## Index

| File | Contents |
| --- | --- |
| [01-core-loop.md](01-core-loop.md) | Loop at each time scale, first 10 minutes, session start/end, leaving and rejoining |
| [02-units-and-combat.md](02-units-and-combat.md) | Every unit, command flow, targeting, caps |
| [03-economy-and-buildings.md](03-economy-and-buildings.md) | Resources, market, every building, placement rules |
| [04-map-and-territory.md](04-map-and-territory.md) | Map layout, territories, capture, NPCs, events, resets |
| [05-multiplayer-and-social.md](05-multiplayer-and-social.md) | Servers, alliances, clans, PvP, trading, exploits |
| [06-progression-and-monetization.md](06-progression-and-monetization.md) | Research, Generals, crafting, quests, crates, gamepasses, products |
| [07-ui-and-controls.md](07-ui-and-controls.md) | HUD, screens, controls |
| [08-player-sentiment.md](08-player-sentiment.md) | Popularity curve, likes and complaints, updates by date, competitors |
| [09-gaps-and-open-questions.md](09-gaps-and-open-questions.md) | Unknowns ranked by architectural impact, conflicts, design suggestions |

Source links used in every file are listed at the bottom of each file.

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
