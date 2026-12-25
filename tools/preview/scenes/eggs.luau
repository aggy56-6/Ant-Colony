-- Queen eggs, one row per kind. lune run tools/preview/export .out/x.json eggs [idle|crack] [frames] [kind ...]
return function(h, env, mode, frames, ...)
	local Eggs = h:find("ReplicatedStorage/Shared/Models/Eggs", env)
	local kinds, n, out = { ... }, tonumber(frames) or 5, {}
	if #kinds == 0 then
		kinds = { "silver", "golden", "diamond" }
	end
	for _, kind in kinds do
		for i = 0, n - 1 do
			local k = if n > 1 then i / (n - 1) else 0
			local egg = Eggs.build(kind)
			if mode == "crack" then
				Eggs.pose(egg, 3 + k * 2.4, k)
			else
				Eggs.pose(egg, k * 2.4, 0)
			end
			table.insert(out, { `{kind} {string.format("%.2f", k)}`, egg })
		end
	end
	return out
end
