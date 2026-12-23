--!strict
-- Mythic to Titan barracks: landmarks that can be recognised from across the yard.
local Kit = require(script.Parent.Parent.Kit)
local M = require(script.Parent.Parent.BuildingParts.Military)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb, look, solid, tiny = Kit.rgb, M.look, M.solid, M.tiny
local B: { [string]: M.Builder } = {}

function B.hornet_keep(m, c)
	local orange, paper =
		look(rgb(226, 128, 44), Enum.Material.Fabric), look(rgb(150, 92, 56), Enum.Material.Fabric)
	local yellow = rgb(252, 206, 52)
	Soil.pad(m, 29.6, 26.6)
	for i, w in { 12, 16.5, 19, 19.5 } do -- paper keep
		Kit.egg(m, C(0, 20 - i * 3.6, 3), V(w, 7.6, w * 0.92), if i % 2 == 1 then orange else solid(paper))
	end
	-- the gate is a hornet's face
	local head = V(12, 10.4, 5.6)
	Kit.block(m, C(0, 7.8, -5.6), head, look(yellow))
	Kit.block(m, C(0, 13.4, -5.2), V(8.4, 1.2, 4.2), look(Kit.shade(yellow, 0.3)))
	M.eyes(m, C(0, 9, -5.6), head, 3.4, M.glow(rgb(255, 226, 190), "Glint"))
	Soil.door(m, C(0, 0, -9), 5.4, 5, M.black.color :: Color3, c.colony)
	for _, x in { -1, 1 } do
		M.claw(m, { V(x * 4.6, 4, -8), V(x * 5.4, 1.8, -10.6), V(x * 2.8, 1.2, -12.4) }, 1.6, M.black)
		Kit.block(m, C(x * 3.8, 12, -8.5) * A(0, 0, x * 0.35), V(4.6, 0.9, 1), tiny(M.black)) -- stern brows
		M.claw(m, { V(x * 2, 13.6, -6.4), V(x * 3.4, 18.6, -7.6), V(x * 6.6, 19.8, -10) }, 0.8, M.black)
		-- side towers with sting spires
		Kit.cylinder(m, C(x * 11.4, 5, 4), 10, 6, solid(paper))
		Kit.cylinder(m, C(x * 11.4, 11.4, 4), 3, 7, orange)
		Kit.cylinder(m, C(x * 11.4, 8.2, 4), 1.6, 6.4, tiny(look(yellow)))
		Kit.stack(m, C(x * 11.4, 12.9, 4), 4, 7.6, 3, 3, M.black)
		M.claw(m, { V(x * 11.4, 15, 4), V(x * 11.6, 20.6, 4), V(x * 12.4, 24, 4) }, 1.7, M.black)
		M.disc(m, C(x * 11.4, 5, 1), 2.6, 0.4, M.glow(rgb(255, 170, 60)))
		M.banner(m, C(x * 11.4, 11.6, 0.34), 3.8, 8.4, c.colony)
	end
	Kit.cylinder(m, C(0, 20, 3), 1.4, 7, look(yellow))
	Kit.cylinder(m, C(0, 21.2, 3), 1.4, 5.4, M.black)
	M.claw(m, { V(0, 20, 3), V(0, 26, 3.6), V(0, 30.6, 1) }, 2.6, M.black)
end

local function dragonfly(m: Model, cf: CFrame, s: number, body: Color3, trim: Color3) -- nose along -Z
	local function p(x: number, y: number, z: number): Vector3
		return (cf * C(x * s, y * s, z * s)).Position
	end
	local shell, wing = look(body, nil, { reflectance = 0.12 }), M.glass(rgb(196, 240, 250), 0.3)
	Kit.block(m, cf, V(1.9, 1.9, 3) * s, shell)
	M.bar(m, p(0, 0, 1), p(0, 0.5, 9), 0.9 * s, shell)
	M.bar(m, p(0, 0.25, 4.4), p(0, 0.32, 5.6), 1.15 * s, tiny(look(trim)))
	Kit.block(m, cf * C(0, 0.5 * s, 9 * s), V(1.4, 0.7, 1.4) * s, tiny(look(trim)))
	for _, x in { -1, 1 } do
		Kit.block(m, cf * C(x * 0.85 * s, 0.3 * s, -2.1 * s), V(1.35, 1.5, 1.5) * s, look(trim))
		Kit.block(m, cf * C(x * 1.05 * s, 0.4 * s, -2.6 * s), V(1.05, 0.8, 0.7) * s, tiny(M.black))
		M.bar(m, p(x * 0.4, 0.9, -0.8), p(x * 9, 1.9, -2.5), 1.7 * s, wing, 0.16 * s)
		M.bar(m, p(x * 0.4, 0.9, 0.6), p(x * 8.2, 1.6, 2.5), 2 * s, wing, 0.16 * s)
	end
end

function B.dragonfly_dock(m, c)
	local rush = look(rgb(110, 68, 44), Enum.Material.Fabric)
	Kit.egg(m, C(0, 0, 0), V(32.6, 1.5, 26.8), look(Soil.mid, Enum.Material.Ground))
	Kit.egg(
		m,
		C(0, 0.44, 0.4),
		V(29.6, 1.2, 23.6),
		look(rgb(60, 150, 205), Enum.Material.Glass, { reflectance = 0.2 })
	)
	Kit.egg(m, C(2, 0.6, 1.6), V(20, 1.1, 14), tiny(look(rgb(96, 190, 226), Enum.Material.Glass)))
	for i = 1, 5 do -- lolly-stick pier
		Kit.block(m, C(0, 2, 6 - i * 3.2) * A(0, (i % 2 - 0.5) * 0.06, 0), V(9, 0.6, 2.94), solid(M.wood))
	end
	for _, x in { -1, 1 } do
		for _, z in { -11, -3 } do
			Kit.cylinder(m, C(x * 5, 2.2, z), 4.8, 1, M.bark)
		end
		Soil.pennant(m, C(x * 5, 4, -11) * A(0, if x < 0 then math.pi else 0, 0), 7, c.colony, 1.5)
		M.shield(m, C(x * 5, 3.4, -11.7), 2.4, c.colony)
	end
	-- boathouse under folded leaves
	Kit.cylinder(m, C(0, 3.9, 7), 7, 10, solid(M.bark))
	Soil.door(m, C(0, 2, 1.6), 5, 3, M.barkDark.color :: Color3, c.colony)
	for _, x in { -1, 1 } do
		M.leafBlade(
			m,
			V(x * -1.4, 12, 6.4),
			V(x * 9, 5.6, 6.4),
			14,
			if x < 0 then M.leaf else M.leafDark,
			V(x * 0.7, 1, 0)
		)
	end
	-- cattails and the mast
	for i, p in { V(-12, 17, 5), V(-9.6, 13, 8.4), V(12.4, 15, 6.6) } do
		Kit.limb(m, V(p.X * 0.95, 0, p.Z), p, 0.7, M.leafDark)
		Kit.limb(m, p - V(p.X * 0.012, 4.6, 0), p, 2, rush)
		M.spike(m, V(p.X * 0.94, 0, p.Z), V(p.X * 0.8, 9 + i, p.Z - 3), 1.2, M.leaf, 0.4)
	end
	Kit.limb(m, V(0, 8, 7), V(0, 21.5, 7), 1.2, M.twig)
	Kit.limb(m, V(0, 21, 7), V(0, 23, 5), 0.8, M.twig)
	dragonfly(m, C(0, 24, 4) * A(0.16, 0.5, 0), 1.45, rgb(24, 140, 160), c.colony)
	Kit.cylinder(m, C(-10.4, 0.95, -5.6), 0.3, 6.4, M.leaf) -- lily pads
	Kit.cylinder(m, C(10.6, 0.95, -4), 0.3, 5, M.leaf)
	Kit.egg(m, C(-10.4, 1.7, -5.6), V(2.6, 1.8, 2.6), tiny(look(rgb(250, 190, 214))))
end

function B.stag_arena(m, c)
	local shell = look(rgb(110, 52, 38), nil, { reflectance = 0.06 })
	local horn, tine = look(rgb(196, 96, 48)), look(rgb(224, 138, 76))
	Kit.cylinder(m, C(0, 0.4, 0), 0.8, 32, solid(M.stoneDark))
	Kit.cylinder(m, C(0, 0.6, 0), 0.9, 25, tiny(M.sand))
	Kit.cylinder(m, C(0, 0.8, 0), 0.8, 9, tiny(look(Kit.shade(c.colony, -0.1), Enum.Material.Sand)))
	local count = 12
	for i = 2, count - 2 do -- palisade ring, open at the front
		local cf = A(0, i / count * 2 * math.pi, 0) * C(0, 0, -13.8)
		local tall = i % 2 == 0
		local h = if tall then 9 else 7.6
		Kit.block(m, cf * C(0, h / 2, 0), V(7.4, h, 1.6), solid(if tall then M.bark else M.barkDark))
		if tall then
			M.spike(m, (cf * C(0, h - 3, 0)).Position, (cf * C(0, h + 4, -0.8)).Position, 2.2, M.bone)
		end
		if i % 4 == 2 then
			M.banner(m, cf * C(0, h - 0.6, 0.95) * A(0, math.pi, 0), 3.8, 6.4, c.colony)
		end
	end
	for _, x in { -1, 1 } do -- gate posts and the great jaws
		Kit.cylinder(m, C(x * 7.6, 5, -13), 10, 3.6, solid(M.bark))
		M.shield(m, C(x * 7.6, 6, -15), 3.6, c.colony)
		M.claw(m, {
			V(x * 4, 12, -13),
			V(x * 9.4, 17, -13.6),
			V(x * 11, 23, -13.8),
			V(x * 8.4, 28, -14),
			V(x * 3, 30.6, -14),
		}, 2.9, horn, tine)
		M.bar(m, V(x * 10.6, 21.4, -13.7), V(x * 5, 22.8, -14), 1.7, tine)
		M.bar(m, V(x * 8.8, 27, -13.9), V(x * 11.4, 30.6, -14), 1.4, tine)
		M.bar(m, V(x * 2.4, 9, -15.4), V(x * 3.4, 7.4, -17), 1.3, tine) -- small mouth parts
	end
	-- the stag's block head is the lintel
	local head = V(14.6, 5.6, 5.4)
	Kit.block(m, C(0, 11.6, -13), head, shell)
	Kit.block(m, C(0, 14.8, -12.8), V(9.4, 1.2, 4), look(rgb(140, 72, 54)))
	Kit.block(m, C(0, 10.2, -15.9), V(5, 2.2, 0.8), look(rgb(140, 72, 54)))
	M.eyes(m, C(0, 11.6, -13), head, 2.2)
end

function B.firefly_array(m, c)
	local light = rgb(255, 232, 92)
	Soil.pad(m, 29.6, 29.6)
	Kit.cylinder(m, C(0, 1, 4), 2, 18, solid(M.wood))
	Kit.cylinder(m, C(0, 10, 4), 16, 15, solid(M.glass(rgb(205, 235, 240), 0.65))) -- jam jar
	Kit.cylinder(m, C(0, 2.9, 4), 1.8, 14, tiny(M.leaf))
	Kit.egg(m, C(0, 18, 4), V(15, 5, 15), M.glass(rgb(205, 235, 240), 0.65))
	Kit.cylinder(m, C(0, 20.4, 4), 2, 11.4, tiny(M.cloth(c.colony)))
	Kit.cylinder(m, C(0, 22.6, 4), 2.8, 12.6, look(rgb(196, 150, 70), Enum.Material.Metal))
	M.horn(m, { V(-3, 3, 5), V(-1, 8, 5), V(2.4, 12, 4), V(1, 16, 3) }, 0.9, M.twig)
	for i, p in
		{
			V(-3.6, 8, 1),
			V(3.4, 6.4, 2),
			V(3.6, 13, 2.4),
			V(-2.8, 14.6, 4),
			V(0.2, 10.4, 6),
			V(-0.4, 17, 1.6),
		}
	do
		local bulb = Kit.ball(m, C(p), 1.8 + i % 2 * 0.7, M.glow(light, "Bob"))
		if i <= 2 then
			Kit.light(bulb, light, 24, 1.4)
		end
	end
	Soil.door(m, C(0, 0.8, -5.8), 4.8, 3.6, Soil.dark, c.colony)
	Kit.block(m, C(0, 0.5, -8), V(6, 1, 4), solid(M.stone))
	-- lens batteries
	for _, x in { -1, 1 } do
		local head = C(x * 9.6, 10.6, -8.4) * A(math.rad(10), math.rad(16) * -x, 0)
		Kit.limb(m, V(x * 9.6, 0, -7.4), V(x * 9.6, 7, -8), 1.4, solid(look(c.colony)))
		for _, dz in { -1, 1 } do
			Kit.limb(m, V(x * (9.6 + dz * 3.4), 0, -4.6 - dz), V(x * 9.6, 5.6, -7.8), 0.7, M.twig)
		end
		M.disc(m, head, 9, 1.2, M.gold)
		M.disc(m, head * C(0, 0, -0.2), 7.6, 1.2, M.glow(light))
		Kit.egg(m, head * C(0, 0, -0.6), V(7.4, 7.4, 2), M.glass(rgb(225, 250, 255), 0.45))
		Kit.limb(m, V(x * 4.6, 16, -1), (head * C(0, 0, 0.6)).Position, 0.45, M.glow(light)) -- focused beam
		M.standard(m, C(x * 11.4, 0, 9.4), 17, 3.6, 7, c.colony)
	end
	-- antenna-like mirror on the lid
	Kit.limb(m, V(0, 23.6, 4), V(0, 26.4, 4), 1, M.metal)
	Kit.ball(m, C(0, 28, 4), 3.6, M.glow(light))
	Kit.ring(C(0, 26.6, 4), 5, 2, function(_, cf)
		M.spike(m, (cf * C(0, -1.4, 1.4)).Position, (cf * C(0, 3.4, -1.6)).Position, 1.4, tiny(M.gold), 0.4)
	end)
end

function B.scorpion_gate(m, c)
	local shell = look(rgb(196, 128, 52), nil, { reflectance = 0.08 })
	local dark = look(rgb(112, 62, 34), nil, { reflectance = 0.08 })
	local wall = look(rgb(222, 190, 136), Enum.Material.Sandstone)
	local wallDark = look(rgb(188, 150, 100), Enum.Material.Sandstone)
	Kit.block(m, C(0, 0.6, 1), V(35, 1.2, 30), Kit.studded(solid(wallDark)))
	Kit.block(m, C(0, 5.6, 6), V(25, 10, 17), solid(wall))
	Kit.block(m, C(0, 11.6, 7), V(20, 3, 13.6), Kit.studded(solid(wallDark)))
	for _, x in { -1, 1 } do -- gate pylons
		Kit.block(m, C(x * 6.8, 7.4, -5) * A(math.rad(-3), 0, 0), V(5.4, 14, 6), solid(wall))
		Kit.block(m, C(x * 6.8, 14.8, -4.9), V(6.4, 1.6, 7), Kit.studded(wallDark))
		M.spike(m, V(x * 6.8, 12, -4.6), V(x * 8, 21.6, -7), 2, dark)
		M.banner(m, C(x * 6.8, 13.4, -8.48), 3.8, 9.4, c.colony)
	end
	Kit.block(m, C(0, 11, -4.8), V(9, 3.6, 5), wallDark)
	Kit.block(m, C(0, 5.1, -4.2), V(8.4, 8.2, 3), tiny(M.hole))
	M.shield(m, C(0, 11, -7.45), 4.4, c.colony, M.gold)
	for i = 0, 2 do -- portcullis of stings
		M.spike(m, V(-2.6 + i * 2.6, 10.4, -5.9), V(-2.6 + i * 2.6, 6.2, -6.2), 1.1, tiny(M.bone))
	end
	-- segmented tail arching over the gate
	local tail = { V(0, 12, 12), V(0, 18, 14), V(0, 24.4, 13), V(0, 30, 9.4), V(0, 33, 4), V(0, 33, -2) }
	for i, p in tail do
		local d = 8 - i * 0.65
		local prev = if i > 1 then tail[i - 1] else V(0, 6, 8)
		local up = (p - prev).Unit
		Kit.block(m, CFrame.fromMatrix(p, Vector3.xAxis, up), V(d * 0.9, d * 0.8, d * 0.8), shell)
		local reach = (p - prev).Magnitude -- the joint runs from one plate to the next
		Kit.block(
			m,
			CFrame.fromMatrix(p - up * reach / 2, Vector3.xAxis, up),
			V(d * 0.66, reach, d * 0.6),
			tiny(dark)
		)
	end
	Kit.block(m, C(0, 30.6, -6.8) * A(0.5, 0, 0), V(4.8, 5.6, 4.8), dark)
	M.claw(m, { V(0, 29, -8.4), V(0, 25.6, -10.4), V(0, 21.6, -9.6) }, 2.2, M.black)
	Kit.ball(m, C(0, 21.2, -9.5), 1.4, M.glow(rgb(150, 255, 70), "Bob"))
	-- pincers either side of the road
	for _, x in { -1, 1 } do
		M.bar(m, V(x * 11, 3, 4), V(x * 15, 9, 0), 2.7, shell)
		Kit.block(m, C(x * 15, 9, 0), V(3.6, 3.6, 3.6), dark)
		M.bar(m, V(x * 15, 9, 0), V(x * 14, 7, -5), 2.5, shell)
		Kit.block(m, C(x * 13.8, 6.8, -6.8), V(5.6, 4.6, 5.4), shell)
		Kit.block(m, C(x * 13.8, 9.3, -6.6), V(3.8, 0.7, 3.8), tiny(look(rgb(222, 160, 84))))
		M.claw(m, { V(x * 15, 7, -8.6), V(x * 16.2, 7.2, -12), V(x * 13.4, 6.8, -15.8) }, 2.7, dark)
		M.bar(m, V(x * 12.4, 6.4, -9), V(x * 10.8, 5.8, -14), 2, dark)
		for i = 0, 1 do
			M.claw(
				m,
				{ V(x * 11.6, 5, 7 + i * 5), V(x * 15.4, 9.4, 8 + i * 5), V(x * 16.8, 0.6, 9 + i * 5) },
				1.8,
				shell
			)
		end
	end
end

function B.mantis_shrine(m, c)
	local green, pale = look(rgb(112, 186, 62)), look(rgb(186, 222, 110))
	local wall = look(rgb(246, 236, 208))
	local lacquer = look(rgb(150, 44, 38))
	Kit.block(m, C(0, 0.8, 1.6), V(34, 1.6, 31), Kit.studded(solid(M.stone)))
	Kit.block(m, C(0, 2.1, 2.4), V(26, 1.2, 25), Kit.studded(solid(M.stoneDark)))
	for i = 0, 1 do
		Kit.block(m, C(0, 0.5 + i * 0.55, -15.4 + i * 1.6), V(9, 1 + i * 1.1, 2.4), solid(M.stone))
	end
	-- three leaf-roofed tiers
	local y = 2.7
	for tier, w in { 17, 12.5, 8.5 } do
		local h = 6.6 - tier * 0.7
		Kit.block(m, C(0, y + h / 2, 4), V(w, h, w), solid(wall))
		for _, x in { -1, 1 } do
			Kit.cylinder(m, C(x * (w / 2 - 0.2), y + h / 2, 4 - w / 2), h, 1.3, lacquer)
		end
		y += h
		local rw = w + 7 - tier
		Kit.block(
			m,
			C(0, y + 0.5, 4),
			V(rw, 1.1, rw),
			Kit.studded(if tier % 2 == 1 then M.leafDark else M.leaf)
		)
		Kit.block(
			m,
			C(0, y + 1.4, 4),
			V(rw * 0.72, 1, rw * 0.72),
			Kit.studded(if tier % 2 == 1 then M.leaf else M.leafDark)
		)
		Kit.ring(C(0, y + 0.6, 4) * A(0, math.pi / 4, 0), 4, rw * 0.6, function(_, cf) -- upturned leaf tips
			M.spike(m, (cf * C(0, -0.1, 4.4)).Position, (cf * C(0, 2.2, -2.4)).Position, 2.6, M.leaf, 1)
		end)
		y += 1.9
	end
	-- crowning mantis head
	local head = V(7.6, 3.12, 3.2)
	Kit.block(m, C(0, y + 1.16, 3.2), V(4, 2.4, 3), green)
	Kit.block(m, C(0, y - 0.1, 2.6), V(2.2, 1.6, 2.6), pale)
	Kit.block(m, C(0, y + 3.2, 3), head, green)
	M.eyes(m, C(0, y + 3.2, 3), head, 2.2, M.glow(rgb(255, 226, 130)))
	for _, x in { -1, 1 } do
		M.claw(m, { V(x * 1.2, y + 4.4, 3), V(x * 2.4, y + 7, 1.4), V(x * 5, y + 8, 0) }, 0.45, tiny(green))
		-- folded raptor arms guarding the stairs
		M.bar(m, V(x * 12.4, 1.2, -9), V(x * 14, 15.6, -9), 2.7, solid(green))
		Kit.block(m, C(x * 14, 15.6, -9), V(3.2, 3, 3.2), pale)
		M.bar(m, V(x * 14, 15.6, -9), V(x * 9.6, 21, -11.6), 2.2, green)
		Kit.block(m, C(x * 9.6, 21, -11.6), V(2.6, 2.6, 2.6), pale)
		M.bar(m, V(x * 9.6, 21, -11.6), V(x * 9.4, 7.4, -14.4), 1.9, green, 1.3)
		for i = 0, 3 do
			M.bar(
				m,
				V(x * 9.9, 18.6 - i * 2.8, -12.2 - i * 0.5),
				V(x * 11.8, 17 - i * 2.8, -12.8 - i * 0.5),
				0.6,
				tiny(M.barkDark)
			)
		end
		M.banner(m, C(x * 5.6, 8.6, -5.4), 3.4, 6, c.colony)
		Kit.limb(m, V(x * 8.6, 1.5, -12), V(x * 8.6, 4, -12), 1, M.stoneDark)
		Kit.egg(m, C(x * 8.6, 4.8, -12), V(2.6, 2.2, 2.6), M.glow(c.colony)) -- shrine lamps
	end
	Kit.block(m, C(0, 5, -4.6), V(5.4, 5.6, 0.6), M.hole)
	M.shield(m, C(0, 9.4, -7), 3.6, c.colony, M.gold)
end

function B.tarantula_burrow(m, c)
	local fur, furDark =
		look(rgb(122, 82, 74), Enum.Material.Fabric), look(rgb(82, 56, 62), Enum.Material.Fabric)
	local knee = look(rgb(240, 120, 40), Enum.Material.Fabric)
	local web = look(rgb(245, 245, 250), nil, { transparency = 0.1, shadow = false })
	Soil.mound(m, C(0, 0, 2), V(35, 9, 33), Soil.mid)
	Kit.block(m, C(0, 12.4, 9.6), V(17, 11, 16.4), fur) -- abdomen in steps
	Kit.block(m, C(0, 19, 9.6), V(12.6, 3, 12), look(rgb(150, 104, 92), Enum.Material.Fabric))
	Kit.block(m, C(0, 13, 18), V(8, 7, 2), tiny(knee))
	local head = V(13.6, 7.4, 11.4)
	Kit.block(m, C(0, 9.6, -4.8), head, solid(furDark)) -- the head is the porch
	Kit.block(m, C(0, 13.7, -3.8), V(9, 1, 7), tiny(fur))
	M.eyes(m, C(0, 9.8, -4.8), head, 3.4)
	Soil.door(m, C(0, 0, -12.4), 7.2, 7, furDark.color :: Color3, c.colony)
	for _, x in { -1, 1 } do
		M.claw(m, { V(x * 4.4, 7.4, -10), V(x * 5, 6.6, -13), V(x * 4.4, 2.6, -14.4) }, 2, M.black) -- fangs
		Kit.block(m, C(x * 1.5, 11.6, -10.4), V(1.6, 1.6, 0.8), tiny(M.black)) -- the small middle pair
		for i, z in { -8, -1, 6, 12 } do -- eight arching legs
			local kneeAt = V(x * (13.4 - i * 0.5), 21 + (i % 2) * 2.4, z * 1.1 - 1)
			M.bar(m, V(x * 5, 9.4, z * 0.4), kneeAt, 2.4, fur)
			Kit.block(m, C(kneeAt), V(3, 3, 3), knee)
			M.bar(m, kneeAt, V(x * 18.2, 0.5, z * 1.3 - 0.6), 2, furDark)
		end
		-- webs strung between the knees
		Kit.limb(m, V(x * 12.9, 23.4, -9.8), V(x * 12.4, 21, -2.1), 0.3, web)
		Kit.limb(m, V(x * 12.4, 21, -2.1), V(x * 11.9, 23.4, 5.6), 0.3, web)
		Kit.limb(m, V(x * 15.6, 13, -10.4), V(x * 15.4, 12, 6.4), 0.3, web)
		Kit.limb(m, V(x * 17, 6, -11), V(x * 16.8, 6, 7.4), 0.3, web)
		Kit.limb(m, V(x * 12.9, 23, -9.8), V(x * 16.8, 6, -2), 0.25, web)
		Kit.limb(m, V(x * 12.6, 21, -2.1), V(x * 17, 6, -11), 0.25, web)
		Kit.limb(m, V(x * 12.4, 21, -2.1), V(x * 16.8, 6, 7.4), 0.25, web)
		M.standard(m, C(x * 8.8, 0, -15.4), 12, 4, 7, c.colony)
		Kit.limb(m, V(x * 12.4, 21, -2.1), V(x * 12.4, 14.6, -2.1), 0.25, web)
		Kit.egg(m, C(x * 12.4, 12.6, -2.1), V(2.8, 4.8, 2.8), tiny(M.silk)) -- wrapped lunch
	end
	for i, w in { 7, 3, 7 } do -- hourglass mark
		Kit.block(m, C(0, 20.6, 3 + i * 3), V(w, 0.8, 3), look(c.colony))
	end
end

return B
