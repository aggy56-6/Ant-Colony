--!strict
-- Shared building pieces: plants, crystals, droplets and look shorthands.
local Kit = require(script.Parent.Parent.Kit)

local V, C = Vector3.new, CFrame.new
local Props = {}

Props.bark = Kit.rgb(124, 84, 54)
Props.twigColor = Kit.rgb(142, 100, 64)
Props.green = Kit.rgb(104, 168, 70)
Props.cream = Kit.rgb(246, 236, 210)
Props.stone = Kit.rgb(152, 152, 158)
Props.white = Kit.rgb(252, 249, 240)
Props.ink = Kit.rgb(34, 27, 32)
Props.ant = Kit.rgb(206, 132, 76)
Props.gold = Kit.rgb(255, 196, 56)

-- Main mass: solid to walk into, casts a shadow.
function Props.solid(color: Color3, material: Enum.Material?): Kit.Look
	return { color = color, material = material, collide = true }
end
-- Detail: no collision, no shadow.
function Props.small(color: Color3, material: Enum.Material?, name: string?): Kit.Look
	return { color = color, material = material, shadow = false, name = name }
end
function Props.neon(color: Color3, name: string?): Kit.Look
	return { color = color, material = Enum.Material.Neon, shadow = false, name = name }
end
function Props.glass(color: Color3, transparency: number, name: string?): Kit.Look
	return {
		color = color,
		material = Enum.Material.Glass,
		transparency = transparency,
		reflectance = 0.1,
		shadow = false,
		name = name,
	}
end

function Props.twig(parent: Instance, a: Vector3, b: Vector3, diameter: number, color: Color3?)
	Kit.limb(parent, a, b, diameter, { color = color or Props.twigColor, material = Enum.Material.Wood })
end

-- Blade lies flat, length along Z, stalk end at +Z. Two parts.
function Props.leaf(parent: Instance, cf: CFrame, length: number, width: number, color: Color3?)
	local c = color or Props.green
	Kit.egg(parent, cf, V(width, 0.35, length), { color = c })
	Kit.block(
		parent,
		cf * C(0, 0.13, length * 0.05),
		V(0.22, 0.22, length * 0.98),
		Props.small(Kit.shade(c, 0.35))
	)
end

-- Base at the CFrame origin, growing along Y. Three parts.
function Props.mushroom(
	parent: Instance,
	cf: CFrame,
	height: number,
	cap: number,
	capColor: Color3,
	stemColor: Color3?,
	stem: number?
)
	local s = stemColor or Props.cream
	Kit.cylinder(parent, cf * C(0, height * 0.42, 0), height * 0.84, stem or cap * 0.32, Props.solid(s))
	Kit.cylinder(parent, cf * C(0, height * 0.8, 0), cap * 0.07, cap * 0.84, Props.small(Kit.shade(s, -0.18)))
	Kit.egg(
		parent,
		cf * C(0, height * 0.82, 0) * C(0, cap * 0.07, 0),
		V(cap, cap * 0.44, cap),
		{ color = capColor }
	)
end

-- Six-ish sided shard with a slanted tip; base at the CFrame origin, growing along Y. Two parts.
function Props.crystal(parent: Instance, cf: CFrame, height: number, width: number, look: Kit.Look)
	local tip = width * 1.1
	local shaft = height - tip
	local tipLook = table.clone(look)
	tipLook.color = Kit.shade(look.color or Color3.new(1, 1, 1), 0.3)
	Kit.block(parent, cf * C(0, shaft / 2, 0), V(width, shaft, width), look)
	Kit.wedge(parent, cf * C(0, shaft + tip / 2, 0), V(width, tip, width), tipLook)
end

-- Block ant face looking along -Z, like the walking ones, for residents at windows and in nests. Five parts.
function Props.face(parent: Instance, cf: CFrame, size: number, color: Color3)
	local w, h, d = size * 0.92, size * 0.78, size * 0.8
	Kit.block(parent, cf, V(w, h, d), { color = color, shadow = false })
	local eye = size * 0.27
	for side = -1, 1, 2 do
		local at = cf * C(side * (w / 2 - eye * 0.42), size * 0.06, -d / 2 + eye * 0.4)
		Kit.block(parent, at, V(eye, eye * 1.12, eye), Props.small(Props.ink))
		Kit.block(
			parent,
			at * C(side * eye * 0.1, eye * 0.24, -eye * 0.36),
			V(eye * 0.46, eye * 0.46, eye * 0.36),
			Props.small(Props.white)
		)
	end
end

function Props.drop(parent: Instance, cf: CFrame, diameter: number, color: Color3, name: string?)
	Kit.egg(parent, cf, V(diameter, diameter * 1.4, diameter), Props.glass(color, 0.15, name))
end

return Props
