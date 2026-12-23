--!strict
-- Landmark housing: Mythic, Secret and Divine.
local Kit = require(script.Parent.Parent.Kit)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)
local Props = require(script.Parent.Parent.BuildingParts.Props)

type Context = { w: number, d: number, colony: Color3, rng: Random }

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local M = Enum.Material
local rgb, shade = Kit.rgb, Kit.shade
local solid, small, neon = Props.solid, Props.small, Props.neon
local twig = Props.twig
local PI = math.pi

local B = {}

function B.acorn_manor(m: Model, c: Context)
	local nut = rgb(196, 128, 62)
	local cap = rgb(112, 76, 50)
	Soil.pad(m, 23.2, 23.2, rgb(110, 138, 72))
	Kit.cylinder(m, C(0, 0.9, 1), 1.8, 16, solid(Soil.mid, M.Ground))
	-- the nut
	Kit.egg(m, C(0, 10, 1), V(17, 19.6, 17), solid(nut))
	Kit.egg(m, C(0, 9.6, 1), V(17.4, 17, 10), { color = shade(nut, 0.1), shadow = false })
	-- cap in overlapping courses, stalk chimney
	for i, w in { 18.6, 17.6, 14.6, 9.6 } do
		Kit.egg(m, C(0, 13.6 + i * 1.6, 1), V(w, 4.6, w), {
			color = shade(cap, i % 2 * 0.1),
			material = M.Wood,
			collide = i == 1,
		})
	end
	Kit.ring(C(0, 15.4, 1), 14, 9, function(i, cf)
		Kit.egg(m, cf * A(-0.3, 0, 0), V(4.6, 3.4, 1.4), small(shade(cap, 0.12 + i % 2 * 0.1), M.Wood))
	end)
	Kit.limb(m, V(0, 20.6, 1), V(1.6, 25, 1.4), 2, { color = shade(cap, -0.15), material = M.Wood })
	Kit.egg(
		m,
		C(2.6, 26.6, 1.6),
		V(2.4, 1.8, 2.4),
		{ color = rgb(236, 234, 230), transparency = 0.4, shadow = false, name = "Bob" }
	)
	-- front door, balcony, windows
	Soil.door(m, C(0, 0, -9.6), 3.8, 5, shade(nut, -0.25), c.colony)
	Kit.cylinder(m, C(0, 7.4, -6.4), 0.7, 7.4, { color = Props.twigColor, material = M.Wood })
	Kit.ring(C(0, 8.2, -6.4) * A(0, 0, 0), 9, 3.4, function(i, cf)
		if i < 4 or i > 7 then
			Kit.cylinder(m, cf, 1.6, 0.35, small(Props.cream, M.Wood))
		end
	end)
	Soil.window(m, C(0, 10, -7.6), 2.8, Props.cream)
	for side = -1, 1, 2 do
		local a = side * 0.8
		Soil.window(m, C(math.sin(a) * 8.3, 10.4, 1 - math.cos(a) * 8.3) * A(0, -a, 0), 2.3, Props.cream)
		Soil.window(
			m,
			C(math.sin(a) * 7.2, 5, 1 - math.cos(a) * 7.2) * A(0, -a, 0) * A(-0.3, 0, 0),
			1.9,
			Props.cream
		)
		Kit.cylinder(m, C(side * 5.4, 1.8, -9.4), 3.6, 0.5, small(Props.bark, M.Wood))
		Soil.lantern(m, C(side * 5.4, 4.2, -9.4), 1.6, c.colony, if side == 1 then 12 else nil)
		-- oak leaves for an awning
		Props.leaf(m, C(side * 8.6, 3, 5) * A(0, -side * 1.9, 0) * A(0.8, 0, 0), 7, 3.6, rgb(206, 120, 48))
	end
	Kit.block(m, C(0, 5.9, -10.2) * A(0.1, 0, 0), V(2.6, 2.6, 0.2), small(c.colony, M.Fabric))
end

function B.mushroom_block(m: Model, c: Context)
	local reds = { rgb(222, 74, 56), rgb(236, 132, 60), rgb(204, 60, 76) }
	Soil.pad(m, 35, 35, rgb(100, 130, 70))
	Kit.cylinder(m, C(0, 0.8, 0.6), 1.6, 27, solid(Soil.mid, M.Ground))
	local shrooms: { { x: number, z: number, h: number, cap: number } } = {
		{ x = 0.6, z = 3, h = 26, cap = 19 },
		{ x = -8.6, z = 1, h = 19, cap = 13 },
		{ x = 9.4, z = 0, h = 17, cap = 13.4 },
		{ x = -2.6, z = -7, h = 13, cap = 9.6 },
		{ x = 5.6, z = -8.6, h = 9.4, cap = 8 },
		{ x = -10.8, z = -7.6, h = 8, cap = 7.6 },
		{ x = 10.6, z = 9.6, h = 11, cap = 10 },
	}
	for i, s in shrooms do
		local stem = s.cap * 0.42
		local base = C(s.x, 0, s.z)
		Props.mushroom(m, base, s.h, s.cap, reds[i % 3 + 1], rgb(250, 238, 212), stem)
		local top = base * C(0, s.h * 0.82 + s.cap * 0.07, 0)
		local dots = if i <= 3 then 3 else 2
		Kit.ring(top * C(0, s.cap * 0.15, 0) * A(0, i * 0.7, 0), dots, s.cap * 0.33, function(_, cf)
			Kit.egg(m, cf * A(-0.45, 0, 0), V(s.cap * 0.17, 0.7, s.cap * 0.17), small(rgb(255, 246, 228)))
		end)
		-- a lit window per floor
		local floors = if i == 1 then 3 elseif i <= 3 then 2 else 1
		for f = 1, floors do
			local y = if floors == 1 then s.h * 0.55 else s.h * (0.24 + f * 0.17)
			Kit.cylinder(
				m,
				base * C((f % 2 - 0.5) * 0.7, y, 0.1 - stem / 2) * A(PI / 2, 0, 0),
				0.6,
				math.min(2.4, stem * 0.5),
				neon(Soil.lamp, "Glow")
			)
		end
	end
	Soil.door(m, C(-2.6, 0, -13.4), 4, 5, rgb(236, 220, 190), c.colony)
	Kit.egg(m, C(-2.6, 1.8, -8.4), V(8, 5.6, 7), solid(Soil.mid, M.Ground))
	-- bridge between the tall stems and a line of colony bunting
	twig(m, V(-7, 11, 0), V(0, 12.4, 2), 1.2)
	twig(m, V(1, 10.4, 2), V(8, 9.4, 0), 1.2)
	Kit.ball(m, C(0.6, 27.4, 3), 2, neon(c.colony, "Glow"))
	Soil.lantern(m, C(2.65, 2.6, -12.8), 2, c.colony, 18)
	Soil.lantern(m, C(-8.4, 1.4, -13), 2, c.colony, 18)
end

function B.pinecone_spire(m: Model, c: Context)
	local wood = rgb(166, 106, 62)
	Soil.pad(m, 41, 41, rgb(104, 118, 64))
	Kit.cylinder(m, C(0, 1.2, 0), 2.4, 31, solid(Soil.mid, M.Ground))
	Kit.egg(m, C(0, 17.4, 0), V(20, 36, 20), solid(shade(wood, -0.35), M.Wood))
	-- overlapping scales, each one a flat with a lit front
	local rows = 8
	for row = 0, rows - 1 do
		local t = row / (rows - 1)
		local y = 4.4 + t * 28
		local r = 10.6 * math.sqrt(1 - ((y - 17.4) / 18) ^ 2)
		local n = if row < 4 then 8 else 11 - row
		local size = 0.62 + 0.38 * r / 10.6
		Kit.ring(
			C(0, y, 0) * A(0, (row % 2) * PI / n + (if row == 0 then PI / 8 else 0), 0),
			n,
			r,
			function(i, cf)
				Kit.egg(m, cf * A(-0.62, 0, 0) * C(0, 0, -1), V(8.6 * size, 2 * size, 7.6 * size), {
					color = shade(wood, (i + row) % 3 * 0.12 - 0.1 + t * 0.25),
					material = M.Wood,
					shadow = row % 2 == 0,
				})
			end
		)
	end
	-- windows glow between the scales on the front
	for _, w in
		{
			V(0, 11, 0),
			V(0.5, 14.6, 0),
			V(-0.5, 14.6, 0),
			V(0, 18.6, 0),
			V(0.5, 22.4, 0),
			V(-0.5, 22.4, 0),
			V(0, 26, 0),
		}
	do
		local r = 10.4 * math.sqrt(math.max(0, 1 - ((w.Y - 17.4) / 18.4) ^ 2)) + 1.4
		Kit.egg(
			m,
			C(math.sin(w.X) * r, w.Y, -math.cos(w.X) * r) * A(0, -w.X, 0),
			V(2.4, 2.4, 1.6),
			neon(rgb(255, 190, 80), "Glow")
		)
	end
	local tip = Kit.egg(m, C(0, 36.6, 0), V(3.4, 5, 3.4), neon(c.colony, "Glow"))
	Kit.light(tip, c.colony, 36, 2)
	Soil.door(m, C(0, 0, -17), 4, 8, shade(wood, -0.1), c.colony)
	-- needles and fallen seeds round the foot
	for i = 0, 4 do
		local a = 0.2 + i * 0.68
		local p = V(math.cos(a) * 16, 0, math.sin(a) * 16)
		Kit.limb(m, p, p * 1.12 + V(0, 11 - i % 2 * 3, 0), 0.8, small(rgb(66, 116, 70)))
		Kit.limb(m, p, p * 1.02 + V(-1.6, 9, 1), 0.7, small(rgb(82, 136, 78)))
	end
	for side = -1, 1, 2 do
		Soil.pennant(m, C(side * 5.4, 0, -16.6), 11, c.colony, 1.7)
		Kit.egg(
			m,
			C(side * 11, 1.2, -12.6) * A(0.2, side * 0.9, 0.1),
			V(4.6, 1.4, 9),
			{ color = rgb(226, 184, 124) }
		)
	end
end

function B.twin_termitary(m: Model, c: Context)
	local clay = rgb(214, 118, 72)
	Soil.pad(m, 50, 35, rgb(150, 96, 62))
	local function tower(x: number, h: number, w: number, z: number, lean: number)
		-- fused fins: tall eggs of different heights round one core
		Kit.cylinder(m, C(x, 1.6, z), 3.2, w * 1.25, solid(shade(clay, -0.15), M.Ground))
		Kit.egg(m, C(x, h * 0.48, z) * A(0, 0, lean), V(w * 0.8, h, w * 0.72), solid(clay, M.Ground))
		for i = 0, 6 do
			local a = i / 7 * 2 * PI + 0.45
			local fin = h * (0.36 + (i * 3 % 7) * 0.075)
			Kit.egg(
				m,
				C(x + math.cos(a) * w * 0.32, fin * 0.48, z + math.sin(a) * w * 0.32) * A(0, -a, lean * 0.6),
				V(w * 0.44, fin, w * 0.26),
				{ color = shade(clay, (i % 3 - 1) * 0.17), material = M.Ground, collide = i % 2 == 0 }
			)
		end
		-- vent lights all the way up
		for i = 0, 4 do
			local y = h * (0.3 + i * 0.13)
			local r = w * 0.37 * math.sqrt(math.max(0, 1 - ((y - h * 0.48) / (h * 0.51)) ^ 2))
			local side = (i % 2 - 0.5) * 0.7
			Kit.egg(
				m,
				C(x + math.sin(side) * r - lean * (y - h * 0.48), y, z - math.cos(side) * r - 0.3),
				V(1.7, 3, 1.4),
				neon(rgb(255, 176, 60), "Glow")
			)
		end
		-- collar and beacon in the colony colour
		local top = C(x, h * 0.48, z) * A(0, 0, lean) * C(0, h * 0.5, 0)
		Kit.cylinder(m, top * C(0, -h * 0.09, 0), 1.4, w * 0.52, small(c.colony, M.Fabric))
		local lamp = Kit.ball(m, top * C(0, 1, 0), 2.6, neon(c.colony, "Glow"))
		Kit.light(lamp, c.colony, 30, 1.5)
		Soil.door(m, C(x, 0, z - w * 0.74), 4, 5, shade(clay, 0.05), c.colony)
	end
	tower(-12.6, 40, 20, 1.6, -0.03)
	tower(12.8, 31, 17.6, 0, 0.04)
	-- rope bridges between the two
	for i, y in { 13, 21 } do
		local reach = 7 - i * 0.6
		for s = 0, 4 do
			local t = s / 4
			local sag = 0.9 * math.sin(t * PI)
			Kit.block(
				m,
				C(-reach + t * reach * 2, y - sag - t * (i * 0.8), 0.4) * A(0, 0, (t - 0.5) * 0.4),
				V(reach * 0.55, 0.6, 3 - s % 2 * 0.12),
				small(shade(Props.twigColor, s % 2 * 0.12), M.Wood)
			)
		end
		Kit.block(m, C(0, y - 0.2 - i * 0.4, -1.2), V(reach * 2, 0.3, 0.3), small(Props.cream))
	end
	-- fungus gardens and cousins' chimneys at the foot
	local caps = { rgb(250, 196, 84), rgb(236, 104, 84), rgb(252, 230, 196) }
	for i, p in { V(-1.6, 0, -9), V(2, 0, -7), V(0.6, 0, -12) } do
		Props.mushroom(m, C(p), 7.6 - i * 1.3, 6 - i * 0.8, caps[i])
	end
	-- lights strung from beacon to beacon
	local from, to = V(-12.2, 41.4, 1.6), V(12.2, 32, 0)
	local before = from
	for i = 1, 5 do
		local t = i / 5
		local at = from:Lerp(to, t) - V(0, 5 * math.sin(t * PI), 0)
		Kit.limb(m, before, at, 0.25, small(Props.cream))
		if i < 5 then
			local color = if i % 2 == 1 then rgb(255, 214, 110) else c.colony
			Kit.ball(m, C(at - V(0, 0.9, 0)), 1.9, neon(color, "Glow"))
		end
		before = at
	end
	-- the neighbours, waving from the upper bridge
	Props.face(m, C(0.4, 13.4, -0.4), 3.4, rgb(246, 214, 168))
	for i, p in { V(-1, 0, 8), V(2.6, 0, 10), V(22.4, 0, 6) } do
		local h = 12 - i * 2.4
		Kit.egg(m, C(p + V(0, h * 0.44, 0)), V(4.4, h, 4.4), solid(shade(clay, i * 0.06), M.Ground))
	end
end

function B.royal_hive(m: Model, c: Context)
	local straw = rgb(240, 184, 78)
	local amber = rgb(255, 158, 28)
	Soil.pad(m, 47, 47, rgb(206, 170, 104))
	Kit.cylinder(m, C(0, 1.3, 1), 2.6, 42, solid(rgb(214, 184, 134), M.Sandstone))
	Kit.cylinder(m, C(0, 3.4, 1), 1.6, 36, solid(rgb(234, 208, 160), M.Sandstone))
	-- great woven dome
	local bands = 9
	for i = 0, bands - 1 do
		local t = i / (bands - 1)
		local w = 29 * math.sqrt(math.max(0.06, 1 - (t * 0.97) ^ 2.3))
		Kit.egg(
			m,
			C(0, 6.4 + i * 3.1, 1),
			V(w, 5, w),
			solid(shade(straw, if i % 2 == 0 then 0.14 else -0.08))
		)
	end
	Kit.cylinder(m, C(0, 12.6, 1), 1.4, 29.6, small(c.colony, M.Fabric))
	Kit.cylinder(m, C(0, 24.4, 1), 1.2, 23.6, small(c.colony, M.Fabric))
	-- honeycomb rose window: seven lit cells
	local function cell(cf: CFrame, r: number, lit: string?)
		for i = 0, 2 do
			Kit.block(m, cf * A(0, 0, i * PI / 3), V(r * 1.155, r * 2, 1.2), neon(amber, lit))
		end
	end
	local rose = C(0, 18.4, -13.2) * A(0.1, 0, 0)
	Kit.cylinder(m, rose * C(0, 0, 0.7) * A(PI / 2, 0, 0), 2, 13.4, { color = rgb(150, 92, 40) })
	cell(rose, 1.9, "Glow")
	for i = 0, 5 do
		local a = (i + 0.5) / 6 * 2 * PI
		cell(rose * C(math.cos(a) * 4.2, math.sin(a) * 4.2, 0), 1.9)
	end
	-- crown
	local crown = C(0, 34.6, 1)
	Kit.cylinder(m, crown, 2, 11, { color = Props.gold, material = M.Metal })
	Kit.ring(crown, 8, 5, function(i, cf)
		Kit.block(
			m,
			cf * C(0, 2.6, 0) * A(-0.2, 0, 0),
			V(2.4, 5 + i % 2 * 1.6, 0.8),
			small(Props.gold, M.Metal)
		)
		if i % 2 == 1 then
			Kit.ball(m, cf * C(0, 6.5, -0.8), 1.9, neon(c.colony, "Glow"))
		end
	end)
	local jewel = Kit.ball(m, crown * C(0, 3.9, 0), 6, neon(amber, "Glow"))
	Kit.light(jewel, amber, 60, 3)
	-- four skep towers
	for i = 0, 3 do
		local a = PI / 4 + i * PI / 2
		local at = C(math.cos(a) * 18, 0, 1 + math.sin(a) * 18)
		local front = i >= 2
		local tall = if front then 0 else 5
		Kit.cylinder(m, at * C(0, 5 + tall / 2, 0), 10 + tall, 7, solid(straw))
		Kit.egg(m, at * C(0, 10.6 + tall, 0), V(8.6, 5, 8.6), { color = shade(straw, 0.16) })
		Kit.egg(m, at * C(0, 13 + tall, 0), V(6, 5, 6), { color = shade(straw, -0.06) })
		Kit.cylinder(m, at * C(0, 8.6 + tall, 0), 0.9, 7.6, small(c.colony, M.Fabric))
		Kit.ball(m, at * C(0, 16.4 + tall, 0), 1.8, neon(amber, "Glow"))
		if front then
			Soil.window(m, at * C(0, 5.6, -3.4), 2.2, rgb(150, 92, 40), amber)
		end
	end
	-- grand stair and gate
	for i = 0, 3 do
		Kit.block(
			m,
			C(0, 0.5 + i * 1.1, -21.6 + i * 1.7),
			V(13 - i, 1 + i * 0.2, 3),
			solid(rgb(244, 224, 184), M.Sandstone)
		)
	end
	Soil.door(m, C(0, 4, -16.4), 4.4, 5, rgb(176, 112, 48), c.colony)
	for side = -1, 1, 2 do
		Soil.pennant(m, C(side * 7.6, 0, -20.4), 13, c.colony, 2)
	end
end

return B
