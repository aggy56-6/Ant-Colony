-- A believable mid-game save and yard for the previews. `require` is a game environment's.
return function(h, shared)
	local Game = shared("Config/Game")
	local Territories = shared("Config/Territories")
	local Materials = shared("Config/Materials")
	local now = h.epoch + h.time
	local function building(id, x, z, extra)
		local b =
			{ id = id, x = x, z = z, rot = 0, built = true, stored = 40, lastTick = now - 60, worker = true }
		for k, v in extra or {} do
			b[k] = v
		end
		return b
	end
	local me = {
		version = 1,
		sugar = 1284500,
		amber = 342,
		createdAt = now - 962,
		lastSeen = now,
		materials = {
			crumbs = 1240,
			leaves = 860,
			berry = 3120,
			honeydew = 415,
			pebbles = 96,
			honey = 28,
			pollen = 1500,
			fungus = 77,
		},
		inventory = {
			crumb_pile = 2,
			sentry_mound = 1,
			honeypot_vault = 1,
			wasp_nest = 1,
			toadstool = 4,
			granary = 1,
		},
		buildings = {
			["1"] = building("egg_chamber", 26, 10),
			["2"] = building("pupa_hall", 34, 10),
			["3"] = building("berry_patch", 20, 4, { stored = 120 }),
			["4"] = building("aphid_ranch", 20, 12, { mutation = "gilded" }),
			["5"] = building("sentry_mound", 30, 2),
			["6"] = building("beetle_stable", 38, 2),
			["7"] = building("bullet_den", 40, 14),
			["8"] = building("queens_court", 28, 16),
			["9"] = building("tinker_burrow", 18, 18),
			["10"] = building(
				"pebble_mine",
				30,
				20,
				{ built = false, doneAt = now + 225, lastTick = now - 200, work = 425 }
			),
			["12"] = building("granary", 8, 26, { goods = { berry = 3100, crumbs = 840, honeydew = 96 } }),
			["11"] = building("soldier_den", 40, 20, { built = false, queued = true, work = 15 }),
		},
		nextUid = 13,
		land = {},
		digQueue = { "10", "11" },
		research = {
			done = {
				bite_1 = true,
				bite_2 = true,
				shell_1 = true,
				army_2 = true,
				army_3 = true,
				forage_1 = true,
				forage_2 = true,
				luck_1 = true,
				trade_1 = true,
				dig_1 = true,
				crowd_1 = true,
				tinkering = true,
				royal_court = true,
				mind_1 = true,
			},
			active = { swarm_1 = now + 143 },
			queue = {},
		},
		queens = {
			owned = { clove = 2, breeze = 1, marigold = 1, umbra = 1 },
			met = { clove = true, breeze = true, marigold = true, umbra = true, fern = true },
			equipped = { "marigold" },
			rolls = 87,
			freeRollUsed = true,
		},
		crafting = { ["1"] = { recipe = "elder_marker", doneAt = now + 640 } },
		quests = {
			day = now // 86400,
			slots = {
				{ id = "collect_s", progress = 2000, claimed = false },
				{ id = "kills_s", progress = 25, claimed = true },
				{ id = "capture", progress = 2, claimed = false },
				{ id = "earn", progress = 642000, claimed = false },
				{ id = "picnic", progress = 0, claimed = false },
				{ id = "kills_xl", progress = 212, claimed = false },
			},
			completed = 5,
			tierClaimed = 1,
		},
		hourly = {
			hour = now // 3600,
			slots = {
				{ id = "earn", target = 86000, progress = 86000, claimed = false },
				{ id = "gather_best", arg = "berry", target = 1400, progress = 512, claimed = false },
				{ id = "capture", target = 2, progress = 2, claimed = true },
			},
			bonus = false,
			captured = {},
			duels = 0,
		},
		challenges = {
			claimed = { foragers = 1, earn = 2, index = 1, capture = 1, days = 1, collect = 5 },
			best = { foragers = 14, workers = 118, held = 5, kill = 1284, capture = 31, days = 9 },
			day = now // 86400,
		},
		bonus = { day = now // 86400, drops = 7, land = true },
		shop = {
			restockAt = now + 187,
			tier = 4,
			since = { Legendary = 3, Mythic = 2 },
			wish = "crystal_grotto",
			wishSince = 0,
			items = {
				{ id = "crumb_pile", stock = 8 },
				{ id = "seed_cache", stock = 6 },
				{ id = "clay_pit", stock = 9 },
				{ id = "leaf_station", stock = 5 },
				{ id = "seed_mill", stock = 0 },
				{ id = "berry_patch", stock = 3 },
				{ id = "mud_kiln", stock = 2 },
				{ id = "jelly_vat", stock = 1 },
				{ id = "egg_chamber", stock = 7 },
				{ id = "larva_nook", stock = 7 },
				{ id = "nursery", stock = 9 },
				{ id = "root_tower", stock = 1 },
				{ id = "sentry_mound", stock = 9 },
				{ id = "soldier_den", stock = 6 },
				{ id = "wing_roost", stock = 2 },
				{ id = "granary", stock = 1 },
				{ id = "scent_marker_work", stock = 2 },
				{ id = "clover", stock = 9 },
				{ id = "dirt_path", stock = 9 },
				{ id = "toadstool", stock = 5 },
				{ id = "daisy", stock = 5 },
			},
		},
		armies = {
			["1"] = { name = "Army 1", target = "pebble_1" },
			["2"] = { name = "Red Tide" },
			["3"] = { name = "Army 3", target = "flower_1" },
		},
		assign = { ["6"] = "2", ["7"] = "3" },
		stats = { earn = 5000000, collect = 26000000, craft = 2, drop = 41, hourly = 12, power = 9565 },
		settings = { tutorial = 100, pin4 = "wasp_nest" },
		identity = { name = "Maple's Mound", color = 1, emblem = "mandible" },
		passes = {},
		receipts = {},
		codes = {},
		boosts = {},
		wishes = {},
		claims = {},
		daily = { day = now // 86400 - 1, claimed = 3 },
		playGifts = {
			day = now // 86400,
			seconds = 1100,
			claimed = { ["1"] = "-", ["2"] = "-", ["3"] = "fungus_garden" },
		},
		index = {
			crumb_pile = true,
			seed_cache = true,
			clay_pit = true,
			leaf_station = true,
			seed_mill = true,
			berry_patch = true,
			aphid_ranch = true,
			mud_kiln = true,
			nursery = true,
			soldier_den = true,
			sentry_mound = true,
			granary = true,
			wasp_nest = true,
			honeypot_vault = true,
			toadstool = true,
		},
		protection = 0,
		prestige = { level = 0, earned = 0, built = 0, paid = 0 },
		eggs = {},
		member = { day = 0, was = false },
		groupGift = { readyAt = 0, count = 0 },
		well = { round = 0, thrown = 0, base = 0 },
		kept = { honeypot_vault = 1, sentry_mound = 1, beetle_stable = 1, pebble_mine = 1, spore_archive = 2 },
		dug = { honeypot_vault = 1, beetle_stable = 1, queens_court = 1 },
		everBuilt = {},
		supercolony = {
			seq = 0,
			outbox = {},
			chestWeek = 0,
			day = 0,
			victims = {},
			won = 0,
			extra = 0,
			places = {},
		},
		derived = {
			workers = 38,
			workerCap = 65,
			workerMult = 1,
			jobs = 45,
			employed = 38,
			soldiers = 11,
			soldierCap = 22,
			power = 9565,
			diggers = 6,
			diggersBusy = 2,
			conquered = 3,
			conquerCap = 7,
			parted = {},
			leftLand = {},
			armySlots = 3,
			incomeMult = 1.62,
			friendBoost = 0.1,
			member = false,
			researchSlots = 1,
			queenSlots = 1,
			craftSlots = 1,
			queenLuck = 1.56,
			shopLuck = 1.5,
			landMult = 1,
			carry = {
				crumbs = 1800,
				leaves = 1080,
				berry = 5400,
				honeydew = 720,
				pebbles = 360,
				honey = 360,
			},
			storageCap = 8000,
			output = {
				["3"] = { rate = 1.2, cap = 720, crew = 3, jobs = 3 },
				["4"] = { rate = 2.4, cap = 1440, crew = 2, jobs = 3 },
			},
		},
	}
	local owners = {
		{ "1", "Maple", "Maple's Mound", 1, "mandible" },
		{ "2", "Rowan_22", "The Underlog", 2, "leaf" },
		{ "3", "pixelbee", "Bee Free", 4, "crown" },
		{ "5", "KoalaKing", "Thornhold", 5, "moon" },
	}
	local world = {
		plots = {},
		territories = {},
		leaders = {},
		well = { coins = 12, by = "3", name = "Maple" },
		raids = {},
		allies = { ["1"] = { ["2"] = true }, ["2"] = { ["1"] = true } },
	}
	for slot = 1, Game.MAX_PLAYERS do
		world.plots[tostring(slot)] = { land = {}, buildings = {} }
	end
	for _, o in owners do
		local plot = world.plots[o[1]]
		plot.owner, plot.ownerName, plot.name, plot.color, plot.emblem = o[1], o[2], o[3], o[4], o[5]
		world.leaders[o[1]] = {
			name = o[2],
			sugar = 10 ^ (tonumber(o[1]) + 3) * 1.7,
			kills = 12,
			conquered = tonumber(o[1]),
			soldiers = 7 * tonumber(o[1]),
			power = 1.23 * 10 ^ (tonumber(o[1]) + 1),
			prestige = (tonumber(o[1]) or 0) * 3 % 7,
		}
	end
	world.plots["6"] = {
		land = {},
		buildings = {},
		owner = "wild_1",
		wild = true,
		ownerName = "Wild Hollowroot II",
		name = "Wild Hollowroot II",
		level = 2,
		color = 6,
		emblem = "star",
	}
	for _, def in Territories.list do
		world.territories[def.id] =
			{ progress = 0, contested = false, defenders = if def.kind == "Home" then 0 else 4 }
	end
	for id, owner in
		{
			twig_1 = "1",
			dew_1 = "1",
			dew_6 = "1",
			twig_2 = "2",
			pebble_2 = "2",
			flower_2 = "2",
			twig_3 = "3",
			stump_3 = "3",
			flower_4 = "5",
			twig_5 = "5",
			picnic = "5",
		}
	do
		world.territories[id].owner = owner
		world.territories[id].defenders = 0
	end
	world.territories.pebble_1.capturer = "1"
	world.territories.pebble_1.progress = 0.62
	world.territories.pebble_1.defenders = 0
	local prices = {}
	for i, m in Materials.list do
		prices[m.id] = math.round((1 + math.sin(i * 2.1) * 0.35) * 100) / 100
	end
	world.market = { prices = prices, nextAt = now + 96 }
	world.event = { endsAt = 0, nextAt = now + 789 }
	world.nightMarket = {
		open = true,
		changesAt = now + 734,
		items = {
			{ id = "jewel_spire", amber = 1500, stock = 2 },
			{ id = "bolas_den", amber = 400, stock = 2 },
			{ id = "vampire_roost", amber = 900, stock = 0 },
			{ id = "drummer_hall", amber = 50, stock = 2 },
			{ id = "thinking_moss", amber = 125, stock = 2 },
			{ id = "amber_seep", amber = 150, stock = 1 },
			{ id = "snail_shell", amber = 25, stock = 3 },
		},
	}
	me.trial = { score = 3120, wave = 8, lastWave = 8, lastAmber = 24, day = 0, today = 24 }
	me.spells = { readyAt = 0, cast = 3 }
	me.minigames =
		{ ready = { ant_race = now + 750 }, best = { ant_race = 412, leaf_catch = 95 }, day = 0, today = 0 }
	return me, world
end
