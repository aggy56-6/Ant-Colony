-- lune run tools/preview/export .out/queens.json queens [rest|plain|own|crowned|enter] [frames] [id ...]
-- rest / plain: every queen once, with her name; the others: a strip of one gesture. Render with --view -0.55,0.3,-1.
return function(h, env, mode, frames, ...)
	local g = env.genv
	local Queens = h:find("ReplicatedStorage/Shared/Models/Queens", env)
	local Config = h:find("ReplicatedStorage/Shared/Config/Queens", env)
	local ids = { ... }
	if #ids == 0 then
		for _, def in Config.list do
			table.insert(ids, def.id)
		end
	end
	local n = if mode == "own" or mode == "crowned" or mode == "enter" then tonumber(frames) or 6 else 1
	local out = {}
	for _, id in ids do
		local def = Config.byId[id]
		for i = 1, n do
			local rig = Queens.build(id, 1, mode == "plain")
			local cf = {}
			local p = (i - 0.5) / n
			if n > 1 then
				Queens.pose(rig, g.CFrame.identity, 1 + p * rig[mode].seconds, cf, rig[mode], p)
			else
				Queens.pose(rig, g.CFrame.identity, 0.9, cf)
			end
			for k, part in rig.parts do
				part.CFrame = cf[k]
			end
			table.insert(out, { if n > 1 then `{id} {i}` else `{def.name}, {def.title}`, rig.model })
		end
	end
	return out
end
