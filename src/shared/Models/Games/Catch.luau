--!strict
-- The clearing of Leaf Catch, seen from the front: grass, a great branch above from which everything falls, and the nest
-- behind. Also the basket on the ant's back and the things that fall.
local Kit = require(script.Parent.Parent.Kit)
local Props = require(script.Parent.Parent.World.Props)
local V, C, rgb = Vector3.new, CFrame.new, Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local Catch = {}

function Catch.land(half: number, top: number): Model
	local m = Kit.model("Land")
	local rng = Kit.random("catch")
	local fine = Props.fine(m)
	local LAWN = rgb(120, 186, 72)
	Kit.block(m, C(0, -1, -20), V(190, 2, 90), { color = LAWN, material = M.Grass, shadow = false })
	-- the strip she runs on is plain, so that shadows show
	Kit.block(m, C(0, 0.02, 0), V(half * 2 + 9, 0.12, 9), {
		color = rgb(224, 188, 132),
		material = M.Sand,
		shadow = false,
	})
	for side = -1, 1, 2 do
		Props.mushroom(m, C(side * (half + 9), 0, -3), 8, rgb(226, 66, 58), true)
		Props.mushroom(m, C(side * (half + 14), 0, 1), 5, rgb(240, 150, 50), true)
		Props.grass(m, C(side * (half + 18), 0, -8), rng, 20, 7)
		Props.grass(m, C(side * (half + 26), 0, -14), rng, 28, 7)
		Props.daisy(m, C(side * (half + 13), 0, -14), rng, 19, rgb(255, 255, 250))
	end
	-- the nest: a mound with a warm door
	for i = 0, 4 do
		local wide = 34 - i * 6.2
		Props.tier(m, C(0, i * 3, -36), 3.4, wide, {
			color = Kit.shade(rgb(176, 122, 76), i % 2 * 0.06),
			material = M.Ground,
		})
	end
	Kit.block(m, C(0, 3.4, -18.6), V(9, 7.6, 2.4), { color = rgb(66, 40, 34), shadow = false })
	Kit.block(m, C(0, 3, -17.6), V(6, 6, 1), {
		color = rgb(255, 190, 96),
		material = M.Neon,
		shadow = false,
	})
	for i = 0, 9 do
		Props.bloom(
			fine,
			C(-27 + i * 6, 0, -9 - i % 3 * 1.4),
			2.4,
			if i % 2 == 0 then rgb(255, 130, 170) else rgb(255, 240, 120)
		)
	end
	for i = 0, 11 do
		Props.pebble(fine, C(-half - 3 + i * (half * 2 + 6) / 11, 0, 5.4), rng, rng:NextNumber(1, 1.8), nil)
	end
	-- hills far away
	for i = 0, 6 do
		Kit.block(m, C(-108 + i * 36, 4 + i % 3 * 3, -58), V(40, 26 + i % 2 * 6, 10), {
			color = Kit.shade(rgb(78, 144, 60), i % 3 * 0.05),
			material = M.Grass,
			shadow = false,
		})
	end
	-- the branch, with its leaves
	Props.twig(m, V(-half - 24, top + 1, -6), V(half + 24, top + 3, -6), 3.4)
	for i = 0, 13 do
		local x = -half - 16 + i * (half * 2 + 32) / 13
		Props.leaf(
			m,
			C(x, top - 1 + i % 3 * 1.6, -2 + i % 2 * 2) * Angles(1.1, i * 0.35 - 2, 0.3),
			10,
			if i % 4 == 0 then rgb(250, 176, 60) else Kit.shade(rgb(88, 170, 60), i % 3 * 0.08)
		)
	end
	return m
end

-- What she carries over her head: a bowl of a leaf, wide enough to show what it catches.
function Catch.basket(reach: number): Model
	local m = Kit.model("Basket")
	local wide = reach * 2 - 0.6
	Kit.block(m, C(0, -0.2, 0), V(wide * 0.8, 0.5, 4), { color = rgb(206, 156, 86), material = M.Wood })
	for side = -1, 1, 2 do
		Kit.block(m, C(side * wide * 0.44, 0.7, 0) * Angles(0, 0, side * -0.35), V(0.5, 1.9, 4.2), {
			color = rgb(228, 180, 104),
			material = M.Wood,
		})
		Kit.block(m, C(0, 0.6, side * 2) * Angles(side * 0.2, 0, 0), V(wide * 0.86, 1.6, 0.45), {
			color = rgb(218, 168, 94),
			material = M.Wood,
		})
	end
	return m
end

local function shape(kind: string): Model
	local m = Kit.model(kind)
	if kind == "seed" then
		Kit.block(m, C(0, -0.2, 0), V(1.7, 2, 1.5), { color = rgb(240, 146, 50) })
		Kit.block(m, C(0, 1, 0), V(1.1, 0.8, 1), { color = rgb(250, 210, 140), shadow = false })
		Kit.block(m, C(0, 0, 0.8), V(0.5, 1.4, 0.2), { color = rgb(250, 210, 140), shadow = false })
	elseif kind == "leaf" then
		Props.leaf(m, Angles(math.pi / 2, 0, 0), 4.6, rgb(96, 214, 60))
	elseif kind == "gold" then
		Kit.block(m, C(), V(2.1, 2.1, 2.1), { color = rgb(255, 200, 40), material = M.Neon, shadow = false })
		Kit.block(m, Angles(0.6, 0.6, 0), V(2.5, 2.5, 2.5), {
			color = rgb(255, 238, 150),
			material = M.Glass,
			transparency = 0.6,
			shadow = false,
		})
	else -- a raindrop, with a frown so that nobody takes it for a treat
		Kit.ball(m, C(0, -0.3, 0), 2.7, { color = rgb(50, 130, 246), shadow = false })
		Kit.block(m, C(0, 1.2, 0) * Angles(0, 0, math.pi / 4), V(1.5, 1.5, 1.5), {
			color = rgb(50, 130, 246),
			shadow = false,
		})
		for side = -1, 1, 2 do
			Kit.block(
				m,
				C(side * 0.5, -0.1, 1.25),
				V(0.4, 0.55, 0.3),
				{ color = rgb(20, 24, 60), shadow = false }
			)
			Kit.block(m, C(side * 0.5, 0.45, 1.28) * Angles(0, 0, side * 0.5), V(0.8, 0.22, 0.3), {
				color = rgb(20, 24, 60),
				shadow = false,
			})
		end
	end
	return m
end

-- Something that falls; it turns round its middle.
function Catch.thing(kind: string): Model
	local m = shape(kind)
	m:ScaleTo(1.35)
	return m
end

-- Where something will land: a dark spot, blue for rain.
function Catch.shadow(rain: boolean): Part
	return Kit.cylinder(Kit.model("Spot"), C(), 0.1, 1, {
		color = if rain then rgb(40, 100, 220) else rgb(70, 50, 40),
		transparency = 0.45,
		shadow = false,
	})
end
return Catch
