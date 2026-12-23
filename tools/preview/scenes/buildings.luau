-- Any buildings by id, side by side and in the order given. Usage: export out.json buildings [colour 1-10] id ...
return function(h, env, ...)
	local shared = "ReplicatedStorage/Shared/"
	local BuildingModels = h:find(shared .. "Models/Buildings", env)
	local Palette = h:find(shared .. "Config/Palette", env)
	local color, items = Palette.colony[1], {}
	for _, arg in { ... } do
		local index = tonumber(arg)
		if index then
			color = Palette.colony[index]
		else
			table.insert(items, { arg, BuildingModels.build(arg, color) })
		end
	end
	return items
end
