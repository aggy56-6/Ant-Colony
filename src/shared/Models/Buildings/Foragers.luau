--!strict
-- Foragers from Common to Rare. The grand ones are in ForagersGrand.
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

function B.crumb_pile(m: Model, c: Context)
	local tan = tint("crumbs")
	local crust, inside = rgb(214, 150, 74), shade(tan, 0.35)
	Soil.pad(m, 11.6, 11.6, Soil.mid)
	Soil.mound(m, C(-1.2, 0, 0.4), V(6.6, 3.4, 7), Soil.light)
	Soil.door(m, C(-1.2, 0, -4.2), 2.8, 3.6, Soil.mid, c.colony)
	-- toasted cracker leaning on the mound
	local slab = C(0.7, 4, 2.6) * A(0.3, 0.12, -0.14)
	Kit.block(m, slab, V(8, 7.4, 0.9), solid(crust))
	Kit.block(m, slab * C(0, 0, -0.08), V(7.2, 6.6, 1), small(rgb(244, 198, 118)))
	for x = -1, 1 do
		for y = -1, 1, 2 do
			Kit.cylinder(
				m,
				slab * C(x * 2.3, 0.9 + y * 1.5, -0.5) * A(PI / 2, 0, 0),
				0.3,
				0.7,
				small(shade(crust, -0.3))
			)
		end
	end
	-- a wedge of picnic cheese, the best find of the day
	local cheese = C(3.5, 1.2, -2.5) * A(0, 0.75, 0)
	Kit.wedge(m, cheese * A(0, PI / 2, 0), V(2.4, 2.4, 4), { color = rgb(255, 206, 62) })
	for i, p in { V(1.1, 0.4, -1.15), V(0.1, -0.6, -1.15), V(1.3, -0.7, -1.15) } do
		Kit.ball(m, cheese * C(p), 0.85 - i * 0.12, small(rgb(226, 158, 34)))
	end
	-- crumbs piled on a leaf
	Kit.egg(m, C(-4.1, 0.4, -1.4) * A(0, 0.5, 0), V(3, 0.3, 4.4), small(Props.green))
	for i, p in { V(-4.4, 1.1, -0.9), V(-3.8, 1, -2.4), V(-4.1, 2, -1.5), V(4.6, 0.5, 0.6), V(1.6, 0.45, -5) } do
		Kit.block(
			m,
			C(p) * A(i, i * 2, i * 0.7),
			Vector3.one * (1.5 - i * 0.12),
			small(if i % 2 == 0 then inside else tan)
		)
	end
	Soil.pennant(m, C(-4.4, 0, 2.4), 8, c.colony, 0.9)
end

function B.seed_cache(m: Model, c: Context)
	local seed = rgb(236, 192, 92)
	Soil.pad(m, 11.6, 11.6, Soil.dark)
	Soil.mound(m, C(0, 0, 1), V(10, 3.4, 9), Soil.light)
	Soil.door(m, C(0, 0, -4.6), 2.7, 3, Soil.mid, c.colony)
	-- upturned acorn cap brimming with grass seed
	Kit.stack(m, C(0, 2.6, 1.2), 2.4, 0, 0, 3, solid(Props.bark, M.Wood), function(t)
		return 4.6 + 3.2 * math.sqrt(t)
	end)
	Kit.cylinder(m, C(0, 5.1, 1.2), 0.7, 8.4, small(shade(Props.bark, 0.25), M.Wood))
	Kit.egg(m, C(0, 5.2, 1.2), V(7.4, 2.8, 7.4), small(shade(seed, -0.12)))
	Kit.ring(C(0, 6, 1.2), 7, 2, function(i, cf)
		Kit.egg(
			m,
			cf * A(0.5 + i % 3 * 0.25, i * 1.3, 0.3),
			V(1.1, 1.1, 2.7),
			small(shade(seed, if i % 2 == 0 then 0.35 else 0.08))
		)
	end)
	-- one has sprouted
	twig(m, V(0, 6, 1.2), V(0.3, 9, 1.2), 0.35, Props.green)
	Kit.egg(m, C(1.3, 9.2, 1.2) * A(0, 0, 0.45), V(2.6, 0.35, 1.4), small(Props.green))
	Kit.egg(m, C(-0.7, 9.4, 1.2) * A(0, 0, -0.5), V(2.3, 0.35, 1.3), small(shade(Props.green, 0.25)))
	-- striped sunflower seeds by the door
	for i, p in { V(-3.9, 1.1, -3.1), V(3.9, 1.1, -3.1) } do
		local cf = C(p) * A(0.25, 0, (i * 2 - 3) * -0.3)
		Kit.egg(m, cf, V(2, 3, 1.3), small(rgb(66, 58, 62)))
		Kit.egg(m, cf * C(0, 0, -0.1), V(0.6, 2.7, 1.3), small(Props.white))
	end
	Kit.egg(m, C(2.4, 0.5, -4.6) * A(0, -0.8, 0), V(0.9, 0.9, 2), small(seed))
end

function B.clay_pit(m: Model, c: Context)
	local clay = rgb(214, 112, 70)
	Soil.pad(m, 14.6, 14.6, Soil.mid)
	-- a basin of wet clay behind a rim of dug-out soil
	Kit.cylinder(m, C(0, 0.6, 0.6), 1.2, 9.6, { color = clay, reflectance = 0.12, collide = true })
	Kit.egg(
		m,
		C(0.6, 1.2, 0.6),
		V(6.4, 0.5, 5),
		{ color = shade(clay, 0.2), reflectance = 0.2, shadow = false }
	)
	for i = 0, 6 do
		local a = 0.75 + i / 6 * (2 * PI - 1.5) - PI / 2
		local h = 1.8 + i % 3 * 0.5
		Kit.egg(
			m,
			C(math.cos(a) * 5.1, h * 0.4, 0.6 + math.sin(a) * 5),
			V(4.3, h * 1.5, 3.7),
			solid(if i % 2 == 0 then Soil.light else Soil.mid, M.Ground)
		)
	end
	-- pellets rolled for carrying
	for i, p in { V(-1.9, 1.9, 1.8), V(-0.1, 1.9, 2.6), V(-1, 3.2, 2) } do
		Kit.ball(m, C(p), 1.9, { color = shade(clay, i * 0.07 - 0.1), reflectance = 0.05 })
	end
	-- twig crane with a bucket of wet clay
	twig(m, V(4.6, 0, 4.4), V(3.4, 8, 1.6), 0.6)
	twig(m, V(5.4, 0, 0), V(3.4, 8, 1.6), 0.6)
	twig(m, V(4.6, 7.4, 2.4), V(-1.6, 9, -1.2), 0.5)
	Kit.cylinder(m, C(-1.3, 7.4, -1), 3, 0.14, small(Props.cream))
	Kit.cylinder(m, C(-1.3, 5.3, -1), 1.9, 2.3, { color = c.colony })
	Kit.cylinder(m, C(-1.3, 6.2, -1), 0.4, 2.6, small(shade(c.colony, 0.35)))
	Kit.egg(m, C(-1.3, 6.4, -1), V(2, 1.2, 2), small(clay))
	Kit.block(m, C(0, 0.6, -5.2) * A(0.2, 0, 0), V(3, 0.3, 3.6), small(rgb(196, 146, 92), M.WoodPlanks))
	-- the first pot, drying in the sun
	Kit.egg(m, C(-4.4, 1.2, -4), V(2.5, 2.4, 2.5), { color = shade(clay, 0.12) })
	Kit.cylinder(m, C(-4.4, 2.4, -4), 0.5, 1.8, small(shade(clay, 0.3)))
	Kit.cylinder(m, C(-4.4, 2.5, -4), 0.4, 1.2, small(Soil.hole))
end

function B.leaf_station(m: Model, c: Context)
	local leaf = tint("leaves")
	Soil.pad(m, 17.4, 14.4, Soil.mid)
	-- ridge tent made from two halves of a leaf
	for side = -1, 1, 2 do
		local cf = C(-2.8 + side * 2.35, 3, 1) * A(0, 0, -side * 0.86)
		Kit.egg(m, cf, V(8, 0.7, 10), solid(shade(leaf, if side == 1 then 0.06 else -0.08)))
		for i = -1, 1 do
			Kit.block(
				m,
				cf * C(-side * 0.4, 0.3, i * 2.4) * A(0, side * 0.5, 0),
				V(4.6, 0.2, 0.25),
				small(shade(leaf, 0.45))
			)
		end
	end
	twig(m, V(-2.8, 5.8, -4.3), V(-2.8, 5.8, 6), 0.6)
	Soil.door(m, C(-2.8, 0, -3.9), 3.2, 4, Soil.light, c.colony)
	-- the leaf being cut
	twig(m, V(5, 0, 3.4), V(5, 9, 3.4), 0.6)
	local sail = C(5, 6.2, 3) * A(0, 0, 0.15)
	Kit.egg(m, sail, V(5.2, 7.4, 0.5), { color = shade(leaf, 0.14) })
	Kit.block(m, sail * C(0, 0, -0.2), V(0.3, 6.8, 0.25), small(shade(leaf, 0.5)))
	-- cuttings pegged out to dry between tent and post
	twig(m, V(-2.8, 5.8, -4), V(5, 7, 3), 0.25, Props.cream)
	for i, color in { rgb(250, 196, 70), shade(leaf, 0.3), rgb(240, 134, 66) } do
		local at = V(-2.8, 5.8, -4):Lerp(V(5, 7, 3), i * 0.24)
		Kit.egg(m, C(at - V(0, 1.1, 0)) * A(0, 0.4, 0), V(1.8, 2.6, 0.3), small(color))
	end
	-- cut discs, stacked and tied
	for i = 0, 3 do
		Kit.cylinder(
			m,
			C(4.8 + i % 2 * 0.3, 0.5 + i * 0.6, -3) * A(0.05 * i, 0, 0.06),
			0.55,
			4.2 - i * 0.35,
			small(shade(leaf, i % 2 * 0.3 - 0.05))
		)
	end
	Kit.block(m, C(4.9, 1.45, -3), V(0.5, 2.6, 4.3), small(Props.cream))
	Soil.pennant(m, C(-2.8, 5.6, 5.4), 4, c.colony, 0.9)
end

function B.seed_mill(m: Model, c: Context)
	local bread = rgb(230, 164, 92)
	Soil.pad(m, 14.4, 14.4, Soil.mid)
	Soil.mound(m, C(0, 0, 1), V(12, 4.4, 11.4), shade(Soil.light, 0.08))
	Soil.door(m, C(0, 0, -5.2), 3, 4, Soil.mid, c.colony)
	-- a lost shirt button for a millstone, turned by a twig crank
	Kit.cylinder(m, C(0, 4.6, 1), 1, 8.4, solid(Props.stone, M.Slate))
	Kit.cylinder(m, C(0, 5.6, 1), 1, 7.6, solid(rgb(84, 156, 190)))
	Kit.cylinder(m, C(0, 5.7, 1), 1, 6, small(rgb(120, 190, 216)))
	Kit.ring(C(0, 5.8, 1), 4, 1.5, function(_, cf)
		Kit.cylinder(m, cf, 0.9, 1, small(rgb(40, 62, 78)))
	end)
	for i = 0, 1 do
		Kit.block(m, C(0, 7.6, 1) * A(0, i * PI / 2, 0), V(9, 0.5, 0.7), {
			color = Props.twigColor,
			material = M.Wood,
			name = "Spin",
		})
	end
	Kit.cylinder(m, C(0, 7.2, 1), 2.6, 0.9, small(Props.bark, M.Wood))
	Kit.ball(m, C(0, 8.6, 1), 1.2, small(c.colony))
	-- loaves
	for i, p in { V(-4.7, 0.9, -3.6), V(-3, 0.9, -5), V(-3.9, 2.1, -4.4), V(4.4, 0.9, -4.2) } do
		local cf = C(p) * A(0, 0.7 + i, 0)
		Kit.egg(m, cf, V(2, 1.6, 2.6), small(shade(bread, -0.12 + i * 0.05)))
		Kit.block(m, cf * C(0, 0.66, 0) * A(0, 0.6, 0), V(1.4, 0.3, 0.35), small(shade(bread, 0.6)))
	end
	-- a sack of flour, tied at the neck
	Kit.egg(m, C(4.9, 1.6, -2), V(2.8, 3.6, 2.6), { color = Props.cream, material = M.Fabric })
	Kit.cylinder(m, C(4.9, 3.4, -2), 0.8, 1.5, small(Props.cream, M.Fabric))
	Kit.cylinder(m, C(4.9, 3.2, -2), 0.4, 1.2, small(c.colony))
end

function B.berry_patch(m: Model, c: Context)
	local red = tint("berry")
	Soil.pad(m, 17.4, 17.4, Soil.dark)
	-- hollowed strawberry with a front door
	Kit.egg(m, C(0, 3.9, 1.6), V(11, 9.6, 10.4), solid(red))
	Kit.egg(m, C(0, 1.9, 1.6), V(8.4, 5.6, 8.2), solid(shade(red, 0.14)))
	Soil.door(m, C(0, 0, -4.4), 3.1, 3.4, shade(red, -0.25), c.colony)
	for row = 0, 1 do
		for i = -2, 2 do
			local a = i * 0.7 + row * 0.2
			local y = 4 + row * 2.2
			local r = if row == 0 then 5.5 else 4.85
			if row == 1 or i ~= 0 then
				Kit.egg(
					m,
					C(math.sin(a) * r, y, 1.6 - math.cos(a) * r * 0.95) * A(0, -a, 0),
					V(0.6, 1, 0.4),
					small(rgb(255, 224, 130))
				)
			end
		end
	end
	Kit.ring(C(0, 8.4, 1.6), 5, 2.3, function(_, cf)
		Kit.egg(m, cf * A(-0.35, 0, 0), V(2.2, 0.5, 5), { color = Props.green })
	end)
	twig(m, V(0, 8.4, 1.6), V(1.2, 11, 2.6), 0.7, Props.green)
	Soil.window(m, C(-2.7, 5.6, -2.95) * A(0.18, 0.55, 0), 1.7, Props.green)
	for _, p in { V(-6, 1.3, -4.2), V(6.2, 1.1, -3.4) } do
		Kit.egg(m, C(p), V(2.8, 3, 2.8), small(shade(red, 0.12)))
		Kit.egg(m, C(p + V(0, 1.4, 0)), V(2.4, 0.5, 2.4), small(Props.green))
	end
end

function B.fungus_garden(m: Model, c: Context)
	Soil.pad(m, 17.4, 17.4, Soil.dark)
	-- stepped bed of chewed leaves
	Kit.cylinder(m, C(0, 0.8, 1), 1.6, 15, solid(rgb(74, 108, 56), M.Grass))
	Kit.cylinder(m, C(0, 2.2, 2), 1.6, 10.6, solid(rgb(94, 130, 66), M.Grass))
	Kit.cylinder(m, C(0, 3.4, 3), 1.2, 6.4, solid(rgb(114, 150, 78), M.Grass))
	Soil.door(m, C(0, 0, -7), 2.9, 5, rgb(74, 108, 56), c.colony)
	local caps = { V(0, 3.8, 3), V(-3.6, 2.8, 0.6), V(3.7, 2.8, 1.2), V(-5.4, 1.5, -2.6), V(5.5, 1.5, -2.4) }
	local heights = { 6.4, 4.4, 5, 3.2, 2.8 }
	for i, p in caps do
		Props.mushroom(
			m,
			C(p) * A(0, 0, (i % 3 - 1) * 0.1),
			heights[i],
			heights[i] * 0.95,
			({ rgb(176, 126, 232), rgb(232, 150, 214), rgb(140, 150, 240) })[i % 3 + 1],
			rgb(250, 246, 255)
		)
	end
	for _, p in { V(-2, 3.2, -1.6), V(2.1, 3.2, -1.9), V(4.6, 1.8, 5), V(-5.6, 1.8, 3.4) } do
		Kit.ball(m, C(p), 1.8, neon(rgb(226, 206, 255)))
	end
	Kit.ball(m, C(0, 9.2, 0.4), 1, neon(c.colony, "Glow"))
end

function B.aphid_ranch(m: Model, c: Context)
	local dew = tint("honeydew")
	local stemColor = rgb(66, 124, 58)
	Soil.pad(m, 20.2, 17.2, rgb(118, 140, 74))
	-- the pasture: one arching stem with leaves
	twig(m, V(-7, -0.3, 4), V(-4.4, 8, 3.4), 1.5, stemColor)
	twig(m, V(-4.4, 7.7, 3.4), V(1.2, 10.6, 2.4), 1.3, stemColor)
	twig(m, V(1.2, 10.5, 2.4), V(6.6, 8.6, 1.4), 1, stemColor)
	Props.leaf(m, C(6.6, 7.6, -0.8) * A(-0.35, 0.3, 0), 6, 3.6, shade(stemColor, 0.12))
	Props.leaf(m, C(-6.4, 7.8, 0.4) * A(-0.3, -0.35, 0), 6, 3.6, shade(stemColor, 0.05))
	local function aphid(cf: CFrame, s: number)
		Kit.egg(m, cf, V(2.2, 1.9, 2.8) * s, { color = dew:Lerp(rgb(250, 244, 120), 0.4) })
		Kit.ball(m, cf * C(0, 0, -1.5 * s), 1.3 * s, small(shade(dew, 0.4)))
		for side = -1, 1, 2 do
			Kit.ball(m, cf * C(side * 0.36 * s, 0.2 * s, -1.98 * s), 0.42 * s, small(rgb(40, 40, 36)))
		end
	end
	aphid(C(-2.4, 10, 2.8) * A(0, 1.2, 0.3), 1)
	aphid(C(1.8, 11.7, 2) * A(0, 0.2, 0), 1.1)
	aphid(C(3.4, 1.2, -3.4) * A(0, 0.6, 0), 1.2)
	-- barn and dew bucket
	Soil.mound(m, C(-3.6, 0, -1.6), V(8, 4.6, 7), Soil.mid)
	Soil.door(m, C(-3.6, 0, -6), 3, 3, Soil.mid, c.colony)
	Kit.cylinder(m, C(4.4, 0.9, 1.8), 1.8, 3.4, { color = Props.twigColor, material = M.Wood })
	Kit.egg(m, C(4.4, 1.8, 1.8), V(3, 1.3, 3), glass(dew, 0.05))
	Props.drop(m, C(4.4, 6.4, 1.8), 1.1, dew, "Bob")
end

function B.bark_press(m: Model, c: Context)
	local fiber = tint("fiber")
	Soil.pad(m, 20.2, 17.2, Soil.mid)
	Kit.block(m, C(0, 0.9, 1.6), V(15, 1.8, 9), solid(shade(Props.bark, -0.2), M.Wood))
	for side = -1, 1, 2 do
		twig(m, V(side * 6.4, 0, 1.6), V(side * 6, 12, 1.6), 1.7, Props.bark)
		twig(m, V(side * 8.6, 0, 4.6), V(side * 6, 8, 1.8), 0.8)
	end
	twig(m, V(-8.4, 10.8, 1.6), V(8.4, 10.8, 1.6), 1.6, Props.bark)
	-- bark sheets under the plate; the screw is an old steel one
	for i = 0, 2 do
		Kit.block(
			m,
			C(i % 2 * 0.4, 2.2 + i * 0.85, 1.6) * A(0, i % 2 * 0.08, 0),
			V(9.4 - i * 0.4, 0.7, 6.6),
			small(shade(fiber, i * 0.14), M.Wood)
		)
	end
	Kit.block(m, C(0, 5.2, 1.6), V(10, 1.1, 7.2), solid(rgb(120, 126, 138), M.Metal))
	Kit.cylinder(m, C(0, 9, 1.6), 7, 1.6, { color = rgb(176, 182, 194), material = M.Metal })
	for i = 0, 2 do
		Kit.cylinder(
			m,
			C(0, 6.8 + i * 1.2, 1.6) * A(0.12, 0, 0),
			0.35,
			2.3,
			small(rgb(130, 136, 148), M.Metal)
		)
	end
	for i = 0, 1 do
		Kit.block(m, C(0, 12.7, 1.6) * A(0, i * PI / 2, 0), V(6, 0.6, 0.9), {
			color = c.colony,
			name = "Spin",
		})
	end
	-- fibre rolls out front
	for i, p in { V(-6.6, 1.3, -5.6), V(-4, 1.3, -5.6), V(-5.3, 3.4, -5.6) } do
		local cf = C(p) * A(PI / 2, 0, 0)
		Kit.cylinder(m, cf, 3.6, 2.5, { color = shade(fiber, 0.2), material = M.Wood })
		Kit.cylinder(m, cf, 3.8, 1.2, small(shade(fiber, if i == 3 then -0.35 else -0.25)))
	end
	Soil.door(m, C(4.4, 0, -5.4), 3, 4.6, Soil.mid, c.colony)
	Kit.egg(m, C(4.4, 1.4, -1.8), V(6, 4.7, 5), solid(Soil.mid, M.Ground))
end

function B.pebble_mine(m: Model, c: Context)
	local grey = tint("pebbles")
	Soil.pad(m, 20.2, 20.2, Soil.dark)
	-- a cairn of river stones with the shaft beneath
	Kit.egg(m, C(-4.2, 3, 4), V(11, 8, 10), solid(rgb(126, 138, 160), M.Slate))
	Kit.egg(m, C(4, 2.6, 4.6), V(10.6, 7.2, 9), solid(shade(grey, -0.05), M.Slate))
	Kit.egg(m, C(-0.6, 7.6, 4.4), V(10, 5.4, 8), solid(shade(grey, 0.18), M.Slate))
	Kit.egg(m, C(0.8, 11.4, 4.4) * A(0, 0, 0.1), V(6.4, 3.4, 5.4), solid(rgb(176, 140, 128), M.Slate))
	Kit.egg(m, C(0.4, 13.8, 4.4), V(3.4, 2, 3), { color = shade(grey, 0.4), material = M.Slate })
	-- timbered shaft
	Kit.block(m, C(0, 2, -0.6), V(5, 4.4, 5), solid(Soil.hole))
	for side = -1, 1, 2 do
		Kit.cylinder(m, C(side * 2.7, 2.4, -3.2), 4.8, 0.9, { color = Props.twigColor, material = M.Wood })
	end
	twig(m, V(-3.6, 5, -3.2), V(3.6, 5, -3.2), 1)
	Kit.block(m, C(0, 5.9, -3.3), V(4, 1.2, 0.4), small(c.colony))
	Props.face(m, C(-0.2, 2.6, -3.4), 3, Props.ant)
	-- rails and a bottle-cap cart
	for side = -1, 1, 2 do
		Kit.block(m, C(side * 0.9, 0.55, -5.8), V(0.3, 0.3, 7), small(rgb(150, 150, 160), M.Metal))
	end
	for i = 0, 2 do
		Kit.block(m, C(0, 0.38, -3.8 - i * 2.2), V(3, 0.25, 0.6), small(Props.bark, M.Wood))
	end
	Kit.cylinder(m, C(0, 1.7, -6.8), 1.6, 3.6, { color = rgb(206, 64, 54), material = M.Metal })
	Kit.cylinder(m, C(0, 0.95, -6.8), 0.4, 4.1, small(rgb(230, 230, 236), M.Metal))
	local tones = { shade(grey, 0.3), rgb(196, 168, 150), rgb(120, 132, 150), shade(grey, 0.5) }
	for i, p in { V(-0.7, 2.6, -7.2), V(0.8, 2.6, -6.5), V(0, 3.4, -6.9) } do
		Kit.ball(m, C(p), 1.5, small(tones[i], M.Marble))
	end
	for i, p in
		{
			V(-6.2, 0.9, -5),
			V(-4.4, 0.8, -6.4),
			V(-7.4, 0.7, -3),
			V(6, 0.9, -4.8),
			V(7.2, 0.7, -2.8),
			V(4.8, 0.7, -6.6),
		}
	do
		Kit.egg(m, C(p) * A(0, i, 0), V(2.6, 1.7, 2), small(tones[i % 4 + 1], M.Marble))
	end
end

function B.mud_kiln(m: Model, c: Context)
	local brick = tint("bricks")
	Soil.pad(m, 20.2, 20.2, Soil.mid)
	-- beehive kiln: brick courses that step inward
	local widths = { 14.4, 14.2, 13.4, 11.8, 9.4, 6.4 }
	for i, w in widths do
		Kit.cylinder(
			m,
			C(0, i * 1.8 - 0.9, 2.4),
			1.8,
			w,
			solid(shade(brick, if i % 2 == 0 then 0.1 else -0.12), M.Brick)
		)
	end
	Kit.cylinder(m, C(0, 12.4, 2.4), 3.6, 3.4, solid(shade(brick, -0.25), M.Brick))
	Kit.cylinder(m, C(0, 14.2, 2.4), 0.8, 4.4, small(shade(brick, 0.15)))
	Kit.cylinder(m, C(0, 14.4, 2.4), 0.8, 2.8, neon(rgb(255, 120, 40), "Glow"))
	Kit.egg(m, C(0.5, 16.6, 2.6), V(3, 2.4, 3), {
		color = rgb(230, 226, 220),
		transparency = 0.45,
		shadow = false,
		name = "Bob",
	})
	-- fire mouth
	local mouth = C(0, 2, -4.8) * A(PI / 2, 0, 0)
	Kit.cylinder(m, mouth, 2.6, 6, { color = shade(brick, 0.25), material = M.Brick })
	Kit.cylinder(m, mouth * C(0, -0.1, 0), 2.6, 4.6, small(Soil.hole))
	local fire = Kit.cylinder(m, mouth * C(0, -0.2, 0.7), 2.6, 2.8, neon(rgb(255, 130, 40), "Glow"))
	Kit.light(fire, rgb(255, 130, 40), 14, 1.5)
	-- drying racks of fresh bricks
	for i = 0, 7 do
		local side = if i < 4 then -1 else 1
		local n = i % 4
		Kit.block(
			m,
			C(side * (7 - n % 2 * 0.2), 0.8 + math.floor(n / 2) * 1.2, -5.4 + n % 2 * 2)
				* A(0, side * 0.1 * n, 0),
			V(3.4, 1.1, 1.7),
			small(shade(brick, n * 0.08))
		)
	end
	Soil.pennant(m, C(-6.8, 0, 7), 13, c.colony, 1.3)
end

function B.pollen_hive(m: Model, c: Context)
	local gold = tint("pollen")
	Soil.pad(m, 23.2, 20.2, rgb(120, 144, 76))
	-- one huge daisy nodding over the hopper
	twig(m, V(4.4, -0.3, 6.6), V(3.6, 10, 5.4), 1.4, Props.green)
	twig(m, V(3.6, 9.8, 5.4), V(0, 14.4, 2.4), 1.2, Props.green)
	local face = C(-0.4, 14, 1.2) * A(-0.75, 0, 0)
	Kit.ring(face, 10, 4.6, function(i, cf)
		Kit.egg(m, cf * C(0, i % 2 * 0.25, 0), V(2.7, 0.6, 6), { color = rgb(255, 250, 240) })
	end)
	Kit.egg(m, face * C(0, 0.2, 0), V(6, 2.8, 6), { color = shade(gold, -0.08), material = M.Sand })
	Kit.egg(m, face * C(0, -1, 0), V(4.6, 2, 4.6), neon(gold, "Glow"))
	Props.leaf(m, C(7, 5, 4) * A(-0.3, 1.9, 0.2), 6, 3)
	-- sorting house with an acorn-cap basin of gold dust
	Soil.mound(m, C(-1, 0, 1), V(15, 5, 12), Soil.light)
	Kit.cylinder(m, C(-0.6, 5, -0.4), 1.4, 7.6, { color = Props.bark, material = M.Wood })
	Kit.egg(m, C(-0.6, 5.8, -0.4), V(6.8, 2.6, 6.8), { color = gold, material = M.Sand })
	Soil.door(m, C(-1, 0, -6.2), 3.3, 4, Soil.light, c.colony)
	for i, p in { V(-2.6, 9.4, -2.6), V(1.4, 8.4, -1.8), V(0.2, 10.4, -3) } do
		Kit.ball(m, C(p), 1.1 - i * 0.15, neon(gold, "Bob"))
	end
	for i, p in { V(-8, 1.3, -4.4), V(6.6, 1.3, -5), V(8.6, 1.1, -2.6) } do
		Kit.ball(m, C(p), 2.8 - i * 0.2, { color = gold, material = M.Sand })
	end
	Soil.pennant(m, C(-8.6, 0, 4.6), 10, c.colony, 1.2)
end

return B
