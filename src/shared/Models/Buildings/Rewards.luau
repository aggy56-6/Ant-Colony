--!strict
-- What only the reward calendar hands out. Both must be recognised from across the yard: a theatre under a peacock's
-- fan, and a waterfall under a rainbow.
local Kit = require(script.Parent.Parent.Kit)
local M = require(script.Parent.Parent.BuildingParts.Military)
local Props = require(script.Parent.Parent.BuildingParts.Props)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb, look, solid, tiny = Kit.rgb, M.look, M.solid, M.tiny
local QUARTER = math.pi / 4
local B: { [string]: M.Builder } = {}

function B.peacock_stage(m, c)
	-- from the middle feather outwards, the spider's own colours
	local feathers = { rgb(44, 150, 255), rgb(38, 214, 196), rgb(255, 202, 52), rgb(255, 82, 74) }
	local cloth = M.cloth(c.colony)
	local boards = look(rgb(206, 148, 92), Enum.Material.WoodPlanks)
	Soil.pad(m, 32, 29)
	-- the stage, two steps up
	Kit.cylinder(m, C(0, 1.2, -1), 2.4, 23, solid(M.barkDark))
	Kit.cylinder(m, C(0, 1.6, -1), 2.4, 21, solid(boards))
	Kit.cylinder(m, C(0, 2.7, -1), 0.5, 9, tiny(look(rgb(64, 62, 140))))
	Kit.block(m, C(0, 2.84, -1) * A(0, QUARTER, 0), V(3.6, 0.5, 3.6), M.glow(rgb(255, 214, 92)))
	-- the back wall and its door
	Kit.block(m, C(0, 7, 7.4), V(17, 12, 6), solid(look(rgb(52, 62, 122), Enum.Material.Fabric)))
	Kit.block(m, C(0, 13.2, 7.4), V(18.4, 1.4, 7.2), M.gold)
	Soil.door(m, C(0, 2.7, 4.2), 6.4, 3, rgb(64, 62, 140), rgb(255, 202, 52))
	for _, x in { -1, 1 } do
		-- curtains drawn aside
		Kit.block(m, C(x * 7, 7.8, 3.9), V(3.6, 10, 1.4), cloth)
		Kit.block(
			m,
			C(x * 5.6, 9.4, 3.7) * A(0, 0, x * 0.32),
			V(2, 6.6, 1.2),
			M.cloth(Kit.shade(c.colony, -0.18))
		)
		Kit.block(m, C(x * 6.9, 5.4, 3.3), V(4.2, 0.8, 1), tiny(M.gold))
		-- lamps at the edge of the stage
		for _, a in { 0.45, 1 } do
			local at = V(math.sin(a) * 10.2 * x, 2.8, -1 - math.cos(a) * 10.2)
			Kit.cylinder(m, C(at + V(0, 0.4, 0)), 0.9, 1.7, tiny(M.gold))
			Kit.ball(m, C(at + V(0, 1.2, 0)), 1.5, M.glow(rgb(255, 236, 160)))
		end
		Soil.pennant(
			m,
			C(x * 13, 0, 0.6) * A(0, if x < 0 then math.pi else 0, 0) * C(-1.4, 0, 0),
			11,
			c.colony
		)
	end
	-- the fan: seven feathers over the roof
	local hub = V(0, 11.6, 9.2)
	for i = -3, 3 do
		local n = math.abs(i)
		local lean = A(0, 0, -i * 0.42)
		local long, back = 15.4 - n * 0.9, n * 0.36
		local feather = C(hub) * lean
		Kit.block(m, feather * C(0, long / 2, back), V(4.9, long, 0.7), look(feathers[n + 1]))
		Kit.block(
			m,
			feather * C(0, long - 0.4, back) * A(0, 0, QUARTER),
			V(3.5, 3.5, 0.62),
			look(feathers[n + 1])
		)
		local eye = feather * C(0, long - 1.6, back - 0.4) * A(0, 0, QUARTER)
		Kit.block(m, eye, V(2.6, 2.6, 0.5), tiny(look(if n == 0 then c.colony else feathers[4 - n])))
		Kit.block(m, eye * C(0, 0, -0.3), V(1.2, 1.2, 0.5), M.glow(rgb(255, 246, 200)))
	end
	M.disc(m, C(hub + V(0, 1.6, -1.6)), 6.4, 1.2, M.gold)
	M.disc(m, C(hub + V(0, 1.6, -2)), 4.8, 1.2, tiny(look(c.colony)))
	Kit.block(m, C(hub + V(0, 1.6, -2.6)) * A(0, 0, QUARTER), V(2.2, 2.2, 0.7), M.glow(rgb(255, 214, 92)))
end

function B.rainbow_falls(m, c)
	local bands = {
		rgb(255, 78, 84),
		rgb(255, 152, 52),
		rgb(255, 220, 70),
		rgb(92, 214, 92),
		rgb(64, 160, 255),
	}
	local rock, dark =
		look(rgb(142, 148, 166), Enum.Material.Slate), look(rgb(108, 114, 136), Enum.Material.Slate)
	local water = rgb(92, 206, 255)
	Soil.pad(m, 26.4, 26.4, rgb(86, 136, 66))
	-- the pool
	Kit.cylinder(m, C(0, 0.7, -2.6), 1.5, 19, solid(dark))
	Kit.cylinder(m, C(0, 1.1, -2.6), 1.5, 16.4, M.glow(rgb(66, 178, 240), "Water"))
	-- the cliff, in blocks
	Kit.block(m, C(0, 5.6, 5.8), V(12, 11.2, 7), solid(rock))
	Kit.block(m, C(-5.6, 3.4, 4.8) * A(0, 0.3, 0), V(6, 6.8, 7), solid(dark))
	Kit.block(m, C(5.7, 4.2, 4.6) * A(0, -0.25, 0), V(5.6, 8.4, 6.6), solid(dark))
	Kit.block(m, C(0, 11.6, 6.4), V(10.6, 1.4, 6.4), look(rgb(112, 186, 78), Enum.Material.Grass))
	Kit.block(m, C(-5.6, 7.1, 5) * A(0, 0.3, 0), V(5.4, 0.9, 6), look(rgb(98, 170, 70), Enum.Material.Grass))
	Kit.block(
		m,
		C(5.7, 8.7, 4.8) * A(0, -0.25, 0),
		V(5, 0.9, 5.6),
		look(rgb(98, 170, 70), Enum.Material.Grass)
	)
	-- the water comes over the edge and falls
	Kit.block(m, C(0, 12.2, 4.4), V(4.4, 0.8, 7), M.glow(water, "Water"))
	Kit.block(m, C(0, 6.8, 1.6), V(4.4, 11.4, 1.4), M.glow(water, "Water"))
	for i, x in { -1, 1 } do
		Kit.block(m, C(x, 7 - i * 0.5, 0.8), V(0.6, 7 + i, 0.4), M.glow(rgb(222, 248, 255), "Water"))
		Kit.ball( -- spray
			m,
			C(x * 2.4, 2.8 + i * 0.1, -1.2),
			2.4,
			look(rgb(236, 250, 255), nil, { transparency = 0.35, shadow = false, name = "Bob" })
		)
	end
	-- the rainbow, from bank to bank over the cliff
	local STEPS, THICK, TALL = 7, 1.3, 1.36
	for n, color in bands do
		local radius = 13.7 - n * THICK
		for i = 1, STEPS do
			local a = math.pi * (i - 0.5) / STEPS
			local at = V(-math.cos(a) * radius, 1 + math.sin(a) * radius * TALL, 10.6)
			local from, to = math.pi * (i - 1) / STEPS, math.pi * i / STEPS
			local dx = -math.cos(to) + math.cos(from)
			local dy = (math.sin(to) - math.sin(from)) * TALL
			Kit.block(
				m,
				C(at) * A(0, 0, math.atan2(dy, dx)),
				V(math.sqrt(dx * dx + dy * dy) * radius * 1.06, THICK * 1.12, 1.4 + n % 2 * 0.3),
				{ color = color, shadow = n == 1 }
			)
		end
	end
	-- a cloud on each bank, and a pot of honey where the rainbow ends
	for _, x in { -1, 1 } do
		Kit.egg(m, C(x * 9.4, 1.9, 9), V(6.4, 4, 5.4), tiny(look(rgb(250, 252, 255))))
	end
	Kit.cylinder(m, C(6.2, 1.9, -9.8), 2.8, 3.8, solid(look(rgb(196, 98, 62))))
	Kit.cylinder(m, C(6.2, 3.3, -9.8), 0.7, 3.2, M.glow(rgb(255, 196, 56)))
	for i, p in { V(-6.8, 0.4, -10.2), V(10.8, 0.4, -0.6) } do
		local petal = ({ rgb(255, 120, 170), rgb(255, 214, 84) })[i]
		Kit.cylinder(m, C(p + V(0, 0.9, 0)), 1.9, 0.4, tiny(look(Props.green)))
		Kit.block(m, C(p + V(0, 2, 0)) * A(0, i, 0), V(2, 0.5, 2), tiny(look(petal)))
	end
	Soil.pennant(m, C(-3.8, 12, 4.6), 6, c.colony)
end

return B
