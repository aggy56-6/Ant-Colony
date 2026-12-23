--!strict
-- Pebble Garrison: a ring of stacked stones, one kind of rock each. Lanes come in at 0, 126, 180 and 234 degrees.
local Kit = require(script.Parent.Parent.Kit)
local Layers = require(script.Parent.Layers)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material
local floor = Layers.floor

local R = 37
local function rim(degrees: number, radius: number): CFrame
	return C(Layout.polar(degrees, radius)) * Angles(0, -math.rad(degrees), 0)
end

type Variant = { stone: Color3, accent: Color3, tower: (Model, CFrame, Random, Variant) -> () }

local function cairn(m: Model, cf: CFrame, rng: Random, v: Variant)
	local y, size = 0, 19
	for i = 1, 5 do
		local h = size * 0.42
		Kit.block(
			m,
			cf * C(rng:NextNumber(-0.8, 0.8), y + h * 0.5, rng:NextNumber(-0.8, 0.8)) * Angles(0, i * 0.6, 0),
			V(size * 0.84, h, size * 0.7),
			{
				color = if i == 5 then v.accent else Kit.shade(v.stone, i % 3 * -0.07),
				material = M.Slate,
				collide = i < 3,
			}
		)
		y += h
		size *= 0.8
	end
end

local variants: { Variant } = {
	{ -- Slate: flat tiles piled into towers
		stone = rgb(134, 150, 174),
		accent = rgb(118, 196, 214),
		tower = function(m, cf, rng, v)
			for i = 0, 5 do
				Kit.block(
					m,
					cf * C(0, 2.1 + i * 4.3, 0) * Angles(0, i * 0.5, 0),
					V(15 - i * 1.4, 4.3, 13 - i * 1.2),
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
		stone = rgb(128, 116, 116),
		accent = rgb(232, 160, 92),
		tower = function(m, cf, _, v)
			for i = 0, 3 do
				local h = 29.5 - i * 5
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
				Kit.block(
					m,
					cf * C(0, 6 + i * 6, 0) * Angles(0, i % 2 * 0.785, 0),
					V(8.6, 6, 8.6),
					{ color = Kit.shade(v.stone, -0.07 * (i % 2)), material = M.Marble, collide = true }
				)
			end
			Kit.block(m, cf * C(0, 22.4, 0), V(13, 3, 13), { color = v.stone, material = M.Marble })
			Kit.block(
				m,
				cf * C(0, 26.6, 0) * Angles(0, 0.785, 0),
				V(6, 5.6, 6),
				{ color = v.accent, material = M.Marble }
			)
		end,
	},
	{ stone = rgb(250, 244, 232), accent = rgb(148, 214, 236), tower = cairn }, -- Chalk
	{ -- Basalt: columns
		stone = rgb(104, 104, 132),
		accent = rgb(255, 138, 84),
		tower = function(m, cf, rng, v)
			for i, p in { { 0, 0, 25 }, { 5.6, 1, 18 }, { -5.4, 2, 21 }, { 2.6, -5, 13 }, { -3, -5, 9 } } do
				local column = cf * C(p[1], 0, p[2]) * Angles(0, i * 0.5, 0)
				Kit.block(m, column * C(0, p[3] / 2, 0), V(5.8, p[3], 5.8), {
					color = Kit.shade(v.stone, rng:NextNumber(-0.08, 0.1)),
					material = M.Slate,
					collide = i < 4,
				})
				Kit.block(
					m,
					column * C(0, p[3] + 0.4, 0),
					V(4.4, 1, 4.4),
					{ color = v.accent, material = M.Slate }
				)
			end
		end,
	},
}

return function(m: Model, index: number, rng: Random)
	local v = variants[index]
	Props.disc(m, C(), floor(1), 76, Kit.shade(v.stone, -0.22), M.Pebble)
	Props.disc(m, C(), floor(2), 66, Kit.shade(v.stone, 0.12), M.Pebble)
	Props.disc(m, C(), floor(3), 26, Kit.shade(v.stone, -0.1), M.Pebble)
	local fine = Props.fine(m)
	local moss = { rgb(112, 172, 72), rgb(142, 196, 84) }
	-- a worn ring of flagstones, no two the same tone, round an inlaid star
	Kit.ring(C(0, floor(3) - 0.5, 0), 8, 23, function(i, spot)
		Kit.block(m, spot * Angles(0, i % 3 * 0.12 - 0.1, 0), V(11 + i % 2 * 2.4, 1, 8 - i % 3), {
			color = if i % 5 == 0 then v.accent else Kit.shade(v.stone, i % 4 * 0.1 - 0.1),
			material = M.Slate,
			shadow = false,
		})
	end)
	for i = 0, 1 do
		Kit.block(
			m,
			C(0, floor(4 + i) - 0.5, 0) * Angles(0, i * math.pi / 4, 0),
			V(15 - i * 3, 1, 15 - i * 3),
			{
				color = if i == 0 then v.accent else Kit.shade(v.stone, 0.24),
				studs = "top",
				collide = true,
				shadow = false,
			}
		)
	end
	for i, d in { 70, 160, 215, 300 } do -- cracks, with grass in two of them
		local crack = rim(d, 27) * Angles(0, i * 0.7, 0)
		Kit.block(
			fine,
			crack * C(0, floor(4) - 0.5, 0),
			V(0.5, 1, 9),
			{ color = Kit.shade(v.stone, -0.45), shadow = false }
		)
		if i % 2 == 0 then
			Kit.block(
				fine,
				crack * C(1, 0.4, 2),
				V(3, 0.7, 2.2),
				{ color = moss[1], material = M.Grass, shadow = false }
			)
		end
	end
	for _, d in { 25, 98, 262, 335 } do
		v.tower(m, rim(d, R + 3), rng, v)
	end
	for _, arc in { { 42, 82, 4 }, { 146, 166, 2 }, { 194, 214, 2 }, { 278, 318, 4 } } do
		for i = 1, arc[3] do
			local d = arc[1] + (arc[2] - arc[1]) * (i - 0.5) / arc[3]
			local h = rng:NextNumber(4.6, 5.5) + i % 2 * 1.1 -- neighbours never level
			local base = rim(d, R + 1 + i % 2 * 0.35) * Angles(0, rng:NextNumber(-0.12, 0.12), 0)
			local tone = Kit.shade(v.stone, rng:NextNumber(-0.16, 0.14))
			-- two courses of cut blocks, the upper one narrower
			Kit.block(
				m,
				base * C(0, h / 2, 0),
				V(8, h, 7),
				{ color = tone, studs = if i % 2 == 0 then "top" else "all", collide = true }
			)
			Kit.block(m, base * C(rng:NextNumber(-1.5, 1.5), h + 1.6, 0), V(5.4, 3.4, 5.4), {
				color = if i % 2 == 0 then v.accent else Kit.shade(tone, 0.16),
				studs = if i % 2 == 0 then "all" else "top",
			})
			local z = if i % 2 == 0 then 1 else -1
			Kit.block(
				fine,
				base * C(1.4 * z, h * 0.6, z * 3.5) * Angles(0, 0, 0.5 * z),
				V(0.5, h * 0.6, 0.3),
				{
					color = Kit.shade(v.stone, -0.4),
					shadow = false,
				}
			)
			if i % 2 == 1 then
				Kit.block(fine, base * C(-2.4, h + 0.2, -1.4), V(4, 0.9, 4.8), {
					color = moss[i % 2 + 1],
					material = M.Grass,
					shadow = false,
				})
			end
		end
	end
	-- a lintel over the plot-side gate
	local a, b = rim(-25, R + 3), rim(25, R + 3)
	local span = (b.Position - a.Position).Magnitude
	local beam = C(0, 27, a.Z) * Angles(0, 0, 0.02)
	for i = -1, 1 do -- three stones and a keystone
		Kit.block(m, beam * C(i * (span + 9) / 3, 0, 0), V((span + 9) / 3 - 0.4, 4.4, 9 - math.abs(i)), {
			color = Kit.shade(v.stone, i * 0.1),
			material = M.Slate,
		})
	end
	Kit.block(m, beam * C(0, 1, 0), V(6, 8, 10.4), { color = v.accent, material = M.Slate })
	Kit.block(
		m,
		beam * C(0, 5.6, 0),
		V(3.6, 1.6, 7),
		{ color = Kit.shade(v.accent, 0.25), material = M.Slate }
	)
	for i, p in { V(-12, 2.6, 1), V(-9, 0.4, -4.6), V(12, 2.6, -1), V(15, -0.4, 4.4) } do -- moss, spilling over
		local over = math.abs(p.Z) > 4
		Kit.block(fine, beam * C(p), if over then V(5, 5, 1.2) else V(11, 1.2, 8.6), {
			color = moss[i % 2 + 1],
			material = M.Grass,
			shadow = false,
		})
	end
	for _, x in { -5, 5 } do -- lanterns under the lintel
		Kit.block(m, C(x, 23.2, a.Z), V(0.9, 4, 0.9), { color = rgb(70, 62, 66), shadow = false })
		Kit.block(
			m,
			C(x, 19.8, a.Z),
			V(2.6, 3.4, 2.6),
			{ color = rgb(255, 212, 120), material = M.Neon, shadow = false }
		)
	end
	for _, d in { 25, 98, 262, 335 } do -- a mossy foot on each tower
		local foot = rim(d, R + 3)
		for i = 0, 1 do
			Kit.block(fine, foot * Angles(0, 0.4 + i * 1.5, 0) * C(0, 0.9, -7.6), V(6, 1.8, 3), {
				color = moss[i + 1],
				material = M.Grass,
				shadow = false,
			})
		end
	end
	-- rubble and greenery outside the wall
	for i, d in { 45, 80, 280, 315 } do
		Props.pebble(m, rim(d, R + 13), rng, rng:NextNumber(3, 6), v.stone)
		if i % 2 == 1 then
			Props.grass(m, rim(d + 8, R + 11), rng, 10, 4)
		end
	end
end
