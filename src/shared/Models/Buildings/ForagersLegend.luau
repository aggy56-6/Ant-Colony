--!strict
-- Landmark foragers: Secret, Divine and Titan.
local Kit = require(script.Parent.Parent.Kit)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)
local Props = require(script.Parent.Parent.BuildingParts.Props)

type Context = { w: number, d: number, colony: Color3, rng: Random }

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local M = Enum.Material
local rgb, shade = Kit.rgb, Kit.shade
local solid, small, neon, glass = Props.solid, Props.small, Props.neon, Props.glass
local PI = math.pi

local B = {}

function B.frostweb_loom(m: Model, c: Context)
	local ice = rgb(120, 206, 246)
	local thread = rgb(170, 226, 255)
	local wood = rgb(164, 194, 228)
	Soil.pad(m, 29, 29, rgb(224, 236, 246))
	Kit.cylinder(m, C(0, 0.8, 2), 1.6, 24, solid(rgb(176, 204, 226), M.Ice))
	-- frosted twig frame
	local z = 3
	for side = -1, 1, 2 do
		Kit.limb(
			m,
			V(side * 11.4, 0, z),
			V(side * 10.2, 15, z),
			2.4,
			{ color = wood, material = M.Wood, collide = true }
		)
		Kit.limb(m, V(side * 10.2, 14.4, z), V(side * 11.6, 29, z), 1.9, { color = wood, material = M.Wood })
		Kit.limb(
			m,
			V(side * 10.4, 18, z),
			V(side * 14, 22.4, z - 1),
			0.9,
			{ color = wood, material = M.Wood }
		)
		Kit.egg(m, C(side * 11.6, 29.2, z), V(3.4, 1.8, 3.4), small(rgb(250, 252, 255), M.Snow))
	end
	Kit.limb(m, V(-13.6, 26.4, z), V(13.6, 26.4, z), 1.9, { color = wood, material = M.Wood })
	Kit.limb(m, V(-12.4, 5, z), V(12.4, 5, z), 1.5, { color = wood, material = M.Wood })
	Kit.block(m, C(0, 27.5, z), V(18, 0.7, 2.3), small(rgb(250, 252, 255), M.Snow))
	-- the web
	local hub = V(0, 16, z - 0.6)
	local function at(i: number, r: number): Vector3
		local a = i / 8 * 2 * PI + PI / 8
		return hub + V(math.cos(a) * r, math.sin(a) * r, 0)
	end
	for i = 0, 7 do
		Kit.limb(m, hub, at(i, 10.6), 0.3, neon(thread))
		for _, r in { 4.2, 8.4 } do
			Kit.limb(m, at(i, r), at(i + 1, r), 0.28, neon(thread))
		end
	end
	local core = Kit.cylinder(m, C(hub) * A(PI / 2, 0, 0), 0.4, 2.4, neon(ice, "Glow"))
	Kit.light(core, ice, 34, 1.6)
	-- the weaver, hanging head-down on her web
	local spider = C(hub + V(2.6, 2.8, -1.5)) * A(0, 0, -0.7)
	Kit.block(m, spider * C(0, 2.1, 0), V(3.8, 4.2, 2.8), { color = rgb(70, 88, 128) })
	Kit.block(m, spider * C(0, 2.3, -1.4), V(1.6, 2, 0.5), neon(ice, "Glow"))
	Kit.block(m, spider * C(0, -1.2, 0), V(2.4, 2.4, 2), { color = rgb(92, 112, 154) })
	for side = -1, 1, 2 do
		Kit.block(m, spider * C(side * 0.6, -1.7, -0.95), V(0.6, 0.6, 0.4), neon(rgb(255, 255, 255)))
		for i = 0, 3 do
			local reach = spider * C(side * 4.4, -3.6 + i * 2.6, 0.6)
			Kit.limb(
				m,
				(spider * C(side * 0.8, -1.6 + i * 0.5, 0)).Position,
				reach.Position,
				0.4,
				small(rgb(58, 72, 108))
			)
		end
	end
	-- spools of finished silk
	for i, p in { V(-7.6, 1.6, -5.4), V(7.6, 1.6, -5.4), V(-10, 0, -1.4) } do
		Kit.cylinder(m, C(p + V(0, 0.4, 0)), 0.8, 4.4, { color = wood, material = M.Wood })
		Kit.cylinder(
			m,
			C(p + V(0, 2.3, 0)),
			3,
			3.4,
			small(if i == 1 then rgb(190, 232, 255) else rgb(232, 246, 255), M.Fabric)
		)
		Kit.cylinder(
			m,
			C(p + V(0, 4.1, 0)),
			0.8,
			4.4,
			{ color = if i < 3 then c.colony else wood, material = M.Wood }
		)
	end
	Soil.heap(m, C(0, 0, -3.6), V(9, 5, 9), rgb(226, 236, 246))
	Soil.door(m, C(0, 0, -11.4), 3.6, 6, rgb(208, 222, 238), c.colony)
	local shard = { color = ice, transparency = 0.06, reflectance = 0.12 }
	for i, p in { V(-12, 0, 6.4), V(-8.4, 0, 9.6), V(12, 0, 6), V(9, 0, 9.8), V(11.6, 0, -4.6) } do
		Props.crystal(m, C(p) * A(-0.12, i * 1.2, (i % 3 - 1) * 0.16), 8 - i % 3 * 1.8, 2, shard)
	end
end

function B.sunstone_forge(m: Model, c: Context)
	local sun = rgb(255, 138, 20)
	local slate = rgb(86, 70, 72)
	local bronze = rgb(204, 132, 62)
	Soil.pad(m, 32, 29, rgb(112, 74, 52))
	-- stepped slate hearth
	Kit.cylinder(m, C(0, 1.5, 0.6), 3, 25, solid(shade(slate, -0.15), M.Slate))
	Kit.cylinder(m, C(0, 4.5, 0.6), 3, 21, solid(slate, M.Slate))
	Kit.cylinder(m, C(0, 6.3, 0.6), 0.8, 22, small(bronze, M.Metal))
	Kit.cylinder(m, C(0, 7, 0.6), 0.6, 15, neon(sun, "Glow"))
	for i = 0, 4 do -- molten seams
		local a = PI + 0.32 + i * 0.625
		if i ~= 2 then
			Kit.block(
				m,
				C(math.cos(a) * 10.3, 4.4, 0.6 + math.sin(a) * 10.3) * A(0, -a + PI / 2, 0),
				V(2.6, 1.7, 0.8),
				neon(rgb(255, 104, 20), "Glow")
			)
		end
	end
	Soil.door(m, C(0, 0, -13.6), 3.8, 5, slate, c.colony)
	-- three bronze claws hold up a giant's marble
	local eye = V(0, 23, 0.6)
	for i = 0, 2 do
		local a = PI / 2 + i * 2 * PI / 3
		local function out(r: number, y: number): Vector3
			return V(math.cos(a) * r, y, 0.6 + math.sin(a) * r)
		end
		local claw = { out(9, 5), out(11.4, 13), out(9.6, 19.6), out(6.2, 21.6) }
		for j = 1, 3 do
			Kit.limb(
				m,
				claw[j],
				claw[j + 1],
				2.6 - j * 0.45,
				{ color = bronze, material = M.Metal, collide = j == 1 }
			)
			Kit.ball(m, C(claw[j + 1]), 2.75 - j * 0.45, small(shade(bronze, 0.15), M.Metal))
		end
	end
	Kit.ball(m, C(eye), 14, glass(rgb(255, 150, 50), 0.4))
	local core = Kit.ball(m, C(eye), 6.4, neon(rgb(255, 170, 40), "Glow"))
	Kit.light(core, sun, 50, 2.5)
	Kit.egg(m, C(eye) * A(0.6, 0.4, 0.5), V(12, 2.4, 6), neon(rgb(255, 92, 20)))
	Kit.egg(m, C(eye) * A(-0.5, 1.4, 0.9), V(11.4, 2, 5), neon(rgb(255, 214, 70)))
	-- sunburst crown behind it
	for i = 0, 10 do
		local a = i / 10 * PI * 1.24 - PI * 0.12
		local long = if i % 2 == 0 then 5.6 else 3.6
		Kit.wedge(
			m,
			C(eye + V(0, 0, 1.4)) * A(0, 0, a - PI / 2) * C(0, 6.7 + long / 2, 0) * A(0, PI / 2, 0),
			V(0.9, long, 2.2),
			small(if i % 2 == 0 then Props.gold else sun, M.Metal)
		)
	end
	-- focused daylight on the crucible
	Kit.cylinder(m, C(0, 13, 0.6), 8, 1.6, {
		color = rgb(255, 214, 90),
		material = M.Neon,
		transparency = 0.35,
		shadow = false,
		name = "Glow",
	})
	Kit.cylinder(m, C(0, 7.9, 0.6), 1.8, 7, { color = rgb(58, 48, 52), material = M.Metal })
	Kit.egg(m, C(0, 8.8, 0.6), V(5.8, 1.4, 5.8), neon(rgb(255, 196, 60), "Glow"))
	-- cut sunstones out front, tongs of paperclip wire
	local gem = { color = sun, transparency = 0.04, reflectance = 0.15 }
	for i, p in { V(-9, 0, -9.4), V(-11.4, 0, -6.6), V(9, 0, -9.6), V(11.6, 0, -6.4), V(-6.6, 0, -11.4) } do
		Props.crystal(m, C(p) * A(0.1, i * 1.7, (i % 3 - 1) * 0.2), 4.6 - i % 2, 2, gem)
	end
	for side = -1, 1, 2 do
		Kit.cylinder(m, C(side * 5, 4.6, -9.6), 4, 1.2, small(bronze, M.Metal))
		Soil.lantern(m, C(side * 5, 7.4, -9.6), 2, c.colony)
	end
end

function B.stormglass_spire(m: Model, c: Context)
	local blue = rgb(70, 132, 250)
	local bolt = rgb(150, 196, 255)
	local yellow = rgb(255, 236, 120)
	Soil.pad(m, 32, 32, rgb(196, 176, 140))
	-- crater of fused sand
	Kit.cylinder(m, C(0, 1, 0), 2, 26, solid(rgb(206, 186, 148), M.Sand))
	Kit.cylinder(m, C(0, 2.6, 0), 1.4, 19, solid(rgb(150, 160, 190), M.Glass))
	-- twisted glass spire
	local floors = 9
	local y = 3
	for i = 0, floors - 1 do
		local t = i / (floors - 1)
		local h = 4.6 - t * 1.4
		local w = 11.4 - 8.6 * t ^ 0.8
		Kit.block(m, C(0, y + h / 2, 0) * A(0, i * 0.34, 0), V(w, h, w), {
			color = rgb(38, 66, 160):Lerp(rgb(150, 206, 255), t),
			material = M.Glass,
			transparency = 0.08,
			reflectance = 0.2,
			collide = i < 3,
		})
		if i % 2 == 1 then
			Kit.block(
				m,
				C(0, y + h, 0) * A(0, i * 0.34 + 0.4, 0),
				V(w * 1.12, 0.5, w * 1.12),
				neon(blue, "Glow")
			)
		end
		y += h
	end
	-- a nail for a lightning rod
	Kit.cylinder(m, C(0, y + 4, 0), 9, 0.9, { color = rgb(196, 202, 214), material = M.Metal })
	Kit.cylinder(m, C(0, y + 8.6, 0), 0.6, 3, { color = rgb(210, 216, 226), material = M.Metal })
	local spark = Kit.ball(m, C(0, y + 9.6, 0), 2.2, neon(yellow, "Glow"))
	Kit.light(spark, bolt, 60, 3)
	-- storm wrapped round the top
	for i = 0, 7 do
		local a = i / 8 * 2 * PI
		local s = 6.6 - i % 3 * 1.2
		Kit.egg(
			m,
			C(math.cos(a) * 7.4, y + 1.2 + i % 2 * 1.2, math.sin(a) * 7.4),
			V(s * 1.5, s * 1.05, s * 1.35),
			{ color = shade(rgb(92, 102, 134), i % 3 * 0.12), name = "Bob" }
		)
	end
	-- bolts caught mid-strike
	for i = 0, 2 do
		local a = -PI / 2 + 0.75 + (i - 1) * 2.1
		local points = {}
		for j = 0, 4 do
			local r = 7.4 + j * 0.9 + (if j % 2 == 0 then 0 else 2.6)
			local twist = a + (if j % 2 == 0 then -0.12 else 0.3)
			table.insert(points, V(math.cos(twist) * r, y - j * (y - 2) / 4, math.sin(twist) * r))
		end
		for j = 1, 4 do
			Kit.limb(
				m,
				points[j],
				points[j + 1] + (points[j + 1] - points[j]) * 0.05,
				1.5 - j * 0.2,
				neon(yellow, "Glow")
			)
		end
	end
	-- glass grown where it struck
	local shard = { color = blue, transparency = 0.05, reflectance = 0.18 }
	for i = 0, 9 do
		local a = i / 10 * 2 * PI + PI / 10
		if math.abs(a - 1.5 * PI) > 0.4 then
			Props.crystal(
				m,
				C(math.cos(a) * 11.4, 0.6, math.sin(a) * 11.4) * A(0, -a - PI / 2, 0) * A(-0.24, 0, 0),
				6 + i % 3 * 2.4,
				2.2,
				shard
			)
		end
	end
	Soil.door(m, C(0, 0, -14.4), 4, 9.6, rgb(96, 112, 160), c.colony)
	for side = -1, 1, 2 do
		Soil.pennant(m, C(side * 4.6, 0, -13.4), 9, c.colony, 1.5)
	end
end

function B.dream_hollow(m: Model, c: Context)
	local lilac = rgb(214, 110, 255)
	local pink = rgb(255, 110, 200)
	local night = rgb(92, 70, 178)
	local root = rgb(104, 78, 112)
	Soil.pad(m, 35, 32, rgb(88, 72, 116))
	-- nest of roots cradling a giant's perfume bottle
	Kit.cylinder(m, C(0, 1.4, 1), 2.8, 25, solid(rgb(116, 90, 134), M.Ground))
	for i = 0, 7 do
		local a = i / 8 * 2 * PI + PI / 8
		local function out(r: number, y: number, turn: number): Vector3
			return V(math.cos(a + turn) * r, y, 1 + math.sin(a + turn) * r * 0.92)
		end
		Kit.limb(m, out(15, 0.4, 0), out(12.4, 5, 0.22), 2, { color = root, material = M.Wood })
		Kit.limb(
			m,
			out(12.6, 4.6, 0.2),
			out(10.6, 10.6, 0.5),
			1.3,
			{ color = shade(root, 0.1), material = M.Wood }
		)
	end
	-- the bottle, with a night sky inside
	Kit.cylinder(m, C(0, 3.6, 1), 1.8, 18.6, solid(rgb(178, 160, 226), M.Glass))
	Kit.egg(m, C(0, 14, 1), V(21.4, 21.4, 21.4), glass(rgb(214, 196, 255), 0.62))
	Kit.egg(m, C(0, 12.4, 1), V(18.4, 16.6, 18.4), { color = night, transparency = 0.12, shadow = false })
	local clouds: { { at: Vector3, size: number, color: Color3 } } = {
		{ at = V(-3.4, 11, -5), size = 7.4, color = pink },
		{ at = V(3.8, 9.4, -5), size = 6.6, color = lilac },
		{ at = V(1, 15, -4.6), size = 6.6, color = rgb(120, 110, 255) },
		{ at = V(-5.6, 14, 2), size = 7, color = lilac },
		{ at = V(6, 14, 2), size = 6.6, color = pink },
	}
	for i, cloud in clouds do
		local puff = Kit.egg(
			m,
			C(cloud.at) * A(0, i, 0.4),
			V(cloud.size * 1.2, cloud.size * 0.66, cloud.size * 0.9),
			neon(cloud.color, "Glow")
		)
		if i == 1 then
			Kit.light(puff, lilac, 50, 2)
		end
	end
	for i, p in
		{ V(-2, 16.6, -7.4), V(4.4, 13, -8), V(-6.35, 9.05, -6.6), V(0.6, 7.6, -8.45), V(6.6, 17.6, -5) }
	do
		Kit.block(
			m,
			C(p) * A(PI / 4, i, PI / 4),
			Vector3.one * (1 - i % 2 * 0.3),
			neon(rgb(255, 240, 170), "Glow")
		)
	end
	Kit.cylinder(m, C(0, 26, 1), 5, 7, glass(rgb(214, 196, 255), 0.4))
	Kit.cylinder(m, C(0, 28.2, 1), 1.5, 8.6, { color = Props.gold, material = M.Metal })
	Kit.cylinder(m, C(0, 24, 1), 1.3, 7.8, small(c.colony, M.Fabric))
	Kit.cylinder(m, C(0, 30.6, 1), 4, 6, { color = rgb(196, 150, 104), material = M.Wood })
	-- a sleeping moon on the cork
	for i = 0, 8 do
		local function rim(k: number): Vector3
			local a = -2.6 + k / 9 * 4.1
			return V(math.cos(a) * 4, 37 + math.sin(a) * 4, 1)
		end
		Kit.limb(
			m,
			rim(i),
			rim(i + 1.15),
			0.7 + 1.9 * math.sin((i + 0.5) / 9 * PI),
			neon(rgb(255, 216, 120), "Glow")
		)
	end
	-- moths at trade
	local wing = rgb(236, 190, 255)
	for i, p in { V(-13, 21, -5), V(12.6, 25, -4), V(11, 13, -10.4), V(-9.4, 30, 3) } do
		local cf = C(p) * A(0.5, i * 1.4, 0)
		Kit.block(m, cf, V(0.9, 0.9, 2.6), small(rgb(92, 70, 120), nil, "Bob"))
		for side = -1, 1, 2 do
			Kit.block(
				m,
				cf * C(side * 1.7, 0.6, -0.2) * A(0, side * 0.3, side * 0.5),
				V(3, 0.22, 2.4),
				{ color = if i % 2 == 0 then wing else pink, shadow = false, name = "Bob" }
			)
		end
	end
	-- bottled samples and the way in
	for i, p in { V(-9, 0, -10.6), V(-12, 0, -7.4), V(9, 0, -10.8) } do
		Kit.cylinder(m, C(p + V(0, 1.9, 0)), 3.8, 3, glass(rgb(230, 216, 255), 0.45))
		Kit.ball(m, C(p + V(0, 1.7, 0)), 2.1, neon(if i % 2 == 0 then pink else lilac))
		Kit.cylinder(m, C(p + V(0, 4.2, 0)), 1, 1.8, small(rgb(196, 150, 104), M.Wood))
	end
	Soil.door(m, C(0, 0, -14.6), 4, 6, root, c.colony)
end

function B.elder_root(m: Model, c: Context)
	local bark = rgb(142, 94, 62)
	local ember = rgb(255, 118, 36)
	local leaves = { rgb(106, 168, 66), rgb(166, 208, 78), rgb(80, 146, 72) }
	Soil.pad(m, 41, 41, rgb(92, 104, 56))
	Kit.cylinder(m, C(0, 1, 0), 2, 27, solid(rgb(96, 70, 50), M.Ground))
	-- trunk
	local widths = { 18, 15.6, 14, 12.8, 11.9 }
	for i, w in widths do
		Kit.cylinder(
			m,
			C((i - 3) * 0.3, i * 5 - 1, 1) * A(0.03 * (i % 2), i, 0.04 * (i - 3)),
			5.6,
			w,
			solid(shade(bark, (i % 2) * 0.07), M.Wood)
		)
	end
	-- roots gripping the yard
	for i = 0, 8 do
		local a = -PI / 2 + PI / 9 + i / 9 * 2 * PI
		local function out(r: number, y: number, turn: number): Vector3
			return V(math.cos(a + turn) * r, y, math.sin(a + turn) * r)
		end
		local long = 18.4 - i % 3 * 1.2
		Kit.limb(
			m,
			out(6, 13, 0),
			out(11.6, 4.4, 0.08),
			4,
			{ color = bark, material = M.Wood, collide = true }
		)
		Kit.limb(
			m,
			out(11, 4.9, 0.07),
			out(long, 0.8, 0.2),
			2.5,
			{ color = shade(bark, 0.08), material = M.Wood }
		)
	end
	-- the split where heartwood shows
	local heart = Kit.egg(m, C(0, 15, -5.4), V(6.6, 18, 5.4), neon(ember, "Glow"))
	Kit.light(heart, ember, 60, 3)
	Kit.egg(m, C(0, 15, -6.6), V(3.6, 13, 4), neon(rgb(255, 200, 70), "Glow"))
	for side = -1, 1, 2 do
		Kit.limb(
			m,
			V(side * 4.4, 4, -8),
			V(side * 4, 16, -7.4),
			2.6,
			{ color = shade(bark, 0.16), material = M.Wood }
		)
		Kit.limb(
			m,
			V(side * 4, 15.6, -7.4),
			V(side * 0.6, 25, -5.8),
			2.2,
			{ color = shade(bark, 0.16), material = M.Wood }
		)
	end
	-- old eyes that have watched every colony come and go
	for side = -1, 1, 2 do
		local eye = C(side * 4.9, 20.6, -4.6) * A(0, -side * 0.35, side * 0.12)
		Kit.egg(m, eye, V(4.6, 5, 3), small(Props.white))
		Kit.egg(m, eye * C(-side * 0.5, -0.3, -1), V(2.6, 3, 1.8), small(rgb(84, 48, 34)))
	end
	-- branches and canopy
	local branches = {
		{ V(0, 23, 1), V(-10, 33, -2), V(-14, 37, -3) },
		{ V(0, 23, 1), V(9.6, 32, 0), V(13.6, 38, -2) },
		{ V(0, 23, 1), V(1, 35, 6), V(2, 41, 7) },
		{ V(0, 23, 1), V(-1, 34, -5), V(-2, 42, -5) },
	}
	for _, b in branches do
		Kit.limb(m, b[1], b[2], 4.6, { color = bark, material = M.Wood })
		Kit.limb(m, b[2], b[3], 2.8, { color = shade(bark, 0.08), material = M.Wood })
	end
	local crowns: { { at: Vector3, size: number } } = {
		{ at = V(-12, 38.6, -3), size = 16 },
		{ at = V(12, 39.4, -2), size = 16.6 },
		{ at = V(1.6, 41.6, 9), size = 19 },
		{ at = V(-2, 45.4, -3), size = 21 },
		{ at = V(6, 37, -9), size = 12 },
		{ at = V(-9, 36.6, 8), size = 13 },
		{ at = V(12.6, 37, 7), size = 12 },
	}
	for i, k in crowns do
		Kit.egg(
			m,
			C(k.at) * A(0, i, 0),
			V(k.size, k.size * 0.6, k.size * 0.92),
			{ color = leaves[i % 3 + 1], material = M.Grass }
		)
	end
	-- sap lanterns on strings
	for i, p in
		{
			V(-14, 28, -6),
			V(13.6, 28.6, -6),
			V(-6, 31.6, -8.2),
			V(7.6, 28, -8.6),
			V(15, 31, 4),
			V(-13, 29, 6),
		}
	do
		Kit.cylinder(m, C(p + V(0, 3.9, 0)), 7, 0.2, small(rgb(224, 200, 140)))
		Kit.egg(m, C(p), V(2, 2.8, 2), neon(if i % 3 == 0 then c.colony else rgb(255, 176, 50), "Glow"))
	end
	-- shelf mushrooms for stairs
	for i = 0, 6 do
		local a = -0.35 + i * 0.42
		Kit.egg(
			m,
			C(math.cos(a) * 8, 6 + i * 2.7, 1 + math.sin(a) * 8),
			V(5, 1.3, 5),
			small(if i % 2 == 0 then rgb(236, 196, 140) else rgb(222, 128, 84))
		)
	end
	-- colony gate between two standing stones
	Soil.door(m, C(0, 0, -15.4), 4.2, 8, shade(bark, -0.1), c.colony)
	for side = -1, 1, 2 do
		Kit.egg(m, C(side * 5.4, 3, -15.6), V(3.4, 8, 3), { color = rgb(150, 150, 146), material = M.Slate })
		Kit.block(m, C(side * 5.4, 4.2, -17.05), V(1.2, 2.6, 0.4), neon(rgb(60, 230, 200), "Glow"))
		-- cut heartwood stacked for the workers
		Kit.cylinder(
			m,
			C(side * 10, 1.2, -13.6) * A(PI / 2, 0.4 * side, 0),
			5,
			2.4,
			{ color = rgb(156, 84, 48), material = M.Wood }
		)
		Kit.cylinder(m, C(side * 10, 1.2, -13.6) * A(PI / 2, 0.4 * side, 0), 5.2, 1.3, neon(ember))
		Soil.pennant(m, C(side * 7.4, 0, -16), 12, c.colony, 1.8)
	end
end

return B
