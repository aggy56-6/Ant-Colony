-- Getting more land from wherever a player notices they need it, and the rarity outlines while building.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local V, C, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum

local function boot(new)
	local h = Harness.new()
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Digger", 42)
	h:advance(0.5)
	if not new then
		h:settle(p)
	end
	h:runScripts("client", p)
	h:advance(1)
	local env = h:env("client", p)
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	local w = {
		h = h,
		player = p,
		client = client,
		State = client("State"),
		Bridge = client("Bridge"),
		Placement = client("Controllers/PlacementController"),
		Renderer = client("Controllers/BuildingRenderer"),
		Buildings = h:shared("Config/Buildings", env),
		Rarity = h:shared("Config/Rarity", env),
		colony = h:serverModule("Services/ColonyService").get(p),
		plot = h:shared("Config/Territories", env).plotCFrame(1),
		camera = h:service("Workspace").CurrentCamera,
		world = h:service("Workspace"),
		toasts = {},
		offers = {},
	}
	w.Bridge.toast:Connect(function(_, text)
		table.insert(w.toasts, text)
	end)
	w.Bridge.landTapped:Connect(function(...)
		table.insert(w.offers, { ... })
	end)
	local Game, Grid = h:shared("Config/Game"), h:shared("Logic/Grid")
	function w.at(x, z)
		return (w.plot * C.new(x * Game.TILE - Grid.HALF, 0, z * Game.TILE - Grid.HALF)).Position
	end
	function w.aim(x, z)
		local at = w.at(x, z)
		w.camera.CFrame = C.lookAt(at + V.new(0, 60, 0.01), at)
		h:advance(0.1)
	end
	function w.click()
		local input = h:input(Enum.UserInputType.MouseButton1, "Begin")
		h:input(Enum.UserInputType.MouseButton1, "End", nil, input)
		h:advance(0.1)
	end
	function w.key(code)
		h:input(Enum.KeyCode[code], "Begin")
		h:input(Enum.KeyCode[code], "End")
		h:advance(0.2)
	end
	function w.stand(x, z)
		p.Character:PivotTo(C.new(w.at(x, z) + V.new(0, 3, 0)))
		h:advance(0.6)
	end
	function w.sign()
		return p.PlayerGui:FindFirstChild("LandSign")
	end
	-- adornee -> outline colour of every highlight that is on
	function w.outlined()
		local folder, out, n = w.world:FindFirstChild("RarityOutlines"), {}, 0
		for _, h_ in if folder then folder:GetChildren() else {} do
			if h_.Enabled and h_.Adornee then
				out[h_.Adornee] = h_.OutlineColor
				n += 1
			end
		end
		return out, n
	end
	return w
end

return {
	["the More Land button opens land mode, from far away by going home first"] = function(t)
		local w = boot()
		local button = w.player.PlayerGui.Hud.Root.Hud:FindFirstChild("MoreLand", true)
		t.ok(button)
		w.player.Character:PivotTo(C.new(0, 3, 0))
		w.h:fire(button, "Activated")
		w.h:advance(1)
		t.eq(w.Placement.mode(), "land")
		t.ok((w.player.Character:GetPivot().Position - w.plot.Position).Magnitude < 160, "back home")
		w.h:advance(1)
		t.ok(w.camera.CFrame.LookVector.Y < -0.9, "and sees the land from above there too")
		local tag = w.player.PlayerGui:FindFirstChild("LandTag")
		t.ok(tag:FindFirstChildWhichIsA("TextLabel").Text:find("^Buy%s%d"))
		w.key("Q")
		t.eq(w.Placement.mode(), nil)
		w.h:assertClean()
	end,
	["placing: G goes to land mode and Done picks the same building up again"] = function(t)
		local w = boot()
		w.Bridge.place:Fire("crumb_pile")
		w.h:advance(0.1)
		w.key("G")
		t.eq(w.Placement.mode(), "land")
		t.eq(w.world:FindFirstChild("RarityOutlines"), nil)
		w.key("Q")
		t.eq(w.Placement.mode(), "place")
		t.ok(w.world:FindFirstChild("Ghost"))
		w.key("G")
		w.colony:set({ "inventory", "crumb_pile" }, nil)
		w.h:advance(0.3)
		w.key("Q")
		t.eq(w.Placement.mode(), nil, "none left to place")
		w.h:assertClean()
	end,
	["quick keys move, stash and sell the building under the mouse"] = function(t)
		local w = boot()
		local function put(x, z)
			w.colony:set({ "inventory", "crumb_pile" }, 1)
			t.ok(w.h:request(w.player, "Place", "crumb_pile", x, z, 0))
			w.h:advance(30)
			w.aim(x + 1, z + 1)
			for uid, b in w.colony.data.buildings do
				if b.x == x and b.z == z then
					return uid
				end
			end
			return nil
		end
		local function count()
			return w.colony.data.inventory.crumb_pile or 0
		end
		local uid = put(30, 6)
		t.ok(uid)
		w.key("F")
		t.eq(w.Placement.mode(), "move")
		w.key("Q")
		w.key("C")
		w.h:advance(0.5)
		t.eq(w.colony.data.buildings[uid], nil)
		t.eq(count(), 1)

		uid = put(30, 6)
		w.key("X")
		w.h:advance(0.3)
		t.ok(w.colony.data.buildings[uid], "one press only asks")
		t.ok(w.toasts[#w.toasts]:find("Press X again to lose your Crumb Pile", 1, true), w.toasts[#w.toasts])
		w.h:advance(4)
		w.key("X")
		w.h:advance(0.3)
		t.ok(w.colony.data.buildings[uid], "too late, so it asks again")
		w.key("X")
		w.h:advance(0.5)
		t.eq(w.colony.data.buildings[uid], nil)
		t.eq(count(), 0)

		uid = put(30, 6)
		w.Bridge.open:Fire("shop")
		w.h:advance(0.5)
		w.key("C")
		w.key("X")
		w.key("X")
		w.h:advance(0.5)
		t.ok(w.colony.data.buildings[uid], "not through a window")
		w.h:assertClean()
	end,
	["the merchant buys buildings from the Stash and the plot"] = function(t)
		local w = boot()
		w.colony:set({ "inventory", "crumb_pile" }, 3)
		w.h:advance(0.3)
		w.Bridge.open:Fire("sell", "buildings")
		w.h:advance(1)
		local function button(name)
			for _, d in w.player.PlayerGui.Windows:GetDescendants() do
				if d.Name == name and d.Visible then
					return d
				end
			end
			return nil
		end
		w.h:fire(button("SellAll"), "Activated")
		w.h:advance(0.3)
		t.eq(w.colony.data.inventory.crumb_pile, 3, "asks first")
		for _, d in w.player.PlayerGui.Overlay:GetDescendants() do
			if d:IsA("TextLabel") and d.Text == "Remove" then
				w.h:fire(d:FindFirstAncestorWhichIsA("TextButton"), "Activated")
				break
			end
		end
		w.h:advance(1)
		t.eq(w.colony.data.inventory.crumb_pile, nil)
		w.h:assertClean()
	end,
	["running out of room says how to get more"] = function(t)
		local w = boot()
		w.Bridge.place:Fire("crumb_pile")
		w.aim(4, 90)
		w.click()
		t.ok(w.toasts[#w.toasts]:find("outside your land. Press G to buy more", 1, true), w.toasts[#w.toasts])
		w.key("Q")
		w.aim(48, 12)
		for key in w.colony.data.land do
			w.colony:set({ "land", key }, nil)
		end
		w.h:advance(0.3)
		w.Bridge.place:Fire("crumb_pile")
		w.h:advance(0.1)
		local function shown(text)
			for _, d in w.player.PlayerGui.Overlay:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == text then
					return d
				end
			end
			return nil
		end
		t.ok(shown("No room left!"), "says so at once")
		w.h:fire(shown("More Land"):FindFirstAncestorWhichIsA("TextButton"), "Activated")
		w.h:advance(0.5)
		t.eq(w.Placement.mode(), "land", "and leads to the land")
		t.eq(w.player.PlayerGui.Hud.Enabled, false, "with nothing of the screen over the patches")
		w.key("Q")
		w.h:assertClean()
	end,
	["a spot that is taken says by what, and every patch for sale is in view, on a tall phone too"] = function(
		t
	)
		local w = boot()
		w.colony:set({ "inventory", "crumb_pile" }, 2)
		t.ok(w.h:request(w.player, "Place", "crumb_pile", 30, 6, 0))
		w.h:advance(1)
		w.Bridge.place:Fire("crumb_pile")
		w.aim(31, 7)
		w.click()
		t.ok(w.toasts[#w.toasts]:find("Crumb Pile is in the way", 1, true), w.toasts[#w.toasts])
		t.ok(w.toasts[#w.toasts]:find("This is the nearest free spot", 1, true))
		w.click()
		w.h:advance(1)
		local n = 0
		for _, b in w.colony.data.buildings do
			n += if b.id == "crumb_pile" then 1 else 0
		end
		t.eq(n, 2, "the same press again builds it there")
		for _, size in { roblox.Vector2.new(390, 844), roblox.Vector2.new(812, 375) } do
			w.camera.ViewportSize, w.h.mouse = size, size / 2
			w.Bridge.buyLand:Fire()
			w.h:advance(2)
			local n = 0
			for _, tag in w.player.PlayerGui:GetChildren() do
				if tag.Name == "LandTag" then
					n += 1
					local at = w.camera.CFrame:PointToObjectSpace(tag.Adornee.Position)
					local half = math.tan(math.rad(w.camera.FieldOfView) / 2)
					t.ok(math.abs(at.X / at.Z) / half * size.Y / size.X < 0.95, "left or right of the screen")
					t.ok(math.abs(at.Y / at.Z) / half < 0.95, "above or below the screen")
				end
			end
			t.ok(n > 3, `{n} patches`)
			w.key("Q")
			w.h:advance(1)
		end
		w.h:assertClean()
	end,
	["with a finger a building is placed from above: never on another one, one press to a free spot"] = function(
		t
	)
		local w = boot()
		local own = w.h:service("UserInputService")._props
		own.TouchEnabled, own.MouseEnabled, own.KeyboardEnabled = true, false, false
		local kind = w.camera.CameraType
		w.colony:setSource("test", { { stat = "workers.bonus", op = "add", value = 100 } })
		w.colony:set({ "inventory", "crumb_pile" }, 4)
		t.ok(w.h:request(w.player, "Place", "crumb_pile", 34, 3, 0))
		w.h:advance(1)
		w.Bridge.place:Fire("crumb_pile")
		w.h:advance(2)
		local gui = w.player.PlayerGui
		local function button(text)
			for _, d in gui.ContextBar:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == text then
					return d:FindFirstAncestorWhichIsA("TextButton")
				end
			end
			return nil
		end
		local function placed()
			local n = 0
			for _, b in w.colony.data.buildings do
				n += if b.id == "crumb_pile" then 1 else 0
			end
			return n
		end
		t.eq(w.camera.CameraType, Enum.CameraType.Scriptable)
		t.ok(w.camera.CFrame.LookVector.Y < -0.9, "straight down")
		t.eq(gui.Hud.Enabled, false, "nothing of the screen lies over the land")
		for i = 1, 2 do
			w.h:fire(t.ok(button("Place"), "it starts and goes on where it fits"), "Activated")
			w.h:advance(1)
			t.eq(placed(), i + 1)
		end
		-- a tap on a building that stands there already
		w.client("World/Pointer").rayAt = function()
			return { Origin = w.at(35, 4) + V.new(0, 50, 0), Direction = V.new(0, -1, 0) }
		end
		local finger = w.h:input(Enum.UserInputType.Touch, "Begin", V.new(300, 100, 0))
		w.h:input(Enum.UserInputType.Touch, "End", V.new(300, 100, 0), finger)
		w.h:advance(0.2)
		w.h:fire(t.ok(button("Free spot"), "the button says what helps"), "Activated")
		w.h:advance(1)
		w.h:fire(t.ok(button("Place"), "one press was enough"), "Activated")
		w.h:advance(2)
		t.eq(placed(), 4)
		t.eq(w.Placement.mode(), nil)
		t.eq(w.camera.CameraType, kind, "the usual view is back")
		t.eq(w.player.Character.HumanoidRootPart.Anchored, false)
		t.eq(gui.Hud.Enabled, true)
		w.h:assertClean()
	end,
	["a sign for the nearest patch stands at the edge of the land, and only there"] = function(t)
		local w = boot()
		w.stand(48, 6)
		t.eq(w.sign(), nil, "in the middle")
		w.stand(26, 6) -- owned land starts at tile 24
		t.ok(w.sign())
		t.ok(w.world:FindFirstChild("LandSign"))
		w.h:fire(w.sign():FindFirstChild("BuyLand", true), "Activated")
		w.h:advance(0.1)
		t.eq({ w.offers[1][1], w.offers[1][2], w.offers[1][4] }, { 1, 0, true }, "the sign asks first")
		w.colony:give("sugar", 50000)
		t.ok(w.h:request(w.player, "BuyLand", 1, 0))
		w.stand(26, 1)
		t.eq(w.sign(), nil, "bought, and the next edge is further away")
		w.stand(14, 6)
		t.ok(w.sign())
		w.Bridge.hammer:Fire(true)
		w.h:advance(0.5)
		t.eq(w.sign(), nil, "out of the way in a mode")
		w.key("Q")
		w.h:advance(0.5)
		t.ok(w.sign())
		w.h:assertClean()

		local new = boot(true)
		new.stand(26, 6)
		t.eq(new.sign(), nil, "one thing at a time in the tutorial")
	end,
	["building outlines the nearest buildings in their rarity colour, never too many, and cleans up"] = function(
		t
	)
		local w = boot()
		local ids = { "crumb_pile", "spitter_perch" }
		local n = 0
		for z = 0, 3 do
			for x = 0, 9 do
				n += 1
				local b = {
					id = ids[n % 2 + 1],
					x = 24 + x * 4,
					z = z * 4,
					rot = 0,
					built = true,
					stored = 0,
					lastTick = 0,
					worker = false,
				}
				w.colony:set({ "buildings", tostring(100 + n) }, b)
				w.h:serverModule("World").set(
					{ "plots", w.colony.slot, "buildings", tostring(100 + n) },
					{ id = b.id, x = b.x, z = b.z, rot = 0, built = true }
				)
			end
		end
		w.h:serverModule("Bus").buildingsChanged:Fire(w.colony)
		w.aim(26, 2)
		w.h:advance(4)
		w.Bridge.place:Fire("crumb_pile")
		w.h:advance(0.5)
		local out, count = w.outlined()
		t.eq(count, 28)
		for uid, v in w.Renderer.mine() do
			if out[v.model] then
				t.ok(out[v.model] == w.Rarity.color[v.def.rarity], v.def.id)
			end
		end
		t.ok(out[w.Renderer.view("101").model], "the one under the pointer")
		t.eq(out[w.Renderer.view("140").model], nil, "the furthest")
		w.aim(62, 14)
		w.h:advance(0.5)
		out, count = w.outlined()
		t.eq(count, 28)
		t.ok(out[w.Renderer.view("140").model], "follows the ghost")
		w.key("Q")
		t.eq(w.world:FindFirstChild("RarityOutlines"), nil)
		w.Bridge.move:Fire("102")
		w.h:advance(0.5)
		out, count = w.outlined()
		t.eq(count, 28)
		t.eq(out[w.Renderer.view("102").model], nil, "not the one in hand")
		w.key("Q")
		w.h:assertClean()
	end,
}
