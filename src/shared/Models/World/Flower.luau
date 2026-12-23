--!strict
-- Flower Lab: one giant bloom shading a tiled floor, ringed with seed-pod glassware.
-- Lanes come in at 0, 83.7, 142.5, 180 and their mirrors.
local Kit = require(script.Parent.Parent.Kit)
local Layers = require(script.Parent.Layers)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material
local floor = Layers.floor

local function rim(degrees: number, radius: number): CFrame
	return C(Layout.polar(degrees, radius)) * Angles(0, -math.rad(degrees), 0)
end

-- `face` opens along +Y.
type Variant = { petal: Color3, light: Color3, height: number, bloom: (Model, CFrame, number) -> () }

local function petals(
	m: Model,
	face: CFrame,
	count: number,
	radius: number,
	size: Vector3,
	tilt: number,
	a: Color3,
	b: Color3
)
	Kit.ring(face, count, radius, function(i, spot)
		-- a broad block and a narrow lighter one: a petal with a rib and a stepped tip
		local color = if i % 2 == 0 then a else b
		local petal = spot * Angles(tilt, 0, 0)
		local upright = size.Y > size.Z
		Kit.block(
			m,
			petal,
			size * (if upright then V(0.86, 0.78, 0.52) else V(0.86, 0.52, 0.78)),
			{ color = color }
		)
		Kit.block(m, petal, size * (if upright then V(0.5, 0.98, 0.78) else V(0.5, 0.78, 0.98)), {
			color = Kit.shade(color, 0.12),
		})
	end)
end

local POPPY, TULIP, ASTER = rgb(236, 58, 44), rgb(255, 112, 150), rgb(190, 120, 236)
local VIOLET, MARIGOLD, BELL = rgb(112, 84, 214), rgb(255, 158, 34), rgb(92, 134, 244)

local variants: { Variant } = {
	{
		petal = POPPY,
		light = rgb(255, 104, 80),
		height = 58,
		bloom = function(m, face, s)
			petals(m, face * C(0, 1, 0), 4, 11 * s, V(24, 4, 23) * s, 0.42, POPPY, rgb(250, 86, 62))
			petals(
				m,
				face * Angles(0, 0.78, 0) * C(0, 3, 0),
				4,
				8 * s,
				V(19, 4, 18) * s,
				0.7,
				rgb(250, 86, 62),
				POPPY
			)
			Kit.block(m, face * C(0, 5 * s, 0), V(11, 9, 11) * s, { color = rgb(60, 44, 58) })
			Kit.ring(face * C(0, 8.4 * s, 0), 6, 6 * s, function(_, spot)
				Kit.ball(m, spot, 2.2 * s, { color = rgb(255, 212, 90), shadow = false })
			end)
		end,
	},
	{
		petal = TULIP,
		light = rgb(255, 168, 190),
		height = 54,
		bloom = function(m, face, s)
			petals(m, face * C(0, 13 * s, 0), 3, 6.4 * s, V(17, 31, 9) * s, -0.12, TULIP, TULIP)
			petals(
				m,
				face * Angles(0, 1.05, 0) * C(0, 12 * s, 0),
				3,
				7.4 * s,
				V(16, 28, 7) * s,
				-0.2,
				rgb(255, 148, 176),
				rgb(255, 148, 176)
			)
			Kit.block(m, face, V(13.4, 8, 13.4) * s, { color = Props.STEM })
		end,
	},
	{
		petal = ASTER,
		light = rgb(222, 176, 255),
		height = 60,
		bloom = function(m, face, s)
			petals(m, face, 13, 14.5 * s, V(5.6, 2, 21) * s, 0.12, ASTER, rgb(214, 156, 250))
			Kit.block(m, face * C(0, 1.4, 0), V(12.5, 7, 12.5) * s, { color = rgb(255, 206, 60) })
			Kit.block(m, face * C(0, 3.6 * s, 0), V(8, 6, 8) * s, { color = rgb(240, 158, 40) })
		end,
	},
	{
		petal = VIOLET,
		light = rgb(166, 140, 250),
		height = 52,
		bloom = function(m, face, s)
			petals(m, face, 5, 11.5 * s, V(18, 3.4, 22) * s, 0.18, VIOLET, rgb(134, 104, 232))
			petals(
				m,
				face * C(0, 1.4, 0),
				5,
				6 * s,
				V(5, 2.4, 9) * s,
				0.14,
				rgb(238, 226, 255),
				rgb(255, 240, 200)
			)
			Kit.block(m, face * C(0, 2.2 * s, 0), V(7, 5, 7) * s, { color = rgb(255, 190, 44) })
		end,
	},
	{
		petal = MARIGOLD,
		light = rgb(255, 200, 90),
		height = 56,
		bloom = function(m, face, s)
			petals(m, face, 8, 10.5 * s, V(12, 4, 20) * s, 0.2, MARIGOLD, rgb(255, 136, 24))
			petals(m, face * C(0, 3.4 * s, 0), 5, 9 * s, V(11, 4, 12) * s, 0.5, rgb(255, 184, 52), MARIGOLD)
			petals(
				m,
				face * C(0, 7 * s, 0),
				3,
				4 * s,
				V(10, 4, 10) * s,
				0.8,
				rgb(255, 206, 76),
				rgb(255, 184, 52)
			)
			Kit.block(m, face * C(0, 4.6 * s, 0), V(8, 13, 8) * s, { color = rgb(255, 136, 24) })
		end,
	},
	{
		petal = BELL,
		light = rgb(150, 182, 255),
		height = 60,
		bloom = function(m, face, s) -- bells hang in world space from an arching tip
			local last = face.Position
			local out = C(face.Position) * Angles(0, math.atan2(-face.UpVector.X, -face.UpVector.Z), 0)
			for i = 1, 4 do
				local tip = out * V(0, 5 - i * i * 0.9, -i * 8.6 * s)
				Kit.limb(m, last, tip, 2.4 * s, { color = Props.STEM })
				last = tip
				local size = (1.15 - i * 0.09) * s
				local bell = C(tip) * C(if i % 2 == 0 then 3 else -3, 0.6 * s - 9 * size, 0)
				Kit.block(m, bell * C(0, 2 * size, 0), V(11, 14, 11) * size, { color = BELL })
				Kit.cylinder(
					m,
					bell * C(0, -3.4 * size, 0),
					5 * size,
					12.6 * size,
					{ color = rgb(120, 158, 252) }
				)
				Kit.ball(m, bell * C(0, -6.6 * size, 0), 3.4 * size, { color = rgb(255, 226, 130) })
			end
		end,
	},
}

local function flower(m: Model, base: CFrame, v: Variant, scale: number, lean: number)
	-- `base` looks at the middle of the lab; the stem bows that way
	local h = v.height * scale
	local last = base.Position
	for i = 1, 4 do
		local t = i / 4
		local p = base * V(math.sin(t * 2.4) * 2 * scale, h * t, -lean * t * t)
		Kit.limb(m, last, p, 4.6 * scale * (1.15 - t * 0.35), { color = Props.STEM, collide = i == 1 })
		last = p
	end
	v.bloom(m, base.Rotation * Angles(-0.62, 0, 0) + last, scale)
	for i, turn in { -0.9, 0.9 } do
		Kit.block(
			m,
			base * Angles(0, turn, 0) * Angles(0.5, 0, 0) * C(0, 12 * scale, 6 * scale),
			V(9, 27, 2) * scale,
			{ color = Props.GRASS[i] }
		)
	end
end

-- A block bumblebee on its rounds. Five parts.
local function bee(m: Model, cf: CFrame)
	local ink = rgb(56, 46, 50)
	Kit.block(m, cf, V(4, 3.8, 5), { color = rgb(255, 200, 52), material = M.Fabric })
	Kit.block(m, cf * C(0, 0, 0.6), V(4.3, 4.1, 1.4), { color = ink, shadow = false })
	Kit.block(m, cf * C(0, 0, -3), V(3.2, 2.8, 1.8), { color = ink })
	for _, x in { -1, 1 } do
		Kit.block(
			m,
			cf * C(x * 3, 2.6, 0) * Angles(0, x * -0.3, x * 0.35),
			V(5, 0.2, 2.6),
			{ color = rgb(236, 244, 250), transparency = 0.25, shadow = false }
		)
	end
end

local function still(m: Model, cf: CFrame, liquid: Color3, tall: number)
	-- seed pod on a stalk with a bubbling extract inside
	Kit.cylinder(
		m,
		cf * C(0, 1.4, 0),
		2.8,
		9,
		{ color = rgb(150, 106, 68), material = M.Wood, collide = true }
	)
	Kit.stack(m, cf * C(0, 2.8, 0), 4, 5, 5, 1, { color = rgb(196, 146, 92), material = M.Wood })
	Kit.egg(m, cf * C(0, 5 + tall * 0.34, 0), V(6.8, tall * 0.62, 6.8), {
		color = liquid,
		material = M.Neon,
		shadow = false,
	})
	Kit.egg(m, cf * C(0, 5 + tall / 2, 0), V(9, tall, 9), {
		color = rgb(224, 246, 255),
		material = M.Glass,
		transparency = 0.6,
		shadow = false,
	})
	Kit.cylinder(m, cf * C(0, 5 + tall, 0), 2, 4, { color = rgb(196, 146, 92), material = M.Wood })
end

return function(m: Model, index: number, rng: Random)
	local v = variants[index]
	Props.disc(m, C(), floor(1), 80, Kit.shade(v.petal, 0.35))
	Props.disc(m, C(), floor(2), 72, rgb(246, 236, 218), M.Marble)
	Props.disc(m, C(), floor(3), 30, Kit.shade(v.petal, 0.5), M.Marble)
	Kit.ring(C(0, floor(3) - 0.5, 0), 8, 25, function(_, spot) -- petal inlay
		Kit.block(m, spot * Angles(0, math.pi / 4, 0), V(5, 1, 5), { color = v.light, shadow = false })
	end)

	flower(m, rim(41, 45) * C(0, Layers.LAWN, 0) * Angles(0, math.pi, 0), v, 1, 14)
	flower(m, rim(312, 47) * C(0, Layers.LAWN, 0) * Angles(0, math.pi, 0), v, 0.56, 6)
	local glass = rim(326, 40)
	still(m, glass, v.light, 12)
	still(m, rim(300, 38), rgb(150, 236, 130), 9)
	Kit.limb(m, glass * V(0, 17.5, 0), rim(312, 41) * V(0, 21, 0), 1, { color = rgb(196, 146, 92) })
	Kit.limb(m, rim(312, 41) * V(0, 21, 0), rim(300, 38) * V(0, 14.5, 0), 1, { color = rgb(196, 146, 92) })

	still(m, rim(252, 40), rgb(255, 224, 110), 11)
	do -- sample rack
		local rack = rim(113, 40)
		Kit.block(
			m,
			rack * C(0, 1.6, 0),
			V(9, 3.2, 4),
			{ color = rgb(176, 124, 78), material = M.Wood, collide = true }
		)
		for i = -1, 1 do
			Kit.cylinder(m, rack * C(i * 2.8, 5, 0), 4.4, 1.8, {
				color = if i == 0 then v.petal else rgb(150, 236, 130),
				material = M.Glass,
				transparency = 0.15,
			})
		end
	end
	for _, d in { 22, 62 } do
		Props.grass(m, rim(d, 46), rng, 15, if index == 5 then 2 else 3)
	end
	bee(m, rim(18, 30) * C(0, 24, 0) * Angles(0, -1.9, 0.1))
	for i = 0, 2 do -- fallen petals
		local spot = rim(56 + i * 9, 34 - i * 3) * C(0, 0.4, 0) * Angles(0.05, i * 2, 0)
		Kit.block(m, spot, V(4.4, 0.6, 7), { color = v.petal, shadow = false })
	end
end
