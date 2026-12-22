--!strict
-- Pebble Garrison: a ring of stacked stones, one kind of rock each. Lanes come in at 0, 126, 180 and 234 degrees.
local Kit = require(script.Parent.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local R = 37
local function rim(degrees: number, radius: number): CFrame
	return C(Layout.polar(degrees, radius)) * Angles(0, -math.rad(degrees), 0)
end

type Variant = { stone: Color3, accent: Color3, tower: (Model, CFrame, Random, Variant) -> () }

local function cairn(m: Model, cf: CFrame, rng: Random, v: Variant)
	local y, size = 0, 19
	for i = 1, 5 do
		local h = size * 0.5
		Kit.egg(
			m,
			cf * C(rng:NextNumber(-1, 1), y + h * 0.45, rng:NextNumber(-1, 1)) * Angles(0, i, 0),
			V(size, h, size * 0.86),
			{
				color = if i == 5 then v.accent else Kit.shade(v.stone, i * 0.05),
				material = M.Slate,
				collide = i < 3,
			}
		)
		y += h * 0.82
		size *= 0.78
	end
end

local variants: { Variant } = {
	{ -- Slate: flat tiles piled into towers
		stone = rgb(112, 128, 148),
		accent = rgb(166, 186, 206),
		tower = function(m, cf, rng, v)
			for i = 0, 5 do
				Kit.block(
					m,
					cf * C(0, 2 + i * 4, 0) * Angles(0, i * 0.5, 0),
					V(15 - i * 1.4, 3.8, 13 - i * 1.2),
					{
						color = if i == 5 then v.accent else Kit.shade(v.stone, rng:NextNumber(-0.12, 0.12)),
						material = M.Slate,
						collide = i < 3,
					}
				)
			end
		end,
	},
	{ -- Quartz: crystal spires
		stone = rgb(214, 206, 222),
		accent = rgb(196, 160, 246),
		tower = function(m, cf, _, v)
			Props.pebble(m, cf, Kit.random("quartz"), 15, v.stone, true)
			for i, s in { { 0, 26, 7 }, { 0.42, 18, 5 }, { -0.45, 16, 5 }, { 0.3, 13, 4 } } do
				local spire = cf
					* Angles(0, i * 1.7, 0)
					* Angles(s[1], 0, 0)
					* C(0, s[2] / 2 + 1, 0)
					* Angles(0, 0.78, 0)
				Kit.block(m, spire, V(s[3], s[2], s[3]), {
					color = if i % 2 == 0 then rgb(240, 222, 255) else v.accent,
					material = M.Ice,
					reflectance = 0.1,
				})
			end
		end,
	},
	{ -- Flint: knapped shards
		stone = rgb(92, 90, 98),
		accent = rgb(232, 160, 92),
		tower = function(m, cf, _, v)
			for i = 0, 3 do
				local h = 27 - i * 5
				Kit.wedge(m, cf * Angles(0, i * 1.57, 0) * C(0, h / 2, 3) * Angles(0.08, 0, 0), V(9, h, 8), {
					color = if i == 2 then v.accent else Kit.shade(v.stone, i * 0.08),
					material = M.Slate,
					collide = i < 2,
				})
			end
		end,
	},
	{ -- Marble: tidy drums, almost a temple
		stone = rgb(244, 240, 234),
		accent = rgb(236, 190, 170),
		tower = function(m, cf, _, v)
			Kit.block(
				m,
				cf * C(0, 1.5, 0),
				V(14, 3, 14),
				{ color = v.accent, material = M.Marble, collide = true }
			)
			for i = 0, 2 do
				Kit.cylinder(
					m,
					cf * C(0, 6 + i * 6, 0),
					5.7,
					10 - i * 0.4,
					{ color = Kit.shade(v.stone, -0.06 * (i % 2)), material = M.Marble, collide = true }
				)
			end
			Kit.block(m, cf * C(0, 22.4, 0), V(13, 3, 13), { color = v.stone, material = M.Marble })
			Kit.ball(m, cf * C(0, 27, 0), 8, { color = v.accent, material = M.Marble })
		end,
	},
	{ stone = rgb(250, 244, 232), accent = rgb(148, 214, 236), tower = cairn }, -- Chalk
	{ -- Basalt: columns
		stone = rgb(86, 88, 104),
		accent = rgb(122, 128, 150),
		tower = function(m, cf, rng, v)
			for i, p in { { 0, 0, 25 }, { 5.6, 1, 18 }, { -5.4, 2, 21 }, { 2.6, -5, 13 }, { -3, -5, 9 } } do
				Kit.cylinder(m, cf * C(p[1], p[3] / 2, p[2]), p[3], 6.4, {
					color = Kit.shade(v.stone, rng:NextNumber(-0.08, 0.1)),
					material = M.Slate,
					collide = i < 4,
				})
				Kit.cylinder(
					m,
					cf * C(p[1], p[3] + 0.1, p[2]),
					0.6,
					5.6,
					{ color = v.accent, material = M.Slate }
				)
			end
		end,
	},
}

return function(m: Model, index: number, rng: Random)
	local v = variants[index]
	Props.disc(m, C(), 0.2, 76, Kit.shade(v.stone, -0.22), M.Pebble)
	Props.disc(m, C(), 0.26, 66, Kit.shade(v.stone, 0.12), M.Pebble)
	Props.disc(m, C(), 0.32, 26, Kit.shade(v.stone, -0.1), M.Pebble)
	-- a worn ring of flagstones round the middle
	Kit.ring(C(0, -0.14, 0), 6, 21, function(i, spot)
		Kit.block(
			m,
			spot * Angles(0, i % 3 * 0.12 - 0.1, 0),
			V(13 + i % 2 * 3, 1, 8),
			{ color = Kit.shade(v.stone, i % 3 * 0.09 - 0.02), material = M.Slate, shadow = false }
		)
	end)
	for _, d in { 25, 98, 262, 335 } do
		v.tower(m, rim(d, R + 3), rng, v)
	end
	for _, arc in { { 42, 82, 4 }, { 146, 166, 2 }, { 194, 214, 2 }, { 278, 318, 4 } } do
		for i = 1, arc[3] do
			local d = arc[1] + (arc[2] - arc[1]) * (i - 0.5) / arc[3]
			local size = rng:NextNumber(9, 12)
			local low = Props.pebble(m, rim(d, R + 1), rng, size, v.stone, true)
			if i % 2 == 0 then
				Props.pebble(m, rim(d + 4, R + 1) * C(0, low.Size.Y * 0.7, 0), rng, size * 0.62, v.accent)
			end
		end
	end
	-- a lintel over the plot-side gate
	local a, b = rim(-25, R + 3), rim(25, R + 3)
	local span = (b.Position - a.Position).Magnitude
	Kit.block(
		m,
		C(0, 27, a.Z) * Angles(0, 0, 0.02),
		V(span + 9, 4.4, 9),
		{ color = Kit.shade(v.stone, -0.08), material = M.Slate }
	)
	Props.pebble(m, C(4, 29, a.Z), rng, 8, v.accent)
	Kit.egg(m, C(-9, 29.4, a.Z), V(15, 2.4, 10), { color = rgb(112, 172, 72), material = M.Grass }) -- moss
	for _, x in { -5, 5 } do -- lanterns under the lintel
		Kit.block(m, C(x, 23.2, a.Z), V(0.9, 4, 0.9), { color = rgb(70, 62, 66), shadow = false })
		Kit.block(
			m,
			C(x, 19.8, a.Z),
			V(2.6, 3.4, 2.6),
			{ color = rgb(255, 212, 120), material = M.Neon, shadow = false }
		)
	end
	-- rubble and greenery outside the wall
	for i, d in { 45, 80, 280, 315 } do
		Props.pebble(m, rim(d, R + 13), rng, rng:NextNumber(3, 6), v.stone)
		if i % 2 == 1 then
			Props.grass(m, rim(d + 8, R + 11), rng, 10, 4)
		end
	end
end
