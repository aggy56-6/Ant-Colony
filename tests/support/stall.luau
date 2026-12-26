-- The player stands in the market and presses the prompt there: opens the stall within reach, as Roblox's own prompt would.
return function(h, env, player)
	local Kiosks = h:shared("Config/Kiosks", env)
	local MARKET = h:shared("Config/Territories", env).MARKET
	local feet = MARKET:PointToObjectSpace(player.Character:GetPivot().Position)
	local nearest, gap = nil, 15
	for _, kiosk in Kiosks.list do
		local away = (feet - kiosk.front.Position)
		local far = math.sqrt(away.X ^ 2 + away.Z ^ 2)
		if far < gap then
			nearest, gap = kiosk.id, far
		end
	end
	local market = h:find("StarterPlayer/StarterPlayerScripts/Client/UI/Market", env)
	nearest = nearest or market.called()
	if nearest then
		market.visit(nearest)
	end
	return nearest
end
