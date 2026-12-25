-- The wishing well alone, or with `market` the stalls around it.
-- lune run tools/preview/export .out/x.json well [market]
return function(h, env, what)
	local g = env.genv
	local World = h:find("ReplicatedStorage/Shared/Models/World", env)
	local folder = g.Instance.new("Folder")
	World.well(folder)
	local SPOT = h:find("ReplicatedStorage/Shared/Config/Well", env).SPOT
	folder.Well:PivotTo(if what == "market" then SPOT else g.CFrame.new())
	if what == "market" then
		local market = World.market()
		market:PivotTo(g.CFrame.new())
		market.Parent = folder
	end
	return { { "well", folder } }
end
