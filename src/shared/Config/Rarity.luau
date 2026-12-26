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
	-- The rest are treasures: at most one comes with a restock. { chance for a player of that very tier without any luck,
	-- what it never exceeds }. Luck multiplies the chance, and only close to the limit it helps less and less. All luck
	-- skills make 5.2 and ten prestiges 300 of it: then a Titan comes 1 to 2 times an hour (tests/unit/stock).
	treasure = {
		Legendary = { 0.4, 0.35 },
		Mythic = { 0.125, 0.24 },
		Secret = { 0.019, 0.2 },
		Divine = { 0.0055, 0.17 },
		Titan = { 0.0012, 0.3 },
	} :: { [string]: { number } },
	-- Restocks that bring a treasure by chance, at most. When it gets crowded the best rarity keeps its chance and the
	-- others share what is left.
	together = 0.8,
	-- Both times this for what lies one, two, three or more rarities above the tier, or one, two or more below it.
	-- Uncommon never gains, which thins it out as the others grow.
	above = { 0.5, 0.2, 0.05 },
	below = { 1.5, 2 },
	-- For finds up to Epic luck counts as luck ^ power, at most `most`: they come often enough.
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
	-- When no better forager than the best of a colony was in the shop for so many restocks, and the player can pay for one,
	-- it is sure to come: { before the first prestige, after it }. The same for chambers and for barracks.
	better = { 4, 8 },
	wish = 4, -- times likelier than its neighbours, whenever one of its rarity comes
	-- A wish comes faster the closer the player is to paying for it: `most` times as fast with the whole price in the
	-- purse or earned in an hour, and evenly less down to the usual pace for one that costs `far` times as much.
	wishPace = { most = 2.5, far = 1000 },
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
