-- What the night hunters do to others: glued, shielded, raised and hidden soldiers of all sizes. Render with --single.
return function(h, env)
	local g = env.genv
	local Ants = h:find("ReplicatedStorage/Shared/Models/Ants", env)
	local Units = h:find("ReplicatedStorage/Shared/Config/Units", env)
	local Palette = h:find("ReplicatedStorage/Shared/Config/Palette", env)
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local Sides = h:find("StarterPlayer/StarterPlayerScripts/Client/World/Sides", env)
	local Spells = h:find("StarterPlayer/StarterPlayerScripts/Client/World/Spells", env)
	local ground = Kit.model("ground")
	Kit.block(ground, g.CFrame.new(0, -0.5, 0), g.Vector3.new(90, 1, 60), { color = Kit.rgb(134, 168, 92) })
	local out = { { "ground", ground } }
	local ids = { "soldier", "wasp", "stag_beetle", "tarantula" }
	for row, kind in { "web", "shield", "raised", "hidden" } do
		for i, id in ids do
			if kind == "hidden" then
				id = "assassin_bug"
			end
			local def = Units.byId[id]
			local fly = def.class == "flying"
			local at = g.Vector3.new(i * 17 - 42, if fly and kind ~= "web" then 7 else 0, row * 14 - 34)
			local rig = Ants.build(Ants.keyFor(def), Palette.colony[row], def.scale)
			local cf, parts, frames = {}, {}, {}
			local splay = if fly and kind == "web" then 0.6 else 0
			Ants.pose(rig, g.CFrame.new(at), i, { moving = 0, attack = 0, fly = fly, splay = splay }, cf)
			for k, part in rig.parts do
				part.CFrame = cf[k]
				if kind == "hidden" then
					part.Transparency = 1 - (1 - part.Transparency) * (if i < 3 then 0.5 else 0.14)
				end
			end
			if kind ~= "hidden" or i < 3 then
				Sides.place(Sides.take("mine", def.radius, rig.model), at, rig.height, 0, i, parts, frames)
			end
			if kind ~= "hidden" then
				Spells.place(Spells.take(kind, def.radius, rig.model), at, rig.height, 0.4, i, parts, frames)
			end
			for k, part in parts do
				part.CFrame = frames[k]
			end
			table.insert(out, { kind .. i, rig.model })
		end
	end
	return out
end
