--!strict
-- Foragers from Epic to Mythic, plus the three upgraded ones crafted in the Tinker Burrow.
local Kit = require(script.Parent.Parent.Kit)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)
local Props = require(script.Parent.Parent.BuildingParts.Props)
local Materials = require(script.Parent.Parent.Parent.Config.Materials)

type Context = { w: number, d: number, colony: Color3, rng: Random }

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local M = Enum.Material
local rgb, shade = Kit.rgb, Kit.shade
local solid, small, neon, glass, twig = Props.solid, Props.small, Props.neon, Props.glass, Props.twig
local PI = math.pi

local function tint(id: string): Color3
	return Materials.byId[id].color
end

local B = {}

-- Storage ants the size of balloons, hanging from a bough. The golden one has more of them and a gilded bough.
local function honeypots(m: Model, c: Context, grand: boolean)
	local honey = tint("honey")
	local bough = if grand then Props.gold else Props.bark
	local wall = if grand then rgb(226, 160, 60) else Soil.light
	Soil.pad(m, 23, 23, Soil.mid)
	Soil.mound(m, C(0, 0, 2.5), V(17, 6.6, 16), wall)
	Soil.door(m, C(0, 0, -7.6), 3.4, 5, wall, c.colony)
	local top = if grand then 19 else 15.4
	local points = {
		V(-9.8, -0.3, 1),
		V(-8.6, top * 0.62, 0.6),
		V(-3.4, top, 0),
		V(3.4, top, 0),
		V(8.6, top * 0.62, 0.6),
		V(9.8, -0.3, 1),
	}
	for i = 1, #points - 1 do
		Kit.limb(
			m,
			points[i],
			points[i + 1],
			1.9,
			{ color = bough, material = if grand then M.Metal else M.Wood }
		)
	end
	for i = 2, #points - 1 do
		Kit.ball(m, C(points[i]), 2.3, small(shade(bough, -0.1), if grand then M.Metal else M.Wood))
	end
	local pots: { Vector3 } = if grand
		then { V(0, 12.6, -0.6), V(-5.2, 10.8, -0.4), V(5.2, 10.8, -0.4), V(-9, 5, -2.4), V(9, 5, -2.4) }
		else { V(0, 9.6, -0.6), V(-5.4, 8.2, -0.4), V(5.4, 8.2, -0.4) }
	for i, p in pots do
		local size = if i == 1 then 6 else (if i > 3 then 3.6 else 4.6)
		local hang = if i > 3 then points[2].Y - 1 else top - math.abs(p.X) * 0.35 - 0.6
		Kit.limb(m, V(p.X, p.Y, p.Z), V(p.X * 0.94, hang, 0), 0.5, small(rgb(92, 50, 30)))
		Kit.ball(m, C(p), size, { color = honey, material = M.Glass, transparency = 0.12, reflectance = 0.1 })
		local core = Kit.ball(m, C(p), size * 0.66, neon(rgb(255, 176, 40), "Glow"))
		if i == 1 then
			Kit.light(core, rgb(255, 180, 60), 18, 1)
		end
		Kit.egg(m, C(p + V(0, size * 0.56, 0)), V(1.6, 1.8, 1.6), small(rgb(112, 58, 34)))
		Kit.ball(m, C(p + V(0, size * 0.56 + 0.7, -0.9)), 1.4, small(rgb(92, 48, 30)))
		if i <= 3 then
			for side = -1, 1, 2 do
				twig(
					m,
					p + V(side * 0.5, size * 0.56, 0),
					p + V(side * 2, size * 0.56 + 1.4, -0.2),
					0.32,
					rgb(92, 48, 30)
				)
			end
		end
	end
	-- pools of honey by the door
	for side = -1, 1, 2 do
		Kit.cylinder(
			m,
			C(side * 6.8, 0.9, -6),
			1.8,
			5,
			{ color = bough, material = if grand then M.Metal else M.Wood }
		)
		Kit.egg(m, C(side * 6.8, 1.8, -6), V(4.4, 1, 4.4), { color = honey, reflectance = 0.15 })
	end
	Props.drop(m, C(0, 6.2, -5.6), 1, honey, "Bob")
	if grand then
		Kit.ring(C(0, top + 1.4, 0), 5, 1.9, function(i, cf)
			Kit.block(m, cf * A(-0.2, 0, 0), V(1.5, 2.8, 0.4), small(Props.gold, M.Metal))
			if i % 2 == 0 then
				Kit.ball(m, cf * C(0, 1.7, -0.3), 1, neon(c.colony))
			end
		end)
		Kit.cylinder(m, C(0, top + 0.6, 0), 0.9, 4.4, small(shade(Props.gold, -0.1), M.Metal))
	else
		Soil.pennant(m, C(0, 15.8, 0), 4, c.colony, 1.2)
	end
end

function B.honeypot_vault(m: Model, c: Context)
	honeypots(m, c, false)
end
function B.golden_vault(m: Model, c: Context)
	honeypots(m, c, true)
end

function B.scent_lab(m: Model, c: Context)
	local scent = tint("pheromone")
	local violet = rgb(184, 84, 240)
	local steel = rgb(188, 194, 206)
	Soil.pad(m, 23, 23, Soil.dark)
	-- an upended thimble is the laboratory
	Kit.stack(m, C(0, 0, 2), 8, 14, 11, 4, { color = steel, material = M.Metal, collide = true })
	Kit.cylinder(m, C(0, 0.7, 2), 1.4, 15, small(shade(steel, 0.25), M.Metal))
	Kit.cylinder(m, C(0, 8.1, 2), 0.7, 11.6, small(shade(steel, 0.25), M.Metal))
	Soil.door(m, C(0, 0, -7), 3.4, 3.6, shade(steel, -0.3), c.colony)
	for i = 0, 5 do
		local a = (i - 2.5) * 0.42
		Kit.ball(m, C(math.sin(a) * 6.3, 5.6, 2 - math.cos(a) * 6.3), 0.9, small(shade(steel, -0.4), M.Metal))
	end
	-- round flask
	Kit.ball(m, C(0, 12.4, 2), 8.8, glass(rgb(226, 214, 246), 0.55))
	Kit.egg(m, C(0, 11.2, 2), V(7.8, 5.6, 7.8), { color = violet, transparency = 0.1, shadow = false })
	local core = Kit.ball(m, C(0.6, 11.4, 1.4), 3.4, neon(violet, "Glow"))
	Kit.light(core, scent, 20, 1.4)
	Kit.cylinder(m, C(0, 17.6, 2), 3.6, 2.6, glass(rgb(226, 214, 246), 0.35))
	Kit.cylinder(m, C(0, 19.4, 2), 0.6, 3.4, small(c.colony))
	-- still pipe down to the collecting vials
	local pipe = rgb(206, 128, 76)
	local bends = { V(0, 18.6, 2), V(6.6, 17, 1), V(8.4, 9.6, -1), V(8, 5.6, -3) }
	for i = 1, #bends - 1 do
		Kit.limb(m, bends[i], bends[i + 1], 0.8, small(pipe, M.Metal))
		Kit.ball(m, C(bends[i + 1]), 1.1, small(pipe, M.Metal))
	end
	for i = 0, 2 do
		local x, z, h = 8 - i * 1.4, -3 - i * 2.2, 5 - i * 0.8
		Kit.cylinder(m, C(x, h / 2, z), h, 2, glass(rgb(240, 232, 250), 0.45))
		Kit.cylinder(m, C(x, h * 0.36, z), h * 0.7, 1.6, neon(violet))
		if i > 0 then
			Kit.cylinder(m, C(x, h + 0.2, z), 0.7, 1.4, small(Props.bark, M.Wood))
		end
	end
	-- purple flowers waiting to be distilled
	for i, p in { V(-8, 0, -3.6), V(-6, 0, -6.4), V(-9.4, 0, 0) } do
		twig(m, p, p + V(0, 3.4 + i % 2, 0), 0.4, Props.green)
		Kit.egg(m, C(p + V(0, 3.9 + i % 2, 0)), V(2.6, 1.8, 2.6), small(shade(scent, 0.1 * i)))
	end
	for i = 0, 2 do
		Kit.egg(m, C(-1.4 + i * 1.2, 21 + i * 1.5, 2 - i * 0.3), Vector3.one * (2.4 - i * 0.5), {
			color = scent,
			transparency = 0.35 + i * 0.12,
			shadow = false,
			name = "Bob",
		})
	end
end

function B.crystal_grotto(m: Model, c: Context)
	local ice = tint("quartz")
	local rock = rgb(112, 104, 134)
	Soil.pad(m, 23, 23, Soil.dark)
	-- split geode: rough shell outside, banded rim, crystals inside
	Kit.egg(m, C(0, 8, 4.4), V(20.6, 18, 12.6), solid(rock, M.Slate))
	Kit.egg(m, C(-7, 3, 5), V(8, 8, 9), solid(shade(rock, -0.15), M.Slate))
	Kit.egg(m, C(7.4, 2.6, 4.6), V(7, 7, 8), solid(shade(rock, 0.1), M.Slate))
	local face = C(0, 8, 0.4) * A(PI / 2 - 0.08, 0, 0)
	local bands = { shade(rock, 0.25), rgb(244, 244, 250), rgb(86, 150, 206), rgb(38, 66, 120) }
	for i, color in bands do
		Kit.cylinder(
			m,
			face * C(0, -i * 0.22, 0),
			5,
			17.6 - i * 1.5,
			solid(color, if i == 1 then M.Slate else M.Marble)
		)
	end
	local heart = Kit.cylinder(m, face * C(0, -1.14, 0), 4.6, 6, neon(rgb(90, 190, 255), "Glow"))
	Kit.light(heart, ice, 22, 1.5)
	local looks = {
		{ color = rgb(96, 200, 250), transparency = 0.06, reflectance = 0.12 },
		{ color = rgb(176, 134, 250), transparency = 0.06, reflectance = 0.12 },
		{ color = rgb(250, 154, 220), transparency = 0.06, reflectance = 0.12 },
	}
	for i = 1, 9 do
		local a = i / 9 * 2 * PI
		Props.crystal(
			m,
			C(math.cos(a) * 4.6, 8 + math.sin(a) * 4.6, -1.4)
				* CFrame.fromMatrix(
					Vector3.zero,
					V(-math.sin(a), math.cos(a), 0),
					V(-math.cos(a) * 0.45, -math.sin(a) * 0.45, -0.89).Unit
				),
			4.4 + i % 3 * 1.1,
			1.7,
			looks[i % 3 + 1]
		)
	end
	Soil.door(m, C(0, 0, -6.4), 3.4, 6, shade(rock, -0.1), c.colony)
	for i, p in { V(-6.6, 0, -4.6), V(-8.6, 0, -2.4), V(6.4, 0, -5), V(8.6, 0, -2), V(5, 0, -7) } do
		Props.crystal(m, C(p) * A(0.12 * (i - 3), i, (3 - i) * 0.1), 6.8 - i % 3 * 1.4, 2, looks[i % 3 + 1])
	end
	Soil.pennant(m, C(-2, 16.4, 4.4), 5, c.colony, 1.3)
end

function B.nectar_spring(m: Model, c: Context)
	local pink = tint("nectar")
	local deep = shade(pink, -0.28)
	Soil.pad(m, 23, 23, rgb(116, 142, 78))
	-- arching stalk with a bell flower that pours into tiered basins
	local stalk = { V(6, -0.3, 8), V(7.6, 9, 7.6), V(5.4, 17, 5.2), V(0.6, 20, 1.2) }
	for i = 1, #stalk - 1 do
		Kit.limb(m, stalk[i], stalk[i + 1], 1.9 - i * 0.2, { color = rgb(84, 140, 66) })
		Kit.ball(m, C(stalk[i + 1]), 1.9 - i * 0.2, small(rgb(84, 140, 66)))
	end
	Kit.egg(m, C(0, 19, 0.6), V(5, 2.4, 5), { color = Props.green })
	Kit.egg(m, C(0, 13.8, 0.4), V(8.6, 10.6, 8.6), { color = pink })
	Kit.cylinder(m, C(0, 12.6, 0.4), 2.6, 8.7, { color = pink })
	Kit.ring(C(0, 11.4, 0.4), 6, 4.6, function(_, cf)
		Kit.egg(m, cf * A(0.5, 0, 0), V(4.6, 0.7, 4.2), { color = shade(pink, 0.3) })
	end)
	Kit.cylinder(m, C(0, 11.25, 0.4), 0.3, 7.4, small(deep))
	local bulb = Kit.ball(m, C(0, 10.4, 0.4), 2.4, neon(rgb(255, 214, 120), "Glow"))
	Kit.light(bulb, pink, 18, 1.2)
	Props.drop(m, C(0, 8.2, 0.4), 1.4, pink, "Bob")
	-- basins
	local tiers = { { 17, 0, 2.4 }, { 11.6, 2.4, 2 }, { 6.4, 4.4, 1.6 } }
	for i, t in tiers do
		Kit.cylinder(m, C(0, t[2] + t[3] / 2, 1.4), t[3], t[1], solid(rgb(206, 190, 172), M.Marble))
		Kit.cylinder(m, C(0, t[2] + t[3], 1.4), 0.44, t[1] - 1.2, {
			color = shade(pink, 0.1 * i - 0.05),
			material = M.Glass,
			reflectance = 0.2,
			shadow = false,
		})
	end
	for i = 0, 3 do
		local a = 0.9 + i * 0.45
		Kit.egg(
			m,
			C(math.cos(a) * 5.8, 3, 1.4 - math.sin(a) * 5.8),
			V(1.5, 2.8, 1),
			{ color = pink, reflectance = 0.15, shadow = false }
		)
	end
	Soil.door(m, C(0, 0, -9), 3.4, 5, rgb(186, 170, 152), c.colony)
	Props.leaf(m, C(8.8, 2.6, 0) * A(0, -1.7, 0) * A(1, 0, 0), 6.4, 3.4)
	Props.leaf(m, C(-8.4, 2.6, 4) * A(0, 1.9, 0) * A(1, 0, 0), 6.4, 3.4)
	for _, x in { -5.4, 5.4 } do
		Kit.cylinder(m, C(x, 1.4, -8.4), 2.8, 0.5, small(Props.bark, M.Wood))
		Soil.lantern(m, C(x, 3.3, -8.4), 1.4, c.colony)
	end
end

-- A lost teacup, brim-full. The imperial one is gilded and crowned.
local function teacup(m: Model, c: Context, grand: boolean)
	local jelly = tint("jelly")
	local china = if grand then Props.gold else rgb(240, 240, 244)
	local chinaMat = if grand then M.Metal else M.SmoothPlastic
	local trim = if grand then rgb(150, 70, 190) else Props.gold
	local lift = if grand then 5 else 3
	Soil.pad(m, 26, 23, Soil.mid)
	Kit.cylinder(m, C(-1, lift / 2, 0.8), lift, 20, solid(shade(china, -0.12), chinaMat))
	Kit.cylinder(m, C(-1, lift, 0.8), 0.6, 21.4, solid(china, chinaMat))
	Kit.cylinder(m, C(-1, lift + 0.2, 0.8), 0.64, 19, small(trim, M.Metal))
	Soil.door(m, C(-1, 0, -10.2), 3.5, 3, shade(china, -0.2), c.colony)
	local steps = 7
	local tall = 13
	local cup = C(-1, lift + 0.4, 0.8)
	Kit.stack(m, cup, tall, 0, 0, steps, solid(china, chinaMat), function(t)
		return 7.4 + 9.8 * math.sin(t * PI / 2)
	end)
	Kit.cylinder(m, cup * C(0, tall * 0.71, 0), 1.7, 17.4, small(c.colony))
	Kit.cylinder(m, cup * C(0, tall, 0), 0.9, 18, small(trim, M.Metal))
	Kit.egg(m, cup * C(0, tall, 0), V(16.4, 3.4, 16.4), { color = jelly, reflectance = 0.1 })
	local shine = Kit.egg(m, cup * C(0, tall + 0.4, 0), V(10, 3.2, 10), neon(rgb(255, 246, 206), "Glow"))
	Kit.light(shine, rgb(255, 240, 180), 22, 1.2)
	-- handle
	local loop = { V(7.4, 10.6, 0), V(10.6, 10.4, 0), V(11.6, 7, 0), V(9.4, 4.4, 0), V(6, 3.8, 0) }
	for i = 1, #loop - 1 do
		Kit.limb(
			m,
			(cup * C(loop[i])).Position,
			(cup * C(loop[i + 1])).Position,
			1.6,
			{ color = china, material = chinaMat }
		)
		Kit.ball(m, cup * C(loop[i + 1]), 1.6, small(china, chinaMat))
	end
	-- jelly running over the lip
	for i, a in { -2.5, -1.95, -1.1, -0.4 } do
		local long = 3.4 + i % 2 * 2
		Kit.egg(
			m,
			cup * C(math.cos(a) * 8.8, tall + 0.4 - long * 0.36, math.sin(a) * 8.8),
			V(2.3, long, 1.5),
			small(shade(jelly, 0.15))
		)
	end
	-- stirring paddle
	Kit.cylinder(m, cup * C(0, tall + 3.4, 0), 6, 0.9, { color = Props.bark, material = M.Wood })
	for i = 0, 1 do
		Kit.block(m, cup * C(0, tall + 2.4, 0) * A(0, i * PI / 2, 0), V(10.6, 1, 0.7), {
			color = if grand then trim else Props.twigColor,
			material = M.Wood,
			name = "Spin",
		})
	end
	if grand then
		local crown = cup * C(0, tall + 6.6, 0)
		Kit.cylinder(m, crown, 1.4, 6, { color = Props.gold, material = M.Metal })
		Kit.ring(crown, 6, 2.7, function(i, cf)
			Kit.block(m, cf * C(0, 1.6, 0) * A(-0.16, 0, 0), V(1.7, 2.6, 0.5), small(Props.gold, M.Metal))
			Kit.ball(m, cf * C(0, 3.4, -0.3), 1.1, neon(if i % 2 == 0 then c.colony else rgb(255, 246, 206)))
		end)
		Kit.ball(m, crown * C(0, 1.4, 0), 4, neon(jelly, "Glow"))
		for i = 0, 6 do
			local a = PI + (i + 0.5) / 7 * PI
			Kit.ball(m, C(-1 + math.cos(a) * 10, 2.7, 0.8 + math.sin(a) * 10), 1.5, small(jelly, M.Marble))
		end
	else
		Kit.ball(m, cup * C(0, tall + 6.4, 0), 1.6, small(c.colony))
		for i = 0, 1 do -- buckets of finished jelly
			Kit.cylinder(
				m,
				C(-9.4 + i * 15.4, 1.3, -8.2),
				2.6,
				3.4,
				{ color = Props.twigColor, material = M.Wood }
			)
			Kit.egg(m, C(-9.4 + i * 15.4, 2.6, -8.2), V(3, 1.6, 3), small(jelly))
		end
	end
end

function B.jelly_vat(m: Model, c: Context)
	teacup(m, c, false)
end
function B.royal_vat(m: Model, c: Context)
	teacup(m, c, true)
end

-- Matchbox drawers under a mushroom. The grand one is a trio with gilded cabinets.
local function archive(m: Model, c: Context, grand: boolean)
	local teal = tint("spores")
	local lit = rgb(56, 226, 186)
	local card = if grand then rgb(108, 60, 48) else rgb(196, 152, 98)
	local trim = if grand then Props.gold else rgb(52, 112, 128)
	Soil.pad(m, 26, 26, Soil.dark)
	local function cabinet(
		cf: CFrame,
		w: number,
		h: number,
		d: number,
		cols: number,
		rows: number,
		skip: boolean
	)
		Kit.block(m, cf * C(0, h / 2, 0), V(w, h, d), solid(trim, if grand then M.Metal else M.Wood))
		Kit.block(
			m,
			cf * C(0, h + 0.3, 0),
			V(w + 1, 0.8, d + 1),
			solid(shade(trim, 0.2), if grand then M.Metal else M.Wood)
		)
		local cw, rh = (w - 0.8) / cols, (h - 0.6) / rows
		for row = 0, rows - 1 do
			for col = 0, cols - 1 do
				if not (skip and row == 0 and col == (cols - 1) / 2) then
					local open = if (row * 2 + col) % 5 == 1 then 1.6 else 0.35
					local at = cf * C((col - (cols - 1) / 2) * cw, 0.3 + (row + 0.5) * rh, -d / 2 - open / 2)
					Kit.block(
						m,
						at,
						V(cw - 0.5, rh - 0.5, open),
						small(shade(card, (col + row) % 2 * 0.15), M.Cardboard)
					)
					if open > 1 then
						Kit.egg(m, at * C(0, rh * 0.36, 0), V(cw - 1, 1.6, 1.3), neon(lit))
					elseif rows < 4 or row % 2 == 0 then
						Kit.ball(m, at * C(0, 0, -0.3), 0.7, small(rgb(240, 214, 130), M.Metal))
					end
				end
			end
		end
	end
	cabinet(C(0, 0, 1), 15, 12.6, 9, 3, 3, true)
	Soil.door(m, C(0, 0, -7), 3.6, 5, shade(card, -0.2), c.colony)
	local function toadstool(cf: CFrame, h: number, cap: number, spots: number)
		Props.mushroom(m, cf, h, cap, teal:Lerp(rgb(30, 110, 130), 0.45), nil, cap * 0.24)
		local rise = h * 0.82 + cap * 0.07
		Kit.ring(cf * C(0, rise + cap * 0.14, 0) * A(0, 0.4, 0), spots, cap * 0.36, function(_, at)
			Kit.egg(m, at * A(-0.5, 0, 0), V(cap * 0.14, 0.6, cap * 0.14), neon(rgb(120, 240, 210), "Glow"))
		end)
	end
	if grand then
		toadstool(C(0, 12.6, 2), 14, 17, 6)
		for side = -1, 1, 2 do
			cabinet(C(side * 10, 0, 0) * A(0, side * -0.25, 0), 4.4, 9, 5, 1, 2, false)
			toadstool(C(side * 9.4, 9, 1), 7, 7.6, 3)
		end
		Kit.ball(m, C(0, 28.6, 2), 2.2, neon(c.colony, "Glow"))
	else
		toadstool(C(0, 12.6, 2), 9.6, 20, 6)
		for i, p in { V(-9.4, 0, -5.4), V(9.4, 0, -5), V(10.6, 0, -1) } do -- specimen jars
			local h = 4.4 - i * 0.5
			Kit.cylinder(m, C(p + V(0, h / 2, 0)), h, 3, glass(rgb(224, 244, 240), 0.5))
			Kit.ball(m, C(p + V(0, h * 0.4, 0)), 2, neon(lit))
			Kit.cylinder(m, C(p + V(0, h + 0.3, 0)), 0.8, 3.1, small(c.colony))
		end
	end
	local source = Kit.ball(m, C(-3.4, 15, -5.4), 0.9, neon(lit, "Bob"))
	Kit.light(source, teal, 20, 1.2)
	Kit.ball(m, C(4.4, 14.6, -5), 0.7, neon(lit, "Bob"))
	Kit.ball(m, C(7.6, 13.6, -3), 0.8, neon(lit, "Bob"))
end

function B.spore_archive(m: Model, c: Context)
	archive(m, c, false)
end
function B.grand_archive(m: Model, c: Context)
	archive(m, c, true)
end

function B.glowworm_den(m: Model, c: Context)
	local glow = tint("glow")
	local lit = rgb(64, 224, 48)
	local rock = rgb(78, 88, 104)
	Soil.pad(m, 29, 26, rgb(72, 88, 66))
	Kit.egg(m, C(0, 6.6, 2.4), V(27, 15, 19), solid(rock, M.Slate))
	Kit.egg(m, C(-2.4, 12.4, 3), V(19, 12, 15), solid(shade(rock, 0.08), M.Slate))
	Kit.egg(m, C(-7, 13.6, 1.6), V(10, 5, 9), small(rgb(70, 110, 62), M.Grass))
	Kit.egg(m, C(8.8, 11.6, 3), V(9, 4, 9), small(rgb(62, 98, 56), M.Grass))
	-- cave mouth with sticky glowing threads
	Kit.egg(m, C(0, 5.4, -4.6), V(14.6, 11, 6), small(Soil.hole))
	Kit.egg(m, C(0, 2.6, -5.6), V(9, 5, 4.4), neon(shade(lit, -0.5), "Glow"))
	for i = -2, 2 do
		local len = 3.4 + (i + 2) * 2 % 3 * 1.1
		local x, top = i * 2.4, 10.2 - math.abs(i) * 0.9
		local z = -7.6 + math.abs(i) * 0.35 -- on the curve of the wall
		Kit.limb(m, V(x, top, z), V(x, top - len, z), 0.22, small(shade(glow, 0.4)))
		Kit.ball(m, C(x, top - len, z), 1.1, neon(lit, "Glow"))
		Kit.ball(m, C(x, top - len * 0.5, z - 0.1), 0.7, neon(lit))
	end
	Soil.door(m, C(0, 0, -10), 3.5, 4.4, rock, c.colony)
	-- lit burrows
	for _, p in
		{
			V(-9.6, 5.4, -4.6),
			V(-11.2, 8, -2.5),
			V(9.8, 5.2, -4.4),
			V(11.4, 8.4, -2),
			V(3.4, 14.2, -2.5),
			V(-5.2, 16, -2.4),
		}
	do
		Soil.window(m, C(p) * A(0, -math.atan2(p.X, 9), 0) * A(0.2, 0, 0), 2, shade(rock, -0.35), lit)
	end
	-- the matriarch glowworm draped across the roof
	local spine = {
		V(-8.4, 19.4, -2.6),
		V(-6, 21, -1.4),
		V(-3, 21, 0.4),
		V(0, 20.4, 1.8),
		V(3, 20.6, 2.2),
		V(5.6, 22.4, 1.6),
		V(7, 25, 0.6),
	}
	for i, p in spine do
		local s = 4.6 - math.abs(i - 3.4) * 0.32
		if i <= 4 then
			Kit.ball(m, C(p), s, { color = rgb(214, 190, 128):Lerp(glow, i * 0.1) })
		else
			local lamp = Kit.ball(m, C(p), s, neon(lit, "Glow"))
			if i == #spine then
				Kit.light(lamp, glow, 34, 2)
			end
		end
	end
	for side = -1, 1, 2 do
		local eye = V(-9.3 + side * 0.95, 20.4, -4 - side * 0.7)
		Kit.ball(m, C(eye), 1.9, small(Props.white))
		Kit.ball(m, C(eye + V(-0.3, 0, -0.5)), 1.15, small(Props.ink))
		twig(
			m,
			V(-8.6 + side * 0.8, 21, -3 - side * 0.4),
			V(-9.6 + side * 1.5, 23, -4.2),
			0.3,
			rgb(120, 104, 70)
		)
	end
end

function B.moonwell(m: Model, c: Context)
	local dew = tint("moondew")
	local stone = rgb(196, 202, 222)
	Soil.pad(m, 29, 29, rgb(74, 80, 104))
	for i, w in { 27, 23, 19 } do
		Kit.cylinder(m, C(0, i * 1.3 - 0.65, 0), 1.3, w, solid(shade(stone, (i - 2) * 0.12 - 0.1), M.Marble))
	end
	-- well ring and still water
	Kit.cylinder(m, C(0, 5.4, 0), 3, 15.4, solid(stone, M.Marble))
	Kit.cylinder(m, C(0, 6.9, 0), 0.7, 16.4, small(shade(stone, 0.35), M.Marble))
	local water = Kit.cylinder(m, C(0, 7.2, 0), 0.54, 13.4, neon(rgb(96, 136, 246), "Glow"))
	Kit.light(water, dew, 30, 1)
	Kit.cylinder(m, C(0, 7.4, 0), 0.58, 7, neon(rgb(150, 184, 255)))
	-- crescent standing over the water, thick in the middle
	local segments = 14
	local function rim(i: number): Vector3
		local a = -2.75 + i / segments * 4.3
		return V(math.cos(a) * 9.2, 18.4 + math.sin(a) * 9.2, 0)
	end
	for i = 0, segments - 1 do
		local t = (i + 0.5) / segments
		local thick = 0.9 + 3.5 * math.sin(t * PI)
		Kit.limb(m, rim(i), rim(i + 1) + (rim(i + 1) - rim(i)) * 0.12, thick, {
			color = rgb(104, 136, 255):Lerp(rgb(176, 196, 255), math.sin(t * PI)),
			material = M.Neon,
			shadow = false,
			name = "Glow",
		})
	end
	-- dew gathering on its lower tip
	Props.drop(m, C(0, 12, 0), 2.2, dew, "Bob")
	Kit.ball(m, C(0, 20, 0), 2.6, neon(rgb(255, 226, 140), "Bob"))
	for i, p in { V(-5, 21.6, 1), V(4.4, 25, -1), V(3.6, 17.4, 2), V(-3.4, 25.6, 0) } do
		Kit.block(
			m,
			C(p) * A(PI / 4, i, PI / 4),
			Vector3.one * (1.3 - i % 2 * 0.4),
			neon(rgb(255, 226, 140), "Bob")
		)
	end
	-- lantern posts and front steps
	Kit.ring(C(0, 0, 0) * A(0, PI / 4, 0), 4, 11.8, function(_, cf)
		Kit.cylinder(m, cf * C(0, 4.4, 0), 6.4, 1.3, { color = stone, material = M.Marble })
		Kit.block(m, cf * C(0, 7.8, 0), V(2, 0.6, 2), small(shade(stone, 0.35), M.Marble))
		Soil.lantern(m, cf * C(0, 8.9, 0), 1.7, c.colony)
	end)
	Soil.door(m, C(0, 0, -13.6), 3.7, 6.4, stone, c.colony)
	for side = -1, 1, 2 do
		for i = 0, 2 do
			Kit.block(
				m,
				C(side * 5, 0.59 + i * 1.1, -13 + i * 1.6),
				V(4, 1.3 + i * 0.4, 2),
				small(shade(stone, -0.05), M.Marble)
			)
		end
	end
	for i, p in { V(-10.6, 1.2, -7), V(10.6, 1.2, -6.4), V(12.4, 0.6, 2), V(-12, 1, 3) } do -- night bells
		twig(m, p, p + V(0, 2.4, 0), 0.35, rgb(80, 120, 120))
		Kit.egg(m, C(p + V(0, 2.8, 0)), V(1.8, 1.4, 1.8), small(shade(dew, i % 2 * 0.3 - 0.15)))
	end
end

return B
