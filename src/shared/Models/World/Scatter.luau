--!strict
-- Lawn dressing: seeded, so every server grows the same garden, and rejected wherever Layout says it would be in the way.
local Kit = require(script.Parent.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles

local PETALS =
	{ rgb(255, 252, 246), rgb(255, 176, 204), rgb(255, 224, 110), rgb(178, 160, 255), rgb(255, 146, 104) }

return function(m: Model, rng: Random)
	local taken: { Vector3 } = {}
	-- up to `count` spots whose surroundings are free; `edge` keeps to the outer lawn
	local function spots(count: number, radius: number, solid: boolean, edge: boolean, fn: (CFrame) -> ())
		local placed, tries = 0, 0
		while placed < count and tries < count * 14 do
			tries += 1
			local r = Layout.YARD - radius
			local p = V(rng:NextNumber(-r, r), 0, rng:NextNumber(-r, r))
			if edge and p.Magnitude < 760 or not Layout.clear(p, radius, solid) then
				continue
			end
			local free = true
			for _, q in taken do
				if (p - q).Magnitude < radius * 2 then
					free = false
					break
				end
			end
			if free then
				table.insert(taken, p)
				placed += 1
				fn(C(p) * Angles(0, rng:NextNumber(0, 6.28), 0))
			end
		end
	end

	-- big silhouettes near the fence, small detail near the fighting
	spots(40, 24, true, true, function(cf)
		Props.grass(m, cf, rng, rng:NextNumber(60, 95), 6)
	end)
	spots(14, 24, true, true, function(cf)
		Props.daisy(m, cf, rng, rng:NextNumber(70, 110), Props.pick(rng, PETALS))
	end)
	spots(12, 16, true, true, function(cf)
		Props.mushroom(m, cf, rng:NextNumber(30, 52), rgb(226, 70, 56), true)
	end)
	spots(10, 22, true, false, function(cf)
		Props.pebble(m, cf, rng, rng:NextNumber(22, 34), nil, true)
		Props.pebble(m, cf * C(15, 0, 8), rng, rng:NextNumber(9, 15))
		Props.grass(m, cf * C(-14, 0, 6), rng, 20, 4)
	end)
	spots(9, 16, true, false, function(cf)
		local a, b = cf * V(-24, 3, 0), cf * V(24, 4, 0)
		Props.twig(m, a, b, 6)
		Props.leaf(m, cf * C(8, 7, 6) * Angles(0.2, 1, 0.2), 17, rgb(150, 200, 84))
	end)
	spots(60, 10, true, false, function(cf)
		Props.grass(m, cf, rng, rng:NextNumber(20, 40), 5)
	end)
	spots(26, 10, false, false, function(cf)
		Props.dandelion(m, cf, rng, rng:NextNumber(20, 42), rng:NextNumber() < 0.4)
	end)
	spots(34, 10, false, false, function(cf)
		Props.daisy(m, cf, rng, rng:NextNumber(12, 26), Props.pick(rng, PETALS))
	end)
	spots(28, 8, false, false, function(cf)
		for i = 0, 1 do
			Props.clover(m, cf * C(i * 5, 0, i * 4), rng, rng:NextNumber(10, 17))
		end
	end)
	spots(24, 7, false, false, function(cf)
		Props.leaf(
			m,
			cf * C(0, 0.9, 0) * Angles(0.05, 0, 0.06),
			rng:NextNumber(14, 24),
			Props.pick(rng, {
				rgb(228, 150, 62),
				rgb(214, 96, 58),
				rgb(168, 200, 84),
			})
		)
	end)
	spots(76, 6, false, false, function(cf)
		Props.grass(m, cf, rng, rng:NextNumber(10, 20), 3)
	end)
	spots(40, 4, false, false, function(cf)
		Props.pebble(m, cf, rng, rng:NextNumber(3, 7))
	end)
end
