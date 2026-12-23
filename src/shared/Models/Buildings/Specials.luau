--!strict
-- Diggers, storage, aura markers and other utility buildings. The Rare+ landmarks are in SpecialsGrand.
local Kit = require(script.Parent.Parent.Kit)
local M = require(script.Parent.Parent.BuildingParts.Military)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)
local Props = require(script.Parent.Parent.BuildingParts.Props)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb, look, solid, tiny = Kit.rgb, M.look, M.solid, M.tiny
local B: { [string]: M.Builder } = {}

function B.digger_den(m, c)
	Soil.mound(m, C(0, 0, 1.6), V(16.6, 5.4, 14), Soil.light)
	for _, x in { -1, 1 } do -- pit props
		Kit.limb(m, V(x * 2.8, 0, -5.6), V(x * 2.4, 4.8, -5.4), 1, M.wood)
	end
	Kit.limb(m, V(-3.6, 4.9, -5.4), V(3.6, 4.9, -5.4), 1.1, M.wood)
	Soil.door(m, C(0, 0, -5), 4, 4, Soil.mid, Soil.dark)
	Props.face(m, C(-0.2, 1.7, -5.4) * A(0.05, 0.2, 0), 2.8, Props.ant) -- first out of the shaft
	Kit.egg(m, C(-5.4, 0.8, -5.6), V(4.4, 3.6, 4), look(Soil.light, Enum.Material.Ground)) -- spoil heap
	for i, p in { V(-6.6, 2, -6.2), V(-4.8, 2.5, -5.9), V(6, 3.7, -5.2) } do -- finds
		Kit.block(
			m,
			C(p) * A(i, i * 1.7, 0.6),
			Vector3.one * 1.1,
			tiny(look(({ rgb(98, 206, 226), rgb(250, 196, 70), rgb(232, 120, 190) })[i]))
		)
	end
	-- teaspoon shovel
	Kit.limb(m, V(-5.4, 1, -5.6), V(-4, 10.4, -3.4), 0.7, M.metal)
	Kit.egg(m, C(-3.8, 11.6, -3.1) * A(0.2, 0.3, -0.15), V(2.6, 3.6, 0.7), M.metal)
	-- walnut-shell barrow
	Kit.egg(m, C(5.4, 1.9, -5.4), V(4, 2.4, 5), M.twig)
	Kit.egg(m, C(5.4, 2.7, -5.4), V(3.4, 2, 4.4), tiny(look(Soil.light, Enum.Material.Ground)))
	M.disc(m, C(5.4, 0.9, -7.8) * A(0, math.pi / 2, 0), 1.8, 0.6, M.barkDark)
	for _, x in { -1, 1 } do
		Kit.limb(m, V(5.4 + x * 1.2, 1.8, -4), V(5.4 + x * 1.4, 2.6, -1.4), 0.35, tiny(M.wood))
	end
	-- acorn-cap hard hat with a lamp
	Kit.egg(m, C(0, 5.6, 1.4), V(7.4, 5.2, 7.4), look(c.colony))
	Kit.cylinder(m, C(0, 5.7, 1.2), 0.6, 8.6, look(c.colony))
	M.disc(m, C(0, 6.9, -2.3), 1.9, 0.9, M.glow(Soil.lamp))
end

function B.tunnel_school(m, c)
	local frame = look(rgb(64, 178, 106))
	Soil.pad(m, 20.6, 20.6)
	-- a toy ant farm
	Kit.block(m, C(0, 1.2, 2), V(18.4, 2.4, 9), Kit.studded(solid(frame), "all"))
	Kit.block(m, C(0, 14.2, 2), V(18.4, 1.6, 7), Kit.studded(solid(frame), "all"))
	Kit.block(m, C(0, 7, 2), V(16, 10, 3.6), solid(look(rgb(210, 160, 96), Enum.Material.Sand)))
	Kit.block(
		m,
		C(0, 12.6, 2),
		V(16, 1.8, 3.4),
		look(rgb(190, 224, 236), Enum.Material.Glass, { transparency = 0.4 })
	)
	Kit.block(m, C(0, 11.78, 2), V(16, 0.88, 4.04), tiny(M.leaf))
	for _, x in { -1, 1 } do
		Kit.block(m, C(x * 8.6, 7.8, 2), V(1.6, 12, 6), Kit.studded(solid(frame), "all"))
		Kit.egg(m, C(x * 7.4, 0.8, -6), V(3.6, 3, 3), look(Soil.light, Enum.Material.Ground))
		Soil.pennant(m, C(x * 8.6, 15, 2) * A(0, if x < 0 then math.pi else 0, 0), 4.6, c.colony)
	end
	local paths = {
		{ V(0, 3, 0), V(-3.4, 6, 0) },
		{ V(-3.4, 6, 0), V(3, 7.6, 0) },
		{ V(3, 7.6, 0), V(5.4, 4.6, 0) },
		{ V(-3.4, 6, 0), V(-5.4, 10.4, 0) },
		{ V(3, 7.6, 0), V(2, 11, 0) },
	}
	for _, p in paths do -- tunnels behind the glass
		Kit.limb(m, p[1], p[2], 1.1, tiny(M.hole))
	end
	for _, p in { V(-5.6, 7.4, -0.1), V(5.4, 4.4, -0.1), V(5, 9.4, -0.1) } do
		Kit.egg(m, C(p), V(2.8, 2, 1), tiny(M.hole))
		Kit.ball(m, C(p + V(0.4, -0.1, -0.4)), 0.9, M.glow(Soil.lamp))
	end
	Kit.limb(m, V(3, 7.6, 0), V(5, 9.4, 0), 1, tiny(M.hole))
	Kit.block(
		m,
		C(0, 7.6, -0.7),
		V(15.8, 10.4, 0.2),
		look(rgb(214, 238, 246), Enum.Material.Glass, { transparency = 0.75, shadow = false })
	)
	Soil.door(m, C(0, 0, -5.4), 4, 5, Soil.mid, c.colony)
	Props.face(m, C(7.4, 3.4, -6.4) * A(0, 0.25, 0), 3, Props.ant) -- a pupil popping up
	M.shield(m, C(0, 14.2, -1.7), 3, c.colony, M.gold)
end

function B.granary(m, c)
	local straw, corn = look(rgb(226, 188, 96), Enum.Material.Grass), look(rgb(250, 202, 62))
	Soil.pad(m, 23.4, 23.4)
	Kit.ring(C(0, 1.4, 1.6) * A(0, math.pi / 6, 0), 6, 6.2, function(_, cf) -- staddle stones
		Kit.cylinder(m, cf, 2.8, 2, M.stone)
	end)
	Kit.cylinder(m, C(0, 3.2, 1.6), 1.2, 16, solid(M.wood))
	Kit.cylinder(m, C(0, 7.6, 1.6), 8, 13.6, solid(M.twig))
	for _, y in { 5, 7.6, 10.2 } do -- woven hoops
		Kit.cylinder(m, C(0, y, 1.6), 0.7, 14.2, tiny(if y == 7.6 then M.cloth(c.colony) else M.wood))
	end
	for i = 0, 3 do -- thatch
		Kit.cylinder(m, C(0, 12.2 + i * 1.5, 1.6), 1.7, 17.6 - i * 4.4, straw)
	end
	M.spike(m, V(0, 16, 1.6), V(0, 20.4, 1.6), 1.8, straw)
	Soil.door(m, C(0, 3.6, -5.2), 4.4, 3, M.barkDark.color :: Color3, c.colony)
	Kit.wedge(m, C(0, 1.8, -8.6), V(4.6, 3.6, 5.4), solid(M.wood)) -- ramp
	for i, p in { V(-6.4, 1, -7), V(-8.4, 0.9, -5), V(-7, 2.6, -5.6), V(-4.6, 0.7, -8.2) } do -- spilled kernels
		Kit.egg(m, C(p) * A(0.4, i, 0.2), V(2.6, 2.2, 2), corn)
	end
	-- corn cob leaning on the wall
	Kit.egg(m, C(8.4, 4, -4) * A(-0.25, 0, 0.12), V(3.6, 9.6, 3.6), corn)
	for _, x in { -1, 1 } do
		M.spike(m, V(8.6, -0.4, -5), V(8.6 + x * 2, 5, -5.4 + x), 2, M.leaf, 0.7)
	end
	Soil.pennant(m, C(-7.4, 3.6, 6), 9, c.colony, 1.2)
end

-- Aura markers share a scent ring on the ground; everything above it is different per marker.
local function scentRing(m: Model, d: number, color: Color3)
	Kit.cylinder(m, C(0, 0.18, 0), 0.52, d, tiny(look(Kit.shade(color, -0.35), Enum.Material.Ground)))
	Kit.cylinder(m, C(0, 0.3, 0), 0.72, d * 0.86, M.glow(color))
	Kit.cylinder(m, C(0, 0.4, 0), 0.96, d * 0.76, tiny(look(Soil.dark, Enum.Material.Ground)))
end

function B.scent_marker_work(m, c)
	local green = rgb(120, 235, 80)
	scentRing(m, 11.6, green)
	Kit.limb(m, V(0, 0, 0), V(0, 6.6, 0), 1.3, solid(M.leafDark)) -- a sprout
	Kit.ring(C(0, 6, 0), 5, 0.3, function(i, cf)
		M.leafBlade(
			m,
			cf.Position,
			(cf * C(0, 2 + i % 2, -4.8)).Position,
			3.4,
			if i % 2 == 0 then M.leafDark else M.leaf
		)
	end)
	Kit.ring(C(0, 1.4, 0) * A(0, 0.6, 0), 3, 0.3, function(_, cf)
		M.leafBlade(m, cf.Position, (cf * C(0, 0.8, -3.6)).Position, 2.2, M.leaf)
	end)
	Kit.light(Kit.ball(m, C(0, 9, 0), 2.8, M.glow(green, "Bob")), green, 14, 1)
	Kit.cylinder(m, C(0, 3.8, 0), 0.7, 1.8, tiny(M.cloth(c.colony)))
end

function B.scent_marker_war(m, c)
	local red = rgb(255, 66, 46)
	scentRing(m, 11.6, red)
	Kit.egg(m, C(0, 0.8, 0), V(6.4, 3.6, 6.4), solid(M.stoneDark))
	Kit.ring(C(0, 0, 0), 3, 0, function(_, cf) -- claw of thorns
		M.horn(m, {
			(cf * C(0, 0.6, -2)).Position,
			(cf * C(0, 4.4, -4)).Position,
			(cf * C(0, 8, -3.4)).Position,
			(cf * C(0, 10.4, -1)).Position,
		}, 1.5, M.black)
	end)
	Kit.light(Kit.ball(m, C(0, 5.8, 0), 3.4, M.glow(red, "Bob")), red, 14, 1)
	Kit.cylinder(m, C(0, 2.3, 0), 0.8, 4.4, tiny(M.cloth(c.colony)))
end

function B.scent_marker_shell(m, c)
	local blue = rgb(70, 170, 255)
	local shell, inner = look(rgb(96, 150, 206), nil, { reflectance = 0.08 }), look(rgb(236, 240, 250))
	scentRing(m, 11.6, blue)
	Kit.cylinder(m, C(0, 1.8, 0), 3.6, 3.6, solid(M.stone))
	Kit.egg(m, C(0, 4, -0.2), V(9.4, 3, 8.4), shell) -- open scallop with a glowing pearl
	Kit.egg(m, C(0, 4.7, -0.3), V(8, 2.4, 7), tiny(inner))
	for i = -3, 3 do
		local a = i * 0.32
		M.spike(
			m,
			V(math.sin(a) * 0.6, 3.6, 2.4),
			V(math.sin(a) * 6.2, 4.4 + math.cos(a) * 6.4, 4 + math.cos(a) * 0.6),
			3.3,
			if i % 2 == 0 then shell else inner,
			1.3
		)
	end
	Kit.light(Kit.ball(m, C(0, 6.6, -0.6), 3, M.glow(blue, "Bob")), blue, 14, 1)
	Kit.cylinder(m, C(0, 1.9, 0), 0.8, 3.9, tiny(M.cloth(c.colony)))
end

function B.elder_marker(m, c)
	local purple = rgb(190, 110, 255)
	scentRing(m, 14.6, purple)
	for i = 0, 3 do -- twisted standing stone
		local w = 5 - i * 0.6
		Kit.block(
			m,
			C(0, 1.6 + i * 3, 0) * A(0, i * 0.35, 0),
			V(w, 3.2, w),
			Kit.studded(
				solid(if i % 2 == 0 then M.stone else M.stoneDark),
				if i % 2 == 0 then "inlet" else "top"
			)
		)
	end
	Kit.ring(C(0, 1.5, 0) * A(0, math.pi / 4, 0), 4, 5.4, function(i, cf)
		Kit.block(m, cf * A(0.1, 0, 0), V(2.2, 4 + i % 2, 1.4), M.stoneDark)
		M.disc(m, cf * C(0, 0.6, -0.8) * A(0.1, 0, 0), 1, 0.3, M.glow(purple))
	end)
	for i, y in { 4.7, 10.7 } do
		Kit.block(m, C(0, y, 0) * A(0, 0.2 + i * 0.35, 0), V(5.6 - i * 0.5, 0.7, 5.6 - i * 0.5), tiny(M.gold))
	end
	for _, x in { -1, 1 } do -- elder's antennae
		M.horn(m, { V(x * 1, 12, 0), V(x * 3.6, 15.4, 0), V(x * 2.4, 18.6, 0) }, 1, M.gold)
	end
	Kit.light(Kit.ball(m, C(0, 15.6, 0), 3.4, M.glow(purple, "Bob")), purple, 20, 1.2)
	M.shield(m, C(0, 7.6, -2.6), 2.4, c.colony, M.gold)
end

function B.thinking_moss(m, c)
	local moss, deep =
		look(rgb(120, 190, 84), Enum.Material.Grass), look(rgb(74, 142, 70), Enum.Material.Grass)
	local idea = rgb(150, 255, 220)
	Soil.pad(m, 14.6, 14.6)
	Kit.egg(m, C(0, 1, 0), V(11, 5, 10), solid(M.stone))
	Kit.egg(m, C(0, 6, 0.4), V(9.4, 7.4, 10.4), deep)
	for _, x in { -1, 1 } do -- two mossy hemispheres
		Kit.egg(m, C(x * 2.5, 6.6, 0.4), V(5, 7.6, 10.4), moss)
		for i, z in { -3.4, 0.2, 3.8 } do
			Kit.egg(
				m,
				C(x * 3.4, 7.8 - math.abs(z) * 0.3, z) * A(0, x * (i - 2) * 0.5, 0),
				V(4.2, 3.6, 3),
				if i == 2 then deep else moss
			)
		end
		Kit.limb(m, V(x * 3.5, 2.4, -2.4), V(x * 5.6, 4.6, -4), 0.4, tiny(M.bone))
		Kit.egg(m, C(x * 5.6, 4.7, -4), V(2, 1.3, 2), tiny(look(c.colony)))
	end
	for i, p in { V(0, 11.6, 0), V(-2.6, 13.6, 0.6), V(1.4, 15, -0.4) } do -- rising thoughts
		Kit.ball(m, C(p), 0.9 + i * 0.45, M.glow(idea, "Bob"))
	end
	Kit.limb(m, V(0, 9, 0.4), V(0, 11.2, 0), 0.4, tiny(M.leaf))
	-- it is awake, and it has an idea
	for _, x in { -1, 1 } do
		Kit.egg(m, C(x * 1.7, 4.8, -4.7), V(2.5, 2.9, 1.8), tiny(look(Props.white)))
		Kit.egg(m, C(x * 1.5, 5.3, -5.25), V(1.4, 1.6, 1.1), tiny(look(Props.ink)))
		Kit.egg(m, C(x * 1.9, 6.7, -4.8) * A(0.3, 0, x * 0.3), V(3, 0.9, 1.5), tiny(deep))
	end
	Kit.egg(m, C(0, 2.6, -4.6), V(1.8, 0.9, 1), tiny(M.hole))
	for i, p in { V(-5.6, 0.6, -2.6), V(4.6, 0.5, -4.9) } do
		Kit.egg(m, C(p), V(2.4, 1.8, 2) * (1.1 - i * 0.15), M.stoneDark)
	end
end

function B.thorn_wall(m, c)
	local vine, thorn = look(rgb(92, 116, 56), Enum.Material.Wood), look(rgb(112, 62, 58))
	Soil.mound(m, C(0, 0, 0), V(11, 1.8, 11))
	Kit.cylinder(m, C(0, 5.6, 0), 11.2, 2.6, solid(M.barkDark))
	local last = V(0, 0, -2.9)
	for i = 1, 11 do -- bramble spiralling up the core
		local a = i * 0.8
		local r = 2.9 - i * 0.12
		local p = V(-math.sin(a) * r, i * 1.02, -math.cos(a) * r)
		Kit.limb(m, last, p, 1.3, vine)
		if i > 1 and i < 11 then
			M.spike(m, p * V(0.7, 1, 0.7), p * V(2.1, 1, 2.1) + V(0, 1, 0), 0.75, thorn)
		end
		last = p
	end
	Kit.cylinder(m, C(0, 11, 0), 0.9, 4.6, tiny(M.cloth(c.colony)))
	Kit.ring(C(0, 11, 0), 5, 1.4, function(_, cf) -- crown of thorns
		M.spike(m, cf.Position, (cf * C(0, 3.2, -3)).Position, 0.8, thorn)
	end)
	M.spike(m, V(0, 9, 0), V(0, 17, 0), 1.3, thorn)
	Kit.ball(m, C(0, 9, -2.2), 1.6, M.glow(rgb(255, 214, 80)))
end

function B.council_hill(m, c)
	Soil.pad(m, 26, 26)
	Soil.mound(m, C(0, 0, 1), V(25, 5, 23), Soil.light)
	Kit.cylinder(m, C(0, 4.4, 1), 1.4, 15, solid(M.leaf)) -- trodden lawn on top
	Kit.cylinder(m, C(0, 4.95, 1), 0.6, 7, tiny(look(rgb(214, 178, 124), Enum.Material.Ground)))
	Soil.door(m, C(0, 0, -10.6), 4.4, 4, Soil.dark, c.colony)
	for _, x in { -1, 1 } do
		Soil.lantern(m, C(x * 3, 3.6, -10.4), 1.5, Soil.lamp)
	end
	-- a round of pebble seats, one per colony
	Kit.ring(C(0, 5.6, 1), 5, 5.2, function(i, cf)
		if i > 1 then -- the gap faces the path
			Kit.egg(m, cf, V(3.4, 2.2, 2.8), if i % 2 == 0 then M.stone else M.stoneDark)
			if i == 3 or i == 4 then -- two elders already in their places
				local at = C(cf.Position + V(0, 2, 0))
				Props.face(
					m,
					at * A(0, i * 0.3 - 1.05, 0),
					2.8,
					if i == 3 then Props.ant else rgb(150, 76, 60)
				)
			end
		end
	end)
	Kit.cylinder(m, C(0, 6.4, 1), 3, 2.4, M.bark) -- speaker's stump
	Kit.ball(m, C(0, 9.2, 1), 1.8, M.glow(rgb(255, 190, 70), "Bob"))
	-- banners of many colonies, ours the tallest
	for i, color in { rgb(58, 134, 232), rgb(246, 178, 44), rgb(160, 90, 220), rgb(82, 184, 82) } do
		local side = if i <= 2 then -1 else 1
		local z = if i % 2 == 0 then 7.4 else 1.5
		Soil.pennant(m, C(side * 8, 3.4, z) * A(0, if side < 0 then math.pi else 0, 0), 9.5, color, 1.7)
	end
	M.standard(m, C(0, 4.4, 7.6), 14.5, 4.2, 5.4, c.colony)
end

return B
