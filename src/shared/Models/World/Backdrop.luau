--!strict
-- Everything big that frames the yard: fence, house, hedge, trees and clouds, plus invisible outer walls.
local Kit = require(script.Parent.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local Backdrop = {}
local EDGE = Layout.YARD + 20

local PLANKS =
	{ rgb(224, 170, 112), rgb(208, 150, 96), rgb(236, 188, 134), rgb(196, 140, 92), rgb(216, 158, 108) }
-- somebody ran out of planks and used what was in the shed
local PAINTED = { rgb(124, 194, 196), rgb(250, 232, 196), rgb(240, 148, 116), rgb(158, 206, 140) }
local IVY = { rgb(86, 158, 70), rgb(112, 182, 80), rgb(70, 138, 66), rgb(140, 202, 92) }

-- Wall frame: origin at the foot of the fence, +Z into the yard.
-- `back` is how far behind the origin the wall it clings to begins.
local function ivy(
	m: Instance,
	foot: CFrame,
	rng: Random,
	width: number,
	height: number,
	blossom: Color3,
	back: number
)
	for i = 1, 14 do
		local t = (i - 1) / 13
		local spread = width / 2 * (1 - t * 0.7)
		local side = rng:NextNumber(17, 29) * (1 - t * 0.3)
		local front = 9.8 + i % 3 * 1.4
		local behind = back + i * 0.14
		local x, tall = rng:NextNumber(-spread, spread), side * rng:NextNumber(0.6, 1)
		Kit.block(
			m,
			foot * C(x, t * height + 5.2, (front - behind) / 2),
			V(side, tall, front + behind),
			{ color = Props.pick(rng, IVY), material = M.Grass, shadow = false }
		)
		if i % 5 == 0 then
			Kit.block(
				m,
				foot * C(x + rng:NextNumber(-0.3, 0.3) * side, t * height + 3.95, front - 0.35),
				V(7, 7, 2),
				{ color = blossom, shadow = false }
			)
		end
	end
end

local function birdhouse(m: Instance, at: CFrame, paint: Color3)
	local roof = rgb(214, 92, 78)
	Kit.block(m, at, V(34, 38, 26), { color = paint, material = M.WoodPlanks })
	Kit.block(m, at * C(0, -21, 2), V(42, 5, 34), { color = PLANKS[4], material = M.Wood })
	for i = 0, 2 do -- stepped roof
		Kit.block(
			m,
			at * C(0, 21 + i * 6, 2),
			V(46 - i * 14, 6, 36),
			{ color = Kit.shade(roof, i * 0.1), material = M.Wood }
		)
	end
	Kit.block(m, at * C(0, 3, 13), V(14, 14, 1.4), { color = rgb(66, 44, 38), shadow = false })
	Kit.block(m, at * C(0, -8, 17), V(3, 3, 9), { color = PLANKS[1], shadow = false })
	-- its tenant
	Kit.block(m, at * C(0, 2, 15), V(9, 9, 6), { color = rgb(92, 158, 226) })
	Kit.block(m, at * C(0, 0.6, 18.8), V(3.6, 2.4, 3), { color = rgb(255, 186, 70), shadow = false })
	for _, x in { -3, 3 } do
		Kit.block(m, at * C(x, 4, 18), V(2, 2.4, 1), { color = rgb(38, 32, 40), shadow = false })
	end
end

-- A garden gate two pickets wide, shut and latched.
local function gate(m: Instance, foot: CFrame, width: number)
	local wood, iron = rgb(110, 178, 182), rgb(84, 80, 92)
	for i = 0, 5 do
		local h = 172 + math.sin((i + 0.5) / 6 * math.pi) * 26
		Kit.block(
			m,
			foot * C((i - 2.5) * width / 6, h / 2 + 4, 0),
			V(width / 6 - 2, h, 8),
			{ color = Kit.shade(wood, i % 3 * 0.07), material = M.Wood }
		)
	end
	for _, x in { -1, 1 } do
		local post = foot * C(x * (width / 2 + 9), 0, 2)
		Kit.block(m, post * C(0, 107, 0), V(20, 218, 20), { color = PLANKS[4], material = M.Wood })
		Kit.block(m, post * C(0, 219, 0), V(27, 8, 27), { color = PLANKS[3], material = M.Wood })
		Kit.block(m, post * C(0, 227, 0), V(15, 9, 15), { color = PLANKS[1], material = M.Wood })
	end
	for _, y in { 44, 144 } do
		Kit.block(
			m,
			foot * C(0, y, 7),
			V(width - 6, 15, 7),
			{ color = Kit.shade(wood, -0.14), material = M.Wood }
		)
		Kit.block(m, foot * C(-width / 2 + 20, y, 11), V(46, 7, 2.4), { color = iron, shadow = false })
	end
	Props.bar(m, foot * V(-width / 2 + 16, 50, 7), foot * V(width / 2 - 16, 138, 7), 12, {
		color = Kit.shade(wood, -0.14),
		material = M.Wood,
	})
	Kit.block(m, foot * C(width / 2 - 14, 98, 6.5), V(20, 26, 8), { color = iron })
	Kit.block(
		m,
		foot * C(width / 2 - 14, 98, 13),
		V(7, 16, 6),
		{ color = rgb(255, 208, 84), material = M.Metal }
	)
end

function Backdrop.fence(m: Model, rng: Random)
	local pickets, height = 24, 188
	local pitch = EDGE * 2 / pickets
	local fine = Props.fine(m)
	-- three sides; the house closes the fourth (+Z)
	for side = 0, 2 do
		local wall = Angles(0, (side - 1) * math.pi / 2, 0) * C(0, 0, -EDGE)
		for i = 1, pickets do
			local gated = side ~= 1 and (i == 9 or i == 10)
			if gated then
				if i == 9 then
					gate(m, wall * C(-EDGE + 9 * pitch, 0, 0), pitch * 2 - 40)
				end
				continue
			end
			local h = height + rng:NextNumber(-15, 13)
			local w = pitch - rng:NextNumber(7, 13)
			local plank = if rng:NextNumber() < 0.16
				then Props.pick(rng, PAINTED)
				else Kit.shade(Props.pick(rng, PLANKS), rng:NextNumber(-0.06, 0.08))
			local look = { color = plank, material = M.Wood }
			local spot = wall
				* C(-EDGE + (i - 0.5) * pitch, 0, rng:NextNumber(-1.5, 1.5))
				* Angles(0, 0, rng:NextNumber(-0.022, 0.022))
			Kit.block(m, spot * C(0, h / 2 - 2, 0), V(w, h, 9), look)
			-- stepped tip; some have lost a corner or the whole point
			local wear = rng:NextNumber()
			Kit.block(m, spot * C(if wear < 0.14 then w * 0.14 else 0, h + 4, 0), V(w * 0.7, 12, 9), look)
			if wear > 0.22 then
				Kit.block(m, spot * C(0, h + 15, 0), V(w * 0.38, 11, 9), look)
			end
			-- joints between boards, knots, nails
			local dark = { color = Kit.shade(plank, -0.3), shadow = false }
			local joint = rng:NextNumber(-0.2, 0.2) * w
			Kit.block(fine, spot * C(joint, h * 0.5, 4.5), V(1.8, h * 0.98, 0.9), dark)
			if i % 2 == 0 then
				local pale = { color = Kit.shade(plank, 0.16), material = M.Wood, shadow = false }
				local x = if joint > 0 then joint / 2 - w / 4 else joint / 2 + w / 4
				Kit.block(fine, spot * C(x, h * rng:NextNumber(0.4, 0.62), 4.6), V(w * 0.13, 58, 1), pale)
			else
				local x = if joint > 0 then joint - w * 0.3 else joint + w * 0.3
				local knot = spot * C(x, rng:NextNumber(80, 125), 4.7)
				Kit.block(fine, knot, V(11, 15, 1), dark)
				Kit.block(
					fine,
					knot * C(0, 0, 0.5),
					V(5, 8, 1),
					{ color = Kit.shade(plank, -0.48), shadow = false }
				)
			end
			for _, y in { 40, 150 } do
				Kit.block(
					fine,
					wall * C(-EDGE + (i - 0.5) * pitch, y, 11.2),
					V(5, 5, 1.6),
					{ color = rgb(92, 88, 104), shadow = false }
				)
			end
			if i % 3 == 0 then -- moss creeping up from the wet grass
				Kit.block(
					fine,
					spot * C(rng:NextNumber(-10, 10), 7, 4),
					V(w * 0.7, rng:NextNumber(16, 30), 5),
					{ color = Props.pick(rng, IVY), material = M.Grass, shadow = false }
				)
			end
		end
		for _, y in { 40, 150 } do
			for i = 0, 7 do -- rails, each its own length of timber
				local width = EDGE / 4
				local x = -EDGE + (i + 0.5) * width
				if side ~= 1 and (i == 2 or i == 3) then -- either side of the gate
					width, x = pitch * 2, -EDGE + pitch * (if i == 2 then 7 else 11)
				end
				Kit.block(m, wall * C(x, y + i % 2 * 3, 7.6), V(width - 1, 17, 6), {
					color = Kit.shade(PLANKS[(i + side) % #PLANKS + 1], -0.1),
					material = M.Wood,
				})
			end
		end
		for i, x in { -722, -250, 330, 802 } do
			ivy(
				fine,
				wall * C(x + rng:NextNumber(-60, 60), 0, 0),
				rng,
				rng:NextNumber(90, 170),
				rng:NextNumber(112, 176),
				if i % 2 == 0 then rgb(255, 176, 208) else rgb(255, 246, 224),
				-3
			)
		end
		birdhouse(m, wall * C(({ 420, -470, 480 })[side + 1], 118, 18), PAINTED[side + 1])
	end
	for side = 0, 3 do
		Kit.block(
			m,
			Angles(0, side * math.pi / 2, 0) * C(0, 150, -EDGE + 8),
			V(EDGE * 2, 400, 6),
			{ transparency = 1, collide = true, shadow = false, name = "Wall" }
		)
	end
end

function Backdrop.house(m: Model)
	local z = EDGE + 30
	local fine = Props.fine(m)
	local rng = Kit.random("house")
	local cream, trim, roof = rgb(255, 232, 186), rgb(255, 252, 244), rgb(214, 104, 80)
	Kit.block(m, C(0, 23.6, z + 30), V(1720, 48.8, 80), { color = rgb(206, 128, 100), material = M.Brick })
	for i = 0, 7 do -- clapboard
		Kit.block(
			m,
			C(0, 78 + i * 60, z + 40) * Angles(0.05, 0, 0),
			V(1680, 61, 60),
			{ color = Kit.shade(cream, if i % 2 == 0 then 0 else 0.25), material = M.Wood, shadow = false }
		)
	end
	for _, x in { -840, 840 } do
		Kit.block(m, C(x, 270, z + 34), V(36, 540, 80), { color = trim })
	end
	for _, x in { -560, 0, 560 } do
		local w, h, y = 250, 210, 330
		Kit.block(m, C(x, y, z + 6), V(w + 40, h + 40, 20), { color = trim })
		Kit.block(m, C(x, y, z + 1), V(w, h, 20), {
			color = rgb(150, 208, 236),
			material = M.SmoothPlastic,
			reflectance = 0.15,
		})
		Kit.block(m, C(x, y, z - 2), V(12, h - 2, 20), { color = trim })
		Kit.block(m, C(x, y, z - 2), V(w - 2, 12, 20), { color = trim })
		for _, s in { -1, 1 } do
			Kit.block(m, C(x + s * (w / 2 + 52), y, z + 2), V(62, h + 30, 18), { color = rgb(92, 156, 150) })
		end
		-- window box
		Kit.block(m, C(x, y - h / 2 - 36, z - 26), V(w + 10, 34, 54), { color = roof, material = M.Wood })
		for j = -3, 3 do
			local tint = ({ rgb(255, 112, 130), rgb(255, 206, 76), rgb(178, 124, 240) })[(j + 3) % 3 + 1]
			local head = C(x + j * 36, y - h / 2 - 6 + j % 2 * 7, z - 32)
			Kit.block(m, head, V(30, 28, 30), { color = tint })
			Kit.block(m, head * C(0, 0, -14), V(14, 14, 8), { color = rgb(255, 240, 190), shadow = false })
			Kit.block(m, head * C(14, -16, 2), V(26, 14, 30), { color = Props.GRASS[j % 2 + 1] })
		end
		for _, s in { -1, 1 } do -- louvres
			for k = -1, 1 do
				Kit.block(
					fine,
					C(x + s * (w / 2 + 52), y + k * 72, z - 8),
					V(46, 52, 3),
					{ color = rgb(124, 184, 174), shadow = false }
				)
			end
		end
	end
	-- roof overhang and chimney
	Kit.block(m, C(0, 556, z + 4), V(1800, 20, 130), { color = trim })
	Kit.wedge(m, C(0, 700, z + 190), V(1820, 280, 420), { color = roof, material = M.Slate, shadow = false })
	Kit.block(m, C(430, 800, z + 190), V(110, 260, 110), { color = rgb(196, 116, 92), material = M.Brick })
	Kit.block(m, C(430, 936, z + 190), V(134, 24, 134), { color = trim })
	-- doorstep
	for i = 0, 1 do
		Kit.block(
			m,
			C(-290, 13.6 + i * 26, z - 34 + i * 24),
			V(250 - i * 40, 28.8, 90),
			{ color = rgb(206, 198, 186), material = M.Slate, collide = true }
		)
	end
	Kit.block(m, C(-290, 230, z + 4), V(190, 380, 23), { color = trim })
	Kit.block(m, C(-290, 226, z), V(160, 356, 22), { color = rgb(86, 158, 196) })
	Kit.block(m, C(-290, 320, z - 3), V(100, 110, 22), { color = rgb(190, 228, 244), reflectance = 0.1 })
	Kit.block(m, C(-232, 214, z - 14), V(14, 14, 10), { color = rgb(255, 208, 84), material = M.Metal })
	Kit.block(m, C(-290, 120, z - 12), V(110, 84, 4), { color = rgb(110, 178, 210) }) -- door panel, ant flap below
	Kit.block(m, C(-290, 66, z - 14), V(40, 26, 4), { color = rgb(60, 52, 60), shadow = false })
	Kit.block(m, C(-290, 56, z - 30), V(130, 4, 50), { color = rgb(226, 120, 92), material = M.Fabric })
	for _, x in { -410, -170 } do -- porch lanterns
		Kit.block(m, C(x, 300, z - 6), V(14, 34, 14), { color = rgb(84, 80, 92) })
		Kit.block(m, C(x, 298, z - 20), V(22, 26, 18), { color = rgb(255, 216, 128), material = M.Neon })
		Kit.block(m, C(x, 316, z - 20), V(30, 8, 26), { color = rgb(84, 80, 92) })
	end
	for i = 0, 23 do -- odd bricks standing proud of the foundation
		local x = -830 + i * 72 + rng:NextNumber(-8, 8)
		Kit.block(fine, C(x, 9 + i * 2 % 3 * 14, z - 10.6), V(30, 11, 2), {
			color = Kit.shade(rgb(214, 132, 100), rng:NextNumber(-0.2, 0.25)),
			material = M.Brick,
			shadow = false,
		})
	end
	for i, x in { -760, -690, -500, -90, -20, 110, 420, 500, 700, 780 } do -- shrubs along the wall
		local s = rng:NextNumber(46, 74)
		local at = C(x, 0, z - 40) * Angles(0, rng:NextNumber(-0.3, 0.3), 0)
		Kit.block(
			m,
			at * C(0, s * 0.3, 0),
			V(s, s * 0.64, 44),
			{ color = IVY[i % 4 + 1], material = M.Grass }
		)
		Kit.block(
			m,
			at * C(s * 0.1, s * 0.74, 0),
			V(s * 0.62, s * 0.34, 30),
			{ color = Kit.shade(IVY[i % 4 + 1], 0.12), material = M.Grass }
		)
		for j = -1, 1 do
			Kit.block(fine, at * C(j * s * 0.3, s * (0.4 + j % 2 * 0.24), -22), V(8, 8, 3), {
				color = if i % 2 == 0 then rgb(255, 150, 176) else rgb(255, 236, 150),
				shadow = false,
			})
		end
	end
	ivy(fine, C(768, 0, z + 6) * Angles(0, math.pi, 0), rng, 110, 420, rgb(255, 246, 224), 8)
	ivy(fine, C(-768, 0, z + 6) * Angles(0, math.pi, 0), rng, 100, 330, rgb(255, 176, 208), 8)
end

-- Crowns are piles of big leaf blocks, lighter towards the sun, on trunks that show through the gaps in the fence.
local function tree(m: Model, spot: CFrame, rng: Random, size: number, green: Color3)
	Kit.block(m, spot * C(0, 110, 0), V(size * 0.16, 220, size * 0.16), {
		color = rgb(140, 100, 72),
		material = M.Wood,
		shadow = false,
	})
	local function clump(x: number, y: number, z: number, w: number, h: number, light: number)
		Kit.block(
			m,
			spot * C(x * size, 170 + y * size, z * size) * Angles(0, rng:NextNumber(-0.12, 0.12), 0),
			V(w, h, w * 0.9) * size,
			{ color = Kit.shade(green, light), material = M.Grass, shadow = false }
		)
	end
	clump(0, 0.18, 0, 0.86, 0.3, -0.08)
	clump(0.04, 0.42, 0, 0.7, 0.26, 0.04)
	clump(-0.02, 0.62, 0, 0.44, 0.2, 0.16)
	clump(-0.4, 0.24, 0.1, 0.36, 0.25, 0.02)
	clump(0.43, 0.14, 0.19, 0.4, 0.24, -0.04)
	clump(0.3, 0.52, 0.12, 0.26, 0.18, 0.12)
	clump(-0.24, 0.5, 0.2, 0.28, 0.16, 0.1)
	clump(0.06, 0.3, 0.4, 0.4, 0.22, 0.08)
end

function Backdrop.sky(m: Model, rng: Random)
	local greens =
		{ rgb(108, 172, 78), rgb(92, 156, 74), rgb(134, 190, 84), rgb(120, 180, 92), rgb(170, 196, 82) }
	for side = 0, 2 do
		local wall = Angles(0, (side - 1) * math.pi / 2, 0)
		for i = 1, 6 do
			local x = -EDGE + (i - 0.5) * EDGE / 3 + rng:NextNumber(-60, 60)
			local spot = wall * C(x, 0, -EDGE - rng:NextNumber(240, 340))
			tree(m, spot, rng, rng:NextNumber(270, 400), Props.pick(rng, greens))
		end
		-- the neighbours' hedge, clipped by someone in a hurry
		for i = 1, 12 do
			local h = 206 + rng:NextNumber(-10, 26)
			local at = wall * C(-EDGE + (i - 0.5) * EDGE / 6, 0, -EDGE - 70)
			local green = Kit.shade(greens[2], rng:NextNumber(-0.14, 0.04))
			Kit.block(m, at * C(0, h / 2, 0), V(EDGE / 6, h, 60), {
				color = green,
				material = M.Grass,
				shadow = false,
			})
			Kit.block(
				m,
				at * C(rng:NextNumber(-30, 30), h + 7, 4),
				V(rng:NextNumber(50, 110), 16, 48),
				{ color = Kit.shade(green, 0.14), material = M.Grass, shadow = false }
			)
		end
	end
	for i = 1, 11 do
		local a = i / 11 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local far = rng:NextNumber(1100, 1500)
		local spot = C(math.cos(a) * far, rng:NextNumber(640, 900), math.sin(a) * far)
			* Angles(0, -a + math.pi / 2, 0)
		local size = rng:NextNumber(150, 240)
		for j, puff in
			{
				{ 0, 0, 2.5, 0.34 },
				{ -0.36, 0.28, 1.1, 0.34 },
				{ 0.42, 0.24, 0.9, 0.26 },
				{ 0.05, 0.42, 0.8, 0.34 },
			}
		do
			Kit.block(
				m,
				spot * C(puff[1] * size, puff[2] * size, j % 2 * size * 0.06),
				V(puff[3], puff[4], 0.8 - j * 0.09) * size,
				{ color = rgb(240, 247, 252), material = M.Neon, shadow = false, name = "Cloud" }
			)
		end
	end
end

return Backdrop
