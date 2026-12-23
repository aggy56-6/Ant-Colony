--!strict
-- Early and mid barracks, plus the smaller Amber ones. See BarracksElite for Mythic and above.
local Kit = require(script.Parent.Parent.Kit)
local M = require(script.Parent.Parent.BuildingParts.Military)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)
local Props = require(script.Parent.Parent.BuildingParts.Props)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb, look, solid, tiny = Kit.rgb, M.look, M.solid, M.tiny
local B: { [string]: M.Builder } = {}

function B.sentry_mound(m, c)
	Soil.mound(m, C(0, 0, 0.4), V(11, 3.8, 10.6), Soil.light)
	Soil.door(m, C(0, 0, -4.9), 2.6, 3, Soil.dark, c.colony)
	for _, x in { -1, 1 } do -- jaws framing the hole
		M.horn(m, { V(x * 1.7, 0.2, -5), V(x * 2.5, 2.5, -5.2), V(x * 0.7, 4, -5.4) }, 0.8, tiny(M.bone))
	end
	Kit.cylinder(m, C(0, 4, 0.6), 1, 6.2, solid(M.wood))
	Kit.ring(C(0, 6.2, 0.6) * A(0, math.pi / 4, 0), 4, 2.4, function(_, cf)
		Kit.cylinder(m, cf, 3.8, 0.5, M.bark)
	end)
	-- the sentry, always looking out
	Props.face(m, C(0, 5.7, -0.8), 3.2, Props.ant)
	Kit.cylinder(m, C(0, 8, 0.6), 0.5, 7, tiny(M.barkDark)) -- acorn-cap roof
	Kit.egg(m, C(0, 8.1, 0.6), V(6.6, 3.4, 6.6), M.bark)
	Soil.pennant(m, C(0, 9.4, 0.6), 3.4, c.colony, 0.9)
	Kit.block(m, C(0, 4, -2.5), V(3, 1.1, 0.3), tiny(look(c.colony)))
	Kit.egg(m, C(-4.2, 0.4, -3.4), V(1.6, 1.3, 1.4), tiny(M.stone))
end

function B.soldier_den(m, c)
	local flame = rgb(255, 168, 48)
	Soil.pad(m, 14.6, 14.6)
	Kit.limb(m, V(0, 1.9, -4.6), V(0, 1.9, 6.4), 8.6, solid(M.bark)) -- hollow log
	M.disc(m, C(0, 1.9, -4.55), 8, 0.5, M.wood)
	M.disc(m, C(0, 1.9, -4.7), 6.2, 0.5, tiny(look(Soil.hole)))
	Kit.cylinder(m, C(0, 1.9, 1.6) * A(math.pi / 2, 0, 0), 1.6, 8.9, tiny(M.cloth(c.colony))) -- war paint
	Kit.limb(m, V(2.4, 4, 3.5), V(4.6, 6.6, 2.8), 1.7, M.bark) -- broken branch
	M.disc(m, C(4.64, 6.64, 2.79) * CFrame.lookAt(Vector3.zero, V(2.2, 2.6, -0.7)), 1.3, 0.2, tiny(M.wood))
	Kit.egg(m, C(-1.6, 5.9, 4.2) * A(0, 0.3, 0.3), V(4.4, 1.2, 4), tiny(M.leaf))
	for _, x in { -1, 1 } do
		for i, z in { -1.6, 1.8, 5 } do
			M.spike(m, V(x * 4.8, -0.6, z + 0.5), V(x * 6.6, 4.4 - i * 0.4, z - 0.9), 1.3, M.bone)
		end
		M.spike(m, V(x * -2.4, 4.6, -4.95), V(x * 3.2, 8.8, -5.1), 0.9, M.bone) -- crossed thorns
		Kit.cylinder(m, C(x * 4.6, 2, -5.4), 4, 0.6, M.barkDark) -- torches
		Kit.egg(m, C(x * 4.6, 4.6, -5.4), V(1.2, 1.9, 1.2), M.glow(flame))
	end
	M.shield(m, C(0, 6.5, -5.4), 3.3, c.colony, M.gold)
	Soil.pennant(m, C(-2.4, 4.6, 5.2), 4.6, c.colony, 1.1)
end

function B.spitter_perch(m, c)
	local acid = rgb(170, 240, 40)
	Soil.mound(m, C(0, 0, 0), V(11.4, 1.8, 11.4), Soil.light)
	Kit.limb(m, V(0, 0, 0.8), V(0, 7, 0.8), 4.6, solid(M.bark)) -- stump
	for i, p in { V(-4.4, 0.4, -0.6), V(4.4, 0.4, 0), V(1.6, 0.4, 5), V(-2.4, 0.4, 4.6) } do
		M.spike(m, V(0, 3.2 + i * 0.2, 0.8), p, 2, M.bark)
	end
	Soil.door(m, C(0, 0.7, -2.4), 2.5, 2, M.barkDark.color :: Color3, c.colony)
	Kit.cylinder(m, C(0, 5.1, 0.8), 0.9, 4.95, tiny(M.cloth(c.colony)))
	Kit.cylinder(m, C(0, 7.4, 0.8), 1.4, 6, M.wood) -- acorn-cup acid bowl
	Kit.cylinder(m, C(0, 8.4, 0.8), 1.2, 7.4, M.wood)
	Kit.cylinder(m, C(0, 8.8, 0.8), 0.7, 6.2, M.glow(acid))
	for _, d in { V(-2.2, 6.6, -2.3), V(-1.2, 5.9, -2.75), V(2.4, 6.2, -2) } do
		M.spike(m, V(d.X, 9.3, d.Z), d, 0.7, M.glow(acid, "Drip"))
	end
	-- curled spout
	M.horn(m, { V(2.6, 1.3, 3), V(4.2, 8, 3.4), V(3.4, 11.6, 1.6), V(0.8, 12, 0.2) }, 1.1, M.leaf)
	Kit.ball(m, C(0.6, 11, 0.2), 1.3, M.glow(acid, "Bob"))
	Soil.pennant(m, C(-3.2, 1, 2.6), 9.5, c.colony)
end

function B.beetle_stable(m, c)
	local card = look(rgb(240, 222, 180), Enum.Material.Cardboard)
	Soil.pad(m, 20.6, 17.6)
	Kit.block(m, C(0, 0.35, 1.4), V(17, 0.7, 13), solid(card)) -- matchbox on its side
	Kit.block(m, C(0, 7.8, 0.8), V(18, 0.7, 14.4), solid(card))
	Kit.block(m, C(0, 4, 7.65), V(17, 6.9, 0.7), solid(look(rgb(112, 78, 54), Enum.Material.Cardboard)))
	Props.face(m, C(4.3, 3.7, -3) * A(0, 0.25, 0), 5.4, rgb(48, 128, 112)) -- waiting to be let out
	for _, x in { -1, 1 } do
		Kit.block(m, C(x * 8.6, 4, 1.2), V(0.7, 7, 13.4), solid(card))
		Kit.block(m, C(x * 9, 4, 1.4), V(0.34, 3.6, 12), tiny(look(rgb(122, 58, 50), Enum.Material.Sand))) -- striker
		Kit.egg(m, C(x * 4.3, 0.9, 2), V(7, 2.4, 10), tiny(look(rgb(250, 208, 92), Enum.Material.Grass))) -- straw
		Kit.cylinder(m, C(x * 9.2, 1.6, -6.9), 3.2, 0.8, M.bark) -- hitching post
		Kit.ball(m, C(x * 9.2, 3.4, -6.9), 1.2, tiny(look(c.colony)))
	end
	Kit.block(m, C(0, 4, 1.2), V(0.6, 7, 13), card)
	Kit.block(m, C(0, 8.3, 0.8), V(14, 0.5, 11), Kit.studded(look(c.colony)))
	Kit.block(m, C(0, 9.4, 1.8), V(5.4, 1.8, 6.6), Kit.studded(M.look(rgb(34, 118, 98)))) -- beetle on the label
	Kit.block(m, C(0, 10.6, 1.8), V(3.8, 0.9, 5), M.look(rgb(70, 160, 136)))
	Kit.block(m, C(0, 9.2, -2.6), V(3.4, 1.5, 2.3), M.look(rgb(28, 78, 86)))
	for _, x in { -1, 1 } do
		M.bar(m, V(x * 1.1, 9, -3.6), V(x * 0.7, 9, -5.2), 0.6, tiny(look(rgb(226, 190, 128))))
	end
	Kit.limb(m, V(9.3, 0.2, 4.6), V(9.9, 9.4, 6.8), 0.6, M.wood) -- spare match
	Kit.egg(m, C(9.9, 9.6, 6.85), V(1.2, 1.7, 1.2), tiny(look(rgb(206, 52, 44))))
end

function B.bullet_den(m, c)
	local army = look(rgb(92, 112, 62), nil, { reflectance = 0.04 })
	local sting = look(rgb(120, 26, 30), nil, { reflectance = 0.15 })
	Soil.pad(m, 20.6, 20.6)
	Kit.cylinder(m, C(0, 1.9, 1), 3.8, 13, solid(M.hole)) -- out of sight: what makes the helmet solid
	Kit.egg(m, C(0, 4, 1), V(17, 14, 17.6), army) -- toy soldier's helmet propped on pebbles
	Kit.cylinder(m, C(0, 3.8, 1), 0.9, 18.6, army)
	Kit.cylinder(m, C(0, 5.1, 1), 1.3, 17.5, M.cloth(c.colony))
	Kit.ring(C(0, 1.4, 1) * A(0, 0.72, 0), 6, 7.4, function(i, cf)
		Kit.egg(m, cf, V(4, 4.4 - (i % 3) * 0.3, 3.4), if i % 2 == 0 then M.stone else M.stoneDark)
	end)
	Soil.door(m, C(0, 0, -8.6), 4.4, 4, Soil.dark, sting.color :: Color3)
	for _, x in { -1, 1 } do
		M.spike(m, V(x * 3, -0.5, -8), V(x * 4.6, 6, -10), 1.4, sting)
		M.spike(m, V(x * 4, 5.4, 1), V(x * 10.2, 12.2, 0.2), 2, sting)
		M.spike(m, V(x * 2.4, 6.6, 3.6), V(x * 6, 14, 8.4), 1.9, sting)
	end
	M.shield(m, C(0, 7.3, -7.2) * A(math.rad(24), 0, 0), 3.6, c.colony, M.black)
	Kit.cylinder(m, C(0, 11, 1), 0.8, 4.4, M.black)
	Kit.cylinder(m, C(0, 5.8, 1), 0.4, 17.2, tiny(M.gold))
	Props.face(m, C(0, 2, -9), 3.3, rgb(96, 58, 50)) -- a guard at the door
	for _, x in { -1, 1 } do -- net full of leaves on the helmet
		Kit.egg(m, C(x * 5.6, 8, -4.4) * A(0.5, x * 0.6, x * -0.5), V(4, 0.8, 3), tiny(M.leaf))
		Kit.egg(m, C(x * 3.6, 9.7, -2.4) * A(0.4, x * 0.9, x * -0.3), V(3.4, 0.8, 2.6), tiny(M.leafDark))
	end
	M.horn(m, { V(0, 10.6, 1.4), V(0, 13.6, 2.4), V(0, 15.9, 1.6), V(0, 16.6, -3.8) }, 2, sting) -- stinger spike
	Kit.ball(m, C(0, 16.2, -4), 1, M.glow(rgb(255, 120, 40)))
end

function B.wing_roost(m, c)
	local seed = look(rgb(236, 190, 104), Enum.Material.Fabric)
	Soil.mound(m, C(0, 0, 1), V(20, 3.4, 19), Soil.light)
	Soil.door(m, C(0, 0, -8), 4, 4, Soil.mid, c.colony)
	Kit.limb(m, V(0, 1, 2), V(0, 10, 2), 3.2, solid(M.bark))
	for _, x in { -1, 1 } do
		Kit.limb(m, V(0, 4.4, 2), V(x * 7, 6.4, -3), 1.2, M.bark)
		M.leafBlade(m, V(x * 4, 6.4, -1), V(x * 11, 7, -6), 6.8, M.leaf) -- landing leaves
		Kit.limb(m, V(x * 4.6, 6.8, -1.6), V(x * 10.4, 7.3, -5.6), 0.35, tiny(look(rgb(176, 216, 132))))
		-- maple-seed wings, spread like the fliers that live here
		M.leafBlade(m, V(x * 1.4, 11, 3), V(x * 10.8, 20.4, 3.6), 6, seed, V(0, 0.2, 1))
		for i, up in { 0.35, 0.6 } do
			local at = V(x * 1.4, 11, 2.7):Lerp(V(x * 10.8, 20.4, 3.3), up)
			Kit.limb(m, at, at + V(x * 2.2, 0.4 + i * 0.3, 0), 0.3, tiny(M.twig))
		end
		Kit.limb(m, V(x * 1, 10.8, 2.7), V(x * 8.8, 19.2, 3.2), 0.7, tiny(M.twig))
		Kit.limb(m, V(x * 8.6, 6.6, -4), V(x * 8.6, 2.6, -4), 0.2, tiny(M.silk))
		M.banner(m, C(x * 6.6, 5.8, -4.6), 2.6, 4, c.colony)
	end
	Kit.cylinder(m, C(0, 8, 2), 1, 3.8, tiny(M.cloth(c.colony)))
	-- nest cup with a fledgling flier in goggles
	Kit.stack(m, C(0, 9.2, 1.4), 2.2, 5, 7.6, 2, M.twig)
	Kit.cylinder(m, C(0, 11.5, 1.4), 0.5, 6.6, tiny(look(rgb(232, 196, 112), Enum.Material.Grass)))
	Props.face(m, C(0, 12.9, 0.4), 4.2, rgb(182, 98, 62))
	Kit.cylinder(m, C(0, 13.6, 0.5), 0.7, 4.3, tiny(look(c.colony)))
	for _, x in { -1, 1 } do
		M.spike(m, V(x * 0.6, 14, 0.2), V(x * 1.9, 17.2, -0.8), 0.5, tiny(M.barkDark))
	end
end

function B.venom_school(m, c)
	local venom, brew = rgb(120, 230, 70), rgb(150, 70, 210)
	Soil.pad(m, 23.6, 23.6)
	Kit.cylinder(m, C(0, 0.8, 1.5), 1.6, 18, solid(M.stone))
	Kit.cylinder(m, C(0, 5.8, 1.5), 8.4, 12, solid(M.glass(rgb(210, 235, 225), 0.6))) -- poison bottle
	Kit.cylinder(m, C(0, 4.9, 1.5), 6.4, 11.2, look(brew, nil, { transparency = 0.15 }))
	Kit.cylinder(m, C(0, 8.15, 1.5), 0.33, 11.3, M.glow(rgb(206, 130, 255), "Surface"))
	Kit.egg(m, C(0, 10, 1.5), V(12, 5, 12), M.glass(rgb(210, 235, 225), 0.6))
	Kit.cylinder(m, C(0, 13, 1.5), 2.6, 4.8, M.glass(rgb(210, 235, 225), 0.45))
	Kit.cylinder(m, C(0, 14.7, 1.5), 1.8, 5.4, M.wood)
	Kit.cylinder(m, C(0, 16, 1.5), 1.6, 6, M.cloth(M.black.color :: Color3)) -- graduation cap
	Kit.block(m, C(0, 17, 1.5) * A(0, math.pi / 4, 0), V(8, 0.5, 8), M.cloth(M.black.color :: Color3))
	Kit.cylinder(m, C(0, 17.4, 1.5), 0.4, 1, tiny(look(c.colony)))
	Kit.limb(m, V(0, 17.4, 1.5), V(-3.6, 17.4, -2.2), 0.3, tiny(look(c.colony)))
	M.spike(m, V(-3.6, 17.7, -2.3), V(-3.6, 13.6, -2.4), 1.1, tiny(M.cloth(c.colony)))
	Kit.block(m, C(0, 8.2, -4.7), V(6.2, 4.2, 0.4), tiny(M.cloth(c.colony))) -- label
	Kit.egg(m, C(0, 7.6, -4.9), V(1.9, 1.9, 0.5), M.glow(venom, "Drop"))
	M.spike(m, V(0, 7.3, -4.9), V(0, 10, -4.9), 1.2, M.glow(venom, "Drop"), 0.4)
	Soil.door(m, C(0, 0.6, -6.8), 4.2, 3.4, M.stoneDark.color :: Color3, venom)
	Kit.block(m, C(0, 0.3, -9), V(5.4, 0.9, 3.4), tiny(M.stone))
	for _, x in { -1, 1 } do
		-- test tubes in clay
		Kit.cylinder(m, C(x * 9, 3.8, -3.2), 6.4, 2.6, M.glass(rgb(220, 240, 230), 0.55))
		Kit.cylinder(m, C(x * 9, 2.4, -3.2), 3.6, 2.1, M.glow(if x < 0 then venom else rgb(255, 120, 190)))
		Kit.cylinder(m, C(x * 9, 7.2, -3.2), 1, 2.8, M.wood)
		Kit.egg(m, C(x * 9, 0.4, -3.2), V(4.4, 2.6, 4.4), M.look(Soil.light, Enum.Material.Ground))
		-- foxglove toadstools
		Kit.limb(m, V(x * 8, 0, 6.6), V(x * 8.6, 7 + x, 7), 1.1, M.bone)
		Kit.egg(m, C(x * 8.6, 7 + x, 7), V(5.6, 3.2, 5.6), look(rgb(126, 62, 160)))
	end
	for i, p in { V(-2, 4, -3.6), V(3.4, 6.2, -2.4), V(2, 10, 0) } do
		Kit.ball(m, C(p), 0.9 + i * 0.2, M.glow(rgb(214, 160, 255), "Bob"))
	end
end

local function thimble(m: Model, cf: CFrame, s: number, colony: Color3, heat: Color3) -- mouth along +Y
	Kit.cylinder(m, cf * C(0, 1.4 * s, 0), 2.8 * s, 3 * s, solid(M.metal))
	Kit.cylinder(m, cf * C(0, 3.6 * s, 0), 1.8 * s, 3.5 * s, tiny(look(colony, Enum.Material.Metal)))
	Kit.cylinder(m, cf * C(0, 4.9 * s, 0), 0.9 * s, 4 * s, M.metal)
	Kit.cylinder(m, cf * C(0, 5.1 * s, 0), 0.7 * s, 3.1 * s, M.glow(heat))
end

function B.bombardier_pit(m, c)
	local heat = rgb(255, 128, 32)
	Soil.pad(m, 23.6, 23.6)
	local rng = c.rng
	Kit.ring(C(0, 0.8, 1) * A(0, 0.62, 0), 8, 8.9, function(i, cf) -- crater rim
		local h = rng:NextNumber(4.2, 6)
		if i ~= 8 then
			Kit.egg(m, cf * C(0, 0, 0), V(7.2, h, 4.4), solid(look(rgb(94, 72, 66), Enum.Material.Slate)))
		end
	end)
	Kit.cylinder(m, C(0, 0.35, 0.6), 0.7, 14, look(rgb(60, 40, 36), Enum.Material.CrackedLava))
	Kit.cylinder(m, C(0, 0.66, 0.6), 0.52, 11, M.glow(heat))
	Kit.egg(m, C(0, 1, 2.6), V(8, 4.6, 7), M.stoneDark)
	thimble(m, C(0, 2.2, 3) * A(math.rad(-24), 0, 0), 1.75, c.colony, heat)
	for _, x in { -1, 1 } do
		thimble(m, C(x * 7.4, 1.6, -4.4) * A(math.rad(-30), 0, math.rad(-22) * x), 1, c.colony, heat)
		M.standard(m, C(x * 7.6, 0, 7.6), 13, 3, 5.4, c.colony)
	end
	for i, p in { V(0, 13.4, -2.4), V(1.4, 15.2, -2.9), V(-0.9, 16.6, -2.2) } do
		Kit.ball(
			m,
			C(p),
			3 - i * 0.55,
			look(rgb(250, 240, 226), nil, { transparency = 0.25, shadow = false, name = "Bob" })
		)
	end
	for _, p in { V(-9.6, 0.8, -8.6), V(-7.8, 0.8, -9.6), V(-8.6, 2, -9) } do -- peppercorn shot
		Kit.ball(m, C(p), 1.8, tiny(M.black))
	end
end

function B.wasp_nest(m, c)
	local tan, grey =
		look(rgb(214, 192, 150), Enum.Material.Fabric), look(rgb(166, 148, 126), Enum.Material.Fabric)
	local yellow = rgb(250, 200, 40)
	Soil.pad(m, 26.4, 26.4)
	M.horn(
		m,
		{ V(-11, 0, 3), V(-11, 11, 3), V(-6, 18, 2.6), V(1, 19.6, 2), V(8, 18.6, 2), V(11.6, 14.6, 1) },
		2,
		M.bark
	)
	Kit.limb(m, V(0, 19.6, 2), V(0, 16, 2), 1.4, M.barkDark)
	for i, w in { 7.5, 11.5, 14.4, 15.2, 13.6, 10 } do -- scalloped paper layers
		Kit.egg(
			m,
			C(0, 18 - i * 2.5, 2),
			V(w, 5.4, w),
			if i == 3 or i == 4
				then solid(if i % 2 == 0 then grey else tan)
				elseif i % 2 == 0 then grey
				else tan
		)
	end
	Kit.cylinder(m, C(0, 1.4, 2), 2.8, 5.6, M.look(rgb(236, 178, 70))) -- comb
	Soil.door(m, C(0, 5.4, -6.6), 4.4, 4, grey.color :: Color3, yellow)
	M.leafBlade(m, V(0, 5.6, -4), V(0, 0.3, -13), 6.6, M.leaf) -- ramp
	Kit.limb(m, V(0, 5.5, -4.4), V(0, 0.6, -12.4), 0.4, tiny(M.leafDark))
	for _, x in { -1, 1 } do
		for i, y in { 1, 3, 5 } do -- warning stakes
			Kit.cylinder(
				m,
				C(x * 7.4, y, -9.4),
				2,
				1.5,
				look(if i % 2 == 0 then yellow else M.black.color :: Color3)
			)
		end
		M.spike(m, V(x * 7.4, 6, -9.4), V(x * 7.4, 9.6, -9.6), 1.4, M.black)
		M.shield(m, C(x * 7.4, 4.2, -10.32), 3, c.colony)
	end
	M.banner(m, C(-8.4, 14.6, 1.4), 3.6, 7, c.colony)
	M.banner(m, C(9.8, 16.4, 0.9), 3.6, 7, c.colony)
end

function B.drummer_hall(m, c)
	local skin = look(rgb(238, 214, 170), Enum.Material.Fabric)
	Soil.pad(m, 17.6, 17.6)
	Kit.cylinder(m, C(0, 0.8, 1), 1.6, 14.4, solid(M.wood)) -- thread spool turned drum
	Kit.cylinder(m, C(0, 4.6, 1), 6.4, 11, solid(M.cloth(c.colony)))
	Kit.cylinder(m, C(0, 8.4, 1), 1.6, 14.4, solid(M.wood))
	Kit.cylinder(m, C(0, 9.3, 1), 0.6, 12.6, skin)
	Kit.ring(C(0, 4.6, 1) * A(0, math.pi / 8, 0), 8, 5.8, function(i, cf) -- lacing
		local lean = if i % 2 == 0 then 1.7 else -1.7
		Kit.limb(m, (cf * C(-lean, -3.1, 0)).Position, (cf * C(lean, 3.1, 0)).Position, 0.35, tiny(M.silk))
	end)
	Soil.door(m, C(0, 0, -6.8), 4.2, 3.6, M.barkDark.color :: Color3, M.gold.color :: Color3)
	for _, x in { -1, 1 } do
		Kit.limb(m, V(x * 5.4, 9.8, 5), V(x * -2.6, 14.6, -1.6 + x), 0.7, M.wood) -- matchstick beaters
		Kit.egg(m, C(x * -2.9, 14.8, -1.8 + x), V(1.9, 2.3, 1.9), look(rgb(206, 52, 44)))
		Kit.cylinder(m, C(x * 6.8, 1.4, -6.4), 2.8, 3, look(rgb(176, 118, 72), Enum.Material.Wood)) -- side drums
		Kit.cylinder(m, C(x * 6.8, 2.9, -6.4), 0.5, 3.3, tiny(skin))
	end
	M.shield(m, C(0, 8.4, -6.3), 3, M.gold.color :: Color3, M.barkDark)
	for _, y in { 1.8, 7.4 } do -- brass hoops
		Kit.cylinder(m, C(0, y, 1), 0.5, 11.7, tiny(M.gold))
	end
	Kit.cylinder(m, C(0, 9.4, 1), 0.6, 5, tiny(look(rgb(250, 232, 196), Enum.Material.Fabric)))
	Props.face(m, C(0, 1.8, -7.1), 2.8, rgb(176, 98, 64)) -- the drummer on a break
	Soil.pennant(m, C(-6, 9, 4.4), 5, c.colony)
end

function B.medic_nook(m, c)
	local tape = look(rgb(238, 178, 132), Enum.Material.Fabric)
	local pad = look(rgb(252, 248, 240), Enum.Material.Fabric)
	local herb, tonic = rgb(60, 190, 110), rgb(255, 120, 160)
	Soil.pad(m, 17.6, 17.6, rgb(122, 150, 84))
	for _, x in { -1, 1 } do -- sticking-plaster tent
		local slope = C(x * 3.35, 5, 1.4) * A(0, 0, math.rad(-56) * x)
		Kit.block(m, slope, V(11.6, 0.6, 11), solid(tape))
		Kit.block(m, slope * C(0, 0.2, 0), V(5, 0.6, 7.4), tiny(pad))
		for _, z in { -4.4, 4.4 } do -- breathing holes in the plaster
			for i = -1, 1, 2 do
				Kit.cylinder(m, slope * C(i * 4, 0.12, z), 0.6, 0.8, tiny(look(rgb(206, 140, 98))))
			end
		end
		Kit.egg(m, C(x * 6, 1, -4.4), V(4, 3.2, 3.6), pad) -- cotton wool
		M.spike(m, V(x * 7, 0, 5.4), V(x * 8.4, 6, 7.6), 1.5, M.leaf) -- aloe
		M.spike(m, V(x * 7, 0, 6.4), V(x * 6, 7.8, 7.8), 1.5, M.leafDark)
	end
	Kit.block(m, C(0, 2.6, 5.6), V(5.4, 5.2, 0.4), M.hole)
	-- the nurse, at the bedside
	Kit.block(m, C(0, 0.8, -0.4), V(6.4, 1.2, 8), tiny(pad))
	Kit.block(m, C(0, 1.1, 1), V(6.6, 1, 5.4), tiny(M.cloth(c.colony)))
	Props.face(m, C(0, 2.9, -2), 3.4, rgb(240, 214, 172))
	Kit.cylinder(m, C(0, 4.5, -1.9), 0.9, 2.3, tiny(pad))
	Kit.limb(m, V(0, 9.9, -5), V(0, 9.9, 7.6), 0.8, M.twig)
	Kit.limb(m, V(0, 9.6, -4.9), V(0, 13, -4.9), 0.5, M.twig)
	M.disc(m, C(0, 12.4, -5.1), 5, 0.5, look(c.colony))
	M.disc(m, C(0, 12.4, -5.3), 4, 0.5, tiny(pad))
	Kit.block(m, C(0, 12.4, -5.6), V(2.8, 0.9, 0.3), M.glow(herb))
	Kit.block(m, C(0, 12.4, -5.6), V(0.9, 2.8, 0.32), M.glow(herb))
	Kit.cylinder(m, C(-6.8, 2, -7), 4, 2.4, M.glass(rgb(255, 236, 240), 0.5)) -- tonic vial
	Kit.cylinder(m, C(-6.8, 1.4, -7), 2.6, 2.1, M.glow(tonic))
	Kit.cylinder(m, C(-6.8, 4.3, -7), 0.8, 1.6, tiny(M.wood))
	Soil.pennant(m, C(6.4, 0, -6.8), 7, c.colony)
end

return B
