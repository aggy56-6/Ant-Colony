-- The first fights for wild land: Army is there right after the tutorial, waves are explained once, and an army that
-- falls brings the question whether to go on.
local roblox = require("@lune/roblox")
local Harness = require("../harness")

local function boot(options)
	options = options or {}
	local h = Harness.new({ viewport = roblox.Vector2.new(812, 375), bots = false, seed = options.seed })
	local input = h:service("UserInputService")._props
	input.TouchEnabled, input.MouseEnabled, input.KeyboardEnabled = true, false, false
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Wanda", 7)
	h:advance(0.5)
	local colony = h:serverModule("Services/ColonyService").get(p)
	h:settle(p)
	local data = colony.data
	data.settings.tipsShown = "abcdefghijklmnopqrstuvwxyzABC"
	data.settings.walksDone = "abcdefghijklmnopqrstuvwxyz"
	data.stats.play, data.claims = 200, { welcome = true }
	data.stats.capture, data.stats["capture:TwigCamp"] = 1, 1
	for i, id in options.barracks or { "soldier_den" } do
		colony:set({ "buildings", tostring(700 + i) }, {
			id = id,
			x = 16 + i * 8,
			z = 2,
			rot = 0,
			built = true,
			stored = 0,
			lastTick = 0,
			worker = false,
		})
	end
	h:serverModule("Bus").buildingsChanged:Fire(colony)
	h:advance(30)
	h:runScripts("client", p)
	h:advance(1)
	local env = h:env("client", p)
	local w = {
		h = h,
		player = p,
		colony = colony,
		data = data,
		place = "pebble_" .. tonumber(colony.slot) % 6 + 1, -- their own is easy, see Territories.first
		gui = p.PlayerGui,
		beaten = 0,
		toasts = {},
	}
	function w.client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	h:shared("Net", env).on("Effect", function(name)
		w.beaten += if name == "beaten" then 1 else 0
	end)
	w.client("Bridge").toast:Connect(function(_, text)
		table.insert(w.toasts, text)
	end)
	function w.send(place)
		h:advance(1)
		local ok = h:request(p, "SendArmy", "1", place)
		assert(ok, "sent")
	end
	return w
end
-- The card on the screen now, if there is one.
local function hint(w)
	for _, screen in w.gui:GetChildren() do
		local card = if screen.Name == "Guide" then screen.Root:FindFirstChild("Hint") else nil
		if card and card.Visible then
			return card
		end
	end
	return nil
end
local function says(w)
	local card = hint(w)
	return if card then card:FindFirstChild("Words", true).Text else nil
end
local function until_(w, seconds, test)
	local from = w.h.time
	while w.h.time - from < seconds do
		local found = test()
		if found then
			return found
		end
		w.h:advance(0.25, 1 / 20)
	end
	return nil
end
local function asked(w, seconds)
	return until_(w, seconds, function()
		local text = says(w)
		return text and text:find("Keep attacking or retreat?", 1, true) ~= nil
	end)
end
local function press(w, name)
	w.h:fire(hint(w):FindFirstChild(name, true), "Activated")
	w.h:advance(0.5, 1 / 20)
end

return {
	["the first camp of a colony is taken faster, the next one is not"] = function(t)
		local h = Harness.new({ seed = 3 })
		h:runScripts("server")
		h:advance(0.2)
		local Colonies = h:serverModule("Services/ColonyService")
		local colonies, took = {}, {}
		for i, name in { "Ada", "Bo" } do
			local p = h:join(name, 100 + i)
			h:advance(1)
			local colony = Colonies.get(p)
			colony:give("sugar", 5000)
			colony:set({ "inventory", "soldier_den" }, 1)
			t.ok(h:request(p, "Place", "soldier_den", 36, 2, 0))
			colonies[i] = colony
		end
		colonies[2]:set({ "stats", "capture" }, 1)
		h:advance(30, 0.1)
		for i, colony in colonies do
			local camp = "twig_" .. colony.slot
			t.eq(colony.data.derived.soldiers, 2)
			t.ok(h:request(colony.player, "SendArmy", "1", camp))
		end
		for second = 1, 90 do
			h:advance(1, 0.1)
			for i, colony in colonies do
				if not took[i] and colony.data.derived.conquered > 0 then
					took[i] = second
				end
			end
		end
		t.ok(took[1] and took[2] and took[1] + 6 <= took[2], `{took[1]} s and {took[2]} s`)
	end,
	["Army is on the hotbar right after the tutorial"] = function(t)
		local w = boot()
		t.eq(w.client("UI/Facts").met(w.client("State").me), 9)
		t.ok(w.client("UI/Guide").find("menu:swarm"))
		w.h:assertClean()
	end,

	["a beaten army: retreat calls it home and says what helps; the question comes twice at most"] = function(
		t
	)
		local w = boot()
		for round = 1, 3 do
			w.send(w.place)
			if round == 3 then
				t.eq(asked(w, 90), nil, "no more")
				t.eq(w.beaten, 3)
				break
			end
			t.ok(asked(w, 90), "round " .. round)
			t.eq(w.beaten, round)
			press(w, "Action")
			t.eq(w.data.armies["1"].target, nil, "called back")
			local advice = says(w)
			t.ok(advice and advice:find("Build more barracks", 1, true), advice)
			press(w, "Skip")
			t.eq(says(w), nil)
			w.h:advance(30)
		end
		t.eq(w.data.settings.warCards, "bb")
		w.h:assertClean()
	end,

	["an army that may well win is never told to retreat, only that more soldiers come"] = function(t)
		local w = boot()
		w.send(w.place)
		local State = w.client("State")
		local Facts = w.client("UI/Facts")
		local odds = Facts.odds
		Facts.odds = function(...)
			local o = table.clone(odds(...))
			o.level = "even"
			return o
		end
		t.eq(asked(w, 90), nil)
		t.eq(w.beaten, 1)
		t.eq(State.me.armies["1"].target, w.place)
		t.ok(table.find(w.toasts, "New soldiers hatch at home and run back to fight!"))
		w.h:assertClean()
	end,

	["a beaten army: keep attacking leaves the orders alone and is not asked again in this attack"] = function(
		t
	)
		local w = boot()
		w.send(w.place)
		t.ok(asked(w, 90))
		press(w, "Skip")
		t.eq(says(w), nil)
		t.eq(w.data.armies["1"].target, w.place)
		t.ok(table.find(w.toasts, "New soldiers hatch at home and run back to fight!"))
		t.eq(asked(w, 150), nil)
		t.eq(w.beaten, 1)
		w.h:assertClean()
	end,

	["no answer means keep attacking, and whoever holds more than a camp is not asked"] = function(t)
		local w = boot()
		w.send(w.place)
		t.ok(asked(w, 90))
		w.h:advance(26, 1 / 20)
		t.eq(says(w), nil)
		t.eq(w.data.armies["1"].target, w.place)
		w.h:assertClean()

		local old = boot()
		old.colony:set({ "stats", "capture" }, 5)
		old.send(old.place)
		t.eq(asked(old, 90), nil)
		t.eq(old.beaten, 1)
		old.h:assertClean()
	end,

	["the first wave is explained once, and winning asks nothing"] = function(t)
		local w = boot({
			barracks = { "beetle_stable", "beetle_stable", "beetle_stable", "beetle_stable" },
			seed = 2,
		})
		w.send(w.place)
		local land = w.h:serverModule("World").root.territories[w.place]
		local cards = {}
		until_(w, 240, function()
			local text = says(w)
			if text and cards[#cards] ~= text then
				table.insert(cards, text)
			end
			return land.owner == w.colony.id
		end)
		t.eq(land.owner, w.colony.id)
		t.eq(table.concat(cards, "|"), "More bugs are coming! Beat them, then your flag goes up again.")
		t.eq(w.data.settings.warCards, "w")
		t.eq(w.beaten, 0)
		w.h:assertClean()
	end,
}
