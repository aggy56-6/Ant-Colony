-- The big card for events, what never interrupts a lesson, and the hotbar of a new player.
local roblox = require("@lune/roblox")
local Enum = roblox.Enum
local Harness = require("../harness")

local function boot(options)
	local h = Harness.new({ viewport = roblox.Vector2.new(1366, 768), bots = false })
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Nina", 7)
	h:advance(0.5)
	if not (options and options.new) then
		h:settle(p)
	end
	local data = h:serverModule("Services/ColonyService").get(p).data
	data.settings.walksDone = "abcdefghijklmnopqrstuvwxyz"
	data.settings.tipsShown = "abcdefghijklmnopqrstuvwxyzAB"
	if options and options.before then
		options.before(h, data)
	end
	h:runScripts("client", p)
	h:advance(3)
	local env = h:env("client", p)
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	local w = { h = h, player = p, data = data, gui = p.PlayerGui, client = client }
	w.Bridge = client("Bridge")
	w.Events = h:serverModule("Services/EventService")
	w.World = h:serverModule("World")
	w.Events.finish()
	function w.card()
		local screen = p.PlayerGui:FindFirstChild("EventNews")
		return screen and screen:FindFirstChild("EventPopup", true)
	end
	function w.title()
		local card = w.card()
		return card and card:FindFirstChild("Title", true).Text
	end
	return w
end

return {
	["an event is announced in the middle, goes by itself, and can be closed"] = function(t)
		local w = boot()
		w.h:advance(1)
		w.Events.begin("bloom")
		w.h:advance(1.5)
		t.eq(w.title(), "Great Bloom")
		w.h:advance(6)
		t.eq(w.card(), nil, "gone after a few seconds")
		w.h:advance(20)
		t.eq(w.card(), nil, "and it is said once")
		w.Events.finish()
		w.Events.begin("sugar")
		w.h:advance(1.5)
		w.h:fire(w.card():FindFirstChild("Close", true), "Activated")
		w.h:advance(0.6)
		t.eq(w.card(), nil, "closed")
		w.h:assertClean()
	end,

	["a boss has one card, with the way there; under a window it waits"] = function(t)
		local w = boot()
		w.Bridge.open:Fire("shop")
		w.h:advance(1)
		w.Events.begin("mantis")
		w.h:advance(3)
		t.eq(w.card(), nil, "not over a window")
		w.Bridge.open:Fire(nil)
		w.h:advance(1.5)
		t.eq(w.title(), "The Old Mantis!")
		local go = t.ok(w.card():FindFirstChild("Go", true))
		w.h:fire(go, "Activated")
		w.h:advance(1)
		t.eq(w.card(), nil)
		local function says(text)
			for _, d in w.player.PlayerGui.Overlay:GetDescendants() do
				if d:IsA("TextLabel") and d.Text:find(text, 1, true) then
					return d
				end
			end
			return nil
		end
		t.ok(says("in the middle of the yard"), "where it is")
		t.ok(says("Get soldiers"), "without soldiers it says where to get them")
		t.eq(w.client("State").me.derived.soldiers, 0)
		w.h:advance(10)
		t.eq(w.card(), nil, "one card for the event and its boss")
		w.h:assertClean()
	end,

	["one press on the bar of a boss sends the soldiers there, the next shows them, and they leave with it"] = function(
		t
	)
		local w = boot({
			before = function(_, data)
				data.buildings["900"] =
					{ id = "bullet_den", x = 30, z = 4, rot = 0, built = true, stored = 0, lastTick = 0 }
			end,
		})
		w.h
			:serverModule("Bus").buildingsChanged
			:Fire(w.h:serverModule("Services/ColonyService").get(w.player))
		w.h:advance(60)
		w.Events.begin("mantis")
		w.h:advance(12)
		local bar = t.ok(w.player.PlayerGui.Hud.Root.Hud:FindFirstChild("Boss"))
		local function says(name)
			return bar:FindFirstChild(name, true).Text
		end
		t.ok(bar.Visible)
		t.eq(says("BossName"), "The Old Mantis")
		t.ok(says("BossLeft"):find("%% +1%d:%d%d"), "how long it stays: " .. says("BossLeft"))
		t.eq(says("BossWay"), "At The Picnic. Tap to join the fight!")
		w.h:fire(bar, "Activated")
		w.h:advance(0.5)
		local yes
		for _, d in w.player.PlayerGui.Overlay:GetDescendants() do
			if d:IsA("TextLabel") and d.Text == "Attack it!" then
				yes = d:FindFirstAncestorWhichIsA("TextButton")
			end
		end
		w.h:fire(t.ok(yes), "Activated")
		w.h:advance(1)
		local me = w.client("State").me
		t.eq(me.armies["1"].target, "picnic")
		t.ok(says("BossWay"):find("Tap to watch", 1, true), says("BossWay"))
		w.Events.finish()
		w.h:advance(2)
		t.eq(me.armies["1"].target, nil, "nobody stays behind")
		w.h:assertClean()
	end,

	["whoever joins later, or is in the tutorial, is left alone"] = function(t)
		local w = boot({
			before = function(h)
				h:serverModule("Services/EventService").finish()
				h:serverModule("World").set({ "nightMarket", "open" }, true)
			end,
		})
		w.h:advance(5)
		t.eq(w.card(), nil)
		local new = boot({ new = true })
		new.Events.begin("bloom")
		new.h:advance(5)
		t.eq(new.card(), nil)
		new.h:assertClean()
	end,

	["Army and Move are there right after the tutorial; until then buildings start in slot 2"] = function(t)
		local w = boot({
			before = function(_, data)
				data.stats.play = 60
				data.claims = {}
				data.settings.tutorial = 0
				data.inventory = { crumb_pile = 2 }
			end,
		})
		local Input = w.client("Controllers/InputController")
		local Facts = w.client("UI/Facts")
		local State = w.client("State")
		local Placement = w.client("Controllers/PlacementController")
		t.eq(Facts.tools(State.me), 0)
		t.eq(Input.itemIn(2), "crumb_pile")
		w.h:input(Enum.KeyCode.Two, "Begin")
		w.h:advance(0.2)
		t.eq(Placement.mode(), "place")
		w.Bridge.cancel:Fire()
		local opened
		w.Bridge.open:Connect(function(name)
			opened = name
		end)
		w.h:input(Enum.KeyCode.Three, "Begin")
		w.h:advance(0.2)
		t.eq(opened, nil, "no Army yet")
		local function number()
			local bar = w.gui.Hud.Root:FindFirstChild("Hotbar", true)
			for _, button in bar:GetChildren() do
				if button:IsA("TextButton") and button.Visible and button.LayoutOrder > 1 then
					return button.LayoutOrder
				end
			end
			return nil
		end
		t.eq(number(), 2)
		w.h:serverModule("Services/ColonyService").get(w.player):set({ "settings", "tutorial" }, 100)
		w.h:advance(1)
		t.eq(Facts.tools(State.me), 2)
		t.eq(Facts.met(State.me), 9, "nothing else has come yet")
		t.ok(w.client("UI/Guide").find("menu:swarm"), "the button shows")
		w.h:input(Enum.KeyCode.Three, "Begin")
		w.h:advance(0.2)
		t.eq(opened, "colony")
		t.eq(Input.itemIn(4), "crumb_pile", "and move over when they come")
		t.eq(Input.itemIn(2), nil)
		w.h:assertClean()
	end,
}
