--!strict
-- Workshops, courts, trade and the rarest auras.
local Kit = require(script.Parent.Parent.Kit)
local M = require(script.Parent.Parent.BuildingParts.Military)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)
local Props = require(script.Parent.Parent.BuildingParts.Props)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb, look, solid, tiny = Kit.rgb, M.look, M.solid, M.tiny
local B: { [string]: M.Builder } = {}

local function gear(m: Model, cf: CFrame, d: number, l: Kit.Look) -- watch cog facing -Z: 6 parts
	M.disc(m, cf, d, 0.7, l)
	for i = 0, 3 do
		Kit.block(m, cf * A(0, 0, i * math.pi / 4), V(d * 1.24, d * 0.17, 0.6), l)
	end
	M.disc(m, cf * C(0, 0, -0.3), d * 0.34, 0.8, tiny(M.barkDark))
end

function B.tinker_burrow(m, c)
	local tin, brass =
		look(rgb(108, 162, 170), Enum.Material.Metal), look(rgb(214, 160, 70), Enum.Material.Metal)
	Soil.pad(m, 23.6, 20.6)
	Kit.cylinder(m, C(0, 5, 2.4), 10, 14.6, solid(tin)) -- old tin
	for _, y in { 1, 9.6 } do
		Kit.cylinder(m, C(0, y, 2.4), 1, 15.6, M.metal)
	end
	Kit.cylinder(m, C(0, 6.6, 2.4), 2, 14.9, tiny(look(c.colony)))
	Soil.door(m, C(0, 0, -6.4), 4.6, 4, brass.color :: Color3, M.metal.color :: Color3)
	gear(m, C(-6.4, 7, -4.4) * A(0, 0.35, 0), 5.4, brass)
	gear(m, C(6.8, 9.6, -3.6) * A(0, -0.5, 0.2), 6.6, M.metal)
	Props.face(m, C(0, 2, -6.9), 3.1, Props.ant) -- the tinker
	-- wind-up key turning on the lid
	Kit.cylinder(m, C(0, 11, 2.4), 2.6, 1.4, brass)
	for _, x in { -1, 1 } do
		M.disc(m, C(x * 1.9, 13.8, 2.4), 4, 0.8, brass)
		M.disc(m, C(x * 1.9, 13.8, 2.4), 1.8, 0.9, tiny(M.barkDark))
	end
	Kit.cylinder(m, C(-4.6, 12.4, 6), 5, 2.2, M.stoneDark) -- chimney
	Kit.ball(
		m,
		C(-4.6, 15.4, 6),
		2.4,
		look(rgb(236, 232, 226), nil, { transparency = 0.3, shadow = false, name = "Bob" })
	)
	Kit.cylinder(m, C(8.4, 1.1, -6.4), 0.8, 4.4, M.metal) -- screw stool
	Kit.cylinder(m, C(8.4, 0.4, -6.4), 1.2, 1.4, M.metal)
	Kit.block(m, C(8.4, 1.5, -6.4) * A(0, 0.6, 0), V(3.4, 0.2, 0.7), tiny(M.barkDark))
	Kit.limb(m, V(-9.4, 0, -4.6), V(-8.6, 7.4, -3), 0.8, look(rgb(206, 52, 44))) -- paint brush
	Kit.egg(m, C(-8.5, 8.4, -2.8), V(1.4, 3, 1.4), M.bone)
end

function B.queens_court(m, c)
	local petal, blush =
		look(rgb(244, 130, 164), Enum.Material.Fabric), look(rgb(252, 186, 204), Enum.Material.Fabric)
	Kit.cylinder(m, C(0, 0.6, 0), 1.2, 29, solid(M.bone))
	Kit.cylinder(m, C(0, 1.6, 1.4), 1.2, 22, solid(blush))
	Kit.cylinder(m, C(0, 2.6, 2.4), 1.2, 15, solid(M.bone))
	for i, z in { -12.4, -9.4, -4.6 } do -- carpet down the steps
		Kit.block(
			m,
			C(0, 0.3 + i * 0.98, z + 1),
			V(5, 0.4, if i == 3 then 6 else 4.4),
			tiny(M.cloth(c.colony))
		)
	end
	-- rose-petal shell behind the throne
	for i, a in { -1.45, 1.45, -0.8, 0.8, 0 } do
		local dir = A(0, a, 0)
		Kit.egg(
			m,
			C(0, 9.6, 2.4) * dir * C(0, 0, 6.4) * A(0.22, 0, 0),
			V(10.4, 14 + i * 1.5, 1.6),
			if i <= 2 then petal elseif i <= 4 then blush else petal
		)
	end
	-- throne
	Kit.block(m, C(0, 4.4, 3.6), V(6, 2.6, 4.6), solid(M.gold))
	Kit.egg(m, C(0, 5.9, 3.2), V(5, 1.6, 4.2), M.cloth(c.colony))
	Kit.block(m, C(0, 8.6, 5.6), V(5.6, 7, 0.9), M.gold)
	Kit.block(m, C(0, 8.4, 5.2), V(4.2, 5.6, 0.6), tiny(M.cloth(c.colony)))
	for _, x in { -1, 1 } do
		Kit.block(m, C(x * 2.8, 6.4, 3.4), V(0.9, 1.6, 4.2), M.gold)
		Kit.ball(m, C(x * 2.8, 12.4, 5.6), 1.6, M.gold)
	end
	-- floating crown over it all
	Kit.cylinder(m, C(0, 19.8, 4), 1.6, 6.6, M.gold)
	Kit.cylinder(m, C(0, 20.6, 4), 0.4, 5.6, tiny(M.cloth(c.colony)))
	Kit.ring(C(0, 20.4, 4), 6, 2.9, function(i, cf)
		M.spike(m, cf.Position - V(0, 0.8, 0), (cf * C(0, 3.2, -0.5)).Position, 1.6, M.gold, 0.7)
		if i % 2 == 1 then
			Kit.ball(m, cf * C(0, -0.6, -0.4), 0.9, M.glow(rgb(255, 110, 130)))
		end
	end)
	Kit.cylinder(m, C(0, 17.4, 7), 5, 0.8, M.gold)
	Kit.limb(m, V(0, 19.4, 7), V(0, 19.6, 3), 0.8, M.gold)
	for _, x in { -1, 1 } do
		Kit.cylinder(m, C(x * 10.4, 3.6, -7.4), 5, 1.6, M.bone) -- pearl lamps
		Kit.light(
			Kit.ball(m, C(x * 10.4, 7.2, -7.4), 2.8, M.glow(rgb(255, 236, 210))),
			rgb(255, 220, 190),
			14,
			0.8
		)
		M.standard(m, C(x * 12, 0.6, 2), 13, 3.4, 7, c.colony)
	end
end

function B.market_runner(m, c)
	local cream = look(rgb(250, 240, 214), Enum.Material.Fabric)
	Soil.pad(m, 20.6, 17.6)
	Kit.block(m, C(0, 0.4, 1), V(18, 0.8, 13), solid(M.wood))
	for _, x in { -1, 1 } do
		for _, z in { -4.6, 6.4 } do
			Kit.cylinder(m, C(x * 8.2, 5.6, z), if z < 0 then 9.4 else 11.8, 0.9, M.twig)
		end
	end
	Kit.block(m, C(0, 6, 6.6), V(16, 10.6, 0.6), solid(M.wood))
	for i = -3, 3 do -- striped awning
		local l = if i % 2 == 0 then M.cloth(c.colony) else cream
		Kit.block(m, C(i * 2.7, 11, 0.4) * A(math.rad(-13), 0, 0), V(2.7, 0.5, 14), l)
		M.disc(m, C(i * 2.7, 9.1, -6.5), 2.7, 0.45, tiny(l))
	end
	for _, x in { -1, 1 } do -- counters either side of the way in
		Kit.block(m, C(x * 5.8, 2.2, -2.6), V(5, 3, 3), solid(M.bark))
		Kit.egg(
			m,
			C(x * 5.8, 4.2, -2.6),
			V(3.8, 2, 2.4),
			look(if x < 0 then rgb(230, 70, 80) else rgb(120, 180, 70))
		)
	end
	Kit.cylinder(m, C(-6.6, 2, 3.4), 2.4, 3.4, look(rgb(250, 202, 62)))
	Kit.block(m, C(5.6, 2.3, 3.8), V(3.6, 3, 3.6), M.look(rgb(196, 150, 100), Enum.Material.Cardboard))
	Kit.block(m, C(5.6, 2.35, 3.8), V(0.6, 3.05, 3.7), tiny(M.cloth(c.colony)))
	-- the runner, ready to serve
	Kit.egg(m, C(0, 2.6, -1), V(3.4, 4.4, 3.2), look(rgb(150, 92, 60)))
	Props.face(m, C(0, 5.9, -1.6), 4.2, rgb(182, 112, 70))
	Kit.cylinder(m, C(0, 4.3, -1.2), 0.7, 3.2, tiny(M.cloth(c.colony)))
	-- button sign with a running stripe
	Kit.limb(m, V(0, 11.4, 6.6), V(0, 15, 6.2), 0.8, M.twig)
	M.disc(m, C(0, 16, 5.8), 6.6, 0.9, look(rgb(70, 170, 200)))
	M.disc(m, C(0, 16, 5.6), 5, 0.9, tiny(look(rgb(120, 208, 230))))
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			M.disc(m, C(x * 0.9, 16 + y * 0.9, 5.4), 0.9, 0.9, tiny(M.hole))
		end
	end
end

function B.war_table(m, c)
	local enemy = rgb(80, 86, 110)
	Soil.pad(m, 23.4, 23.4)
	Kit.cylinder(m, C(0, 1.8, 0.6), 3.6, 7, solid(M.barkDark))
	Kit.cylinder(m, C(0, 4.2, 0.6), 1.4, 18, solid(look(rgb(196, 60, 60)))) -- poker-chip table
	Kit.ring(C(0, 4.2, 0.6), 8, 8.7, function(_, cf)
		Kit.block(m, cf, V(3, 1.44, 1), tiny(M.bone))
	end)
	Kit.cylinder(m, C(0, 5, 0.6), 0.6, 15, look(rgb(128, 178, 84), Enum.Material.Grass)) -- model yard
	Kit.egg(m, C(3, 5.3, 2.6), V(6, 0.5, 4.4), tiny(look(rgb(70, 160, 220), Enum.Material.Glass)))
	Kit.egg(m, C(-3.4, 5.2, 3), V(5, 4, 4.4), tiny(look(Soil.mid, Enum.Material.Ground)))
	Kit.egg(m, C(2, 5.2, -3), V(3.4, 2.6, 3.4), tiny(look(Soil.light, Enum.Material.Ground)))
	Kit.egg(m, C(-3.6, 5.2, -2.8), V(2.4, 1.6, 2.4), tiny(M.stone))
	Soil.pennant(m, C(-3.4, 6.6, 3), 5, c.colony, 1.1)
	Soil.pennant(m, C(2, 6, -3), 4, enemy)
	Soil.pennant(m, C(-3.6, 5.6, -2.8), 3.4, c.colony, 0.8)
	Kit.cylinder(m, C(0, 0.9, 0.6), 1, 10, tiny(M.gold))
	Props.face(m, C(5, 6.6, -1) * A(0, 0.4, 0), 2.4, c.colony) -- playing pieces
	Props.face(m, C(-1.4, 6.5, -5) * A(0, 0.1, 0), 2.2, enemy)
	Kit.limb(m, V(-2.2, 5.6, 1), V(1, 5.6, -2), 0.3, M.glow(rgb(255, 230, 90), "Route"))
	-- spyglass on a tripod
	for i = 0, 2 do
		local foot = A(0, i * 2.1, 0) * V(0, 0, 2.6)
		Kit.limb(m, V(8.4 + foot.X, 0, 6 + foot.Z), V(8.4, 8, 6), 0.5, M.twig)
	end
	Kit.limb(m, V(8.8, 7.6, 8), V(7.4, 10, 2.6), 1.6, M.gold)
	Kit.limb(m, V(7.7, 9.5, 3.8), V(7, 10.8, 0.8), 2.2, M.gold)
	Kit.ball(m, C(7, 10.8, 0.9), 1.9, tiny(look(rgb(190, 235, 250), Enum.Material.Glass)))
	for i, p in { V(-9.6, 1.4, -5.4), V(9.6, 1.4, -5.4), V(-9.6, 1.4, 6) } do -- dice stools
		Kit.block(m, C(p) * A(0, i * 0.5, 0), V(2.8, 2.8, 2.8), solid(M.bone))
		Kit.egg(m, C(p + V(0, 1.4, 0)), V(1, 0.3, 1), tiny(look(c.colony)))
	end
	M.standard(m, C(0, 0, 10), 14, 5, 7, c.colony)
end

function B.amber_seep(m, c)
	local amber, glow =
		look(rgb(255, 158, 30), Enum.Material.Glass, { transparency = 0.2, reflectance = 0.12 }),
		rgb(255, 176, 50)
	Soil.pad(m, 20.6, 20.6)
	Kit.cylinder(m, C(0, 7, 4), 14, 10, solid(M.bark)) -- pine stump
	Kit.cylinder(m, C(0, 14.2, 4), 0.8, 10.6, M.wood)
	Kit.cylinder(m, C(0, 14.5, 4), 0.6, 7, tiny(M.twig))
	Kit.cylinder(m, C(0, 14.7, 4), 0.6, 3.4, tiny(M.wood))
	for i, p in { V(-9, 0, 5), V(9, 0, 4), V(5, 0, -4.6), V(-5.4, 0, -4), V(0, 0, 10) } do
		M.spike(m, V(p.X * 0.3, 5.4 + i % 2, 4 + (p.Z - 4) * 0.3), p, 3.6, if i > 2 then M.twig else M.bark)
	end
	-- a branch with fresh needles
	Kit.limb(m, V(3.4, 10, 3), V(8, 14.4, 1), 2, M.bark)
	for i, tip in { V(10.4, 18, 0), V(7.4, 18.6, 2), V(11, 14.6, -1) } do
		M.spike(m, V(7.6, 13.6, 1.2), tip, 2, if i % 2 == 0 then M.leaf else M.leafDark, 0.8)
	end
	-- the hollow glows from inside
	Kit.egg(m, C(0, 10.4, -0.9), V(5.4, 7.6, 1.8), tiny(M.barkDark))
	Kit.egg(m, C(0, 10.4, -1.3), V(4, 6, 1.6), M.glow(glow))
	-- sap running into a gold-rimmed pool
	M.spike(m, V(0, 12.6, -1.2), V(0, 0.6, -3.4), 3.4, amber, 2)
	M.spike(m, V(-3, 12, -0.4), V(-2.6, 4.2, -1.8), 1.7, amber)
	M.spike(m, V(3, 11, -0.4), V(2.8, 5.4, -1.6), 1.4, amber)
	Kit.cylinder(m, C(0, 0.5, -5.4), 1, 9.6, M.stoneDark)
	Kit.cylinder(m, C(0, 0.7, -5.4), 1, 8.8, tiny(M.gold))
	local pool = Kit.cylinder(m, C(0, 0.9, -5.4), 0.8, 7.8, M.glow(glow))
	Kit.light(pool, glow, 18, 1)
	-- a gnat caught long ago, still looking surprised
	Kit.egg(m, C(-7, 3, -6.2) * A(0, 0.3, 0.2), V(5, 6.4, 5), amber)
	Kit.egg(m, C(-7, 2.4, -6.2) * A(0, 0, 0.5), V(1.1, 2.4, 1.1), tiny(M.black))
	Props.face(m, C(-6.8, 4, -6.8) * A(0, 0.25, 0.1), 1.7, rgb(92, 62, 66))
	-- cut gems set out for collection
	for i, p in { V(6.8, 0, -6.4), V(5, 0, -8), V(8.4, 0, -4.4) } do
		Props.crystal(m, C(p) * A(0.1, i * 0.9, i * 0.12 - 0.24), 4.6 - i * 0.7, 1.7, amber)
	end
	for i, p in { V(-5, 10, 4.6), V(-5.2, 7.4, 3) } do -- bracket fungus steps
		Kit.egg(m, C(p), V(4.4, 1.1, 4.4), tiny(look(rgb(244, 206, 130))))
		Kit.egg(m, C(p + V(0, 0.4, 0)), V(3.4 - i * 0.2, 0.9, 3.4), tiny(look(rgb(222, 120, 60))))
	end
	Kit.ball(m, C(0, 3.4, -4.4), 1.2, M.glow(glow, "Bob"))
	Kit.cylinder(m, C(0, 12.7, 4), 1, 10.3, tiny(M.cloth(c.colony)))
	Soil.pennant(m, C(-3, 14, 6), 5, c.colony, 1.3)
end

function B.swap_post(m, c)
	local card = look(rgb(206, 160, 108), Enum.Material.Cardboard)
	local wing = look(rgb(228, 214, 186), Enum.Material.Fabric)
	Soil.pad(m, 17.6, 17.6)
	Kit.cylinder(m, C(0, 5, 3), 10, 1.6, solid(M.twig))
	-- letterbox
	Kit.block(m, C(0, 5.6, 1.4), V(5.6, 3.6, 6), solid(look(c.colony)))
	Kit.limb(m, V(0, 7.4, -1.6), V(0, 7.4, 4.4), 5.6, look(c.colony))
	Kit.block(m, C(0, 6.6, -1.75), V(4, 0.8, 0.3), tiny(M.hole))
	Kit.block(m, C(0, 5, -1.9), V(3, 2, 0.2) * 0.9, tiny(M.silk))
	Kit.cylinder(m, C(0, 10.4, 3), 0.8, 6.4, M.wood)
	-- moth courier
	Kit.egg(
		m,
		C(0, 12.2, 2.4) * A(0.25, 0, 0),
		V(2.4, 2.6, 4.6),
		look(rgb(176, 140, 104), Enum.Material.Fabric)
	)
	Kit.ball(m, C(0, 12.9, -0.2), 2, look(rgb(228, 214, 186), Enum.Material.Fabric))
	for _, x in { -1, 1 } do
		M.leafBlade(m, V(x * 0.6, 13, 1.6), V(x * 7.4, 15.4, 3.4), 4.6, wing, V(0, 1, -0.4))
		M.leafBlade(
			m,
			V(x * 0.6, 12.8, 2.6),
			V(x * 5, 13.4, 6.2),
			3.6,
			look(rgb(204, 178, 140), Enum.Material.Fabric),
			V(0, 1, -0.4)
		)
		M.disc(m, C(x * 4.8, 14.8, 2.7) * A(1.2, 0, 0), 1.4, 0.7, tiny(look(c.colony)))
		Kit.ball(m, C(x * 0.7, 13.2, -0.9), 0.7, tiny(M.black))
		M.spike(m, V(x * 0.4, 13.4, -0.4), V(x * 1.8, 15.4, -1.6), 0.4, tiny(M.barkDark))
	end
	-- parcels tied with string
	for i, p in { V(-5.6, 1.7, -1.6), V(5.8, 2.1, 0.6), V(5.4, 5, 0.8) } do
		local s = if i == 2 then 4.2 elseif i == 1 then 3.4 else 2.4
		local cf = C(p.X, p.Y, p.Z) * A(0, i * 0.4, 0)
		Kit.block(m, cf, V(s, s, s), solid(card))
		Kit.block(m, cf, V(s + 0.1, s + 0.1, 0.4), tiny(M.silk))
		Kit.block(m, cf, V(0.4, s + 0.12, s + 0.1), tiny(M.silk))
	end
	Kit.block(m, C(-5.4, 0.7, -6) * A(0, 0.4, 0), V(4, 0.3, 3), tiny(M.silk)) -- postage stamp
	Kit.block(m, C(-5.4, 0.8, -6) * A(0, 0.4, 0), V(3, 0.3, 2.2), tiny(look(c.colony)))
end

function B.mutation_pool(m, c)
	local ooze, magenta = rgb(110, 255, 120), rgb(255, 80, 200)
	local egg = look(rgb(232, 240, 226))
	Soil.pad(m, 23.6, 23.6, rgb(74, 70, 84))
	Kit.cylinder(m, C(0, 1.2, 0), 2.4, 17, solid(egg)) -- cracked eggshell basin
	Kit.cylinder(m, C(0, 2.2, 0), 1, 15, M.glow(ooze))
	Kit.ring(C(0, 2.8, 0) * A(0, math.pi / 9, 0), 9, 7.9, function(i, cf)
		if i ~= 1 and i ~= 9 then
			Kit.block(m, cf * A(-0.12, 0, (i % 2 - 0.5) * 0.24), V(5.4, 3 + i * 4 % 5 * 0.6, 0.8), egg)
		end
	end)
	for i = 0, 7 do -- double helix rising from the ooze
		local a = i * 0.62
		local p = V(math.cos(a) * 3, 3.4 + i * 2, math.sin(a) * 3)
		Kit.ball(m, C(p), 2, M.glow(ooze, "Bead"))
		Kit.ball(m, C(-p.X, p.Y, -p.Z), 2, M.glow(magenta, "Bead"))
		Kit.limb(m, p, V(-p.X, p.Y, -p.Z), 0.6, tiny(egg))
	end
	for i, p in { V(-4.6, 4, -3.6), V(4.8, 5.4, -2.4), V(-4, 6.6, 3.8) } do
		Kit.ball(
			m,
			C(p),
			1 + i * 0.3,
			look(
				rgb(190, 255, 190),
				Enum.Material.Glass,
				{ transparency = 0.4, shadow = false, name = "Bob" }
			)
		)
	end
	for _, x in { -1, 1 } do -- odd two-headed toadstools
		Kit.limb(m, V(x * 9.4, 0, 5), V(x * 9, 3.4, 5), 1.2, M.bone)
		Kit.limb(m, V(x * 9, 3, 5), V(x * 10, 5.4, 4), 0.8, M.bone)
		Kit.limb(m, V(x * 9, 3, 5), V(x * 7.8, 7, 6), 0.8, M.bone)
		Kit.egg(m, C(x * 10, 5.6, 4), V(3.4, 2.2, 3.4), look(magenta))
		Kit.egg(m, C(x * 7.8, 7.2, 6), V(4.4, 2.6, 4.4), look(rgb(90, 200, 220)))
		Soil.pennant(
			m,
			C(x * 9.4, 0, -5.4) * A(0, if x < 0 then math.pi else 0, 0) * C(-1, 0, 0),
			7,
			c.colony
		)
	end
end

function B.resin_dome(m, c)
	local resin = look(rgb(255, 170, 50), Enum.Material.Glass, { transparency = 0.45, reflectance = 0.1 })
	local glow = rgb(255, 190, 80)
	Kit.cylinder(m, C(0, 0.5, 0), 1, 26.4, solid(M.stoneDark))
	Kit.cylinder(m, C(0, 0.7, 0), 1, 23, tiny(look(Soil.mid, Enum.Material.Ground)))
	Kit.egg(m, C(0, 1, 0), V(23.6, 34, 23.6), resin)
	for i = 0, 3 do -- twig ribs over the resin
		M.arch(m, C(0, 0.6, 0) * A(0, (i + 0.5) * math.pi / 4, 0), 24, 17.6, 1, 6, M.bark)
	end
	Kit.cylinder(m, C(0, 18, 0), 1.6, 5, M.barkDark)
	Kit.cylinder(m, C(0, 18.4, 0), 1.6, 3.8, tiny(look(c.colony)))
	Kit.light(Kit.ball(m, C(0, 20.6, 0), 3.4, M.glow(glow)), glow, 30, 1.2)
	-- brood kept safe inside
	Kit.egg(m, C(0, 1.4, 1), V(11, 3.4, 9), M.leaf)
	for i, p in { V(-3, 4, 1), V(0, 4.4, 2.4), V(3, 4, 0.8), V(0, 3.8, -1.4) } do
		Kit.egg(m, C(p) * A(0, i, 0.3), V(2.6, 4.2, 2.6), tiny(M.silk))
	end
	Soil.door(m, C(0, 0.6, -12.6), 5, 3.4, M.barkDark.color :: Color3, c.colony)
	for _, x in { -1, 1 } do
		M.shield(m, C(x * 5.6, 3, -12.4) * A(0, x * -0.4, 0), 3.4, c.colony, M.gold)
		M.standard(m, C(x * 9.6, 0.8, -9) * A(0, x * -0.6, 0), 10, 2.6, 5, c.colony)
	end
end

return B
