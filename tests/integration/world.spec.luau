local roblox = require("@lune/roblox")
local Harness = require("../harness")
local C = roblox.CFrame

local function boot(options)
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Watcher", 42)
	h:advance(0.5)
	h:settle(p)
	h:runScripts("client", p)
	h:advance(1)
	local env = h:env("client", p)
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	local w = {
		h = h,
		player = p,
		env = env,
		client = client,
		State = client("State"),
		Bridge = client("Bridge"),
		Renderer = client("Controllers/TerritoryRenderer"),
		World = h:serverModule("World"),
		workspace = h:service("Workspace"),
		tapped = {},
	}
	w.Bridge.territoryTapped:Connect(function(id)
		table.insert(w.tapped, id)
	end)
	-- replaces a territory's public state, as TerritoryService would
	function w.pub(id, value)
		w.World.set({ "territories", id }, value)
		h:advance(0.3)
	end
	function w.folder(id)
		return w.workspace.Territories[id]
	end
	return w
end

local function named(folder, name)
	local list = {}
	for _, d in folder:GetDescendants() do
		if d.Name == name then
			table.insert(list, d)
		end
	end
	return list
end

return {
	["flag goals follow the server's flag height"] = function(t)
		local w = boot()
		local goal = w.client("World/TerritoryView").goal
		local Territories = w.h:shared("Config/Territories", w.env)
		local stump, home = Territories.byId.stump_1, Territories.byId.home_1
		local plots =
			{ ["1"] = { owner = "7", land = {}, buildings = {} }, ["2"] = { land = {}, buildings = {} } }
		local function check(def, pub, flag, raised, fill)
			pub.contested, pub.defenders = false, 0
			local g = goal(def, pub, plots)
			t.eq(g.flag, flag, "flag")
			t.near(g.raised, raised, 1e-6, "raised")
			t.near(g.fill, fill, 1e-6, "fill")
		end
		check(stump, { progress = 0 }, nil, 0, 0)
		check(stump, { progress = 0.25, capturer = "8" }, "8", 0.25, 0.25)
		check(stump, { progress = 1, owner = "8" }, "8", 1, 0)
		check(stump, { progress = 0.7, owner = "8", capturer = "9" }, "8", 0.7, 0.3)
		-- at home the resident's flag has to come down before the raider's goes up
		check(home, { progress = 0 }, "7", 1, 0)
		check(home, { progress = 0.25, capturer = "8" }, "7", 0.5, 0.25)
		check(home, { progress = 0.75, capturer = "8" }, "8", 0.5, 0.75)
		check(home, { progress = 1, owner = "8" }, "8", 1, 0)
		check(home, { progress = 0.4, owner = "8", capturer = "7" }, "8", 0.4, 0.6)
		-- nobody lives there
		check(Territories.byId.home_2, { progress = 0 }, nil, 0, 0)
	end,
	["a capture is drawn from first claim to release"] = function(t)
		local w = boot()
		local view = w.Renderer.view("stump_2")
		local function cloth()
			return #named(w.folder("stump_2"), "Cloth")
		end
		t.eq(cloth(), 0, "bare pole while neutral")
		t.eq(#named(w.folder("stump_2"), "Ring"), 0)
		w.pub("stump_2", { progress = 0.5, capturer = "42", contested = true, defenders = 0 })
		w.h:advance(2)
		t.ok(cloth() > 0, "claimant's cloth is up")
		t.near(view.raised(), 0.5, 0.02)
		local ring = named(w.folder("stump_2"), "Ring")
		t.eq(#ring, 24)
		t.ok(ring[1].Color ~= ring[24].Color, "half the ring is filled")
		w.pub(
			"stump_2",
			{ progress = 1, owner = "42", contested = false, defenders = 0, protectedUntil = 1e12 }
		)
		w.h:advance(2)
		t.near(view.raised(), 1, 0.01)
		t.eq(#named(w.folder("stump_2"), "Shield"), 1)
		w.pub("stump_2", { progress = 0, contested = false, defenders = 0 })
		t.ok(cloth() > 0 and view.raised() < 1, "the old flag slides down first")
		w.h:advance(2)
		t.eq(cloth(), 0)
		t.eq(#named(w.folder("stump_2"), "Ring"), 0)
		t.eq(#named(w.folder("stump_2"), "Shield"), 0)
		w.h:assertClean()
	end,
	["signs say who holds it and what it gives"] = function(t)
		local w = boot()
		local Label = w.client("World/TerritoryLabel")
		local view = w.client("World/TerritoryView")
		local Territories = w.h:shared("Config/Territories", w.env)
		local function text(id, pub)
			local plots = w.State.world.plots
			return Label.describe(id, pub, view.goal(Territories.byId[id], pub, plots), plots, 100)
		end
		local s = text("flower_1", { progress = 1, owner = "42", contested = false, defenders = 0 })
		t.eq(s.title, "Poppy Lab")
		t.eq(s.holder, "Yours")
		t.eq(s.gives, "+40 workers  +20% sales  +5% research")
		s = text("twig_3", { progress = 0, contested = false, defenders = 2 })
		t.eq(s.holder, "2 guards")
		local closed = { progress = 0, contested = false, defenders = 0, protectedUntil = 165 }
		t.eq(text("twig_2", closed).gives, "New here: safe for 2 min")
		t.eq(text("twig_1", closed).gives, "+10 workers  +5% sales", "their own to take: not safe from them")
		closed.owner = "42"
		t.eq(text("twig_1", closed).gives, "New here: safe for 2 min", "once it is theirs")
		t.eq(
			text("home_4", { progress = 0, contested = false, defenders = 0 }),
			nil,
			"empty plots stay quiet"
		)
		t.ok(text("home_1", { progress = 0, contested = false, defenders = 0 }).title:find("Watcher"))
	end,
	["tapping a flag, a sign or a termite camp picks it"] = function(t)
		local w = boot()
		local detector = named(w.folder("dew_3"), "ClickDetector")[1]
		w.h:fire(detector, "MouseClick", w.player)
		t.eq(w.tapped, { "dew_3" })
		local sign = w.player.PlayerGui:FindFirstChild("TerritorySign")
		w.h:fire(sign.Pick, "Activated")
		t.eq(#w.tapped, 2)
		-- overhead, the ground tap is PlacementController's, and must not count twice
		w.Bridge.warCamera:Fire(true)
		w.h:advance(1)
		w.h:fire(detector, "MouseClick", w.player)
		t.eq(#w.tapped, 2)
		w.Bridge.warCamera:Fire(false)
		w.h:advance(1)

		w.World.set({ "event", "outposts" }, {
			outpost_1 = { name = "Termite Outpost", x = 200, z = -250, radius = 26, defenders = 6 },
		})
		w.h:advance(2)
		local camp = t.ok(w.workspace.Territories:FindFirstChild("Outpost"), "camp is drawn")
		t.near(camp:GetPivot().Position.Y, 0, 0.01, "risen")
		w.h:fire(named(camp, "ClickDetector")[1], "MouseClick", w.player)
		t.eq(w.tapped[3], "outpost_1")
		w.World.set({ "event", "outposts", "outpost_1" }, nil)
		w.h:advance(2)
		t.eq(w.workspace.Territories:FindFirstChild("Outpost"), nil, "gone once broken")
		local signs = 0
		for _, gui in w.player.PlayerGui:GetChildren() do
			signs += if gui.Name == "TerritorySign" then 1 else 0
		end
		t.eq(signs, 37)
		w.h:assertClean()
	end,
	["every event changes the light and gives it back"] = function(t)
		local w = boot()
		local Events = w.h:shared("Config/Events", w.env)
		local Lighting = w.h:service("Lighting")
		local usual = Lighting.ClockTime
		w.World.set({ "event", "endsAt" }, 1e12) -- or EventService would end it at once
		for _, event in Events.list do
			w.World.set({ "event", "id" }, event.id)
			w.h:advance(6.5, 0.5)
			t.ok(Lighting.ClockTime ~= usual, event.id)
			t.eq(Lighting.Atmosphere.Density, w.client("World/Weather").current().density)
		end
		w.World.set({ "event", "id" }, nil)
		w.h:advance(20, 0.5)
		t.near(Lighting.ClockTime, usual, 1e-6)
		t.eq(#named(w.workspace.Ambient, "ParticleEmitter"), 1, "old weather is cleared away")
		t.eq(#w.workspace.Ambient.Butterflies:GetChildren(), 15)
		w.h:assertClean()
	end,
	["night falls with the Night Market, whatever the weather, and day comes back"] = function(t)
		local w = boot()
		local Lighting = w.h:service("Lighting")
		local Weather = w.client("World/Weather")
		local usual, bright = Lighting.ClockTime, Lighting.Brightness
		w.World.set({ "event", "endsAt" }, 1e12)
		w.World.set({ "nightMarket", "open" }, true)
		w.h:advance(10, 0.5)
		t.ok(Lighting.ClockTime > 20, "after dark")
		t.ok(Lighting.Brightness < bright)
		t.eq(Weather.current().particles, "fireflies")
		w.World.set({ "event", "id" }, "rain")
		w.h:advance(10, 0.5)
		t.ok(Lighting.ClockTime > 20, "still night in the rain")
		t.eq(Weather.current().particles, "rain")
		w.World.set({ "event", "id" }, "shower")
		w.h:advance(10, 0.5)
		t.eq(Weather.current().particles, "amber")
		local air = Lighting.Atmosphere.Color
		t.ok(air.R > 0.7 and air.B < 0.2, "amber even at night")
		w.World.set({ "event", "id" }, nil)
		w.h:advance(10, 0.5)
		t.ok(Lighting.ClockTime > 20, "the night comes back")
		w.World.set({ "nightMarket", "open" }, false)
		w.h:advance(20, 0.5)
		t.near(Lighting.ClockTime, usual, 1e-6)
		t.near(Lighting.Brightness, bright, 1e-6)
		w.h:assertClean()
	end,
	["workers stroll near the camera and go home when it leaves"] = function(t)
		local w = boot()
		local Walkers = w.client("World/Walkers")
		local plot = w.h:shared("Config/Territories", w.env).plotCFrame(1)
		local ahead = plot * C.new(0, 40, -120) * C.Angles(0, math.pi, 0)
		w.workspace.CurrentCamera.CFrame = ahead
		w.h:advance(1)
		local folder = w.workspace.Ambient.Walkers
		local housed = Walkers.count(w.State.world.plots["1"].buildings)
		t.ok(housed >= 2)
		t.eq(#folder:GetChildren(), housed)
		-- one of them may be out of view, or stand at a door for a while
		local part, before = nil, {}
		for _, walker in folder:GetChildren() do
			before[walker] = walker:FindFirstChildWhichIsA("BasePart", true).Position
		end
		w.h:advance(8, 0.2)
		for walker, at in before do
			local body = walker:FindFirstChildWhichIsA("BasePart", true)
			part = if (body.Position - at).Magnitude > 0.5 then body else part
		end
		t.ok(part, "they move")
		w.workspace.CurrentCamera.CFrame = ahead * C.Angles(0, math.pi, 0)
		w.h:advance(0.1)
		before = part.Position
		w.h:advance(8, 0.2)
		t.eq(part.Position, before, "nobody poses it behind the camera")
		w.workspace.CurrentCamera.CFrame = ahead
		w.h:advance(1 / 60, 1 / 60)
		t.ok(
			(part.Position - before).Magnitude > 0.1,
			"but it is where it should be in the first frame it shows"
		)
		w.workspace.CurrentCamera.CFrame = C.new(0, 40, 900)
		w.h:advance(1)
		t.eq(#folder:GetChildren(), 0)
		t.eq(Walkers.count({}), 0)
		local crowd = {}
		for i = 1, 200 do
			crowd[tostring(i)] = { id = "egg_chamber", x = 0, z = 0, rot = 0, built = true }
		end
		t.eq(Walkers.count(crowd), 14)
		w.h:assertClean()
	end,
	["walks go round buildings"] = function(t)
		local w = boot()
		local open = w.client("World/Walkers").open
		local boxes = { { x0 = -5, z0 = -5, x1 = 5, z1 = 5 } }
		t.eq(open(-20, 0, 20, 0, boxes), false)
		t.eq(open(-20, 0, 20, 30, boxes), true)
		t.eq(open(-20, 9, 20, 9, boxes), true, "past the side")
		t.eq(open(-20, 0, -8, 0, boxes), true, "stops short")
		t.eq(open(0, -20, 0, 20, boxes), false, "along the other axis")
	end,
	["the real yard: stalls open screens, boards fill, the moth keeps hours"] = function(t)
		local w = boot({ world = true })
		local market = w.workspace.World.Market
		w.World.set({ "nightMarket", "open" }, true)
		w.h:advance(0.5)
		local opened = {}
		w.Bridge.open:Connect(function(screen)
			table.insert(opened, screen or "none")
		end)
		for _, name in { "sell", "nightMarket" } do
			local prompt = market["Stall_" .. name].ProximityPrompt
			w.h:fire(w.h:service("ProximityPromptService"), "PromptTriggered", prompt, w.player)
		end
		t.eq(opened, { "sell", "nightMarket" })

		w.World.set({ "nightMarket", "open" }, false)
		w.World.set({ "market", "prices" }, { crumbs = 1.2 })
		w.World.set({ "leaders" }, {
			a = { name = "Second", sugar = 10, kills = 0, conquered = 0 },
			b = { name = "First", sugar = 99, kills = 1, conquered = 2 },
		})
		w.h:advance(0.5)
		local moth = market.Moth:FindFirstChildWhichIsA("BasePart")
		t.eq(moth.LocalTransparencyModifier, 1)
		t.eq(market.Stall_nightMarket.ProximityPrompt.Enabled, false)
		w.World.set({ "nightMarket", "open" }, true)
		w.h:advance(0.5)
		t.eq(moth.LocalTransparencyModifier, 0)

		local function texts(board)
			local all = {}
			for _, label in named(board, "TextLabel") do
				table.insert(all, label.Text)
			end
			return "|" .. table.concat(all, "|") .. "|"
		end
		local prices = texts(market.PriceBoard)
		t.ok(prices:find("|Crumbs|3.6|+20%|", 1, true), prices)
		t.ok(prices:find("|Heartwood|", 1, true))
		local ranking = texts(market.LeaderBoard)
		t.ok(ranking:find("First", 1, true) < ranking:find("Second", 1, true))
		t.ok(w.workspace.World:FindFirstChildWhichIsA("SpawnLocation"))
		w.h:assertClean()
	end,
	["a yard saved into the place is kept"] = function(t)
		local w = boot()
		local added = w.workspace.World:GetChildren()
		t.eq(#added, 4, "only what older yards lack")
		for _, name in { "Mound", "Well", "SolidMounds", "Passes" } do
			t.ok(w.workspace.World:FindFirstChild(name), name)
		end
	end,
	["six grown colonies stay inside the part budget, nearest in full detail"] = function(t)
		local w = boot({ bots = false }) -- wild ones would dig on in the same plots
		local ids =
			{ "crumb_pile", "soldier_den", "mantis_shrine", "root_tower", "royal_vat", "pinecone_spire" }
		for slot = 1, 6 do
			local plot = { owner = tostring(500 + slot), color = slot, land = {}, buildings = {} }
			for i = 0, 59 do
				plot.buildings[tostring(i)] =
					{ id = ids[i % #ids + 1], x = i % 8 * 8, z = i // 8 * 8, rot = 0, built = true }
			end
			w.World.set({ "plots", tostring(slot) }, plot)
		end
		w.h:advance(20)
		local function parts()
			local n = 0
			for _, d in w.workspace.Plots:GetDescendants() do
				if d:IsA("BasePart") and d:FindFirstAncestorWhichIsA("Model").Name ~= "Land" then
					n += 1
				end
			end
			return n
		end
		local n = parts()
		t.ok(n > 1000 and n <= 4500 * 1.08, n .. " building parts")
		w.h:request(w.player, "SetSetting", "lowDetail", true)
		w.h:advance(15)
		n = parts()
		t.ok(n > 500 and n <= 2200 * 1.08, n .. " building parts in low detail")
		w.h:assertClean()
	end,
	["low detail hides the yard's small decoration, also what streams in later"] = function(t)
		local w = boot({ world = true })
		local yard = w.workspace.World
		w.h:advance(2)
		local function count(hidden: number)
			local fine, solid = 0, 0
			for _, d in yard:GetDescendants() do
				if d:IsA("BasePart") and (d.LocalTransparencyModifier or 0) == hidden then
					if d:FindFirstAncestor("Fine") then
						fine += 1
					elseif not d:FindFirstAncestor("Moth") then
						solid += 1
					end
				end
			end
			return fine, solid
		end
		local shown, solid = count(0)
		t.ok(shown > 1000, shown .. " fine parts shown, " .. count(1) .. " hidden")
		w.h:request(w.player, "SetSetting", "lowDetail", true)
		w.h:advance(2)
		local fineHidden, solidHidden = count(1)
		t.eq(fineHidden, shown)
		t.eq(solidHidden, 0, "nothing solid disappears")
		local part = yard.Scatter.Fine:GetChildren()[1]
		part.LocalTransparencyModifier = 0
		part.Parent = nil
		part.Parent = yard.Scatter.Fine
		t.eq(part.LocalTransparencyModifier, 1, "streamed in later")
		w.h:request(w.player, "SetSetting", "lowDetail", false)
		w.h:advance(2)
		local again, solidAgain = count(0)
		t.eq(again, shown)
		t.eq(solidAgain, solid)
		w.h:assertClean()
	end,
}
