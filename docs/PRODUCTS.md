# Robux products to create

Everything is built and tested in code. A product shows up in the game as soon as its id is filled in; until then it is hidden or says "Coming soon". Start with as few as you like.

1. Publish the game, then open it on [create.roblox.com](https://create.roblox.com) and go to **Monetization**.
2. **Passes**: create each pass in the first table. **Developer Products**: create each product in the second.
3. Copy each id into `src/shared/Config/ProductIds.luau`, replacing the 0 beside the same key.

You can change a price on the website at any time: the game shows whatever Roblox charges. Every item needs a picture there; any square image will do to begin with.

## Passes (bought once, kept for ever)

| Name | Robux | What it does | Key |
| --- | --- | --- | --- |
| Swift Legs | 19 | Walk half again as fast. | `swift` |
| Auto Collect | 25 | Haulers empty every forager for you. | `auto_collect` |
| Auto Sell | 35 | Sells for you above a price you choose, so your stores never fill up. | `auto_sell` |
| Custom Colony | 39 | Name your colony and pick any colour and emblem. | `custom_colony` |
| Night Shift | 39 | Your colony keeps earning for 12 hours while you are away, not 2. | `night_shift` |
| Bigger Clutches | 49 | +150 worker cap and double workers per chamber. | `double_workers` |
| Fast Diggers | 59 | Build twice as fast, forever. | `fast_dig` |
| Quick Minds | 69 | Research twice as fast, forever. | `fast_mind` |
| Busy Foragers | 129 | Every forager works twice as fast, forever. | `double_speed` |
| Double Sugar | 149 | Every sale pays double, forever. | `double_sugar` |
| Third Throne | 149 | +1 crowned queen. | `extra_queen` |

## Developer products (can be bought again)

| Name | Robux | What it does | Key |
| --- | --- | --- | --- |
| Starter Pack | 9 | Everything a new colony wants. | `starter_pack` |
| Forager Pack | 19 | An hour of double everything, and Amber to spend. | `forager_pack` |
| Digger Pack | 19 | Sugar for new buildings and an hour of double digging. | `digger_pack` |
| Mega Pack | 79 | Three hours of every boost, a heap of Sugar and Amber. | `mega_pack` |
| Double Sugar 15 min | 5 | Every sale pays double for a while. | `boost_sugar_15` |
| Double Sugar 1 hour | 15 | Every sale pays double for a while. | `boost_sugar_60` |
| Double Speed 15 min | 5 | Foragers work twice as fast for a while. | `boost_speed_15` |
| Double Speed 1 hour | 15 | Foragers work twice as fast for a while. | `boost_speed_60` |
| Double Digging 15 min | 5 | Buildings are dug twice as fast for a while. | `boost_dig_15` |
| Double Digging 1 hour | 15 | Buildings are dug twice as fast for a while. | `boost_dig_60` |
| Finish Digging | 9 | Everything being dug is done at once. | `finish_dig` |
| Finish Research | 19 | What your colony is learning is learned at once. | `finish_research` |
| Full Shelves | 15 | Every building you have unlocked is in stock until the next restock. | `full_shelves` |
| Sugar Pinch | 5 | Sugar; the amount grows with the colony and is shown in the game. | `sugar_1` |
| Sugar Pouch | 9 | Sugar; the amount grows with the colony and is shown in the game. | `sugar_2` |
| Sugar Sack | 25 | Sugar; the amount grows with the colony and is shown in the game. | `sugar_3` |
| Sugar Barrel | 59 | Sugar; the amount grows with the colony and is shown in the game. | `sugar_4` |
| Sugar Mountain | 149 | Sugar; the amount grows with the colony and is shown in the game. | `sugar_5` |
| Amber Chip | 5 | 15 Amber. | `amber_15` |
| Amber Nugget | 9 | 40 Amber. | `amber_40` |
| Amber Pouch | 29 | 150 Amber. | `amber_150` |
| Amber Boulder | 99 | 600 Amber. | `amber_600` |
| Amber Hoard | 279 | 2000 Amber. | `amber_2000` |
| Common Building | 5 | One building of this rarity that the player picks in the shop, in stock or not. | `building_common` |
| Uncommon Building | 9 | One building of this rarity that the player picks in the shop, in stock or not. | `building_uncommon` |
| Rare Building | 19 | One building of this rarity that the player picks in the shop, in stock or not. | `building_rare` |
| Epic Building | 39 | One building of this rarity that the player picks in the shop, in stock or not. | `building_epic` |
| Legendary Building | 79 | One building of this rarity that the player picks in the shop, in stock or not. | `building_legendary` |
| Mythic Building | 149 | One building of this rarity that the player picks in the shop, in stock or not. | `building_mythic` |
| Secret Building | 249 | One building of this rarity that the player picks in the shop, in stock or not. | `building_secret` |
| Divine Building | 399 | One building of this rarity that the player picks in the shop, in stock or not. | `building_divine` |
| Titan Building | 599 | One building of this rarity that the player picks in the shop, in stock or not. | `building_titan` |

## How purchases behave

- One product covers a whole rarity: Roblox only tells us "Rare Building" was paid for, so the game saves the player's pick first.
- Bought boosts only run while the player is in the game, and buying the same one again adds time.
- A receipt is confirmed only after the purchase is saved, so nothing is lost or given twice.
- When there is nothing left to do (Finish Digging with an empty queue), the player gets 3 Amber per Robux instead.
- Queens are rolled with Amber, and Amber can be bought, so queen odds are shown and rolling is off where Roblox forbids paid random items.
