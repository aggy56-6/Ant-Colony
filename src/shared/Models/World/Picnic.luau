--!strict
-- The centrepiece: a gingham blanket (the arena floor) with food standing on its rim, between the twelve lanes.
local Kit = require(script.Parent.Parent.Kit)
local Layers = require(script.Parent.Layers)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local RED = rgb(222, 62, 54)
local CREAM = rgb(255, 246, 230)

local function blanket(m: Model)
	local size, stripes = 184, 5
	local cell = size / (stripes * 2 + 1)
	local function flat(x: number, z: number, w: number, d: number, y: number, color: Color3)
		Kit.block(
			m,
			C(x, y - 0.5, z),
			V(w, 1, d),
			{ color = color, material = M.Fabric, collide = true, shadow = false }
		)
	end
	flat(0, 0, size, size, Layers.floor(1), CREAM)
	for _, side in { -1, 1 } do -- hem
		local out = side * (size + 3) / 2
		flat(0, out, size + 6, 3, Layers.floor(1), rgb(196, 48, 46))
		flat(out, 0, 3, size, Layers.floor(1), rgb(196, 48, 46))
	end
	local function line(i: number): number
		return (i * 2 - stripes - 1) * cell
	end
	for i = 1, stripes do
		flat(line(i), 0, cell, size, Layers.floor(2), rgb(244, 154, 140))
		flat(0, line(i), size, cell, Layers.floor(2), rgb(244, 154, 140))
		for j = 1, stripes do
			flat(line(i), line(j), cell, cell, Layers.floor(3), RED)
		end
	end
end

local function sandwich(m: Model, cf: CFrame)
	local w = 40
	local solid = true
	local crust, crumb = rgb(204, 138, 68), rgb(250, 224, 172)
	local function slab(
		y: number,
		h: number,
		size: number,
		turn: number,
		color: Color3,
		material: Enum.Material?
	)
		Kit.block(
			m,
			cf * C(0, y + h / 2, 0) * Angles(0, turn, 0),
			V(size, h, size),
			{ color = color, material = material, collide = solid }
		)
	end
	for _, y in { 0, 19, 38 } do
		slab(y, 6, w, 0, crust)
		slab(y - 0.2, 6.5, w - 3, 0, crumb)
	end
	Kit.egg(m, cf * C(0, 44, 0), V(w * 0.96, 7, w * 0.96), { color = crust })
	-- lettuce frills poke out as squashed leaves
	Kit.ring(cf * C(0, 7.2, 0), 8, 18.5, function(i, rim)
		Kit.egg(
			m,
			rim * Angles(if i % 2 == 0 then 0.28 else -0.1, 0, 0),
			V(19, 2.4, 12),
			{ color = if i % 2 == 0 then rgb(120, 200, 70) else rgb(146, 218, 88) }
		)
	end)
	slab(9, 7.6, w - 2, -0.05, rgb(240, 150, 142))
	slab(16.4, 2.5, w + 1, 0.16, rgb(255, 200, 52))
	for _, p in { { -9, -9 }, { 9, 9 }, { -9, 10 }, { 10, -9 } } do
		Kit.cylinder(m, cf * C(p[1], 26.8, p[2]), 3.8, 22, { color = rgb(232, 66, 48) })
	end
	slab(28.6, 6.6, w - 1, 0.06, rgb(236, 178, 112))
	Kit.ring(cf * C(0, 36.3, 0), 6, 18, function(i, rim)
		Kit.egg(
			m,
			rim * Angles(if i % 2 == 0 then 0.2 else -0.2, 0, 0),
			V(22, 2.2, 12),
			{ color = rgb(136, 210, 80) }
		)
	end)
	-- cheese corners drooping over the bread
	for _, side in { -1, 1 } do
		Kit.wedge(
			m,
			cf * C(side * 9, 14.6, -w / 2 - 0.5) * Angles(math.pi, 0, 0) * Angles(0, side * math.pi / 2, 0),
			V(1, 5, 9),
			{ color = rgb(255, 212, 84), shadow = false }
		)
	end
	-- the olive that holds the flagpole, see Layout.flag
	Kit.ball(m, cf * C(0, 49, 0), 7, { color = rgb(110, 156, 58) })
end

local function can(m: Model, cf: CFrame)
	local d, h = 38, 98
	local steel = { color = rgb(214, 220, 226), material = M.Metal }
	Kit.cylinder(
		m,
		cf * C(0, h / 2 + 1.5, 0),
		h - 4,
		d,
		{ color = rgb(38, 164, 178), material = M.SmoothPlastic, collide = true }
	)
	Kit.cylinder(m, cf * C(0, 2, 0), 4, d * 0.86, steel)
	Kit.cylinder(m, cf * C(0, h - 0.6, 0), 3.4, d * 0.88, steel)
	Kit.cylinder(m, cf * C(0, h + 1.2, 0), 1, d * 0.9, steel)
	Kit.cylinder(m, cf * C(0, h + 1.5, 0), 0.8, d * 0.76, { color = rgb(168, 176, 184), material = M.Metal })
	Kit.block(m, cf * C(0, h + 2.4, -4) * Angles(0.1, 0, 0), V(6, 0.8, 13), steel)
	Kit.cylinder(m, cf * C(0, h * 0.52, 0), 30, d + 0.4, { color = rgb(255, 238, 190) })
	Kit.cylinder(m, cf * C(0, h * 0.52, 0), 22, d + 0.7, { color = rgb(255, 126, 54) })
	-- a fruit badge: three bubbles, no lettering
	for i, x in { -7, 0, 7 } do
		Kit.egg(
			m,
			cf * C(x, h * 0.52 + (if i == 2 then 7 else -2), -d / 2),
			V(12, 12, 4),
			{ color = rgb(255, 214, 70) }
		)
	end
end

local function apple(m: Model, cf: CFrame)
	local red = rgb(214, 44, 44)
	Kit.ball(m, cf * C(0, 15, 0), 31, { color = red, collide = true })
	for i = 0, 3 do
		Kit.ball(
			m,
			cf * Angles(0, i * math.pi / 2 + 0.6, 0) * C(0, 17.5, -4.6),
			26,
			{ color = Kit.shade(red, i % 2 * 0.09) }
		)
	end
	Kit.egg(m, cf * C(0, 30.4, 0), V(9, 2, 9), { color = rgb(150, 34, 30), shadow = false })
	Kit.limb(m, cf * V(0, 28, 0), cf * V(2, 38, 1), 1.8, { color = Props.BARK, material = M.Wood })
	Props.leaf(m, cf * C(8, 37, 2) * Angles(0.2, -1.4, 0.3), 15, rgb(112, 186, 66))
	Kit.egg(m, cf * C(-7, 22, -14.6), V(5, 8, 2), { color = rgb(255, 196, 186), shadow = false })
	-- somebody lives here
	local green = rgb(156, 214, 84)
	Kit.cylinder(m, cf * C(5, 14, -14.8) * Angles(math.pi / 2, 0, 0), 2, 7, { color = rgb(120, 32, 30) })
	Kit.block(m, cf * C(5, 14, -17), V(4, 4, 4), { color = Kit.shade(green, -0.14) })
	Kit.block(m, cf * C(5, 16.6, -19.6) * Angles(0.3, 0, 0), V(4.6, 4.6, 4.2), { color = green })
	for _, side in { -1, 1 } do
		Kit.block(
			m,
			cf * C(5 + side * 1.7, 18, -21.4),
			V(1.5, 1.8, 1),
			{ color = rgb(28, 24, 30), shadow = false }
		)
		Kit.block(m, cf * C(5 + side * 1.8, 18.4, -21.9), V(0.7, 0.7, 0.3), { color = CREAM, shadow = false })
	end
end

local function basket(m: Model, cf: CFrame)
	local w, d, h = 44, 30, 30
	local cane, dark = rgb(208, 152, 88), rgb(176, 120, 64)
	Kit.block(m, cf * C(0, h / 2, 0), V(w - 2, h, d - 2), { color = dark, material = M.Wood, collide = true })
	for i = 0, 4 do
		Kit.block(
			m,
			cf * C(0, 3 + i * 6, 0),
			V(w + (i % 2) * 0.8, 3.6, d + (i % 2) * 0.8),
			{ color = if i % 2 == 0 then cane else Kit.shade(cane, 0.14), material = M.Wood }
		)
	end
	for i = 0, 5 do
		Kit.block(
			m,
			cf * C(-w / 2 + 4 + i * 7.2, h / 2, 0),
			V(2, h, d + 1.6),
			{ color = dark, material = M.Wood, shadow = false }
		)
	end
	Kit.block(
		m,
		cf * C(0, h + 0.8, 0),
		V(w + 3, 3, d + 3),
		{ color = Kit.shade(cane, 0.2), material = M.Wood }
	)
	-- handle
	local last: Vector3? = nil
	for i = 0, 6 do
		local a = i / 6 * math.pi
		local p = cf * V(math.cos(a) * (w / 2), h + math.sin(a) * 34, 0)
		if last then
			Kit.limb(m, last, p, 3.4, { color = dark, material = M.Wood })
		end
		last = p
	end
	-- napkin and loaves
	Kit.egg(m, cf * C(-9, h + 3, 0), V(22, 9, d - 3), { color = CREAM, material = M.Fabric })
	Kit.block(
		m,
		cf * C(-10, h - 3.5, -d / 2 - 1.5) * Angles(0, 0, math.pi / 4),
		V(12, 12, 0.6),
		{ color = RED, material = M.Fabric }
	)
	Kit.egg(m, cf * C(9, h + 9, 2) * Angles(0, 0.2, 0.75), V(28, 9, 9), { color = rgb(222, 158, 80) })
	Kit.egg(m, cf * C(14, h + 4, -8) * Angles(0, 0.4, 0.3), V(17, 9, 9), { color = rgb(236, 178, 98) })
end

local function cup(m: Model, cf: CFrame)
	local lie = cf * C(0, 11, 0) * Angles(0, 0.5, 0) * Angles(math.rad(94), 0, 0)
	for i = 0, 3 do
		Kit.cylinder(
			m,
			lie * C(0, -12 + i * 8, 0),
			8,
			17 + i * 1.8,
			{ color = if i % 2 == 0 then rgb(255, 186, 62) else CREAM, collide = i == 1 }
		)
	end
	Kit.cylinder(m, lie * C(0, 16.2, 0), 1, 24, { color = CREAM })
	Kit.cylinder(m, lie * C(0, 16.6, 0), 0.6, 21, { color = rgb(150, 92, 40), shadow = false })
	Kit.cylinder(m, lie * C(0, -16.2, 0), 1, 15, { color = Kit.shade(CREAM, -0.08) })
	local bend = lie * V(4, 25, 5)
	local straw = { color = rgb(238, 82, 92) }
	Kit.limb(m, lie * V(-4, 6, 5), bend, 2, straw)
	Kit.limb(m, bend, bend + V(5, 5, 0), 2, straw)
	local mouth = (lie * C(0, 26, 0)).Position
	local spill = C(mouth.X, 0, mouth.Z)
	local juice = rgb(255, 160, 58)
	Kit.cylinder(
		m,
		spill * C(0, 0.1, 0),
		0.8,
		21,
		{ color = juice, reflectance = 0.12, collide = true, shadow = false }
	)
	Kit.cylinder(
		m,
		spill * C(7, 0.08, -7),
		0.8,
		13,
		{ color = juice, reflectance = 0.12, collide = true, shadow = false }
	)
end

local function melon(m: Model, cf: CFrame)
	-- a thick round slice propped on its rind
	local lean = cf * C(0, 21, 0) * Angles(math.rad(72), 0, 0)
	Kit.cylinder(m, lean, 8, 44, { color = rgb(54, 140, 62), collide = true })
	Kit.cylinder(m, lean, 8.5, 41, { color = rgb(226, 244, 196) })
	Kit.cylinder(m, lean, 9, 37.5, { color = rgb(244, 78, 84) })
	for i, ring in { { 7, 13 }, { 3, 6 } } do -- seeds on the face the blanket sees
		Kit.ring(lean * C(0, -4.5, 0) * Angles(0, i * 0.3, 0), ring[1], ring[2], function(_, rim)
			Kit.egg(m, rim, V(1.9, 0.9, 3.4), { color = rgb(54, 34, 34), shadow = false })
		end)
	end
	Kit.ball(m, cf * C(0, 5, 12), 11, { color = rgb(120, 84, 190) })
	Kit.ball(m, cf * C(9, 4, 11), 8, { color = rgb(136, 98, 206) })
end

local function cheese(m: Model, cf: CFrame)
	local yellow, hole = rgb(255, 206, 72), rgb(226, 162, 40)
	Kit.wedge(
		m,
		cf * C(0, 10, 0) * Angles(0, 0, math.pi / 2),
		V(20, 28, 34),
		{ color = yellow, collide = true }
	)
	Kit.block(m, cf * C(0, 20.4, 16.4), V(28.3, 1, 1.6), { color = rgb(228, 74, 52) })
	Kit.block(m, cf * C(0, 10, 17.4), V(28.4, 20.6, 1.2), { color = rgb(228, 74, 52) })
	for _, p in { { 5, 9, 6 }, { 9, -3, 4 }, { -4, 12, 4 } } do -- and in the top
		Kit.cylinder(m, cf * C(p[1], 20, p[2]), 0.4, p[3], { color = hole, shadow = false })
	end
	-- holes sit on the cut face, which runs diagonally: x = -28/34 z
	local slope = 28 / 34
	for _, p in { { 13, 6, 6 }, { 6, 12, 4 }, { 7, -1, 5 } } do
		local at = cf * C(-slope * p[2], p[1], p[2]) * Angles(0, -math.atan(slope), 0)
		Kit.egg(m, at, V(2, p[3], p[3]), { color = hole, shadow = false })
	end
end

local function cookies(m: Model, cf: CFrame, rng: Random)
	local dough = rgb(222, 166, 98)
	for i = 0, 2 do
		local c = cf * C(i % 2 * 3 - 1, i * 6 + 3, i % 2 * -2) * Angles(0, i, 0)
		Kit.cylinder(m, c, 4.4, 31 - i, { color = Kit.shade(dough, i * 0.06), collide = true })
		Kit.egg(m, c, V(31 - i, 7.4, 31 - i), { color = Kit.shade(dough, i * 0.06) })
	end
	for i = 1, 7 do
		local p = Layout.polar(i * 137, 3 + i * 1.3)
		Kit.egg(
			m,
			cf * C(p + V(0, 18.8 - i * 0.1, 0)),
			V(4, 2.6, 3.4),
			{ color = rgb(96, 58, 40), shadow = false }
		)
	end
	-- the one somebody already nibbled
	local loose = cf * C(-14, 8, -14) * Angles(1.1, 0.7, 0)
	Kit.egg(m, loose, V(20, 5, 20), { color = dough })
	for i = 0, 7 do -- chips on both faces
		local p = Layout.polar(i * 110, 3 + i % 4 * 1.4)
		local up = if i < 4 then 1 else -1
		Kit.block(
			m,
			loose * C(p.X, up * 2.1, p.Z) * Angles(0, i, 0),
			V(2.4, 1.4, 2),
			{ color = rgb(96, 58, 40), shadow = false }
		)
	end
	Kit.ball(m, cf * C(rng:NextNumber(11, 13), 1.6, -16), 4, { color = dough })
end

local function strawberry(m: Model, cf: CFrame)
	local red = rgb(238, 52, 66)
	for i = 0, 3 do
		Kit.cylinder(
			m,
			cf * C(0, 3 + i * 5, 0),
			5,
			25 - i * 1.5,
			{ color = red, collide = true, transparency = 1 }
		)
	end
	Kit.egg(m, cf * C(0, 12, 0), V(29, 27, 29), { color = red })
	Kit.egg(m, cf * C(0, 15.5, 0), V(23, 33, 23), { color = red })
	for i = 1, 9 do
		local seat = cf * Angles(0, i * 0.7, 0) * C(0, 10 + i % 2 * 9, -14.3 + i % 2 * 1.9)
		Kit.egg(m, seat, V(1.6, 2.6, 0.9), { color = rgb(255, 214, 110), shadow = false })
	end
	Kit.ring(cf * C(0, 2.6, 0), 5, 11, function(_, rim)
		Kit.egg(m, rim * Angles(0.2, 0, 0), V(8, 1.4, 17), { color = rgb(104, 178, 62) })
	end)
end

local function fork(m: Model, cf: CFrame)
	local steel = { color = rgb(206, 212, 220), material = M.Metal, reflectance = 0.1 }
	Kit.block(m, cf * C(0, 1.4, 14), V(4, 1.6, 34), steel)
	Kit.block(m, cf * C(0, 1.6, -8), V(13, 1.6, 12), steel)
	for i = -1, 1 do
		Kit.block(m, cf * C(i * 5.2, 1.8, -20), V(2.6, 1.4, 15), steel)
	end
end

return function(m: Model, _index: number, rng: Random)
	blanket(m)
	local function at(degrees: number, radius: number): CFrame
		return C(Layout.polar(degrees, radius)) * Angles(0, -math.rad(degrees), 0) * Angles(0, math.pi, 0)
	end
	-- each item's front (-Z) looks at the middle of the blanket
	sandwich(m, at(135, 112))
	can(m, at(45, 104))
	apple(m, at(255, 96))
	basket(m, at(315, 104))
	cup(m, at(75, 82))
	melon(m, at(195, 104))
	cheese(m, at(105, 98))
	cookies(m, at(225, 92), rng)
	strawberry(m, at(345, 88))
	fork(m, at(15, 92) * Angles(0, 0.2, 0))
	for i = 1, 14 do
		local p = Layout.polar(i * 137.5, 62 + (i * 7) % 26)
		if Layout.laneGap(p, false) > 3 then
			Kit.block(
				m,
				C(p) * C(0, 0.8, 0) * Angles(i, i * 2, i),
				V(3, 2.4, 2.6),
				{ color = rgb(236, 196, 128), shadow = false }
			)
		end
	end
end
