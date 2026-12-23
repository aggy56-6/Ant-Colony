-- Every forager and chamber, or only the ids given. Usage: export out.json colony [foragers|chambers|id ...]
return function(h, env, ...)
	local BuildingModels = h:find("ReplicatedStorage/Shared/Models/Buildings", env)
	local Config = h:find("ReplicatedStorage/Shared/Config/Buildings", env)
	local color = h:find("ReplicatedStorage/Shared/Config/Palette", env).colony[2]
	local kinds = { foragers = "forager", chambers = "chamber" }
	local want = {}
	for _, arg in { ... } do
		want[arg] = true
	end
	local items = {}
	for _, def in Config.list do
		local kind = def.kind == "forager" or def.kind == "chamber" or def.material
		local picked = next(want) == nil or want[def.id]
		for name, k in kinds do
			picked = picked or (want[name] and def.kind == k)
		end
		if kind and picked then
			table.insert(items, { def.id, BuildingModels.build(def.id, color) })
		end
	end
	return items
end
