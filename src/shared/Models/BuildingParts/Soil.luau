--!strict
-- Shared building pieces: soil mounds, doorways, colony accents.
local Kit = require(script.Parent.Parent.Kit)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local Soil = {}

Soil.PAD = 0.48 -- top of the trampled soil; floors go above it

Soil.light = Kit.rgb(178, 132, 88)
Soil.mid = Kit.rgb(148, 104, 68)
Soil.dark = Kit.rgb(104, 72, 50)
Soil.hole = Kit.rgb(66, 42, 32)
Soil.lamp = Kit.rgb(255, 208, 120)

-- Rounded heap, `size` = width, height above ground, depth. One part.
function Soil.heap(parent: Instance, cf: CFrame, size: Vector3, color: Color3?, collide: boolean?): Part
	return Kit.egg(parent, cf * C(0, (size.Y - 1) / 2, 0), V(size.X * 0.94, size.Y + 1, size.Z * 0.94), {
		color = color or Soil.mid,
		material = Enum.Material.Ground,
		collide = if collide == nil then true else collide,
	})
end

-- The same standing on the ground, with a skirt of darker soil round its foot. Keeps to y >= -1. Two parts.
function Soil.mound(parent: Instance, cf: CFrame, size: Vector3, color: Color3?, collide: boolean?): Part
	local c = color or Soil.mid
	Kit.egg(
		parent,
		cf,
		V(size.X, 1.9, size.Z),
		{ color = Kit.shade(c, -0.12), material = Enum.Material.Ground, shadow = false }
	)
	return Soil.heap(parent, cf, size, c, collide)
end

-- Low flat patch of trampled soil under a building. One part, two when it is much longer one way; `square` lays one
-- slab instead, under a house with corners of its own. Discs, not a flat dome: a
-- dome this shallow meets owned land at so small an angle that its whole rim flickers from the War Table.
function Soil.pad(parent: Instance, w: number, d: number, color: Color3?, square: boolean?)
	local look = { color = color or Soil.dark, material = Enum.Material.Ground, shadow = false }
	if square then
		Kit.block(parent, C(), V(w - 1.4, 2 * Soil.PAD, d - 1.4), look)
		return
	end
	local across, over = math.min(w, d), math.abs(w - d) / 2
	if over < 1.6 then -- three studs longer: too little to see
		Kit.cylinder(parent, C(), 2 * Soil.PAD, across, look)
		return
	end
	local along = if w > d then Vector3.xAxis else Vector3.zAxis
	Kit.cylinder(parent, C(along * over), 2 * Soil.PAD, across, look)
	Kit.cylinder(parent, C(along * -over), 2 * Soil.PAD - 0.08, across, look)
end

-- Round tunnel mouth. `cf` sits on the ground at the front of the opening, facing -Z; the porch reaches `depth` back
-- into the wall behind it. `height` is the clear opening. Three parts.
function Soil.door(parent: Instance, cf: CFrame, height: number, depth: number, porch: Color3, trim: Color3)
	local function tube(z: number, length: number, diameter: number, color: Color3, mat: Enum.Material)
		Kit.cylinder(
			parent,
			cf * C(0, height / 2 - 0.15, z) * A(math.pi / 2, 0, 0),
			length,
			diameter,
			{ color = color, material = mat }
		)
	end
	tube(depth / 2 + 0.3, depth, height + 0.9, porch, Enum.Material.Ground)
	tube(0.25, 0.5, height + 0.6, trim, Enum.Material.SmoothPlastic)
	tube(0.17, 0.64, height, Soil.hole, Enum.Material.SmoothPlastic)
end

-- Round lit window on a wall; `cf` is on the wall surface facing -Z. Two parts.
function Soil.window(parent: Instance, cf: CFrame, diameter: number, frame: Color3, glow: Color3?)
	local face = cf * A(math.pi / 2, 0, 0)
	Kit.cylinder(parent, face, 0.5, diameter + 0.5, { color = frame, shadow = false })
	Kit.cylinder(parent, face * C(0, -0.06, 0), 0.5, diameter, {
		color = glow or Soil.lamp,
		material = Enum.Material.Neon,
		shadow = false,
	})
end

-- Twig pole with a triangular flag in the colony colour, flying toward the CFrame's +X. Two parts.
function Soil.pennant(parent: Instance, cf: CFrame, height: number, colony: Color3, scale: number?)
	local s = scale or 1
	Kit.cylinder(
		parent,
		cf * C(0, height / 2, 0),
		height,
		0.28 * s,
		{ color = Soil.dark, material = Enum.Material.Wood }
	)
	local cloth = Kit.wedge(
		parent,
		cf * C(1.3 * s, height - 0.85 * s, 0) * A(0, -math.pi / 2, 0),
		V(0.14 * s, 1.5 * s, 2.5 * s),
		{ color = colony, material = Enum.Material.Fabric, shadow = false, name = "Wave" }
	)
	cloth.PivotOffset = cloth.CFrame:Inverse() * cf * C(0, height - 0.85 * s, 0) -- swings round the pole
end

-- Hanging or standing lamp in the colony colour. One part (plus a light when `range` is given).
function Soil.lantern(parent: Instance, cf: CFrame, diameter: number, colony: Color3, range: number?)
	local bulb = Kit.ball(
		parent,
		cf,
		diameter,
		{ color = colony, material = Enum.Material.Neon, shadow = false, name = "Glow" }
	)
	if range then
		Kit.light(bulb, colony, range, 1)
	end
end

return Soil
