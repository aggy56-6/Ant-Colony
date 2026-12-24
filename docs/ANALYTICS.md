# Reading the numbers

The game reports by itself; there is nothing to switch on. It only works in the published game, not in Studio. Charts fill after about a day; **View Events** at the top of a chart page shows events within minutes, so use that to see that it works.

Open the game on [create.roblox.com](https://create.roblox.com), then **Analytics**.

## Look at these first
| Question | Where | Good to know |
| --- | --- | --- |
| Do people come back? | Retention | Half of all Roblox games keep about 10% on day 1 and under 2% on day 7. Aim for 15% and 4%. |
| How long do they stay? | Engagement | The middle game has about 7 minutes a session. Aim for 12 or more. |
| Where do new players leave? | Funnels > Onboarding, then FirstMinutes | See below. |
| Does it run well? | Performance | Crashes and frame rate, by device. |

Sources: [GameAnalytics' Roblox report](https://www.gameanalytics.com/cn/reports/2025-roblox-report), [Roblox on funnels](https://create.roblox.com/docs/production/analytics/funnel-events). Roblox also compares you with similar games on the same pages; trust that more than a general number. Under about 100 new players, one person moves the chart: wait.

## Funnels
Read a funnel from left to right and find the **biggest drop between two bars**. Fix that one, publish, wait two days, look again.

| Funnel | Steps | If many stop |
| --- | --- | --- |
| Onboarding | joined, first forager, collected, sold, gift, barracks, army, camp, bought, researched, 10 minutes | The FirstMinutes funnel says at which card. Hoped for: 80% sell, 50% take a camp. |
| FirstMinutes | Every card, from "arrived" to "finished" | *arrived > game_ready*: loading is too slow. *place* or *barracks*: placing is hard, look at phones. *still* or *whichArmy*: the question is not understood. *camp > march*: the war is unclear. |
| FirstWar | barracks, army, place, garrison, well/lab/fort, Picnic | Camps are too hard, or there is no reason to fight. |
| NightMarket | was here at night, opened the stall, bought, bought five | *opened* low: nobody notices it. *bought* low: too dear or too dull. |
| Queens | learned the court, built it, first queen, crowned, ten rolls | Too expensive too early. |
| RobuxShop | opened, looked for 3 seconds, prompt, bought | *looked > prompt*: the offers don't tempt. *prompt > bought*: the price. |
| ComeBack | Played on 1, 2, 3, 7, 14, 30 different days | Compare with Retention. |

**Break down by** Custom Field 1 (phone, tablet, computer, console) and 2 (how far the colony is). In RobuxShop, open the funnel for people, not sessions, to see how many ever bought.

Someone who skips the tutorial stops in its funnel at that card, so check TutorialSkipped before you blame the card. Players from before the release count as finished.

## Custom events (Analytics > Custom)
| Event | Value | Fields |
| --- | --- | --- |
| SessionEnd | minutes played | what they were doing, how far, how long |
| Visit | days since the first visit | device, how far, age of the save |
| TutorialSkipped | seconds after joining | at which card, device |
| OfferShown, OfferBought, OfferClosed | Robux | product, how far, device |
| LeftWhileLoading | seconds waited | |
| Prestiged | the level reached | hours played in all, device |

**Where do people quit?** SessionEnd, count, broken down by Custom Field 1. "tutorial_dig" is a card, "research" an open window, "at home" just walking, "idle" two minutes without a touch, "loading" never got in. Filter on Custom Field 3 = "2 1 to 5 min" to see only those who left early: that list is your to-do list.

**Which offer works?** OfferBought divided by OfferShown, by product. Under 2% is weak. Many OfferClosed for one product: try a lower price.

## Economy (Analytics > Economy)
Sugar and Amber, in and out, with where from ("sales", "bosses", "sold_queens", "robux") and what for ("buildings", "research", "queens", "night_market"). Sent every five minutes and on leaving.
- Far more Sugar in than out: late players have nothing to buy.
- Amber balance near zero with few sales: free Amber is too rare to teach people what it is for.

## For whoever changes the code
Names are in `src/shared/Config/Tracking.luau`. After the release only add steps at the end; to change a funnel, give it a new name. Roblox takes at most 10 funnels (7 used) and 100 event names (8 used).
