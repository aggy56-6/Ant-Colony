--!strict
-- One landmark between each pair of plots (the Market Log has the sixth gap), built from big crossed blocks.
local Kit = require(script.Parent.Parent.Kit)
local Layers = require(script.Parent.Layers)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material
local INK, WHITE = rgb(40, 36, 46), rgb(255, 253, 246)

local function gnome(m: Model, cf: CFrame)
	local blue, red, skin = rgb(66, 126, 206), rgb(226, 62, 58), rgb(255, 210, 176)
	local boot, stone = rgb(104, 72, 54), rgb(196, 182, 162)
	Props.tier(m, cf, 5, 82, { color = Kit.shade(stone, -0.12), studs = "top", collide = true })
	Props.tier(m, cf * C(0, 5, 0), 4, 70, { color = stone, studs = "top", collide = true })
	for _, x in { -14, 14 } do
		Kit.block(m, cf * C(x, 15, -8), V(20, 12, 34), { color = boot })
		Kit.block(m, cf * C(x, 23, 0), V(18, 8, 17), { color = Kit.shade(boot, 0.12) })
		Kit.block(m, cf * C(x, 11, -8), V(22, 4, 36), { color = Kit.shade(boot, -0.3), shadow = false })
	end
	Kit.block(m, cf * C(0, 31, 0), V(44, 12, 36), { color = rgb(120, 92, 70), collide = true })
	Kit.block(m, cf * C(0, 50, 0), V(56, 30, 48), { color = blue, studs = "all" })
	Kit.block(m, cf * C(0, 69, 0), V(46, 14, 38), { color = Kit.shade(blue, 0.08), studs = "all" })
	Kit.block(m, cf * C(0, 35.6, 0), V(58, 4, 50), { color = Kit.shade(blue, 0.45), shadow = false }) -- fur hem
	Kit.block(m, cf * C(0, 43, 0), V(58, 8, 50), { color = rgb(80, 56, 44) })
	Kit.block(m, cf * C(0, 43, -25.4), V(16, 13, 3), { color = rgb(255, 206, 76), material = M.Metal })
	Kit.block(m, cf * C(0, 43, -27), V(8, 6, 2), { color = rgb(80, 56, 44), shadow = false })
	Kit.block(m, cf * C(0, 92, 0), V(36, 32, 32), { color = skin })
	-- beard in three steps, moustache, nose
	Kit.block(m, cf * C(0, 82, -14), V(40, 18, 14), { color = WHITE })
	Kit.block(m, cf * C(0, 68, -21), V(30, 14, 10), { color = Kit.shade(WHITE, -0.05) })
	Kit.block(m, cf * C(0, 57, -24), V(16, 12, 7), { color = WHITE })
	for _, x in { -1, 1 } do
		Kit.block(
			m,
			cf * C(x * 9, 87, -23) * Angles(0, 0, x * 0.3),
			V(17, 7, 7),
			{ color = Kit.shade(WHITE, -0.04) }
		)
		Kit.block(m, cf * C(x * 9.5, 97, -16.4), V(6, 7, 2), { color = INK, shadow = false })
		Kit.block(m, cf * C(x * 10.5, 98.6, -17.6), V(2.4, 2.6, 1), { color = WHITE, shadow = false })
		Kit.block(m, cf * C(x * 10, 103, -16.8), V(10, 3, 3), { color = WHITE, shadow = false }) -- brow
		Kit.block(m, cf * C(x * 19, 93, 0), V(5, 9, 8), { color = Kit.shade(skin, -0.08) })
		Props.bar(m, cf * V(x * 26, 72, 0), cf * V(x * 35, 48, -12), 15, { color = blue })
		Kit.block(m, cf * C(x * 35, 47, -13), V(18, 6, 18), { color = Kit.shade(blue, 0.45), shadow = false })
		Kit.block(m, cf * C(x * 35.4, 40.3, -16), V(14, 13, 14), { color = skin })
	end
	Kit.block(m, cf * C(0, 91, -21), V(11, 10, 12), { color = rgb(255, 172, 150) })
	-- hat: a brim and five steps, tipping back
	Kit.block(m, cf * C(0, 109, 0), V(46, 7, 42), { color = Kit.shade(red, -0.14), studs = "top" })
	for i = 0, 4 do
		local w = 40 - i * 7.6
		Kit.block(
			m,
			cf * C(i * i * 0.5, 118 + i * 12.4, i * i * 0.7) * Angles(i * 0.05, 0, i * -0.04),
			V(w, 13, w * 0.92),
			{ color = Kit.shade(red, i * 0.05), studs = if i % 2 == 0 then "all" else "top" }
		)
	end
	Kit.block(m, cf * C(9, 121, -18.6) * Angles(0, 0, 0.2), V(12, 11, 2), { color = rgb(255, 206, 76) }) -- patch
	-- toadstool walking stick
	Props.bar(m, cf * V(36, 6, -18), cf * V(36, 72, -17), 5, { color = Props.BARK, material = M.Wood })
	Props.mushroom(m, cf * C(36, 66, -17), 26, rgb(255, 186, 70), true)
end

local function flowerpot(m: Model, cf: CFrame, rng: Random)
	local clay = rgb(222, 124, 82)
	Props.tier(m, cf, 6, 92, { color = Kit.shade(clay, -0.16), studs = "top", collide = true }) -- saucer
	for i = 0, 4 do
		Props.tier(
			m,
			cf * C(0, 6 + i * 16, 0),
			16,
			62 + i * 8,
			{ color = Kit.shade(clay, i % 2 * 0.05), collide = true }
		)
	end
	Props.tier(m, cf * C(0, 86, 0), 16, 112, { color = Kit.shade(clay, 0.12), studs = "all", collide = true })
	Props.tier(m, cf * C(0, 101.4, 0), 1.4, 98, { color = rgb(104, 72, 52), material = M.Ground })
	for side = 0, 3 do -- a painted zigzag on every face
		for i = -1, 1 do
			Kit.block(
				m,
				cf
					* Angles(0, side * math.pi / 2, 0)
					* C(i * 18, 62 + math.abs(i) * 7, -43.6)
					* Angles(0, 0, 0.785),
				V(11, 11, 3),
				{ color = if i == 0 then rgb(255, 214, 110) else rgb(255, 240, 214), shadow = false }
			)
		end
	end
	for i = 1, 8 do
		Kit.block(
			m,
			cf
				* C(Layout.polar(i * 45, 30) + V(0, 114, 0))
				* Angles(0, -math.rad(i * 45), 0)
				* Angles(-0.7, 0, 0),
			V(22, 44, 6),
			{ color = Props.pick(rng, Props.GRASS) }
		)
	end
	for i = 1, 5 do
		local top = Layout.polar(i * 72, if i == 5 then 4 else 26) + V(0, 146 + i % 3 * 12, 0)
		local tint = if i % 2 == 0 then rgb(255, 122, 160) else rgb(255, 92, 110)
		Props.bar(m, cf * V(0, 100, 0), cf * top, 4, { color = Props.STEM })
		local bloom = cf * C(top) * Angles(0.2, i, 0.2)
		for _, size in { V(30, 12, 12), V(12, 12, 30), V(12, 28, 12) } do
			Kit.block(m, bloom, size, { color = if size.Y > 20 then Kit.shade(tint, 0.2) else tint })
		end
		Kit.block(m, bloom, V(17, 17, 17), { color = Kit.shade(tint, 0.35) })
	end
	-- its little brother, tipped over and spilling
	local tipped = cf * C(92, 28, -30) * Angles(0, -0.5, 0) * Angles(math.rad(-82), 0, 0) * C(0, -30, 0)
	Props.tier(m, tipped, 52, 52, { color = clay, collide = true })
	Props.tier(m, tipped * C(0, 50, 0), 14, 64, { color = Kit.shade(clay, 0.12) })
	Props.tier(m, tipped * C(0, 63.4, 0), 1, 52, { color = rgb(92, 62, 48), shadow = false })
	local spill = cf * C(92, 0, -30) * Angles(0, -0.5, 0) * C(0, 0, -46)
	Kit.block(m, spill * C(0, 3, 0), V(46, 7, 30), { color = rgb(120, 84, 58), material = M.Ground })
	Kit.block(
		m,
		spill * C(4, 2, -14) * Angles(0, 0.4, 0),
		V(28, 5, 24),
		{ color = rgb(136, 96, 66), material = M.Ground }
	)
	Props.bloom(m, spill * C(-6, 5, -2), 16, rgb(255, 170, 90))
end

local function trowel(m: Model, cf: CFrame, rng: Random)
	local steel = { color = rgb(196, 210, 224), material = M.Metal, reflectance = 0.1 }
	local soil = rgb(150, 106, 72)
	Kit.cylinder(m, cf * C(0, 8, 0), 16, 74, { transparency = 1, collide = true, shadow = false })
	for i = 0, 3 do
		Props.tier(
			m,
			cf * C(i * 3, i * 6 - 1, i * 2) * Angles(0, i * 0.35, 0),
			7,
			126 - i * 28,
			{ color = Kit.shade(soil, i * 0.07), material = M.Ground }
		)
	end
	local t = cf * C(6, 14, 4) * Angles(0.22, 0.5, 0.12)
	Kit.block(m, t * C(0, 32, 0), V(38, 40, 4), steel)
	Kit.block(m, t * C(0, 12, 0), V(26, 14, 4), steel)
	Kit.block(m, t * C(0, 32, 0), V(8, 44, 6), { color = rgb(164, 180, 198), material = M.Metal })
	Kit.block(m, t * C(0, 64, 0), V(7, 28, 7), steel)
	Kit.block(m, t * C(0, 80, 0), V(20, 10, 20), { color = rgb(255, 214, 90) })
	for i = 0, 3 do -- ribbed grip
		Kit.block(m, t * C(0, 93.5 + i * 17, 0), V(17 + i % 2 * 3, 17, 17 + i % 2 * 3), {
			color = Kit.shade(rgb(240, 96, 72), i % 2 * 0.12),
			studs = "all",
		})
	end
	Kit.block(m, t * C(0, 156.8, 0), V(12, 8, 12), { color = rgb(255, 214, 90) })
	for i = 1, 5 do
		Props.pebble(m, cf * C(Layout.polar(i * 72, 70)), rng, rng:NextNumber(8, 15.4), soil)
	end
	-- a worm, disturbed
	local last = cf * V(-36, 6, -26)
	for i = 1, 4 do
		local p = cf * V(-36 - i * 5, 6 + math.sin(i * 1.3) * 7, -26 - i * 5)
		Props.bar(m, last, p, 6 - i * 0.3, { color = Kit.shade(rgb(244, 156, 146), i % 2 * 0.14) })
		last = p
	end
end

local function wateringCan(m: Model, cf: CFrame)
	local mint, dark = rgb(98, 196, 172), rgb(70, 160, 142)
	for i = 0, 3 do
		Props.tier(m, cf * C(0, 4 + i * 16, 0), 16, 78 - i * 2, {
			color = Kit.shade(mint, i % 2 * 0.08),
			studs = if i % 2 == 1 then "all" else nil,
			collide = true,
		})
	end
	for _, y in { 0, 66 } do
		Props.tier(m, cf * C(0, y, 0), 7, 84, { color = dark, studs = "top" })
	end
	Props.tier(m, cf * C(0, 72.4, 0), 1, 68, { color = rgb(92, 190, 236), reflectance = 0.1 })
	Props.bar(m, cf * V(-34, 20, 0), cf * V(-88, 88, 0), 14, { color = mint })
	Props.bar(m, cf * V(-56, 64, 0), cf * V(-36, 64, 0), 6, { color = dark })
	local rose = CFrame.lookAt(cf * V(-86, 85, 0), cf * V(-98, 100, 0))
	Kit.block(m, rose * C(0, 0, -4), V(26, 26, 10), { color = dark })
	Kit.block(m, rose * C(0, 0, -12), V(38, 38, 8), { color = Kit.shade(dark, 0.12) })
	for x = -1, 1 do
		for y = -1, 1 do
			Kit.block(
				m,
				rose * C(x * 10, y * 10, -16.2),
				V(4, 4, 1),
				{ color = rgb(44, 92, 86), shadow = false }
			)
		end
	end
	local last: Vector3? = nil
	for i = 0, 6 do
		local a = -1.3 + i / 6 * 3.85
		local p = cf * V(28 + math.cos(a) * 36, 50 + math.sin(a) * 36, 0)
		if last then
			Props.bar(m, last, p, 9, { color = dark })
		end
		last = p
	end
	for _, side in { -1, 1 } do -- a painted daisy on each flank
		local face = cf * C(0, 38, side * 39.6)
		Kit.block(m, face, V(34, 12, 2), { color = WHITE, shadow = false })
		Kit.block(m, face, V(12, 34, 2), { color = WHITE, shadow = false })
		Kit.block(m, face, V(12, 12, 4), { color = rgb(255, 206, 76), shadow = false })
	end
end

local function beachBall(m: Model, cf: CFrame)
	Kit.ball(m, cf * C(0, 48, 0), 96, { color = rgb(255, 250, 240), collide = true })
	local spin = cf * C(0, 48, 0) * Angles(0.5, 0, 0.35)
	for i = 0, 2 do
		local tint = ({ rgb(240, 84, 76), rgb(64, 152, 226), rgb(255, 200, 64) })[i + 1]
		-- a slightly larger, very thin ellipsoid reads as a painted band
		Kit.egg(m, spin * Angles(0, i * math.pi / 3, 0), V(99, 99, 34), { color = tint, shadow = false })
	end
	for _, y in { -1, 1 } do
		Kit.block(m, spin * C(0, y * 48, 0), V(24, 5, 24), { color = rgb(255, 250, 240) })
	end
	Kit.block(m, spin * C(0, 52, 0), V(8, 5, 8), { color = rgb(64, 152, 226) })
	-- the towel it rolled off
	local towel = cf * C(-86, 0.4, -20) * Angles(0, 0.35, 0)
	for i = -2, 2 do
		Kit.block(m, towel * C(i * 14, 0, 0), V(14, 1, 100), {
			color = if i % 2 == 0 then rgb(255, 132, 120) else rgb(255, 244, 226),
			material = M.Fabric,
			collide = true,
			shadow = false,
		})
	end
	Kit.block(m, towel * C(0, 3, 43), V(71, 6, 12), { color = rgb(255, 208, 120), material = M.Fabric })
end

local Clutter = {}
local FIRST = 1.5 -- sectors: the first stands half way between plots 1 and 2
local spots: { { distance: number, reach: number, build: (Model, CFrame, Random) -> () } } = {
	{ distance = 690, reach = 46, build = gnome },
	{ distance = 700, reach = 66, build = flowerpot },
	{ distance = 700, reach = 66, build = wateringCan },
	{ distance = 700, reach = 72, build = trowel },
	{ distance = 700, reach = 56, build = beachBall },
}

local function foot(i: number): Vector3
	return Layout.polar((FIRST + i - 2) * 60, spots[i].distance)
end

-- Would something this wide grow through a landmark?
function Clutter.near(p: Vector3, radius: number): boolean
	for i, spot in spots do
		if (p - foot(i)).Magnitude < spot.reach + radius then
			return true
		end
	end
	return false
end

function Clutter.build(m: Model, rng: Random)
	for i, spot in spots do
		spot.build(m, CFrame.lookAt(foot(i), Vector3.zero) * C(0, Layers.LAWN, 0), rng)
	end
end

return Clutter
