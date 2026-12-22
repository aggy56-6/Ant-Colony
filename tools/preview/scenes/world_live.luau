-- The yard mid-game: flags, capture rings, a shield and termite camps drawn by the real client views.
return function(h, env)
	local g = env.genv
	local World = h:find("ReplicatedStorage/Shared/Models/World", env)
	local Territories = h:find("ReplicatedStorage/Shared/Config/Territories", env)
	local View = h:find("StarterPlayer/StarterPlayerScripts/Client/World/TerritoryView", env)
	local outpost = h:find("ReplicatedStorage/Shared/Models/World/Outpost", env)(26)
	local root = g.Instance.new("Folder")
	World.build(root)
	local emblems = { "mandible", "leaf", "drop", "crown", "sun", "moon" }
	local plots = {}
	for i = 1, 6 do
		plots[tostring(i)] = {
			owner = tostring(i),
			ownerName = "P" .. i,
			color = i,
			emblem = emblems[i],
			land = {},
			buildings = {},
		}
	end
	local pubs = {
		picnic = { owner = "2", progress = 1 },
		stump_1 = { owner = "1", capturer = "6", progress = 0.6 },
		stump_4 = { owner = "4", progress = 1 },
		pebble_1 = { owner = "1", progress = 1 },
		twig_1 = { owner = "1", progress = 1, protectedUntil = 1e12 },
		flower_1 = { owner = "2", progress = 1 },
		dew_1 = { capturer = "2", progress = 0.4 },
	}
	for _, def in Territories.list do
		local view = View.new(def, root, function() end)
		local pub = pubs[def.id] or { progress = 0 }
		pub.contested, pub.defenders = false, 0
		view.update(pub, plots, 0)
	end
	outpost:PivotTo(g.CFrame.new(World.Layout.polar(75, 345)))
	outpost.Parent = root
	return { { "live", root } }
end
