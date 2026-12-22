--!strict
-- Small garden scenery shared by the lawn, the territories and the market. Everything grows up from `cf`.
local Kit = require(script.Parent.Parent.Kit)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local Props = {
	GRASS = { rgb(104, 168, 62), rgb(126, 188, 70), rgb(84, 146, 58), rgb(150, 200, 84) },
	STONE = { rgb(168, 166, 160), rgb(146, 148, 152), rgb(188, 180, 166) },
	SOIL = rgb(150, 108, 72),
	BARK = rgb(116, 82, 56),
	STEM = rgb(92, 158, 66),
}
local GRASS, STONE, STEM = Props.GRASS, Props.STONE, Props.STEM

function Props.pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- Flat ground marking whose top sits at height y. Never casts a shadow, never collides.
function Props.disc(
	parent: Instance,
	cf: CFrame,
	y: number,
	diameter: number,
	color: Color3,
	material: Enum.Material?
)
	return Kit.cylinder(parent, cf * C(0, y - 0.5, 0), 1, diameter, {
		color = color,
		material = material or M.Ground,
		shadow = false,
	})
end

function Props.blade(
	parent: Instance,
	cf: CFrame,
	height: number,
	width: number,
	lean: number,
	color: Color3
): Part
	return Kit.egg(
		parent,
		cf * Angles(-lean, 0, 0) * C(0, height * 0.46, 0),
		V(width, height, width * 0.35),
		{ color = color, shadow = height > 14 }
	)
end

function Props.grass(parent: Instance, cf: CFrame, rng: Random, height: number, count: number)
	for i = 1, count do
		local turn = (i + rng:NextNumber() * 0.6) / count * 2 * math.pi
		local h = height * rng:NextNumber(0.6, 1)
		Props.blade(
			parent,
			cf * Angles(0, turn, 0) * C(0, 0, -height * 0.05),
			h,
			math.max(0.7, h * 0.12),
			rng:NextNumber(0.12, 0.5),
			Props.pick(rng, GRASS)
		)
	end
end

function Props.pebble(
	parent: Instance,
	cf: CFrame,
	rng: Random,
	size: number,
	color: Color3?,
	collide: boolean?
): Part
	local c = color or Props.pick(rng, STONE)
	return Kit.egg(
		parent,
		cf * C(0, size * 0.24, 0) * Angles(0, rng:NextNumber(0, 6), rng:NextNumber(-0.12, 0.12)),
		V(size, size * rng:NextNumber(0.55, 0.75), size * rng:NextNumber(0.75, 0.95)),
		{ color = Kit.shade(c, rng:NextNumber(-0.08, 0.08)), material = M.Slate, collide = collide }
	)
end

function Props.clover(parent: Instance, cf: CFrame, rng: Random, height: number)
	local top = cf * Angles(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.15, 0.15)) * C(0, height, 0)
	Kit.limb(parent, cf.Position, top.Position, height * 0.07, { color = STEM, shadow = false })
	Kit.ring(top * Angles(0, rng:NextNumber(0, 2), 0), 3, height * 0.24, function(_, rim)
		Kit.egg(
			parent,
			rim * Angles(0.25, 0, 0),
			V(height * 0.46, height * 0.07, height * 0.46),
			{ color = Props.pick(rng, GRASS) }
		)
	end)
end

function Props.daisy(parent: Instance, cf: CFrame, rng: Random, height: number, petal: Color3, heart: Color3?)
	local top = cf * Angles(rng:NextNumber(-0.18, 0.18), 0, rng:NextNumber(-0.18, 0.18)) * C(0, height, 0)
	local face = CFrame.new(top.Position) * Angles(0, rng:NextNumber(0, 6), 0) * Angles(-0.85, 0, 0)
	local r = height * 0.2
	Kit.limb(parent, cf.Position, top.Position, height * 0.05, { color = STEM, shadow = false })
	Kit.ring(face, 6, r, function(_, rim)
		Kit.egg(parent, rim * Angles(0.15, 0, 0), V(r * 0.95, r * 0.18, r * 1.7), { color = petal })
	end)
	Kit.egg(
		parent,
		face * C(0, r * 0.12, 0),
		V(r * 1.1, r * 0.6, r * 1.1),
		{ color = heart or rgb(250, 196, 52) }
	)
end

function Props.dandelion(parent: Instance, cf: CFrame, rng: Random, height: number, clock: boolean)
	local top = (cf * C(rng:NextNumber(-1, 1) * height * 0.08, height, 0)).Position
	Kit.limb(parent, cf.Position, top, height * 0.05, { color = STEM, shadow = false })
	if clock then
		Kit.ball(
			parent,
			C(top),
			height * 0.42,
			{ color = rgb(250, 250, 246), transparency = 0.55, shadow = false }
		)
		Kit.ball(parent, C(top), height * 0.1, { color = rgb(180, 150, 100) })
	else
		Kit.egg(parent, C(top), V(1, 0.45, 1) * height * 0.42, { color = rgb(255, 208, 46) })
		Kit.egg(
			parent,
			C(top + V(0, height * 0.07, 0)),
			V(1, 0.5, 1) * height * 0.28,
			{ color = rgb(255, 184, 30) }
		)
	end
	for i = 0, 2 do
		Props.blade(parent, cf * Angles(0, i * 2.1 + 0.4, 0), height * 0.55, height * 0.13, 1, GRASS[3])
	end
end

function Props.mushroom(parent: Instance, cf: CFrame, height: number, cap: Color3, spots: boolean?)
	Kit.cylinder(
		parent,
		cf * C(0, height * 0.35, 0),
		height * 0.7,
		height * 0.24,
		{ color = rgb(240, 230, 210) }
	)
	Kit.egg(parent, cf * C(0, height * 0.74, 0), V(height, height * 0.52, height), { color = cap })
	Kit.cylinder(
		parent,
		cf * C(0, height * 0.66, 0),
		height * 0.05,
		height * 0.8,
		{ color = rgb(250, 236, 214), shadow = false }
	)
	if spots then
		for i = 0, 2 do
			local spot = cf * Angles(0, i * 2.1, 0) * C(0, height * 0.92, -height * 0.24)
			Kit.egg(
				parent,
				spot * Angles(-0.5, 0, 0),
				V(0.2, 0.08, 0.2) * height,
				{ color = rgb(255, 250, 240), shadow = false }
			)
		end
	end
end

function Props.leaf(parent: Instance, cf: CFrame, length: number, color: Color3)
	Kit.egg(parent, cf, V(length * 0.5, length * 0.05, length), { color = color })
	Kit.block(
		parent,
		cf * C(0, length * 0.015, length * 0.12),
		V(length * 0.025, length * 0.045, length * 1.05),
		{ color = Kit.shade(color, -0.22), shadow = false }
	)
end

function Props.acorn(parent: Instance, cf: CFrame, height: number)
	Kit.egg(
		parent,
		cf * C(0, height * 0.42, 0),
		V(0.68, 0.84, 0.68) * height,
		{ color = rgb(196, 132, 66), collide = true }
	)
	Kit.egg(
		parent,
		cf * C(0, height * 0.72, 0),
		V(0.8, 0.42, 0.8) * height,
		{ color = rgb(120, 82, 50), material = M.Wood }
	)
	Kit.cylinder(
		parent,
		cf * C(0, height * 0.98, 0),
		height * 0.2,
		height * 0.09,
		{ color = rgb(96, 66, 42) }
	)
end

function Props.drop(parent: Instance, cf: CFrame, diameter: number)
	Kit.ball(parent, cf * C(0, diameter * 0.42, 0), diameter, {
		color = rgb(168, 222, 250),
		material = M.Glass,
		transparency = 0.35,
		reflectance = 0.15,
		shadow = false,
	})
	Kit.ball(
		parent,
		cf * C(-diameter * 0.2, diameter * 0.68, -diameter * 0.24),
		diameter * 0.22,
		{ color = rgb(255, 255, 255), shadow = false }
	)
end

-- Rough log between two ground points with pale cut ends.
function Props.twig(parent: Instance, a: Vector3, b: Vector3, thickness: number, color: Color3?)
	Kit.limb(parent, a, b, thickness, { color = color or Props.BARK, material = M.Wood })
	local along = (b - a).Unit * thickness * 0.04
	Kit.limb(parent, a - along, b + along, thickness * 0.7, { color = rgb(222, 184, 134), shadow = false })
end

return Props
