# Badges to create

Twenty badges, easiest first. The code is finished: a badge starts working as soon as its id is filled in, and players who earned it before that get it at their next visit. Nothing happens for a badge whose id is still 0.

## How
1. On [create.roblox.com](https://create.roblox.com) open the game, then **Engagement > Badges > Create Badge**.
2. Paste the name and description from the table, add a picture (512 x 512; Roblox cuts it to a circle, so keep the drawing in the middle) and create it.
3. In the list, press **...** on the badge > **Copy Asset ID**, and put the number in `src/shared/Config/BadgeIds.luau` beside the same key. Publish.
4. Run the launch check (`docs/LAUNCH.md`, step 13). It names every id that is missing, doubled or wrong.

**Cost:** five a day are free for each game (the day starts at midnight GMT); each one after that costs 100 Robux. Do five a day as in the "Day" column and all twenty are free. All at once would cost 1,500 Robux. [Roblox's page](https://create.roblox.com/docs/production/publishing/badges)

## The list
**Done:** the ten of days 1 and 2, ids filled in. **Missing:** the ten of days 3 and 4.

| Day | Name | Description | Icon idea | Level | Key |
| --- | --- | --- | --- | --- | --- |
| 1 | First Crumbs | Dig your first forager and gather what it brings home. | A pile of cookie crumbs with a tiny ant on top | Very easy | `first_forager` |
| 1 | Sweet Deal | Sell your first goods at the Market Log. | A sugar cube with a coin-gold shine | Very easy | `first_sale` |
| 1 | Flag Planted | Raise your flag over a place in the yard. | A red flag on a pebble | Very easy | `first_camp` |
| 1 | Bright Idea | Teach your colony its first instinct. | A light bulb with a green sprout in it | Very easy | `first_instinct` |
| 1 | Better Together | Play in the same yard as a friend. | A blue and a red ant, heads together | Easy | `together` |
| 2 | Night Owl | Buy something at the Night Market. | The moth under a crescent moon | Easy | `night_market` |
| 2 | Royal Visit | Welcome your first queen to the court. | A queen peeking out of a doorway | Easy | `first_queen` |
| 2 | Giant Slayer | Help bring down a boss. | A cracked mantis claw | Easy | `first_boss` |
| 2 | Sugar Millionaire | Earn a million Sugar in all. | A tower of sugar cubes | Medium | `millionaire` |
| 2 | Collector | Own 40 different kinds of buildings. | An open book full of little mounds | Medium | `collector` |
| 3 | Seven Days Underground | Play on seven different days. | A calendar page with an ant and a 7 | Medium | `week` |
| 3 | Supercolony | Join or found a supercolony. | Three flags on one mound | Medium | `supercolony` |
| 3 | Lunch Is Served | Capture the Picnic. | A sandwich carried by ants | Very hard | `picnic` |
| 3 | Pest Control | Help bring down every kind of boss. | Termite, mantis and wasp in a row | Hard | `all_bosses` |
| 3 | Royal Family | Welcome ten different queens. | Crowns in a ring | Hard | `royal_family` |
| 4 | Ten Thousand Jaws | Beat 10,000 enemy soldiers. | Two crossed mandibles | Hard | `veteran` |
| 4 | Titan | Own a Titan building. | A giant beetle over a tiny mound | Very hard | `titan` |
| 4 | Hive Mind | Learn every instinct. | A glowing ant head with a tree in it | Very hard | `all_instincts` |
| 4 | Sugar Trillionaire | Earn a trillion Sugar in all. | A mountain of sugar with a gold flag | Very hard | `trillionaire` |
| 4 | ??? | Someone in the yard never blinks. Pay him a visit. | Only a black question mark on green | Secret | `secret` |

## Good to know
- A badge can't be taken back or earned twice. Don't delete one: players lose it from their profile.
- "???" is earned by walking up to the garden gnome. Keep that out of the description.
- Studio never awards badges. Test with one badge in the published game: sell something and wait ten seconds.
- What earns each one is in `src/shared/Config/Badges.luau`. Making one easier later is safe; making one harder is unfair to those who come after.
