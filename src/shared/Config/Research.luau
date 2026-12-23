--!strict
-- The Instinct Tree. Costs are sugar, times are real seconds. col/row lay out each branch's tab.
local Types = require(script.Parent.Parent.Types)

local MIN, HOUR = 60, 3600
local Research = { list = {} :: { Types.ResearchDef }, byId = {} :: { [string]: Types.ResearchDef } }

local function node(
	branch: Types.ResearchBranch,
	col: number,
	row: number,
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
		col = col,
		row = row,
	}
	assert(not Research.byId[id], "duplicate research id " .. id)
	table.insert(Research.list, def)
	Research.byId[id] = def
end

-- stylua: ignore start
-- SWARM ---------------------------------------------------------------------------------------------------------------
node("Swarm", 1, 1, "bite_1", "Sharper Mandibles", "+5% unit damage", 1000, 30, {}, { { "unit.damage", "pct", 0.05 } })
node("Swarm", 1, 2, "bite_2", "Serrated Mandibles", "+10% unit damage", 25000, MIN, { "bite_1" }, { { "unit.damage", "pct", 0.1 } })
node("Swarm", 1, 3, "bite_3", "Crushing Jaws", "+25% unit damage", 2.5e6, 30 * MIN, { "bite_2" }, { { "unit.damage", "pct", 0.25 } })
node("Swarm", 1, 4, "mantis_pact", "Mantis Pact", "Unlocks the Mantis Shrine", 5e9, 24 * HOUR, { "bite_3" }, {}, { "mantis_shrine" })
node("Swarm", 1, 5, "tarantula_pact", "Tarantula Pact", "Unlocks the Tarantula Burrow", 2.5e10, 30 * HOUR, { "mantis_pact" }, {}, { "tarantula_burrow" })
node("Swarm", 1, 6, "moth_pact", "Moth Pact", "Unlocks the Moth Citadel", 5e10, 40 * HOUR, { "tarantula_pact" }, {}, { "moth_citadel" })
node("Swarm", 1, 7, "hercules_pact", "Hercules Pact", "Unlocks Hercules Hall", 1e11, 48 * HOUR, { "moth_pact" }, {}, { "hercules_forge" })
node("Swarm", 1, 8, "centipede_pact", "Centipede Pact", "Unlocks the Centipede Vault", 1e12, 72 * HOUR, { "hercules_pact" }, {}, { "centipede_vault" })
node("Swarm", 2, 1, "army_2", "Second Trail", "+1 army", 5000, 30, {}, { { "army.slots", "add", 1 } })
node("Swarm", 2, 2, "army_3", "Third Trail", "+1 army", 25000, 2 * MIN, { "army_2" }, { { "army.slots", "add", 1 } })
node("Swarm", 2, 3, "army_4", "Fourth Trail", "+1 army", 250000, 10 * MIN, { "army_3" }, { { "army.slots", "add", 1 } })
node("Swarm", 2, 4, "war_table", "War Table", "Unlocks the War Table", 2.5e6, 30 * MIN, { "army_4" }, {}, { "war_table" })
node("Swarm", 2, 5, "auto_conquer", "Instinctive Conquest", "Armies capture queued targets in order", 2.5e10, 24 * HOUR, { "war_table" }, {}, { "feature:auto_conquer" })
node("Swarm", 3, 1, "swarm_1", "Bigger Brood", "+2 soldier cap", 50000, 5 * MIN, {}, { { "soldiers.cap", "add", 2 } })
node("Swarm", 3, 2, "swarm_2", "Crowded Barracks", "+3 soldier cap", 5e6, 30 * MIN, { "swarm_1" }, { { "soldiers.cap", "add", 3 } })
node("Swarm", 3, 3, "swarm_3", "War Brood", "+5 soldier cap", 1e8, 8 * HOUR, { "swarm_2" }, { { "soldiers.cap", "add", 5 } })
node("Swarm", 3, 4, "swarm_4", "Endless Brood", "+5 soldier cap", 5e9, 24 * HOUR, { "swarm_3" }, { { "soldiers.cap", "add", 5 } })
node("Swarm", 4, 1, "shell_1", "Thicker Shells", "+5% unit health", 2000, 30, {}, { { "unit.hp", "pct", 0.05 } })
node("Swarm", 4, 2, "shell_2", "Layered Chitin", "+10% unit health", 60000, 3 * MIN, { "shell_1" }, { { "unit.hp", "pct", 0.1 } })
node("Swarm", 4, 3, "shell_3", "Iron Chitin", "+20% unit health", 4e6, 45 * MIN, { "shell_2" }, { { "unit.hp", "pct", 0.2 } })
node("Swarm", 5, 1, "legs_1", "Quick March", "+5% unit speed", 3000, 45, {}, { { "unit.speed", "pct", 0.05 } })
node("Swarm", 5, 2, "legs_2", "Forced March", "+10% unit speed", 90000, 4 * MIN, { "legs_1" }, { { "unit.speed", "pct", 0.1 } })
node("Swarm", 5, 3, "reach_1", "Long Feelers", "+5% unit range", 150000, 6 * MIN, { "legs_1" }, { { "unit.range", "pct", 0.05 } })
node("Swarm", 5, 4, "reach_2", "Keen Antennae", "+10% unit range", 8e6, HOUR, { "reach_1" }, { { "unit.range", "pct", 0.1 } })
node("Swarm", 6, 1, "heavy_1", "Beetle Handlers", "+10% heavy unit damage and health", 300000, 10 * MIN, { "shell_1" }, { { "unit.damage:heavy", "pct", 0.1 }, { "unit.hp:heavy", "pct", 0.1 } })
node("Swarm", 6, 2, "heavy_2", "Beetle Masters", "+25% heavy unit damage and health", 5e7, 4 * HOUR, { "heavy_1" }, { { "unit.damage:heavy", "pct", 0.25 }, { "unit.hp:heavy", "pct", 0.25 } })
node("Swarm", 6, 3, "wings_1", "Strong Wings", "+15% flying unit damage and speed", 2e6, 25 * MIN, { "heavy_1" }, { { "unit.damage:flying", "pct", 0.15 }, { "unit.speed:flying", "pct", 0.15 } })
node("Swarm", 6, 4, "glob_1", "Boiling Chemistry", "+20% artillery damage", 2e7, 2 * HOUR, { "wings_1" }, { { "unit.damage:artillery", "pct", 0.2 } })
-- FORAGING ------------------------------------------------------------------------------------------------------------
node("Foraging", 1, 1, "forage_1", "Brisk Foragers", "+10% forage speed", 5000, 30, {}, { { "forage.rate", "pct", 0.1 } })
node("Foraging", 1, 2, "forage_2", "Scent Highways", "+15% forage speed", 150000, 5 * MIN, { "forage_1" }, { { "forage.rate", "pct", 0.15 } })
node("Foraging", 1, 3, "forage_3", "Tireless Trails", "+25% forage speed", 2e7, 2 * HOUR, { "forage_2" }, { { "forage.rate", "pct", 0.25 } })
node("Foraging", 1, 4, "haul_1", "Double Carry", "+1 unit per forager every 10 s", 1e9, 20 * HOUR, { "forage_3" }, { { "forage.flat", "add", 1 } })
node("Foraging", 1, 5, "haul_2", "Triple Carry", "+2 units per forager every 10 s", 1e12, 60 * HOUR, { "haul_1" }, { { "forage.flat", "add", 2 } })
node("Foraging", 2, 1, "luck_1", "Friendly Snails", "+20% rare shop stock", 10000, MIN, {}, { { "shop.luck", "pct", 0.2 } })
node("Foraging", 2, 2, "luck_2", "Snail Express", "+100% rare shop stock", 5e6, 40 * MIN, { "luck_1" }, { { "shop.luck", "pct", 1 } })
node("Foraging", 2, 3, "luck_3", "Snail Cartel", "+300% rare shop stock", 5e9, 24 * HOUR, { "luck_2" }, { { "shop.luck", "pct", 3 } })
node("Foraging", 2, 4, "restock_1", "Early Delivery", "2 more finds in the shop", 500000, 10 * MIN, { "luck_1" }, { { "shop.slots", "add", 2 } })
node("Foraging", 2, 5, "restock_2", "Dawn Delivery", "3 more finds in the shop", 5e7, 4 * HOUR, { "restock_1" }, { { "shop.slots", "add", 3 } })
node("Foraging", 3, 1, "trade_1", "Haggling", "+2% sale price", 20000, 2 * MIN, {}, { { "sell.price", "pct", 0.02 } })
node("Foraging", 3, 2, "trade_2", "Silver Antennae", "+5% sale price", 3e6, 30 * MIN, { "trade_1" }, { { "sell.price", "pct", 0.05 } })
node("Foraging", 3, 3, "auto_buy", "Shop Runners", "Unlocks the Market Runner Post", 5e6, 45 * MIN, { "trade_2" }, {}, { "market_runner" })
node("Foraging", 4, 1, "crates_1", "Deeper Pits", "+50% forager storage", 40000, 3 * MIN, {}, { { "forage.cap", "pct", 0.5 } })
node("Foraging", 4, 2, "crates_2", "Overflow Pits", "+100% forager storage", 2e6, 30 * MIN, { "crates_1" }, { { "forage.cap", "pct", 1 } })
node("Foraging", 4, 3, "granary_2", "Wide Granaries", "Granaries hold 30,000", 3e6, 45 * MIN, { "crates_1" }, { { "storage.cap", "add", 22000 } })
node("Foraging", 4, 4, "granary_3", "Vast Granaries", "Granaries hold 200,000", 2.5e8, 8 * HOUR, { "granary_2" }, { { "storage.cap", "add", 170000 } })
node("Foraging", 6, 1, "pantry_1", "Bigger Pantry", "Your stores hold 15,000 goods", 20000, 2 * MIN, {}, { { "goods.cap", "add", 11000 } })
node("Foraging", 6, 2, "pantry_2", "Cool Cellar", "Your stores hold 75,000 goods", 2e6, 25 * MIN, { "pantry_1" }, { { "goods.cap", "add", 60000 } })
node("Foraging", 6, 3, "pantry_3", "Endless Larder", "Your stores hold 750,000 goods", 2e8, 6 * HOUR, { "pantry_2" }, { { "goods.cap", "add", 675000 } })
node("Foraging", 4, 5, "offline_1", "Night Shift", "+30 min offline foraging", 250000, 10 * MIN, { "crates_1" }, { { "offline.minutes", "add", 30 } })
node("Foraging", 4, 6, "offline_2", "Endless Shift", "+4 h offline foraging", 1e8, 8 * HOUR, { "offline_1" }, { { "offline.minutes", "add", 240 } })
node("Foraging", 5, 1, "unlock_moonwell", "Moon Rites", "Unlocks the Moonwell", 2.5e9, 12 * HOUR, { "forage_3" }, {}, { "moonwell" })
node("Foraging", 5, 2, "unlock_frostweb", "Spider Truce", "Unlocks the Frostweb Loom", 2e10, 18 * HOUR, { "unlock_moonwell" }, {}, { "frostweb_loom" })
node("Foraging", 5, 3, "unlock_sunstone", "Lens Grinding", "Unlocks the Sunstone Forge", 1e11, 24 * HOUR, { "unlock_frostweb" }, {}, { "sunstone_forge" })
node("Foraging", 5, 4, "unlock_stormglass", "Storm Calling", "Unlocks the Stormglass Spire", 4e11, 36 * HOUR, { "unlock_sunstone" }, {}, { "stormglass_spire" })
node("Foraging", 5, 5, "unlock_dream", "Moth Whispering", "Unlocks the Dream Hollow", 1e13, 48 * HOUR, { "unlock_stormglass" }, {}, { "dream_hollow" })
node("Foraging", 5, 6, "unlock_elder", "Roots of the Yard", "Unlocks the Elder Root", 5e13, 60 * HOUR, { "unlock_dream" }, {}, { "elder_root" })
-- COLONY --------------------------------------------------------------------------------------------------------------
node("Colony", 1, 1, "crowd_1", "Cosier Chambers", "+20 worker cap", 15000, 2 * MIN, {}, { { "workers.cap", "add", 20 } })
node("Colony", 1, 2, "crowd_2", "Deeper Chambers", "+40 worker cap", 800000, 15 * MIN, { "crowd_1" }, { { "workers.cap", "add", 40 } })
node("Colony", 1, 3, "crowd_3", "Megacolony", "+60 worker cap", 5e7, 5 * HOUR, { "crowd_2" }, { { "workers.cap", "add", 60 } })
node("Colony", 1, 4, "bunk_1", "Bunk Beds", "+3 workers per chamber", 5e8, 12 * HOUR, { "crowd_3" }, { { "workers.perChamber", "add", 3 } })
node("Colony", 1, 5, "majors_1", "Rich Diet", "10% of eligible workers grow into majors", 1e8, 6 * HOUR, { "crowd_2" }, { { "majors.chance", "add", 0.1 } })
node("Colony", 1, 6, "majors_2", "Royal Diet", "+20% major growth", 1e10, 24 * HOUR, { "majors_1" }, { { "majors.chance", "add", 0.2 } })
node("Colony", 2, 1, "dig_1", "More Shovels", "+1 digger", 30000, 3 * MIN, {}, { { "diggers", "add", 1 } })
node("Colony", 2, 2, "dig_2", "Dig Teams", "+2 diggers", 5e6, 45 * MIN, { "dig_1" }, { { "diggers", "add", 2 } })
node("Colony", 2, 3, "dig_3", "Dig Guild", "+3 diggers", 5e8, 12 * HOUR, { "dig_2" }, { { "diggers", "add", 3 } })
node("Colony", 2, 4, "cheap_land", "Soft Soil", "Land costs 15% less", 1e6, 20 * MIN, { "dig_1" }, { { "land.price", "pct", -0.15 } })
node("Colony", 2, 5, "tinkering", "Tinkering", "Unlocks the Tinker Burrow", 250000, 8 * MIN, { "dig_1" }, {}, { "tinker_burrow" })
node("Colony", 2, 6, "tinker_2", "Second Workbench", "+1 crafting slot", 2.5e7, 3 * HOUR, { "tinkering" }, { { "craft.slots", "add", 1 } })
node("Colony", 3, 1, "mind_1", "Hive Mind", "Research 10% faster", 100000, 5 * MIN, {}, { { "research.speed", "pct", 0.1 } })
node("Colony", 3, 2, "mind_2", "Shared Memory", "+1 research slot", 2e6, 25 * MIN, { "mind_1" }, { { "research.slots", "add", 1 } })
node("Colony", 3, 3, "mind_3", "Deep Thought", "Research 25% faster", 1e8, 8 * HOUR, { "mind_2" }, { { "research.speed", "pct", 0.25 } })
node("Colony", 3, 4, "mind_4", "Many Minds", "+1 research slot", 1e10, 30 * HOUR, { "mind_3" }, { { "research.slots", "add", 1 } })
node("Colony", 4, 1, "treaty_1", "Scent Treaties", "+1 ally", 10000, MIN, {}, { { "ally.slots", "add", 1 } })
node("Colony", 4, 6, "council", "Council Calls", "Unlocks the Council Hill", 100000, 5 * MIN, { "treaty_1" }, {}, { "council_hill" })
node("Colony", 4, 2, "conquer_1", "Conqueror", "+1 territory cap", 1e6, 20 * MIN, { "treaty_1" }, { { "conquer.cap", "add", 1 } })
node("Colony", 4, 3, "conquer_2", "Overlord", "+1 territory cap", 5e8, 14 * HOUR, { "conquer_1" }, { { "conquer.cap", "add", 1 } })
node("Colony", 4, 4, "seize_1", "Fast Claims", "Capture 25% faster", 5e6, 45 * MIN, { "conquer_1" }, { { "conquer.speed", "pct", 0.25 } })
node("Colony", 4, 5, "split_claims", "Split Claims", "Capture 1 more point at once", 5e7, 5 * HOUR, { "seize_1" }, { { "conquer.points", "add", 1 } })
node("Colony", 5, 1, "royal_court", "Royal Court", "Unlocks the Queen's Court", 500000, 15 * MIN, {}, {}, { "queens_court" })
node("Colony", 5, 2, "queen_luck_1", "Courtly Manners", "+25% queen luck", 1e6, 30 * MIN, { "royal_court" }, { { "queen.luck", "pct", 0.25 } })
node("Colony", 5, 3, "queen_luck_2", "Royal Reputation", "+50% queen luck", 5e7, 6 * HOUR, { "queen_luck_1" }, { { "queen.luck", "pct", 0.5 } })
node("Colony", 5, 4, "queen_slot", "Co-Rulers", "+1 crowned queen", 5e9, 36 * HOUR, { "queen_luck_2" }, { { "queen.slots", "add", 1 } })
node("Colony", 6, 1, "stride_1", "Long Stride", "+4 walk speed", 25000, 2 * MIN, {}, { { "walk.speed", "add", 4 } })
node("Colony", 6, 2, "stride_2", "Sprinter", "+10 walk speed", 2e6, 25 * MIN, { "stride_1" }, { { "walk.speed", "add", 10 } })
node("Colony", 6, 3, "tasks_1", "Busy Colony", "+1 daily quest", 400000, 10 * MIN, { "stride_1" }, { { "quest.slots", "add", 1 } })
node("Colony", 6, 4, "tasks_2", "Amber Sense", "+50% Amber from quests", 2e8, 10 * HOUR, { "tasks_1" }, { { "amber.gain", "pct", 0.5 } })
-- stylua: ignore end

return Research
