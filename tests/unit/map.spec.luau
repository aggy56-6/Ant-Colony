-- The yard saved into the place: `Map.save()` from Studio's command bar, and what boot does with the result.
local Harness = require("../harness")

local VERSION = 8
local FINGERPRINT = "9959:756827292"

local function setup()
	local h = Harness.new({ world = true })
	local Map = h:find("ServerScriptService/Server/Map", h:env("server"))
	return h, Map, h.services.Workspace
end
local function yards(workspace)
	local list = {}
	for _, child in workspace:GetChildren() do
		if child.Name == "World" then
			table.insert(list, child)
		end
	end
	return list
end

-- One number for every part's place, size, colour and surface, so any change to the yard shows.
local function fingerprint(root)
	local count, sum = 0, 0
	local function mix(value)
		sum = (sum * 31 + math.round(value * 100)) % 2147483647
	end
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			count += 1
			for _, v in { d.CFrame:GetComponents() } do
				mix(v)
			end
			for _, v in { d.Size.X, d.Size.Y, d.Size.Z, d.Color.R, d.Color.G, d.Color.B, d.Transparency } do
				mix(v)
			end
			for _, name in
				{ d.Material.Name, d.Name, if d.ClassName == "Part" then d.TopSurface.Name else "" }
			do
				for i = 1, #name do
					mix(string.byte(name, i))
				end
			end
		end
	end
	return `{count}:{sum}`
end

return {
	["saving puts one yard into the place and renews it"] = function(t)
		local h, Map, workspace = setup()
		h.editing = true
		local own = h:instance("Folder", workspace, "MyTown")
		Map.save()
		Map.save()
		local list = yards(workspace)
		t.eq(#list, 1, "one yard")
		t.ok(
			list[1]:FindFirstChild("Lawn")
				and list[1]:FindFirstChild("Market")
				and list[1]:FindFirstChild("Arrival")
		)
		t.ok(own.Parent == workspace, "the owner's own things stay")

		local Yard = h:shared("Models/World")
		t.eq(list[1]:GetAttribute("Version"), Yard.VERSION)
		local now = fingerprint(list[1])
		t.ok(
			Yard.VERSION == VERSION and now == FINGERPRINT,
			`the yard changed: raise VERSION in Models/World/init.luau, then put both here ({Yard.VERSION}, "{now}")`
		)
	end,
	["saving does nothing while playing"] = function(t)
		local _, Map, workspace = setup()
		Map.save()
		t.eq(#yards(workspace), 0)
	end,
	["a saved yard is used as it is, also an old one"] = function(t)
		local h, _, workspace = setup()
		local saved = h:instance("Folder", workspace, "World")
		saved:SetAttribute("Version", 0)
		h:find("ServerScriptService/Server/Services/WorldService", h:env("server")).Init()
		t.eq(#yards(workspace), 1)
		t.ok(yards(workspace)[1] == saved)
		-- only the mound of the challenge, the well, what makes the home mounds solid and the pass booth are added, for
		-- yards saved before there were any
		t.eq(#saved:GetChildren(), 4)
		local booth = t.ok(saved:FindFirstChild("Passes"))
		t.ok(booth:FindFirstChild("Mantis") and booth.Stall_passes:FindFirstChild("ProximityPrompt"))
		local Territories = h:shared("Config/Territories")
		t.near((saved.Mound:GetPivot().Position - Territories.MOUND.Position).Magnitude, 0, 1e-3)
	end,
	["a yard saved with the old market gets the bowl, and keeps what was added by hand"] = function(t)
		local h, Map, workspace = setup()
		h.editing = true
		Map.save()
		h.editing = false
		local saved = yards(workspace)[1]
		saved:SetAttribute("Version", 7)
		local old = { saved.Market, saved.Well, saved.Passes }
		local mound, lawn = saved.Mound, saved.Lawn
		-- how it stood then, with a statue put into the market and one beside it
		old[3]:PivotTo(old[3]:GetPivot() + h:env("server").genv.Vector3.new(40, 0, 0))
		h:instance("Model", saved.Market, "Statue")
		h:instance("Model", saved, "Banner")
		local count = #saved:GetChildren()
		h:find("ServerScriptService/Server/Services/WorldService", h:env("server")).Init()
		for _, model in old do
			t.eq(model.Parent, nil, model.Name .. " is built anew")
		end
		t.eq(#saved:GetChildren(), count + 1, "one of each, and the statue")
		t.ok(saved:FindFirstChild("Statue") and saved:FindFirstChild("Banner"))
		t.ok(saved.Mound == mound and saved.Lawn == lawn, "nothing else is touched")
		local Kiosks, Territories = h:shared("Config/Kiosks"), h:shared("Config/Territories")
		for name, spot in { Passes = Kiosks.SPOTS.booth, Well = Kiosks.SPOTS.well } do
			t.near(
				(saved[name]:GetPivot().Position - (Territories.MARKET * spot).Position).Magnitude,
				0,
				1e-3
			)
		end
		t.near(
			(saved.Market.Stall_shop.Position - Kiosks.place(Kiosks.byId.shop)).Magnitude,
			6.4,
			0.1,
			"the prompt is where the config says"
		)
		-- one that is up to date is left as it is, whatever was moved in it
		saved:SetAttribute("Version", h:shared("Models/World").VERSION)
		local market = saved.Market
		h:find("ServerScriptService/Server/Services/WorldService", h:env("server")).Init()
		t.ok(saved.Market == market)
	end,
	["tall grass goes from around the well in a saved yard, and only that"] = function(t)
		local h, _, workspace = setup()
		local saved = h:instance("Folder", workspace, "World")
		local Props, Territories = h:shared("Models/World/Props"), h:shared("Config/Territories")
		local market = h:instance("Model", saved, "Market")
		local function blade(name, x, z, tall)
			local part = Props.blade(
				market,
				Territories.MARKET * h:env("server").genv.CFrame.new(x, 0, z),
				tall,
				3,
				0.2,
				Props.GRASS[1]
			)
			part.Name = name
		end
		blade("Near", -66, -118, 24)
		blade("Low", -66, -118, 2)
		blade("Far", 126, -20, 24)
		h:runScripts("server")
		t.eq(market:FindFirstChild("Near"), nil)
		t.ok(market:FindFirstChild("Low") and market:FindFirstChild("Far"))
	end,
	["home mounds are solid from every side, also in a saved yard, and only they"] = function(t)
		local h, _, workspace = setup()
		local saved = h:instance("Folder", workspace, "World")
		h:find("ServerScriptService/Server/Services/WorldService", h:env("server")).Init()
		local Layout = h:shared("Models/World/Layout")
		local CF = h:env("server").genv.CFrame
		local function solid(slot, x, y, z)
			local at = (Layout.mound(slot) * CF.new(x, y, z)).Position
			for _, part in saved.SolidMounds:GetChildren() do
				t.ok(part.Anchored and part.CanCollide and part.Transparency == 1 and not part.CanQuery)
				local p = part.CFrame:PointToObjectSpace(at)
				local half = part.Size / 2
				if math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z then
					return true
				end
			end
			return false
		end
		for slot = 1, h:shared("Config/Game").MAX_PLAYERS do
			for _, at in { { 39, 0 }, { -39, 0 }, { 0, 39 }, { 0, -44 }, { 26, 26 }, { -26, -26 }, { 0, 0 } } do
				t.ok(solid(slot, at[1], 3, at[2]), `mound {slot} at {at[1]}, {at[2]}`)
			end
			t.ok(solid(slot, 0, 30, 0), "up to its top")
			t.ok(not solid(slot, 0, 3, -47), "the base itself stays free")
			t.ok(not solid(slot, 42, 3, 0) and not solid(slot, 36, 3, 36), "and so does the way round it")
		end
	end,
	["a saved yard that has its mound, its well and its booth keeps them"] = function(t)
		local h, _, workspace = setup()
		local saved = h:instance("Folder", workspace, "World")
		h:instance("Model", saved, "Mound")
		h:instance("Model", saved, "Well")
		h:instance("Model", saved, "SolidMounds")
		h:instance("Model", saved, "Passes")
		h:find("ServerScriptService/Server/Services/WorldService", h:env("server")).Init()
		t.eq(#saved:GetChildren(), 4)
		t.eq(#saved.Mound:GetChildren(), 0)
	end,
	["a place without a yard gets one at boot"] = function(t)
		local h, _, workspace = setup()
		h:find("ServerScriptService/Server/Services/WorldService", h:env("server")).Init()
		t.eq(#yards(workspace), 1)
		t.ok(yards(workspace)[1]:FindFirstChild("Fence"))
	end,
}
