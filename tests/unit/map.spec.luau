-- The yard saved into the place: `Map.save()` from Studio's command bar, and what boot does with the result.
local Harness = require("../harness")

local VERSION = 7
local FINGERPRINT = "9928:1755273058"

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
		-- only the mound of the challenge, the well and the pass booth are added, for yards saved before there were any
		t.eq(#saved:GetChildren(), 3)
		local booth = t.ok(saved:FindFirstChild("Passes"))
		t.ok(booth:FindFirstChild("Mantis") and booth.Stall_passes:FindFirstChild("ProximityPrompt"))
		local Territories = h:shared("Config/Territories")
		t.near((saved.Mound:GetPivot().Position - Territories.MOUND.Position).Magnitude, 0, 1e-3)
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
		blade("Near", -62, -52, 24)
		blade("Low", -62, -52, 2)
		blade("Far", 126, -20, 24)
		h:runScripts("server")
		t.eq(market:FindFirstChild("Near"), nil)
		t.ok(market:FindFirstChild("Low") and market:FindFirstChild("Far"))
	end,
	["a saved yard that has its mound, its well and its booth keeps them"] = function(t)
		local h, _, workspace = setup()
		local saved = h:instance("Folder", workspace, "World")
		h:instance("Model", saved, "Mound")
		h:instance("Model", saved, "Well")
		h:instance("Model", saved, "Passes")
		h:find("ServerScriptService/Server/Services/WorldService", h:env("server")).Init()
		t.eq(#saved:GetChildren(), 3)
		t.eq(#saved.Mound:GetChildren(), 0)
	end,
	["a place without a yard gets one at boot"] = function(t)
		local h, _, workspace = setup()
		h:find("ServerScriptService/Server/Services/WorldService", h:env("server")).Init()
		t.eq(#yards(workspace), 1)
		t.ok(yards(workspace)[1]:FindFirstChild("Fence"))
	end,
}
