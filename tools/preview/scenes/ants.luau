-- lune run tools/preview/export .out/ants.json ants [far|middle|gait|attack] [key ...]
return function(h, env, mode, ...)
	local g = env.genv
	local Ants = h:find("ReplicatedStorage/Shared/Models/Ants", env)
	local Units = h:find("ReplicatedStorage/Shared/Config/Units", env)
	local Palette = h:find("ReplicatedStorage/Shared/Config/Palette", env)
	local keys = { ... }
	if #keys == 0 then
		keys = Ants.keys
	end
	local flies = {}
	for _, def in Units.list do
		flies[Ants.keyFor(def)] = def.class == "flying" or def.id == "boss_wasp_queen"
	end
	local out = {}
	for i, key in keys do
		local poses = if mode == "gait"
			then { 0, 0.125, 0.25, 0.375, 0.5, 0.75 }
			elseif mode == "attack" then { 0.01, 0.28, 0.36, 0.42, 0.6 }
			else { 0 }
		for _, p in poses do
			local color = Palette.colony[(i - 1) % 5 + 1]
			local rig =
				Ants.build(key, color, 1, if mode == "far" then 2 elseif mode == "middle" then 3 else 1)
			local cf = {}
			Ants.pose(rig, g.CFrame.new(), p, {
				moving = if mode == "gait" then 1 else 0,
				gait = p,
				attack = if mode == "attack" then p else 0,
				fly = flies[key] or false,
			}, cf)
			for n, part in rig.parts do
				part.CFrame = cf[n]
			end
			table.insert(out, { key .. (if #poses > 1 then " " .. p else ""), rig.model })
		end
	end
	return out
end
