--!strict
-- The Instinct Tree. Costs are sugar, times are real seconds. ResearchLayout.luau says where each one lies in the nest.
local Types = require(script.Parent.Parent.Types)

local MIN, HOUR = 60, 3600
local Research = { list = {} :: { Types.ResearchDef }, byId = {} :: { [string]: Types.ResearchDef } }

local function node(
	branch: Types.ResearchBranch,
	id: string,
	name: string,
	desc: string,
	cost: number,
	time: number,
	requires: { string },
	modifiers: { { any } },
	unlocks: { string }?
)
	local mods: { Types.Modifier } = {}
	for i, m in modifiers do
		mods[i] = { stat = m[1], op = m[2], value = m[3] }
	end
	local def: Types.ResearchDef = {
		id = id,
		name = name,
		desc = desc,
		branch = branch,
		cost = cost,
		time = time,
		requires = requires,
		modifiers = mods,
		unlocks = unlocks or {},
	}
	assert(not Research.byId[id], "duplicate research id " .. id)
	table.insert(Research.list, def)
	Research.byId[id] = def
end

-- stylua: ignore start
-- SWARM ---------------------------------------------------------------------------------------------------------------
node("Swarm", "bite_1", "Sharper Mandibles", "Soldiers hit 5% harder", 1000, 30, {}, { { "unit.damage", "pct", 0.05 } })
node("Swarm", "bite_2", "Serrated Mandibles", "Soldiers hit 10% harder", 25000, 24, { "bite_1" }, { { "unit.damage", "pct", 0.1 } })
node("Swarm", "bite_3", "Crushing Jaws", "Soldiers hit 25% harder", 2.5e6, 12 * MIN, { "bite_2" }, { { "unit.damage", "pct", 0.25 } })
node("Swarm", "mantis_pact", "Mantis Pact", "Unlocks the Mantis Shrine", 5e9, 24 * HOUR, { "bite_3" }, {}, { "mantis_shrine" })
node("Swarm", "tarantula_pact", "Tarantula Pact", "Unlocks the Tarantula Burrow", 2.5e10, 30 * HOUR, { "mantis_pact" }, {}, { "tarantula_burrow" })
node("Swarm", "moth_pact", "Moth Pact", "Unlocks the Moth Citadel", 5e10, 40 * HOUR, { "tarantula_pact" }, {}, { "moth_citadel" })
node("Swarm", "hercules_pact", "Hercules Pact", "Unlocks Hercules Hall", 1e11, 48 * HOUR, { "moth_pact" }, {}, { "hercules_forge" })
node("Swarm", "centipede_pact", "Centipede Pact", "Unlocks the Centipede Vault", 1e12, 72 * HOUR, { "hercules_pact" }, {}, { "centipede_vault" })
node("Swarm", "army_2", "Second Trail", "+1 army", 5000, 30, {}, { { "army.slots", "add", 1 } })
node("Swarm", "army_3", "Third Trail", "+1 army", 25000, 48, { "army_2" }, { { "army.slots", "add", 1 } })
node("Swarm", "army_4", "Fourth Trail", "+1 army", 250000, 4 * MIN, { "army_3" }, { { "army.slots", "add", 1 } })
node("Swarm", "war_table", "War Table", "Unlocks the War Table", 2.5e6, 12 * MIN, { "army_4" }, {}, { "war_table" })
node("Swarm", "auto_conquer", "Instinctive Conquest", "Plan a route: an army takes one place after another", 2.5e10, 24 * HOUR, { "war_table" }, {}, { "feature:auto_conquer" })
node("Swarm", "swarm_1", "Bigger Brood", "Room for 2 more soldiers", 50000, 2 * MIN, {}, { { "soldiers.cap", "add", 2 } })
node("Swarm", "swarm_2", "Crowded Barracks", "Room for 3 more soldiers", 5e6, 12 * MIN, { "swarm_1" }, { { "soldiers.cap", "add", 3 } })
node("Swarm", "swarm_3", "War Brood", "Room for 5 more soldiers", 1e8, 8 * HOUR, { "swarm_2" }, { { "soldiers.cap", "add", 5 } })
node("Swarm", "swarm_4", "Endless Brood", "Room for 5 more soldiers", 5e9, 24 * HOUR, { "swarm_3" }, { { "soldiers.cap", "add", 5 } })
node("Swarm", "shell_1", "Thicker Shells", "Soldiers have 5% more health", 2000, 30, {}, { { "unit.hp", "pct", 0.05 } })
node("Swarm", "shell_2", "Layered Chitin", "Soldiers have 10% more health", 60000, 72, { "shell_1" }, { { "unit.hp", "pct", 0.1 } })
node("Swarm", "shell_3", "Iron Chitin", "Soldiers have 20% more health", 4e6, 18 * MIN, { "shell_2" }, { { "unit.hp", "pct", 0.2 } })
node("Swarm", "legs_1", "Quick March", "Soldiers walk 5% faster", 3000, 20, {}, { { "unit.speed", "pct", 0.05 } })
node("Swarm", "legs_2", "Forced March", "Soldiers walk 10% faster", 90000, 96, { "legs_1" }, { { "unit.speed", "pct", 0.1 } })
node("Swarm", "reach_1", "Long Feelers", "Soldiers reach 5% further", 150000, 2 * MIN, { "legs_1" }, { { "unit.range", "pct", 0.05 } })
node("Swarm", "reach_2", "Keen Antennae", "Soldiers reach 10% further", 8e6, 24 * MIN, { "reach_1" }, { { "unit.range", "pct", 0.1 } })
node("Swarm", "heavy_1", "Beetle Handlers", "Big soldiers like beetles: +10% damage and health", 300000, 4 * MIN, { "shell_1" }, { { "unit.damage:heavy", "pct", 0.1 }, { "unit.hp:heavy", "pct", 0.1 } })
node("Swarm", "heavy_2", "Beetle Masters", "Big soldiers like beetles: +25% damage and health", 5e7, 2 * HOUR, { "heavy_1" }, { { "unit.damage:heavy", "pct", 0.25 }, { "unit.hp:heavy", "pct", 0.25 } })
node("Swarm", "wings_1", "Strong Wings", "Flying soldiers: +15% damage and speed", 2e6, 10 * MIN, { "heavy_1" }, { { "unit.damage:flying", "pct", 0.15 }, { "unit.speed:flying", "pct", 0.15 } })
node("Swarm", "glob_1", "Boiling Chemistry", "Bombardiers, Antlions and scorpions hit 20% harder", 2e7, 1 * HOUR, { "wings_1" }, { { "unit.damage:artillery", "pct", 0.2 } })
-- FORAGING ------------------------------------------------------------------------------------------------------------
node("Foraging", "forage_1", "Brisk Foragers", "Foragers work 10% faster", 200, 8, {}, { { "forage.rate", "pct", 0.1 } })
node("Foraging", "forage_2", "Scent Highways", "Foragers work 15% faster", 150000, 2 * MIN, { "forage_1" }, { { "forage.rate", "pct", 0.15 } })
node("Foraging", "forage_3", "Tireless Trails", "Foragers work 25% faster", 2e7, 1 * HOUR, { "forage_2" }, { { "forage.rate", "pct", 0.25 } })
node("Foraging", "haul_1", "Double Carry", "Every forager makes 1 more every 10 seconds", 1e9, 20 * HOUR, { "forage_3" }, { { "forage.flat", "add", 1 } })
node("Foraging", "haul_2", "Triple Carry", "Every forager makes 2 more every 10 seconds", 1e12, 60 * HOUR, { "haul_1" }, { { "forage.flat", "add", 2 } })
node("Foraging", "luck_1", "Friendly Snails", "+20% shop luck", 5000, 24, {}, { { "shop.luck", "pct", 0.2 } })
node("Foraging", "clover_1", "Lucky Clover", "+15% shop luck", 40000, 1 * MIN, { "luck_1" }, { { "shop.luck", "pct", 0.15 } })
node("Foraging", "luck_2", "Snail Express", "+100% shop luck", 1.5e6, 16 * MIN, { "luck_1" }, { { "shop.luck", "pct", 1 } })
node("Foraging", "clover_2", "Four-Leaf Clover", "+50% shop luck", 4e7, 2 * HOUR, { "luck_2" }, { { "shop.luck", "pct", 0.5 } })
node("Foraging", "luck_3", "Snail Cartel", "+300% shop luck", 5e9, 24 * HOUR, { "luck_2" }, { { "shop.luck", "pct", 3 } })
node("Foraging", "restock_1", "Early Delivery", "1 more kind of building in the shop", 200000, 4 * MIN, { "luck_1" }, { { "shop.slots", "add", 1 } })
node("Foraging", "restock_2", "Dawn Delivery", "2 more kinds of buildings in the shop", 5e7, 2 * HOUR, { "restock_1" }, { { "shop.slots", "add", 2 } })
node("Foraging", "trade_1", "Haggling", "Goods sell for 2% more Sugar", 20000, 48, {}, { { "sell.price", "pct", 0.02 } })
node("Foraging", "trade_2", "Silver Antennae", "Goods sell for 5% more Sugar", 3e6, 12 * MIN, { "trade_1" }, { { "sell.price", "pct", 0.05 } })
node("Foraging", "auto_buy", "Shop Runners", "Unlocks the Market Runner Post", 5e6, 18 * MIN, { "trade_2" }, {}, { "market_runner" })
node("Foraging", "crates_1", "Deeper Pits", "Room for 25% more goods", 40000, 72, {}, { { "goods.carry", "pct", 0.25 } })
node("Foraging", "crates_2", "Overflow Pits", "Room for 50% more goods", 2e6, 12 * MIN, { "crates_1" }, { { "goods.carry", "pct", 0.5 } })
node("Foraging", "granary_2", "Wide Granaries", "Room for 30,000 per Granary", 3e6, 18 * MIN, { "crates_1" }, { { "storage.cap", "add", 22000 } })
node("Foraging", "granary_3", "Vast Granaries", "Room for 200,000 per Granary", 2.5e8, 8 * HOUR, { "granary_2" }, { { "storage.cap", "add", 170000 } })
node("Foraging", "pantry_1", "Bigger Pantry", "Room for 25% more goods", 20000, 48, {}, { { "goods.carry", "pct", 0.25 } })
node("Foraging", "pantry_2", "Cool Cellar", "Room for 50% more goods", 2e6, 10 * MIN, { "pantry_1" }, { { "goods.carry", "pct", 0.5 } })
node("Foraging", "pantry_3", "Endless Larder", "Room for 75% more goods", 2e8, 6 * HOUR, { "pantry_2" }, { { "goods.carry", "pct", 0.75 } })
node("Foraging", "offline_1", "Night Shift", "Room for 25% more while you are away", 250000, 4 * MIN, { "crates_1" }, { { "offline.room", "pct", 0.25 }, { "offline.minutes", "add", 30 } })
node("Foraging", "offline_2", "Endless Shift", "Room for 75% more while you are away", 1e8, 8 * HOUR, { "offline_1" }, { { "offline.room", "pct", 0.75 }, { "offline.minutes", "add", 240 } })
node("Foraging", "unlock_moonwell", "Moon Rites", "Unlocks the Moonwell", 2.5e9, 12 * HOUR, { "forage_3" }, {}, { "moonwell" })
node("Foraging", "unlock_frostweb", "Spider Truce", "Unlocks the Frostweb Loom", 2e10, 18 * HOUR, { "unlock_moonwell" }, {}, { "frostweb_loom" })
node("Foraging", "unlock_sunstone", "Lens Grinding", "Unlocks the Sunstone Forge", 1e11, 24 * HOUR, { "unlock_frostweb" }, {}, { "sunstone_forge" })
node("Foraging", "unlock_stormglass", "Storm Calling", "Unlocks the Stormglass Spire", 4e11, 36 * HOUR, { "unlock_sunstone" }, {}, { "stormglass_spire" })
node("Foraging", "unlock_dream", "Moth Whispering", "Unlocks the Dream Hollow", 1e13, 48 * HOUR, { "unlock_stormglass" }, {}, { "dream_hollow" })
node("Foraging", "unlock_elder", "Roots of the Yard", "Unlocks the Elder Root", 5e13, 60 * HOUR, { "unlock_dream" }, {}, { "elder_root" })
-- COLONY --------------------------------------------------------------------------------------------------------------
node("Colony", "crowd_1", "Cosier Chambers", "Room for 400 more workers", 10000, 48, {}, { { "workers.cap", "add", 400 } })
node("Colony", "crowd_2", "Deeper Chambers", "Room for 1,500 more workers", 400000, 6 * MIN, { "crowd_1" }, { { "workers.cap", "add", 1500 } })
node("Colony", "crowd_3", "Megacolony", "Room for 3,500 more workers", 5e7, 1.5 * HOUR, { "crowd_2" }, { { "workers.cap", "add", 3500 } })
node("Colony", "crowd_4", "Endless Galleries", "Room for 12,000 more workers", 1.5e10, 24 * HOUR, { "crowd_3" }, { { "workers.cap", "add", 12000 } })
node("Colony", "bunk_1", "Bunk Beds", "25% more workers in every chamber", 5e8, 12 * HOUR, { "crowd_3" }, { { "workers.mult", "pct", 0.25 } })
node("Colony", "majors_1", "Rich Diet", "1 in 10 workers becomes a super worker, who makes 50% more goods", 1e8, 6 * HOUR, { "crowd_2" }, { { "majors.chance", "add", 0.1 } })
node("Colony", "majors_2", "Royal Diet", "3 in 10 workers become super workers", 1e10, 24 * HOUR, { "majors_1" }, { { "majors.chance", "add", 0.2 } })
node("Colony", "dig_1", "More Shovels", "+1 digger", 15000, 72, {}, { { "diggers", "add", 1 } })
node("Colony", "dig_2", "Dig Teams", "+2 diggers", 5e6, 18 * MIN, { "dig_1" }, { { "diggers", "add", 2 } })
node("Colony", "dig_3", "Dig Guild", "+3 diggers", 5e8, 12 * HOUR, { "dig_2" }, { { "diggers", "add", 3 } })
node("Colony", "cheap_land", "Soft Soil", "Land costs 15% less", 1e6, 8 * MIN, { "dig_1" }, { { "land.price", "pct", -0.15 } })
node("Colony", "tinkering", "Tinkering", "Unlocks the Tinker Burrow", 250000, 3 * MIN, { "dig_1" }, {}, { "tinker_burrow" })
node("Colony", "tinker_2", "Second Workbench", "Craft 1 more building at the same time", 2.5e7, 1.5 * HOUR, { "tinkering" }, { { "craft.slots", "add", 1 } })
node("Colony", "mind_1", "Hive Mind", "Learn skills 10% faster", 100000, 2 * MIN, {}, { { "research.speed", "pct", 0.1 } })
node("Colony", "mind_2", "Shared Memory", "Learn 1 more skill at the same time", 2e6, 10 * MIN, { "mind_1" }, { { "research.slots", "add", 1 } })
node("Colony", "mind_3", "Deep Thought", "Learn skills 25% faster", 1e8, 8 * HOUR, { "mind_2" }, { { "research.speed", "pct", 0.25 } })
node("Colony", "mind_4", "Many Minds", "Learn 1 more skill at the same time", 1e10, 30 * HOUR, { "mind_3" }, { { "research.slots", "add", 1 } })
node("Colony", "treaty_1", "Scent Treaties", "Room for 1 more ally", 10000, 24, {}, { { "ally.slots", "add", 1 } })
node("Colony", "council", "Council Calls", "Unlocks the Council Hill", 100000, 2 * MIN, { "treaty_1" }, {}, { "council_hill" })
node("Colony", "conquer_1", "Conqueror", "Hold 1 more place in the yard", 1e6, 8 * MIN, { "treaty_1" }, { { "conquer.cap", "add", 1 } })
node("Colony", "conquer_2", "Overlord", "Hold 1 more place in the yard", 5e8, 14 * HOUR, { "conquer_1" }, { { "conquer.cap", "add", 1 } })
node("Colony", "seize_1", "Fast Claims", "Capture places 25% faster", 5e6, 18 * MIN, { "conquer_1" }, { { "conquer.speed", "pct", 0.25 } })
node("Colony", "split_claims", "Split Claims", "Capture 1 more place at the same time", 5e7, 2.5 * HOUR, { "seize_1" }, { { "conquer.points", "add", 1 } })
node("Colony", "royal_court", "Royal Court", "Get a home for queens, for free!", 2500, 10, {}, {}, { "queens_court" })
node("Colony", "perfume_1", "Sweet Perfume", "+15% queen luck", 80000, 2 * MIN, { "royal_court" }, { { "queen.luck", "pct", 0.15 } })
node("Colony", "queen_luck_1", "Courtly Manners", "+25% queen luck", 1e6, 12 * MIN, { "perfume_1" }, { { "queen.luck", "pct", 0.25 } })
node("Colony", "perfume_2", "Royal Perfume", "+25% queen luck", 1e7, 1 * HOUR, { "queen_luck_1" }, { { "queen.luck", "pct", 0.25 } })
node("Colony", "queen_luck_2", "Royal Reputation", "+50% queen luck", 5e7, 3 * HOUR, { "queen_luck_1" }, { { "queen.luck", "pct", 0.5 } })
node("Colony", "queen_slot", "Co-Rulers", "Crown 1 more queen", 5e9, 36 * HOUR, { "queen_luck_2" }, { { "queen.slots", "add", 1 } })
node("Colony", "stride_1", "Long Stride", "+4 walk speed", 25000, 48, {}, { { "walk.speed", "add", 4 } })
node("Colony", "stride_2", "Sprinter", "+10 walk speed", 2e6, 10 * MIN, { "stride_1" }, { { "walk.speed", "add", 10 } })
node("Colony", "tasks_1", "Busy Colony", "+1 daily quest", 400000, 4 * MIN, { "stride_1" }, { { "quest.slots", "add", 1 } })
node("Colony", "tasks_2", "Amber Sense", "+50% Amber from quests", 2e8, 10 * HOUR, { "tasks_1" }, { { "amber.gain", "pct", 0.5 } })
-- stylua: ignore end

return Research
