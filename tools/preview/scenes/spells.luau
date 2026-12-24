-- Aiming a spell from above, and what some of them leave on the ground. Render with
-- --single --view 0,270,48 --look 0,0,0 --fov 60
return function(h, env)
	local g = env.genv
	local V = g.Vector3.new
	local Ants = h:find("ReplicatedStorage/Shared/Models/Ants", env)
	local Units = h:find("ReplicatedStorage/Shared/Config/Units", env)
	local Config = h:find("ReplicatedStorage/Shared/Config/Spells", env)
	local Palette = h:find("ReplicatedStorage/Shared/Config/Palette", env)
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local Mark = h:find("ReplicatedStorage/Shared/Models/SpellMark", env)
	local Powers = h:find("ReplicatedStorage/Shared/Models/Trial/Powers", env)
	local ground = Kit.model("ground")
	Kit.block(ground, g.CFrame.new(0, -0.5, 0), V(500, 1, 400), { color = Kit.rgb(134, 188, 92) })
	local out = { { "ground", ground } }
	local function aim(id, x, z, k)
		local spell = Config.byQueen[id]
		for _, at in Config.spots(spell, x, z, x, z + 300) do
			local mark = Mark(spell.radius, spell.color)
			mark.show(at, 0.4, k)
			table.insert(out, { id, mark.model })
		end
	end
	local function left(make, id, x, z, k)
		local spell = Config.byQueen[id]
		local marker = Powers[make](spell.radius, spell.color)
		marker.show(g.CFrame.new(x, 0.7, z), k)
		table.insert(out, { id .. make, marker.model })
	end
	aim("ember", 0, 0, 0)
	aim("umbra", -75, 0, 0.6)
	aim("swift", 75, 0, 0.3)
	left("field", "thorn", -75, -75, 0.5)
	left("nova", "breeze", 0, -75, 0.3)
	left("mend", "marigold", 75, -75, 0.5)
	for i = 1, 40 do
		local def = Units.byId[({ "soldier", "ground_beetle", "bullet_ant" })[i % 3 + 1]]
		local rig = Ants.build(Ants.keyFor(def), Palette.colony[i % 2 + 1], def.scale)
		local at = V((i * 37 % 200) - 100, 0, (i * 53 % 130) - 95)
		local cf = {}
		Ants.pose(rig, g.CFrame.new(at) * g.CFrame.Angles(0, i, 0), i, { moving = 0, attack = 0 }, cf)
		for k, part in rig.parts do
			part.CFrame = cf[k]
		end
		table.insert(out, { "ant" .. i, rig.model })
	end
	return out
end
