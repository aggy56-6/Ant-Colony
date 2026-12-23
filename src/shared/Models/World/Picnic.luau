--!strict
-- The centrepiece: a gingham blanket (the arena floor) with a giant lunch on its rim, between the twelve lanes. Three
-- towers and the sandwich with the flag hold the corners, the tallest of them the soda; low treats fill the sides.
-- The whole picnic may have 220 parts (world.spec), so every shape here is made of as few as will read from afar.
local Kit = require(script.Parent.Parent.Kit)
local Layers = require(script.Parent.Layers)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb, shade = Kit.rgb, Kit.shade
local Angles = CFrame.Angles
local M = Enum.Material

local RED = rgb(226, 54, 50)
local CREAM = rgb(255, 246, 230)
local CRUST, CRUMB = rgb(206, 134, 62), rgb(255, 228, 172)
local PINK = rgb(255, 128, 168)
local CHOC = rgb(96, 56, 38)
local LEAF = rgb(112, 194, 64)
local GOLD = rgb(255, 204, 62)

-- Right-angled triangle plate: the square corner at `p`, its sides along `a` and `b`.
local function triangle(m: Instance, p: Vector3, a: Vector3, b: Vector3, thick: number, look: Kit.Look)
	local up, back = a.Unit, b.Unit * -1
	Kit.wedge(
		m,
		CFrame.fromMatrix(p + (a + b) / 2, up:Cross(back), up, back),
		V(thick, a.Magnitude, b.Magnitude),
		look
	)
end

-- Two crossed squares: rounder than `Props.tier`, for fruit and pleated paper.
local function star(m: Instance, cf: CFrame, height: number, width: number, look: Kit.Look)
	for i = 0, 1 do
		Kit.block(
			m,
			cf * C(0, height / 2, 0) * Angles(0, i * math.pi / 4, 0),
			V(width, height - i * 0.1, width),
			look
		)
	end
end

local function blanket(m: Model)
	local size, stripes = 184, 4
	local cell = size / (stripes * 2 + 1)
	local rose, hem = rgb(248, 150, 138), rgb(190, 40, 44)
	local function flat(x: number, z: number, w: number, d: number, y: number, color: Color3)
		Kit.block(
			m,
			C(x, y - 0.5, z),
			V(w, 1, d),
			{ color = color, material = M.Fabric, collide = true, shadow = false }
		)
	end
	flat(0, 0, size + 6, size + 6, Layers.floor(1), hem)
	flat(0, 0, size, size, Layers.floor(2), CREAM)
	local function line(i: number): number
		return (i * 2 - stripes - 1) * cell
	end
	for i = 1, stripes do
		flat(line(i), 0, cell, size + 0.6, Layers.floor(3), rose)
		flat(0, line(i), size + 0.6, cell, Layers.floor(3), rose)
		for j = 1, stripes do
			flat(line(i), line(j), cell, cell, Layers.floor(4), RED)
		end
	end
	-- three corners lift in the breeze; the sandwich sits on the fourth
	for _, d in { 45, 225, 315 } do
		local out = Layout.polar(d, 1)
		local side = V(-out.Z, 0, out.X)
		for i = 0, 1 do
			local reach = 17 - i * 4
			local hinge = out * 116 + V(0, 0.4 + i * 1, 0)
			local tip = hinge + out * reach * 0.8 + V(0, reach * 0.6, 0)
			triangle(m, tip, hinge + side * reach - tip, hinge - side * reach - tip, 1, {
				color = if i == 0 then hem else CREAM,
				material = M.Fabric,
			})
		end
	end
end

-- The hero: a sunset soda, a hundred studs of it.
local function soda(m: Model, fine: Instance, cf: CFrame)
	local ice = rgb(214, 244, 255)
	Props.tier(m, cf, 5, 34, { color = ice, studs = "top", collide = true })
	for i, color in { rgb(238, 48, 110), rgb(255, 92, 84), rgb(255, 146, 52), rgb(255, 200, 60) } do
		Props.tier(m, cf * C(0, 5 + (i - 1) * 15, 0), 15, 23 + i * 3, { color = color, collide = true })
	end
	Props.tier(m, cf * C(0, 65, 0), 5, 38, { color = ice, studs = "top" }) -- rim
	for i, p in { V(-9, 72, 3), V(5, 73, 8) } do
		Kit.block(m, cf * C(p) * Angles(0.4 * i, i, 0.3), V(11, 11, 11), {
			color = rgb(190, 234, 255),
			material = M.Ice,
			transparency = 0.15,
		})
	end
	for i = 1, 4 do -- bubbles on their way up
		local size = 3 + i % 3 * 0.8
		Kit.block(
			fine,
			cf * Angles(0, i * math.pi / 2 + 0.2, 0) * C(i % 3 * 4 - 4, 4 + i * 13, -11.9 - i * 1.5),
			V(size, size, 1.4),
			{
				color = CREAM,
				shadow = false,
			}
		)
	end
	-- straw, striped, with its bend
	local foot, bend = cf * V(3, 62, 4), cf * V(-9, 110, 9)
	for i = 0, 4 do
		Props.bar(m, foot:Lerp(bend, i / 5), foot:Lerp(bend, (i + 1) / 5), 5, {
			color = if i % 2 == 0 then RED else CREAM,
		})
	end
	Props.bar(m, bend - V(0, 1, 0), cf * V(-25, 120, 13), 5, { color = RED })
	-- a wheel of lemon on the rim, the same from both sides
	local lemon = cf * C(18, 77, -4) * Angles(0, 0.5, 0) * Angles(math.pi / 2, 0, 0)
	Kit.cylinder(m, lemon, 4, 30, { color = GOLD })
	Kit.cylinder(m, lemon, 4.6, 25, { color = CREAM })
	for i = 0, 2 do
		Kit.block(
			m,
			lemon * Angles(0, i * math.pi / 3, 0),
			V(5.4, 5.2 + i * 0.14, 21),
			{ color = rgb(255, 224, 84), shadow = false }
		)
	end
	-- paper parasol
	local top = cf * C(-15, 88, -13) * Angles(-0.35, 0, 0.35)
	Props.bar(m, cf * V(-6, 64, -5), top * V(0, 7, 0), 1.6, { color = CRUMB, material = M.Wood })
	for i = 0, 1 do
		Kit.block(
			m,
			top * C(0, i * 2.6, 0) * Angles(0, i * math.pi / 4, 0),
			V(28 - i * 11, 2.8, 28 - i * 11),
			{
				color = if i % 2 == 0 then rgb(40, 190, 190) else CREAM,
			}
		)
	end
end

local function sandwich(m: Model, cf: CFrame)
	local w = 38
	local function slab(y: number, h: number, size: number, turn: number, color: Color3)
		Kit.block(
			m,
			cf * C(0, y + h / 2, 0) * Angles(0, turn, 0),
			V(size, h, size),
			{ color = color, collide = true }
		)
	end
	for i, y in { 0, 19, 38 } do
		slab(y, 6, w, 0, shade(CRUST, i % 2 * 0.08))
		slab(y + 1.2, 3.6, w + 0.6, 0, CRUMB) -- toasted edges, soft middle
	end
	slab(44, 2.6, w - 7, 0, shade(CRUST, 0.12))
	-- lettuce frills out on every side, no two alike
	for level, y in { 7, 36.4 } do
		Kit.ring(cf * C(0, y, 0), 4, 17, function(i, rim)
			Kit.block(
				m,
				rim * Angles(if i % 2 == 0 then 0.16 else -0.1, 0, level * 0.05 - i * 0.02),
				V(33 - i, 2, 12),
				{
					color = if (i + level) % 2 == 0 then LEAF else shade(LEAF, 0.24),
				}
			)
		end)
	end
	slab(8.6, 6.4, w - 1, -0.06, rgb(255, 142, 142)) -- ham
	slab(15, 2.4, w + 1, 0.1, GOLD)
	for i = 0, 1 do -- cheese folds down over the ham
		Kit.block(
			m,
			cf
				* Angles(0, 0.1 + i * math.pi, 0)
				* C(i * 8 - 5, 14.6, -(w + 1) / 2)
				* Angles(0, 0, math.pi / 4),
			V(9, 9, 1),
			{
				color = shade(GOLD, 0.12),
				shadow = false,
			}
		)
	end
	for _, p in { { -9.4, -9.6 }, { 9.6, 9.4 }, { -9.6, 9.6 }, { 9.4, -9.4 } } do
		Kit.cylinder(m, cf * C(p[1], 26.8, p[2]), 3.8, 20.6, { color = RED })
	end
	slab(28.6, 6.6, w - 2, 0.08, rgb(240, 172, 98))
	-- the olive that holds the flagpole, see Layout.flag
	Kit.block(m, cf * C(0, 49, 0), V(7, 6, 7), { color = rgb(120, 170, 54) })
end

local function cake(m: Model, fine: Instance, cf: CFrame)
	local sponge = rgb(255, 214, 132)
	Kit.block(m, cf * C(0, 4, 0), V(16, 8, 16), { color = rgb(120, 206, 220), collide = true })
	Props.tier(m, cf * C(0, 8, 0), 2.4, 42, { color = rgb(150, 224, 234), studs = "top", collide = true })
	Props.tier(m, cf * C(0, 10.4, 0), 8, 34, { color = sponge, collide = true })
	Props.tier(m, cf * C(0, 18.4, 0), 3, 35, { color = RED }) -- jam
	Props.tier(m, cf * C(0, 21.4, 0), 8, 34, { color = sponge, collide = true })
	Props.tier(m, cf * C(0, 29.4, 0), 5, 37, { color = PINK, studs = "top", collide = true })
	for i = 0, 5 do -- icing runs down, never evenly
		local long = 6 + i * 5 % 9
		Kit.block(
			m,
			cf * Angles(0, i * math.pi / 2, 0) * C(i // 2 * 5 - 6, 31 - long / 2, -17.6),
			V(6, long + 2, 2.4),
			{ color = PINK, shadow = false }
		)
	end
	Props.tier(m, cf * C(0, 34.4, 0), 9, 21, { color = CREAM })
	Props.tier(m, cf * C(0, 43.4, 0), 4, 23, { color = PINK, studs = "top" })
	for i = 0, 3 do -- berries on the ledge
		Kit.block(
			m,
			cf * Angles(0, i * math.pi / 2, 0) * C(8.6, 37, -8.6) * Angles(0.2, 0.6, 0),
			V(5.4, 6, 5.4),
			{ color = RED }
		)
	end
	for i, p in { V(0, 13, 0), V(-6, 9, 3), V(6, 10, -3) } do
		local stick = cf * C(p.X, 47.4 + p.Y / 2, p.Z)
		Kit.block(m, stick, V(2.6, p.Y, 2.6), { color = if i == 1 then rgb(90, 190, 255) else CREAM })
		local flame =
			Kit.block(fine, stick * C(0, p.Y / 2 + 2.2, 0) * Angles(0, math.pi / 4, 0), V(2.4, 4.6, 2.4), {
				color = rgb(255, 190, 60),
				material = M.Neon,
				shadow = false,
			})
		if i == 1 then
			Kit.light(flame, rgb(255, 190, 100), 40, 0.8)
		end
	end
end

local function basket(m: Model, cf: CFrame)
	local w, d, h = 38, 28, 26
	local cane, dark = rgb(244, 184, 100), rgb(186, 118, 58)
	local function wood(c: CFrame, size: Vector3, color: Color3)
		Kit.block(m, c, size, { color = color, material = M.Wood })
	end
	Kit.block(m, cf * C(0, h / 2, 0), V(w - 2, h, d - 2), { color = dark, material = M.Wood, collide = true })
	for i = 0, 3 do -- woven: every other band bulges
		wood(cf * C(0, 3.4 + i * 6.4, 0), V(w + i % 2 * 1.2, 4.8, d + i % 2 * 1.2), shade(cane, i % 2 * 0.18))
	end
	for i = 0, 2 do
		wood(cf * C(-13 + i * 13, h / 2, 0), V(2.4, h - 0.4, d + 2), dark)
	end
	wood(cf * C(0, h + 1, 0), V(w + 4, 3.4, d + 4), shade(cane, 0.1))
	local last: Vector3? = nil
	for i = 0, 5 do -- handle
		local a = i / 5 * math.pi
		local p = cf * V(math.cos(a) * (w / 2), h + math.sin(a) * 34, 0)
		if last then
			Props.bar(
				m,
				last,
				p,
				4 - i % 2 * 0.5,
				{ color = if i % 2 == 0 then cane else dark, material = M.Wood }
			)
		end
		last = p
	end
	-- a napkin hangs over both long sides
	for i = 0, 1 do
		Kit.block(
			m,
			cf * C(-6.5, h - 2, 0) * Angles(0, 0, math.pi / 4),
			V(15 - i * 6, 15 - i * 6, d + 5 + i * 0.8),
			{
				color = if i == 0 then RED else CREAM,
				material = M.Fabric,
			}
		)
	end
	-- two loaves and grapes
	Kit.block(m, cf * C(6, h + 11, 5) * Angles(0, 0, 0.9), V(32, 8, 8), { color = CRUST })
	Kit.block(m, cf * C(12, h + 7, -6) * Angles(0, 0.2, 0.5), V(24, 7.6, 7.6), { color = shade(CRUST, 0.14) })
	for i = 0, 2 do
		Kit.block(
			m,
			cf * C(-13 + i % 2 * 6 + i * 0.4, h + 5 + i // 2 * 4 + i * 0.6, -4.5 + i * 2.6),
			V(6.4, 6.4, 6.4),
			{
				color = shade(rgb(150, 84, 224), i % 3 * 0.14),
			}
		)
	end
end

local function cup(m: Model, cf: CFrame)
	local lie = cf * C(0, 10.4, 0) * Angles(0, 0.5, 0) * Angles(math.rad(94), 0, 0)
	for i = 0, 2 do
		Kit.cylinder(m, lie * C(0, -11 + i * 10, 0), 10, 17 + i * 2.2, {
			color = if i % 2 == 0 then rgb(48, 186, 190) else CREAM,
			collide = i == 1,
		})
	end
	Kit.cylinder(m, lie * C(0, 14.4, 0), 1.4, 24, { color = CREAM })
	Kit.cylinder(m, lie * C(0, 14.9, 0), 0.8, 19.6, { color = rgb(255, 170, 40), shadow = false })
	Props.bar(m, lie * V(-4, 6, 5), lie * V(4, 27, 6), 2.6, { color = RED })
	-- lemonade, still running
	local mouth = (lie * C(0, 24, 0)).Position
	local spill = C(mouth.X, 0, mouth.Z) * Angles(0, 0.5, 0)
	for i, p in { { 0, 0, 22 }, { -9, 6, 13 } } do
		Kit.cylinder(m, spill * C(p[1], Layers.floor(4 + i) - 0.5, p[2]), 1, p[3], {
			color = if i == 1 then rgb(255, 196, 54) else rgb(255, 214, 92),
			reflectance = 0.12,
			collide = true,
			shadow = false,
		})
	end
end

local function melon(m: Model, fine: Instance, cf: CFrame)
	local slice = cf * C(0, 0.6, 0) * Angles(0.1, 0, 0)
	local half, tall, thick = 23, 38, 10
	for _, side in { -1, 1 } do
		triangle(
			m,
			slice * V(0, 8, 0),
			slice:VectorToWorldSpace(V(0, tall, 0)),
			slice:VectorToWorldSpace(V(side * half, 0, 0)),
			thick,
			{ color = rgb(255, 72, 84), collide = true }
		)
		Kit.block(
			m,
			slice * C(side * half * 0.985, 7.4, 0) * Angles(0, 0, side * 0.5),
			V(5, 9, thick + 0.8),
			{ color = rgb(58, 164, 70) }
		)
	end
	Kit.block(m, slice * C(0, 6.4, 0), V(half * 2, 3.6, thick + 0.4), { color = rgb(232, 250, 196) })
	Kit.block(
		m,
		slice * C(0, 2.6, 0),
		V(half * 2 - 2, 5, thick + 1.4),
		{ color = rgb(46, 146, 62), collide = true }
	)
	for _, p in { { -11, 14 }, { 11, 13 }, { 0, 17 }, { -4.6, 25 }, { 3, 32 } } do -- right through the slice
		Kit.block(
			fine,
			slice * C(p[1], p[2], 0),
			V(2, 4, thick + 0.6),
			{ color = rgb(58, 28, 34), shadow = false }
		)
	end
end

-- Cheese, with the butter knife somebody left leaning on it: a way up.
local function cheese(m: Model, cf: CFrame)
	local h, half, long = 14, 17, 32
	for _, side in { -1, 1 } do
		triangle(
			m,
			cf * V(0, h / 2, long / 2),
			cf:VectorToWorldSpace(V(0, 0, -long)),
			cf:VectorToWorldSpace(V(side * half, 0, 0)),
			h,
			{ color = GOLD, collide = true }
		)
		local face = cf * C(side * half * 0.5, h * 0.5, 0) * Angles(0, side * math.atan(half / long), 0)
		Kit.block(m, face * C(0, side * 1.6, 6), V(1.2, 7, 7), { color = rgb(226, 150, 30), shadow = false })
	end
	Kit.block(m, cf * C(0, h / 2, long / 2 + 1), V(half * 2 + 1, h + 1, 2.4), { color = RED })
	local low, high = cf * V(0, -0.4, -40), cf * V(0, h + 0.8, -2)
	local ramp = CFrame.lookAt(low, high)
	local length = (high - low).Magnitude
	Kit.block(m, ramp * C(0, -0.8, -length * 0.66), V(7, 1.6, length * 0.68), {
		color = rgb(222, 230, 240),
		material = M.Metal,
		collide = true,
	})
	Kit.block(m, ramp * C(0, -1.4, -length * 0.16), V(6, 2.8, length * 0.32), {
		color = rgb(48, 186, 190),
		studs = "top",
		collide = true,
	})
end

local function cookies(m: Model, fine: Instance, cf: CFrame)
	local dough = rgb(234, 172, 92)
	for i = 0, 1 do
		Props.tier(m, cf * C(i % 2 * 3 - 1, i * 5.6, i % 2 * -2) * Angles(0, i * 0.5, 0), 5.6, 30 - i, {
			color = shade(dough, i * 0.09 - 0.05),
			collide = true,
		})
	end
	for i = 1, 4 do
		Kit.block(
			fine,
			cf * C(Layout.polar(i * 137, 2 + i * 1.8) + V(2, 11.4, -2)) * Angles(0, i, 0),
			V(3.8, 2, 3.4),
			{
				color = CHOC,
				shadow = false,
			}
		)
	end
	-- the one somebody already nibbled leans on the pile
	local loose = cf * C(0, 9.6, -17) * Angles(-1.1, 0, 0) * Angles(0, 0.3, 0)
	Kit.block(m, loose, V(13, 4, 22), { color = shade(dough, 0.06) })
	Kit.block(m, loose * C(-6, 0, 0), V(10, 3.9, 14), { color = shade(dough, 0.06) })
	Kit.block(m, loose * C(6, 0, 3.6), V(10, 3.9, 7), { color = shade(dough, 0.06) })
	for i, p in { { -5, -3 }, { 3, 4.6 } } do
		Kit.block(
			fine,
			loose * C(p[1], 0, p[2]) * Angles(0, i, 0),
			V(3, 5, 3),
			{ color = CHOC, shadow = false }
		)
	end
end

local function apple(m: Model, cf: CFrame)
	local red = rgb(238, 44, 46)
	star(m, cf * C(0, 4, 0), 20, 26, { color = red, collide = true })
	Kit.block(m, cf * C(0, 14, 0), V(21, 28, 21), { color = shade(red, 0.12), collide = true })
	Props.bar(m, cf * V(0, 26, 0), cf * V(3, 37, 1), 2.6, { color = Props.BARK, material = M.Wood })
	Kit.block(m, cf * C(9, 34, 1) * Angles(0, 0.3, 0.35), V(17, 1.6, 9), { color = LEAF })
	-- somebody lives here
	local green = rgb(166, 226, 72)
	Kit.block(m, cf * C(0, 15, -18.4), V(8, 8, 0.8), { color = rgb(122, 24, 32) })
	Kit.block(m, cf * C(0, 14.6, -20), V(5, 5, 6), { color = shade(green, -0.14) })
	Kit.block(m, cf * C(0, 18, -24), V(6.4, 6.4, 5), { color = green })
	for _, side in { -1, 1 } do
		Kit.block(
			m,
			cf * C(side * 1.8, 19, -26.6),
			V(1.8, 2.4, 0.6),
			{ color = rgb(28, 24, 30), shadow = false }
		)
	end
end

local function cupcake(m: Model, fine: Instance, cf: CFrame)
	star(m, cf, 13, 19, { color = rgb(140, 96, 240), collide = true })
	for i = 0, 3 do -- a swirl of frosting
		local w = 27 - i * 6.4
		Kit.block(m, cf * C(0, 15.6 + i * 5.4, 0) * Angles(0, i * 0.4, 0), V(w, 6, w), {
			color = if i % 2 == 0 then rgb(150, 88, 52) else rgb(188, 118, 72),
		})
	end
	Kit.block(m, cf * C(0, 38, 0) * Angles(0.1, 0.4, 0.1), V(7, 7, 7), { color = RED })
	for i = 1, 4 do
		Kit.block(
			fine,
			cf
				* Angles(0, i % 3 * 0.4 + i * math.pi / 2, 0)
				* C(i * 2 - 5, 19 + i % 3 * 5.4, -12 + i % 3 * 3.2)
				* Angles(0, i, 0),
			V(1.6, 1.2, 4.4),
			{
				color = ({ GOLD, PINK, rgb(70, 170, 255) })[i % 3 + 1],
				shadow = false,
			}
		)
	end
end

local function strawberry(m: Model, cf: CFrame)
	local red = rgb(250, 48, 72)
	-- lying on its side, leaves behind and the tip towards the middle
	local lie = cf * C(0, 10.6, 11) * Angles(-1.3, 0, 0)
	star(m, lie, 10, 20, { color = red, collide = true })
	Kit.block(m, lie * C(0, 14, 0), V(18, 8.4, 18), { color = shade(red, 0.06), collide = true })
	Kit.block(m, lie * C(0, 21, 0), V(11, 7, 11), { color = shade(red, 0.12) })
	for i = 0, 1 do
		Kit.block(m, lie * C(0, -0.4 - i * 0.5, 0) * Angles(0, 0.3 + i * math.pi / 2, 0), V(31, 1.8, 9), {
			color = shade(LEAF, i * 0.15 - 0.1),
		})
	end
	Props.bar(m, lie * V(0, -1, 0), lie * V(1, -7, -1), 3, { color = Props.STEM })
	for _, p in { V(-4, 5, 10.2), V(5, 13, 9.2), V(-4, 15.6, 9.2) } do -- pips, on the side that looks up
		Kit.block(m, lie * C(p), V(2.2, 3.4, 1.4), { color = GOLD, shadow = false })
	end
end

-- Ants carry the crumbs off, in file, away from the cookies.
local function thieves(fine: Instance)
	for i = 0, 2 do
		local d = 157 - i * 5.5
		local cf = C(Layout.polar(d, 70 + i % 2 * 1.4)) * Angles(0, -math.rad(d + 90), 0)
		local ink = rgb(74, 38, 34)
		Kit.block(fine, cf * C(0, 1.2, 1.6), V(1.8, 1.6, 2.6), { color = ink, shadow = false })
		Kit.block(fine, cf * C(0, 1.3, -1), V(1.5, 1.4, 1.5), { color = shade(ink, 0.12), shadow = false })
		Kit.block(fine, cf * C(0, 3.1, 0) * Angles(0.2, i, 0), V(3, 2.4, 2.6), { color = CRUMB })
	end
end

return function(m: Model, _index: number, _rng: Random)
	local fine = Props.fine(m)
	blanket(m)
	local function at(degrees: number, radius: number): CFrame
		return C(Layout.polar(degrees, radius)) * Angles(0, -math.rad(degrees), 0) * Angles(0, math.pi, 0)
	end
	-- each item's front (-Z) looks at the middle of the blanket
	soda(m, fine, at(45, 97))
	sandwich(m, at(135, 112))
	basket(m, at(225, 97))
	cake(m, fine, at(315, 97))
	strawberry(m, at(15, 92))
	cup(m, at(75, 84))
	cheese(m, at(105, 102))
	cookies(m, fine, at(165, 96))
	melon(m, fine, at(195, 98))
	apple(m, at(255, 96))
	cupcake(m, fine, at(285, 92))
	thieves(fine)
end
