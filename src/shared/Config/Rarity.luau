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
	-- Chance that a rotating shop slot shows an item of this rarity, before luck. Luck multiplies every weight past Uncommon.
	shopWeight = {
		Common = 0,
		Uncommon = 45,
		Rare = 28,
		Epic = 14,
		Legendary = 6.5,
		Mythic = 3.5,
		Secret = 1.4,
		Divine = 0.5,
		Titan = 0.1,
	} :: { [string]: number },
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
