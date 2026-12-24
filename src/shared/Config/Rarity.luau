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
	-- How often a rotating shop slot shows an item of this rarity, before luck. Luck
	-- multiplies every weight from the player's own tier on, and never Uncommon.
	shopWeight = {
		Common = 0,
		Uncommon = 45,
		Rare = 28,
		Epic = 20,
		Legendary = 9,
		Mythic = 3.5,
		Secret = 1.4,
		Divine = 0.25,
		Titan = 0.04,
	} :: { [string]: number },
	-- The shop grows with the player. Their tier is the rarity of the best forager they have, or a better one that they
	-- earn in `easy` seconds. What lies n rarities above it weighs climb[n + 1] or more; what lies n below has fade[n] and comes in bigger piles.
	easy = 600,
	climb = { 40, 5, 1, 0.2 },
	fade = { 45, 35, 25, 20 },
	-- Share of `climb` for the greatest finds, so that they stay a moment to remember.
	scarce = { Secret = 0.35, Divine = 0.05, Titan = 0.02 } :: { [string]: number },
	pile = 2, -- times the copies of anything below the player's tier
	-- After at most this many restocks one of this rarity or a better one is sure to come: { while it is the next tier or
	-- further off, once it is the player's own }. Only restocks the player is here for count.
	sure = {
		Uncommon = { 2, 2 },
		Rare = { 6, 2 },
		Epic = { 9, 2 },
		Legendary = { 12, 2 },
		Mythic = { 12, 3 },
		Secret = { 24, 9 },
		Divine = { 60, 30 },
		Titan = { 120, 60 },
	} :: { [string]: { number } },
	wish = 4, -- times likelier than its neighbours, whenever one of its rarity comes
	-- When a promise is kept without a wish: how much likelier it is a building the player never had, and one they can pay for soon.
	fresh = 3,
	inReach = 4,
	-- { min, max } copies when it appears
	stock = {
		Common = { 5, 12 },
		Uncommon = { 3, 6 },
		Rare = { 2, 4 },
		Epic = { 1, 3 },
		Legendary = { 1, 2 },
		Mythic = { 1, 2 },
		Secret = { 1, 1 },
		Divine = { 1, 1 },
		Titan = { 1, 1 },
	} :: { [string]: { number } },
}
return Rarity
