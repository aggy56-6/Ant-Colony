--!strict
-- Real-money and amber catalogue. Prices here are what we ask for; the real ones are set on the Creator Dashboard, and the
-- shop shows those. Ids live in ProductIds and are 0 until the product exists. Steps for the owner: docs/PRODUCTS.md.
local Types = require(script.Parent.Parent.Types)
local Ids = require(script.Parent.ProductIds)

export type Grant = {
	sugar: number?, -- the least it gives
	hours: number?, -- or this many hours of the colony's own earnings, when that is more
	amber: number?,
	buildings: { [string]: number }?,
	boosts: { [string]: number }?, -- boost key -> seconds
	finish: string?, -- "dig" | "research"
	stock: boolean?, -- fills the shop
	building: string?, -- the building of this rarity the player picked
}
export type Product = {
	key: string,
	id: number,
	robux: number,
	name: string,
	group: string, -- "bundle" | "boost" | "skip" | "sugar" | "amber" | "building"
	desc: string,
	once: boolean?,
	grant: Grant,
}
export type Pass = {
	key: string,
	id: number,
	robux: number,
	name: string,
	desc: string,
	modifiers: { Types.Modifier },
}
export type Boost = { key: string, name: string, icon: string, modifiers: { Types.Modifier } }

local passes: { Pass } = {
	{
		key = "swift",
		id = Ids.passes.swift,
		robux = 19,
		name = "Swift Legs",
		desc = "Walk half again as fast.",
		modifiers = { { stat = "walk.speed", op = "mult", value = 1.5 } },
	},
	{
		key = "auto_collect",
		id = Ids.passes.auto_collect,
		robux = 49,
		name = "Auto Collect",
		desc = "Haulers empty every forager for you, and there is room for half as many goods again.",
		modifiers = { { stat = "goods.carry", op = "mult", value = 1.5 } },
	},
	{
		key = "auto_sell",
		id = Ids.passes.auto_sell,
		robux = 49,
		name = "Auto Sell",
		desc = "Sells for you above a price you choose, so you never run out of room.",
		modifiers = {},
	},
	{
		key = "custom_colony",
		id = Ids.passes.custom_colony,
		robux = 25,
		name = "Custom Colony",
		desc = "Give your colony a name of your own, on its flag for everyone to see.",
		modifiers = {},
	},
	{
		key = "night_shift",
		id = Ids.passes.night_shift,
		robux = 39,
		name = "Night Shift",
		desc = "Twice the offline storage: your ants gather twice as much while you are away.",
		modifiers = { -- both limits on what is earned while away: room, and time for whoever has both Auto passes
			{ stat = "offline.room", op = "mult", value = 2 },
			{ stat = "offline.minutes", op = "mult", value = 2 },
		},
	},
	{
		key = "double_workers",
		id = Ids.passes.double_workers,
		robux = 59,
		name = "Bigger Clutches",
		desc = "Twice as many workers in every chamber, and room for them all.",
		modifiers = {
			{ stat = "workers.cap", op = "add", value = 300 },
			{ stat = "workers.cap", op = "mult", value = 2 },
			{ stat = "workers.mult", op = "mult", value = 2 },
		},
	},
	{
		key = "fast_dig",
		id = Ids.passes.fast_dig,
		robux = 79,
		name = "Fast Diggers",
		desc = "Build twice as fast, forever.",
		modifiers = { { stat = "build.speed", op = "mult", value = 2 } },
	},
	{
		key = "fast_mind",
		id = Ids.passes.fast_mind,
		robux = 79,
		name = "Quick Minds",
		desc = "Research twice as fast, forever.",
		modifiers = { { stat = "research.speed", op = "mult", value = 2 } },
	},
	{
		key = "double_speed",
		id = Ids.passes.double_speed,
		robux = 149,
		name = "Busy Foragers",
		desc = "Every forager works twice as fast, forever.",
		modifiers = { { stat = "forage.rate", op = "mult", value = 2 } },
	},
	{
		key = "double_sugar",
		id = Ids.passes.double_sugar,
		robux = 149,
		name = "Double Sugar",
		desc = "Every sale pays double, forever.",
		modifiers = { { stat = "income", op = "mult", value = 2 } },
	},
	{
		key = "extra_queen",
		id = Ids.passes.extra_queen,
		robux = 149,
		name = "Third Throne",
		desc = "+1 crowned queen.",
		modifiers = { { stat = "queen.slots", op = "add", value = 1 } },
	},
}
-- Every bundle holds buildings that are useful on the first day, nothing by chance. One that can be bought again never
-- holds more of them than its price buys one by one, or nobody would pay for a "building_<rarity>".
local products: { Product } = {
	{
		key = "starter_pack",
		id = Ids.products.starter_pack,
		robux = 9,
		name = "Starter Pack",
		group = "bundle",
		desc = "Two Bullet Ants, more soldiers and new homes: a flying start.",
		once = true,
		grant = {
			sugar = 25000,
			amber = 50,
			buildings = { bullet_den = 1, scent_marker_work = 1, nursery = 2, soldier_den = 2 },
		},
	},
	{
		key = "forager_pack",
		id = Ids.products.forager_pack,
		robux = 19,
		name = "Forager Pack",
		group = "bundle",
		desc = "A Pollen Works, and an hour of double everything to fill it.",
		grant = { amber = 40, buildings = { pollen_hive = 1 }, boosts = { sugar = 3600, speed = 3600 } },
	},
	{
		key = "digger_pack",
		id = Ids.products.digger_pack,
		robux = 19,
		name = "Digger Pack",
		group = "bundle",
		desc = "Room for 45 more workers, dug at double speed for an hour.",
		grant = {
			sugar = 15000,
			hours = 1.5,
			amber = 20,
			buildings = { clay_flats = 1 },
			boosts = { dig = 3600 },
		},
	},
	{
		key = "mega_pack",
		id = Ids.products.mega_pack,
		robux = 79,
		name = "Mega Pack",
		group = "bundle",
		desc = "Four fuzzy Bumblebees, and three hours of every boost.",
		grant = {
			sugar = 100000,
			hours = 6,
			amber = 200,
			buildings = { bumble_burrow = 1 },
			boosts = { sugar = 10800, speed = 10800, dig = 10800 },
		},
	},
	{
		key = "boost_sugar_15",
		id = Ids.products.boost_sugar_15,
		robux = 5,
		name = "Double Sugar 15 min",
		group = "boost",
		desc = "",
		grant = { boosts = { sugar = 900 } },
	},
	{
		key = "boost_sugar_60",
		id = Ids.products.boost_sugar_60,
		robux = 15,
		name = "Double Sugar 1 hour",
		group = "boost",
		desc = "",
		grant = { boosts = { sugar = 3600 } },
	},
	{
		key = "boost_speed_15",
		id = Ids.products.boost_speed_15,
		robux = 5,
		name = "Double Speed 15 min",
		group = "boost",
		desc = "",
		grant = { boosts = { speed = 900 } },
	},
	{
		key = "boost_speed_60",
		id = Ids.products.boost_speed_60,
		robux = 15,
		name = "Double Speed 1 hour",
		group = "boost",
		desc = "",
		grant = { boosts = { speed = 3600 } },
	},
	{
		key = "boost_dig_15",
		id = Ids.products.boost_dig_15,
		robux = 5,
		name = "Double Digging 15 min",
		group = "boost",
		desc = "",
		grant = { boosts = { dig = 900 } },
	},
	{
		key = "boost_dig_60",
		id = Ids.products.boost_dig_60,
		robux = 15,
		name = "Double Digging 1 hour",
		group = "boost",
		desc = "",
		grant = { boosts = { dig = 3600 } },
	},
	{
		key = "finish_dig",
		id = Ids.products.finish_dig,
		robux = 9,
		name = "Finish Digging",
		group = "skip",
		desc = "Everything being dug is done at once.",
		grant = { finish = "dig" },
	},
	{
		key = "finish_research",
		id = Ids.products.finish_research,
		robux = 19,
		name = "Finish Research",
		group = "skip",
		desc = "What your colony is learning is learned at once.",
		grant = { finish = "research" },
	},
	{
		key = "full_shelves",
		id = Ids.products.full_shelves,
		robux = 15,
		name = "Full Shelves",
		group = "skip",
		desc = "Everything unlocked is in stock for five minutes or more.",
		grant = { stock = true },
	},
	{
		key = "sugar_1",
		id = Ids.products.sugar_1,
		robux = 5,
		name = "Sugar Pinch",
		group = "sugar",
		desc = "",
		grant = { sugar = 2500, hours = 0.5 },
	},
	{
		key = "sugar_2",
		id = Ids.products.sugar_2,
		robux = 9,
		name = "Sugar Pouch",
		group = "sugar",
		desc = "",
		grant = { sugar = 6000, hours = 1.25 },
	},
	{
		key = "sugar_3",
		id = Ids.products.sugar_3,
		robux = 25,
		name = "Sugar Sack",
		group = "sugar",
		desc = "",
		grant = { sugar = 20000, hours = 4 },
	},
	{
		key = "sugar_4",
		id = Ids.products.sugar_4,
		robux = 59,
		name = "Sugar Barrel",
		group = "sugar",
		desc = "",
		grant = { sugar = 60000, hours = 12 },
	},
	{
		key = "sugar_5",
		id = Ids.products.sugar_5,
		robux = 149,
		name = "Sugar Mountain",
		group = "sugar",
		desc = "",
		grant = { sugar = 200000, hours = 36 },
	},
	{
		key = "amber_15",
		id = Ids.products.amber_15,
		robux = 5,
		name = "Amber Chip",
		group = "amber",
		desc = "",
		grant = { amber = 15 },
	},
	{
		key = "amber_40",
		id = Ids.products.amber_40,
		robux = 9,
		name = "Amber Nugget",
		group = "amber",
		desc = "",
		grant = { amber = 40 },
	},
	{
		key = "amber_150",
		id = Ids.products.amber_150,
		robux = 29,
		name = "Amber Pouch",
		group = "amber",
		desc = "",
		grant = { amber = 150 },
	},
	{
		key = "amber_600",
		id = Ids.products.amber_600,
		robux = 99,
		name = "Amber Boulder",
		group = "amber",
		desc = "",
		grant = { amber = 600 },
	},
	{
		key = "amber_2000",
		id = Ids.products.amber_2000,
		robux = 279,
		name = "Amber Hoard",
		group = "amber",
		desc = "",
		grant = { amber = 2000 },
	},
	{
		key = "building_common",
		id = Ids.products.building_common,
		robux = 5,
		name = "Common Building",
		group = "building",
		desc = "",
		grant = { building = "Common" },
	},
	{
		key = "building_uncommon",
		id = Ids.products.building_uncommon,
		robux = 9,
		name = "Uncommon Building",
		group = "building",
		desc = "",
		grant = { building = "Uncommon" },
	},
	{
		key = "building_rare",
		id = Ids.products.building_rare,
		robux = 19,
		name = "Rare Building",
		group = "building",
		desc = "",
		grant = { building = "Rare" },
	},
	{
		key = "building_epic",
		id = Ids.products.building_epic,
		robux = 39,
		name = "Epic Building",
		group = "building",
		desc = "",
		grant = { building = "Epic" },
	},
	{
		key = "building_legendary",
		id = Ids.products.building_legendary,
		robux = 79,
		name = "Legendary Building",
		group = "building",
		desc = "",
		grant = { building = "Legendary" },
	},
	{
		key = "building_mythic",
		id = Ids.products.building_mythic,
		robux = 149,
		name = "Mythic Building",
		group = "building",
		desc = "",
		grant = { building = "Mythic" },
	},
	{
		key = "building_secret",
		id = Ids.products.building_secret,
		robux = 249,
		name = "Secret Building",
		group = "building",
		desc = "",
		grant = { building = "Secret" },
	},
	{
		key = "building_divine",
		id = Ids.products.building_divine,
		robux = 399,
		name = "Divine Building",
		group = "building",
		desc = "",
		grant = { building = "Divine" },
	},
	{
		key = "building_titan",
		id = Ids.products.building_titan,
		robux = 599,
		name = "Titan Building",
		group = "building",
		desc = "",
		grant = { building = "Titan" },
	},
}

-- Time bought runs only while the player is here.
local boosts: { Boost } = {
	{
		key = "sugar",
		name = "Double Sugar",
		icon = "sugar",
		modifiers = { { stat = "income", op = "mult", value = 2 } },
	},
	{
		key = "speed",
		name = "Double Speed",
		icon = "worker",
		modifiers = { { stat = "forage.rate", op = "mult", value = 2 } },
	},
	{
		key = "dig",
		name = "Double Digging",
		icon = "shovel",
		modifiers = { { stat = "build.speed", op = "mult", value = 2 } },
	},
}

return {
	passes = passes,
	products = products,
	boosts = boosts,
	STARTER_PACK_WINDOW = 86400, -- seconds after first join
	FALLBACK_AMBER = 3, -- per Robux, when what was paid for can no longer be given
	-- Night Market: amber-only stock, drawn at each opening. Every shelf shows `slots` of its rows, so each night has
	-- something for a young colony, for a grown one and for the very biggest.
	nightMarket = {
		wait = 3, -- nights in a row a row can be missing; then it goes first
		shelves = { -- rows: { building id, weight, max stock }
			{
				slots = 1, -- the great ones
				rows = { { "jewel_spire", 5, 2 }, { "acid_crypt", 4, 2 }, { "eclipse_hall", 3, 2 } },
			},
			{
				slots = 2, -- hunters
				rows = {
					{ "bolas_den", 14, 3 },
					{ "ambush_log", 10, 2 },
					{ "vampire_roost", 10, 2 },
					{ "velvet_burrow", 8, 2 },
				},
			},
			{
				slots = 1, -- helpers
				rows = { { "drummer_hall", 14, 2 }, { "medic_nook", 14, 2 }, { "banner_court", 8, 1 } },
			},
			{
				slots = 2, -- for the mound
				rows = {
					{ "thinking_moss", 20, 2 },
					{ "amber_seep", 14, 1 },
					{ "swap_post", 12, 1 },
					{ "tunnel_school", 8, 1 },
				},
			},
			{
				slots = 1, -- curios
				rows = { { "snail_shell", 20, 3 }, { "lost_marble", 14, 2 }, { "queen_statue", 8, 1 } },
			},
		} :: { { slots: number, rows: { { any } } } },
	},
	codes = {
		FIRSTDIG = { amber = 50 },
		SUGARRUSH = { sugar = 2500 },
	} :: { [string]: { amber: number?, sugar: number? } },
	-- What a beginner who has none of a kind and can't buy one is given, so nobody is stuck in the tutorial.
	tutorialGive = { forager = "crumb_pile", chamber = "egg_chamber", barracks = "soldier_den" } :: {
		[string]: string,
	},
	-- Handed over during the tutorial. The den matters: its two soldiers are what makes the first battle a win.
	welcomeGift = { amber = 25, buildings = { soldier_den = 1 }, boosts = { sugar = 600 } },
}
