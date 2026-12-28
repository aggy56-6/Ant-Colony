# Reading the numbers

The game reports by itself; there is nothing to switch on. It only works in the published game, not in Studio. Charts fill after about a day; **View Events** at the top of a chart page shows events within minutes, so use that to see that it works.

Open the game on [create.roblox.com](https://create.roblox.com), then **Analytics**.

## Look at these first
| Question | Where | Good to know |
| --- | --- | --- |
| Do people come back? | Retention | Half of all Roblox games keep about 10% on day 1 and under 2% on day 7. Aim for 15% and 4%. |
| How long do they stay? | Engagement | The middle game has about 7 minutes a session. Aim for 12 or more. |
| Where do new players leave? | Funnels > Onboarding, then FirstMinutes, then FirstHour | See below. |
| Does it run well? | Performance | Crashes and frame rate, by device. |

Sources: [GameAnalytics' Roblox report](https://www.gameanalytics.com/cn/reports/2025-roblox-report), [Roblox on funnels](https://create.roblox.com/docs/production/analytics/funnel-events). Roblox also compares you with similar games on the same pages; trust that more than a general number. Under about 100 new players, one person moves the chart: wait.

## Funnels
Read a funnel from left to right and find the **biggest drop between two bars**. Fix that one, publish, wait two days, look again.

| Funnel | Steps | If many stop |
| --- | --- | --- |
| Onboarding | joined, first forager, collected, sold, gift, barracks, army, camp, bought, researched, 10 minutes | The FirstMinutes funnel says at which card. Hoped for: 80% sell, 50% take a camp. |
| FirstMinutes | Every card, from "arrived" to "finished" | *arrived > game_ready*: loading is too slow. *place* or *barracks*: placing is hard, look at phones. Since December 27 *still*, *whichArmy*, *power* and *help* are no longer shown and count as passed. *camp > march*: the war is unclear. |
| FirstHour | tutorial over, second forager works, first goal claimed, first skill, second place, 30 minutes, 60 minutes | It says how far people got: whoever reaches a later step counts at the earlier ones too. *tutorial_over > second_forager_works*: after the tutorial they don't know what to do; the goal at the top must be clearer. *first_goal > first_skill*: skills are too dear or not noticed. *30 > 60 minutes*: the middle is slow; look at LastMoments. |
| FirstWar | barracks, army, place, garrison, well/lab/fort, Picnic | Camps are too hard, or there is no reason to fight. |
| NightMarket | was here at night, opened the stall, bought, bought five | *opened* low: nobody notices it. *bought* low: too dear or too dull. |
| Queens | learned the court, built it, first queen, crowned, ten rolls | Too expensive too early. |
| Prestige | in sight, can prestige, opened it when ready, did it, twice, five times | *in_sight > can_prestige*: the last stretch is too long. *can > opened*: they don't notice it. *opened > did_it*: they fear for what they lose; say better what stays. |
| PassCard | a card suggested a pass: shown, "Have a look" tapped, prompt, bought. Break down by Custom Field 3 = the pass | *shown > tapped* under 3%: the words or the moment are wrong for that pass. *tapped > prompt*: the card promises more than the shop shows. |
| RobuxShop | the Honey Pot and the Shop's Passes tab: opened, looked for 3 seconds, prompt, bought | *looked > prompt*: the offers don't tempt. *prompt > bought*: the price. |
| ComeBack | Played on 1, 2, 3, 7, 14, 30 different days | Compare with Retention. |

**Break down by** Custom Field 1 (phone, tablet, computer, console) and 2 (how far the colony is). Onboarding has only Field 1, and only for players since December 27; FirstMinutes always had both. In RobuxShop, open the funnel for people, not sessions, to see how many ever bought.

Someone who skips the tutorial stops in its funnel at that card, so check TutorialSkipped before you blame the card. Players from before the release count as finished.

## Custom events (Analytics > Custom)
| Event | Value | Fields |
| --- | --- | --- |
| SessionEnd | minutes played | what they were doing, how far, how long |
| Visit | days since the first visit | device, how far, age of the save |
| TutorialSkipped | seconds after joining | at which card, device |
| LastMoments | minutes played | what went wrong in the last 3 minutes, the last thing done, how long |
| FirstVisitEnd | minutes of the very first visit | how far it got in FirstHour, how long, device |
| SecondVisit | days since the first | the same three, **of that first visit** |
| Milestone | minutes played until then | which one, device |
| Walkthrough | steps done | which one, "offered", "started", "finished" or "put_off", device |
| AmberRain | Amber won | "saw it" or "collected", how far, device |
| OfferShown, OfferBought, OfferClosed | Robux | product, how far, device. "card: swift" = only a card that suggested it |
| LeftWhileLoading | seconds waited | |
| Prestiged | the level reached | hours played in all, device |

**Where do people quit?** (Analytics > Explore) SessionEnd, count, broken down by Custom Field 1. "tutorial_dig" is a card, "research" an open window, "at home" just walking, "idle" two minutes without a touch, "loading" never got in. Filter on Custom Field 3 = "2 1 to 5 min" to see only those who left early: that list is your to-do list.

**What drove them away?** LastMoments, count, by Custom Field 1, filtered to visits under 5 minutes. "not enough Sugar": things are too dear, or it is unclear how to earn. "stores full": they don't know that they must sell. "lost land", "attacked": the wild colonies are too rough. "was refused": the game said no to something; Custom Field 2 is the last thing that did work. "nothing": boredom or no goal, so look at where they were in SessionEnd.

**What makes people come back?** For each value of Custom Field 1, divide SecondVisit by FirstVisitEnd. If 30% of those who reached "first_skill" come back and 8% of the others, get everyone to a first skill sooner. Do the same with Custom Field 2: it shows how long a first visit has to be. A SecondVisit counts once, on the first later day (UTC), so wait a few days before you divide.

**Do people reach the good parts, and when?** Milestone: the count says how many, the average value after how many minutes. Something fun that comes on average after 60 minutes, while most leave after 12, should come sooner.

**Do walkthroughs help?** Walkthrough, by Custom Field 2, for one lesson at a time. Many "offered", few "started": wrong moment. Many "started", few "finished": the average value of "put_off" says after how many steps they gave up; that step is unclear.

**Is the Amber Rain noticed?** AmberRain: "collected" divided by "saw it". Under half: people don't see what to do.

**Which offer works?** OfferBought divided by OfferShown, by product. Under 2% is weak. Leave out the ones that begin with "card:". Many OfferClosed for one product: try a lower price.

## Economy (Analytics > Economy)
Sugar and Amber, in and out, with where from ("sales", "bosses", "sold_queens", "robux") and what for ("buildings", "research", "queens", "night_market"). Sent every five minutes and on leaving.
- Far more Sugar in than out: late players have nothing to buy.
- Amber balance near zero with few sales: free Amber is too rare to teach people what it is for.

## For whoever changes the code
Names are in `src/shared/Config/Tracking.luau`. After the release only add steps at the end; to change a funnel, give it a new name. Roblox takes at most 10 funnels (**all 10 used**; before the release NightMarket is the one to give up for another) and 100 event names (14 used). New one-time moments go into `Tracking.milestones`: they cost no name.

**By device, December 26** (joined 24 to 26): stuck at the first building 13% on computers, 38% on phones, 35% on tablets; left during the first fight 23, 38 and 24%; finished 17, 5 and 7%. Three of four players are on touch screens.
