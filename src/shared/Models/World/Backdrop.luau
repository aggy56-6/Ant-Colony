--!strict
-- Everything big that frames the yard: fence, house, trees, clouds, garden clutter, plus invisible outer walls.
local Kit = require(script.Parent.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local Backdrop = {}
local EDGE = Layout.YARD + 20

local function wedgePair(m: Model, cf: CFrame, width: number, height: number, depth: number, look: Kit.Look)
	-- gable: two wedges back to back, ridge along local Z
	for _, side in { -1, 1 } do
		Kit.wedge(
			m,
			cf * C(side * width / 4, height / 2, 0) * Angles(0, side * -math.pi / 2, 0),
			V(depth, height, width / 2),
			look
		)
	end
end

function Backdrop.fence(m: Model, rng: Random)
	local pickets, height = 24, 190
	local pitch = EDGE * 2 / pickets
	-- three sides; the house closes the fourth (+Z)
	for side = 0, 2 do
		local wall = Angles(0, (side - 1) * math.pi / 2, 0)
		for i = 1, pickets do
			local h = height + rng:NextNumber(-5, 5)
			local color = Kit.shade(rgb(250, 238, 216), rng:NextNumber(-0.09, 0))
			local spot = wall * C(-EDGE + (i - 0.5) * pitch, 0, -EDGE)
			Kit.block(m, spot * C(0, h / 2, 0), V(pitch - 9, h, 9), { color = color, material = M.Wood })
			wedgePair(m, spot * C(0, h, 0), pitch - 9, 30, 9, { color = color, material = M.Wood })
		end
		for _, y in { 52, 148 } do
			Kit.block(
				m,
				wall * C(0, y, -EDGE - 9),
				V(EDGE * 2, 20, 9),
				{ color = rgb(226, 210, 184), material = M.Wood, shadow = false }
			)
		end
	end
	for side = 0, 3 do
		Kit.block(
			m,
			Angles(0, side * math.pi / 2, 0) * C(0, 150, -EDGE + 8),
			V(EDGE * 2, 400, 6),
			{ transparency = 1, collide = true, shadow = false, name = "Wall" }
		)
	end
end

function Backdrop.house(m: Model)
	local z = EDGE + 30
	local cream, trim, roof = rgb(255, 232, 186), rgb(255, 252, 244), rgb(214, 104, 80)
	Kit.block(m, C(0, 24, z + 30), V(1720, 48, 80), { color = rgb(206, 128, 100), material = M.Brick })
	for i = 0, 7 do -- clapboard
		Kit.block(
			m,
			C(0, 78 + i * 60, z + 40 + i % 2 * 3) * Angles(0.05, 0, 0),
			V(1680, 61, 60),
			{ color = Kit.shade(cream, if i % 2 == 0 then 0 else 0.25), material = M.Wood, shadow = false }
		)
	end
	for _, x in { -840, 840 } do
		Kit.block(m, C(x, 270, z + 34), V(36, 540, 80), { color = trim })
	end
	for _, x in { -560, 0, 560 } do
		local w, h, y = 250, 210, 330
		Kit.block(m, C(x, y, z + 6), V(w + 40, h + 40, 20), { color = trim })
		Kit.block(m, C(x, y, z + 1), V(w, h, 20), {
			color = rgb(150, 208, 236),
			material = M.SmoothPlastic,
			reflectance = 0.15,
		})
		Kit.block(m, C(x, y, z - 2), V(12, h, 20), { color = trim })
		Kit.block(m, C(x, y, z - 2), V(w, 12, 20), { color = trim })
		for _, s in { -1, 1 } do
			Kit.block(m, C(x + s * (w / 2 + 52), y, z + 2), V(62, h + 30, 18), { color = rgb(92, 156, 150) })
		end
		-- window box
		Kit.block(m, C(x, y - h / 2 - 36, z - 26), V(w + 10, 34, 54), { color = roof, material = M.Wood })
		for j = -3, 3 do
			local tint = ({ rgb(255, 112, 130), rgb(255, 206, 76), rgb(178, 124, 240) })[(j + 3) % 3 + 1]
			Kit.egg(m, C(x + j * 36, y - h / 2 - 8, z - 30), V(46, 40, 46), { color = tint })
		end
	end
	-- roof overhang and chimney
	Kit.block(m, C(0, 556, z + 4), V(1800, 20, 130), { color = trim })
	Kit.wedge(m, C(0, 700, z + 190), V(1820, 280, 420), { color = roof, material = M.Slate, shadow = false })
	Kit.block(m, C(430, 800, z + 190), V(110, 260, 110), { color = rgb(196, 116, 92), material = M.Brick })
	Kit.block(m, C(430, 936, z + 190), V(134, 24, 134), { color = trim })
	-- doorstep
	for i = 0, 1 do
		Kit.block(
			m,
			C(-290, 14 + i * 26, z - 34 + i * 24),
			V(250 - i * 40, 28, 90),
			{ color = rgb(206, 198, 186), material = M.Slate, collide = true }
		)
	end
	Kit.block(m, C(-290, 230, z + 4), V(190, 380, 22), { color = trim })
	Kit.block(m, C(-290, 226, z), V(160, 356, 22), { color = rgb(86, 158, 196) })
	Kit.block(m, C(-290, 320, z - 3), V(100, 110, 22), { color = rgb(190, 228, 244), reflectance = 0.1 })
	Kit.ball(m, C(-232, 214, z - 14), 18, { color = rgb(255, 208, 84), material = M.Metal })
end

function Backdrop.sky(m: Model, rng: Random)
	local greens = { rgb(108, 172, 78), rgb(92, 156, 74), rgb(134, 190, 84), rgb(120, 180, 92) }
	-- tree crowns behind the fence
	for side = 0, 2 do
		local wall = Angles(0, (side - 1) * math.pi / 2, 0)
		for i = 1, 6 do
			local x = -EDGE + (i - 0.5) * EDGE / 3 + rng:NextNumber(-60, 60)
			local size = rng:NextNumber(260, 420)
			local spot = wall * C(x, 0, -EDGE - rng:NextNumber(220, 340))
			local color = Props.pick(rng, greens)
			Kit.cylinder(
				m,
				spot * C(0, 130, 0),
				260,
				54,
				{ color = rgb(140, 100, 72), material = M.Wood, shadow = false }
			)
			Kit.egg(
				m,
				spot * C(0, 230 + size * 0.2, 0),
				V(size, size * 0.8, size),
				{ color = color, shadow = false }
			)
			Kit.egg(
				m,
				spot * C(size * 0.3, 200 + size * 0.05, 40),
				V(size * 0.7, size * 0.6, size * 0.7),
				{ color = Kit.shade(color, -0.07), shadow = false }
			)
		end
	end
	for i = 1, 11 do
		local a = i / 11 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local far = rng:NextNumber(1100, 1500)
		local spot = C(math.cos(a) * far, rng:NextNumber(640, 900), math.sin(a) * far)
			* Angles(0, -a + math.pi / 2, 0)
		local size = rng:NextNumber(150, 240)
		for j = -1, 1 do
			Kit.egg(
				m,
				spot * C(j * size * 0.75, if j == 0 then size * 0.12 else 0, 0),
				V(size * 1.3, size * (if j == 0 then 0.75 else 0.5), size * 0.8),
				{ color = rgb(240, 247, 252), material = M.Neon, shadow = false, name = "Cloud" }
			)
		end
	end
end

local function gnome(m: Model, cf: CFrame)
	local blue, red, skin = rgb(66, 126, 206), rgb(226, 62, 58), rgb(255, 210, 176)
	Kit.cylinder(
		m,
		cf * C(0, 4, 0),
		8,
		74,
		{ color = rgb(176, 172, 164), material = M.Slate, collide = true }
	)
	for _, x in { -14, 14 } do
		Kit.egg(m, cf * C(x, 14, -8), V(24, 18, 36), { color = rgb(96, 66, 50) })
	end
	Kit.cylinder(m, cf * C(0, 24, 0), 24, 46, { color = rgb(120, 92, 70), collide = true })
	Kit.egg(m, cf * C(0, 52, 0), V(62, 66, 56), { color = blue })
	Kit.cylinder(m, cf * C(0, 42, 0), 8, 59, { color = rgb(80, 56, 44) })
	Kit.block(m, cf * C(0, 42, -29.4), V(14, 12, 4), { color = rgb(255, 206, 76), material = M.Metal })
	Kit.ball(m, cf * C(0, 92, 0), 42, { color = skin })
	Kit.egg(m, cf * C(0, 76, -12), V(42, 52, 24), { color = rgb(255, 255, 255) })
	for _, x in { -1, 1 } do
		Kit.egg(
			m,
			cf * C(x * 9, 86, -20) * Angles(0, 0, x * 0.4),
			V(20, 9, 9),
			{ color = rgb(255, 255, 255) }
		)
		Kit.ball(m, cf * C(x * 8, 97, -18.4), 5.4, { color = rgb(40, 40, 50) })
		Kit.limb(m, cf * V(x * 28, 70, 0), cf * V(x * 35, 46, -14), 17, { color = blue })
		Kit.ball(m, cf * C(x * 35, 42, -16), 17, { color = skin })
	end
	Kit.ball(m, cf * C(0, 90, -21), 13, { color = rgb(255, 172, 150) })
	Kit.egg(m, cf * C(0, 112, 0), V(50, 60, 50), { color = red })
	Kit.egg(m, cf * C(0, 118, 2) * Angles(0.05, 0, 0), V(38, 104, 38), { color = red })
	Kit.cylinder(m, cf * C(0, 105, 0), 6, 54, { color = Kit.shade(red, -0.12) })
	-- toadstool walking stick
	Kit.limb(m, cf * V(36, 6, -18), cf * V(36, 78, -16), 5, { color = Props.BARK, material = M.Wood })
	Kit.egg(m, cf * C(36, 80, -16), V(24, 14, 24), { color = rgb(255, 196, 70) })
end

local function flowerpot(m: Model, cf: CFrame, rng: Random)
	local clay = rgb(222, 124, 82)
	for i = 0, 4 do
		Kit.cylinder(m, cf * C(0, 9 + i * 17, 0), 18, 66 + i * 8, { color = clay, collide = true })
	end
	Kit.cylinder(m, cf * C(0, 92, 0), 18, 112, { color = Kit.shade(clay, 0.08), collide = true })
	Kit.cylinder(m, cf * C(0, 101.4, 0), 1, 98, { color = rgb(92, 64, 46), material = M.Ground })
	for i = 1, 7 do
		local p = Layout.polar(i * 51.4, 27)
		Kit.egg(
			m,
			cf * C(p + V(0, 116, 0)) * Angles(0, -math.rad(i * 51.4), 0) * Angles(-0.7, 0, 0),
			V(30, 46, 8),
			{ color = Props.pick(rng, Props.GRASS) }
		)
	end
	for i = 1, 5 do
		local top = Layout.polar(i * 72, if i == 5 then 4 else 24) + V(0, 146 + i % 3 * 12, 0)
		Kit.limb(m, cf * V(0, 100, 0), cf * top, 4, { color = Props.STEM })
		Kit.ball(m, cf * C(top), 30, { color = if i % 2 == 0 then rgb(255, 122, 160) else rgb(255, 92, 110) })
		Kit.ball(m, cf * C(top + V(5, 8, -6)), 18, { color = rgb(255, 160, 184) })
	end
	Kit.cylinder(
		m,
		cf * C(92, 24, -30) * Angles(math.rad(80), 0.5, 0),
		60,
		58,
		{ color = clay, collide = true }
	)
	Kit.cylinder(
		m,
		cf * C(98, 24, -62) * Angles(math.rad(80), 0.5, 0),
		14,
		68,
		{ color = Kit.shade(clay, 0.08) }
	)
end

local function trowel(m: Model, cf: CFrame, rng: Random)
	local steel = { color = rgb(196, 206, 214), material = M.Metal, reflectance = 0.1 }
	Kit.cylinder(m, cf * C(0, 8, 0), 16, 74, { transparency = 1, collide = true, shadow = false })
	Kit.egg(m, cf, V(130, 34, 118), { color = rgb(146, 104, 70), material = M.Ground })
	Kit.egg(m, cf * C(12, 6, 8), V(76, 40, 70), { color = rgb(158, 114, 76), material = M.Ground })
	local t = cf * C(0, 10, 0) * Angles(0.22, 0.5, 0.12)
	Kit.block(m, t * C(0, 26, 0), V(38, 50, 4), steel)
	Kit.cylinder(m, t * C(0, 62, 0), 30, 7, steel)
	Kit.cylinder(m, t * C(0, 112, 0), 74, 17, { color = rgb(240, 96, 72) })
	Kit.cylinder(m, t * C(0, 80, 0), 10, 19, { color = rgb(255, 214, 90) })
	Kit.ball(m, t * C(0, 150, 0), 19, { color = rgb(240, 96, 72) })
	for i = 1, 5 do
		Props.pebble(m, cf * C(Layout.polar(i * 72, 60)), rng, rng:NextNumber(8, 16), rgb(146, 104, 70))
	end
end

local function wateringCan(m: Model, cf: CFrame)
	local mint, dark = rgb(98, 196, 172), rgb(70, 160, 142)
	Kit.cylinder(m, cf * C(0, 36, 0), 72, 76, { color = mint, collide = true })
	for _, y in { 5, 68 } do
		Kit.cylinder(m, cf * C(0, y, 0), 8, 81, { color = dark })
	end
	Kit.cylinder(m, cf * C(0, 73, 0), 1, 66, { color = rgb(92, 190, 236), reflectance = 0.1 })
	Kit.limb(m, cf * V(-34, 20, 0), cf * V(-88, 88, 0), 14, { color = mint })
	Kit.limb(m, cf * V(-86, 85, 0), cf * V(-98, 100, 0), 34, { color = dark })
	local last: Vector3? = nil
	for i = 0, 6 do
		local a = -0.6 + i / 6 * 2.7
		local p = cf * V(26 + math.cos(a) * 40, 58 + math.sin(a) * 40, 0)
		if last then
			Kit.limb(m, last, p, 9, { color = dark })
		end
		last = p
	end
	for i = 0, 2 do
		Kit.egg(m, cf * C(-14 + i * 14, 40 + i % 2 * 8, -37.4), V(14, 14, 4), { color = rgb(255, 224, 110) })
	end
end

local function beachBall(m: Model, cf: CFrame)
	Kit.ball(m, cf * C(0, 48, 0), 96, { color = rgb(255, 250, 240), collide = true })
	for i = 0, 2 do
		local tint = ({ rgb(240, 84, 76), rgb(64, 152, 226), rgb(255, 200, 64) })[i + 1]
		-- a slightly larger, very thin ellipsoid reads as a painted band
		Kit.egg(
			m,
			cf * C(0, 48, 0) * Angles(0.5, 0, 0.35) * Angles(0, i * math.pi / 3, 0),
			V(97.6, 97.6, 30),
			{ color = tint, shadow = false }
		)
	end
	Kit.egg(
		m,
		cf * C(0, 48, 0) * Angles(0.5, 0, 0.35) * C(0, 47, 0),
		V(26, 6, 26),
		{ color = rgb(255, 250, 240) }
	)
end

-- One landmark between each pair of plots (the Market Log has the sixth gap).
function Backdrop.clutter(m: Model, rng: Random)
	local function between(sector: number, distance: number): CFrame
		local p = Layout.polar((sector - 1) * 60, distance)
		return CFrame.lookAt(p, Vector3.zero)
	end
	gnome(m, between(1.5, 690))
	flowerpot(m, between(2.5, 700), rng)
	wateringCan(m, between(3.5, 700))
	trowel(m, between(4.5, 700), rng)
	beachBall(m, between(5.5, 700))
end

return Backdrop
