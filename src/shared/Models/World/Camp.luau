--!strict
-- Twig Camp: a scrappy outpost of sharpened twigs and leaf tents. Lanes come in at 0, 111.6, 180 and 248.4 degrees.
local Kit = require(script.Parent.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local R = 32
local function rim(degrees: number, radius: number): CFrame
	return C(Layout.polar(degrees, radius)) * Angles(0, -math.rad(degrees), 0)
end

type Variant = { leaf: Color3, twig: Color3, extra: (Model, Random) -> () }

local variants: { Variant } = {
	{ -- Acorn
		leaf = rgb(206, 148, 66),
		twig = rgb(132, 92, 60),
		extra = function(m)
			Props.acorn(m, rim(62, 44), 17)
			Props.acorn(m, rim(76, 44), 12)
			Props.acorn(m, rim(290, 43), 14)
		end,
	},
	{ -- Willow: drooping whips
		leaf = rgb(168, 204, 98),
		twig = rgb(150, 122, 76),
		extra = function(m)
			for _, d in { 68, 292 } do
				local root = rim(d, 43)
				Kit.limb(
					m,
					root.Position,
					root * V(0, 26, 0),
					3,
					{ color = rgb(150, 122, 76), material = M.Wood }
				)
				for i = 0, 5 do
					local a = i * 1.05
					Kit.egg(
						m,
						root * C(math.sin(a) * 6, 19, math.cos(a) * 6) * Angles(0, a, 0) * Angles(-0.22, 0, 0),
						V(3, 20, 1.2),
						{ color = if i % 2 == 0 then rgb(168, 204, 98) else rgb(146, 188, 84) }
					)
				end
			end
		end,
	},
	{ -- Bramble: thorny hoops and berries
		leaf = rgb(96, 146, 70),
		twig = rgb(122, 70, 74),
		extra = function(m)
			for _, d in { 64, 82, 292 } do
				local foot = rim(d, 42)
				local last = foot * V(-10, 0, 0)
				for i = 1, 4 do
					local a = math.pi * i / 4
					local p = foot * V(-math.cos(a) * 10, math.sin(a) * 13, 0)
					Kit.limb(m, last, p, 1.8, { color = rgb(134, 66, 78), material = M.Wood })
					last = p
				end
				local berry = foot * C(3, 11, -1)
				for i = 0, 2 do
					Kit.ball(m, berry * C(i * 2 - 2, i % 2 * -2, 0), 4, { color = rgb(92, 44, 110) })
				end
			end
		end,
	},
	{ -- Fern: feathery fronds
		leaf = rgb(92, 170, 82),
		twig = rgb(120, 96, 62),
		extra = function(m)
			for _, d in { 66, 294 } do
				for i = -1, 1 do
					local frond = rim(d, 41) * Angles(0, i * 0.8, 0) * Angles(-0.5 - math.abs(i) * 0.2, 0, 0)
					Kit.egg(m, frond * C(0, 12, 0), V(1, 25, 0.8), { color = rgb(74, 134, 62) })
					for j = 0, if i == 0 then 2 else 1 do
						Kit.egg(
							m,
							frond * C(0, 8 + j * 5, 0),
							V(13 - j * 3.4, 3, 0.7),
							{ color = if i == 0 then rgb(112, 194, 88) else rgb(92, 170, 76), shadow = false }
						)
					end
				end
			end
		end,
	},
	{ -- Thistle
		leaf = rgb(126, 164, 116),
		twig = rgb(128, 112, 84),
		extra = function(m)
			for i, d in { 64, 288, 304 } do
				local h = 20 + i % 2 * 9
				local head = rim(d, 42) * C(0, h, 0)
				Kit.limb(m, rim(d, 42).Position, head.Position, 1.8, { color = Props.STEM })
				Kit.egg(m, head, V(8, 8, 8), { color = rgb(120, 160, 92) })
				Kit.ring(head * C(0, 5, 0), 4, 2.2, function(_, spike)
					Kit.egg(m, spike * Angles(-0.4, 0, 0), V(3, 9, 3), { color = rgb(196, 92, 210) })
				end)
				Props.blade(m, rim(d, 42), 12, 3, 0.9, rgb(126, 164, 116))
			end
		end,
	},
	{ -- Maple: fallen leaves and a winged seed
		leaf = rgb(230, 98, 48),
		twig = rgb(126, 80, 58),
		extra = function(m)
			for i, d in { 60, 80, 282, 302 } do
				local base = rim(d, 43) * C(0, 2 + i % 2, 0) * Angles(0.3, i * 1.3, 0.1)
				for j = -2, 2 do
					Kit.egg(
						m,
						base * Angles(0, j * 0.75, 0) * C(0, 0, -6),
						V(5.6, 0.7, 15 - math.abs(j) * 2),
						{ color = if i % 2 == 0 then rgb(236, 124, 46) else rgb(214, 66, 48) }
					)
				end
			end
		end,
	},
}

local function tent(m: Model, cf: CFrame, leaf: Color3, twig: Color3)
	for _, side in { -1, 1 } do
		Kit.egg(
			m,
			cf * C(side * 4, 4.8, 0) * Angles(0, 0, side * 0.72),
			V(1.2, 15, 17),
			{ color = if side > 0 then leaf else Kit.shade(leaf, 0.12) }
		)
	end
	Kit.limb(m, cf * V(0, 10, -9.5), cf * V(0, 10, 8), 1.2, { color = twig, material = M.Wood })
	for _, side in { -1, 1 } do
		Kit.limb(
			m,
			cf * V(side * 7, 0, -7),
			cf * V(side * -1.4, 12, -7),
			1,
			{ color = twig, material = M.Wood }
		)
	end
	Kit.egg(m, cf * C(0, 3.6, 5), V(9, 10, 3), { color = Kit.shade(leaf, -0.55), shadow = false })
end

return function(m: Model, index: number, rng: Random)
	local v = variants[index]
	Props.disc(m, C(), 0.2, 66, rgb(170, 126, 82))
	Props.disc(m, C(), 0.26, 54, rgb(208, 164, 114))
	for _, arc in { { 16, 92, 6 }, { 132, 164, 4 }, { 196, 228, 4 }, { 268, 344, 6 } } do
		for i = 0, arc[3] - 1 do
			local d = arc[1] + (arc[2] - arc[1]) * i / (arc[3] - 1)
			local h = rng:NextNumber(9, 13)
			local stake = rim(d, R) * Angles(rng:NextNumber(-0.18, 0.05), 0, rng:NextNumber(-0.1, 0.1))
			Kit.cylinder(m, stake * C(0, h / 2, 0), h, 2.4, {
				color = Kit.shade(v.twig, rng:NextNumber(-0.1, 0.2)),
				material = M.Wood,
				collide = i % 2 == 0,
			})
			Kit.egg(m, stake * C(0, h, 0), V(2, 4.6, 2), { color = rgb(234, 196, 142) })
		end
		-- lashing rail
		Kit.limb(
			m,
			rim(arc[1], R) * V(0, 6, 0),
			rim((arc[1] + arc[2]) / 2, R) * V(0, 6.4, 0),
			1.1,
			{ color = v.leaf }
		)
		Kit.limb(
			m,
			rim((arc[1] + arc[2]) / 2, R) * V(0, 6.4, 0),
			rim(arc[2], R) * V(0, 6, 0),
			1.1,
			{ color = v.leaf }
		)
	end
	tent(m, rim(48, 21) * Angles(0, math.pi, 0), v.leaf, v.twig)
	tent(m, rim(312, 21) * Angles(0, math.pi, 0), Kit.shade(v.leaf, -0.1), v.twig)
	-- campfire, off to one side so the flag has the middle
	local fire = rim(146, 19)
	for i = 0, 2 do
		local a = i * 2.1
		Kit.limb(
			m,
			fire * V(math.sin(a) * 3.4, 0.4, math.cos(a) * 3.4),
			fire * V(-math.sin(a) * 1.4, 3, -math.cos(a) * 1.4),
			1.2,
			{ color = Props.BARK, material = M.Wood }
		)
	end
	local flame = Kit.egg(
		m,
		fire * C(0, 3, 0),
		V(3, 5.6, 3),
		{ color = rgb(255, 160, 50), material = M.Neon, shadow = false }
	)
	Kit.light(flame, rgb(255, 170, 80), 22, 1.2)
	Kit.egg(
		m,
		fire * C(0, 2.4, -0.6),
		V(1.8, 3.6, 2.4),
		{ color = rgb(255, 226, 120), material = M.Neon, shadow = false }
	)
	for _, side in { -1, 1 } do -- somewhere to sit
		Kit.limb(
			m,
			fire * V(side * 8, 1.3, -4),
			fire * V(side * 8.6, 1.3, 4),
			2.8,
			{ color = Kit.shade(v.twig, 0.12), material = M.Wood }
		)
	end
	v.extra(m, rng)
end
