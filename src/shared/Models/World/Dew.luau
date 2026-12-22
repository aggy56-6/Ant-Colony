--!strict
-- Dew Well: a shallow pool ringed with stones, fed by something from the garden on the far side.
-- Lanes come in at 64.6, 98.4, 180 and their mirrors, so the feature stands at 0 degrees.
local Kit = require(script.Parent.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local WATER = rgb(92, 190, 236)
local STEEL = { color = rgb(196, 206, 214), material = M.Metal, collide = true }

local function rim(degrees: number, radius: number): CFrame
	return C(Layout.polar(degrees, radius)) * Angles(0, -math.rad(degrees), 0)
end

local function water(m: Model, cf: CFrame, diameter: number, height: number)
	Kit.cylinder(m, cf, height, diameter, {
		color = WATER,
		material = M.Glass,
		transparency = 0.2,
		reflectance = 0.12,
		shadow = false,
	})
end

local function stream(m: Model, from: Vector3, to: Vector3, width: number)
	Kit.limb(
		m,
		from,
		to,
		width,
		{ color = rgb(176, 226, 250), material = M.Glass, transparency = 0.35, shadow = false }
	)
	Kit.egg(
		m,
		C(to),
		V(width * 3, 1.6, width * 3),
		{ color = rgb(240, 252, 255), transparency = 0.2, shadow = false }
	)
end

-- Each feature stands behind the pool; `at` looks back at it.
local features: { (Model, CFrame, Random) -> () } = {
	function(m, at) -- Drip: a garden tap
		local brass = { color = rgb(222, 172, 74), material = M.Metal, collide = true }
		Kit.cylinder(
			m,
			at * C(0, 1.5, 0),
			3,
			20,
			{ color = rgb(170, 166, 160), material = M.Slate, collide = true }
		)
		Kit.cylinder(m, at * C(0, 22, 0), 42, 8, brass)
		Kit.ball(m, at * C(0, 43, 0), 12, brass)
		Kit.limb(m, at * V(0, 43, 0), at * V(0, 43, -16), 7, brass)
		Kit.limb(m, at * V(0, 45, -16), at * V(0, 32, -16), 7, brass)
		Kit.cylinder(m, at * C(0, 32, -16), 3, 9, brass)
		Kit.cylinder(m, at * C(0, 51, -4), 10, 3, brass)
		for i = 0, 1 do
			Kit.limb(
				m,
				at * C(0, 56, -4) * Angles(0, i * math.pi / 2 + 0.4, 0) * V(-9, 0, 0),
				at * C(0, 56, -4) * Angles(0, i * math.pi / 2 + 0.4, 0) * V(9, 0, 0),
				3.6,
				{ color = rgb(216, 60, 52) }
			)
		end
		Props.drop(m, at * C(0, 22, -16), 6)
		Props.drop(m, at * C(0, 11, -16), 4)
	end,
	function(m, at, rng) -- Puddle: lily pads, reeds and a paper boat
		water(m, at * C(0, 0, 0), 46, 0.9)
		water(m, at * C(17, 0, 7), 26, 0.76)
		for _, p in { { -9, 5, 13 }, { 8, 10, 10 }, { 13, -4, 12 } } do
			Kit.cylinder(m, at * C(p[1], 0.5, p[2]), 0.7, p[3], { color = rgb(104, 182, 84) })
		end
		local lily = at * C(-9, 1, 5)
		Kit.ring(lily, 6, 2.6, function(_, spot)
			Kit.egg(m, spot * Angles(0.7, 0, 0), V(3, 1.4, 6), { color = rgb(255, 178, 206) })
		end)
		Kit.ball(m, lily * C(0, 1.6, 0), 3, { color = rgb(255, 214, 90) })
		for i = 0, 4 do
			local reed = at * C(-20 + i * 9, 0, 17 + i % 2 * 5)
			local h = 34 + i * 7 % 13
			Kit.limb(m, reed.Position, reed * V(0, h, 0), 1.2, { color = Props.STEM })
			Kit.egg(m, reed * C(0, h, 0), V(4, 12, 4), { color = rgb(126, 82, 52) })
			Props.blade(m, reed * Angles(0, i, 0), h * 0.7, 3, 0.25, Props.pick(rng, Props.GRASS))
		end
		local boat = at * C(5, 2.6, -8) * Angles(0, 0.6, 0)
		local paper = rgb(255, 250, 240)
		Kit.wedge(m, boat * C(0, 0, 5) * Angles(0, math.pi, math.pi), V(7, 4, 6), { color = paper })
		Kit.wedge(m, boat * C(0, 0, -5) * Angles(0, 0, math.pi), V(7, 4, 6), { color = paper })
		Kit.block(m, boat, V(7, 4, 5), { color = Kit.shade(paper, -0.06) })
		Kit.wedge(m, boat * C(0, 6, 2), V(0.8, 9, 7), { color = rgb(255, 120, 96) })
	end,
	function(m, at) -- Hose: a coil and a brass nozzle
		local green = rgb(58, 172, 92)
		for layer = 0, 2 do
			local r = 18 - layer * 0.8
			local last: Vector3? = nil
			for i = 0, 9 do
				local a = i / 9 * math.pi * 2
				local p = at * V(math.sin(a) * r, 3 + layer * 5, math.cos(a) * r + 4)
				if last then
					Kit.limb(m, last, p, 5.6, { color = Kit.shade(green, layer * 0.1), collide = layer == 0 })
				end
				last = p
			end
		end
		local path = { V(15, 14, -5), V(10, 21, -14), V(0, 22, -17), V(-5, 17, -20) }
		for i = 1, 3 do
			Kit.limb(m, at * path[i], at * path[i + 1], 5.4, { color = Kit.shade(green, 0.2) })
			Kit.ball(m, C(at * path[i]), 5.6, { color = Kit.shade(green, 0.2) })
		end
		Kit.limb(
			m,
			at * V(-3.4, 18.6, -19),
			at * V(-10, 11.5, -23),
			7.4,
			{ color = rgb(236, 186, 78), material = M.Metal }
		)
		stream(m, at * V(-10, 11.5, -23), at * V(-12, 0.8, -31), 2.6)
	end,
	function(m, at) -- Bucket: tin pail, brim full
		for i = 0, 4 do
			Kit.cylinder(m, at * C(0, 3.6 + i * 7, 2), 7.2, 28 + i * 2.6, {
				color = if i == 3 then rgb(232, 92, 78) else rgb(188, 204, 216),
				material = M.Metal,
				collide = true,
			})
		end
		Kit.cylinder(m, at * C(0, 36, 2), 2, 42, STEEL)
		Kit.cylinder(m, at * C(0, 36.7, 2), 1, 37, { color = WATER, reflectance = 0.12 })
		local last: Vector3? = nil
		for i = 0, 6 do
			local a = i / 6 * math.pi
			local p = at * V(math.cos(a) * 21, 35 + math.sin(a) * 11, 2 + math.sin(a) * 20)
			if last then
				Kit.limb(m, last, p, 1.8, STEEL)
			end
			last = p
		end
		stream(m, at * V(-6, 36, -18.4), at * V(-7, 0.8, -26), 2.4)
		Kit.block(m, at * C(9, 38.4, 0), V(7, 4, 7.4), { color = rgb(255, 216, 60) }) -- a bobbing toy
		Kit.block(m, at * C(9, 42.4, -1.8), V(4.6, 4.4, 4.4), { color = rgb(255, 216, 60) })
		Kit.wedge(m, at * C(9, 42.6, -5.4), V(2.6, 1.6, 2.6), { color = rgb(255, 136, 40) })
	end,
	function(m, at) -- Birdbath, with a robin that never moves in on ants
		local stone = { color = rgb(220, 212, 200), material = M.Marble, collide = true }
		Kit.cylinder(m, at * C(0, 2, 2), 4, 24, stone)
		Kit.cylinder(m, at * C(0, 6, 2), 5, 16, stone)
		Kit.cylinder(m, at * C(0, 20, 2), 26, 9, stone)
		Kit.cylinder(m, at * C(0, 32, 2), 5, 22, stone)
		Kit.cylinder(m, at * C(0, 36, 2), 4, 40, stone)
		Kit.cylinder(m, at * C(0, 38.6, 2), 2, 44, stone)
		Kit.cylinder(m, at * C(0, 39.3, 2), 1, 38, { color = WATER, reflectance = 0.12 })
		local bird = at * C(10, 48, 0) * Angles(0, 0.5, 0)
		Kit.block(m, bird * C(0, 0.6, 1), V(10, 10, 14), { color = rgb(128, 104, 88) })
		Kit.block(m, bird * C(0, -1.4, -4.6), V(8.4, 8.6, 5.6), { color = rgb(240, 112, 58) })
		Kit.block(m, bird * C(0, 8.4, -5.4), V(8, 7, 7.4), { color = rgb(136, 110, 92) })
		Kit.wedge(m, bird * C(0, 7.6, -10.8), V(2.4, 1.8, 3.8), { color = rgb(250, 190, 70) })
		Kit.block(m, bird * C(0, 1.4, 12) * Angles(0.3, 0, 0), V(6, 1.2, 11), { color = rgb(98, 78, 66) })
		for _, x in { -1, 1 } do
			Kit.block(
				m,
				bird * C(x * 5.6, 1.4, 2) * Angles(0.2, 0, 0),
				V(1.6, 6.4, 11),
				{ color = rgb(104, 82, 70) }
			)
			Kit.block(
				m,
				bird * C(x * 3.4, 9, -8.4),
				V(1.8, 2, 1.8),
				{ color = rgb(30, 26, 30), shadow = false }
			)
			Kit.block(
				m,
				bird * C(x * 3.5, 9.4, -9.2),
				V(0.8, 0.8, 0.5),
				{ color = rgb(255, 252, 244), shadow = false }
			)
		end
		stream(m, at * V(-10, 38, -17), at * V(-11, 0.8, -25), 2)
	end,
	function(m, at) -- Gutter: the elbow of a downspout
		local paint = { color = rgb(244, 240, 230), collide = true }
		Kit.block(m, at * C(0, 38, 6), V(16, 52, 16), paint)
		for _, y in { 22, 48 } do
			Kit.block(m, at * C(0, y, 6), V(18, 3, 18), { color = rgb(186, 196, 204), material = M.Metal })
		end
		Kit.block(m, at * C(0, 11, -1) * Angles(math.rad(-52), 0, 0), V(16, 24, 15), paint)
		Kit.block(m, at * C(0, 64.6, 6), V(24, 5, 24), { color = rgb(232, 96, 82) })
		Kit.block(
			m,
			at * C(0, 4.9, -9) * Angles(math.rad(-52), 0, 0),
			V(12.6, 1, 11),
			{ color = rgb(52, 60, 70) }
		)
		water(m, at * C(0, 0, -20), 22, 1.2)
		stream(m, at * V(0, 6, -10), at * V(0, 0.8, -19), 8)
		for _, x in { -13, 13 } do
			Kit.egg(
				m,
				at * C(x, 4, 0),
				V(12, 10, 12),
				{ color = rgb(170, 166, 160), material = M.Slate, collide = true }
			)
			Kit.egg(m, at * C(x, 8, 0), V(10, 4, 10), { color = rgb(122, 176, 72), material = M.Grass })
		end
	end,
}

return function(m: Model, index: number, rng: Random)
	Props.disc(m, C(), 0.2, 76, rgb(214, 196, 150), M.Sand)
	Props.disc(m, C(), 0.26, 58, rgb(120, 196, 216), M.Sand)
	water(m, C(), 54, 0.66)
	-- lily pads, one in flower
	for i, p in { { -14, 8, 9 }, { 13, -12, 7 } } do
		Kit.cylinder(
			m,
			C(p[1], 0.32, p[2]),
			0.24 + i * 0.06,
			p[3],
			{ color = if i == 1 then rgb(104, 182, 84) else rgb(128, 200, 92), shadow = false }
		)
	end
	for i = 0, 1 do
		Kit.block(
			m,
			C(-14, 0.9 + i * 0.6, 8) * Angles(0, i * 0.785, 0),
			V(4.4 - i * 1.4, 0.9, 4.4 - i * 1.4),
			{ color = if i == 0 then rgb(255, 178, 206) else rgb(255, 226, 236), shadow = false }
		)
	end

	for _, arc in { { 8, 50, 4 }, { 118, 164, 4 }, { 196, 242, 4 }, { 310, 352, 4 } } do
		for i = 1, arc[3] do
			local d = arc[1] + (arc[2] - arc[1]) * (i - 0.5) / arc[3]
			Props.pebble(m, rim(d, 37), rng, rng:NextNumber(7, 11), rgb(190, 192, 190), true)
		end
	end
	for _, d in { 32, 141, 219, 328 } do
		local foot = rim(d, 46)
		Props.grass(m, foot, rng, 17, 4)
		Props.drop(m, foot * C(0, 0, 5) * C(3, 0, 0), rng:NextNumber(3, 5))
	end
	features[index](m, rim(0, 62) * Angles(0, math.pi, 0), rng)
end
