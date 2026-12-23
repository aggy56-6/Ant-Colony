--!strict
-- Lawn dressing: seeded, so every server grows the same garden, and rejected wherever Layout says it would be in the way.
local Kit = require(script.Parent.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local Meadow = require(script.Parent.Meadow)
local Clutter = require(script.Parent.Clutter)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local Angles = CFrame.Angles

return function(m: Model, rng: Random)
	local taken: { Vector3 } = {}
	-- up to `count` spots whose surroundings are free, between `from` and `to` studs of the middle
	local function spots(
		count: number,
		radius: number,
		solid: boolean,
		from: number,
		to: number,
		fn: (CFrame) -> ()
	)
		local placed, tries = 0, 0
		while placed < count and tries < count * 24 do
			tries += 1
			local r = math.min(Layout.YARD - radius, to)
			local p = V(rng:NextNumber(-r, r), 0, rng:NextNumber(-r, r))
			if p.Magnitude < from or not Layout.clear(p, radius, solid) then
				continue
			end
			local free = not Clutter.near(p, radius)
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
	spots(32, 24, true, 760, math.huge, function(cf)
		Props.grass(m, cf, rng, rng:NextNumber(60, 95), 5)
	end)
	spots(14, 24, true, 760, math.huge, function(cf)
		Props.daisy(m, cf, rng, rng:NextNumber(70, 110), Props.pick(rng, Props.PETALS))
	end)
	spots(12, 16, true, 760, math.huge, function(cf)
		Props.mushroom(m, cf, rng:NextNumber(30, 52), rgb(226, 70, 56), true)
	end)
	spots(10, 22, true, 0, math.huge, function(cf)
		Props.pebble(m, cf, rng, rng:NextNumber(22, 34), nil, true)
		Props.pebble(m, cf * C(15, 0, 8), rng, rng:NextNumber(9, 15))
		Props.grass(m, cf * C(-14, 0, 6), rng, 20, 4)
	end)
	spots(9, 16, true, 0, math.huge, function(cf)
		local a, b = cf * V(-24, 2.2, 0), cf * V(24, 3.2, 0)
		Props.twig(m, a, b, 6)
		Props.leaf(m, cf * C(8, 4.8, 4) * Angles(0.2, 1, 0.2), 17, rgb(150, 200, 84))
	end)
	-- drifts: the lawn between the sites grows in clumps, not evenly
	local fine = Props.fine(m)
	for _, drift in Meadow do
		spots(drift.count, drift.radius, drift.solid, 0, if drift.near then 560 else math.huge, function(cf)
			drift.build(if drift.solid then m else fine, cf, rng)
		end)
	end
	spots(18, 10, true, 0, math.huge, function(cf)
		Props.grass(m, cf, rng, rng:NextNumber(20, 40), 5)
	end)
	spots(12, 10, false, 0, math.huge, function(cf)
		Props.dandelion(m, cf, rng, rng:NextNumber(20, 42), rng:NextNumber() < 0.4)
	end)
	spots(12, 10, false, 0, math.huge, function(cf)
		Props.daisy(m, cf, rng, rng:NextNumber(12, 26), Props.pick(rng, Props.PETALS))
	end)
	spots(50, 6, false, 0, 600, function(cf)
		Props.grass(fine, cf, rng, rng:NextNumber(10, 20), 3)
	end)
end
