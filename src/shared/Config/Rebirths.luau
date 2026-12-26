--!strict
-- What only a prestige gives: one copy of each, for ever, handed out at the start of a new life (Config/Prestige.ROADMAP).
--
-- How strong they are. A new life begins with a few dozen workers and a small purse, so each one is worth about what a
-- good building of its rarity is worth, and no more: per worker a forager lies between two neighbours of that rarity in
-- the shop, and it wants a crew of that size, so the first workers carry a beginner over the first hour while the full
-- rate still has to be built up with chambers. A squad is about as strong as its neighbours' and has a power of its own.
-- Late in a life those numbers are small. What stays worth the tiles then is the glow round each of them: it helps every
-- neighbour by a share, whatever that neighbour is, and adds to markers and to the other glows.
-- The foragers' kind is "special", as with those from the Tinker Burrow: the shop follows bought foragers only.
local Types = require(script.Parent.Parent.Types)

-- stylua: ignore start
local list: { Types.BuildingDef } = {
	-- worth per worker just above the Scent Lab
	{ id = "ember_garden", name = "Ember Garden", rarity = "Epic", prestige = 2, kind = "special", order = 101,
		desc = "Fire lilies that bloom from ash. Foragers nearby work 15% faster.",
		material = "nectar", rate = 8, jobs = 63, buildTime = 1800, size = { 9, 9 },
		aura = { radius = 14, stat = "forage.rate", pct = 0.15 },
		cost = 0, shop = false, keep = true, limit = 1 },
	-- between the Jelly Vat and the Spore Archive
	{ id = "sunheart_forge", name = "Sunheart Forge", rarity = "Legendary", prestige = 5, kind = "special", order = 102,
		desc = "Hammers light out of a small sun. Foragers nearby work 20% faster.",
		material = "glow", rate = 4, jobs = 172, buildTime = 3600, size = { 10, 10 },
		aura = { radius = 15, stat = "forage.rate", pct = 0.2 },
		cost = 0, shop = false, keep = true, limit = 1 },
	-- between the Glowworm Den and the Moonwell
	{ id = "starfall_well", name = "Starfall Well", rarity = "Mythic", prestige = 8, kind = "special", order = 103,
		desc = "One star fell in. It still shines. Foragers nearby work 25% faster.",
		material = "moondew", rate = 10, jobs = 321, buildTime = 7200, size = { 10, 10 },
		aura = { radius = 16, stat = "forage.rate", pct = 0.25 },
		cost = 0, shop = false, keep = true, limit = 1 },

	{ id = "ashwing_roost", name = "Ashwing Roost", rarity = "Epic", prestige = 3, kind = "barracks", order = 301,
		desc = "Ants with wings of ember. Soldiers from nearby hit 10% harder.",
		unit = "ashwing", squad = 3, spawnInterval = 18, buildTime = 1800, size = { 9, 9 },
		aura = { radius = 14, stat = "unit.damage", pct = 0.1 },
		cost = 0, shop = false, keep = true, limit = 1 },
	{ id = "phoenix_nest", name = "Phoenix Nest", rarity = "Mythic", prestige = 6, kind = "barracks", order = 302,
		desc = "The egg never cools down. Soldiers from nearby are 15% tougher.",
		unit = "phoenix_ant", squad = 2, spawnInterval = 24, buildTime = 5400, size = { 10, 10 },
		aura = { radius = 15, stat = "unit.hp", pct = 0.15 },
		cost = 0, shop = false, keep = true, limit = 1 },
	{ id = "umbra_gate", name = "Umbra Gate", rarity = "Secret", prestige = 9, kind = "barracks", order = 303,
		desc = "Knights step out of a dark sun. Soldiers from nearby hit 20% harder.",
		unit = "umbra_knight", squad = 2, spawnInterval = 32, buildTime = 10800, size = { 12, 12 },
		aura = { radius = 16, stat = "unit.damage", pct = 0.2 },
		cost = 0, shop = false, keep = true, limit = 1 },

	{ id = "eternal_crown", name = "Eternal Crown", rarity = "Titan", prestige = 10, kind = "decor", order = 200,
		desc = "Ten jewels for ten lives.", buildTime = 0, size = { 10, 10 },
		cost = 0, shop = false, keep = true, limit = 1 },
}
-- stylua: ignore end
return list
