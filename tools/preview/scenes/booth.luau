-- The pass booth: alone, or with `market` in its place among the stalls.
-- lune run tools/preview/export .out/x.json booth [market]
return function(h, env, what)
	local g = env.genv
	local World = h:find("ReplicatedStorage/Shared/Models/World", env)
	local folder = g.Instance.new("Folder")
	World.booth(folder)
	if what ~= "market" then
		folder.Passes:PivotTo(g.CFrame.new())
		return { { "booth", folder } }
	end
	-- in the market's frame, visitors at -Z
	local MARKET = h:find("ReplicatedStorage/Shared/Config/Territories", env).MARKET
	World.well(folder)
	World.mound(folder)
	local market = World.market()
	market:PivotTo(MARKET)
	market.Parent = folder
	for _, model in folder:GetChildren() do
		model:PivotTo(MARKET:ToObjectSpace(model:GetPivot()))
	end
	return { { "market", folder } }
end
