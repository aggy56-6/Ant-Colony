--!strict
-- Small garden scenery shared by the lawn, the territories and the market. Everything grows up from `cf`.
local Kit = require(script.Parent.Parent.Kit)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local Props = {
	GRASS = { rgb(104, 168, 62), rgb(126, 188, 70), rgb(84, 146, 58), rgb(150, 200, 84) },
	STONE = { rgb(200, 188, 168), rgb(182, 180, 184), rgb(216, 198, 172), rgb(184, 170, 162) },
	PETALS = {
		rgb(255, 252, 246),
		rgb(255, 176, 204),
		rgb(255, 224, 110),
		rgb(178, 160, 255),
		rgb(255, 146, 104),
	},
	SOIL = rgb(150, 108, 72),
	BARK = rgb(116, 82, 56),
	STEM = rgb(92, 158, 66),
	ROOT = 0.5, -- studs everything here goes on below its `cf`: the grass is drawn a little under y = 0
}
local GRASS, STONE, STEM, ROOT = Props.GRASS, Props.STONE, Props.STEM, Props.ROOT

function Props.pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- Where a model keeps the parts that only decorate: switched off on weak phones, so nothing solid goes in here.
function Props.fine(parent: Instance): Instance
	local found = parent:FindFirstChild("Fine")
	if found then
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = "Fine"
	folder.Parent = parent
	return folder
end

-- Square bar between two points.
function Props.bar(parent: Instance, a: Vector3, b: Vector3, thickness: number, look: Kit.Look): Part
	local up = (b - a).Unit
	local side = if math.abs(up.Y) > 0.99 then Vector3.xAxis else up:Cross(Vector3.yAxis).Unit
	return Kit.block(
		parent,
		CFrame.fromMatrix((a + b) / 2, side, up),
		V(thickness, (b - a).Magnitude, thickness),
		look
	)
end

-- One storey of something round, built from two crossed blocks. Its base is at `cf`. The second is a hair flatter, so
-- the grain of one top never shimmers through the other.
function Props.tier(parent: Instance, cf: CFrame, height: number, width: number, look: Kit.Look)
	local at = cf * C(0, height / 2, 0)
	Kit.block(parent, at, V(width, height, width * 0.7), look)
	Kit.block(parent, at, V(width * 0.7, height - 0.06, width), look)
end

-- Flat ground marking whose top sits at height y. Casts no shadow, and feet stand on it.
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
		collide = true,
		shadow = false,
	})
end

-- Flat ring of straight pieces whose top sits at height y; `radius` is its outer edge.
function Props.hoop(
	parent: Instance,
	cf: CFrame,
	y: number,
	radius: number,
	width: number,
	sides: number,
	look: Kit.Look
)
	local middle = radius - width / 2
	-- mitred by overlap: each piece reaches the outer corner
	local length = 2 * radius * math.tan(math.pi / sides)
	Kit.ring(cf * C(0, y - 0.5, 0), sides, middle, function(_, spot)
		Kit.block(parent, spot, V(length, 1, width), look)
	end)
end

function Props.blade(
	parent: Instance,
	cf: CFrame,
	height: number,
	width: number,
	lean: number,
	color: Color3
): Part
	return Kit.wedge(
		parent,
		cf * Angles(-lean, 0, 0) * C(0, height * 0.46 - ROOT / 2, 0),
		V(width * 0.55, height + ROOT, width * 1.3),
		{ color = color, shadow = height > 14 }
	) :: any
end

function Props.grass(parent: Instance, cf: CFrame, rng: Random, height: number, count: number)
	for i = 1, count do
		local turn = (i + rng:NextNumber() * 0.6) / count * 2 * math.pi
		local h = height * rng:NextNumber(0.6, 1)
		local width = math.max(0.7, h * 0.12)
		Props.blade(
			parent,
			cf * Angles(0, turn, 0) * C(i * width * 0.12, 0, -height * 0.05), -- no two flush side by side
			h,
			width,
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
	local tall = size * rng:NextNumber(0.5, 0.7)
	local at = cf * Angles(0, rng:NextNumber(0, 6), rng:NextNumber(-0.12, 0.12))
	local deeper = math.max(0, ROOT - tall * 0.1)
	local stone = Kit.block(
		parent,
		at * C(0, tall * 0.4 - deeper / 2, 0),
		V(size * 0.86, tall + deeper, size * rng:NextNumber(0.62, 0.8)),
		{
			color = Kit.shade(c, rng:NextNumber(-0.08, 0.08)),
			material = M.Slate,
			collide = collide,
			shadow = size > 5,
		}
	)
	if size > 14 then -- a boulder is a pile of cut faces
		Kit.block(parent, at * C(size * 0.06, tall * 0.94, 0), V(size * 0.6, tall * 0.3, size * 0.44), {
			color = Kit.shade(c, 0.14),
			material = M.Slate,
		})
		Kit.block(
			parent,
			at * C(size * 0.4, tall * 0.2, size * 0.16) * Angles(0, 0.5, 0),
			V(0.4, 0.5, 0.42) * size,
			{
				color = Kit.shade(c, -0.12),
				material = M.Slate,
			}
		)
	end
	return stone
end

function Props.clover(parent: Instance, cf: CFrame, rng: Random, height: number)
	local top = cf * Angles(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.15, 0.15)) * C(0, height, 0)
	Props.bar(parent, cf * V(0, -ROOT, 0), top.Position, height * 0.07, { color = STEM, shadow = false })
	Kit.ring(top * Angles(0, rng:NextNumber(0, 2), 0), 3, height * 0.24, function(_, rim)
		Kit.block(
			parent,
			rim * Angles(0.25, 0, 0),
			V(height * 0.38, height * 0.07, height * 0.38),
			{ color = Props.pick(rng, GRASS) }
		)
	end)
end

function Props.daisy(parent: Instance, cf: CFrame, rng: Random, height: number, petal: Color3, heart: Color3?)
	local top = cf * Angles(rng:NextNumber(-0.18, 0.18), 0, rng:NextNumber(-0.18, 0.18)) * C(0, height, 0)
	local face = CFrame.new(top.Position) * Angles(0, rng:NextNumber(0, 6), 0) * Angles(-0.85, 0, 0)
	local r = height * 0.2
	Props.bar(parent, cf * V(0, -ROOT, 0), top.Position, height * 0.05, { color = STEM, shadow = false })
	Kit.ring(face, 6, r, function(i, rim)
		Kit.block(
			parent,
			rim * Angles(0.15, 0, 0),
			V(r * 0.84, r * 0.18, r * 1.5),
			{ color = if i % 2 == 0 then petal else Kit.shade(petal, -0.08) }
		)
	end)
	Kit.block(
		parent,
		face * C(0, r * 0.14, 0),
		V(r * 0.95, r * 0.5, r * 0.95),
		{ color = heart or rgb(250, 196, 52) }
	)
end

-- Low flower for drifts: four parts, two crossed petals and a heart.
function Props.bloom(parent: Instance, cf: CFrame, height: number, petal: Color3)
	local top = cf * C(0, height, 0) * Angles(-0.35, 0, 0)
	Kit.block(parent, cf * C(0, (height - ROOT) / 2, 0), V(height * 0.1, height + ROOT, height * 0.1), {
		color = STEM,
		shadow = false,
	})
	for i = 0, 1 do
		Kit.block(
			parent,
			top * Angles(0, i * math.pi / 2, 0) * C(0, i * 0.06, 0),
			V(height * 0.72, height * 0.1, height * 0.28),
			{ color = petal, shadow = false }
		)
	end
	Kit.block(parent, top * C(0, height * 0.06, 0), V(0.24, 0.14, 0.24) * height, {
		color = rgb(255, 206, 70),
		shadow = false,
	})
end

function Props.dandelion(parent: Instance, cf: CFrame, rng: Random, height: number, clock: boolean)
	local top = (cf * C(rng:NextNumber(-1, 1) * height * 0.08, height, 0)).Position
	Props.bar(parent, cf * V(0, -ROOT, 0), top, height * 0.05, { color = STEM, shadow = false })
	if clock then
		Kit.block(
			parent,
			C(top) * Angles(0.6, 0.4, 0.6),
			V(1, 1, 1) * height * 0.3,
			{ color = rgb(250, 250, 246), transparency = 0.55, shadow = false }
		)
		Kit.block(parent, C(top), V(1, 1, 1) * height * 0.1, { color = rgb(180, 150, 100) })
	else
		Kit.block(parent, C(top), V(1, 0.3, 1) * height * 0.34, { color = rgb(255, 208, 46) })
		Kit.block(
			parent,
			C(top + V(0, height * 0.07, 0)) * Angles(0, 0.78, 0),
			V(1, 0.4, 1) * height * 0.24,
			{ color = rgb(255, 184, 30) }
		)
	end
	for i = 0, 2 do
		Props.blade(parent, cf * Angles(0, i * 2.1 + 0.4, 0), height * 0.55, height * 0.13, 1, GRASS[3])
	end
end

function Props.mushroom(parent: Instance, cf: CFrame, height: number, cap: Color3, spots: boolean?)
	local thick = height * 0.22
	Kit.block(parent, cf * C(0, height * 0.3 - ROOT / 2, 0), V(thick, height * 0.6 + ROOT, thick), {
		color = rgb(240, 230, 210),
	})
	Kit.block(parent, cf * C(0, height * 0.68, 0), V(0.92, 0.22, 0.92) * height, { color = cap })
	Kit.block(
		parent,
		cf * C(0, height * 0.86, 0),
		V(0.62, 0.16, 0.62) * height,
		{ color = Kit.shade(cap, 0.1) }
	)
	if spots then
		for i, p in { V(0.1, 0.95, -0.12), V(-0.18, 0.69, -0.46), V(0.46, 0.7, 0.1), V(-0.16, 0.95, 0.14) } do
			local side = 0.16 + i % 2 * 0.06
			local size = if p.Y > 0.9
				then V(side, 0.04, side)
				elseif math.abs(p.X) > 0.4 then V(0.04, 0.13, side)
				else V(side, 0.13, 0.04)
			Kit.block(parent, cf * C(p * height), size * height, {
				color = rgb(255, 250, 240),
				shadow = false,
			})
		end
	end
end

function Props.leaf(parent: Instance, cf: CFrame, length: number, color: Color3)
	Kit.block(parent, cf, V(0.46, 0.06, 0.5) * length, { color = color })
	Kit.block(parent, cf, V(0.28, 0.03, 0.84) * length, { color = Kit.shade(color, 0.08) })
	Kit.block(
		parent,
		cf * C(0, length * 0.02, length * 0.12),
		V(length * 0.03, length * 0.05, length * 1.05),
		{ color = Kit.shade(color, -0.22), shadow = false }
	)
end

function Props.acorn(parent: Instance, cf: CFrame, height: number)
	local nut = rgb(204, 138, 68)
	Kit.block(
		parent,
		cf * C(0, height * 0.36, 0),
		V(0.58, 0.56, 0.58) * height,
		{ color = nut, collide = true }
	)
	Kit.block(
		parent,
		cf * C(0, height * 0.05 - ROOT / 2, 0),
		V(height * 0.32, height * 0.12 + ROOT, height * 0.32),
		{ color = Kit.shade(nut, -0.15) }
	)
	Kit.block(
		parent,
		cf * C(0, height * 0.72, 0),
		V(0.74, 0.18, 0.74) * height,
		{ color = rgb(120, 82, 50), material = M.Wood }
	)
	Kit.block(
		parent,
		cf * C(0, height * 0.86, 0),
		V(0.5, 0.12, 0.5) * height,
		{ color = rgb(142, 98, 62), material = M.Wood }
	)
	Kit.block(parent, cf * C(0, height * 0.98, 0), V(0.09, 0.18, 0.09) * height, { color = rgb(96, 66, 42) })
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
	Props.bar(parent, a, b, thickness * 0.9, { color = color or Props.BARK, material = M.Wood })
	local along = (b - a).Unit * thickness * 0.04
	Props.bar(parent, a - along, b + along, thickness * 0.62, { color = rgb(222, 184, 134), shadow = false })
end

return Props
