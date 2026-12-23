--!strict
-- How high every flat thing on the ground has its top. The only place that says so: a new carpet, path or plate gets its
-- height here, never a number of its own.
--
-- From the War Table (950 studs up) a phone's depth buffer can't tell surfaces less than about 0.13 studs apart, so two
-- layers that can lie over one another are STEP apart. Layers on one line never overlap. `lune run tools/fit` checks it.
local STEP = 0.14

local LAND = 0.25
local Layers = {
	STEP = STEP,
	FAR = 0, -- the neighbours' lawn, beyond the fence
	UNDERLAY = -0.6, -- under the mown strips
	LAWN = -0.45, -- whatever grows here has to reach this deep: see Props.ROOT
	TURF = -0.31, -- patches in the lawn
	VERGE = -0.17, -- grass edge of a path
	RIM = -0.17, -- the soil a plot's border stands on
	PATH = -0.03, -- up to 0.015 higher, so that slabs lying across one another don't merge
	BED = -0.03,
	CLOD = 0.11, -- turned soil on a plot's bed
	LAND = LAND, -- owned land
	GRID = LAND + 0.08, -- thin lines, only seen from near
	AURA = LAND + STEP,
	MARK = LAND + 2 * STEP, -- while building: a rim, and one step higher the rarity's colour, under what stands there
	PLATE = LAND + 4 * STEP, -- under a building in hand
}

-- Floors of a territory, from the one that covers the ends of the paths upwards.
function Layers.floor(level: number): number
	return 0.12 + (level - 1) * STEP
end

return Layers
