--!strict
-- The Ladybird Lodge, the Cricket Camp and the Legendary barracks.
local Kit = require(script.Parent.Parent.Kit)
local M = require(script.Parent.Parent.BuildingParts.Military)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)
local Props = require(script.Parent.Parent.BuildingParts.Props)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb, look, solid, tiny = Kit.rgb, M.look, M.solid, M.tiny
local B: { [string]: M.Builder } = {}

-- An upturned spotted bowl, daisy on top.
function B.ladybird_lodge(m, c)
	local red = look(rgb(224, 58, 46), nil, { reflectance = 0.1 })
	Soil.pad(m, 20.4, 20.4)
	Kit.cylinder(m, C(0, 1.4, 0.8), 2.8, 15, solid(M.black))
	-- the shell in three steps, a dark seam down the middle
	Kit.block(m, C(0, 3.6, 0.8), V(16, 6, 15.6), Kit.studded(solid(red)))
	Kit.block(m, C(0, 8, 0.8), V(13.2, 3, 12.8), Kit.studded(look(rgb(236, 80, 64))))
	Kit.block(m, C(0, 10.3, 0.8), V(9, 1.8, 8.6), Kit.studded(look(rgb(246, 104, 84))))
	Kit.block(m, C(0, 2, 0.8), V(16.44, 0.9, 16.04), tiny(M.cloth(c.colony)))
	Kit.block(m, C(0, 8.4, 1), V(0.8, 6, 13.2), tiny(M.black))
	for _, x in { -1, 1 } do
		for _, p in { V(4.4, 9.4, -3), V(4.6, 9.4, 4.4), V(8, 4.2, 1.6) } do
			local flat = p.Y > 5
			Kit.block(
				m,
				C(x * p.X, p.Y, p.Z),
				if flat then V(2.6, 0.8, 2.6) else V(0.6, 2.8, 3),
				tiny(M.black)
			)
		end
		M.claw(m, { V(x * 2.4, 9, -7), V(x * 3, 12.2, -7.6), V(x * 4.4, 12.4, -9) }, 0.7, M.black) -- feelers
		M.leafBlade(m, V(x * 6, 0.6, -6.4), V(x * 10, 2.6, -9.6), 4, M.leaf)
	end
	Soil.door(m, C(0, 0, -8), 4.6, 4, Soil.dark, c.colony)
	local head = V(8.4, 4.6, 3)
	Kit.block(m, C(0, 7.1, -7), head, look(rgb(56, 48, 54)))
	M.eyes(m, C(0, 7.1, -7), head, 1.9)
	Kit.cylinder(m, C(0, 12.6, 0.8), 2.6, 0.6, tiny(M.leafDark))
	Kit.ring(C(0, 13.9, 0.8), 6, 1.9, function(_, cf)
		Kit.egg(m, cf, V(1.7, 0.5, 2.8), tiny(M.silk))
	end)
	Kit.egg(m, C(0, 14.2, 0.8), V(2.1, 1.3, 2.1), look(rgb(255, 204, 60)))
end

-- A bottle-cap stage under a bent grass blade, with a leaf fiddle.
function B.cricket_camp(m, c)
	local moon = rgb(255, 244, 190)
	Soil.pad(m, 26.4, 26.4)
	Kit.cylinder(m, C(0, 1, -2), 2, 15, solid(M.metal))
	Kit.ring(C(0, 1, -2), 10, 7.5, function(_, cf)
		Kit.cylinder(m, cf, 2, 1.7, M.metal)
	end)
	Kit.cylinder(m, C(0, 2.1, -2), 0.4, 12.6, M.cloth(c.colony))
	M.horn(m, { V(-11, 0, 6), V(-10, 13, 6), V(-4, 21, 3), V(3, 22.4, 0), V(7.6, 18, -2) }, 1.5, M.leaf) -- grass arch
	Kit.limb(m, V(4, 21.8, -0.4), V(4, 17.6, -0.4), 0.25, tiny(M.silk))
	Kit.ball(m, C(4, 16, -0.4), 3.4, M.glow(moon, "Bob")) -- moon lamp
	Kit.egg(m, C(-2.4, 4.75, -1) * A(0.1, 0, 0.3), V(4.4, 5, 1.5), look(rgb(176, 92, 44), Enum.Material.Wood)) -- fiddle
	Kit.egg(
		m,
		C(-3.5, 8, -0.9) * A(0.1, 0, 0.3),
		V(3.4, 3.8, 1.4),
		look(rgb(176, 92, 44), Enum.Material.Wood)
	)
	Kit.limb(m, V(-3.9, 9.2, -0.9), V(-5.5, 14, -0.6), 0.7, M.barkDark)
	Kit.limb(m, V(1.8, 2.4, -3.4), V(-1.6, 9.6, -2.6), 0.4, M.bone) -- bow
	for _, x in { -1, 1 } do -- leaf tents
		M.leafBlade(m, V(x * 4.4, 0.2, 9), V(x * 8, 8.6, 9), 8, solid(M.leaf), V(x * 0.9, -0.4, 0))
		M.leafBlade(m, V(x * 11.8, 0.2, 9), V(x * 7.9, 8.6, 9), 8, solid(M.leafDark), V(x * 0.9, 0.4, 0))
		Kit.egg(m, C(x * 8, 1.6, 5.8), V(4.2, 5, 1.6), tiny(M.hole))
		M.standard(m, C(x * 10.6, 0, -8.6), 12, 3, 5, c.colony)
	end
	Kit.block(m, C(0, 0.5, -10.4), V(6, 1, 2.4), M.wood) -- steps
end

local function acorn(m: Model, cf: CFrame, s: number, body: Kit.Look, cap: Kit.Look)
	Kit.egg(m, cf * C(0, 5 * s, 0), V(8 * s, 12 * s, 8 * s), solid(body))
	Kit.egg(m, cf * C(0, 9 * s, 0), V(9.4 * s, 5.4 * s, 9.4 * s), cap)
	Kit.cylinder(m, cf * C(0, 8.4 * s, 0), 1.2 * s, 9.6 * s, cap)
	Kit.limb(m, (cf * C(0, 11 * s, 0)).Position, (cf * C(0.5 * s, 13.4 * s, 0)).Position, 0.9 * s, M.barkDark)
end

-- Three acorn towers behind a wall of nuts, drilled full of holes.
function B.weevil_bastion(m, c)
	local nut = look(rgb(186, 122, 62), Enum.Material.Wood)
	local pale = look(rgb(208, 156, 92), Enum.Material.Wood)
	Soil.pad(m, 26.4, 26.4)
	acorn(m, C(0, 0, 4), 1.55, nut, M.barkDark)
	Kit.cylinder(m, C(0, 11.4, 4), 1.1, 14.3, M.cloth(c.colony))
	for _, x in { -1, 1 } do
		acorn(m, C(x * 8.6, 0, 1.4), 0.98, pale, M.bark)
		M.disc(m, C(x * 8.6, 4.4, -2.4), 2.2, 0.5, tiny(M.hole)) -- drill holes
		M.disc(m, C(x * 2.8, 13, -0.9) * A(0, x * -0.4, 0), 1.7, 0.5, tiny(M.hole))
		for i = 0, 2 do -- hazelnut wall
			Kit.egg(
				m,
				C(x * (4.8 + i * 3), 1.7, -7.6 + i * 0.9),
				V(3.9, 4.6 - i * 0.3, 3.7),
				solid(if i % 2 == 0 then M.twig else nut)
			)
		end
		Kit.limb(m, V(x * 3, 0.4, -9.6), V(x * 5.6, 5.8, -12), 0.9, M.metal) -- pins as pikes
		M.spike(m, V(x * 5.4, 5.4, -11.8), V(x * 6.4, 7.6, -12.8), 0.9, M.metal)
		M.standard(m, C(x * 8.6, 0, -4.7), 8.8, 2.8, 4.6, c.colony)
	end
	Soil.door(m, C(0, 0.2, -3.2), 5.6, 5, M.barkDark.color :: Color3, M.gold.color :: Color3)
	M.shield(m, C(0, 8, -2.9), 4, c.colony, M.gold)
	Soil.lantern(m, C(-3, 5, -3.6), 1.5, Soil.lamp)
	Soil.lantern(m, C(3, 5, -3.6), 1.5, Soil.lamp)
	Soil.pennant(m, C(0.7, 19, 4), 7, c.colony)
end

-- A toppled flowerpot as a hangar, petals for a runway.
function B.bumble_burrow(m, c)
	local clay = look(rgb(214, 116, 70), Enum.Material.Sandstone)
	local gold = look(rgb(255, 204, 56))
	Soil.pad(m, 29.4, 26.4)
	Kit.limb(m, V(0, 6.6, -3), V(0, 6.6, 9.6), 12.6, solid(clay))
	Kit.limb(m, V(0, 6.6, -5.4), V(0, 6.6, -2.4), 14.6, solid(clay))
	M.disc(m, C(0, 6.6, -5.5), 12.2, 0.4, tiny(M.hole))
	Kit.limb(m, V(0, 6.6, 1.4), V(0, 6.6, 3.8), 13.04, M.cloth(c.colony))
	Kit.egg(m, C(0, 12.6, 3.6), V(11, 3.6, 11), M.leaf) -- moss on top
	for i, p in { V(-2.6, 14.4, 2), V(2.4, 14.6, 5) } do -- clover flowers
		Kit.limb(m, V(p.X, 13, p.Z), p + V(0, 2.4, 0), 0.5, tiny(M.leafDark))
		Kit.ball(m, C(p + V(0, 3.6, 0)), 3.4 - i * 0.3, look(rgb(226, 130, 210), Enum.Material.Fabric))
	end
	for i = 0, 2 do -- striped runway
		Kit.egg(m, C(0, 0.7, -7 - i * 2.4), V(8 - i, 0.7, 3), if i % 2 == 0 then gold else M.black)
	end
	for _, x in { -1, 1 } do
		Kit.egg(m, C(x * 7.4, 1.4, 1), V(6, 5, 11), solid(look(Soil.mid, Enum.Material.Ground))) -- chocks
		Kit.cylinder(m, C(x * 11.4, 3.4, -4.6), 6.8, 4.6, solid(M.glass(rgb(255, 220, 130), 0.3))) -- honey tanks
		Kit.cylinder(m, C(x * 11.4, 2.4, -4.6), 4.6, 4.2, look(rgb(255, 176, 34)))
		Kit.cylinder(m, C(x * 11.4, 7.2, -4.6), 1, 5, M.wood)
		Soil.lantern(m, C(x * 5.4, 1.1, -11.4), 1.3, Soil.lamp)
		M.standard(m, C(x * 11.6, 0, 7.6), 14, 3.2, 5.6, c.colony)
		M.leafBlade(m, V(x * 5, 0.4, 9), V(x * 10.6, 4.4, 11.4), 5, M.leafDark)
	end
	M.shield(m, C(0, 13.2, -5.55), 3.8, c.colony, M.gold)
end

-- A sand funnel with jaws reaching out of it.
function B.antlion_pit(m, c)
	local sand = look(rgb(226, 194, 134), Enum.Material.Sand)
	local deep = look(rgb(196, 156, 98), Enum.Material.Sand)
	local jaw = look(rgb(122, 66, 42), nil, { reflectance = 0.1 })
	Soil.pad(m, 29.4, 29.4, sand.color)
	Kit.ring(C(0, 1, 0), 10, 10.4, function(i, cf) -- rim
		local h = 5 + (i % 3) * 0.9
		if i ~= 1 then
			Kit.egg(m, cf, V(8, h, 6.6), solid(if i % 2 == 0 then sand else deep))
		end
	end)
	Kit.cylinder(m, C(0, 0.6, 0.6), 1, 15, deep)
	Kit.cylinder(m, C(0, 0.92, 0.6), 0.8, 10.6, look(rgb(150, 108, 66), Enum.Material.Sand))
	Kit.cylinder(m, C(0, 1.2, 0.6), 0.6, 6.4, tiny(M.hole))
	for _, x in { -1, 1 } do
		M.horn(m, {
			V(x * 2, 0, 1),
			V(x * 6, 6, 0.6),
			V(x * 6.4, 12, -0.6),
			V(x * 3.4, 16.4, -2),
			V(x * 0.6, 17.6, -3),
		}, 2.4, jaw)
		M.spike(m, V(x * 6, 9, 0), V(x * 3, 10.4, -0.8), 1.1, jaw) -- teeth
		M.spike(m, V(x * 5.4, 13, -0.8), V(x * 2.6, 13.6, -1.6), 0.9, jaw)
		Kit.egg(m, C(x * 3.4, 2.4, -1.1), V(1.6, 1.2, 1.6), M.glow(rgb(255, 150, 50))) -- eyes in the dark
		M.standard(m, C(x * 6.2, 0, -12.4), 12, 3.2, 5.4, c.colony)
	end
	Kit.ball(m, C(0, 11, -1), 3.2, M.named(sand, "Bob")) -- the next shot
	Kit.cylinder(m, C(0, 11, -1), 0.8, 3.4, M.named(M.cloth(c.colony), "Bob"))
	for i, p in { V(-11.4, 0.9, -10.6), V(-9.6, 0.9, -12), V(-10.6, 2.5, -11.4), V(11, 0.9, -11) } do
		Kit.ball(m, C(p), 2.2 - i * 0.1, sand)
	end
	M.arch(m, C(0, 0, -12.4), 8, 8, 0.9, 5, M.bone) -- rib gate
	M.shield(m, C(0, 8.6, -12.9), 3.2, c.colony)
end

-- Beds of leaf up a curled stem; glowing eggs hang on silk like lamps.
function B.lacewing_loft(m, c)
	local mint = rgb(130, 255, 176)
	Soil.pad(m, 26.4, 26.4)
	Soil.mound(m, C(0, 0, 1.6), V(20, 5.4, 19))
	Soil.door(m, C(0, 0, -7.4), 4.6, 4, Soil.dark, c.colony)
	M.horn(m, { V(0, 2, 3), V(-1.6, 12, 3.4), V(1, 21, 3), V(6, 24.6, 1.6), V(8.4, 21, 0.6) }, 2.4, M.leaf) -- stem
	for i, l in
		{
			{ from = V(-1, 8, 2.6), to = V(-12, 9.6, -2.4), width = 8 },
			{ from = V(-0.8, 13, 3), to = V(11.6, 13.4, -1), width = 8.4 },
			{ from = V(0, 18, 3), to = V(-9.4, 18.6, 7), width = 7 },
		}
	do
		M.leafBlade(m, l.from, l.to, l.width, if i % 2 == 0 then M.leafDark else M.leaf)
		local bed = l.from:Lerp(l.to, 0.55)
		Kit.egg(m, C(bed + V(0, 0.7, 0)), V(5, 1.4, 3.8), tiny(M.silk)) -- cotton bed
		Kit.egg(m, C(bed + V(0, 1.1, 0.5)), V(3.8, 1.3, 2.8), tiny(M.cloth(c.colony)))
		for k = 0, 1 do
			local top = l.from:Lerp(l.to, 0.45 + k * 0.35)
			Kit.limb(m, top, top - V(0, 2.6 + k, 0), 0.16, tiny(M.silk))
			Kit.egg(m, C(top - V(0, 3.4 + k, 0)), V(1.2, 1.9, 1.2), M.glow(mint, "Bob"))
		end
	end
	Kit.limb(m, V(8.4, 21, 0.6), V(8.4, 17.8, 0.6), 0.2, tiny(M.silk))
	Kit.egg(m, C(8.4, 16, 0.6), V(2.8, 4, 2.8), M.glow(mint, "Bob"))
	Props.face(m, C(5.4, 15.3, 1) * A(0, 0.3, 0), 3, rgb(206, 240, 176)) -- a patient tucked in
	-- nurse's sign
	Kit.limb(m, V(-6.6, 0, -8.4), V(-6.6, 8.6, -8.4), 0.7, M.twig)
	M.disc(m, C(-6.6, 8.4, -8.9), 5, 0.5, look(c.colony))
	M.disc(m, C(-6.6, 8.4, -9.1), 4, 0.5, tiny(M.silk))
	Kit.egg(m, C(-6.6, 8, -9.4), V(1.9, 1.9, 0.4), M.glow(rgb(60, 190, 120)))
	M.spike(m, V(-6.6, 8, -9.4), V(-6.6, 10.2, -9.4), 1.1, M.glow(rgb(60, 190, 120)), 0.4)
	Kit.cylinder(m, C(7, 2, -8), 4, 3, M.glass(rgb(190, 255, 210), 0.4)) -- tonic
	Kit.cylinder(m, C(7, 4.3, -8), 0.8, 2, tiny(M.wood))
	Soil.pennant(m, C(3.2, 4.6, 6), 9, c.colony)
end

return B
