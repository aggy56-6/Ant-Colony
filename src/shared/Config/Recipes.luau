--!strict
-- Tinker Burrow recipes. Tier 1 is free; higher tiers are bought once with sugar.
local Types = require(script.Parent.Parent.Types)
local HOUR = 3600
local Recipes = {
	tierCost = { 0, 1e7, 2.5e10 },
	list = {
		{
			id = "elder_marker",
			name = "Elder Marker",
			tier = 1,
			time = 1200,
			sugar = 0,
			gives = "elder_marker",
			materials = { pollen = 1000, honeydew = 2000 },
			buildings = { scent_marker_work = 1 },
		},
		{
			id = "golden_vault",
			name = "Golden Honeypot Vault",
			tier = 1,
			time = 900,
			sugar = 0,
			gives = "golden_vault",
			materials = { bricks = 5000, pollen = 2500 },
			buildings = { honeypot_vault = 1 },
		},
		{
			id = "royal_vat",
			name = "Imperial Jelly Vat",
			tier = 2,
			time = HOUR,
			sugar = 0,
			gives = "royal_vat",
			materials = { nectar = 10000, honey = 5000 },
			buildings = { jelly_vat = 1 },
		},
		{
			id = "grand_archive",
			name = "Grand Spore Archive",
			tier = 2,
			time = 2 * HOUR,
			sugar = 0,
			gives = "grand_archive",
			materials = { pheromone = 10000, fungus = 20000 },
			buildings = { spore_archive = 1 },
		},
		{
			id = "resin_dome",
			name = "Resin Dome",
			tier = 3,
			time = 8 * HOUR,
			sugar = 0,
			gives = "resin_dome",
			materials = { moondew = 20000, glow = 50000 },
			buildings = {},
		},
	} :: { Types.RecipeDef },
	byId = {} :: { [string]: Types.RecipeDef },
}
for _, r in Recipes.list do
	Recipes.byId[r.id] = r
end
return Recipes
