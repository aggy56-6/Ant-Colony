--!strict
-- What only prestige gives (Config/Rebirths): coal and gold, embers and starlight. Every one must be known by its
-- outline from across the yard and never stand quite still: a lily that breathes, a sun in turning hoops, a star that
-- fell into a well, a creature of coal on its rock, an egg that never stops hatching, a dark sun, and a floating crown.
local Kit = require(script.Parent.Parent.Kit)
local M = require(script.Parent.Parent.BuildingParts.Military)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb, look, solid, tiny, glow = Kit.rgb, M.look, M.solid, M.tiny, M.glow
local PI, QUARTER = math.pi, math.pi / 4
local B: { [string]: M.Builder } = {}

local EMBER, FLAME, GLINT = rgb(255, 88, 18), rgb(255, 156, 30), rgb(255, 226, 120)
local coal, soot = look(rgb(58, 48, 54), Enum.Material.Slate), look(rgb(92, 78, 82), Enum.Material.Slate)
local ash = rgb(84, 68, 66)

-- Lets pieces move as one: `name` is the way BuildingView moves them, `hinge` the frame they turn about.
local function move(name: string, hinge: CFrame, parts: { BasePart })
	for _, part in parts do
		part.Name = name
		part.PivotOffset = part.CFrame:Inverse() * hinge
	end
end
-- A hoop of straight bars in the frame's XY plane.
local function hoop(
	m: Model,
	cf: CFrame,
	radius: number,
	bars: number,
	thick: number,
	l: Kit.Look
): { BasePart }
	local parts: { BasePart } = {}
	local long = 2 * radius * math.tan(PI / bars) + thick * 0.24
	for i = 0, bars - 1 do
		table.insert(
			parts,
			Kit.block(m, cf * A(0, 0, i / bars * 2 * PI) * C(0, radius, 0), V(long, thick, thick * 1.25), l)
		)
	end
	return parts
end

function B.ember_garden(m, c)
	local red, orange = look(rgb(232, 62, 34)), look(rgb(255, 128, 38))
	local leaf = look(rgb(112, 34, 50))
	Soil.pad(m, 26.4, 26.4, ash)
	Kit.cylinder(m, C(0, 0.9, 0), 1.8, 19, solid(coal))
	for i = 0, 4 do -- the ground is still hot
		local cf = A(0, (i + 0.5) / 5 * 2 * PI + PI, 0)
		Kit.block(m, cf * C(0, 1.62, -6.6), V(0.8, 0.6, 5), glow(EMBER))
	end
	Kit.block(m, C(0, 2.9, 0) * A(0, QUARTER, 0), V(6.6, 2.6, 6.6), coal)
	-- a petal grows out of the calyx: `lean` outwards from upright. It opens and shuts about its foot
	local function petal(
		angle: number,
		out: number,
		lean: number,
		wide: number,
		long: number,
		l: Kit.Look,
		tip: Kit.Look,
		rib: boolean
	)
		local foot = C(0, 3.8, 0) * A(0, angle, 0) * C(0, 0, -out) * A(-lean, 0, 0)
		local curl = foot * C(0, long, 0) * A(-0.5, 0, 0)
		local parts: { BasePart } = {
			Kit.block(m, foot * C(0, long / 2, 0), V(wide, long + 0.4, 1), l),
			Kit.block(m, curl * A(0, 0, QUARTER), V(wide * 0.71, wide * 0.71, 0.86), tip),
		}
		if rib then
			table.insert(
				parts,
				Kit.block(m, foot * C(0, long * 0.48, 0.42), V(wide * 0.2, long * 0.9, 0.5), glow(FLAME))
			)
		end
		move("Flap", foot * A(0, PI / 2, 0), parts)
	end
	for i = 0, 3 do
		petal(QUARTER + i * PI / 2, 2.8, 0.92, 6, 7.4, red, orange, true)
		petal(i * PI / 2, 1.9, 0.42, 4.6, 6.8, orange, look(rgb(255, 190, 60)), false)
		-- dark leaves under it
		Kit.block(
			m,
			A(0, i * PI / 2 + QUARTER * 0.4, 0) * C(0, 2.5, -6.4) * A(0.12, 0, 0),
			V(3, 0.7, 7),
			leaf
		)
	end
	local heart = Kit.block(m, C(0, 8.6, 0) * A(QUARTER, 0, QUARTER), V(3.6, 3.6, 3.6), glow(GLINT, "Spin"))
	Kit.light(heart, FLAME, 40, 1.8)
	Kit.cylinder(m, C(0, 5.6, 0), 4, 1.4, glow(EMBER))
	for i, p in { V(2.6, 12, -2), V(-3, 13.4, 1.4), V(0.8, 14.8, 2.8) } do -- sparks
		Kit.block(
			m,
			C(p) * A(QUARTER, i, QUARTER),
			V(1, 1, 1),
			look(FLAME, Enum.Material.Neon, { transparency = 0.2, shadow = false, name = "Bob" })
		)
	end
	Soil.door(m, C(0, 0, -10.6), 4, 6, coal.color :: Color3, c.colony)
	for _, x in { -1, 1 } do
		Soil.pennant(m, C(x * 5, 0, -9.6) * A(0, if x < 0 then PI else 0, 0), 9, c.colony, 1.3)
	end
end

function B.sunheart_forge(m, c)
	local stone, brick = look(rgb(150, 108, 92), Enum.Material.Slate), look(rgb(186, 96, 62))
	local bronze = look(rgb(206, 124, 58), Enum.Material.Metal)
	Soil.pad(m, 29.4, 29.4, rgb(122, 84, 60))
	for i = 0, 1 do -- eight-sided steps
		Kit.block(m, C(0, 1.2 + i * 0.3, 0) * A(0, i * QUARTER, 0), V(20, 2.4, 20), solid(stone))
		Kit.block(
			m,
			C(0, 3.6 + i * 0.3, 0) * A(0, i * QUARTER, 0),
			V(11.4, 3, 11.4),
			Kit.studded(solid(brick))
		)
	end
	Kit.cylinder(m, C(0, 5.6, 0), 1.2, 9.6, M.gold)
	Kit.cylinder(m, C(0, 5.9, 0), 1.2, 8, glow(EMBER))
	-- the small sun, fed by a column of light
	local at = V(0, 18.6, 0)
	Kit.cylinder(
		m,
		C(0, 11.4, 0),
		11,
		1.8,
		look(FLAME, Enum.Material.Neon, { transparency = 0.35, shadow = false })
	)
	local sun = Kit.block(m, C(at) * A(QUARTER, 0.3, QUARTER), V(6.6, 6.6, 6.6), glow(FLAME, "Spin"))
	Kit.light(sun, FLAME, 52, 2.2)
	Kit.block(m, C(at) * A(0.4, 0, 0.5), V(6.2, 6.2, 6.2), glow(GLINT, "Spin"))
	-- two hoops of gold turn round it, one upright and one askew
	local great = hoop(m, C(at), 11, 12, 1.5, M.gold)
	for _, x in { -1, 1 } do
		table.insert(
			great,
			Kit.block(m, C(at + V(x * 11, 0, 0)) * A(QUARTER, 0, QUARTER), V(2.3, 2.3, 2.3), glow(EMBER))
		)
	end
	move("Orbit", C(at), great)
	move("Orbit", C(at), hoop(m, C(at) * A(PI / 2 - 0.42, 0, 0), 7.8, 10, 1.1, bronze))
	-- hammers beat the light into shape
	for _, x in { -1, 1 } do
		local anvil, hinge = V(x * 6.4, 0, -8.6), V(x * 12, 7, -8.6)
		Kit.block(m, C(hinge.X, 3.8, hinge.Z), V(1.7, 7.6, 1.9), solid(soot))
		Kit.cylinder(m, C(hinge) * A(PI / 2, 0, 0), 2.6, 1.5, tiny(M.gold))
		Kit.block(m, C(anvil + V(0, 3.4, 0)), V(3.4, 1.9, 2.8), solid(coal))
		Kit.block(m, C(anvil + V(0, 4.6, 0)), V(2.4, 0.7, 1.5), glow(FLAME))
		move("Strike", C(hinge) * A(0, if x < 0 then 0 else PI, 0), {
			M.bar(m, hinge, V(anvil.X, 7, anvil.Z), 0.8, M.twig),
			Kit.block(m, C(anvil.X, 6.5, anvil.Z), V(2.4, 3, 2.6), soot),
			Kit.block(m, C(anvil.X, 6.7, anvil.Z), V(2.6, 0.9, 2.8), tiny(M.gold)),
		})
		M.standard(m, C(x * 10.6, 0, 8.4) * A(0, x * -0.4, 0), 13, 3.6, 7, c.colony)
	end
	Soil.door(m, C(0, 0, -12.4), 4, 4, stone.color :: Color3, c.colony)
end

function B.starfall_well(m, c)
	local navy, dusk =
		look(rgb(66, 72, 138), Enum.Material.Slate), look(rgb(94, 100, 176), Enum.Material.Slate)
	local sky, violet, pale = rgb(38, 52, 190), rgb(150, 96, 255), rgb(168, 214, 255)
	Soil.pad(m, 29.4, 29.4, rgb(74, 72, 108))
	Kit.cylinder(m, C(0, 0.8, 0), 1.6, 23.4, solid(look(rgb(52, 54, 104), Enum.Material.Slate)))
	-- the wall, knocked about by the fall
	for i = 0, 9 do
		local tall = 5 + (i * 7 % 4) * 0.7
		local own = i == 3 or i == 7
		Kit.block(
			m,
			A(0, i / 10 * 2 * PI + PI, 0) * C(0, 0.6 + tall / 2, -8.6) * A(0, 0, (i % 3 - 1) * 0.05),
			V(5.3, tall, 2.6 + i % 2 * 0.3),
			if own then solid(look(c.colony)) elseif i % 2 == 0 then solid(navy) else solid(dusk)
		)
	end
	-- the night inside it, with an arm of stars that turns
	Kit.cylinder(m, C(0, 2.7, 0), 3, 15.6, glow(sky, "Water"))
	local arms: { BasePart } = {}
	for i = 0, 3 do
		local cf = A(0, i * PI / 2, 0)
		table.insert(
			arms,
			Kit.block(m, cf * C(1.4, 4.2, -2.6) * A(0, -0.5, 0), V(1.5, 0.5, 4.4), glow(violet))
		)
		table.insert(arms, Kit.block(m, cf * C(3.7, 4.2, -5) * A(0, -1.1, 0), V(1, 0.4, 3), glow(pale)))
	end
	move("Orbit", C(0, 4.2, 0), arms)
	-- the star
	local at = C(0, 15.4, 0)
	local star: { BasePart } = { Kit.block(m, at * A(0, 0, QUARTER), V(4.4, 4.4, 2.6), glow(GLINT)) }
	for i = 0, 4 do
		local ray = at * A(0, 0, i / 5 * 2 * PI)
		table.insert(
			star,
			Kit.block(m, ray * C(0, 3, 0), V(2.9, 3.4, 2), look(rgb(255, 200, 70), Enum.Material.Neon))
		)
		table.insert(
			star,
			Kit.block(m, ray * C(0, 4.9, 0) * A(0, 0, QUARTER), V(1.95, 1.95, 1.5), glow(GLINT))
		)
	end
	Kit.light(star[1], GLINT, 46, 2)
	move("Orbit", at, star)
	-- the way it came
	local trail =
		{ V(1.6, 19.6, 1.4), V(4.6, 24.6, 3.2), V(8, 28.8, 5), V(11.4, 32, 6.8), V(14.6, 34.2, 8.4) }
	local tones = { GLINT, pale, rgb(110, 150, 255), violet }
	local tail: { BasePart } = {}
	for i, color in tones do
		local a, b = trail[i], trail[i + 1]
		local reach = (b - a).Unit * 0.5
		table.insert(tail, M.bar(m, a - reach, b + reach, 3.7 - i * 0.7, glow(color)))
	end
	move("Float", at, tail)
	-- what broke off keeps circling
	for i, p in { V(10.6, 9, 0), V(-7, 12.4, 7.4), V(-6.4, 8.2, -8) } do
		local s = 1.9 - i * 0.25
		move("Orbit", C(0, p.Y, 0), {
			Kit.block(m, C(p) * A(QUARTER, i, QUARTER), V(s, s, s), glow(if i == 2 then pale else GLINT)),
		})
	end
	local shard = look(pale, nil, { reflectance = 0.15, transparency = 0.05 })
	for i, p in { V(-11, 0, 6.6), V(-8.6, 0, 10), V(11.4, 0, 5.4), V(9.4, 0, 9.2) } do
		local tall = 7.4 - i % 2 * 2.6
		local cf = C(p) * A(0.12, i * 1.3, (if p.X > 0 then -1 else 1) * 0.16)
		Kit.block(m, cf * C(0, tall / 2, 0), V(2.1, tall, 2.1), shard)
		Kit.block(
			m,
			cf * C(0, tall, 0) * A(QUARTER, 0, QUARTER),
			V(1.5, 1.5, 1.5),
			tiny(look(rgb(226, 242, 255)))
		)
	end
	Soil.door(m, C(0, 0, -12.6), 4, 4, navy.color :: Color3, c.colony)
	for _, x in { -1, 1 } do
		Soil.pennant(m, C(x * 5, 0, -12) * A(0, if x < 0 then PI else 0, 0), 10, c.colony, 1.4)
	end
end

function B.ashwing_roost(m, c)
	Soil.pad(m, 26.4, 26.4, ash)
	-- its rock, and its own chest on top
	Kit.block(m, C(0, 2.8, 1.6) * A(0, 0.12, 0), V(16, 5.6, 14), solid(soot))
	Kit.block(m, C(0, 7.6, 2) * A(0, QUARTER, 0), V(9.4, 5, 9.4), solid(coal))
	Kit.block(m, C(0, 12.8, 1.8), V(8, 8, 7.4), coal)
	Kit.block(m, C(0, 12.4, -1.7), V(5.4, 5.6, 1.2), soot)
	Kit.block(m, C(0, 12.6, -2.2) * A(0, 0, QUARTER), V(2.6, 2.6, 0.7), glow(FLAME))
	Kit.block(m, C(0, 16.2, 1.8), V(8.6, 1.3, 8), look(c.colony))
	-- it looks down at whoever comes to the door
	local head = C(0, 19.2, -1) * A(-0.14, 0, 0)
	Kit.block(m, head, V(6.6, 5, 5.8), coal)
	Kit.block(m, head * C(0, -1.6, -3), V(3.2, 1.7, 1.8), soot)
	for _, x in { -1, 1 } do
		Kit.block(m, head * C(x * 2, 0.5, -2.8) * A(0, 0, x * 0.32), V(2.1, 1.3, 0.8), glow(FLAME))
		M.claw(
			m,
			{ (head * C(x * 2.2, 2, 0.6)).Position, V(x * 4.4, 25, 2), V(x * 3.6, 28, 5.4) },
			1.6,
			soot,
			glow(EMBER)
		)
		-- wings: an arm of coal, and feathers that burn at the ends
		local root, elbow = V(x * 3.2, 14.6, 3.6), V(x * 12, 24, 4.4)
		local parts: { BasePart } = { M.bar(m, root, elbow, 1.9, soot) }
		for i, long in { 6.4, 8.6, 10.2 } do
			local from = root:Lerp(elbow, 0.2 + i * 0.25)
			local lie = C(from + V(0, 0.2, 0.3 + i * 0.34)) * A(0, 0, x * (0.05 + i * 0.07))
			table.insert(
				parts,
				Kit.block(m, lie * C(0, -long / 2, 0), V(3.3, long, 0.8), if i == 2 then soot else coal)
			)
			table.insert(
				parts,
				Kit.block(
					m,
					lie * C(0, -long, 0) * A(0, 0, QUARTER),
					V(2.33, 2.33, 1),
					glow(if i == 1 then FLAME else EMBER)
				)
			)
		end
		move("Flap", C(root) * A(0, if x < 0 then PI else 0, 0), parts)
		-- glowing seams in the rock
		Kit.block(m, C(x * 5.6, 3.6, -5.5) * A(0, 0.12, x * 0.5), V(0.7, 3.4, 0.8), glow(EMBER))
	end
	for i, p in { V(-1.6, 23.4, 2), V(2, 24.4, 3) } do
		Kit.ball(
			m,
			C(p),
			2.2 - i * 0.3,
			look(rgb(116, 100, 104), nil, { transparency = 0.4, shadow = false, name = "Bob" })
		)
	end
	Soil.door(m, C(0, 0, -7.2), 4.4, 4, coal.color :: Color3, c.colony)
	Kit.block(m, C(0, 0.6, -9.8), V(6, 1, 3), solid(coal))
	M.banner(m, C(-9.4, 8.4, -6.6) * A(0, 0.3, 0), 2.6, 6, c.colony)
	Kit.cylinder(m, C(-9.4, 4.6, -6.3), 9.2, 0.6, M.barkDark)
end

function B.phoenix_nest(m, c)
	local red, wine = look(rgb(226, 58, 44)), look(rgb(150, 34, 52))
	local rock = look(rgb(134, 74, 66), Enum.Material.Slate)
	local straw = { look(rgb(214, 150, 66), Enum.Material.Wood), look(rgb(164, 100, 52), Enum.Material.Wood) }
	Soil.pad(m, 29.4, 29.4, rgb(112, 72, 56))
	Kit.block(m, C(0, 2.4, 0), V(15, 4.8, 15), solid(rock))
	Kit.block(
		m,
		C(0, 6.8, 0) * A(0, QUARTER, 0),
		V(9.4, 6.6, 9.4),
		solid(look(rgb(168, 92, 70), Enum.Material.Slate))
	)
	-- four golden talons hold the nest
	for i = 0, 3 do
		local a = A(0, QUARTER + i * PI / 2, 0)
		local function on(r: number, y: number): Vector3
			return (a * C(0, y, -r)).Position
		end
		M.claw(m, { on(13.4, 0.2), on(14.2, 7), on(11.8, 13), on(9.4, 16.4) }, 2.4, M.gold)
	end
	-- woven from whatever burns well
	for i = 0, 9 do
		Kit.block(
			m,
			C(0, 11.6 + i % 2 * 0.9, 0)
				* A(0, i / 10 * 2 * PI, 0)
				* C(0, 0, -7.7)
				* A(-0.4, 0, (i % 2 * 2 - 1) * 0.16),
			V(6.6, 2.5, 2),
			straw[i % 2 + 1]
		)
	end
	Kit.cylinder(m, C(0, 11, 0), 2.4, 13.4, wine)
	-- the egg: a cup with a broken rim, the lid that hovers over it, and what is inside
	Kit.block(m, C(0, 14.6, 0), V(8, 5, 8), red)
	Kit.block(m, C(0, 14.2, 0) * A(0, QUARTER, 0), V(7.4, 4.6, 7.4), red)
	for i = 0, 3 do
		local a = A(0, i * PI / 2, 0)
		Kit.block(m, a * C(i % 2 * 1.4 - 0.7, 17.1, -3.5) * A(0, 0, QUARTER), V(3.1, 3.1, 0.9), red)
	end
	local fire = Kit.block(m, C(0, 18.4, 0) * A(QUARTER, 0, QUARTER), V(4.2, 4.2, 4.2), glow(GLINT, "Spin"))
	Kit.light(fire, FLAME, 50, 2.2)
	move("Float", C(0, 22, 0), {
		Kit.block(m, C(0, 22.6, 0) * A(0.06, 0, 0.12), V(7, 3, 7), red),
		Kit.block(m, C(0, 22.4, 0) * A(0.06, QUARTER, 0.12), V(6.4, 2.6, 6.4), wine),
		Kit.block(m, C(-0.2, 24.8, 0.1) * A(0.06, 0, 0.12), V(4.6, 2, 4.6), red),
		Kit.block(m, C(0.1, 22.7, -3.5) * A(0.06, 0, 0.12) * A(0, 0, QUARTER), V(1.7, 1.7, 0.5), glow(GLINT)),
	})
	-- flames that lick round it
	for i = 0, 5 do
		local a = A(0, (i + 0.5) / 6 * 2 * PI, 0)
		local tall = if i % 2 == 0 then 6.4 else 4.8
		Kit.block(
			m,
			a * C(0, 13 + tall / 2, -5.9) * A(0.12, QUARTER, 0.08),
			V(1.5, tall, 1.5),
			glow(if i % 2 == 0 then EMBER else FLAME, "Bob")
		)
	end
	-- plumes hang over the rim, the owner's between the bird's
	for i, x in { -5.6, 5.6 } do
		local top = C(x, 12.4, -8.6) * A(-0.1, 0, 0)
		move("Hang", top, {
			Kit.block(m, top * C(0, -4, 0), V(3, 8, 0.6), M.cloth(c.colony)),
			Kit.block(
				m,
				top * C(0, -8, 0) * A(0, 0, QUARTER),
				V(2.1, 2.1, 0.8),
				glow(if i == 1 then EMBER else FLAME)
			),
		})
	end
	Soil.door(m, C(0, 0, -8), 5, 4, rock.color :: Color3, c.colony)
	for _, x in { -1, 1 } do
		Kit.cylinder(m, C(x * 5, 1.8, -10.6), 3.6, 1.6, M.gold)
		Kit.block(m, C(x * 5, 4.6, -10.6) * A(QUARTER, 0, QUARTER), V(1.7, 1.7, 1.7), glow(EMBER))
	end
end

function B.umbra_gate(m, c)
	local night, steel = look(rgb(40, 34, 54)), look(rgb(74, 66, 100), Enum.Material.Slate)
	local shine = look(rgb(52, 44, 72), nil, { reflectance = 0.12 })
	Soil.pad(m, 35.6, 35.6, rgb(70, 60, 84), true)
	Kit.block(m, C(0, 1, 0.4), V(33, 2, 31), Kit.studded(solid(steel)))
	Kit.block(m, C(0, 2.9, 2.4), V(26, 2.4, 21), Kit.studded(solid(look(rgb(94, 84, 122)))))
	Kit.block(m, C(0, 9, 4.6), V(17, 10.4, 10), solid(shine))
	Kit.block(m, C(0, 13.8, 4.6), V(19, 1.6, 11.4), M.gold)
	-- the dark sun, and its rays that never stop turning
	local at = C(0, 24.4, 3.6)
	M.disc(m, at * C(0, 0, 0.5), 25, 1.6, glow(FLAME))
	M.disc(m, at * C(0, 0, 0.1), 22.4, 2.6, look(rgb(16, 12, 24)))
	local rays: { BasePart } = {}
	for i = 0, 11 do
		local long = if i % 2 == 0 then 5.6 else 3.4
		local ray = at * A(0, 0, i / 12 * 2 * PI) * C(0, 12, 0.6)
		table.insert(
			rays,
			Kit.block(
				m,
				ray * C(0, long / 2, 0),
				V(1.9, long, 0.9),
				glow(if i % 2 == 0 then EMBER else FLAME)
			)
		)
		if i % 2 == 0 then
			table.insert(
				rays,
				Kit.block(m, ray * C(0, long, 0) * A(0, 0, QUARTER), V(1.34, 1.34, 0.7), glow(GLINT))
			)
		end
	end
	move("Orbit", at * A(PI / 2, 0, 0), rays)
	-- one spark of daylight on its rim
	local spark = at * A(0, 0, -0.75) * C(0, 11.6, -1.7)
	local diamond = Kit.block(m, spark * A(0, 0, QUARTER), V(3, 3, 1), glow(rgb(255, 246, 214)))
	Kit.light(diamond, FLAME, 56, 2)
	Kit.block(m, spark, V(8.4, 0.7, 0.6), glow(GLINT))
	Kit.block(m, spark, V(0.7, 8.4, 0.5), glow(GLINT))
	-- two horns of obsidian carry it
	for _, x in { -1, 1 } do
		M.claw(
			m,
			{ V(x * 13, 1.6, 5), V(x * 15.4, 13, 5.4), V(x * 14.6, 25, 5), V(x * 10, 35.4, 4.4) },
			4.6,
			shine,
			M.gold
		)
		Kit.block(m, C(x * 13.4, 3.4, 5) * A(0, QUARTER, 0), V(6, 3.6, 6), solid(steel))
		-- the watch: two stone knights with crescents, the slits of their helmets alight
		local guard = C(x * 10.6, 2, -10.2) * A(0, x * -0.18, 0)
		Kit.block(m, guard * C(0, 1, 0) * A(0, QUARTER, 0), V(5, 2, 5), steel)
		Kit.block(m, guard * C(0, 4.8, 0), V(4.4, 5.8, 3.4), solid(night))
		Kit.block(m, guard * C(0, 7.2, 0), V(6, 1.3, 4), M.gold)
		Kit.block(m, guard * C(0, 9.5, -0.2), V(3.3, 3.5, 3.3), night)
		Kit.block(m, guard * C(0, 9.7, -1.75), V(2.6, 0.7, 0.5), glow(FLAME))
		Kit.block(m, guard * C(0, 11.7, 0.2), V(0.8, 1.7, 4), look(c.colony))
		M.claw(m, {
			(guard * C(x * 3, 3, -2.2)).Position,
			(guard * C(x * 4.4, 8, -2.8)).Position,
			(guard * C(x * 3.4, 12.4, -3.4)).Position,
			(guard * C(x * 0.6, 14.6, -3.8)).Position,
		}, 1.1, M.gold, glow(GLINT))
		M.banner(m, C(x * 6.4, 12.8, -0.9), 3.6, 8, c.colony)
	end
	-- splinters of night drift round the horns
	for i, p in { V(-15.6, 31, 0), V(16, 29.4, -1), V(-13.4, 37, 4), V(13, 39, 2) } do
		local s = 2.3 - i % 3 * 0.4
		Kit.block(
			m,
			C(p) * A(QUARTER, i, QUARTER),
			V(s, s, s),
			look(rgb(92, 70, 150), nil, { name = "Bob", reflectance = 0.15 })
		)
	end
	Soil.door(m, C(0, 4, -0.5), 7, 4, night.color :: Color3, M.gold.color :: Color3)
	Kit.block(m, C(0, 1.3, -14.4), V(10, 1.6, 5.6), solid(steel))
	Kit.block(m, C(0, 2.9, -10), V(8, 2, 5.6), solid(look(rgb(94, 84, 122))))
	Kit.block(m, C(0, 4.14, -4.4), V(5.4, 0.3, 7), tiny(M.cloth(c.colony)))
end

function B.eternal_crown(m, c)
	local marble, vein =
		look(rgb(244, 238, 226), Enum.Material.Marble), look(rgb(216, 204, 190), Enum.Material.Marble)
	-- a colour for each life
	local jewels = {
		rgb(255, 72, 72),
		rgb(255, 130, 40),
		rgb(255, 206, 50),
		rgb(150, 226, 60),
		rgb(50, 210, 120),
		rgb(50, 214, 220),
		rgb(60, 140, 255),
		rgb(120, 90, 255),
		rgb(206, 90, 255),
		rgb(255, 96, 176),
	}
	Kit.cylinder(m, C(0, 0.9, 0), 1.8, 28, solid(vein))
	Kit.cylinder(m, C(0, 2.4, 0), 1.6, 22, solid(marble))
	Kit.cylinder(m, C(0, 3.3, 0), 0.7, 19, M.gold)
	Kit.block(m, C(0, 5.4, 0) * A(0, QUARTER, 0), V(10, 4.4, 10), solid(marble))
	Kit.block(m, C(0, 5.3, 0), V(9.4, 4.2, 9.4), solid(vein))
	Kit.block(m, C(0, 8, 0) * A(0, QUARTER, 0), V(10.8, 1.2, 10.8), M.gold)
	-- a cushion in the owner's colour
	Kit.block(m, C(0, 9.6, 0), V(9.6, 2.2, 9.6), M.cloth(c.colony))
	Kit.block(m, C(0, 9.8, 0) * A(0, QUARTER, 0), V(8.4, 2.2, 8.4), M.cloth(Kit.shade(c.colony, -0.15)))
	-- the crown
	local at = C(0, 14.6, 0)
	local crown = hoop(m, at * A(PI / 2, 0, 0), 8, 10, 1.5, M.gold)
	for i, color in jewels do
		local cf = at * A(0, i / 10 * 2 * PI, 0) * C(0, 0, -8) * A(-0.12, 0, 0)
		local tall = if i % 2 == 0 then 7 else 4.8
		table.insert(crown, Kit.block(m, cf * C(0, tall / 2, 0), V(3, tall, 1.1), M.gold))
		table.insert(
			crown,
			Kit.block(m, cf * C(0, tall + 0.5, 0) * A(QUARTER, 0, QUARTER), V(2.1, 2.1, 2.1), glow(color))
		)
		table.insert(
			crown,
			Kit.block(
				m,
				cf * C(0, 1.4, -0.4) * A(0, 0, QUARTER),
				V(1.5, 1.5, 0.9),
				tiny(look(color, nil, { reflectance = 0.2 }))
			)
		)
	end
	move("Orbit", at, crown)
	-- the flame of all those lives burns inside
	local soul = Kit.block(m, C(0, 17, 0) * A(QUARTER, 0, QUARTER), V(4.4, 4.4, 4.4), glow(GLINT, "Spin"))
	Kit.light(soul, GLINT, 44, 2)
	Kit.cylinder(
		m,
		C(0, 13.6, 0),
		6,
		1.6,
		look(GLINT, Enum.Material.Neon, { transparency = 0.4, shadow = false })
	)
end

return B
