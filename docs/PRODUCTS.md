# Robux products to create

Everything is built and tested in code. A product shows up in the game as soon as its id is filled in; until then it is hidden or says "Coming soon". Start with as few as you like.

1. Publish the game, then open it on [create.roblox.com](https://create.roblox.com) and go to **Monetization**.
2. **Developer Products**: create each product in the second table. (The passes are done.)
3. Copy each id into `src/shared/Config/ProductIds.luau`, replacing the 0 beside the same key.

You can change a price on the website at any time: the game shows whatever Roblox charges. Every item needs a picture there, see below.

For the products, "Now" is the price in the code, "Advice" is what we would ask at launch; bold where they differ. Nothing was changed: you set the price on the website, and `src/shared/Config/Shop.luau` only holds what is shown until Roblox answers and what the launch check compares with.

## Passes (bought once, kept for ever)

**Done:** all 11 are created and their ids and prices are in the code. They are sold in the Shop window, tab **Passes**.

| Name | Robux | Id | What it does | Why | Key |
| --- | --- | --- | --- | --- | --- |
| Swift Legs | 19 | 2131700089 | Walk half again as fast. | A small first pass; keep it in reach | `swift` |
| Auto Collect | 49 | 2130704033 | Haulers empty every forager for you, and there is room for half as many goods again. | The most wanted comfort in this kind of game; others ask 49 to 299 | `auto_collect` |
| Auto Sell | 49 | 2132902598 | Sells for you above a price you choose, so you never run out of room. | Pairs with Auto Collect; others ask 99 | `auto_sell` |
| Custom Colony | 25 | 2132749598 | Give your colony a name of your own, on its flag for everyone to see. | Only the name needs the pass; colour and emblem are free for all | `custom_colony` |
| Night Shift | 39 | 2130260245 | Twice the offline storage: ants gather twice as much while the player is away. With Auto Collect and Auto Sell together, they also sell for twice as long (4 hours, not 2). | One plain promise; useful to everyone | `night_shift` |
| Bigger Clutches | 59 | 2133032431 | Twice as many workers in every chamber, and room for them all. | Similar passes cost 69 | `double_workers` |
| Fast Diggers | 79 | 2132962500 | Build twice as fast, forever. | Similar passes cost 179; a one-hour boost is 15 | `fast_dig` |
| Quick Minds | 79 | 2132822166 | Research twice as fast, forever. | Similar passes cost 199 | `fast_mind` |
| Busy Foragers | 149 | 2132870729 | Every forager works twice as fast, forever. | As strong as Double Sugar, so the same price | `double_speed` |
| Double Sugar | 149 | 2132858692 | Every sale pays double, forever. | Others ask 150 to 400. Raise it to 199 once people buy it | `double_sugar` |
| Third Throne | 149 | 2131604055 | +1 crowned queen. | For late players; fine | `extra_queen` |

## Developer products (can be bought again)

**Missing:** none of these exists on Roblox yet, so the Honey Pot shows "Coming soon" on them. If you make only a few first, take the five Sugar and five Amber packs: the + beside both counters leads there.

| Name | Now | Advice | What it does | Why | Key |
| --- | --- | --- | --- | --- | --- |
| Starter Pack | 9 | 9 | Two Bullet Ants, more soldiers and new homes: 1 Bullet Ant Den (Rare), 1 Forage Marker (Rare), 2 Nurseries, 2 Soldier Dens, Sugar and Amber. Once per player. | The offer that turns a visitor into a buyer; leave it cheap | `starter_pack` |
| Forager Pack | 19 | 19 | 1 Pollen Works (Rare), an hour of double everything, and Amber. | Fine | `forager_pack` |
| Digger Pack | 19 | 19 | 1 Clay Flats (Rare, room for 45 workers), Sugar and an hour of double digging. | Fine | `digger_pack` |
| Mega Pack | 79 | 79 | 1 Bumble Burrow (Legendary, four Bumblebees), three hours of every boost, a heap of Sugar and Amber. | Fine | `mega_pack` |
| Double Sugar 15 min | 5 | 5 | Every sale pays double for a while. | Cheap way in | `boost_sugar_15` |
| Double Sugar 1 hour | 15 | **9** | Every sale pays double for a while. | One hour of double sales is worth an hour of earnings; Sugar Pouch gives 1.25 hours for 9 | `boost_sugar_60` |
| Double Speed 15 min | 5 | 5 | Foragers work twice as fast for a while. | Cheap way in | `boost_speed_15` |
| Double Speed 1 hour | 15 | **9** | Foragers work twice as fast for a while. | Same reason | `boost_speed_60` |
| Double Digging 15 min | 5 | 5 | Buildings are dug twice as fast for a while. | Cheap way in | `boost_dig_15` |
| Double Digging 1 hour | 15 | **9** | Buildings are dug twice as fast for a while. | Same reason | `boost_dig_60` |
| Finish Digging | 9 | 9 | Everything being dug is done at once. | Fine | `finish_dig` |
| Finish Research | 19 | 19 | What your colony is learning is learned at once. | Fine; late research takes hours | `finish_research` |
| Full Shelves | 15 | **9** | Everything you have unlocked is in stock for five minutes or more. | Lasts 5 to 10 minutes, and buyers still pay Sugar for what they take | `full_shelves` |
| Sugar Pinch | 5 | 5 | Sugar; the amount grows with the colony and is shown in the game. | Cheap way in | `sugar_1` |
| Sugar Pouch | 9 | 9 | Sugar; the amount grows with the colony and is shown in the game. | Fine: bigger packs give more for each Robux | `sugar_2` |
| Sugar Sack | 25 | 25 | Sugar; the amount grows with the colony and is shown in the game. | Fine: bigger packs give more for each Robux | `sugar_3` |
| Sugar Barrel | 59 | 59 | Sugar; the amount grows with the colony and is shown in the game. | Fine: bigger packs give more for each Robux | `sugar_4` |
| Sugar Mountain | 149 | 149 | Sugar; the amount grows with the colony and is shown in the game. | Fine: bigger packs give more for each Robux | `sugar_5` |
| Amber Chip | 5 | 5 | 15 Amber. | Cheap way in | `amber_15` |
| Amber Nugget | 9 | 9 | 40 Amber. | Fine: bigger packs give more for each Robux | `amber_40` |
| Amber Pouch | 29 | 29 | 150 Amber. | Fine: bigger packs give more for each Robux | `amber_150` |
| Amber Boulder | 99 | 99 | 600 Amber. | Fine: bigger packs give more for each Robux | `amber_600` |
| Amber Hoard | 279 | 279 | 2000 Amber. | Fine: bigger packs give more for each Robux | `amber_2000` |
| Common Building | 5 | 5 | One building of this rarity that the player picks in the shop, in stock or not. | Cheap way in | `building_common` |
| Uncommon Building | 9 | 9 | One building of this rarity that the player picks in the shop, in stock or not. | Fine; others go up to 8,999 | `building_uncommon` |
| Rare Building | 19 | 19 | One building of this rarity that the player picks in the shop, in stock or not. | Fine; others go up to 8,999 | `building_rare` |
| Epic Building | 39 | 39 | One building of this rarity that the player picks in the shop, in stock or not. | Fine; others go up to 8,999 | `building_epic` |
| Legendary Building | 79 | 79 | One building of this rarity that the player picks in the shop, in stock or not. | Fine; others go up to 8,999 | `building_legendary` |
| Mythic Building | 149 | 149 | One building of this rarity that the player picks in the shop, in stock or not. | Fine; others go up to 8,999 | `building_mythic` |
| Secret Building | 249 | 249 | One building of this rarity that the player picks in the shop, in stock or not. | Fine; others go up to 8,999 | `building_secret` |
| Divine Building | 399 | 399 | One building of this rarity that the player picks in the shop, in stock or not. | Fine; others go up to 8,999 | `building_divine` |
| Titan Building | 599 | 599 | One building of this rarity that the player picks in the shop, in stock or not. | Fine; others go up to 8,999 | `building_titan` |

## How purchases behave

- Every pack holds buildings. Its card shows them with picture, name, rarity and number, and a window shows them again after buying. A pack that can be bought again never holds more in buildings than its price buys one by one, so single buildings keep their worth.
- One product covers a whole rarity: Roblox only tells us "Rare Building" was paid for, so the game saves the player's pick first.
- Bought boosts only run while the player is in the game, and buying the same one again adds time.
- A receipt is confirmed only after the purchase is saved, so nothing is lost or given twice.
- When there is nothing left to do (Finish Digging with an empty queue), the player gets 3 Amber per Robux instead.
- Queens are rolled with Amber, and Amber can be bought, so queen odds are shown and rolling is off where Roblox forbids paid random items.
- Should a pack ever fail halfway, the player is paid 3 Amber per Robux and Output shows a warning.
- The Mutation Pool works by chance, so its odds are on its card and it can't be bought with Robux where Roblox forbids paid random items.

## Settings for each item
- **Category**: pick the nearest one. **Price**: from the table; 1 Robux is the least Roblox allows for a product.
- **Listed or unlisted**: make every `building_...` product **unlisted**. Bought on the website, the game would not know which building was meant. The rest may be listed.
- **Managed pricing** (regional prices and price tests) can stay on: the game always shows the price Roblox really charges.
- **Free trials for passes** are off unless you turn them on. The game re-checks passes at every visit, so a trial ends properly.

## Pictures needed
512 x 512, jpg or png, the drawing inside a circle. 43 items, but 20 pictures are enough:
- **11 passes, one each**: golden arrows; crumbs in a basket; a coin purse; a red flag; a moon over a mound; eggs; a shovel; a bulb; a running worker; two sugar cubes; a crown.
- **4 packs**: a small, a green, a brown and a big open chest.
- **5 to share**: a Sugar pile (5 sizes), an Amber gem (5 sizes), a clock (all boosts and the two "Finish" items), a shop shelf (Full Shelves), a mound in a coloured frame (the 9 buildings).

The game's own icons are in `assets/pictures`.

## Ideas for after launch
- A "Night Market reroll" for 15 Robux needs no new art. It is a paid random item, so it needs the odds shown and the region check that queens already have.
- A paid private server costs nothing to add: it is a website setting (`docs/LAUNCH.md`).
- No subscription yet: it only pays off once people come back for weeks.

Compared with: Mini War (`docs/research/06`), [War Tycoon](https://www.sportskeeda.com/roblox-news/7-best-roblox-war-tycoon-gamepasses-to-use-august-2024), Roblox's pages on [passes](https://create.roblox.com/docs/production/monetization/passes), [developer products](https://create.roblox.com/docs/production/monetization/developer-products) and [paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items).
