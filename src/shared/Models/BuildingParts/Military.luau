--!strict
-- Shared pieces for barracks, specials and decor: natural looks, thorns, horns, banners, shields.
local Kit = require(script.Parent.Parent.Kit)

local Types = require(script.Parent.Parent.Parent.Types)

-- Same shape as Models/Buildings; restated because requiring that module from its own children would be circular.
export type Context = { def: Types.BuildingDef, w: number, d: number, colony: Color3, rng: Random }
export type Builder = (model: Model, ctx: Context) -> ()

type Look = Kit.Look
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Kit.rgb
local M = {}

local function look(color: Color3, material: Enum.Material?, extra: Look?): Look
	local l: Look = if extra then table.clone(extra) else {}
	l.color = color
	l.material = material or Enum.Material.SmoothPlastic
	return l
end
M.look = look

M.bark = look(rgb(122, 84, 56), Enum.Material.Wood)
M.barkDark = look(rgb(84, 58, 42), Enum.Material.Wood)
M.twig = look(rgb(150, 108, 70), Enum.Material.Wood)
M.wood = look(rgb(214, 170, 112), Enum.Material.WoodPlanks)
M.stone = look(rgb(156, 152, 146), Enum.Material.Slate)
M.stoneDark = look(rgb(108, 106, 108), Enum.Material.Slate)
M.sand = look(rgb(218, 188, 134), Enum.Material.Sand)
M.leaf = look(rgb(98, 164, 68), Enum.Material.Grass)
M.leafDark = look(rgb(58, 118, 56), Enum.Material.Grass)
M.metal = look(rgb(190, 194, 202), Enum.Material.Metal)
M.gold = look(rgb(240, 190, 70), Enum.Material.Metal)
M.silk = look(rgb(240, 238, 230), Enum.Material.Fabric)
M.bone = look(rgb(238, 224, 194))
M.black = look(rgb(38, 34, 40))
M.hole = look(rgb(30, 22, 22))

function M.solid(l: Look): Look
	local copy = table.clone(l)
	copy.collide = true
	return copy
end
function M.tiny(l: Look): Look
	local copy = table.clone(l)
	copy.shadow = false
	return copy
end
function M.named(l: Look, name: string): Look
	local copy = M.tiny(l)
	copy.name = name
	return copy
end
function M.glow(color: Color3, name: string?): Look
	return look(color, Enum.Material.Neon, { shadow = false, name = name or "Glow" })
end
function M.glass(color: Color3, transparency: number): Look
	return look(color, Enum.Material.Glass, { transparency = transparency, reflectance = 0.1 })
end
function M.cloth(color: Color3): Look
	return look(color, Enum.Material.Fabric)
end

-- Tapered at both ends; hide the `a` end inside something to get a thorn, claw or petal.
function M.spike(parent: Instance, a: Vector3, b: Vector3, thick: number, l: Look, flat: number?): Part
	local up = (b - a).Unit
	local side = if math.abs(up.Y) > 0.99 then Vector3.xAxis else up:Cross(Vector3.yAxis).Unit
	return Kit.egg(
		parent,
		CFrame.fromMatrix((a + b) / 2, side, up),
		V(thick, (b - a).Magnitude, flat or thick),
		l
	)
end
-- Curved horn through the points: round bars with rounded joints, thinning to a point.
function M.horn(parent: Instance, points: { Vector3 }, thick: number, l: Look)
	local n = #points - 1
	for i = 1, n do
		local d = thick * (1 - (i - 1) / (n + 0.6))
		if i < n then
			Kit.limb(parent, points[i], points[i + 1], d, l)
			Kit.ball(parent, C(points[i + 1]), d * 1.02, l)
		else
			local back = (points[i] - points[i + 1]).Unit
			M.spike(parent, points[i] + back * d * 0.6, points[i + 1], d, l)
		end
	end
end
-- The creatures' own building blocks: a square bar, a jointed claw of bars, and dark corner eyes with a glint.
function M.bar(parent: Instance, a: Vector3, b: Vector3, thick: number, l: Look, flat: number?): Part
	local up = (b - a).Unit
	local side = if math.abs(up.Y) > 0.99 then Vector3.xAxis else up:Cross(Vector3.yAxis).Unit
	return Kit.block(
		parent,
		CFrame.fromMatrix((a + b) / 2, side, up),
		V(thick, (b - a).Magnitude, flat or thick),
		l
	)
end
function M.claw(parent: Instance, points: { Vector3 }, thick: number, l: Look, tip: Look?)
	local n = #points - 1
	for i = 1, n do
		local d = thick * (1 - (i - 1) / (n + 0.8))
		local along = (points[i + 1] - points[i]).Unit
		M.bar(
			parent,
			points[i] - along * d * (if i > 1 then 0.3 else 0),
			points[i + 1] + along * d * (if i < n then 0.3 else 0),
			d,
			if i == n and tip then tip else l
		)
	end
end
-- `head` is the size of the block at `cf` whose front corners (-Z) carry the eyes.
function M.eyes(parent: Instance, cf: CFrame, head: Vector3, size: number, glint: Look?, height: number?)
	for _, x in { -1, 1 } do
		local at = cf * C(x * (head.X / 2 - size * 0.4), height or head.Y * 0.08, -head.Z / 2 + size * 0.4)
		Kit.block(parent, at, V(size, size * 1.12, size), M.tiny(M.black))
		Kit.block(
			parent,
			at * C(x * size * 0.1, size * 0.24, -size * 0.36),
			V(size * 0.46, size * 0.46, size * 0.36),
			glint or look(rgb(255, 252, 244), nil, { shadow = false })
		)
	end
end
-- Flat round plate whose face points along the CFrame's -Z.
function M.disc(parent: Instance, cf: CFrame, diameter: number, thick: number, l: Look): Part
	return Kit.cylinder(parent, cf * A(math.pi / 2, 0, 0), thick, diameter, l)
end
-- Standing half-ring of bars from ground to ground, `width` between feet.
function M.arch(
	parent: Instance,
	cf: CFrame,
	width: number,
	height: number,
	thick: number,
	n: number,
	l: Look
)
	local last: Vector3? = nil
	for i = 0, n do
		local a = math.pi * i / n
		local p = (cf * C(-math.cos(a) * width / 2, math.sin(a) * height, 0)).Position
		if last then
			local dir = (p - last).Unit * thick * 0.2
			Kit.limb(parent, last - dir, p + dir, thick, l)
		end
		last = p
	end
end
-- Swallow-tailed cloth hanging from the CFrame (top centre), facing -Z. Four parts.
function M.banner(parent: Instance, cf: CFrame, w: number, h: number, colony: Color3)
	local body = M.named(M.cloth(colony), "Hang")
	Kit.cylinder(parent, cf * A(0, 0, math.pi / 2), w + 0.9, 0.35, M.tiny(M.twig))
	local cloth: { BasePart } = { Kit.block(parent, cf * C(0, -h * 0.38, 0), V(w, h * 0.76, 0.16), body) }
	for _, side in { -1, 1 } do
		local tail = Kit.wedge(
			parent,
			cf * C(side * w / 4, -h * 0.88, 0) * A(0, side * math.pi / 2, 0) * A(math.pi, 0, 0),
			V(0.16, h * 0.24, w / 2),
			body
		)
		table.insert(cloth, tail)
	end
	for _, part in cloth do
		part.PivotOffset = part.CFrame:Inverse() * cf -- all swing from the rod
	end
end
-- Banner on its own pole standing on the CFrame. Six parts.
function M.standard(parent: Instance, cf: CFrame, height: number, w: number, h: number, colony: Color3)
	Kit.cylinder(parent, cf * C(0, height / 2, 0.25), height, 0.4, M.twig)
	Kit.ball(parent, cf * C(0, height, 0.25), 0.9, M.tiny(M.gold))
	M.banner(parent, cf * C(0, height - 0.8, 0), w, h, colony)
end
-- Round shield facing -Z. Three parts.
function M.shield(parent: Instance, cf: CFrame, diameter: number, colony: Color3, rim: Look?)
	local r = M.tiny(rim or M.bone)
	M.disc(parent, cf, diameter, 0.4, r)
	M.disc(parent, cf * C(0, 0, -0.12), diameter * 0.78, 0.4, look(colony, nil, { shadow = false }))
	Kit.egg(parent, cf * C(0, 0, -0.3), V(diameter * 0.3, diameter * 0.3, 0.7), r)
end
-- Teardrop leaf from stalk to tip, flat face along `normal`.
function M.leafBlade(parent: Instance, a: Vector3, b: Vector3, width: number, l: Look, normal: Vector3?): Part
	local up = (b - a).Unit
	local n = normal or Vector3.yAxis
	local side = up:Cross(n).Unit
	return Kit.egg(
		parent,
		CFrame.fromMatrix((a + b) / 2, side, up),
		V(width, (b - a).Magnitude, math.max(0.2, width * 0.08)),
		l
	)
end
return M
