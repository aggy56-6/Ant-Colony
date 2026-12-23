--!strict
-- Homes of the Night Market's hunters. Each shows its resident's trick: threads and drops, a log that looks back at
-- you, sleepers under a beam, a crystal, leaking barrels, and a hall that holds up the moon.
local Kit = require(script.Parent.Parent.Kit)
local M = require(script.Parent.Parent.BuildingParts.Military)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb, look, solid, tiny = Kit.rgb, M.look, M.solid, M.tiny
local QUARTER = math.pi / 4
local B: { [string]: M.Builder } = {}

-- Pieces that swing together from one point, where their thread is tied.
local function hang(parts: { BasePart }, from: Vector3)
	for _, part in parts do
		part.PivotOffset = part.CFrame:Inverse() * C(from)
	end
end

function B.bolas_den(m, c)
	local bark, tip = look(rgb(92, 68, 84), Enum.Material.Wood), look(rgb(128, 98, 108), Enum.Material.Wood)
	local silk = look(rgb(244, 240, 230), nil, { shadow = false })
	local drop = M.glow(rgb(255, 150, 206), "Hang")
	local cream = look(rgb(236, 218, 186), Enum.Material.Fabric)
	Soil.pad(m, 26.4, 26.4)
	-- a burrow like the spider's own back: round, humped, banded
	Kit.block(m, C(0, 4, 3.4), V(15, 8, 13), solid(cream))
	Kit.block(m, C(0, 9, 3.6), V(11.4, 3, 9.6), look(rgb(250, 238, 214), Enum.Material.Fabric))
	Kit.block(m, C(0, 4.6, 3.4), V(15.8, 2.6, 5), M.cloth(c.colony))
	for _, x in { -1, 1 } do
		Kit.block(m, C(x * 4.4, 11.6, 2.4) * A(0, 0, x * -0.25), V(4.4, 3.4, 4.4), cream)
	end
	Soil.door(m, C(0, 0, -3.6), 6, 4, rgb(104, 72, 108), c.colony)
	for _, x in { -1, 1 } do -- it watches over its door
		Kit.block(m, C(x * 3.6, 9.4, -1.5), V(2, 2, 1), M.glow(rgb(255, 214, 120)))
		Kit.block(m, C(x * 3.4, 9.4, -1.9), V(0.6, 1.5, 0.7), tiny(M.black))
	end
	-- two bent branches carry the web
	local tops = {}
	for _, x in { -1, 1 } do
		local path = { V(x * 10.6, 0, -4), V(x * 11.6, 9, -4.6), V(x * 9, 17.4, -5), V(x * 3.4, 21.6, -5.2) }
		M.claw(m, path, 2.2, bark, tip)
		M.bar(m, V(x * 11.2, 8, -4.6), V(x * 12.6, 14, -2.4), 0.9, tip)
		table.insert(tops, path)
	end
	local hub = V(0, 14.4, -5)
	local rim = {
		V(-9.6, 16.4, -5),
		V(-4, 21, -5.2),
		V(4, 21, -5.2),
		V(9.6, 16.4, -5),
		V(11, 9, -4.8),
		V(-11, 9, -4.8),
	}
	for i, p in rim do
		Kit.limb(m, hub, p, 0.22, silk)
		local q = rim[i % #rim + 1]
		for _, k in { 0.42, 0.74 } do
			Kit.limb(m, hub:Lerp(p, k), hub:Lerp(q, k), 0.18, silk)
		end
	end
	Kit.block(m, C(hub), V(1.5, 1.5, 0.5), tiny(look(c.colony)))
	-- drops on their threads
	for i, p in { V(-7.2, 18.4, -5.7), V(7.2, 18.4, -5.7), V(4.2, 20.6, -5.8) } do
		local long = ({ 7.6, 9.6, 5 })[i]
		local thread = Kit.limb(
			m,
			p,
			p - V(0, long, 0),
			0.2,
			look(silk.color :: Color3, nil, { shadow = false, name = "Hang" })
		)
		local ball = Kit.block(m, C(p - V(0, long + 0.7, 0)) * A(QUARTER, 0, QUARTER), V(1.7, 1.7, 1.7), drop)
		hang({ thread, ball }, p)
	end
	M.standard(m, C(-9.4, 0, 8.6), 13, 3.6, 7, c.colony)
	for _, p in { V(8.6, 1.2, -9.4), V(10.4, 0.9, -7.2) } do -- wrapped leftovers
		Kit.egg(m, C(p) * A(0, p.X, 0.3), V(2.6, 3.6, 2.6), M.silk)
	end
end

function B.ambush_log(m, c)
	local eye = rgb(255, 84, 60)
	local litter = { rgb(150, 86, 48), rgb(184, 112, 50), rgb(112, 74, 46) }
	Soil.pad(m, 29, 26)
	-- the log
	local lying = C(0, 6.4, 1.6) * A(math.pi / 2, 0, 0)
	Kit.cylinder(m, lying, 21, 13.4, solid(M.barkDark))
	for i, a in { -1.05, -0.35, 0.4, 1.1 } do -- ridges of bark
		Kit.block(m, C(0, 6.4, 1.6) * A(0, 0, a) * C(0, 6.7, 0), V(2.2, 0.9, 20 - i % 2 * 3), M.bark)
	end
	M.disc(m, C(0, 6.4, -8.9), 14.2, 1.2, M.bark)
	M.disc(m, C(0, 6.4, -9.24), 11.4, 1.2, tiny(M.hole))
	M.disc(m, C(0, 6.4, 12.3), 12.4, 0.8, look(rgb(222, 182, 126), Enum.Material.Wood))
	M.disc(m, C(0, 6.4, 12.55), 6.4, 0.8, tiny(look(rgb(196, 146, 92), Enum.Material.Wood)))
	-- somebody is at home
	for _, x in { -1, 1 } do
		Kit.block(m, C(x * 2.3, 7.6, -9.9) * A(0, 0, x * -0.3), V(2.5, 1.7, 0.6), M.glow(eye))
		Kit.block(m, C(x * 2.1, 7.6, -10.2), V(0.6, 1.4, 0.4), tiny(M.black))
		M.claw(
			m,
			{ V(x * 3.6, 2.4, -8.4), V(x * 5.4, 4.6, -11.4), V(x * 2.6, 1, -12.8) },
			1.3,
			look(rgb(58, 50, 62)),
			look(rgb(214, 48, 58))
		)
	end
	M.claw(m, { V(0, 5.4, -9.4), V(0, 3.8, -11.4), V(0, 1.6, -11.8) }, 0.9, tiny(look(rgb(214, 48, 58))))
	-- a cloak of leaves thrown over the back
	for i, p in { V(-0.5, -1.45, -4), V(0.45, 1.4, -1.4), V(-0.3, -1.3, 2.6), V(0.35, 1.45, 6) } do
		local function on(angle: number, z: number): Vector3
			return V(math.sin(angle) * 7.7, 6.4 + math.cos(angle) * 7.7, z)
		end
		local middle = (p.X + p.Y) / 2
		local cf = CFrame.lookAt(on(p.X, p.Z), on(p.Y, p.Z + 1), V(math.sin(middle), math.cos(middle), 0))
		local long = (on(p.Y, p.Z + 1) - on(p.X, p.Z)).Magnitude + 2.6
		local cloth = if i == 2 or i == 3
			then M.cloth(c.colony)
			else look(litter[i % 3 + 1], Enum.Material.Fabric)
		local centre = cf * C(0, 0.4, 1.3 - long / 2)
		Kit.block(m, centre, V(5.4, 0.5, long * 0.74), cloth)
		Kit.block(m, centre * C(0, -0.1, -long * 0.3) * A(0, QUARTER, 0), V(3.8, 0.4, 3.8), tiny(cloth)) -- its point
		Kit.block(m, centre * C(0, 0.3, -0.4), V(0.5, 0.3, long * 0.9), tiny(M.barkDark))
	end
	-- a dead branch for the banner
	M.claw(m, { V(-5, 9, 5.4), V(-10, 15, 5.8), V(-11.4, 20.6, 4.6) }, 1.6, M.barkDark, M.bark)
	M.banner(m, C(-11.4, 19.6, 4.1), 4, 8.4, c.colony)
	-- fallen leaves and a cluster of pale mushrooms
	for i, p in { V(9.6, 0.6, -8.4), V(-9.8, 0.6, -7.2), V(11, 0.6, 4), V(-7, 0.64, -11) } do
		Kit.block(
			m,
			C(p) * A(0.06, i * 1.3, 0.05),
			V(3.4, 0.24, 2.4),
			tiny(look(litter[i % 3 + 1], Enum.Material.Fabric))
		)
	end
	for i, p in { V(8.2, 4.4, 8), V(9.6, 2.8, 5.4) } do
		Kit.cylinder(m, C(p.X, p.Y / 2, p.Z), p.Y, 1, M.bone)
		Kit.cylinder(m, C(p.X, p.Y, p.Z), 1, 4.4 - i, M.glow(rgb(190, 235, 255)))
	end
end

function B.vampire_roost(m, c)
	local wood, pale = look(rgb(62, 46, 66), Enum.Material.Wood), look(rgb(92, 70, 92), Enum.Material.Wood)
	local wine, night =
		look(rgb(150, 34, 62), Enum.Material.Fabric), look(rgb(62, 44, 74), Enum.Material.Fabric)
	local red = rgb(255, 58, 78)
	Soil.pad(m, 29.6, 29.6)
	Kit.cylinder(m, C(0, 0.9, 1), 1.8, 24, solid(M.stoneDark))
	-- a dead tree, split at the top like two horns
	Kit.block(m, C(0, 9, 4.6) * A(0, QUARTER, 0), V(7, 17, 7), solid(wood))
	Kit.block(m, C(0, 9, 4.6), V(6.4, 15, 6.4), pale)
	for _, x in { -1, 1 } do
		M.claw(
			m,
			{ V(x * 1.6, 15, 4.6), V(x * 8.4, 21, 3.6), V(x * 12.6, 27.4, 3), V(x * 9.8, 32.4, 2.6) },
			3,
			wood,
			pale
		)
		M.claw(m, { V(x * 2, 3, 4), V(x * 7, 2.4, 1), V(x * 9.6, 0.4, -2.6) }, 2.4, wood) -- roots
		-- a canopy like a half-folded wing
		local wing = C(x * 7.4, 25.4, 6.6) * A(-0.35, x * -0.1, x * -0.42)
		Kit.block(m, wing, V(13, 0.8, 5.6), wine)
		Kit.block(m, wing * C(0, 0.1, -2.9), V(14, 1.4, 0.9), pale)
		for i = -1, 1 do
			local point = if i == 0 then night else wine
			Kit.block(m, wing * C(i * 4.3, -0.05 * i, 2.7) * A(0, QUARTER, 0), V(3.1, 0.5, 3.1), point)
		end
		Kit.block(m, wing * C(x * 1.4, 0.2, 0.2) * A(0, QUARTER, 0), V(3, 0.9, 3), tiny(look(c.colony)))
	end
	Kit.limb(m, V(-11.4, 21.4, -1.6), V(11.4, 21.4, -1.6), 1.2, wood)
	Kit.limb(m, V(-7, 20.4, 3.4), V(-7, 21.4, -1.8), 0.9, wood)
	Kit.limb(m, V(7, 20.4, 3.4), V(7, 21.4, -1.8), 0.9, wood)
	-- the residents, asleep under the beam
	for i, x in { -8.6, 8.6 } do
		local from = V(x, 21, -1.6)
		local parts: { BasePart } = {}
		local function piece(y: number, size: Vector3, l: Kit.Look, z: number?, tilt: CFrame?)
			local copy = table.clone(l)
			copy.name = "Hang"
			table.insert(
				parts,
				Kit.block(m, C(x, y, -1.6 + (z or 0)) * (tilt or CFrame.identity), size, copy)
			)
		end
		piece(17.1, V(3.8, 8, 2.2), night)
		piece(16, V(2.4, 7.6, 2.8), wine)
		piece(12, V(3, 2.4, 2.4), look(rgb(246, 236, 240), Enum.Material.Fabric))
		piece(10.6, V(2.5, 2, 2.2), night)
		for _, s in { -1, 1 } do
			table.insert(
				parts,
				Kit.block(m, C(x + s * 0.7, 10.6, -2.8), V(0.7, 0.5, 0.3), M.glow(red, "Hang"))
			)
		end
		piece(17.4, V(1.6, 1.6, 0.4), look(c.colony, nil, { shadow = false }), -1.5, A(0, 0, QUARTER))
		hang(parts, from)
		if i == 1 then
			M.standard(m, C(-8.4, 1.8, -6.8), 10, 3.2, 6.4, c.colony)
		end
	end
	-- the feast: a lantern full of nectar, hopefully
	Kit.limb(m, V(0, 20.8, -1.6), V(0, 18, -1.6), 0.3, tiny(M.metal))
	local lamp = Kit.block(m, C(0, 15.4, -1.6) * A(0, QUARTER, 0), V(3.4, 4.6, 3.4), M.glow(red))
	Kit.light(lamp, red, 26, 1.2)
	Kit.block(m, C(0, 18, -1.6) * A(0, QUARTER, 0), V(4.2, 0.8, 4.2), M.gold)
	Kit.block(m, C(0, 12.8, -1.6) * A(0, QUARTER, 0), V(4.2, 0.8, 4.2), M.gold)
	Soil.door(m, C(0, 1.4, -0.4), 7, 4, rgb(62, 46, 66), c.colony)
	Kit.block(m, C(0, 0.6, -12.2), V(8, 1.2, 4), solid(M.stoneDark))
	M.shield(m, C(0, 10.6, 0.7), 3, c.colony, M.gold)
end

-- A six-faced look for little: three slabs turned by a sixth each would flicker, two squares on edge do not.
local function crystal(m: Model, cf: CFrame, w: number, h: number, l: Kit.Look, peak: Kit.Look)
	Kit.block(m, cf * C(0, h / 2, 0) * A(0, QUARTER, 0), V(w, h, w), l)
	Kit.block(m, cf * C(0, h / 2 + 0.5, 0), V(w * 0.86, h + 1, w * 0.86), peak)
	Kit.block(m, cf * C(0, h + w * 0.4, 0) * A(0, QUARTER, 0), V(w * 0.62, w * 0.9, w * 0.62), l)
	Kit.block(m, cf * C(0, h + w * 1.05, 0) * A(0, QUARTER, 0), V(w * 0.3, w * 0.7, w * 0.3), peak)
end

function B.jewel_spire(m, c)
	local emerald, bright =
		look(rgb(28, 176, 120), nil, { reflectance = 0.18, collide = true }),
		look(rgb(92, 226, 168), nil, { reflectance = 0.18 })
	local teal, sea =
		look(rgb(24, 112, 142), nil, { reflectance = 0.18 }),
		look(rgb(74, 176, 200), nil, { reflectance = 0.18 })
	local venom = rgb(214, 120, 255)
	Soil.pad(m, 32.4, 32.4)
	Kit.cylinder(m, C(0, 1, 0), 2, 28, solid(M.stoneDark))
	Kit.cylinder(m, C(0, 2.2, 0), 1, 24, tiny(M.gold))
	Kit.cylinder(m, C(0, 2.5, 0), 0.9, 22, solid(M.stone))
	crystal(m, C(0, 2, 4), 11, 21, emerald, bright)
	crystal(m, C(-9.4, 1.4, 5.4) * A(0.06, 0.3, 0.2), 5.6, 13.4, teal, sea)
	crystal(m, C(9.4, 1.4, 4.4) * A(0.04, -0.4, -0.22), 6, 11, teal, sea)
	crystal(m, C(-6, 1.4, 11) * A(0.16, 0.6, 0.12), 4.4, 9, emerald, bright)
	crystal(m, C(6.6, 1.4, 11) * A(0.2, 0.2, -0.12), 4, 7.4, emerald, bright)
	-- ruby hoops round the great one
	for _, y in { 9.6, 17.4 } do
		Kit.block(m, C(0, y, 4) * A(0, QUARTER, 0), V(11.9, 1.2, 11.9), look(rgb(226, 62, 58)))
	end
	Kit.block(m, C(0, 13.4, 4) * A(0, QUARTER, 0), V(11.6, 2.4, 11.6), look(c.colony))
	-- the third eye turns above its tip
	local eye = Kit.block(m, C(0, 40.6, 4) * A(QUARTER, 0, QUARTER), V(3.8, 3.8, 3.8), M.glow(venom, "Spin"))
	Kit.light(eye, venom, 34, 1.3)
	for i = 0, 2 do -- claws of gold hold its place
		local a = A(0, i / 3 * 2 * math.pi, 0)
		M.claw(m, {
			(C(0, 30.6, 4) * a * C(0, 0, -1.4)).Position,
			(C(0, 35, 4) * a * C(0, 0, -4.6)).Position,
			(C(0, 39, 4) * a * C(0, 0, -3.8)).Position,
		}, 0.9, M.gold)
	end
	Soil.door(m, C(0, 2.8, -5.4), 6.4, 4, rgb(24, 112, 142), M.gold.color :: Color3)
	Kit.block(m, C(0, 1, -14), V(8, 1.6, 4), solid(M.stone))
	for _, x in { -1, 1 } do
		-- two wasps' needles as gateposts
		M.spike(m, V(x * 6.4, 1, -10), V(x * 6.4, 15, -10), 2.4, teal, 2.4)
		Kit.block(m, C(x * 6.4, 5.4, -10) * A(0, QUARTER, 0), V(2.6, 1.2, 2.6), tiny(M.gold))
		Kit.block(m, C(x * 6.4, 15.2, -10) * A(QUARTER, 0, QUARTER), V(1.6, 1.6, 1.6), M.glow(venom))
		M.standard(m, C(x * 11.6, 2, -4.6), 14, 3.8, 7.6, c.colony)
	end
end

function B.acid_crypt(m, c)
	local plum, dark = look(rgb(98, 54, 72)), look(rgb(56, 40, 54))
	local rust = look(rgb(178, 84, 58))
	local acid = rgb(170, 250, 70)
	Soil.pad(m, 41, 38, nil, true)
	Kit.block(m, C(0, 0.9, 1.4), V(37, 1.8, 32), Kit.studded(solid(M.stoneDark)))
	-- the crypt: plates like the resident's own back
	Kit.block(m, C(0, 6.4, 5), V(24, 9.6, 19), solid(M.stone))
	for i = 0, 3 do
		local own = i == 1
		Kit.block(
			m,
			C(0, 12.6 + i % 2 * 0.5, -2.6 + i * 5),
			V((if own then 27 else 26) - math.abs(i - 1.5) * 1.6, 3.2, 5.4),
			if own then look(c.colony) else plum
		)
	end
	Kit.block(m, C(0, 14.8, 5), V(13, 2, 15), dark)
	-- the whip rears over the roof
	local lash =
		{ V(0, 13, 13.6), V(0, 22, 17.4), V(0, 32, 16.6), V(0, 39.6, 11), V(0, 42.4, 2.6), V(0, 39.6, -4) }
	for i = 1, #lash - 1 do
		local along = (lash[i + 1] - lash[i]).Unit
		M.bar(
			m,
			lash[i] - along * 0.8,
			lash[i + 1] + along * 0.8,
			4.4 - i * 0.55,
			if i % 2 == 1 then dark else rust
		)
	end
	local tip = Kit.block(m, C(lash[#lash]) * A(QUARTER, 0, QUARTER), V(4, 4, 4), M.glow(acid))
	Kit.light(tip, acid, 36, 1.3)
	-- claws for a gate
	Soil.door(m, C(0, 1.6, -5.4), 8, 4, dark.color :: Color3, c.colony)
	for _, x in { -1, 1 } do
		M.claw(m, { V(x * 9, 6, -5), V(x * 13.4, 8.4, -9), V(x * 12.4, 7.2, -11) }, 4, plum)
		Kit.block(m, C(x * 11.8, 6.4, -12.6) * A(0, x * 0.2, 0), V(6, 6.6, 5.6), solid(dark))
		Kit.block(m, C(x * 11.8, 10, -12.4) * A(0, x * 0.2, 0), V(4.4, 1, 4), look(c.colony))
		M.bar(m, V(x * 13.6, 6.6, -14.6), V(x * 10.6, 6.2, -17.6), 2, rust)
		M.bar(m, V(x * 10.2, 4.6, -14.8), V(x * 8.4, 4.2, -17), 1.7, rust)
		-- barrels, all of them too full
		for i, p in { V(x * 15.6, 0, 2), V(x * 15.8, 0, 8.6), V(x * 15.4, 0, 14.4) } do
			if x < 0 or i > 1 then
				Kit.cylinder(m, C(p.X, 5, p.Z), 6.6, 5.2, solid(M.wood))
				Kit.cylinder(m, C(p.X, 4.4, p.Z), 0.9, 5.6, tiny(M.metal))
				Kit.cylinder(m, C(p.X, 8.2, p.Z), 0.6, 4.4, M.glow(acid))
			end
		end
	end
	-- one has given up
	Kit.cylinder(m, C(15.8, 3.9, 0.6) * A(math.pi / 2, 0, 0.3), 6.6, 5.2, solid(M.wood))
	Kit.cylinder(m, C(14.6, 1.72, -5.6), 0.4, 6.4, M.glow(acid))
	for i, p in { V(-15.6, 9.6, 2), V(15.8, 9.8, 8.6), V(-15.4, 9.7, 14.4) } do -- fumes
		Kit.ball(
			m,
			C(p + V(0, 1, 0)),
			2.6 - i * 0.2,
			look(rgb(206, 250, 130), nil, { transparency = 0.4, shadow = false, name = "Bob" })
		)
	end
	M.shield(m, C(0, 12.8, -5.44), 5, c.colony, M.gold)
	Kit.block(m, C(0, 0.6, -16.6), V(12, 1.2, 4.6), solid(M.stone))
end

function B.eclipse_hall(m, c)
	local navy, deep =
		look(rgb(58, 68, 140), nil, { reflectance = 0.06 }),
		look(rgb(34, 38, 84), nil, { reflectance = 0.06 })
	local moon = rgb(255, 236, 176)
	local star = M.glow(rgb(236, 240, 255))
	Kit.block(m, C(0, 0.8, 0.6), V(49, 1.6, 44), Kit.studded(solid(M.stoneDark)))
	Kit.block(m, C(0, 2.2, 2), V(43, 1.6, 38), Kit.studded(solid(M.stone)))
	-- the scarab's shell is the hall
	Kit.block(m, C(0, 9, 7), V(33, 12, 26), solid(deep))
	Kit.block(m, C(0, 15.6, 7.2), V(36, 5, 28), Kit.studded(navy))
	Kit.block(m, C(0, 19.6, 7.6), V(29, 4, 22), Kit.studded(look(rgb(76, 88, 168))))
	Kit.block(m, C(0, 17.8, 7.4), V(3, 9.4, 26.6), look(c.colony))
	for i, p in
		{
			V(-13.4, 18.3, -1),
			V(12.4, 18.3, 18),
			V(-8, 21.8, 14),
			V(9, 21.8, 2),
			V(-15, 18.3, 12),
			V(15.4, 18.3, 5),
		}
	do
		local s = if i % 2 == 0 then 1.4 else 1
		Kit.block(m, C(p) * A(0, QUARTER, 0), V(s, 0.7, s), star)
	end
	-- horns of gold hold the moon over the gate
	local at, wide = V(0, 34, 3), 17
	Kit.cylinder(m, C(0, 23.4, 5), 4.2, 10, M.gold)
	local orb = Kit.ball(m, C(at), wide, look(moon, Enum.Material.Neon, { name = "Moon" }))
	Kit.light(orb, moon, 46, 1.3)
	for i, d in
		{
			V(-0.5, 0.35, -0.85),
			V(0.55, -0.1, -0.85),
			V(-0.1, -0.6, -0.8),
			V(0.9, 0.5, 0.1),
			V(-0.95, -0.2, 0.2),
		}
	do
		local out = d.Unit
		Kit.egg(
			m,
			C(at + out * (wide * 0.47)) * CFrame.lookAt(Vector3.zero, out),
			V(5.4 - i * 0.6, 5.4 - i * 0.6, 1.4),
			tiny(look(rgb(214, 176, 116)))
		)
	end
	for _, x in { -1, 1 } do
		M.claw(
			m,
			{ V(x * 5, 21, 1.6), V(x * 11.6, 25.4, 0.6), V(x * 13.6, 34, 1), V(x * 9, 43.4, 1.6) },
			3.2,
			M.gold
		)
		-- columns and night-blue banners
		for _, p in { V(x * 17.4, 0, -10.4), V(x * 8, 0, -10.4) } do
			Kit.cylinder(m, C(p.X, 9, p.Z), 13, 3, solid(M.stone))
			Kit.block(m, C(p.X, 15.8, p.Z), V(4.4, 1.4, 4.4), M.gold)
		end
		M.banner(m, C(x * 12.7, 15.6, -10.4), 5.4, 10, c.colony)
		-- legs braced against the ground
		M.claw(m, { V(x * 16, 12, 14), V(x * 21.6, 14, 15), V(x * 22.4, 2.6, 18) }, 3, deep, M.gold)
		Kit.cylinder(m, C(x * 20.6, 4.6, -15.4), 3.4, 2.4, M.stoneDark)
		Kit.ball(m, C(x * 20.6, 7.4, -15.4), 3, M.glow(moon))
	end
	Kit.block(m, C(0, 17.4, -10.4), V(40, 2.4, 5), solid(M.stone))
	-- the eclipse itself: a dark disc in a ring of fire
	M.disc(m, C(0, 17.6, -13.1), 7.4, 0.6, M.glow(rgb(255, 190, 90)))
	M.disc(m, C(0, 17.6, -13.4), 6, 0.6, tiny(M.black))
	Soil.door(m, C(0, 2.8, -6.6), 9, 4, deep.color :: Color3, c.colony)
	Kit.block(m, C(0, 1.4, -19), V(14, 1.8, 6), solid(M.stone))
	Kit.block(m, C(0, 3.14, -11), V(8, 0.3, 11), tiny(M.cloth(c.colony)))
end

return B
