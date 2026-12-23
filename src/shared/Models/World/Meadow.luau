--!strict
-- What grows in clumps on the open lawn. Each drift builds within its radius of `cf`; solid ones are stepped so
-- that a player can walk up them, everything else is decoration.
local Kit = require(script.Parent.Parent.Kit)
local Layers = require(script.Parent.Layers)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

type Drift = {
	count: number,
	radius: number,
	solid: boolean,
	near: boolean?,
	build: (Instance, CFrame, Random) -> (),
}

local TURF = { rgb(112, 172, 66), rgb(138, 196, 80), rgb(156, 206, 92) }

local function around(cf: CFrame, rng: Random, reach: number): CFrame
	return cf
		* C(Layout.polar(rng:NextNumber(0, 360), rng:NextNumber(0.15, 1) * reach))
		* Angles(0, rng:NextNumber(0, 6), 0)
end

-- `near` drifts are small and keep to the ground between the sites, where players spend their time.
local drifts: { Drift } = {
	{ -- a step of lighter turf with a pebble and a flower or two
		count = 84,
		radius = 6.5,
		solid = false,
		near = true,
		build = function(m, cf, rng)
			local w = rng:NextNumber(9, 13)
			local turf = Props.pick(rng, TURF)
			Kit.block(
				m,
				cf * C(0, 0.1, 0),
				V(w, 0.9, w * 0.6),
				{ color = turf, material = M.Grass, shadow = false }
			)
			Kit.block(m, cf * C(1, 0.3, 0.6), V(w * 0.5, 0.9, w * 0.9), {
				color = Kit.shade(turf, 0.1),
				material = M.Grass,
				shadow = false,
			})
			if rng:NextNumber() < 0.6 then
				Props.bloom(m, cf * C(1, 0.6, 1), rng:NextNumber(4, 8), Props.pick(rng, Props.PETALS))
			else
				Props.grass(m, cf * C(1, 0.6, 1), rng, rng:NextNumber(6, 10), 3)
			end
			Props.pebble(m, cf * C(-w * 0.4, 0, w * 0.3), rng, rng:NextNumber(1.6, 3))
		end,
	},
	{ -- loose stones and petals
		count = 60,
		radius = 6,
		solid = false,
		near = true,
		build = function(m, cf, rng)
			local tone = Props.pick(rng, Props.STONE)
			for i = 1, 2 do
				Props.pebble(m, around(cf, rng, 5), rng, rng:NextNumber(1.6, 5 - i), tone)
			end
			local petal = Props.pick(rng, Props.PETALS)
			for i = 1, 2 do
				Kit.block(m, around(cf, rng, 6.4) * C(0, Layers.LAWN + i * 0.1, 0), V(1.8, 0.46, 2.8), {
					color = Kit.shade(petal, i * -0.05),
					shadow = false,
				})
			end
			Props.blade(m, cf, rng:NextNumber(4, 9), 1.2, 0.3, Props.pick(rng, Props.GRASS))
		end,
	},
	{ -- a knoll in grass steps, flowers on top
		count = 7,
		radius = 21,
		solid = true,
		build = function(m, cf, rng)
			local w = rng:NextNumber(30, 40)
			for i = 0, 2 do
				Props.tier(
					m,
					cf * C(i * 1.6, i * 1.9 - 0.6, i * -1) * Angles(0, i * 0.12, 0),
					2,
					w - i * 10,
					{
						color = TURF[i + 1],
						material = M.Grass,
						collide = true,
						shadow = i > 0,
					}
				)
			end
			local top = cf * C(3, 5, -2)
			local petal = Props.pick(rng, Props.PETALS)
			for i = 0, 2 do
				Props.bloom(m, top * C(Layout.polar(i * 120, 4)), rng:NextNumber(6, 10), petal)
			end
			Props.grass(m, cf * C(-w * 0.3, 1, w * 0.2), rng, 12, 4)
			Props.pebble(m, cf * C(w * 0.42, 0, w * 0.2), rng, 6)
		end,
	},
	{ -- flower drift, one colour with a stray
		count = 11,
		radius = 15,
		solid = false,
		build = function(m, cf, rng)
			local petal = Props.pick(rng, Props.PETALS)
			for i = 1, 5 do
				Props.bloom(
					m,
					around(cf, rng, 12),
					rng:NextNumber(5, 12),
					if i == 5 then Props.PETALS[1] else petal
				)
			end
			Props.grass(m, around(cf, rng, 6), rng, 11, 3)
		end,
	},
	{ -- clover carpet
		count = 12,
		radius = 14,
		solid = false,
		build = function(m, cf, rng)
			Kit.block(
				m,
				cf * C(0, -0.1, 0),
				V(22, 0.7, 15),
				{ color = TURF[1], material = M.Grass, shadow = false }
			)
			Kit.block(
				m,
				cf * C(2, 0.1, 1),
				V(12, 0.7, 21),
				{ color = TURF[2], material = M.Grass, shadow = false }
			)
			for _ = 1, 3 do
				Props.clover(m, around(cf, rng, 9), rng, rng:NextNumber(4, 9))
			end
		end,
	},
	{ -- cut stones, mossy side up
		count = 11,
		radius = 14,
		solid = true,
		build = function(m, cf, rng)
			local tone = Props.pick(rng, Props.STONE)
			local big = Props.pebble(m, cf, rng, rng:NextNumber(12, 17), tone, true)
			Kit.block(
				m,
				cf * C(0, big.Size.Y * (if big.Size.X > 12.1 then 1.08 else 0.92), 0),
				V(6, 1, 5),
				{ color = Props.pick(rng, Props.GRASS), material = M.Grass, shadow = false }
			)
			for _ = 1, 3 do
				Props.pebble(m, around(cf, rng, 12), rng, rng:NextNumber(3, 7), tone)
			end
			Props.grass(m, cf * C(8, 0, 3), rng, 13, 3)
		end,
	},
	{ -- petals and leaves blown into a heap
		count = 14,
		radius = 12,
		solid = false,
		build = function(m, cf, rng)
			local petal = Props.pick(rng, Props.PETALS)
			for i = 1, 6 do
				Kit.block(
					m,
					around(cf, rng, 11)
						* C(0, Layers.LAWN - 0.15 + i * 0.08, 0)
						* Angles(rng:NextNumber(-0.2, 0.2), 0, 0.1),
					V(2.2, 0.8, 3.4),
					{ color = if i % 3 == 0 then Kit.shade(petal, -0.12) else petal, shadow = false }
				)
			end
			Props.leaf(
				m,
				cf * C(0, 0.2, 0) * Angles(0.06, 0, 0.08),
				rng:NextNumber(11, 20),
				Props.pick(rng, {
					rgb(236, 158, 66),
					rgb(224, 104, 62),
					rgb(176, 204, 86),
				})
			)
		end,
	},
	{ -- dropped twigs with toadstools
		count = 8,
		radius = 14,
		solid = false,
		build = function(m, cf, rng)
			for i = 0, 1 do
				local twig = cf * Angles(0, i * 0.9, 0)
				Props.twig(m, twig * V(-11, 0.5 + i * 1.6, 0), twig * V(11, 0.7 + i, 0), 2.2 - i * 0.6)
			end
			local cap = Props.pick(rng, { rgb(236, 92, 72), rgb(255, 186, 84), rgb(196, 140, 230) })
			for i = 0, 2 do
				Props.mushroom(m, cf * C(Layout.polar(60 + i * 40, 7)), 7 - i * 1.6, cap)
			end
		end,
	},
	{ -- bare earth with sprouts
		count = 9,
		radius = 13,
		solid = false,
		build = function(m, cf, rng)
			Kit.block(
				m,
				cf * C(0, -0.2, 0),
				V(20, 0.7, 12),
				{ color = Props.SOIL, material = M.Ground, shadow = false }
			)
			Kit.block(m, cf * C(-2, 0, 1), V(11, 0.7, 18), {
				color = Kit.shade(Props.SOIL, 0.12),
				material = M.Ground,
				shadow = false,
			})
			for i = 0, 3 do
				local sprout = cf * C(Layout.polar(i * 90 + 20, 5)) * Angles(0, i, 0)
				Props.blade(m, sprout, 5, 1.4, 0.5, Props.GRASS[4])
				Props.blade(m, sprout * C(0.08, 0, 0), 5, 1.4, -0.5, Props.GRASS[2])
			end
		end,
	},
}

return drifts
