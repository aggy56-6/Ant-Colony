-- The Picnic's guards: in a young yard, against a late colony and against the strongest there can be. Render with --single.
return function(h, env)
	local g = env.genv
	local Ants = h:find("ReplicatedStorage/Shared/Models/Ants", env)
	local Units = h:find("ReplicatedStorage/Shared/Config/Units", env)
	local Palette = h:find("ReplicatedStorage/Shared/Config/Palette", env)
	local Territories = h:find("ReplicatedStorage/Shared/Config/Territories", env)
	local Kit = h:find("ReplicatedStorage/Shared/Models/Kit", env)
	local Lineup = h:find("ReplicatedStorage/Shared/Logic/Lineup", env)
	local ground = Kit.model("ground")
	Kit.block(ground, g.CFrame.new(0, -0.5, 0), g.Vector3.new(190, 1, 120), { color = Kit.rgb(134, 168, 92) })
	local out = { { "ground", ground } }
	for row, strength in { 0, 34000, 700000 } do
		local at = 0
		for _, p in Lineup.garrison(Territories.kinds.Picnic, strength, 0) do
			local def = Units.byId[p.unit]
			local elite = (p.boost or 1) >= Territories.war.ELITE
			for _ = 1, p.count do
				at += 1
				local fly = def.class == "flying"
				local rig = Ants.build(
					Ants.keyFor(def),
					if elite then Palette.elite else Palette.neutral,
					def.scale * (if elite then Palette.ELITE_SCALE else 1),
					1
				)
				local spot = g.CFrame.new(at * 10.5 - 88, if fly then 7 else 0, row * 36 - 74)
				local cf = {}
				Ants.pose(
					rig,
					spot * g.CFrame.Angles(0, math.pi, 0),
					at * 0.3,
					{ moving = 0, attack = 0, fly = fly },
					cf
				)
				for k, part in rig.parts do
					part.CFrame = cf[k]
				end
				table.insert(out, { row .. "_" .. at, rig.model })
			end
		end
	end
	return out
end
