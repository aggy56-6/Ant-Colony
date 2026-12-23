# Going public

Do the steps in order. **Must** = the game breaks or can't be released without it. *Can wait* = fine after launch day.

## The one thing to know first
Roblox shows a new game only to **age-checked players of 16 and over and your trusted friends** at first. To reach ages 5 to 15 Roblox asks for all of this ([its page](https://create.roblox.com/docs/production/publishing/publish-games-and-places)):
- your ID verified (over 18: an ID card or passport) and 2-Step Verification on;
- the full questionnaire answered (step 8);
- a **refundable deposit** (1,000 Robux when we looked) or two months of Roblox Plus/Premium;
- **enough different players of 16 or over, active and age-checked, within 60 days**. Sources name 100 or 250, and Roblox has changed it before: the number that counts is the one on your own Manage Audience page.

So tomorrow is a release to 16+. Start ID and 2-Step today, and spend the first days finding those players. Progress is shown under **Publish Settings > Manage Audience**.

## Before
| # | | Do this | Good when |
| --- | --- | --- | --- |
| 1 | **Must** | Your account: ID check, 2-Step Verification, at least 2 days old. If a group should own the game, publish it there now; moving later is hard. | Settings show both |
| 2 | **Must** | Get the final code: merge the pull request, `git pull`, open the published place, `rojo serve`, Connect. | Output has no red lines |
| 3 | **Must** | Save the map once more in View > Command Bar: `require(game.ServerScriptService.Server.Map).save()` | Output says the map is saved |
| 4 | **Must** | Studio > Game Settings > Security: turn on *Enable Studio Access to API Services*. Leave *HTTP requests* and *third party teleports* off. | |
| 5 | **Must** | File > Publish to Roblox. | |
| 6 | **Must** | Website > your game > Places > start place > **Server Size 6**. The yard has six plots; a seventh player would be sent away. | It says 6 |
| 7 | **Must** | Access: Computer, Phone and Tablet on. Console on if a controller test went well. VR off. | |
| 8 | **Must** | Content questionnaire, answers below. | A rating appears |
| 9 | **Must** | Name, description, icon and thumbnails, below. | |
| 10 | **Must** | Sounds and pictures: open the *published* game on your phone. If sounds or icons are missing, open each file on the website > Permissions > add the game. | All there in the app |
| 10b | *Can wait* | Upload `assets/pictures/sheet_8.png` and `sheet_10.png` and put their ids in `Config/Pictures` (`docs/PICTURES.md`). Until then phones draw the queens and the Night Market barracks and the two star buildings of the daily rewards live, a little less sharp. | They look crisp on a phone |
| 11 | *Can wait* | Passes and products, `docs/PRODUCTS.md`. Best on day one: Starter Pack, Auto Collect, Double Sugar, Auto Sell, two Amber and two Sugar packs, the boosts. | Prices show in the game |
| 12 | *Can wait* | Badges, `docs/BADGES.md`. Five a day are free, so start today. | |
| 13 | **Must** | Launch check, in the command bar with the place open: `require(game.ServerScriptService.Server.LaunchCheck).run()` | No line starts with FIX |
| 14 | **Must** | `docs/STUDIO_CHECKLIST.md`: the first five minutes, two players, a phone, speed. The engine has never run this code for long. | Nothing red |
| 15 | **Must** | A closed test: keep the game private, invite 5 to 10 friends (File > Invite early testers), play together for an hour. Leave, come back, buy one thing for 5 Robux. | Everything is still there |
| 16 | *Can wait* | Private servers: on, 49 Robux a month, or free to start with. Changing the price later cancels running subscriptions. | |
| 17 | *Can wait* | Genre: Simulation > Tycoon. Localisation: turn on automatic translation. Social links: only to pages you look after; Roblox shows them to 13+. A group to follow. | |
| 18 | **Must** | Publish again, then set the audience to **Public**. | A friend can find it |

Studio saves are kept apart from the real game: you start fresh there, as everybody does.

**Codes.** FIRSTDIG (50 Amber) and SUGARRUSH (2,500 Sugar) work from the first minute. Put one in the description. They are readable for cheaters, so never make a "secret" code worth much.

## Questionnaire: suggested answers
Answer what you see; the wording changes now and then.
- **Violence**: yes. *Repeated*, *mild*, *not realistic*, against animals or creatures, not people. Ants bump and bite, the loser falls over and fades. No blood.
- **Fear**: no, or mild: bosses are big bugs.
- **Crude humour, romance, alcohol, bad language, political or sensitive topics**: no.
- **Gambling**: no, neither playable nor as decoration.
- **Paid random items**: **yes**. Queens are drawn with Amber, and Amber can be bought. Odds are shown first, and it is switched off where it is not allowed. The Mutation Pool also works by chance.
- **Chat and social hangout**: only Roblox's own chat; players can name colonies and armies, filtered by Roblox.

Expected: **Mild**. Answer again whenever an update changes one of these. ([Roblox's guide](https://create.roblox.com/docs/production/promotion/content-ratings))

## Name
"Ant Colony" is a plain description that others use too, and hard to find. Checked with web searches on December 23, 2026, which do not see every Roblox game: **search each one in Roblox yourself before choosing.**

| Name | Found |
| --- | --- |
| **Picnic Wars** (our pick) | An indie game on itch.io; no Roblox game found |
| Crumb Kingdom | Nothing found |
| Mound Wars | Nothing found |
| Backyard Ant War | Nothing exact, but "Ant War" exists on Roblox |
| Build an Ant Colony | Nothing exact, but "Build an Ant Empire" and "Grow a Colony" exist on Roblox |

Avoid "Ants", "Ant Simulator", "Ant Tycoon", "Ant World" and "Ants Empire": taken. A tag such as "[NEW]" may go in front; the name must not promise what isn't in the game.

## Description, ready to paste
> Start with one crumb. End with the whole yard!
>
> BUILD your mound: dig foragers, chambers and barracks on your own land.
> FIGHT for the yard: send your army to camps, forts and the giant Picnic in the middle.
> GROW your colony: teach it new instincts, welcome queens and hire strange insects at the Night Market.
>
> - Your ants keep working while you are away
> - Beat the termite king, the mantis and the wasp queen
> - Ally with friends or found a supercolony
> - Play on phone, tablet, computer or with a controller
>
> Code: FIRSTDIG for 50 free Amber
>
> Contains optional purchases, including random items bought with Amber.

## Pictures
- **Icon**: 512 x 512, `docs/thumbnails/icon-1-happy-worker.png` first; keep `icon-2-angry-soldier.png` to compare after a week.
- **Thumbnails**: 1920 x 1080, all four in `docs/thumbnails`; `thumb-3-raid-the-picnic.png` first. A video can follow.

## Launch day and the day after
1. Join the live game yourself, on a computer and on a phone. Sell something, leave, come back.
2. Website > Analytics > **View Events**: "Tutorial" and "Visit" should appear within minutes (`docs/ANALYTICS.md`).
3. Error report: anything that repeats goes to us with its text.
4. **Publishing an update**: after publishing, Configurations > Server management > **Restart servers**, *only outdated versions*, with a few minutes' delay. Players keep everything; the game saves before it closes. Never do it in the busiest hour.
5. "Your colony is still being saved by another yard" for more than a few minutes means that a server crashed; it clears itself within ten minutes.
6. **Something is badly wrong**: Places > start place > Version history, restore the last good version, then restart servers.
7. After a day: SessionEnd by "doing" for visits under five minutes. After two: the first retention number. Change one thing at a time.
8. If Roblox sends a "right to erasure" request: Data Stores Manager > store `AntColony_v1`, delete the key `p_` followed by the number in the message, and answer it. If that player was in a supercolony, their name is also in store `AntColonyGroups_v1`; ask us to take it out.
9. Before advertising: only once day 1 retention is over about 12% and nobody reports lost saves. Ads before that pay for people who leave.
