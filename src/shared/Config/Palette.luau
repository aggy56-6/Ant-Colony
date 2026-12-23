--!strict
-- Colony colours (index stored in identity.color) and emblem ids drawn by Models/Emblems.
return {
	colony = {
		Color3.fromRGB(226, 74, 60),
		Color3.fromRGB(58, 134, 232),
		Color3.fromRGB(82, 184, 82),
		Color3.fromRGB(246, 178, 44),
		Color3.fromRGB(160, 90, 220),
		Color3.fromRGB(40, 190, 190),
		Color3.fromRGB(240, 120, 180),
		Color3.fromRGB(240, 240, 235),
		Color3.fromRGB(70, 74, 90),
		Color3.fromRGB(150, 98, 60),
	},
	neutral = Color3.fromRGB(150, 140, 125),
	elite = Color3.fromRGB(92, 26, 34), -- wild soldiers far stronger than their species; drawn bigger as well
	ELITE_SCALE = 1.22,
	emblems = { "mandible", "leaf", "drop", "crown", "sun", "moon", "star", "acorn", "eye", "mushroom" },
}
