--!strict
-- Housing up to Legendary. Mythic and above are in ChambersGrand.
local Kit = require(script.Parent.Parent.Kit)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)
local Props = require(script.Parent.Parent.BuildingParts.Props)

type Context = { w: number, d: number, colony: Color3, rng: Random }

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local M = Enum.Material
local rgb, shade = Kit.rgb, Kit.shade
local solid, small, neon, twig = Props.solid, Props.small, Props.neon, Props.twig
local PI = math.pi
local EGG = rgb(250, 244, 226)
local LARVA = rgb(255, 222, 158)
local SILK = rgb(244, 226, 188)
local SILKS = { SILK, rgb(250, 208, 176), rgb(214, 226, 196) }

local B = {}

function B.egg_chamber(m: Model, c: Context)
	Soil.pad(m, 11.6, 11.6, Soil.dark)
	Soil.mound(m, C(-1.4, 0, 1.8), V(8, 4.4, 7.4), Soil.light)
	Soil.door(m, C(-1.4, 0, -3.4), 3, 3.6, Soil.mid, c.colony)
	-- the clutch, tucked into a nest of moss and straw
	Kit.cylinder(m, C(3, 0.5, -1.8), 1, 5.2, small(rgb(222, 180, 96), M.Grass))
	Kit.cylinder(m, C(3, 0.8, -1.8), 0.7, 4.4, small(rgb(120, 170, 74), M.Grass))
	for _, p in { V(1.9, 1.9, -2), V(4.1, 1.9, -1.2), V(2.9, 1.8, -0.4) } do
		Kit.egg(m, C(p) * A(0, 0, (3 - p.X) * 0.15), V(1.8, 2.5, 1.8), { color = EGG })
	end
	-- one is hatching: a larva under a cap of shell
	local pip = C(3.5, 2, -2.9) * A(0, 0.45, 0)
	Kit.egg(m, pip * C(0, -0.35, 0.1), V(2.1, 1.9, 2), { color = EGG })
	Props.face(m, pip * C(0, 0.75, 0), 1.9, rgb(255, 216, 146))
	Kit.egg(m, pip * C(0.1, 1.55, 0.2) * A(0.15, 0, -0.25), V(1.5, 0.9, 1.5), small(EGG))
	-- two more warming on the roof under a leaf
	Kit.egg(m, C(-2.6, 4.8, 1.2) * A(0, 0, 0.3), V(1.7, 2.3, 1.7), { color = EGG })
	Kit.egg(m, C(-0.7, 4.8, 1.4) * A(0, 0, -0.3), V(1.7, 2.3, 1.7), { color = EGG })
	twig(m, V(-4.4, 1.6, 3.6), V(-3.7, 7.2, 3.6), 0.45, Props.green)
	Props.leaf(m, C(-1.8, 7.3, 1.8) * A(-0.1, 0.9, 0.2), 6.4, 4)
	Kit.egg(m, C(-4.6, 0.6, -3.4), V(1.7, 1.3, 1.5), small(Props.stone, M.Slate))
end

function B.larva_nook(m: Model, c: Context)
	Soil.pad(m, 11.6, 11.6, Soil.mid)
	-- matchbox drawer full of larvae, its sleeve for a roof
	local box = C(0, 1.1, 0.2)
	Kit.block(m, box * C(0, -0.4, 0), V(9.6, 0.8, 7), solid(rgb(224, 206, 170), M.Cardboard))
	for side = -1, 1, 2 do
		Kit.block(m, box * C(side * 4.6, 0.5, 0), V(0.5, 2.2, 7), small(rgb(236, 220, 188), M.Cardboard))
	end
	Kit.block(m, box * C(0, 0.3, -3.4), V(9.6, 1.8, 0.4), small(c.colony, M.Cardboard))
	for i = -1, 1 do
		local cf = box * C(i * 2.8, 1, -1.2)
		Kit.egg(m, cf, V(2, 1.7, 3), { color = LARVA })
		Kit.egg(m, cf * C(0, 0.2, 1.7), V(2.2, 2, 2.4), { color = shade(LARVA, -0.08) })
		Kit.ball(m, cf * C(0, 0.35, -1.5), 1.5, small(shade(LARVA, 0.35)))
		for side = -1, 1, 2 do
			Kit.ball(m, cf * C(side * 0.4, 0.6, -2.1), 0.42, small(rgb(60, 44, 40)))
		end
	end
	Kit.block(m, C(0, 3, 4), V(10.4, 5.4, 2.6), solid(rgb(206, 72, 56), M.Cardboard))
	Kit.block(m, C(0, 5.6, 1.6) * A(0.16, 0, 0), V(10.4, 0.5, 6.4), solid(rgb(222, 86, 66), M.Cardboard))
	Kit.block(m, C(0, 5.9, 1.4) * A(0.16, 0, 0), V(4.4, 0.4, 3.4), small(rgb(250, 226, 170), M.Cardboard))
	-- a spare match props the roof
	Kit.block(m, C(4.7, 2.7, -1) * A(0.1, 0, 0), V(0.5, 5, 0.5), small(rgb(232, 206, 150), M.Wood))
	Kit.egg(m, C(4.7, 5.5, -1.4), V(1, 1.4, 1), small(rgb(150, 40, 40)))
end

function B.nursery(m: Model, c: Context)
	Soil.pad(m, 17.4, 11.6, Soil.mid)
	-- long loaf of warm soil quilted with a leaf
	Kit.egg(m, C(-3.4, 2.4, 1), V(9.6, 6.6, 8.4), solid(shade(Soil.light, 0.14), M.Ground))
	Kit.egg(m, C(3.6, 2.2, 1), V(9.4, 6, 8.2), solid(Soil.light, M.Ground))
	Kit.egg(m, C(0, 5, 1.2) * A(0, PI / 2, 0), V(7.4, 2.4, 11.4), { color = Props.green })
	Kit.block(m, C(0, 6, 1.2), V(7.4, 0.4, 0.3), small(shade(Props.green, 0.35)))
	for i = -1, 1 do
		Kit.block(m, C(i * 2.4, 5.8, 1.2) * A(0, 0.3, 0), V(0.25, 0.4, 3.4), small(shade(Props.green, 0.35)))
	end
	Soil.door(m, C(0, 0, -4.6), 3.2, 4, Soil.mid, c.colony)
	for _, x in { -4.6, 4.8 } do
		Soil.window(m, C(x, 2.9, -3.2) * A(0.05, 0, 0), 2.1, rgb(250, 240, 214))
	end
	-- cradle mobile: bright beads on a twig
	twig(m, V(7, 0, -2.4), V(7, 8, -2.4), 0.4)
	twig(m, V(7.4, 7.8, -2.4), V(2.4, 8.4, -3), 0.35)
	for i, color in { rgb(255, 204, 70), c.colony, rgb(236, 110, 130) } do
		Kit.cylinder(m, C(1.4 + i * 1.5, 7.3 + i % 2 * 0.3, -2.9), 1.8, 0.1, small(Props.cream))
		Kit.ball(m, C(1.4 + i * 1.5, 6.3 + i % 2 * 0.3, -2.9), 1.2, small(color, nil, "Bob"))
	end
	Props.face(m, C(-4.6, 2.9, -3.5), 1.6, rgb(255, 216, 146)) -- too excited to nap
end

function B.pupa_hall(m: Model, c: Context)
	Soil.pad(m, 23.2, 17.4, Soil.dark)
	Kit.block(m, C(0, 0.6, 1), V(20, 1.2, 13), solid(shade(Props.bark, 0.12), M.WoodPlanks))
	-- twig A-frames and a bark roof with an open front
	for i = 0, 2 do
		local x = -9 + i * 9
		if i ~= 1 then -- the middle stays open for the door
			twig(m, V(x, 1, -5), V(x, 11.4, 2.4), 0.8)
		end
		twig(m, V(x, 1, 7), V(x, 11.4, 0.6), 0.8)
	end
	twig(m, V(-10.4, 10.8, 1.4), V(10.4, 10.8, 1.4), 0.9)
	Kit.block(m, C(0, 6.2, 4.4) * A(-0.57, 0, 0), V(19.4, 11.4, 0.7), solid(rgb(150, 110, 72), M.Wood))
	-- silk cocoons in rows
	for row = 0, 2 do
		local n = 5 - row
		for i = 0, n - 1 do
			local x = (i - (n - 1) / 2) * 3.7
			if row == 2 and i == 1 then
				-- one sleeper has woken up
				Kit.egg(m, C(x, 7.7, 1.8), V(3.3, 3, 5), { color = SILK })
				Props.face(m, C(x, 8.5, -0.4) * A(-0.15, 0.12, 0), 2.5, Props.ant)
			elseif not (row == 0 and i == 2) then
				Kit.egg(
					m,
					C(x, 2.8 + row * 2.5, 0.4 + row * 0.5) * A(0.12, 0, 0),
					V(3.3, 3.1, 6.6),
					{ color = SILKS[(i + row) % 3 + 1] }
				)
			end
		end
	end
	Soil.door(m, C(0, 0, -6), 3.2, 5, Soil.dark, c.colony)
end

function B.mound_house(m: Model, c: Context)
	Soil.pad(m, 23.2, 17.4, Soil.dark)
	-- proper anthill: stacked heaps, a crater on top, doors at every level
	Soil.mound(m, C(0, 0, 1), V(21.6, 5, 15.6), Soil.mid)
	Soil.mound(m, C(1.4, 3, 1.4), V(15, 5, 12), Soil.light)
	Soil.mound(m, C(0.4, 6.6, 1.6), V(9.4, 4.4, 8.6), shade(Soil.light, 0.2))
	Kit.cylinder(m, C(0.4, 11, 1.6), 0.8, 4.4, small(shade(Soil.light, 0.05), M.Ground))
	Kit.cylinder(m, C(0.4, 11.1, 1.6), 0.8, 3, small(Soil.hole))
	Soil.door(m, C(0, 0, -7.6), 3.4, 4, Soil.mid, c.colony)
	Soil.door(m, C(-6.6, 2.6, -4.8) * A(0, 0.35, 0), 2.4, 3, Soil.mid, shade(Soil.light, 0.3))
	Soil.door(m, C(4.8, 4.4, -4.6) * A(0, -0.3, 0), 2.4, 3, shade(Soil.mid, 0.08), shade(Soil.light, 0.3))
	Soil.window(m, C(-0.4, 9.2, -2.2) * A(0.25, 0, 0), 1.6, shade(Soil.light, 0.3))
	Soil.pennant(m, C(0.4, 11, 2.6), 4.6, c.colony, 1.1)
	for side = -1, 1, 2 do
		Soil.lantern(m, C(side * 3.1, 0.9, -7.6), 1.4, Soil.lamp)
	end
	Kit.egg(m, C(-6, 5.4, 3) * A(0, 0.4, 0.42), V(6, 1.2, 5.4), small(Props.green, M.Grass))
	for i, p in { V(-9.4, 0.7, -4), V(8.6, 0.8, -5), V(9.8, 0.6, -2.6) } do
		Kit.egg(m, C(p) * A(0, i, 0), V(2.2, 1.5, 1.8), small(shade(Props.stone, i * 0.12), M.Slate))
	end
end

function B.clay_flats(m: Model, c: Context)
	local clay = rgb(206, 134, 92)
	Soil.pad(m, 23.2, 17.4, Soil.mid)
	-- pueblo of clay boxes
	local rooms: { { at: Vector3, size: Vector3 } } = {
		{ at = V(-5.4, 0, 2), size = V(11.4, 5, 10.6) },
		{ at = V(5.8, 0, 2.6), size = V(10.6, 6, 9.6) },
		{ at = V(-3.6, 5, 3), size = V(10, 4.6, 8) },
		{ at = V(6.4, 6, 3.4), size = V(7.4, 4, 7) },
		{ at = V(-1.4, 9.6, 3.6), size = V(7, 4, 6) },
	}
	for i, r in rooms do
		local at, size = r.at, r.size
		local color = shade(clay, (i % 3 - 1) * 0.16)
		Kit.block(m, C(at + V(0, size.Y / 2, 0)), size, solid(color, M.Sandstone))
		Kit.block(
			m,
			C(at + V(0, size.Y, 0)),
			V(size.X + 0.8, 0.6, size.Z + 0.8),
			small(shade(color, 0.25), M.Sandstone)
		)
		for j = -1, 1, 2 do -- roof beams poke through the front
			Kit.cylinder(
				m,
				C(at + V(j * size.X * 0.3, size.Y - 0.9, -size.Z / 2 - 0.4)) * A(PI / 2, 0, 0),
				1,
				0.5,
				small(Props.bark, M.Wood)
			)
		end
	end
	Soil.door(m, C(-5.4, 0, -5.2), 3.4, 2.4, shade(clay, -0.15), c.colony)
	for _, p in { V(7.6, 3, -2.2), V(-1.2, 7, -1), V(6.4, 7.8, -0.1), V(-1.4, 11.6, 0.6) } do
		Soil.window(m, C(p), 1.5, shade(clay, -0.4))
	end
	-- shade for the terraces, and a pot by the door
	for i, p in { V(7.6, 5, -3.1), V(-3.6, 8.9, -2) } do
		Kit.block(
			m,
			C(p) * A(-0.45, 0, 0),
			V(4.4 - i * 0.4, 0.3, 2.6),
			small(if i == 1 then c.colony else Props.cream, M.Fabric)
		)
	end
	Kit.egg(m, C(-9.4, 1.3, -5), V(2.6, 2.8, 2.6), { color = shade(clay, 0.15) })
	Kit.egg(m, C(-9.4, 3.4, -5), V(2.8, 2.6, 2.8), small(Props.green, M.Grass))
	-- ladders
	local ladders: { { foot: Vector3, top: Vector3 } } = {
		{ foot = V(2.6, 0, -5.4), top = V(2.6, 6.6, -2.4) },
		{ foot = V(-6.4, 5.4, -3), top = V(-6.4, 10, -1.4) },
	}
	for n, l in ladders do
		for side = -1, 1, 2 do
			twig(m, l.foot + V(side * 0.8, 0, 0), l.top + V(side * 0.8, 0, 0), 0.35)
		end
		for i = 1, 3 - n do
			local p = l.foot:Lerp(l.top, i / (4 - n))
			twig(m, p - V(0.9, 0, 0), p + V(0.9, 0, 0), 0.3)
		end
	end
	Soil.pennant(m, C(-3.8, 13.6, 5), 4.6, c.colony, 1.2)
end

function B.root_tower(m: Model, c: Context)
	local bark = rgb(162, 116, 76)
	Soil.pad(m, 23.2, 23.2, Soil.dark)
	-- a taproot that corkscrews out of the ground
	local spine = { V(0, 0, 1), V(0.8, 6, 1.6), V(-0.9, 11.6, 1), V(0.9, 16.4, 0.6), V(-0.2, 20.4, 0.6) }
	local thick = { 11, 9, 7.4, 5.4 }
	for i = 1, #spine - 1 do
		Kit.limb(m, spine[i], spine[i + 1], thick[i], solid(shade(bark, i % 2 * 0.08), M.Wood))
		if i < #spine - 1 then
			Kit.ball(m, C(spine[i + 1]), thick[i], solid(shade(bark, i % 2 * 0.08), M.Wood))
		end
	end
	Kit.limb(m, V(0.9, 16.4, 0.4), V(7, 19.6, 0), 2.2, { color = bark, material = M.Wood })
	Kit.ball(m, C(spine[5]), 5.4, { color = bark, material = M.Wood })
	for i = 0, 4 do -- side roots
		local a = -PI / 2 + PI / 5 + i / 5 * 2 * PI
		local function out(r: number, y: number): Vector3
			return V(math.cos(a) * r, y, 1 + math.sin(a) * r * 0.9)
		end
		Kit.limb(m, out(3.6, 6), out(8.2, 1.8), 2.6, { color = shade(bark, -0.1), material = M.Wood })
		Kit.limb(m, out(7.9, 2.2), out(10.6, 0.5), 1.6, { color = shade(bark, -0.1), material = M.Wood })
	end
	Soil.door(m, C(0, 0, -7.4), 3.6, 5, bark, c.colony)
	for _, p in { V(2.4, 5.2, -3.7), V(-2.4, 9.6, -2.9), V(-0.9, 11.3, -3.55), V(0.9, 16, -3.1) } do
		Soil.window(m, C(p) * A(0, -p.X * 0.08, 0), 1.8, shade(bark, 0.35))
	end
	-- balcony, hanging lamp and a tuft of new leaves
	Kit.cylinder(m, C(-3.2, 8, -1.8), 0.6, 5, { color = Props.twigColor, material = M.Wood })
	Kit.cylinder(m, C(-3.2, 7.6, -1.8), 0.5, 5.3, small(c.colony))
	Kit.cylinder(m, C(6.4, 17.2, 0), 3.4, 0.18, small(Props.cream))
	Soil.lantern(m, C(6.4, 15, 0), 2, c.colony, 14)
	for i = 0, 4 do
		local yaw = i / 5 * 2 * PI + 0.4
		Props.leaf(
			m,
			C(-0.2, 21.6, 0.6) * A(0, yaw, 0) * A(0.55 + i % 2 * 0.45, 0, 0) * C(0, 0, -3.6),
			6.4,
			3,
			shade(Props.green, i % 3 * 0.1)
		)
	end
end

function B.spiral_mound(m: Model, c: Context)
	local sand = rgb(214, 170, 112)
	Soil.pad(m, 23.2, 23.2, Soil.mid)
	local floors = 6
	local function radius(y: number): number
		return 9 - 5.8 * (y / 22) ^ 1.1
	end
	for i = 0, floors - 1 do
		local y = i * 3.6
		Kit.cylinder(
			m,
			C(0, y + 1.8, 0.6),
			3.6,
			radius(y) * 2,
			solid(shade(sand, i % 2 * 0.1 - 0.05), M.Sandstone)
		)
	end
	Kit.egg(m, C(0, 22, 0.6), V(6.6, 6, 6.6), { color = shade(sand, 0.12), material = M.Sandstone })
	-- the ramp, wound twice round
	local steps = 27
	for i = 0, steps - 1 do
		local t = i / (steps - 1)
		local a = -PI / 2 + 0.55 + t * 4.3 * PI
		local y = 0.8 + t * 19.6
		local r = radius(y) + 0.9
		Kit.block(
			m,
			C(math.cos(a) * r, y, 0.6 + math.sin(a) * r) * A(0, -a, 0) * A(-0.13, 0, 0),
			V(3, 1, r * 0.52 + 0.6),
			{ color = rgb(150, 104, 66), material = M.Wood, collide = i % 2 == 0, shadow = false }
		)
	end
	Soil.door(m, C(0, 0, -10), 3.8, 3, shade(sand, -0.15), c.colony)
	for _, w in { V(-0.35, 7.6, 0), V(0.55, 9.6, 0), V(-0.1, 13.2, 0), V(0.35, 17, 0), V(-0.8, 14, 0) } do
		local r = radius(math.floor(w.Y / 3.6) * 3.6)
		Soil.window(
			m,
			C(math.sin(w.X) * r, w.Y, 0.6 - math.cos(w.X) * r) * A(0, -w.X, 0),
			1.7,
			shade(sand, 0.4)
		)
	end
	Kit.ring(C(0, 22.4, 0.6), 4, 3.1, function(_, cf)
		Kit.cylinder(m, cf * A(PI / 2, 0, 0), 0.5, 1.7, neon(Soil.lamp, "Glow"))
	end)
	local top = Kit.ball(m, C(0, 25.4, 0.6), 1.8, neon(c.colony, "Glow"))
	Kit.light(top, c.colony, 18, 1)
	Soil.pennant(m, C(0, 24.8, 0.6), 5, c.colony, 1.4)
	for side = -1, 1, 2 do
		Kit.cylinder(m, C(side * 4, 1.9, -9.8), 3.8, 0.8, small(Props.bark, M.Wood))
		Soil.lantern(m, C(side * 4, 4.4, -9.8), 1.5, c.colony)
	end
end

return B
