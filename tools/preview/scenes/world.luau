-- The yard. No argument: everything. "sites <kind>": one of each variant. "market", "outpost": one alone.
-- Use render.mjs --single --view x,y,z --look x,y,z for scenic shots.
return function(h, env, what, kind)
	local g = env.genv
	local World = h:find("ReplicatedStorage/Shared/Models/World", env)
	local Territories = h:find("ReplicatedStorage/Shared/Config/Territories", env)
	if what == "sites" then
		local out = {}
		for _, def in Territories.list do
			local model = def.kind == kind and World.site(def)
			if model then
				table.insert(out, { def.name, model })
			end
		end
		return out
	elseif what == "outpost" then
		return { { "outpost", h:find("ReplicatedStorage/Shared/Models/World/Outpost", env)(26) } }
	elseif what == "market" then
		return { { "market", World.market() } }
	end
	local root = g.Instance.new("Folder")
	World.build(root)
	local out = {}
	for _, child in root:GetChildren() do
		table.insert(out, { child.Name, child })
	end
	return out
end
