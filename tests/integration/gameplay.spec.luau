local roblox = require("@lune/roblox")
local Harness = require("../harness")
local V, C, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum

local function boot()
	local h = Harness.new()
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Digger", 42)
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
		Placement = client("Controllers/PlacementController"),
		Renderer = client("Controllers/BuildingRenderer"),
		Camera = client("Controllers/CameraController"),
		Input = client("Controllers/InputController"),
		colony = h:serverModule("Services/ColonyService").get(p),
		plot = h:shared("Config/Territories", env).plotCFrame(1),
		camera = h:service("Workspace").CurrentCamera,
		sent = {},
		toasts = {},
	}
	-- count what actually reaches the server
	for _, name in { "Place", "Move", "BuyLand", "Collect" } do
		local remote = h:service("ReplicatedStorage").Remotes[name]
		local handler = remote._props.OnServerInvoke
		w.sent[name] = 0
		remote._props.OnServerInvoke = function(...)
			w.sent[name] += 1
			return handler(...)
		end
	end
	w.Bridge.toast:Connect(function(_, text)
		table.insert(w.toasts, text)
	end)
	-- point the camera, and so the harness's pointer ray, straight down at a tile
	function w.aim(x, z)
		local at = (w.plot * C.new(x * 2 - 96, 0, z * 2 - 96)).Position
		w.camera.CFrame = C.lookAt(at + V.new(0, 60, 0.01), at)
		h:advance(0.1)
	end
	function w.click()
		local input = h:input(Enum.UserInputType.MouseButton1, "Begin")
		h:input(Enum.UserInputType.MouseButton1, "End", nil, input)
		h:advance(0.1)
	end
	function w.count()
		local world = 0
		for _, child in h:service("Workspace"):GetChildren() do
			if child.Name ~= "Units" then -- soldiers keep hatching meanwhile
				world += 1 + #child:GetDescendants()
			end
		end
		return world, #p.PlayerGui:GetDescendants()
	end
	return w
end

local function size(map)
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

return {
	["place: ghost follows, sends once per copy, shows the building, then ends"] = function(t)
		local w = boot()
		local h, State = w.h, w.State
		w.Bridge.place:Fire("crumb_pile")
		h:advance(0.1)
		t.eq(w.Placement.mode(), "place")
		t.ok(h:service("Workspace"):FindFirstChild("Ghost"), "ghost")
		w.aim(28, 4)
		h:input(Enum.KeyCode.R, "Begin")
		h:advance(0.1)
		w.click()
		t.eq(w.sent.Place, 1)
		h:advance(0.5)
		t.eq(State.me.inventory.crumb_pile, 1)
		t.eq(w.Placement.mode(), "place", "one copy left")
		local placed
		for uid, b in State.me.buildings do
			if b.id == "crumb_pile" then
				placed = uid
				t.eq({ b.x, b.z, b.rot }, { 26, 2, 1 })
			end
		end
		t.ok(w.Renderer.modelOf(placed), "dig site is drawn")
		-- same spot again is refused locally
		w.click()
		t.eq(w.sent.Place, 1)
		t.eq(w.toasts[#w.toasts], "Crumb Pile is in the way. This is the nearest free spot!")
		w.aim(33, 4)
		w.click()
		h:advance(0.5)
		t.eq(w.sent.Place, 2)
		t.eq(w.Placement.mode(), nil)
		t.eq(h:service("Workspace"):FindFirstChild("Ghost"), nil)
		-- the dig finishes and the finished model replaces the site
		h:advance(20)
		t.eq(State.me.buildings[placed].built, true)
		t.eq(w.Renderer.modelOf(placed).Name, "crumb_pile")
		h:assertClean()
	end,
	["place: off the land never sends, a server refusal cleans up"] = function(t)
		local w = boot()
		w.Bridge.place:Fire("crumb_pile")
		w.aim(90, 90)
		w.click()
		t.eq(w.sent.Place, 0)
		t.eq(w.toasts[#w.toasts], "That's outside your land. Press G to buy more!")
		w.h:advance(1)
		-- the server changes its mind between the ghost and the click
		w.aim(28, 4)
		w.h:service("ReplicatedStorage").Remotes.Place._props.OnServerInvoke = function()
			return false, "Slow down!"
		end
		w.click()
		w.h:advance(0.2)
		t.eq(w.toasts[#w.toasts], "Slow down!")
		t.eq(w.Placement.mode(), "place", "copies remain")
		t.eq(w.h:service("Workspace"):FindFirstChild("crumb_pile"), nil, "marker removed")
		w.h:advance(1)
		w.Bridge.place:Fire("royal_hive")
		w.h:advance(0.1)
		t.ok(w.toasts[#w.toasts]:find("none left"), "nothing in the stash")
		w.h:assertClean()
	end,
	["touch: dragging moves the ghost, the button places it"] = function(t)
		local w = boot()
		local h = w.h
		h.lastInputType = Enum.UserInputType.Touch
		w.aim(28, 4)
		w.Bridge.place:Fire("crumb_pile")
		h:advance(0.1)
		-- the view is from above, so the finger points where these say
		local Pointer = w.client("World/Pointer")
		local function under(x, z)
			local at = (w.plot * C.new(x * 2 - 96, 0, z * 2 - 96)).Position
			Pointer.rayAt = function()
				return { Origin = at + V.new(0, 60, 0), Direction = V.new(0, -1, 0) }
			end
		end
		under(28, 4)
		local finger = h:input(Enum.UserInputType.Touch, "Begin", V.new(900, 500, 0))
		under(33, 8)
		h:input(Enum.UserInputType.Touch, "Change", V.new(950, 520, 0), finger)
		h:input(Enum.UserInputType.Touch, "End", V.new(950, 520, 0), finger)
		h:advance(0.1)
		t.eq(w.sent.Place, 0)
		local bar = w.player.PlayerGui:FindFirstChild("ContextBar")
		local button
		for _, d in bar:GetDescendants() do
			if d:IsA("TextLabel") and d.Text == "Place" then
				button = d:FindFirstAncestorWhichIsA("TextButton")
			end
		end
		h:fire(button, "Activated")
		h:advance(0.5)
		t.eq(w.sent.Place, 1)
		local found
		for _, b in w.State.me.buildings do
			found = found or (b.id == "crumb_pile" and b.x == 31 and b.z == 6)
		end
		t.ok(found, "placed where the finger left it")
		h:assertClean()
	end,
	["move: hides the original, keeps it on cancel, moves it on confirm"] = function(t)
		local w = boot()
		local h = w.h
		w.aim(41, 17)
		h:advance(1)
		t.eq(w.Renderer.pick(w.camera:ViewportPointToRay(0, 0)), "1")
		local model = t.ok(w.Renderer.modelOf("1"))
		w.Bridge.move:Fire("1")
		h:advance(0.1)
		t.eq(model.Parent, nil)
		h:input(Enum.KeyCode.Q, "Begin")
		h:advance(0.1)
		t.eq(w.Placement.mode(), nil)
		t.ok(model.Parent, "back after cancelling")
		w.Bridge.move:Fire("1")
		w.aim(30, 26)
		w.click()
		h:advance(0.5)
		t.eq(w.sent.Move, 1)
		local b = w.State.me.buildings["1"]
		t.eq({ b.x, b.z }, { 28, 24 })
		t.ok(model.Parent)
		t.near(
			(model:GetPivot().Position - (w.plot * C.new(30 * 2 - 96, 0, 26 * 2 - 96)).Position).Magnitude,
			0,
			0.01
		)
		h:assertClean()
	end,
	["land: taps offer a price only for chunks that touch the mound"] = function(t)
		local w = boot()
		local offered = {}
		local base = w.h:shared("Config/Game").LAND_BASE_COST
		w.Bridge.landTapped:Connect(function(...)
			table.insert(offered, { ... })
		end)
		-- the view is from above there, and goes back to it with the next frame
		local function pick(x, z)
			local at = (w.plot * C.new(x * 2 - 96, 0, z * 2 - 96)).Position
			w.camera.CFrame = C.lookAt(at + V.new(0, 60, 0.01), at)
			w.click()
		end
		w.Bridge.buyLand:Fire()
		pick(4, 60)
		t.eq(#offered, 0)
		pick(12, 4)
		t.eq(offered, { { 1, 0, base } })
		w.colony:give("sugar", 5000)
		w.h:advance(0.3)
		t.eq(w.h:request(w.player, "BuyLand", 1, 0), true)
		w.h:advance(0.3)
		pick(4, 4)
		t.eq(offered[2][1], 0)
		t.ok(offered[2][3] > base, "the next chunk costs more")
		w.h:input(Enum.KeyCode.Escape, "Begin")
		w.h:advance(0.1)
		t.eq(w.Placement.mode(), nil)
		t.eq(w.h:service("Workspace"):FindFirstChild("LandPlates"), nil)
		w.h:assertClean()
	end,
	["hammer and taps select, a removed building deselects"] = function(t)
		local w = boot()
		local picks = {}
		w.Bridge.selected:Connect(function(uid)
			table.insert(picks, uid or "none")
		end)
		w.aim(41, 17)
		w.h:advance(1)
		w.click()
		t.eq(picks, { "1" })
		w.h:input(Enum.KeyCode.Two, "Begin")
		w.h:advance(0.1)
		t.eq(w.Placement.mode(), "hammer")
		w.aim(53, 17)
		t.ok(w.h:service("Workspace"):FindFirstChildOfClass("Highlight"), "hover outline")
		w.click()
		t.eq(picks, { "1", "2" })
		t.eq(w.h:request(w.player, "PickUp", "2"), true)
		w.h:advance(0.5)
		t.eq(picks, { "1", "2", "none" })
		t.eq(w.h:service("Workspace"):FindFirstChildOfClass("Highlight"), nil)
		w.h:assertClean()
	end,
	["move mode says what every building is, and takes it all away again"] = function(t)
		local w = boot()
		local world = w.h:service("Workspace")
		local function tags()
			local n, full = 0, 0
			for _, gui in w.player.PlayerGui:GetChildren() do
				if gui.Name == "BuildingTag" then
					n += 1
					full += if gui:FindFirstChild("Does", true) then 1 else 0
				end
			end
			return n, full
		end
		w.aim(41, 17)
		w.h:advance(1)
		t.eq(tags(), 0)
		for _, key in { Enum.KeyCode.Two, Enum.KeyCode.F } do -- looking around, then with one in the hand
			w.h:input(key, "Begin")
			w.h:advance(0.5)
			local n, full = tags()
			t.ok(n >= 1, "tags")
			t.eq(full, 1, "the one it is about says more")
			t.ok(world:FindFirstChild("RarityTiles"), "in the colours of their rarity")
		end
		t.eq(w.Placement.mode(), "move")
		w.Bridge.cancel:Fire()
		w.h:advance(0.5)
		t.eq(tags(), 0)
		t.eq(world:FindFirstChild("RarityTiles"), nil)
		t.eq(world:FindFirstChild("RarityOutlines"), nil)
		w.h:assertClean()
	end,
	["foragers are emptied by hand: a tap on the panel, or E next to one, never by walking past"] = function(
		t
	)
		local w = boot()
		local h = w.h
		t.eq(h:request(w.player, "Place", "crumb_pile", 36, 4, 0), true)
		h:advance(0.5)
		local uid
		for id, b in w.State.me.buildings do
			uid = if b.id == "crumb_pile" then id else uid
		end
		local at = w.Renderer.view(uid).cframe.Position + V.new(0, 3, 0)
		local function stand(where)
			w.player.Character:PivotTo(C.new(where))
			h:advance(0.5) -- the camera turns after a teleport
			w.camera.CFrame = C.lookAt(at + V.new(0, 60, 0.01), at)
		end
		stand(at + V.new(200, 0, 0))
		local function panel()
			return w.player.PlayerGui:FindFirstChild("ForagerPanel")
		end
		local function press(key)
			h:input(Enum.KeyCode[key], "Begin")
			h:input(Enum.KeyCode[key], "End")
			h:advance(0.5)
		end
		h:advance(80)
		t.eq(panel():FindFirstChild("Title", true).Text, "Crumb Pile")
		t.ok(panel():FindFirstChild("Count", true).Text:find("^%d+/%d+$"))
		local filled = panel():FindFirstChild("Fill", true).Size.X.Scale
		t.ok(filled > 0.05 and filled < 1)
		t.eq(panel():FindFirstChild("Key", true).Visible, false)
		press("E")
		t.eq(w.sent.Collect, 0, "out of reach")

		stand(at)
		h:advance(3)
		t.eq(w.sent.Collect, 0, "walking past takes nothing")
		t.eq(panel():FindFirstChild("Key", true).Visible, true)
		w.Bridge.open:Fire("shop")
		h:advance(1)
		press("E")
		t.eq(w.sent.Collect, 0, "not behind a window")
		w.Bridge.open:Fire(nil)
		h:advance(1)
		local flying = 0
		h:service("GuiService").ReducedMotionEnabled = false
		h:input(Enum.KeyCode.E, "Begin")
		h:input(Enum.KeyCode.E, "End")
		h:advance(0.4)
		for _, child in w.camera:GetChildren() do
			flying += if child.Name == "m:crumbs" then 1 else 0
		end
		t.eq(w.sent.Collect, 1)
		t.ok(flying >= 3, `{flying} crumbs in the air`)
		h:advance(2)
		t.eq(w.camera:FindFirstChild("m:crumbs"), nil, "all arrived")
		t.ok(w.State.me.materials.crumbs > 10)

		h:advance(10)
		h:fire(panel():FindFirstChild("Collect", true), "Activated")
		h:advance(0.5)
		t.eq(w.sent.Collect, 2, "a tap on the panel")
		h:assertClean()
	end,
	["overhead view: freezes the avatar, reports territories, restores everything"] = function(t)
		local w = boot()
		local h = w.h
		local root = w.player.Character.HumanoidRootPart
		local before = w.camera.CFrame
		local kind = w.camera.CameraType
		local tapped
		w.Bridge.territoryTapped:Connect(function(id)
			tapped = id
		end)
		w.Bridge.warCamera:Fire(true)
		h:advance(1)
		t.eq(root.Anchored, true)
		t.eq(w.camera.CameraType, Enum.CameraType.Scriptable)
		h:input(Enum.KeyCode.W, "Begin")
		h:advance(60)
		h:input(Enum.KeyCode.W, "End")
		local p = w.camera.CFrame.Position
		t.ok(V.new(p.X, 0, p.Z).Magnitude < 1100, "bounded to the yard")
		h:input(Enum.KeyCode.S, "Begin")
		for _ = 1, 400 do
			h:advance(0.05)
			local focus = w.camera.CFrame.Position
				+ w.camera.CFrame.LookVector
					* (w.camera.CFrame.Position.Y / -w.camera.CFrame.LookVector.Y)
			if focus.Magnitude < 20 then
				break
			end
		end
		h:input(Enum.KeyCode.S, "End")
		w.click()
		t.eq(tapped, "picnic")
		h:input(Enum.KeyCode.Q, "Begin")
		h:advance(1)
		t.eq(root.Anchored, false)
		t.eq(w.camera.CameraType, kind)
		t.near((w.camera.CFrame.Position - before.Position).Magnitude, 0, 0.01)
		w.Bridge.open:Fire(nil) -- the tapped place opened the War Room, which binds its own keys
		h:advance(0.5)
		t.eq(#h.actions, #w.Input.BINDINGS)
		h:assertClean()
	end,
	["the camera turns to the way the avatar faces after a spawn or a teleport, not while walking"] = function(
		t
	)
		local w = boot()
		local h = w.h
		local body = w.player.Character
		h:advance(0.1)
		local far = C.new(300, 3, 300) * C.Angles(0, 1.2, 0)
		body:PivotTo(far)
		h:advance(0.1)
		local look, want = w.camera.CFrame.LookVector, far.LookVector
		local flat = V.new(look.X, 0, look.Z).Unit
		t.near((flat - V.new(want.X, 0, want.Z).Unit).Magnitude, 0, 0.01)
		t.ok(look.Y < 0, "slightly down")
		w.aim(28, 4)
		local before = w.camera.CFrame
		body:PivotTo(far * C.new(0, 0, -3))
		h:advance(0.1)
		t.near((w.camera.CFrame.Position - before.Position).Magnitude, 0, 0.01, "a step leaves it alone")
		h:assertClean()
	end,
	["a gamepad in a menu does not also press the game's keys"] = function(t)
		local w = boot()
		local h = w.h
		local opened = 0
		w.Bridge.open:Connect(function(name)
			opened += if name then 1 else 0
		end)
		local pad
		for _, b in w.Input.BINDINGS do
			pad = pad or (b.pad and b.action ~= "" and b)
		end
		t.ok(pad)
		local GuiService = h:service("GuiService")
		local target = w.player.PlayerGui:FindFirstChildWhichIsA("TextButton", true)
		GuiService.SelectedObject = target
		for _, b in w.Input.BINDINGS do
			if b.pad then
				h:input(b.pad, "Begin")
				h:input(b.pad, "End")
			end
		end
		h:advance(0.3)
		t.eq(opened, 0)
		h:assertClean()
	end,
	["hotbar pins place, typing is ignored"] = function(t)
		local w = boot()
		t.eq(w.h:request(w.player, "SetSetting", "pin4", "crumb_pile"), true)
		w.h:advance(0.3)
		w.h:input(Enum.KeyCode.Four, "Begin")
		w.h:advance(0.1)
		t.eq(w.Placement.mode(), "place")
		local opened
		w.Bridge.open:Connect(function(name)
			opened = name
		end)
		w.h:input(Enum.KeyCode.B, "Begin")
		w.h:advance(0.5)
		t.eq(w.Placement.mode(), nil, "going to the shop leaves placement")
		t.eq(opened, nil, "and opens nothing yet")
		local Kiosks = w.h:shared("Config/Kiosks")
		local middle = (w.h:shared("Config/Territories").MARKET * Kiosks.MIDDLE).Position
		t.ok((w.player.Character:GetPivot().Position - middle).Magnitude < 20)
		w.h:assertClean()
	end,
	["nothing leaks over 20 rounds, and a plot is cleared when its owner leaves"] = function(t)
		local w = boot()
		local h = w.h
		local other = h:join("Neighbour", 43)
		w.aim(41, 17)
		h:advance(2)
		local world, gui = w.count()
		local actions = #h.actions
		for _ = 1, 20 do
			w.Bridge.place:Fire("crumb_pile")
			h:advance(0.05)
			w.Bridge.move:Fire("1")
			h:advance(0.05)
			w.Bridge.buyLand:Fire()
			h:advance(0.05)
			w.Bridge.hammer:Fire(true)
			h:advance(0.05)
			w.Bridge.cancel:Fire()
			w.Bridge.warCamera:Fire(true)
			h:advance(0.1)
			w.Bridge.warCamera:Fire(false)
			h:advance(0.7)
		end
		w.aim(41, 17)
		h:advance(2)
		local world2, gui2 = w.count()
		t.eq(world2, world, "world instances")
		t.eq(gui2, gui, "gui instances")
		t.eq(#h.actions, actions)
		local plots = h:service("Workspace").Plots
		t.ok(size(w.State.world.plots["2"].buildings) > 0)
		h:leave(other)
		h:advance(0.5)
		for _, child in plots.Plot2:GetChildren() do
			t.eq(#child:GetChildren(), 0, child.Name)
		end
		h:assertClean()
	end,
}
