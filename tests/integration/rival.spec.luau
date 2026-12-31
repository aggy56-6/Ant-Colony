-- The rival: a wild colony that a newer player is asked to beat, only while there is one, and never something to be stuck on.
local roblox = require("@lune/roblox")
local Harness = require("../harness")

local function boot(options)
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	local g = {
		h = h,
		Colonies = h:serverModule("Services/ColonyService"),
		Units = h:serverModule("Services/UnitService"),
		Buildings = h:serverModule("Services/BuildingService"),
		Bots = h:serverModule("Services/BotService"),
		World = h:serverModule("World"),
		Config = h:shared("Config/Bots"),
		Defs = h:shared("Config/Buildings"),
		Grid = h:shared("Logic/Grid"),
		Goals = h:shared("Config/Goals"),
		Territory = h:serverModule("Services/TerritoryService"),
	}
	g.h:serverModule("Services/EventService") -- no event may lend anybody a hand
	g.World.set({ "event", "nextAt" }, 1e12)
	-- Past the tutorial, still protected, after `play` seconds
	function g.join(id, play, barracks)
		local p = h:join("P" .. id, id)
		h:advance(0.5)
		h:settle(p)
		h:serverModule("Services/ColonyService").get(p).data.stats.rival = nil
		local colony = g.Colonies.get(p)
		colony.data.stats.play = play
		h:request(p, "Ready")
		colony.effects = {}
		local effect = colony.effect
		colony.effect = function(self, name, data)
			table.insert(self.effects, name)
			effect(self, name, data)
		end
		for _, building in barracks or {} do
			local def = g.Defs.get(building)
			local x, z =
				g.Grid.nearestFree(g.Defs.byId, colony.data.land, colony.data.buildings, def, 20, 14, 0)
			g.Buildings.addItem(colony, building, 1)
			assert(h:request(p, "Place", building, x, z, 0))
		end
		g.Buildings.finishDigging(colony)
		return colony, p
	end
	function g.rival(colony)
		return colony.data.derived.rival
	end
	-- Everything before the rival is done
	function g.reach(colony)
		for _, goal in g.Goals.list do
			if goal.id == "rival" then
				break
			end
			colony.data.claims[g.Goals.claimKey(goal.id)] = true
		end
	end
	function g.beat(colony, slot)
		g.World.set({ "territories", "home_" .. slot, "owner" }, colony.id)
		h:serverModule("Bus").territoryChanged:Fire("home_" .. slot, colony.id, nil)
	end
	return g
end
local function count(list, name)
	local n = 0
	for _, entry in list do
		n += if entry == name then 1 else 0
	end
	return n
end
local function after(g, me) -- which goal comes next, and which one is announced behind quest's predecessor
	return g.Goals.current(me.data).id
end

return {
	["an army that is sent to a mound stays by the flag instead of chasing every ant to the gate"] = function(
		t
	)
		local g = boot()
		g.Bots.set(3)
		g.h:advance(200)
		local dens = table.create(6, "soldier_den")
		local me, p = g.join(1, 1000, dens)
		me.data.stats.rival = 1
		g.h:advance(300)
		local slot: string? = nil
		for i = 1, 6 do
			local colony = g.Colonies.bySlot(tostring(i))
			slot = if colony and colony.wild then tostring(i) else slot
		end
		local home = "home_" .. t.ok(slot)
		t.ok(g.h:request(p, "SendArmy", "1", home))
		local zone, took = g.Units.sim.zones[home], 0
		while g.World.root.territories[home].owner ~= me.id and took < 200 do
			g.h:advance(5)
			took += 5
			local flag = g.World.root.territories[home].progress
			for _, u in g.Units.sim.units do
				local far = math.sqrt((u.x - zone.x) ^ 2 + (u.z - zone.z) ^ 2)
				if u.alive and u.owner == me.id and u.target and flag > 0 and far < 125 then
					t.ok(far < zone.radius + 50, `chases {math.floor(far)} studs from the flag`)
				end
			end
		end
		t.ok(took < 200, "it was fought there for ten minutes and more")
		g.h:assertClean()
	end,
	["a rival comes after ten minutes of play; the goal has its name and leads to its mound"] = function(t)
		local g = boot()
		local me = g.join(1, 450)
		g.reach(me)
		g.Bots.set(2)
		g.h:advance(60)
		t.eq(g.rival(me), nil, "not yet")
		t.eq(after(g, me), "quest_1", "stepped over until then")
		g.h:advance(120)
		local rival = t.ok(g.rival(me))
		t.eq(rival.fresh, true)
		local plot = g.World.root.plots[rival.slot]
		t.ok(plot.wild and plot.name:find(rival.name, 1, true))
		local goal = g.Goals.current(me.data)
		t.eq(goal.id, "rival")
		t.eq(goal.text, `Beat {rival.name}'s mound`)
		t.eq(goal.tab, "home_" .. rival.slot)
		t.eq(g.Goals.following(me.data, goal).id, "quest_1")
		local before = g.Goals.list[table.find(g.Goals.list, g.Goals.byId.rival) - 1]
		t.eq(g.Goals.following(me.data, before).id, "rival")
		t.eq(g.Goals.byId.rival.text, "Beat your rival", "the list itself stays as it is")
		g.h:assertClean()
	end,

	["the armies of the first half hour take its mound"] = function(t)
		for i, army in
			{
				{ "sentry_mound", "soldier_den" },
				{ "sentry_mound", "soldier_den", "soldier_den" },
				{ "sentry_mound", "soldier_den", "spitter_perch" }, -- everybody here can hit fliers
				{ "sentry_mound", "soldier_den", "spitter_perch", "beetle_stable" },
			}
		do
			local g = boot({ seed = 20 + i })
			local me, p = g.join(1, 600, army)
			g.reach(me)
			g.h:advance(500, 0.25)
			local rival = t.ok(g.rival(me))
			local foe = g.Colonies.bySlot(rival.slot)
			t.ok(foe.data.derived.soldiers > 0 and g.Units.strength(foe) > 0, "it does fight")
			local home, amber, sugar = "home_" .. rival.slot, me.data.amber, me.data.sugar
			t.eq(g.h:request(p, "SendArmy", "1", home), true)
			local took
			for second = 1, 480 do
				g.h:advance(1)
				if (me.data.stats.rival or 0) > 0 then
					took = second
					break
				end
			end
			t.ok(took, `army {i} never won`)
			t.eq(g.World.root.territories[home].owner, "1")
			t.ok(me.data.amber >= amber + g.Config.rival.amber)
			t.ok(me.data.sugar >= sugar + g.Config.rival.sugar.floor)
			t.eq(me.data.inventory[g.Config.rival.building], 1)
			t.eq(count(me.effects, "rivalBeaten"), 1)
			t.eq(g.rival(me), nil)
			t.ok(g.h:request(p, "ClaimGoal", "rival"))
			g.h:advance(400)
			t.eq(g.rival(me), nil, "once is enough")
			t.ok(me.data.protection > 0, "and it costs no protection")
			g.h:assertClean()
		end
	end,

	["a horde waits at the mound, though the army is away; and it fights for the mound even under another flag"] = function(
		t
	)
		local g = boot()
		local me = g.join(1, 600, { "sentry_mound", "soldier_den" })
		g.reach(me)
		g.h:advance(400, 0.25)
		local rival = t.ok(g.rival(me))
		local foe, home = g.Colonies.bySlot(rival.slot), "home_" .. rival.slot
		local sim = g.Units.sim
		local function keepers()
			local n = 0
			for _, u in sim.units do
				if u.alive and u.keeper and u.owner == foe.id then
					t.eq(u.zone and u.zone.id, home)
					n += 1
				end
			end
			return n
		end
		t.ok(keepers() >= g.Config.rival.KEEPERS - 2, `{keepers()} at the mound`)
		-- somebody still protected holds the flag there: the owners fight all the same
		t.ok(me.data.protection > 0)
		g.World.set({ "territories", home, "owner" }, me.id)
		sim.zones[home].owner = me.id
		local mine, theirs
		for _, u in sim.units do
			mine = if u.owner == me.id then u else mine
			theirs = if u.keeper and u.owner == foe.id then u else theirs
		end
		mine.goal = sim.zones[home]
		t.ok(sim:hostile(mine, theirs) and sim:hostile(theirs, mine))
		mine.goal = nil
		t.eq(sim:hostile(mine, theirs), false, "but not at home")
		g.h:assertClean()
	end,

	["the army on its way to a wild mound can be watched with one press, whoever sent it"] = function(t)
		local h = Harness.new({ viewport = roblox.Vector2.new(1366, 768) })
		h:runScripts("server")
		h:advance(0.1)
		h:serverModule("World").set({ "event", "nextAt" }, 1e12)
		local p = h:join("Nina", 7)
		h:advance(0.5)
		h:settle(p)
		local colony = h:serverModule("Services/ColonyService").get(p)
		colony.data.research.done.forage_1 = true
		colony.data.settings.walksDone = "abcdefghijklmnopqrstuvwxyz"
		local Buildings = h:serverModule("Services/BuildingService")
		Buildings.addItem(colony, "soldier_den", 1)
		h:runScripts("client", p)
		h:advance(2)
		local Defs = h:shared("Config/Buildings")
		local def, data = Defs.get("soldier_den"), colony.data
		local x, z = h:shared("Logic/Grid").nearestFree(Defs.byId, data.land, data.buildings, def, 20, 14, 0)
		t.ok(h:request(p, "Place", "soldier_den", x, z, 0))
		Buildings.finishDigging(colony)
		h:serverModule("Services/BotService").set(1)
		h:advance(30)
		local slot
		for id, plot in h:serverModule("World").root.plots do
			slot = if plot.wild then id else slot
		end
		t.ok(h:request(p, "SendArmy", "1", "home_" .. slot))
		local watched
		h:find("StarterPlayer/StarterPlayerScripts/Client/Bridge", h:env("client", p)).watch
			:Connect(function(key)
				watched = key
			end)
		local action
		for _ = 1, 20 do
			h:advance(0.5)
			local guide = p.PlayerGui:FindFirstChild("Guide")
			action = guide and guide:FindFirstChild("Action", true)
			if action and action.Visible then
				break
			end
		end
		h:fire(t.ok(action, "it is offered"), "Activated")
		h:advance(1)
		t.eq(watched, "1")
		h:assertClean()
	end,

	["driven out of a wild mound, the army comes home instead of marching on the stronger colony by itself"] = function(
		t
	)
		local g = boot()
		local me, p = g.join(1, 600, { "soldier_den" })
		g.reach(me)
		g.h:advance(120, 0.25)
		local slot = t.ok(g.rival(me)).slot
		local home = "home_" .. slot
		local said = {}
		local toast = me.toast
		me.toast = function(self, kind, text)
			table.insert(said, text)
			toast(self, kind, text)
		end
		assert(g.h:request(p, "SendArmy", "1", home))
		-- it was taken; now those who live there come back at the few who hold it
		g.World.set({ "territories", home, "owner" }, me.id)
		g.World.set({ "territories", home, "progress" }, 1)
		g.Units.sim.zones[home].owner = me.id
		for _ = 1, 600 do
			g.h:advance(1, 0.25)
			if g.World.root.territories[home].owner == nil then
				break
			end
		end
		t.eq(g.World.root.territories[home].owner, nil, "won back")
		t.eq(me.data.armies["1"].target, nil)
		t.ok(table.concat(said, "/"):find("took their mound back. Your army comes home!", 1, true))
		g.h:assertClean()
	end,

	["a full server has no rival, and the goal is stepped over"] = function(t)
		local g = boot()
		local people = {}
		for i = 1, 6 do
			people[i] = g.join(i, 3600)
			g.reach(people[i])
		end
		g.h:advance(300)
		t.eq(g.Bots.count(), 0)
		for _, me in people do
			t.eq(g.rival(me), nil)
			t.eq(after(g, me), "quest_1")
			local before = g.Goals.list[table.find(g.Goals.list, g.Goals.byId.rival) - 1]
			t.eq(g.Goals.following(me.data, before).id, "quest_1")
			for _, goal in g.Goals.list do -- nor does it stand there at the very end
				me.data.claims[g.Goals.claimKey(goal.id)] = goal.id ~= "rival" or nil
			end
			t.eq(g.Goals.current(me.data), nil)
		end
		g.h:assertClean()
	end,

	["its plot is taken midway: it ends without a word, and comes back with the next wild colony"] = function(
		t
	)
		local g = boot()
		local me, p = g.join(1, 3600, { "sentry_mound", "soldier_den" })
		g.reach(me)
		local others = {}
		for i = 2, 4 do
			others[i] = select(2, g.join(i, 0))
		end
		g.h:advance(200)
		t.eq(g.Bots.count(), 1)
		local rival = t.ok(g.rival(me))
		t.ok(g.h:request(p, "SendArmy", "1", "home_" .. rival.slot))
		g.h:advance(10)
		local said = {}
		local toast = me.toast
		me.toast = function(self, kind, text)
			table.insert(said, text)
			toast(self, kind, text)
		end
		local sugar, amber = me.data.sugar, me.data.amber
		others[5] = select(2, g.join(5, 0))
		t.eq(g.Bots.count(), 0, "made room")
		t.eq(g.rival(me), nil)
		t.eq(after(g, me), "quest_1")
		g.h:advance(5)
		t.eq(me.data.armies["1"].target, nil, "the army goes home")
		for _, text in said do
			t.ok(not text:find(rival.name, 1, true), text)
		end
		t.ok(me.data.sugar >= sugar and me.data.amber >= amber)
		t.eq((me.data.stats.rival or 0), 0)
		-- somebody leaves
		g.h:leave(others[5])
		g.h:advance(200)
		local again = t.ok(g.rival(me), "a new one")
		t.eq(again.fresh, false, "no second announcement")
		t.eq(after(g, me), "rival")
		g.h:assertClean()
	end,

	["when somebody else beats it first, another one takes its place; whoever helped has won too"] = function(
		t
	)
		local g = boot()
		g.Config.MOVED_ON = 1e6
		local people = { g.join(1, 3600), g.join(2, 3600), (g.join(3, 3600)) }
		g.Bots.set(2)
		g.h:advance(10)
		-- two of the three share one; the third has the other
		local with = {}
		for _, me in people do
			local slot = g.rival(me).slot
			with[slot] = with[slot] or {}
			table.insert(with[slot], me)
		end
		local shared, other
		for slot, list in with do
			if #list == 2 then
				shared = slot
			else
				other = list[1]
			end
		end
		t.ok(shared and other, "no two share one while there are enough")
		local rivalOf, c = with[shared][1], with[shared][2]
		g.beat(other, shared)
		t.eq((other.data.stats.rival or 0), 0, "it was not theirs")
		g.h:advance(4)
		t.ok(g.rival(c) and g.rival(c).slot ~= shared)
		t.ok(g.rival(rivalOf).slot ~= shared)
		local last = g.rival(c).slot
		g.beat(other, last)
		t.eq(other.data.stats.rival, 1)
		g.h:advance(4)
		t.eq(g.rival(c), nil, "none left")
		t.eq(g.rival(rivalOf), nil)
		-- both on the mound when it falls
		g.World.set({ "territories", "home_" .. last, "owner" }, nil)
		g.h:advance(4)
		t.eq(g.rival(c).slot, last)
		t.eq(g.rival(rivalOf).slot, last)
		local zone = g.Units.sim.zones["home_" .. last]
		g.Units.conjure(c, "soldier", 1, 100, 60, zone.x, zone.z, zone)
		g.h:advance(2)
		g.beat(rivalOf, last)
		t.eq(c.data.stats.rival, 1, "helped")
		t.eq(rivalOf.data.stats.rival, 1)
		g.h:assertClean()
	end,

	["whoever can't manage it gets an easier one, and after a while the next goals"] = function(t)
		local g = boot()
		local me = g.join(1, 600, { "sentry_mound", "soldier_den", "beetle_stable", "beetle_stable" })
		g.reach(me)
		g.Bots.set(1)
		g.h:advance(200)
		local foe = g.Colonies.bySlot(g.rival(me).slot)
		local strong = g.Units.strength(foe)
		t.eq(after(g, me), "rival")
		g.h:advance(g.Config.rival.PATIENCE, 0.25)
		t.ok(g.Units.strength(foe) < strong * 0.75, `{strong} to {g.Units.strength(foe)}`)
		t.eq(after(g, me), "quest_1", "it holds nobody up")
		t.ok(g.rival(me), "but can still be beaten")
		for _, goal in g.Goals.list do
			me.data.claims[g.Goals.claimKey(goal.id)] = goal.id ~= "rival" or nil
		end
		t.eq(after(g, me), "rival", "after all the others")
		g.h:assertClean()
	end,

	["it is announced once, on a card that shows where it lives"] = function(t)
		local h = Harness.new({ viewport = roblox.Vector2.new(1366, 768) })
		h:runScripts("server")
		h:advance(0.1)
		h:serverModule("World").set({ "event", "nextAt" }, 1e12)
		local p = h:join("Nina", 7)
		h:advance(0.5)
		h:settle(p)
		h:serverModule("Services/ColonyService").get(p).data.stats.rival = nil
		local colony = h:serverModule("Services/ColonyService").get(p)
		colony.data.settings.walksDone = "abcdefghijklmnopqrstuvwxyz"
		colony.data.settings.tipsShown = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
		h:runScripts("client", p)
		h:advance(3)
		h:serverModule("Services/BotService").set(1)
		local env = h:env("client", p)
		local Bridge = h:find("StarterPlayer/StarterPlayerScripts/Client/Bridge", env)
		local opened, place
		Bridge.open:Connect(function(name, detail)
			opened, place = name, detail
		end)
		local function card()
			local gui = p.PlayerGui:FindFirstChild("EventNews")
			return gui and gui:FindFirstChild("EventPopup", true)
		end
		for _ = 1, 60 do
			if card() then
				break
			end
			h:advance(1)
		end
		local rival = colony.data.derived.rival
		t.eq(t.ok(card()):FindFirstChild("Title", true).Text, `{rival.name} wants your land!`)
		h:fire(card():FindFirstChild("Go", true), "Activated")
		h:advance(1)
		t.eq(opened, "colony")
		t.eq(place, "home_" .. rival.slot)
		Bridge.open:Fire(nil)
		h:advance(20)
		t.eq(card(), nil, "once")
		h:assertClean()
	end,
}
