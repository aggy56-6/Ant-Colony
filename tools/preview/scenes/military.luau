-- Barracks, specials and decor. Args: "barracks" | "special" | "decor" or a list of building ids.
return function(h, env, ...)
	local shared = "ReplicatedStorage/Shared/"
	local Config = h:find(shared .. "Config/Buildings", env)
	local Models = h:find(shared .. "Models/Buildings", env)
	local Palette = h:find(shared .. "Config/Palette", env)
	local want, items = {}, {}
	for _, a in { ... } do
		want[a] = true
	end
	for i, def in Config.list do
		if (want[def.id] or want[def.kind]) and Models.has(def.id) then
			local colony = Palette.colony[if want.varied then (i - 1) % 7 + 1 else 1]
			table.insert(items, { def.id, Models.build(def.id, colony) })
		end
	end
	return items
end
