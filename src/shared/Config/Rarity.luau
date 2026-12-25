--!strict
local Rarity = {
	order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Divine", "Titan" },
	color = {
		Common = Color3.fromRGB(176, 190, 197),
		Uncommon = Color3.fromRGB(120, 200, 90),
		Rare = Color3.fromRGB(70, 150, 240),
		Epic = Color3.fromRGB(170, 90, 230),
		Legendary = Color3.fromRGB(255, 170, 40),
		Mythic = Color3.fromRGB(240, 70, 90),
		Secret = Color3.fromRGB(60, 60, 75),
		Divine = Color3.fromRGB(255, 225, 120),
		Titan = Color3.fromRGB(60, 230, 200),
	} :: { [string]: Color3 },
	-- The shop, see Logic/Stock. A find must feel like one at every stage of the game, so the rarity itself rules and the
	-- player's level only leans on it. Their tier is the rarity of the best forager they have, or a better one that they
	-- earn in `easy` seconds.
	easy = 600,
	-- How often a place on the shelves holds an item of this rarity, next to the others.
	shopWeight = { Uncommon = 45, Rare = 22, Epic = 8 } :: { [string]: number },
	-- The rest are treasures: at most one comes with a restock, with this chance for a player of that very tier.
	treasure = {
		Legendary = 0.2,
		Mythic = 0.1,
		Secret = 0.04,
		Divine = 0.015,
		Titan = 0.006,
	} :: { [string]: number },
	-- Both times this for what lies one, two, three or more rarities above the tier, or one, two or more below it.
	-- Uncommon never gains, which thins it out as the others grow.
	above = { 0.5, 0.2, 0.05 },
	below = { 1.5, 2 },
	-- Luck counts as luck ^ power, at most `most`: research, prestige and an event together reach 150.
	luck = { power = 0.3, most = 2.5 },
	-- After at most this many restocks one of this rarity or a better one is sure to come: { while it is the next tier or
	-- further off, once it is the player's own }. Only restocks the player is here for count.
	sure = {
		Uncommon = { 2, 2 },
		Rare = { 5, 3 },
		Epic = { 10, 5 },
		Legendary = { 12, 8 },
		Mythic = { 30, 18 },
		Secret = { 60, 40 },
		Divine = { 120, 90 },
		Titan = { 240, 180 },
	} :: { [string]: { number } },
	wish = 4, -- times likelier than its neighbours, whenever one of its rarity comes
	-- How much likelier a treasure is a forager (a colony lives on those), a building the player never had, and one they
	-- can pay for soon.
	forager = 2,
	fresh = 3,
	inReach = 4,
	-- { min, max } copies when it appears
	stock = {
		Common = { 5, 12 },
		Uncommon = { 2, 5 },
		Rare = { 1, 3 },
		Epic = { 1, 2 },
		Legendary = { 1, 1 },
		Mythic = { 1, 1 },
		Secret = { 1, 1 },
		Divine = { 1, 1 },
		Titan = { 1, 1 },
	} :: { [string]: { number } },
}
return Rarity
