-- Close-ups of the ten emblems on a plain board.
return function(h, env)
	local g, shared = env.genv, "ReplicatedStorage/Shared/"
	local Kit = h:find(shared .. "Models/Kit", env)
	local Emblems = h:find(shared .. "Models/Emblems", env)
	local Palette = h:find(shared .. "Config/Palette", env)
	local items = {}
	for i, id in Palette.emblems do
		local m = Kit.model(id)
		Kit.block(m, g.CFrame.new(0, 3, 0.4), g.Vector3.new(6, 6, 0.4), { color = Palette.colony[i] })
		Emblems.build(m, id, g.CFrame.new(0, 3, 0), 5, Kit.rgb(255, 248, 230))
		table.insert(items, { id, m })
	end
	return items
end
