-- One of each Kit primitive; a smoke test for the preview pipeline.
return function(h, env)
	local g = env.genv
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local V, C = g.Vector3, g.CFrame
	local function one(name, fn)
		local m = Kit.model(name)
		fn(m)
		return { name, m }
	end
	return {
		one("block", function(m)
			Kit.block(m, C.new(0, 1, 0), V.new(3, 2, 1), { color = Kit.rgb(200, 80, 60) })
		end),
		one("wedge", function(m)
			Kit.wedge(m, C.new(0, 1, 0), V.new(3, 2, 2))
		end),
		one("egg", function(m)
			Kit.egg(m, C.new(0, 1, 0), V.new(3, 2, 1), { color = Kit.rgb(80, 40, 30) })
		end),
		one("stack", function(m)
			Kit.stack(
				m,
				C.new(),
				3,
				4,
				1,
				6,
				{ color = Kit.rgb(150, 110, 70), material = g.Enum.Material.Ground }
			)
		end),
		one("limb", function(m)
			Kit.limb(m, V.new(-2, 0, 0), V.new(1, 3, 1), 0.4)
		end),
		one("neon", function(m)
			Kit.ball(m, C.new(0, 1, 0), 2, { material = g.Enum.Material.Neon, color = Kit.rgb(255, 170, 40) })
		end),
	}
end
