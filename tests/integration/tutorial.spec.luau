-- The first minutes: the opening film, then a player who only ever does what the arrow shows, on a phone.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local PHONE = roblox.Vector2.new(812, 375)
local Enum = roblox.Enum

local function boot(options)
	options = options or {}
	options.viewport = PHONE
	local h = Harness.new(options)
	h:service("UserInputService")._props.TouchEnabled = true
	h:service("UserInputService")._props.MouseEnabled = false
	h:service("UserInputService")._props.KeyboardEnabled = false
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Jimmy", 7)
	h:advance(0.5)
	local colony = h:serverModule("Services/ColonyService").get(p)
	if options.before then
		options.before(colony, h, p)
	end
	h:runScripts("client", p)
	h:advance(0.2)
	local env = h:env("client", p)
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	return {
		h = h,
		player = p,
		colony = colony,
		gui = p.PlayerGui,
		camera = h:service("Workspace").CurrentCamera,
		State = client("State"),
		Bridge = client("Bridge"),
		Guide = client("UI/Guide"),
		Facts = client("UI/Facts"),
	}
end
local function film(w)
	return w.gui:FindFirstChild("Cutscene") ~= nil
end
local function button(root, text)
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") and d.Text == text then
			return d:FindFirstAncestorWhichIsA("TextButton")
		end
	end
	return nil
end

return {
	["the film plays once for a new colony and hands over to the game"] = function(t)
		local w = boot({ motion = true })
		t.ok(film(w), "playing")
		t.eq(w.camera.CameraType, Enum.CameraType.Scriptable)
		t.eq(w.gui.Hud.Enabled, false, "nothing in front of it")
		local from = w.camera.CFrame.Position
		w.h:advance(4, 1 / 30)
		t.ok((w.camera.CFrame.Position - from).Magnitude > 100, "the camera travels")
		t.ok(film(w), "still going")
		w.h:advance(4.5, 1 / 30)
		t.eq(film(w), false, "over within eight and a half seconds")
		t.eq(w.camera.CameraType, Enum.CameraType.Custom)
		t.eq(w.gui.Hud.Enabled, true)
		t.eq(w.h:service("Workspace"):FindFirstChild("Cutscene"), nil, "its ants are gone")
		w.h:assertClean()
	end,

	["the film can be skipped at any moment"] = function(t)
		for _, at in { 0, 1.5, 5 } do
			for _, how in { "button", "key" } do
				local w = boot({ motion = true })
				w.h:advance(at, 1 / 30)
				if how == "button" then
					w.h:fire(t.ok(button(w.gui.Cutscene, "Skip Intro"), "a Skip button"), "Activated")
				else
					w.h:input(Enum.KeyCode.Space, "Begin")
				end
				w.h:advance(0.1, 1 / 30)
				t.eq(w.gui.Hud.Enabled, true, `{how} at {at}`)
				t.eq(w.camera.CameraType, Enum.CameraType.Custom)
				w.h:advance(1.2, 1 / 30)
				t.eq(film(w), false)
				w.h:assertClean()
			end
		end
	end,

	["no film for someone who has played, or who asked for less motion"] = function(t)
		local w = boot({
			motion = true,
			before = function(colony)
				colony.data.stats.play = 60
			end,
		})
		t.eq(film(w), false, "played before")
		w.h:advance(1)
		t.ok(w.Facts.tutorial(w.State.me, w.State.world, "1"), "but the tutorial goes on")
		t.eq(film(boot({ motion = false })), false, "reduced motion")
		local settled = boot({
			motion = true,
			before = function(_, h, p)
				h:settle(p)
			end,
		})
		t.eq(film(settled), false)
		t.eq(settled.gui:FindFirstChild("Guide"), nil, "no arrows either")
	end,

	["doing only what the arrow shows leads through the whole tutorial"] = function(t)
		local w = boot({ motion = true })
		local h, me = w.h, w.State.me
		w.h:fire(button(w.gui.Cutscene, "Skip Intro"), "Activated")
		local started = h.time
		local reached, order, sold = {}, {}, {}
		local key, stuck = nil, 0
		while h.time - started < 240 do
			local step = w.Facts.tutorial(me, w.State.world, "1")
			if not step then
				break
			end
			if step.key ~= key then
				key, stuck = step.key, 0
				reached[key] = h.time - started
				table.insert(order, string.format("%s %.0fs", key, reached[key]))
			end
			-- a dialog has one button; press it like anyone would
			local dialog = w.gui.Overlay:FindFirstChild("Dialog", true)
			if dialog then
				t.ok(me.claims.welcome, "nothing pops up before the gift")
				h:fire(t.ok(button(dialog, "Great!")), "Activated")
			elseif w.Guide.aimed then
				local target = t.ok(w.Guide.find(w.Guide.aimed))
				if key == "sell" then
					table.insert(sold, w.Guide.aimed)
				end
				h:fire(target, "Activated")
			elseif key == "collect" then
				local bubble = w.gui:FindFirstChild("Collect", true)
				if bubble then
					h:fire(bubble, "Activated")
				end
			end
			h:advance(1, 1 / 20) -- a second to find the next thing
			stuck += 1
			t.ok(stuck < 60, `stuck at {key}`)
		end
		print("  " .. table.concat(order, ", "))
		t.ok(reached.done, "finished")
		t.eq(sold[1], "sell", "to the market first")
		t.eq(sold[#sold], "sellAll", "and sold at the merchant")
		t.ok(reached.collect < 10, "first building up")
		t.ok(reached.gift < 25, "first sale")
		t.ok(reached.camp < 60, "first army")
		t.ok(reached.done < 150, "all of it")
		for _, about in { "diggers", "soldiers", "conquered", "workers" } do
			t.ok(reached["learn_" .. about], `explains {about}`)
		end
		t.eq(me.settings.tutorial, 100, "and it stays finished")
		t.eq(w.colony.data.stats.capture, 1)
		t.ok(w.colony.data.derived.soldiers >= 2, "nobody died")
		h:advance(4)
		t.eq(w.gui:FindFirstChild("Guide"), nil)
		t.eq(w.gui:FindFirstChild("BeaconArrow"), nil)
		t.ok(w.gui.Hud.Root.Hud.Goal.Visible, "a goal takes over")
		t.ok(w.gui.Hud.Root.Hud.Left.Visible, "with the whole interface")
		h:assertClean()
	end,

	["new parts of the interface wait their turn, and skipping shows them all"] = function(t)
		local w = boot()
		w.h:advance(1)
		local hud = w.gui.Hud.Root.Hud
		for _, name in { "Travel", "Left", "Ranking", "MoreLand", "Gifts", "Message", "Goal" } do
			t.eq(hud[name].Visible, false, name)
		end
		t.ok(hud.Wallet.Visible and hud.Hotbar.Visible)
		w.Bridge.cancel:Fire()
		w.h:advance(0.4)
		w.h:fire(t.ok(button(hud.Hint, "Skip Tutorial")), "Activated")
		w.h:advance(1)
		for _, name in { "Travel", "Left", "Ranking", "MoreLand", "Gifts", "Message", "Goal" } do
			t.eq(hud[name].Visible, true, name)
		end
		t.eq(hud.Hint.Visible, false)
	end,

	["the first digs are quick, the first haul is ready, and only the first"] = function(t)
		local w = boot()
		local h, data = w.h, w.colony.data
		local function place(id, x, z)
			local ok, uid = h:request(w.player, "Place", id, x, z, 0)
			t.ok(ok, uid)
			return data.buildings[uid], uid
		end
		local pile, uid = place("crumb_pile", 28, 2)
		h:advance(1.3)
		t.ok(pile.built)
		t.near(pile.stored, 40, 2)
		t.ok(h:request(w.player, "Collect", uid))
		local second = place("crumb_pile", 34, 2)
		h:advance(1.3)
		t.ok(second.built)
		t.ok(second.stored < 2, "starts empty")
		w.colony:set({ "inventory", "crumb_pile" }, 3)
		place("crumb_pile", 40, 2)
		place("crumb_pile", 46, 2)
		h:advance(1.3)
		local fifth = place("crumb_pile", 28, 22)
		h:advance(2)
		t.eq(fifth.built, false, "from here on digging takes its time")
	end,

	["the welcome gift comes once, and goals pay in order and once"] = function(t)
		local w = boot()
		local h, data = w.h, w.colony.data
		t.ok(h:request(w.player, "ClaimWelcome"))
		t.eq(data.inventory.soldier_den, 1)
		t.eq(data.amber, 25)
		t.ok(data.boosts.sugar, "double sugar")
		h:advance(2)
		t.eq(h:request(w.player, "ClaimWelcome"), false)
		t.eq(data.amber, 25)

		local Goals = h:shared("Config/Goals")
		local first = Goals.current(data)
		t.eq(h:request(w.player, "ClaimGoal", first.id), false, "not there yet")
		for i = 1, 4 do
			w.colony:set({ "buildings", "g" .. i }, {
				id = "crumb_pile",
				x = 16 + i * 5,
				z = 16,
				rot = 0,
				built = true,
				stored = 0,
				lastTick = 0,
				worker = false,
			})
		end
		h:advance(1)
		t.eq(h:request(w.player, "ClaimGoal", Goals.list[2].id), false, "one at a time")
		h:advance(1)
		t.ok(h:request(w.player, "ClaimGoal", first.id))
		t.eq(data.amber, 25 + first.amber)
		h:advance(1)
		t.eq(h:request(w.player, "ClaimGoal", first.id), false, "once")
		t.eq(Goals.current(data).id, Goals.list[2].id)
		-- a supercolony costs more Amber than anyone has by then, so that goal steps aside
		local mine = table.clone(data)
		mine.claims, mine.supercolony = {}, {}
		for _, goal in Goals.list do
			if goal.id == "clan" then
				break
			end
			mine.claims[Goals.claimKey(goal.id)] = true
		end
		t.eq(Goals.current(mine).id, "tinker")
		mine.supercolony = { id = "x" }
		t.eq(Goals.current(mine).id, "clan", "ready to claim once in one")
		mine.supercolony = {}
		for _, goal in Goals.list do
			mine.claims[Goals.claimKey(goal.id)] = goal.id ~= "clan" or nil
		end
		t.eq(Goals.current(mine).id, "clan", "last of all")
	end,

	["every goal opens a real screen and can be read for any colony"] = function(t)
		local w = boot()
		local Goals = w.h:shared("Config/Goals")
		local seen = {}
		for _, goal in Goals.list do
			t.ok(not seen[goal.id], goal.id)
			seen[goal.id] = true
			t.eq(type(goal.have(w.colony.data)), "number", goal.id)
			if goal.open == "land" then
				continue -- not a screen: the goal starts land mode, see land.spec
			end
			w.Bridge.open:Fire(goal.open, goal.tab)
			w.h:advance(0.1)
			t.ok(w.gui.Windows.Root:FindFirstChild("Panel"), `{goal.id} opens {goal.open}`)
			w.Bridge.open:Fire(nil)
			w.h:advance(0.1)
		end
		w.h:assertClean()
	end,

	["the funnel hears of each step once"] = function(t)
		local w = boot({
			before = function(_, h)
				h.funnel = {}
			end,
		})
		local h = w.h
		h:request(w.player, "Place", "crumb_pile", 28, 2, 0)
		h:advance(1.5)
		h:request(w.player, "CollectAll")
		h:request(w.player, "Sell")
		h:advance(20)
		h:request(w.player, "CollectAll")
		h:request(w.player, "Sell")
		h:advance(0.5)
		t.eq(h.funnel, { "1 joined", "2 placed_forager", "3 collected", "4 sold" })
	end,
	["stashing the first forager while it is dug takes the tutorial one step back, not off its rails"] = function(
		t
	)
		local h = Harness.new()
		h:runScripts("server")
		h:advance(0.1)
		local p = h:join("New", 5)
		h:advance(1)
		local c = h:serverModule("Services/ColonyService").get(p)
		local root = h:serverModule("World").root
		local Facts = h:find("StarterPlayer/StarterPlayerScripts/Client/UI/Facts", h:env("client", p))
		local function step()
			return Facts.tutorial(c.data, root, c.slot).key
		end
		t.eq(step(), "place")
		for _ = 1, 3 do
			local ok, uid = h:request(p, "Place", "crumb_pile", 28, 2, 0)
			t.ok(ok, uid)
			t.eq(step(), "dig")
			t.ok(h:request(p, "PickUp", uid))
			t.eq(step(), "place")
		end
		h:request(p, "Place", "crumb_pile", 28, 2, 0)
		h:advance(2)
		t.eq(step(), "collect")
		h:assertClean()
	end,
}
