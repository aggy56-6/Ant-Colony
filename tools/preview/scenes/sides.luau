-- A fight at the Picnic with the marks that tell whose soldiers are whose. Render with --single.
return function(h, env)
	local g = env.genv
	local Ants = h:find("ReplicatedStorage/Shared/Models/Ants", env)
	local Units = h:find("ReplicatedStorage/Shared/Config/Units", env)
	local Palette = h:find("ReplicatedStorage/Shared/Config/Palette", env)
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local Sides = h:find("StarterPlayer/StarterPlayerScripts/Client/World/Sides", env)
	local ground = Kit.model("ground")
	Kit.block(ground, g.CFrame.new(0, -0.5, 0), g.Vector3.new(118, 1, 76), { color = Kit.rgb(134, 168, 92) })
	local out = { { "ground", ground } }
	local ids = { "soldier", "worker_guard", "bullet_ant", "flying_ant", "spitter", "ladybird" }
	local groups = { { "mine", 1, -16 }, { "ally", 4, -34 }, { "enemy", 2, 14 } }
	local nid = 0
	for _, group in groups do
		for i = 1, 12 do
			local def = Units.byId[ids[(i - 1) % #ids + 1]]
			nid += 1
			local fly = def.class == "flying"
			local at = g.Vector3.new(i * 9 - 58, if fly then 7 else 0, group[3] + i % 3 * 6)
			local rig = Ants.build(Ants.keyFor(def), Palette.colony[group[2]], def.scale)
			local cf = {}
			local turn = g.CFrame.Angles(0, if group[1] == "enemy" then 0 else math.pi, 0)
			Ants.pose(rig, g.CFrame.new(at) * turn, nid * 0.3, { moving = 1, attack = 0, fly = fly }, cf)
			for k, part in rig.parts do
				part.CFrame = cf[k]
			end
			local marks, frames = {}, {}
			Sides.place(Sides.take(group[1], def.radius, rig.model), at, rig.height, 0, nid, marks, frames)
			for k, part in marks do
				part.CFrame = frames[k]
			end
			table.insert(out, { group[1] .. i, rig.model })
		end
	end
	return out
end
