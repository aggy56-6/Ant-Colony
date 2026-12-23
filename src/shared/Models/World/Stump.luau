--!strict
-- A stump cut flush with the ground: its growth rings are the courtyard, torn bark is the curtain wall.
-- Gates (no walls) at 0, 67.6, 180 and 292.4 degrees, where the lanes come in.
local Kit = require(script.Parent.Parent.Kit)
local Layers = require(script.Parent.Layers)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material
local floor = Layers.floor

type Variant = { bark: Color3, wood: Color3, tall: number, extra: (Model, Random) -> () }

local R = 39
local function rim(degrees: number, radius: number): CFrame -- -Z looks outward
	return C(Layout.polar(degrees, radius)) * Angles(0, -math.rad(degrees), 0)
end

local variants: { Variant } = {
	{ -- Old Oak: leafy shoots, an acorn cache
		bark = rgb(150, 104, 68),
		wood = rgb(226, 180, 120),
		tall = 1,
		extra = function(m, rng)
			for _, d in { 128, 232 } do
				local top = rim(d, R) * C(0, 28, 0)
				Kit.limb(
					m,
					top.Position,
					top * V(3, 14, -4),
					2,
					{ color = rgb(150, 104, 68), material = M.Wood }
				)
				Props.leaf(m, top * C(5, 14, -4.6) * Angles(0.3, 1, 0.4), 15, rgb(110, 176, 62))
				Props.leaf(m, top * C(0.4, 16.4, -6.2) * Angles(0.5, -0.6, 0), 17, rgb(134, 198, 74))
			end
			Props.acorn(m, rim(33, 56), 13)
			Props.acorn(m, rim(42, 58) * Angles(0, 0, 1.3) * C(0, -4, 0), 10)
		end,
	},
	{ -- Birch: pale, banded with dark dashes
		bark = rgb(240, 234, 222),
		wood = rgb(244, 208, 156),
		tall = 0.9,
		extra = function(m, rng)
			for i, d in { 20, 45, 100, 124, 150, 212, 236, 262, 318, 340 } do
				Kit.block(
					m,
					rim(d, R) * Angles(-0.1, 0, 0) * C(rng:NextNumber(-2, 2), 5 + i * 3 % 10, -3.7),
					V(6, 1.3, 1),
					{ color = rgb(66, 58, 56), shadow = false }
				)
			end
			Props.mushroom(m, rim(327, 58), 14, rgb(240, 196, 96))
		end,
	},
	{ -- Mossy
		bark = rgb(134, 110, 74),
		wood = rgb(206, 178, 118),
		tall = 0.85,
		extra = function(m, rng)
			for i, d in { 22, 46, 88, 112, 134, 160, 205, 228, 250, 272, 314, 338 } do
				Kit.block(
					m,
					rim(d, R + 1) * C(0, (if d > 80 and d < 280 then 15 else 7) + i * 5 % 6, -2),
					V(13, rng:NextNumber(4, 8), 9),
					{ color = if i % 2 == 0 then rgb(122, 176, 62) else rgb(98, 154, 58), material = M.Grass }
				)
			end
			Props.mushroom(m, rim(33, 58), 11, rgb(226, 76, 58), true)
		end,
	},
	{ -- Split: lightning left two tall splinters
		bark = rgb(168, 114, 78),
		wood = rgb(242, 196, 134),
		tall = 0.75,
		extra = function(m)
			for _, d in { 118, 242 } do
				for i = -1, 1 do
					Kit.wedge(
						m,
						rim(d + i * 11, R - 1) * C(0, 17 - math.abs(i) * 5, 0) * Angles(-0.12, 0, 0),
						V(8, 40 - math.abs(i) * 10, 6),
						{
							color = if i == 0 then rgb(250, 212, 152) else rgb(168, 114, 78),
							material = M.Wood,
						}
					)
				end
			end
		end,
	},
	{ -- Hollow: round doorways glow from inside
		bark = rgb(142, 94, 64),
		wood = rgb(214, 158, 100),
		tall = 1.1,
		extra = function(m)
			for i, d in { 33, 107, 141, 219, 253, 327 } do
				local hole = rim(d, R) * Angles(-0.1, 0, 0) * C(0, 7, -3.8)
				Kit.egg(m, hole, V(10, 13, 2), { color = rgb(48, 32, 26), shadow = false })
				local glow = Kit.egg(
					m,
					hole * C(0, -0.6, -0.7),
					V(6, 9, 1.4),
					{ color = rgb(255, 196, 92), material = M.Neon, shadow = false }
				)
				if i % 2 == 1 then
					Kit.light(glow, rgb(255, 190, 100), 24, 1)
				end
			end
		end,
	},
	{ -- Charred: embers under black bark
		bark = rgb(84, 74, 74),
		wood = rgb(142, 112, 92),
		tall = 0.95,
		extra = function(m)
			for i, d in { 26, 92, 116, 154, 208, 246, 268, 332 } do
				local ember = Kit.block(
					m,
					rim(d, R)
						* Angles(-0.1, 0, 0)
						* C(0, 5 + i * 3 % 5, -3.4)
						* Angles(0, 0, (i % 3 - 1) * 0.6),
					V(1, 7, 1.6),
					{ color = rgb(255, 118, 40), material = M.Neon, shadow = false }
				)
				if i % 3 == 0 then
					Kit.light(ember, rgb(255, 120, 50), 26, 1)
				end
			end
			for i = 0, 2 do
				Kit.ball(
					m,
					rim(118 + i * 4, R) * C(i * 2, 34 + i * 8, 0),
					7 + i * 3,
					{ color = rgb(120, 116, 118), transparency = 0.6 + i * 0.1, shadow = false }
				)
			end
		end,
	},
}

return function(m: Model, index: number, rng: Random)
	local v = variants[index]
	-- the courtyard: darker growth rings inlaid in one pale disc
	local grain = { color = Kit.shade(v.wood, -0.14), material = M.Wood, collide = true, shadow = false }
	Props.disc(m, C(), floor(1), 82, v.wood, M.Wood)
	for i = 0, 1 do
		Props.hoop(m, C(), floor(2), 34.3 - i * 13.4, 6.7, 14 - i * 4, grain)
	end
	Props.disc(m, C(), floor(2), 15, grain.color, M.Wood)
	for i, d in { 40, 165, 290 } do -- drying cracks
		Kit.block(
			m,
			rim(d, 25) * C(0, floor(3) - 0.5, 0) * Angles(0, 0.1, 0),
			V(1.1 - i * 0.15, 1, 20),
			{ color = Kit.shade(v.wood, -0.45), shadow = false }
		)
	end
	-- two short walls facing the plot, two long ones facing the Picnic
	for _, arc in { { 13, 53, 4 }, { 82, 166, 7 }, { 194, 278, 7 }, { 307, 347, 4 } } do
		local from, to, slabs = arc[1], arc[2], arc[3]
		local width = math.rad(to - from) * R / slabs * 1.12
		for s = 1, slabs do
			local t = (s - 0.5) / slabs
			local swell = math.sin(t * math.pi)
			local h = (11 + swell * (if slabs > 4 then 20 else 7)) * v.tall * rng:NextNumber(0.85, 1.15)
			local base = rim(from + (to - from) * t, R) * Angles(-0.1, 0, 0)
			local bark = Kit.shade(v.bark, rng:NextNumber(-0.1, 0.1))
			Kit.block(
				m,
				base * C(0, h / 2, -1.6),
				V(width, h, 4),
				{ color = bark, material = M.Wood, collide = true }
			)
			Kit.block(
				m,
				base * C(0, h * 0.42, 1),
				V(width * 0.95, h * 0.84, 2),
				{ color = v.wood, material = M.Wood }
			)
			if s % 2 == 0 then
				Kit.wedge(
					m,
					base
						* C(0, h + 1.8, -1.6)
						* Angles(0, if s % 4 == 0 then math.pi / 2 else -math.pi / 2, 0),
					V(4, 4, width),
					{ color = bark, material = M.Wood }
				)
			end
		end
	end
	for _, d in { 20, 47, 92, 124, 158, 202, 236, 268, 313, 340 } do -- root flares
		local root = rim(d + rng:NextNumber(-1.7, 1.7), R + 4) * Angles(0, rng:NextNumber(0.12, 0.2), 0) -- never quite square to the bark behind it
		local reach = rng:NextNumber(20, 27)
		-- wedges falling away from the wall
		Kit.wedge(
			m,
			root * C(0, 4, -reach / 2 + 4),
			V(7.4, 9 + reach * 0.2, reach - 5),
			{ color = Kit.shade(v.bark, 0.06), material = M.Wood }
		)
	end
	if index ~= 1 and index ~= 3 then -- torches by the plot-side gate
		for _, d in { -11, 11 } do
			local post = rim(d, R + 2)
			Kit.cylinder(
				m,
				post * C(0, 7, 0),
				14,
				1.8,
				{ color = Kit.shade(v.bark, -0.2), material = M.Wood }
			)
			Kit.block(
				m,
				post * C(0, 15.4, 0) * Angles(0, 0.8, 0),
				V(2.6, 3.8, 2.6),
				{ color = rgb(255, 178, 70), material = M.Neon, shadow = false }
			)
		end
	end
	v.extra(m, rng)
end
