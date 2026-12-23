--!strict
-- Shared building pieces: soil mounds, doorways, colony accents.
local Kit = require(script.Parent.Parent.Kit)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local Soil = {}

Soil.light = Kit.rgb(178, 132, 88)
Soil.mid = Kit.rgb(148, 104, 68)
Soil.dark = Kit.rgb(104, 72, 50)
Soil.hole = Kit.rgb(66, 42, 32)
Soil.lamp = Kit.rgb(255, 208, 120)

-- Rounded heap, `size` = width, height above ground, depth. Keeps to y >= -1. Two parts.
function Soil.mound(parent: Instance, cf: CFrame, size: Vector3, color: Color3?, collide: boolean?): Part
	local c = color or Soil.mid
	Kit.egg(
		parent,
		cf,
		V(size.X, 1.9, size.Z),
		{ color = Kit.shade(c, -0.12), material = Enum.Material.Ground, shadow = false }
	)
	return Kit.egg(parent, cf * C(0, (size.Y - 1) / 2, 0), V(size.X * 0.94, size.Y + 1, size.Z * 0.94), {
		color = c,
		material = Enum.Material.Ground,
		collide = if collide == nil then true else collide,
	})
end

-- Low flat patch of trampled soil under a building. One part.
function Soil.pad(parent: Instance, w: number, d: number, color: Color3?)
	Kit.egg(
		parent,
		C(0, 0, 0),
		V(w, 0.9, d),
		{ color = color or Soil.dark, material = Enum.Material.Ground, shadow = false }
	)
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
	tube(0.2, 0.52, height, Soil.hole, Enum.Material.SmoothPlastic)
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
