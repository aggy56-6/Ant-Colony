-- Land goes free when its holder leaves. What nobody owns when they come back is theirs again with one press, and there is
-- nothing to win by leaving and coming back.
local roblox = require("@lune/roblox")
local Harness = require("../harness")

local function boot(options)
	options = options or {}
	local h = Harness.new({
		seed = 5,
		bots = false,
		stores = options.stores,
		viewport = options.viewport,
		epoch = options.epoch,
	})
	h:runScripts("server")
	h:advance(0.1)
	local g = {
		h = h,
		Colonies = h:serverModule("Services/ColonyService"),
		Territory = h:serverModule("Services/TerritoryService"),
		Land = h:serverModule("Services/LandService"),
		Units = h:serverModule("Services/UnitService"),
		Bus = h:serverModule("Bus"),
		World = h:serverModule("World"),
		Back = h:shared("Config/Territories").BACK,
		wins = {},
	}
	g.Bus.metric:Connect(function(_, metric)
		if metric == "capture" then
			g.wins.capture = (g.wins.capture or 0) + 1
		end
	end)
	g.Bus.conquered:Connect(function()
		g.wins.conquered = (g.wins.conquered or 0) + 1
	end)
	g.Bus.feat:Connect(function(_, metric)
		if metric == "capture" then
			g.wins.feat = (g.wins.feat or 0) + 1
		end
	end)
	function g.join(name, id)
		local p = h:join(name, id)
		h:advance(0.5)
		h:settle(p)
		local colony = g.Colonies.get(p)
		colony.data.protection = 0
		h:request(p, "Ready")
		h:advance(1.5)
		return colony, p
	end
	-- As if it had won these places
	function g.hold(colony, ...)
		for _, id in { ... } do
			assert(g.Territory.takeBack(colony, id), id)
		end
		h:advance(0.2)
	end
	function g.leave(p)
		h:leave(p)
		h:advance(2)
	end
	function g.owner(id)
		return g.World.root.territories[id].owner
	end
	-- "id=state" of everything on the card
	function g.card(colony)
		local offer = colony.data.derived.landBack
		local out = {}
		for _, place in if offer then offer.places else {} do
			out[place.id] = place.state
		end
		return offer and offer.free, out
	end
	return g
end

return {
	["what nobody owns comes back with one press, without a fight and without a prize"] = function(t)
		local g = boot()
		local me, p = g.join("Ann", 1)
		g.hold(me, "stump_1", "dew_2", "twig_1", "picnic")
		local workers = me.data.derived.workers
		t.eq(me.data.derived.conquered, 4)
		g.leave(p)
		t.eq(g.owner("stump_1"), nil, "it goes free, as ever")
		local other = g.join("Bob", 2)
		g.Territory.takeBack(other, "dew_2")
		t.eq(other.data.derived.landBack, nil, "nothing to offer to who held nothing")
		me, p = g.join("Ann", 1)
		t.eq(me.slot, "2", "another plot now")
		local free, states = g.card(me)
		t.eq(free, 3)
		t.eq(states, { picnic = "free", stump_1 = "free", twig_2 = "free", dew_2 = "taken" })
		t.eq(me.data.derived.landBack.places[1].id, "picnic", "the best first")
		t.eq(g.owner("picnic"), nil, "only offered")
		local amber, sugar = me.data.amber, me.data.sugar
		local ok, count = g.h:request(p, "TakeLandBack", true)
		t.ok(ok, count)
		t.eq(count, 3)
		t.eq(g.World.root.territories.picnic.progress, 1)
		g.h:advance(3)
		t.eq(g.owner("picnic"), "1")
		t.eq(g.owner("twig_2"), "1")
		t.eq(g.owner("dew_2"), "2")
		t.eq(me.data.derived.conquered, 3)
		t.ok(me.data.derived.workers >= workers - 40, "and its workers")
		t.eq(me.data.derived.landBack, nil)
		t.eq(g.h:request(p, "TakeLandBack", true), false, "once")
		t.eq(g.wins, {}, "no trophies, quests, goals or eggs")
		t.eq({ me.data.amber, me.data.sugar }, { amber, sugar })
		t.eq(me.data.stats.capture, nil)
		t.eq(next(me.data.eggs), nil)
		g.h:advance(150)
		t.eq(g.owner("picnic"), "1", "the garrison does not come back under the flag")
		g.h:assertClean()
	end,

	["on another server it is the land in front of the new plot, and a rest comes between two offers"] = function(
		t
	)
		local stores = {}
		local a = boot({ stores = stores })
		local me, p = a.join("Ann", 1)
		a.hold(me, "twig_1", "pebble_2", "flower_3")
		a.leave(p)
		local b = boot({ stores = stores, epoch = a.h.epoch + a.h.time + 60 })
		b.join("Bob", 2)
		b.join("Cid", 3)
		me, p = b.join("Ann", 1)
		t.eq(me.slot, "3")
		local _, states = b.card(me)
		t.eq(states, { twig_3 = "free", pebble_4 = "free", flower_3 = "free" })
		t.eq(me.data.derived.landBack.places[2].was, "pebble_2")
		t.ok(b.h:request(p, "TakeLandBack", true))
		b.leave(p)
		-- straight on to a third one
		local c = boot({ stores = stores, epoch = b.h.epoch + b.h.time + 5 })
		me, p = c.join("Ann", 1)
		t.eq(me.slot, "1")
		t.eq(me.data.derived.landBack, nil, "not so fast")
		c.h:advance(c.Back.REST)
		_, states = c.card(me)
		t.eq(states, { twig_1 = "free", pebble_2 = "free", flower_3 = "free" })
		for _, g in { a, b, c } do
			g.h:assertClean()
		end
	end,

	["turned down, too late or a week ago: gone; a visit too short to answer keeps it"] = function(t)
		for _, how in { "no", "late", "week", "short", "prestige" } do
			local g = boot()
			local me, p = g.join("Ann", 1)
			g.hold(me, "stump_1")
			g.leave(p)
			if how == "week" then
				g.h:advance(g.Back.KEEP + 10, 3600)
			end
			me, p = g.join("Ann", 1)
			t.eq(g.card(me), if how == "week" then nil else 1, how)
			if how == "no" then
				t.ok(g.h:request(p, "TakeLandBack", false))
			elseif how == "late" then
				g.h:advance(g.Back.OFFER + 5, 1)
			elseif how == "prestige" then
				g.hold(me, "dew_1")
				me.data.stats.earn, me.data.stats.build = 1e12, 1e3
				local nothing = g.h:shared("Logic/Permanent").NOTHING
				local ok, why = g.h:request(p, "Prestige", nothing)
				t.ok(ok, why)
				g.h:advance(2)
				t.eq(next(me.data.landBack.held), nil)
				g.h:advance(2)
			end
			if how ~= "week" and how ~= "short" then
				t.eq(me.data.derived.landBack, nil, how)
				t.eq(g.h:request(p, "TakeLandBack", true), false, how)
			end
			g.leave(p)
			me, p = g.join("Ann", 1)
			t.eq(g.card(me), if how == "short" then 1 else nil, how .. ", next visit")
			g.h:assertClean()
		end
	end,

	["never more than flew then or than one can hold, the best first"] = function(t)
		local g = boot()
		local me, p = g.join("Ann", 1)
		g.hold(me, "stump_1", "dew_1", "pebble_1")
		g.leave(p)
		me, p = g.join("Ann", 1)
		g.hold(me, "flower_1") -- one more meanwhile
		g.h:advance(1.5)
		local free, states = g.card(me)
		t.eq(free, 2)
		t.eq(states, { stump_1 = "free", dew_1 = "free", pebble_1 = "room" })
		me:setSource("test", { { stat = "conquer.cap", op = "add", value = -5 } })
		g.h:advance(1.5)
		t.eq(g.card(me), 1)
		local ok, count = g.h:request(p, "TakeLandBack", true)
		t.ok(ok)
		t.eq(count, 1)
		t.eq(me.data.derived.conquered, 2)
		g.h:assertClean()
	end,

	["not while others are there, a boss, a new player's land, a mound, or what was under attack"] = function(
		t
	)
		local g = boot()
		local me, p = g.join("Ann", 1)
		local bob = g.join("Bob", 2)
		g.hold(me, "stump_1", "twig_2", "picnic", "dew_1", "flower_1", "pebble_1")
		g.World.set({ "territories", "home_2", "owner" }, me.id) -- his mound too
		g.Bus.territoryChanged:Fire("home_2", me.id, nil)
		g.World.set({ "territories", "dew_1", "capturer" }, bob.id)
		g.leave(p)
		t.eq(g.owner("home_2"), nil)
		bob.data.protection = 1000
		g.Units.sim.shielded[bob.id] = true
		g.Bus.protection:Fire(bob)
		g.h:serverModule("Services/EventService").begin("mantis")
		g.World.set({ "territories", "stump_1", "capturer" }, bob.id)
		g.Territory.takeBack(bob, "flower_1")
		me, p = g.join("Ann", 1)
		g.World.set({ "territories", "stump_1", "capturer" }, bob.id)
		g.h:advance(1)
		local _, states = g.card(me)
		t.eq(states.picnic, "boss")
		t.eq(states.twig_2, "new")
		t.eq(states.home_2, "home")
		t.eq(states.dew_1, "lost")
		t.eq(states.flower_1, "taken")
		t.eq(states.pebble_1, "free")
		t.eq(g.Territory.takeBack(me, "twig_2"), false)
		t.eq(g.Territory.takeBack(me, "home_2"), false)
		t.eq(g.Territory.takeBack(me, "flower_1"), false)
		g.h:assertClean()
	end,

	["land that was given up is not offered, and dropping retaken land wins nothing"] = function(t)
		local g = boot()
		local me, p = g.join("Ann", 1)
		g.hold(me, "stump_1", "dew_1")
		t.ok(g.h:request(p, "GiveUpTerritory", "dew_1"))
		g.leave(p)
		me, p = g.join("Ann", 1)
		local _, states = g.card(me)
		t.eq(states, { stump_1 = "free" })
		t.ok(g.h:request(p, "TakeLandBack", true))
		t.ok(g.h:request(p, "GiveUpTerritory", "stump_1"))
		g.h:advance(1)
		t.eq(g.owner("stump_1"), nil)
		t.eq(
			g.World.root.territories.stump_1.bare,
			true,
			"lies open: worth no trophy until its garrison is back"
		)
		t.eq(g.wins, {})
		g.h:assertClean()
	end,

	["the prize for land of a wild colony is not to be had by coming back"] = function(t)
		local g = boot()
		local Bots = g.h:serverModule("Services/BotService")
		t.ok(Bots)
		local wild = g.Colonies.addWild("wild_9", "4", { name = "Moss", color = 1, emblem = "ant" })
		local me, p = g.join("Ann", 1)
		g.hold(me, "stump_1")
		g.leave(p)
		g.Territory.takeBack(wild, "stump_1")
		g.Territory.release("stump_1") -- its flag comes down
		me, p = g.join("Ann", 1)
		local sugar = me.data.sugar
		t.ok(g.h:request(p, "TakeLandBack", true))
		t.eq(me.data.sugar, sugar)
		g.h:assertClean()
	end,

	["the card: after the welcome, shows what became of each place, and one press does it"] = function(t)
		for _, size in { { 812, 375, true }, { 375, 667, true }, { 1920, 1080, false } } do
			local viewport = roblox.Vector2.new(size[1], size[2])
			local g = boot({ viewport = viewport })
			local h = g.h
			local input = h:service("UserInputService")._props
			input.TouchEnabled, input.MouseEnabled = size[3], not size[3]
			local me, p = g.join("Ann", 1)
			g.hold(me, "stump_1", "dew_2", "twig_1")
			me.data.settings.walksDone = "abcdefghijklmnopqrstuvwxyz"
			me.data.stats.play = 5000
			g.leave(p)
			local bob = g.join("Bob", 2)
			g.Territory.takeBack(bob, "dew_2")
			h:advance(100)
			p = h:join("Ann", 1)
			h:advance(0.5)
			h:runScripts("client", p)
			me = g.Colonies.get(p)
			local function dialog(words)
				for _, d in p.PlayerGui.Overlay.Root:GetDescendants() do
					if d:IsA("TextLabel") and d.Text:find(words, 1, true) then
						return d
					end
				end
				return nil
			end
			h:advance(4)
			h:assertClean()
			t.ok(dialog("you were away"), "the welcome comes first")
			t.eq(dialog("Nobody owns this now"), nil)
			local function press(name)
				h:fire(p.PlayerGui.Overlay.Root:FindFirstChild(name, true), "Activated")
				h:advance(1)
			end
			for _ = 1, 3 do
				if dialog("you were away") then
					press("Close")
				end
			end
			h:advance(8)
			t.ok(dialog("Nobody owns this now"), "then the land")
			t.ok(dialog("Bob has it now"))
			press("Close")
			t.eq(dialog("Nobody owns this now"), nil)
			t.ok(me.data.derived.landBack, "closing it is no answer")
			h:advance(135)
			t.ok(dialog("Nobody owns this now"), "once more")
			press("Glint")
			t.eq(g.owner("stump_1"), "1")
			t.eq(dialog("Nobody owns this now"), nil)
			h:assertClean()
		end
	end,
}
