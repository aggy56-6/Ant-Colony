--!strict
-- Divine and Titan barracks, and the two grand Amber ones.
local Kit = require(script.Parent.Parent.Kit)
local M = require(script.Parent.Parent.BuildingParts.Military)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)
local Props = require(script.Parent.Parent.BuildingParts.Props)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb, look, solid, tiny = Kit.rgb, M.look, M.solid, M.tiny
local B: { [string]: M.Builder } = {}

function B.moth_citadel(m, c)
	local silk, silkDim =
		look(rgb(246, 236, 220), Enum.Material.Fabric), look(rgb(222, 204, 190), Enum.Material.Fabric)
	local wing, wingRim =
		look(rgb(170, 104, 84), Enum.Material.Fabric), look(rgb(96, 58, 70), Enum.Material.Fabric)
	local band = look(rgb(250, 214, 160), Enum.Material.Fabric)
	local moon = rgb(190, 235, 255)
	Soil.pad(m, 41, 38, silkDim.color)
	Kit.cylinder(m, C(0, 0.8, 1), 1.6, 34, solid(silkDim))
	-- wings spread behind the citadel: dark rim, warm field, pale band, eye spot
	local function eyeSpot(cf: CFrame, d: number)
		M.disc(m, cf, d, 0.7, tiny(M.black))
		M.disc(m, cf * C(0, 0, -0.2), d * 0.76, 0.7, tiny(look(c.colony)))
		M.disc(m, cf * C(0, 0, -0.4), d * 0.4, 0.7, M.glow(moon))
	end
	for _, x in { -1, 1 } do
		local fore = C(x * 12.4, 27, 11) * A(0, x * 0.16, x * -0.82)
		Kit.egg(m, fore, V(15.6, 29, 0.9), wingRim)
		Kit.egg(m, fore * C(0, -0.8, 0), V(13.4, 26, 1.5), wing)
		Kit.egg(m, fore * C(0, 7.4, -0.3), V(9, 3.4, 1.1), tiny(band))
		eyeSpot(fore * C(0, 1.6, -0.5), 6.4)
		local hind = C(x * 11.4, 12.4, 12) * A(0, x * 0.16, x * -2.05)
		Kit.egg(m, hind, V(13.6, 19, 0.9), wingRim)
		Kit.egg(m, hind * C(0, -0.8, 0), V(11.4, 16.6, 1.5), wing)
		eyeSpot(hind * C(0, 1.4, -0.4), 4.6)
		-- side cocoons
		Kit.egg(m, C(x * 11.6, 6, -3), V(8, 17, 8), solid(silk))
		Kit.cylinder(m, C(x * 11.6, 7.6, -3), 1, 8.1, tiny(silkDim))
		M.spike(m, V(x * 11.6, 10, -3), V(x * 11.6, 20, -3), 2.4, silkDim)
		M.banner(m, C(x * 11.6, 12.4, -7.4), 4, 8.4, c.colony)
		Kit.limb(m, V(x * 11.6, 13.6, -3), V(x * 4, 19, 1), 0.4, tiny(silk))
		-- feathered antennae
		M.horn(m, { V(x * 1.6, 34, 1), V(x * 4.6, 39, -1), V(x * 9.6, 42.4, -3) }, 0.9, band)
		for i = 0, 2 do
			local base = V(x * (3.4 + i * 2.1), 37.2 + i * 1.8, -0.4 - i * 0.8)
			M.spike(m, base, base + V(x * -0.6, 3.6, 0), 0.7, tiny(band))
		end
	end
	-- cocoon keep with the matriarch's head emerging
	Kit.egg(m, C(0, 9, 2), V(18, 27, 18), solid(silk))
	Kit.egg(m, C(0, 17.6, 2), V(14.6, 17, 14.6), silkDim)
	for i, y in { 14.4, 18.6 } do -- wound threads
		Kit.cylinder(m, C(0, y, 2) * A(0.1, 0, 0.16 * (i * 2 - 3)), 0.7, 16.8 - i * 0.9, tiny(silk))
	end
	Kit.cylinder(m, C(0, 23.4, 2), 1.6, 12.4, tiny(M.cloth(c.colony)))
	Kit.ring(C(0, 26.4, 1.6), 7, 3.4, function(_, cf) -- fur ruff
		Kit.egg(m, cf * A(0.5, 0, 0), V(5.6, 6.6, 4.6), band)
	end)
	Kit.egg(m, C(0, 31.4, 0.6), V(9, 8, 8), wing)
	for _, x in { -1, 1 } do
		Kit.ball(m, C(x * 3.4, 31.6, -1.6), 3.8, look(rgb(40, 28, 54), nil, { reflectance = 0.25 }))
		Kit.ball(m, C(x * 3.9, 32.6, -3.1), 0.9, M.glow(moon, "Glint"))
	end
	Soil.door(m, C(0, 1, -8.6), 7, 5, silkDim.color :: Color3, c.colony)
	Kit.block(m, C(0, 0.6, -14.6), V(9, 1.2, 5), solid(silkDim))
	local lamp = Kit.ball(m, C(0, 40.8, -1), 4.6, M.glow(moon, "Bob"))
	Kit.light(lamp, moon, 40, 1.4)
end

function B.hercules_forge(m, c)
	local olive = look(rgb(178, 166, 62), nil, { reflectance = 0.1 })
	local horn = look(rgb(62, 48, 54), nil, { reflectance = 0.14 })
	local ember = rgb(255, 136, 40)
	Kit.block(m, C(0, 0.8, 1), V(44, 1.6, 38), solid(M.stoneDark))
	Kit.block(m, C(0, 7.4, 6), V(33, 12, 25), solid(M.bark))
	-- wing-case roof
	for _, x in { -1, 1 } do
		Kit.egg(m, C(x * 7.4, 13, 7.4) * A(0, 0, x * -0.12), V(22, 24, 32), olive)
		for _, p in { V(12.6, 21, 3), V(15.2, 18, 11), V(9, 23, 11), V(7, 23.4, 1) } do -- spots
			local out = V(p.X - 7.4, (p.Y - 13) * 0.9, (p.Z - 7.4) * 0.45).Unit
			local onShell = V(x * (7.4 + out.X * 10.6), 13 + out.Y * 11.6, 7.4 + out.Z * 15)
			Kit.egg(
				m,
				CFrame.lookAt(onShell, onShell + V(out.X * x, out.Y, out.Z)),
				V(3.6, 3.6, 1.6),
				tiny(horn)
			)
		end
		-- log pillars
		Kit.cylinder(m, C(x * 7.6, 7.6, -8.6), 13.6, 3.4, solid(M.wood))
		Kit.cylinder(m, C(x * 7.6, 3, -8.6), 1.6, 3.9, tiny(look(c.colony)))
		Kit.cylinder(m, C(x * 15.4, 6.8, -8), 12, 3, solid(M.wood))
		M.banner(m, C(x * 11.5, 12.4, -8.4), 4.6, 9, c.colony)
		Kit.cylinder(m, C(x * 13.4, 2.4, -14.4), 3.2, 3.6, M.stone) -- braziers
		Kit.egg(m, C(x * 13.4, 4.8, -14.4), V(3, 4.4, 3), M.glow(ember))
	end
	-- head and the two great horns
	Kit.egg(m, C(0, 17.4, -6.6), V(17, 13, 13), horn)
	M.horn(
		m,
		{ V(0, 21, -7), V(0, 29.6, -10), V(0, 35.6, -14.6), V(0, 37.6, -20), V(0, 34.4, -24.6) },
		5.4,
		horn
	)
	M.horn(m, { V(0, 15.6, -10), V(0, 17.4, -16.6), V(0, 23, -21.6) }, 4, horn)
	Kit.egg(m, C(0, 34, -16.6), V(2.2, 3, 2.6), tiny(horn))
	for _, x in { -1, 1 } do
		Kit.egg(m, C(x * 4.6, 18.8, -11.2), V(4.6, 5.2, 3.6), tiny(look(Props.white)))
		Kit.egg(m, C(x * 4.2, 18.7, -12.5), V(2.6, 3.2, 1.9), tiny(look(Props.ink)))
		M.spike(m, V(x * 6, 20, -6), V(x * 14, 27, -10.6), 3, horn)
	end
	Kit.block(m, C(0, 13.2, -9.4), V(34, 2.2, 4), M.wood)
	M.shield(m, C(0, 12.4, -11.6), 4.6, c.colony, M.gold)
	Kit.block(m, C(0, 6.4, -6.6), V(11, 9.8, 1), M.hole)
	Kit.egg(m, C(0, 2.6, -7.2), V(7, 4.6, 1.6), M.glow(ember)) -- hearth
	Kit.block(m, C(0, 0.5, -19.3), V(13, 1, 3), solid(M.stone))
	-- barbell: a pencil with coin weights
	Kit.limb(m, V(17.4, 3.7, -17.6), V(17.4, 3.7, -9.4), 0.8, look(rgb(250, 190, 50)))
	for _, z in { -16.4, -10.6 } do
		M.disc(m, C(17.4, 3.7, z), 5.6, 0.8, M.gold)
	end
	-- chimney
	Kit.cylinder(m, C(-14, 14, 15), 26, 4.6, solid(M.stone))
	Kit.cylinder(m, C(-14, 27.4, 15), 1.6, 5.8, M.stoneDark)
	Kit.cylinder(m, C(-14, 28, 15), 1, 4, M.glow(ember))
	for i, y in { 31, 34, 36.6 } do
		Kit.ball(
			m,
			C(-14 + i * 0.7, y, 15),
			4.4 - i * 0.8,
			look(rgb(236, 230, 224), nil, { transparency = 0.35, shadow = false, name = "Bob" })
		)
	end
end

function B.centipede_vault(m, c)
	local plate = look(rgb(126, 36, 34), nil, { reflectance = 0.12 })
	local seam = look(rgb(64, 24, 30), nil, { reflectance = 0.08 })
	local leg = look(rgb(250, 160, 44))
	local eye = rgb(255, 236, 80)
	Soil.pad(m, 50, 44)
	-- the ribbed tunnel is the beast's own shed skin
	for i = 0, 5 do
		local z = -11 + i * 5.2
		Kit.limb(m, V(0, 4, z - 2.4), V(0, 4, z + 2), 24 - math.abs(i - 1) * 0.5, solid(plate))
		if i < 5 then
			Kit.limb(m, V(0, 4, z + 1.8), V(0, 4, z + 3), 21, seam)
		end
		for _, x in { -1, 1 } do
			local kneeAt = V(x * 18, 11 - i * 0.4, z - 1.6)
			Kit.limb(m, V(x * 9.6, 8, z), kneeAt, 2, leg)
			M.spike(m, kneeAt + V(x * -0.4, 0.7, 0), V(x * 23.6, -0.6, z - 3.4), 2.2, leg)
		end
	end
	-- vault mouth and its coin door, rolled aside
	M.disc(m, C(0, 4, -14.4), 25.6, 2.4, solid(M.stoneDark))
	M.disc(m, C(0, 4, -14.8), 20.6, 2.4, M.gold)
	M.disc(m, C(0, 4, -15.1), 17.6, 2.2, tiny(M.hole))
	local door = C(15.4, 8.4, -17.6) * A(math.rad(8), math.rad(-14), 0)
	M.disc(m, door, 17, 1.8, solid(M.gold))
	M.disc(m, door * C(0, 0, -0.4), 14, 1.6, M.look(rgb(206, 150, 46), Enum.Material.Metal))
	M.disc(m, door * C(0, 0, -0.9), 6, 1.4, look(c.colony, nil, { shadow = false }))
	for i = 0, 2 do -- locking wheel
		Kit.block(m, door * C(0, 0, -1.6) * A(0, 0, i * math.pi / 3), V(10.4, 0.9, 0.8), tiny(M.metal))
	end
	-- the resident, reared over its hall
	local body =
		{ V(0, 15, 17), V(0, 21.4, 18.4), V(0, 28, 17.4), V(0, 33.8, 14), V(0, 38, 8.6), V(0, 39.6, 2) }
	for i, p in body do
		local prev = if i > 1 then body[i - 1] else V(0, 9, 14)
		local up = (p - prev).Unit
		local cf = CFrame.fromMatrix(p, Vector3.xAxis, up)
		local w = 11 - i * 0.4
		Kit.egg(m, cf, V(w, 8, 7), if i % 2 == 0 then seam else plate)
		for _, x in { -1, 1 } do
			local hip = (cf * C(x * w * 0.36, 0, -1)).Position
			local kneeAt = (cf * C(x * (w * 0.5 + 3.4), 1.4, -2.4)).Position
			if i == 6 then
				Kit.limb(m, hip, kneeAt, 1.4, leg)
				hip = kneeAt + V(x * -0.3, 0, 0.3)
			end
			M.spike(m, hip, (cf * C(x * (w * 0.5 + 6), 0, -6.4)).Position, 1.6, leg)
		end
	end
	Kit.egg(
		m,
		C(0, 39.4, -5) * A(0.12, 0, 0),
		V(11.6, 6.4, 11),
		look(rgb(176, 46, 36), nil, { reflectance = 0.12 })
	)
	for _, x in { -1, 1 } do
		Kit.ball(m, C(x * 4, 41, -8), 2.4, M.glow(eye))
		M.horn(m, { V(x * 5, 37.6, -5), V(x * 7, 35.8, -10.4), V(x * 1.8, 34.4, -13) }, 2.4, M.black)
		M.horn(m, { V(x * 2, 41, -9.6), V(x * 6.4, 45.6, -13), V(x * 13, 45, -16.6) }, 1, leg)
		Soil.pennant(m, C(x * 13 - 4, 0, -20.6) * A(0, if x < 0 then math.pi else 0, 0), 15, c.colony, 2.6)
	end
	Kit.block(m, C(0, 0.4, -18.6), V(12, 0.8, 6), solid(M.stone))
end

function B.velvet_burrow(m, c)
	local velvet, dark =
		look(rgb(208, 44, 40), Enum.Material.Fabric), look(rgb(150, 26, 38), Enum.Material.Fabric)
	Soil.pad(m, 23.6, 23.6)
	-- a tomato pincushion
	Kit.ring(C(0, 5.4, 1.4) * A(0, math.pi / 8, 0), 8, 4.6, function(i, cf)
		Kit.egg(m, cf, V(8.6, 12, 11), if i % 2 == 0 then solid(velvet) else solid(dark))
	end)
	for i = 0, 4 do -- felt calyx
		local a = A(0, i / 5 * 2 * math.pi, 0)
		M.leafBlade(
			m,
			(C(0, 11.7, 1.4) * a).Position,
			(C(0, 9.9, 1.4) * a * C(0, 0, -7.6)).Position,
			3,
			M.leafDark,
			(a * C(0, 1, -0.24)).Position
		)
	end
	Kit.ball(m, C(0, 11.6, 1.4), 2.4, M.leafDark)
	for i, p in
		{
			{ V(0, 9, 1.4), V(1, 20.6, 3) },
			{ V(-3, 8, 2), V(-8, 18.6, 4.4) },
			{ V(3, 8, 1), V(8.6, 17, -0.6) },
			{ V(-3, 8, -1), V(-7.4, 14.6, -5.6) },
			{ V(3, 8, 4), V(6, 15.6, 9) },
		}
	do -- pins
		Kit.limb(m, p[1], p[2], 0.4, M.metal)
		Kit.ball(
			m,
			C(p[2]),
			2.2,
			look(if i % 2 == 1 then c.colony else M.silk.color :: Color3, nil, { reflectance = 0.15 })
		)
	end
	Soil.door(m, C(0, 0, -9.6), 5, 4, dark.color :: Color3, M.gold.color :: Color3)
	for _, x in { -1, 1 } do -- tied-back curtains
		M.spike(m, V(x * 1.6, 8, -10.2), V(x * 3.6, 0, -10.4), 2.4, M.cloth(c.colony), 0.9)
		M.horn(m, { V(x * 7, 0, -8.6), V(x * 8.8, 4, -9.6), V(x * 7, 7.4, -10.6) }, 1.3, M.black)
	end
	Kit.limb(m, V(-4, 6.7, -10.2), V(4, 6.7, -10.2), 0.6, tiny(M.gold))
	Kit.cylinder(m, C(0, 5.4, 1.4), 1, 20.4, tiny(M.silk)) -- white stripe
	M.shield(m, C(0, 8.6, -7.8) * A(math.rad(25), 0, 0), 3, c.colony, M.gold)
end

function B.banner_court(m, c)
	local pencil = look(rgb(250, 190, 50))
	local ivory, red = look(rgb(246, 240, 224)), look(rgb(190, 44, 44))
	-- dais of draughts pieces
	Kit.cylinder(m, C(0, 0.7, 0), 1.4, 26.4, solid(red))
	Kit.cylinder(m, C(0, 1.9, 0.6), 1.2, 21, solid(ivory))
	Kit.cylinder(m, C(0, 3.1, 1.2), 1.2, 15, solid(red))
	Kit.cylinder(m, C(0, 3.8, 1.2), 0.4, 11, tiny(M.cloth(c.colony)))
	Kit.block(m, C(0, 0.9, -10.2), V(6.4, 1.6, 5), solid(ivory))
	Kit.block(m, C(0, 1.9, -8.2), V(6.4, 1.2, 4), solid(ivory))
	-- pencil mast with the great banner
	Kit.cylinder(m, C(0, 15, 3), 23, 2.6, solid(pencil))
	Kit.cylinder(m, C(0, 27, 3), 1.6, 2.7, M.metal)
	Kit.cylinder(m, C(0, 28.8, 3), 2.2, 2.7, look(rgb(240, 130, 140)))
	Kit.limb(m, V(-7.4, 25, 1.4), V(7.4, 25, 1.4), 0.9, M.gold)
	Kit.block(m, C(0, 18, 1.2), V(12, 13.4, 0.4), M.cloth(c.colony))
	for _, x in { -1, 1 } do
		Kit.wedge(
			m,
			C(x * 3, 9.6, 1.2) * A(0, x * math.pi / 2, 0) * A(math.pi, 0, 0),
			V(0.4, 3.4, 6),
			M.cloth(c.colony)
		)
		Kit.block(m, C(x * 5.6, 18, 1.1), V(0.8, 13.4, 0.5), tiny(M.gold))
		Kit.ball(m, C(x * 7.6, 25, 1.4), 1.8, M.gold)
		-- jaws emblem
		M.horn(
			m,
			{ V(x * 1, 15.4, 0.9), V(x * 3.6, 17.6, 0.8), V(x * 3, 21, 0.8), V(x * 0.7, 22, 0.8) },
			1.3,
			tiny(ivory)
		)
		-- side standards and knucklebone guards
		M.standard(m, C(x * 9.4, 1.2, -4), 15, 3.8, 8, c.colony)
		M.standard(m, C(x * 9.6, 1.2, 4.6), 18, 3.8, 8, c.colony)
		Kit.block(m, C(x * 7.6, 2.8, -8.6) * A(0, x * 0.3, 0), V(3, 3, 3), solid(ivory)) -- dice
		Kit.egg(m, C(x * 7.6, 4.3, -8.6), V(1.1, 0.3, 1.1), tiny(look(c.colony)))
		Kit.egg(
			m,
			C(x * 7.6, 2.8, -8.6) * A(0, x * 0.3, 0) * C(0, 0, -1.5),
			V(1.1, 1.1, 0.3),
			tiny(look(c.colony))
		)
	end
	Kit.egg(m, C(0, 15.4, 0.9), V(3, 3, 1), tiny(ivory))
end

return B
