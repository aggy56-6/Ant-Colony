-- Every unit at its in-game size, two per colony colour, as seen from a play camera. Render with --single.
return function(h, env)
	local g = env.genv
	local Ants = h:find("ReplicatedStorage/Shared/Models/Ants", env)
	local Units = h:find("ReplicatedStorage/Shared/Config/Units", env)
	local Palette = h:find("ReplicatedStorage/Shared/Config/Palette", env)
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local out = {}
	local ground = Kit.model("ground")
	Kit.block(ground, g.CFrame.new(0, -0.5, 0), g.Vector3.new(400, 1, 400), { color = Kit.rgb(134, 168, 92) })
	table.insert(out, { "ground", ground })
	local n = 0
	for _, def in Units.list do
		if def.tier <= 11 then
			local row, col = n // 6, n % 6
			n += 1
			for k = 0, 1 do
				local rig = Ants.build(Ants.keyFor(def), Palette.colony[(n + k * 3) % 6 + 1], def.scale)
				local fly = def.class == "flying"
				local root = g.CFrame.new(col * 22 - 55 + k * 10, if fly then 7 else 0, row * 17 - 40)
					* g.CFrame.Angles(0, math.pi + 0.6, 0)
				local cf = {}
				Ants.pose(rig, root, n * 0.31 + k, { moving = 1, attack = 0, fly = fly }, cf)
				for i, part in rig.parts do
					part.CFrame = cf[i]
				end
				table.insert(out, { def.id, rig.model })
			end
		end
	end
	return out
end
