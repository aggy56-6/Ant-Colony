-- The stalls of the market: a button brings the player to one and opens nothing, the player opens it there, and it shows
-- what the button was about.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local V, Enum = roblox.Vector3.new, roblox.Enum

local function boot(options)
	local h = Harness.new(options or { world = true })
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Maple", 7)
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
		client = client,
		Bridge = client("Bridge"),
		Market = client("UI/Market"),
		State = client("State"),
		Kiosks = h:shared("Config/Kiosks", env),
		World = h:serverModule("World"),
		gui = p.PlayerGui,
		prompts = h:service("ProximityPromptService"),
		opened = {},
		toasts = {},
	}
	w.Bridge.open:Connect(function(name, detail)
		if name then
			table.insert(w.opened, { name, detail })
		end
	end)
	w.Bridge.toast:Connect(function(_, text)
		table.insert(w.toasts, text)
	end)
	function w.at()
		return p.Character:GetPivot()
	end
	function w.prompt(id)
		local yard = h:service("Workspace").World
		local model = if id == "passes" then yard.Passes else yard.Market
		return model["Stall_" .. id].ProximityPrompt
	end
	function w.power(n)
		local colony = h:serverModule("Services/ColonyService").get(p)
		colony:set({ "stats", "power" }, n)
		h:advance(0.3)
	end
	function w.home()
		h:request(p, "Teleport", "home")
		h:advance(1.5)
	end
	function w.panel()
		return w.gui.Windows.Root:FindFirstChild("Panel")
	end
	-- a button of the interface, by its name for the arrow or by its words
	function w.press(what, layer)
		local target = client("UI/Guide").find(what)
		for _, d in if target then {} else w.gui[layer or "Hud"]:GetDescendants() do
			if d:IsA("TextLabel") and d.Text == what then
				target = d:FindFirstAncestorWhichIsA("TextButton")
				break
			end
		end
		h:fire(target or error("no button " .. what), "Activated")
		h:advance(1.2)
	end
	return w
end

return {
	["each button leads to its own stall, facing it, and opens nothing"] = function(t)
		local w = boot()
		w.World.set({ "nightMarket", "open" }, true)
		w.h:advance(7)
		for button, id in { buy = "shop", sell = "sell", night = "nightMarket" } do
			w.home()
			w.press(button)
			local to = w.prompt(id).Parent.Position - w.at().Position
			w.h:advance(0.4)
			t.ok(to.Magnitude < w.prompt(id).MaxActivationDistance, `{id} is within reach: {to.Magnitude}`)
			for _, other in w.Kiosks.list do
				if other.id ~= id then
					local far = (w.prompt(other.id).Parent.Position - w.at().Position).Magnitude
					t.ok(far > w.prompt(other.id).MaxActivationDistance, `{other.id} does not interfere`)
				end
			end
			t.ok(w.at().LookVector:Dot((to * V(1, 0, 1)).Unit) > 0.95, id .. " is looked at")
			t.eq(#w.opened, 0, id .. " opens nothing")
			t.eq(w.panel(), nil)
			-- once there, the button moves nobody
			local spot = w.at().Position + V(2, 0, 0)
			w.player.Character:PivotTo(w.at() + V(2, 0, 0))
			w.press(button)
			t.ok((w.at().Position - spot).Magnitude < 0.1, id .. ": already there")
			t.eq(#w.opened, 0)
		end
		w.home()
		w.h:input(Enum.KeyCode.B, "Begin")
		w.h:advance(1.2)
		t.ok(w.Market.at("shop"), "the key does the same")
		t.eq(#w.opened, 0)
		w.h:assertClean()
	end,

	["from the middle the whole bowl is in view, and walking up to another stall ends the call"] = function(
		t
	)
		local w = boot()
		local camera = w.h:service("Workspace").CurrentCamera
		local MARKET = w.h:shared("Config/Territories").MARKET
		for _, id in { "shop", "sell" } do
			w.home()
			w.Market.go(id)
			w.h:advance(1.5)
			for _, seen in { "shop", "sell", "booth" } do
				local at = camera.CFrame:PointToObjectSpace((MARKET * w.Kiosks.SPOTS[seen]).Position)
				local angle = math.deg(math.atan2(math.abs(at.X), -at.Z))
				t.ok(angle < 45, `{seen} after {id}: {angle} degrees off`)
			end
		end
		t.eq(w.prompt("sell").MaxActivationDistance, w.Kiosks.CALL)
		local shop = w.Kiosks.place(w.Kiosks.byId.shop)
		w.player.Character:PivotTo(w.at().Rotation + shop + V(3, 4, 3))
		w.h:advance(0.5)
		t.eq(w.prompt("sell").MaxActivationDistance, w.Kiosks.REACH)
		t.ok(w.Market.at("shop") and not w.Market.at("sell"))
		w.home()
		w.h:advance(0.5)
		t.eq(w.Market.called(), nil)
		w.h:assertClean()
	end,

	["prompts, their plate and the stall itself open the right window"] = function(t)
		local w = boot()
		w.World.set({ "nightMarket", "open" }, true)
		w.h:advance(7)
		local screens = {
			shop = "shop",
			sell = "sell",
			nightMarket = "nightMarket",
			queens = "queens",
			passes = "premium",
		}
		for id, screen in screens do
			local prompt = w.prompt(id)
			t.eq(prompt.ActionText, w.Kiosks.byId[id].act, "our words, also in an old yard")
			local function last(how)
				t.eq(#w.opened, 1, `{id} by {how}`)
				t.eq(w.opened[1][1], screen)
				t.ok(w.panel(), `{id} by {how}`)
				w.Bridge.open:Fire(nil)
				w.h:advance(0.5)
				table.clear(w.opened)
			end
			w.h:fire(w.prompts, "PromptTriggered", prompt, w.player)
			last("key")
			for _, input in { "Keyboard", "Touch", "Gamepad" } do
				w.h:fire(w.prompts, "PromptShown", prompt, Enum.ProximityPromptInputType[input])
				w.h:advance(0.3)
				local plate = t.ok(w.gui:FindFirstChild("StallPrompt"))
				t.eq(plate:FindFirstChild("Key", true) == nil, input == "Touch", "a finger has no key")
				w.h:fire(plate:FindFirstChildWhichIsA("TextButton", true), "Activated")
				w.h:advance(0.2)
				last(input)
				w.h:fire(w.prompts, "PromptHidden", prompt)
				t.eq(w.gui:FindFirstChild("StallPrompt"), nil)
			end
			local body = w.h:service("Workspace").CurrentCamera["Press_" .. id]
			w.h:fire(body.ClickDetector, "MouseClick", w.player)
			w.h:advance(0.2)
			last("a press on it")
		end
		w.h:assertClean()
	end,

	["the plate over a stall shrinks as the camera moves away, but can still be read"] = function(t)
		local w = boot()
		local prompt = w.prompt("shop")
		local camera = w.h:service("Workspace").CurrentCamera
		local function from(studs)
			camera.CFrame = roblox.CFrame.new(prompt.Parent.Position + roblox.Vector3.new(0, 0, studs))
			w.h:advance(0.1)
			return w.gui.StallPrompt.Root:FindFirstChildWhichIsA("UIScale").Scale
		end
		w.h:fire(w.prompts, "PromptShown", prompt, Enum.ProximityPromptInputType.Keyboard)
		local near = from(15)
		t.eq(from(30), near, "full size around the usual distance")
		t.eq(from(68), near / 2)
		t.eq(from(400), near * 0.45, "never smaller")
		w.h:assertClean()
	end,

	["a stall opens at what the button was about, once"] = function(t)
		local w = boot()
		local function visit(id)
			table.clear(w.opened)
			w.h:fire(w.prompts, "PromptTriggered", w.prompt(id), w.player)
			w.h:advance(0.4)
			local detail = w.opened[1][2]
			w.Bridge.open:Fire(nil)
			w.h:advance(0.4)
			return detail
		end
		w.power(0)
		w.Bridge.open:Fire("games") -- somebody short of Power
		w.h:advance(0.5)
		table.clear(w.opened)
		w.press("More soldiers", "Windows")
		w.h:advance(2)
		t.ok(w.Market.at("shop"))
		t.eq(w.opened[#w.opened][1], "shop", "a button that names a section opens it on arrival")
		t.eq(w.opened[#w.opened][2], "barracks")
		w.Bridge.open:Fire(nil)
		w.h:advance(0.4)
		w.Market.go("shop", "barracks")
		w.h:advance(0.5)
		t.eq(visit("shop"), "barracks", "others leave it to the player")
		t.eq(visit("shop"), nil, "the next time it is just the shop")
		-- a wish for one stall is not one for another
		w.home()
		w.Market.go("shop", "chambers")
		w.h:advance(1.2)
		t.eq(visit("sell"), nil)
		t.eq(visit("shop"), nil)
		-- and it does not last for ever
		w.Market.go("shop", "chambers")
		w.h:advance(w.Kiosks.WISH + 5)
		t.eq(visit("shop"), nil)
		-- the booth goes to the passes; whatever has no stall opens at once
		t.eq(visit("passes"), "passes")
		w.Market.lead("quests", "hourly")
		t.eq(w.opened[#w.opened][1], "quests")
		w.h:assertClean()
	end,

	["the moth is away: the moon still leads there, and says when it is back"] = function(t)
		local w = boot()
		w.World.set({ "nightMarket" }, { open = false, changesAt = w.h.epoch + w.h.time + 600, items = {} })
		w.h:advance(0.3)
		w.Market.lead("nightMarket")
		w.h:advance(1.2)
		t.ok(w.Market.at("nightMarket"))
		t.ok(w.toasts[1]:find("closed. Back in ", 1, true), w.toasts[1])
		t.eq(#w.opened, 0)
		w.h:fire(
			w.h:service("Workspace").CurrentCamera.Press_nightMarket.ClickDetector,
			"MouseClick",
			w.player
		)
		w.h:advance(0.3)
		t.eq(#w.opened, 0)
		t.eq(#w.toasts, 2)
		w.h:assertClean()
	end,

	["from the view above the button brings the avatar down first"] = function(t)
		local w = boot()
		w.Bridge.warCamera:Fire(true)
		w.h:advance(1)
		w.Market.go("sell")
		w.h:advance(1.5)
		t.ok(w.Market.at("sell"))
		t.eq(w.client("Controllers/CameraController").isOverhead(), false)
		w.h:assertClean()
	end,

	["six players at one stall stand on clear ground, none in another"] = function(t)
		local h = Harness.new({ world = true })
		h:shared("Models/World").build(h.services.Workspace)
		local Kiosks = h:shared("Config/Kiosks")
		local parts = {}
		for _, d in h.services.Workspace:GetDescendants() do
			if d:IsA("BasePart") and d.ClassName ~= "Terrain" and d.Transparency < 1 then
				table.insert(parts, d)
			end
		end
		for _, kiosk in Kiosks.list do
			local spots = {}
			for slot = 1, 6 do
				local cf = Kiosks.stand(kiosk, slot)
				for _, other in spots do
					t.ok((other - cf.Position).Magnitude > 4, `{kiosk.id}: room between players`)
				end
				table.insert(spots, cf.Position)
				for _, part in parts do
					if (part.Position - cf.Position).Magnitude < part.Size.Magnitude / 2 + 8 then
						for x = -2, 2 do
							for z = -2, 2 do
								for y = 1.2, 6, 0.8 do
									local at = part.CFrame:PointToObjectSpace(cf * V(x, y, z))
									local s = part.Size / 2
									t.ok(
										math.abs(at.X) > s.X or math.abs(at.Y) > s.Y or math.abs(at.Z) > s.Z,
										`{kiosk.id}, slot {slot}: {part:GetFullName()} at {part.Position} is in the way`
									)
								end
							end
						end
					end
				end
			end
		end
	end,
}
