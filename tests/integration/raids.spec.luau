-- Raids on players, wild ants that win land back, wild colonies that learn, and what beating a player's base brings.
local Harness = require("../harness")

local STRONG = { "bullet_den", "bullet_den", "beetle_stable", "soldier_den" }
local function boot(options)
	local h = Harness.new(options or {})
	h:runScripts("server")
	h:advance(0.1)
	local g = {
		h = h,
		Colonies = h:serverModule("Services/ColonyService"),
		Units = h:serverModule("Services/UnitService"),
		Bots = h:serverModule("Services/BotService"),
		Raids = h:serverModule("Services/RaidService"),
		Bus = h:serverModule("Bus"),
		World = h:serverModule("World"),
		Config = h:shared("Config/Raids"),
	}
	local uid = 500
	local function put(colony, id, x, z)
		uid += 1
		local b = { id = id, x = x, z = z, rot = 0, built = true, stored = 0, lastTick = 0, worker = false }
		colony:set({ "buildings", tostring(uid) }, b)
		return b
	end
	-- `barracks` stand ready; `new` keeps the protection
	function g.join(id, barracks, new)
		local p = h:join("P" .. id, id)
		h:advance(0.5)
		local colony = g.Colonies.get(p)
		h:settle(p)
		colony.data.research.done.forage_1 = true -- the first lesson is behind them
		if not new then
			colony.data.protection = 0
		end
		h:request(p, "Ready")
		colony.heard = {}
		local toast = colony.toast
		colony.toast = function(self, kind, text)
			table.insert(self.heard, text)
			toast(self, kind, text)
		end
		for i, den in barracks do
			put(colony, den, 14 + i * 10, 2)
		end
		g.Bus.buildingsChanged:Fire(colony)
		h:advance(6)
		return colony, p
	end
	function g.land(id)
		return g.World.root.territories[id]
	end
	-- Theirs without a fight
	function g.own(colony, id)
		for _, u in table.clone(g.Units.sim.units) do
			if u.owner == "neutral" and u.goal and u.goal.id == id then
				g.Units.sim:remove(u)
			end
		end
		g.World.set({ "territories", id, "progress" }, 1)
		g.World.set({ "territories", id, "owner" }, colony.id)
		g.Units.sim.zones[id].owner = colony.id
	end
	function g.raid()
		local _, raid = next(g.World.root.raids)
		return raid
	end
	function g.heard(colony, words)
		for _, text in colony.heard do
			if text:find(words) then
				return text
			end
		end
		return nil
	end
	-- A granary with so many crumbs in it
	function g.fill(colony, amount)
		local b = put(colony, "granary", 40, 30)
		b.goods = { crumbs = amount }
		g.Bus.buildingsChanged:Fire(colony)
		return b
	end
	return g
end

return {
	["the land of an established player is raided every four to eight minutes, a new one never, and no building is lost"] = function(
		t
	)
		local g = boot({ seed = 2 })
		local me, new = g.join(1, STRONG), g.join(2, STRONG, true)
		new.data.protection = 5000
		g.Bots.set(3)
		-- they hold it whatever comes
		me:setSource("test", {
			{ stat = "unit.damage", op = "mult", value = 20 },
			{ stat = "unit.hp", op = "mult", value = 20 },
		})
		g.own(me, "dew_1")
		g.h:request(me.player, "SendArmy", "1", "dew_1")
		local first, last, seen, count = nil, 0, {}, 0
		for _ = 1, 2400 do
			g.h:advance(1)
			local now = 0
			for id, raid in g.World.root.raids do
				now += 1
				t.eq(raid.victim, "1")
				t.eq(raid.place, "dew_1", "never the mound")
				if not seen[id] then
					seen[id] = true
					first, last = first or g.h.time, g.h.time
					count += 1
				end
			end
			t.ok(now <= 2)
		end
		t.ok(first > 180, "a moment of peace after joining")
		local gap = (last - first) / (count - 1)
		t.ok(gap >= 235 and gap <= 480, `one every {gap} s`)
		t.ok(g.heard(me, "^You beat .+ Sugar$"))
		local left = 0
		for uid in me.data.buildings do
			left += if tonumber(uid) > 500 then 1 else 0
		end
		t.eq(left, #STRONG)
		t.eq(g.land("home_1").owner, nil, "nor the mound")
		g.h:assertClean()
	end,

	["an attack waits for a walkthrough, but not for ever"] = function(t)
		local g = boot({ bots = false })
		local me = g.join(1, STRONG)
		me.joinedAt -= 1000
		g.own(me, "dew_1")
		me.data.settings.walk = "a1"
		local waited = 0
		while not g.raid() and waited < 500 do
			g.h:advance(2)
			waited += 2
		end
		t.ok(waited >= 300 and waited < 450, `{waited} s`)
		g.h:assertClean()
	end,

	["land nobody defends is lost, can be won back, and a pause follows"] = function(t)
		local g = boot()
		local me, p = g.join(1, STRONG)
		g.Bots.set(1)
		me.joinedAt -= 1000 -- has been here for a while
		g.h:advance(40)
		g.own(me, "dew_1")
		t.ok(g.Raids.now(me, true))
		t.eq(g.raid().place, "dew_1")
		t.ok(g.raid().arrives > g.h.epoch + g.h.time, "announced")
		for _ = 1, 260 do
			g.h:advance(1)
			if g.land("dew_1").owner ~= "1" then
				break
			end
		end
		t.ok(g.land("dew_1").owner ~= "1", "the flag came down")
		g.h:request(p, "SendArmy", "1", "dew_1")
		local back = false
		for _ = 1, g.Config.LOSS_PAUSE - 5 do
			g.h:advance(1)
			t.eq(g.raid(), nil)
			back = back or g.land("dew_1").owner == "1"
		end
		t.ok(back, "won back")
		t.ok(g.Config.pause(2) > g.Config.pause(1) and g.Config.pause(9) == g.Config.LOSS_MOST)
		t.ok(g.Config.share(g.Config.big, 1000, 2, 1) < g.Config.share(g.Config.big, 1000, 0, 1))
		g.h:assertClean()
	end,

	["after a prestige wild colonies come sooner, stronger and for the mound, and leave it again"] = function(
		t
	)
		local g = boot()
		local Raids = g.Config
		local me = g.join(1, STRONG)
		g.Bots.set(2)
		me.joinedAt -= 1000
		me.data.prestige.level = 1
		me:setSource("test", { -- too weak to win it back
			{ stat = "unit.damage", op = "mult", value = 0.001 },
			{ stat = "unit.hp", op = "mult", value = 0.001 },
		})
		g.h:advance(40)
		t.ok(g.raid() or g.Raids.now(me, true), "somebody comes, although there is no land")
		t.eq(g.raid().place, "home_1")
		local taken, back = nil, nil
		for _ = 1, 700 do
			g.h:advance(1)
			local owner = g.land("home_1").owner
			if owner and not taken then
				taken = g.h.time
			elseif taken and not owner then
				back = g.h.time
				break
			end
		end
		t.ok(taken, "it was taken")
		t.ok(g.heard(me, "has taken over your mound"))
		t.ok(back and back - taken <= Raids.bold.keep + 10, "and they left by themselves")
		t.ok(g.heard(me, "left your mound"))
		t.ok(Raids.share(Raids.small, 1000, 0, 1, 1) > Raids.share(Raids.small, 1000, 0, 1, 0))
		g.h:assertClean()
	end,

	["a mound that is defended stays its owner's, and that pays"] = function(t)
		local g = boot()
		local me = g.join(1, STRONG)
		g.Bots.set(2)
		me.joinedAt -= 1000
		me.data.prestige.level = 1
		me:setSource("test", {
			{ stat = "unit.damage", op = "mult", value = 20 },
			{ stat = "unit.hp", op = "mult", value = 20 },
		})
		for _ = 1, 700 do
			g.h:advance(1)
			t.eq(g.land("home_1").owner, nil)
		end
		t.ok(g.heard(me, "^You beat .+ Sugar$"))
		g.h:assertClean()
	end,

	["before the first prestige a player's own mound is never attacked"] = function(t)
		local g = boot()
		local me = g.join(1, STRONG)
		g.Bots.set(3)
		me.joinedAt -= 1000
		g.h:advance(40)
		t.eq(g.Raids.now(me, true), false, "nothing to win from someone without land")
		for _ = 1, 600 do
			g.h:advance(1)
			t.eq(g.raid(), nil)
			t.eq(g.land("home_1").capturer, nil)
		end
		g.h:assertClean()
	end,

	["a colony of level V whose mound falls is wiped out: a prize, an empty plot, and later a stranger"] = function(
		t
	)
		local g = boot()
		local me, other = g.join(1, STRONG), g.join(2, STRONG)
		g.Bots.set(1)
		g.h:advance(40)
		local L, W = g.Config.level, g.h:shared("Config/Bots").wiped
		local first = g.Bots.senders()[1]
		local id, slot, name = first.colony.id, first.colony.slot, (first.name:gsub(" I$", ""))
		local function fall()
			local home = "home_" .. slot
			g.World.set({ "territories", home, "owner" }, me.id)
			g.Bus.territoryChanged:Fire(home, me.id, nil)
			g.h:advance(0.2)
		end
		for level = 1, L.MOST - 1 do -- each fall teaches it something
			t.eq(g.Bots.senders()[1].level, level)
			fall()
			t.ok(g.Colonies.resident(id), "it lives on")
			g.World.set({ "territories", "home_" .. slot, "owner" }, nil)
			g.h:advance(200)
			if not g.Colonies.resident(id) then
				error("gone too early")
			end
		end
		local V = g.Bots.senders()[1]
		t.eq(V.level, L.MOST)
		local sugar = me.data.sugar
		fall()
		t.eq(g.Colonies.resident(id), nil, "gone")
		t.eq(g.World.root.plots[slot].owner, nil)
		t.eq(g.land("home_" .. slot).owner, nil)
		t.ok(me.data.sugar >= sugar + W.bonus.floor)
		t.ok(g.heard(me, `^You wiped out {name} V for good`))
		t.ok(g.heard(other, `wiped out {name} V! It is gone for good`), "everybody hears it")
		g.h:advance(W.EMPTY - 60)
		t.eq(g.Bots.count(), 0, "a long quiet")
		g.h:advance(300)
		t.eq(g.Bots.count(), 1)
		local new = g.Bots.senders()[1] or t.ok(nil, "somebody new")
		t.eq(new.level, 1)
		t.ok(new.name ~= name .. " I")
		g.h:assertClean()
	end,

	["wild ants come back for the Picnic: held it pays, empty it is lost"] = function(t)
		local g = boot({ bots = false })
		local me, p = g.join(1, STRONG)
		g.World.set({ "event", "nextAt" }, g.h.epoch + 1e6) -- a boss at the Picnic keeps its garrison away
		g.own(me, "picnic")
		g.h:request(p, "SendArmy", "1", "picnic")
		local Territory = g.h:serverModule("Services/TerritoryService")
		local Lineup = g.h:shared("Logic/Lineup")
		t.ok(
			Lineup.strength(Territory.retakers("picnic", "1", 5))
				> Lineup.strength(Territory.retakers("picnic", "1", 1)),
			"it gets harder"
		)
		g.h:shared("Config/Territories").kinds.Picnic.retake.every = { 60, 60 }
		g.h:advance(180)
		local function untilRaid()
			for _ = 1, 200 do
				g.h:advance(1)
				if g.raid() then
					return g.raid()
				end
			end
			return nil
		end
		me:setSource("test", {
			{ stat = "unit.damage", op = "mult", value = 20 },
			{ stat = "unit.hp", op = "mult", value = 20 },
		})
		local raid = if g.raid() then g.raid() else t.ok(untilRaid(), "they came")
		t.eq(raid.by, "Wild ants")
		t.eq(raid.big, true)
		g.h:advance(90)
		t.eq(g.land("picnic").owner, "1", "held")
		t.ok(g.heard(me, "You beat Wild ants"), "and paid for")
		me:setSource("test", {})
		g.h:request(p, "SendArmy", "1", nil)
		local lost = false
		for _ = 1, 500 do
			g.h:advance(1)
			lost = lost or g.land("picnic").owner == nil
		end
		t.ok(lost, "lost with nobody there")
		t.eq(g.land("picnic").capturer, nil)
		t.ok(g.land("picnic").defenders > 5, "its garrison is back")
		g.h:assertClean()
	end,

	["a beaten wild colony learns, shows it and comes back with it"] = function(t)
		local g = boot()
		local me = g.join(1, STRONG)
		g.Bots.set(1)
		g.h:advance(40)
		local L = g.Config.level
		local function sender()
			return g.Bots.senders()[1]
		end
		local id, slot, name = sender().colony.id, sender().colony.slot, (sender().name:gsub(" I$", ""))
		t.eq(sender().level, 1)
		g.Bots.learn(id, L.mound)
		t.eq(sender().name, name .. " II")
		t.ok(g.heard(me, `{name} evolved to level II: Medium!`))
		t.eq(g.World.root.plots[slot].name, `Wild {name} II`)
		t.eq(g.World.root.plots[slot].level, 2)
		for _ = 1, 20 do
			g.Bots.learn(id, L.mound)
		end
		t.eq(sender().level, L.MOST, "there is a top")
		for _ = 1, 30 do
			g.Bots.learn(id, L.win)
		end
		t.eq(sender().level, 1, "and a way down")
		g.Bots.learn(id, L.mound)
		-- driven out for good
		g.World.set({ "territories", "home_" .. slot, "owner" }, me.id)
		g.h:advance(g.h:shared("Config/Bots").MOVED_ON + 5)
		t.eq(g.Colonies.resident(id), nil)
		g.h:advance(200)
		t.ok(g.heard(me, `{name} II is back! Medium this time`))
		g.h:assertClean()
	end,

	["beating a player's base pays by rules that friends can't milk, and the loser may hit back"] = function(
		t
	)
		local g = boot({ bots = false })
		local a, b = g.join(1, STRONG), g.join(2, STRONG)
		local S = g.Config.spoils
		local store = g.fill(b, 100000)
		local function beat(winner, loser, fallen)
			local sugar = winner.data.sugar
			g.Bus.conquered:Fire(winner, "home_" .. loser.slot, loser.id, fallen)
			return winner.data.sugar - sugar
		end
		t.eq(beat(a, b, 0), 0, "nobody defended it")
		t.eq(beat(a, b, 5), S.prize.floor, "no more than the winner's own income allows")
		local left = store.goods.crumbs
		t.ok(left < 100000 and left > 100000 * (1 - S.SHARE), "and the loser loses no more than that")
		t.eq(beat(a, b, 5), 0, "nothing more to take for a while")
		t.ok(g.World.root.plots[b.slot].beatenTill)
		t.ok(a.data.derived.spoils)
		-- revenge
		t.eq(b.data.derived.revenge.id, a.id)
		g.fill(a, 100000)
		t.eq(beat(b, a, 0), math.floor(S.prize.floor * S.REVENGE_TIMES))
		t.eq(b.data.derived.revenge, nil)
		t.eq(a.data.derived.revenge, nil, "is not avenged in turn")
		-- far weaker
		a:setSource("test", {
			{ stat = "unit.damage", op = "mult", value = 1000 },
			{ stat = "unit.hp", op = "mult", value = 1000 },
		})
		g.h:advance(6)
		t.eq(beat(a, b, 5), 0)
		t.ok(g.heard(a, "far weaker"))
		g.h:assertClean()
	end,

	["the player sees who is coming, and one tap sends every army there"] = function(t)
		local g = boot()
		local me, p = g.join(1, STRONG)
		g.h:runScripts("client", p)
		g.h:advance(8)
		g.own(me, "dew_1")
		-- a second army somewhere else, and a third without soldiers
		me:setSource("test", { { stat = "army.slots", op = "add", value = 2 } })
		g.h:advance(0.5)
		for uid, b in me.data.buildings do
			if b.id == "soldier_den" then
				t.ok(g.h:request(p, "AssignBarracks", uid, "2"))
			end
		end
		t.ok(g.h:request(p, "SendArmy", "2", "twig_1"))
		g.Bots.set(1)
		g.h:advance(40)
		t.ok(g.Raids.now(me, true))
		g.h:advance(1)
		local gui = t.ok(p.PlayerGui:FindFirstChild("Raid"))
		local card = t.ok(gui:FindFirstChild("RaidCard", true))
		local title = card:FindFirstChild("Title", true).Text
		t.ok(title:find("is coming for Drip Well!$"), title)
		t.ok(p.PlayerGui:FindFirstChild("RaidMark"), "and a mark over the place")
		g.h:fire(card:FindFirstChild("Defend", true), "Activated")
		g.h:advance(2)
		t.eq(me.data.armies["1"].target, "dew_1")
		t.eq(me.data.armies["2"].target, "dew_1", "the other one too")
		t.eq(me.data.armies["3"].target, nil, "nobody in it")
		local told = false
		for _, d in p.PlayerGui:GetDescendants() do
			told = told
				or d:IsA("TextLabel") and d.Text:find("All 2 armies march to Drip Well!", 1, true) ~= nil
		end
		t.ok(told, "the toast")
		t.eq(g.h:request(p, "Defend", "nowhere"), false)
		t.ok(g.h:request(p, "Defend", "home_1"))
		t.eq(me.data.armies["2"].target, nil, "to one's own mound they come home")
		t.eq(p.PlayerGui:FindFirstChild("Raid"), nil, "answered")
		g.h:assertClean()
	end,
}
