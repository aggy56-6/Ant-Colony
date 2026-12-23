--!strict
-- Sale price per unit at a market multiplier of 1.
local Types = require(script.Parent.Parent.Types)

-- id, name, price, r, g, b
local rows: { { any } } = {
	{ "crumbs", "Crumbs", 3, 222, 184, 120 },
	{ "seeds", "Seeds", 3.3, 196, 160, 84 },
	{ "clay", "Clay", 4.6, 176, 104, 72 },
	{ "leaves", "Leaf Cuts", 7.5, 98, 168, 72 },
	{ "antbread", "Ant Bread", 12, 228, 200, 150 },
	{ "berry", "Berry Pulp", 32, 200, 52, 88 },
	{ "fungus", "Fungus", 42, 214, 206, 232 },
	{ "honeydew", "Honeydew", 58, 170, 220, 96 },
	{ "fiber", "Bark Fiber", 80, 140, 96, 60 },
	{ "pebbles", "Pebbles", 180, 150, 152, 160 },
	{ "bricks", "Mud Bricks", 330, 186, 96, 58 },
	{ "pollen", "Gold Pollen", 640, 255, 204, 48 },
	{ "honey", "Honey", 1100, 245, 166, 35 },
	{ "pheromone", "Pheromones", 2800, 190, 110, 230 },
	{ "quartz", "Quartz", 4600, 170, 225, 250 },
	{ "nectar", "Nectar", 2700, 255, 130, 170 },
	{ "jelly", "Royal Jelly", 5800, 250, 240, 190 },
	{ "spores", "Rare Spores", 8300, 110, 200, 180 },
	{ "glow", "Glow Essence", 29000, 140, 255, 120 },
	{ "moondew", "Moondew", 260000, 180, 200, 255 },
	{ "frostsilk", "Frost Silk", 2600000, 210, 245, 255 },
	{ "sunstone", "Sunstone", 9600000, 255, 150, 40 },
	{ "stormglass", "Stormglass", 28000000, 120, 170, 255 },
	{ "dreams", "Bottled Dreams", 1200000000, 230, 150, 255 },
	{ "heartwood", "Heartwood", 1300000000, 130, 70, 40 },
}

local Materials = { list = {} :: { Types.MaterialDef }, byId = {} :: { [string]: Types.MaterialDef } }
for i, r in rows do
	local def: Types.MaterialDef =
		{ id = r[1], name = r[2], price = r[3], color = Color3.fromRGB(r[4], r[5], r[6]), order = i }
	Materials.list[i] = def
	Materials.byId[def.id] = def
end
return Materials
