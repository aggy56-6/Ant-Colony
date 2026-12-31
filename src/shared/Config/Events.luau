--!strict
local Types = require(script.Parent.Parent.Types)
local Events = { list = {} :: { Types.EventDef }, byId = {} :: { [string]: Types.EventDef } }

local defs: { Types.EventDef } = {
	{
		id = "rain",
		name = "Summer Rain",
		desc = "Foragers work 30% faster, and soldiers hit 20% harder",
		chance = 20,
		duration = 600,
		modifiers = {
			{ stat = "forage.rate", op = "pct", value = 0.3 },
			{ stat = "unit.damage", op = "pct", value = 0.2 },
		},
		marketShift = 0,
		sky = "rain",
	},
	{
		id = "bloom",
		name = "Great Bloom",
		desc = "All foragers work 50% faster",
		chance = 14,
		duration = 480,
		modifiers = { { stat = "forage.rate", op = "pct", value = 0.5 } },
		marketShift = 0,
		sky = "bloom",
	},
	{
		id = "drought",
		name = "Dry Spell",
		desc = "Foragers are 40% slower, but everything sells for 30% more",
		chance = 10,
		duration = 480,
		modifiers = { { stat = "forage.rate", op = "pct", value = -0.4 } },
		marketShift = 0.3,
		sky = "drought",
	},
	{
		id = "termites",
		name = "Termite Invasion",
		desc = "Break their outposts, then bring down the Termite King",
		chance = 17,
		duration = 900,
		modifiers = {},
		marketShift = 0.1,
		boss = "boss_termite_king",
		outposts = 3,
		sky = "dusk",
	},
	{
		id = "mantis",
		name = "The Old Mantis",
		desc = "It has come for the Picnic. Every colony is needed.",
		chance = 17,
		duration = 900,
		modifiers = {},
		marketShift = 0,
		boss = "boss_mantis",
		sky = "storm",
	},
	{
		id = "wasps",
		name = "Wasp Season",
		desc = "The Matriarch claims the Picnic",
		chance = 14,
		duration = 900,
		modifiers = { { stat = "unit.speed:flying", op = "pct", value = 0.2 } },
		marketShift = 0,
		boss = "boss_wasp_queen",
		sky = "haze",
	},
	{
		id = "digging",
		name = "Digging Day",
		desc = "You build twice as fast",
		chance = 22,
		duration = 600,
		modifiers = { { stat = "build.speed", op = "mult", value = 2 } },
		marketShift = 0,
		sky = "digging",
	},
	{
		id = "lucky",
		name = "Lucky Shop",
		desc = "Rare buildings come more often. Look each time the shop restocks!",
		chance = 20,
		duration = 900, -- five restocks
		modifiers = {
			{ stat = "shop.luck", op = "mult", value = 3 },
			{ stat = "shop.steps", op = "add", value = 1 },
		},
		marketShift = 0,
		sky = "lucky",
	},
	{
		id = "helpers",
		name = "Helping Hands",
		desc = "40 extra workers for everyone, and all work 25% faster",
		chance = 18,
		duration = 600,
		modifiers = {
			{ stat = "workers.bonus", op = "add", value = 40 },
			{ stat = "forage.rate", op = "pct", value = 0.25 },
		},
		marketShift = 0,
		sky = "helpers",
	},
	{
		id = "sugar",
		name = "Sugar Rush",
		desc = "Everything sells for 60% more. Sell now!",
		chance = 18,
		duration = 480,
		modifiers = {},
		marketShift = 0.6,
		sky = "sugar",
	},
	{
		id = "shower",
		name = "Amber Rain",
		desc = "Run over the falling tokens! At the end they turn into Amber",
		chance = 20,
		duration = 110, -- the waves are in Config/Rain
		modifiers = {},
		marketShift = 0,
		drops = true,
		sky = "amber",
	},
}
for _, def in defs do
	table.insert(Events.list, def)
	Events.byId[def.id] = def
end
-- What a fallen boss pays each player: `base` for helping, and up to `most` more by damage dealt, in full from a share of
-- `full` of its health on. Helping = `effort` seconds of what one's own whole army deals: the same for a small army as
-- for a giant one, and more than a token hit. The most that army was worth during the fight counts, so hiding barracks
-- changes nothing.
Events.bossShare = { base = 15, most = 45, full = 0.35, effort = 5 }
-- `share` of the boss's health, `effort` in seconds of the own army. 0 = not enough to be paid.
function Events.bossAmber(share: number, effort: number): number
	local pay = Events.bossShare
	if effort < pay.effort then
		return 0
	end
	return pay.base + math.floor(pay.most * math.min(1, share / pay.full) + 0.5)
end
Events.outpostAmber = 10
-- Termite outposts sit between the axes, clear of every territory. angle is in sectors past an axis.
Events.outpost = {
	name = "Termite Outpost",
	radius = 26,
	angle = 0.25,
	distance = 345,
	defenders = { { unit = "termite", count = 4 }, { unit = "termite_gunner", count = 2 } },
	-- in a yard with less than `full` damage per second they are weaker, down to `least` of their health and damage
	full = 300,
	least = 0.2,
}
-- Bosses are sized to the yard: `seconds` of every soldier's combined damage as health, and a blow worth `hit` of the
-- average soldier's health. minScale keeps an unarmed yard's boss at a share of its Config/Units stats. A small army
-- spends most of its time hatching and marching, so a yard with less than `full` damage per second gets a smaller one,
-- down to `least` seconds of damage at `small`.
Events.boss = { seconds = 60, hit = 0.25, minScale = 0.005, least = 25, small = 100, full = 600 }
-- For players who are new to bosses. Whoever is AFTER seconds old and never met one gets one with the next event (it
-- counts as met from MEETS on, helped or not), so the first comes before the 45th minute. The first they beat pays more.
-- Once they have hit it, it gets tired halfway through its stay and is down EARLY seconds before the end.
Events.firstBoss = { AFTER = 1500, MEETS = 900, amber = 35, floor = 3000, minutes = 5, EARLY = 60 }

-- Health of a boss, in seconds of the yard's combined damage per second.
function Events.bossSeconds(dps: number): number
	local size = Events.boss
	local far = math.log(math.max(1, dps) / size.small) / math.log(size.full / size.small)
	return size.least + (size.seconds - size.least) * math.clamp(far, 0, 1)
end
return Events
