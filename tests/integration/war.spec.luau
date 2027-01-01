local Harness = require("../harness")

-- A yard with `count` players who are ready, plus shortcuts into the server.
local function boot(count, veterans, seed)
	local h = Harness.new({ seed = seed })
	h:runScripts("server")
	h:advance(0.1)
	local g = {
		h = h,
		Colonies = h:serverModule("Services/ColonyService"),
		Units = h:serverModule("Services/UnitService"),
		Territory = h:serverModule("Services/TerritoryService"),
		Events = h:serverModule("Services/EventService"),
		Bus = h:serverModule("Bus"),
		World = h:serverModule("World"),
		Game = h:shared("Config/Game"),
		Codec = h:shared("Net/UnitCodec"),
		players = {},
		colonies = {},
		metrics = {},
	}
	g.Bus.metric:Connect(function(colony, metric, amount, arg)
		local key = `{colony.id}:{metric}:{arg or ""}`
		g.metrics[key] = (g.metrics[key] or 0) + amount
	end)
	for i = 1, count do
		g.players[i] = h:join("P" .. i, i)
		h:advance(0.5)
		g.colonies[i] = g.Colonies.get(g.players[i])
		h:request(g.players[i], "Ready")
		if veterans then
			g.colonies[i].data.protection = 0
		end
	end
	h:advance(0.3)
	-- Drops a finished building on the plot
	local uid = 500
	function g.build(i, id, x, z)
		uid += 1
		local key = tostring(uid)
		g.colonies[i]:set({ "buildings", key }, {
			id = id,
			x = x or 16 + (uid * 9) % 24,
			z = z or 2,
			rot = 0,
			built = true,
			stored = 0,
			lastTick = 0,
			worker = false,
		})
		g.Bus.buildingsChanged:Fire(g.colonies[i])
		return key
	end
	function g.living(i)
		local n = 0
		for _, u in g.Units.sim.units do
			n += if u.alive and u.owner == g.colonies[i].id then 1 else 0
		end
		return n
	end
	function g.territory(id)
		return g.World.root.territories[id]
	end
	return g
end

-- A settled yard without wild colonies, where player `i` holds what the test hands out.
local function lords(count)
	local g = boot(count, true)
	g.h:shared("Config/Bots").MAX = 0
	for i = 1, count do
		local colony, toast = g.colonies[i], g.colonies[i].toast
		colony.heard = {}
		colony.toast = function(self, kind, text)
			table.insert(self.heard, text)
			toast(self, kind, text)
		end
		g.build(i, "bullet_den")
		g.build(i, "bullet_den")
	end
	g.h:advance(20)
	function g.ask(i, name, ...)
		return g.h:request(g.players[i], name, ...)
	end
	-- waits until the place has this owner; false if that takes too long
	function g.falls(id, owner, seconds)
		for _ = 1, seconds do
			if g.territory(id).owner == owner then
				return true
			end
			g.h:advance(1)
		end
		return g.territory(id).owner == owner
	end
	function g.heard(i, text)
		for _, line in g.colonies[i].heard do
			if line:find(text, 1, true) then
				return true
			end
		end
		return false
	end
	return g
end
local function pact(g, a, b, on)
	g.World.set({ "allies", a }, if on then { [b] = true } else {})
	g.World.set({ "allies", b }, if on then { [a] = true } else {})
end

return {
	["at the soldier cap, stronger barracks replace the weakest soldiers"] = function(t)
		local g = boot(1)
		for _ = 1, 10 do
			g.build(1, "soldier_den")
		end
		g.h:advance(12)
		local cap = g.Game.BASE["soldiers.cap"]
		t.eq(g.living(1), cap)
		g.build(1, "bullet_den", 20, 12)
		g.h:advance(60)
		local bullets = 0
		for _, u in g.Units.sim.units do
			bullets += if u.alive and u.owner == g.colonies[1].id and u.def.id == "bullet_ant" then 1 else 0
		end
		t.eq(bullets, 2, "the whole squad hatched")
		t.eq(g.living(1), cap, "still at the cap")
		g.h:assertClean()
	end,
	["barracks hatch a squad, respect the cap, and die with their building"] = function(t)
		local g = boot(1)
		local uid = g.build(1, "soldier_den")
		g.h:advance(12)
		t.eq(g.living(1), 2)
		t.eq(g.colonies[1].data.derived.soldiers, 2)
		for _ = 1, 12 do
			g.build(1, "soldier_den")
		end
		g.h:advance(20)
		t.eq(g.living(1), g.Game.BASE["soldiers.cap"])
		local before = g.living(1)
		g.colonies[1]:set({ "buildings", uid }, nil)
		g.Bus.buildingRemoved:Fire(g.colonies[1], uid)
		g.Bus.buildingsChanged:Fire(g.colonies[1])
		t.eq(g.living(1), before - 2)
		g.h:advance(10)
		g.h:assertClean()
	end,
	["marker auras and research change living soldiers; copies of a marker don't stack"] = function(t)
		local g = boot(1)
		g.build(1, "soldier_den", 16, 2)
		g.h:advance(6)
		local unit
		for _, u in g.Units.sim.units do
			if u.player then
				unit = u
			end
		end
		local base = unit.damage
		g.build(1, "scent_marker_war", 22, 2)
		g.build(1, "scent_marker_war", 22, 7)
		t.eq(unit.damage, base * 1.1)
		g.build(1, "scent_marker_shell", 45, 20) -- out of reach
		local hp = unit.maxHp
		g.colonies[1]:setSource("test", { { stat = "unit.hp:infantry", op = "pct", value = 0.5 } })
		t.eq(unit.maxHp, hp * 1.5)
		t.eq(unit.hp, unit.maxHp)
	end,
	["a new colony clears, captures and profits from its own camp"] = function(t)
		local g = boot(1)
		g.build(1, "sentry_mound")
		g.build(1, "soldier_den")
		g.build(1, "soldier_den")
		g.h:advance(12)
		t.eq(g.territory("twig_1").defenders, 2)
		t.eq(g.h:request(g.players[1], "SendArmy", "1", "twig_1"), true)
		g.h:advance(45)
		local twig = g.territory("twig_1")
		t.eq(twig.owner, "1")
		t.eq(twig.progress, 1)
		t.eq(twig.capturer, nil)
		local colony = g.colonies[1]
		t.eq(colony.data.derived.conquered, 1)
		t.ok(colony:stat("income") > 1.049)
		t.eq(colony:stat("workers.bonus"), 10)
		t.eq(g.metrics["1:capture:TwigCamp"], 1)
		t.eq(
			(g.metrics["1:kill:worker_guard"] or 0) + (g.metrics["1:kill:soldier"] or 0),
			4,
			"two on guard, two that came to help"
		)
		g.h:advance(12)
		t.ok(g.metrics["1:hold:TwigCamp"] >= 10)
		t.eq(g.h:request(g.players[1], "SendArmy", "1", nil), true)
		g.h:advance(30)
		t.eq(g.territory("twig_1").owner, "1", "land stays held without a garrison")
		t.eq(g.territory("twig_1").defenders, 0)
		g.h:assertClean()
	end,
	["reinforcements interrupt a capture, leave when it is won, and give way to the garrison when it is dropped"] = function(
		t
	)
		local g = boot(1, true, 2) -- in one battle in six nobody gets as far as the circle
		for _ = 1, 8 do
			g.build(1, "beetle_stable")
		end
		g.h:advance(90)
		local land = g.territory("dew_1")
		local warned = 0
		g.h:shared("Net", g.h:env("client", g.players[1])).on("Effect", function(name, data)
			if name == "reinforcements" then
				if data.territory ~= "dew_1" then
					return
				end
				t.eq(data.left, 2 - warned)
				warned += 1
			end
		end)
		g.h:request(g.players[1], "SendArmy", "1", "dew_1")
		local held, stalled, seconds = 0, 0, 0
		local before = 0
		while land.owner == nil and seconds < 240 do
			g.h:advance(0.5)
			seconds += 0.5
			if land.progress > 0 then
				held += 0.5
				if land.contested then
					stalled += 0.5
					t.ok(land.progress - before < 0.02, "no progress while they are in the circle")
				end
			end
			before = land.progress
		end
		t.eq(land.owner, "1")
		t.eq(warned, 3)
		t.ok(stalled > 1, "they made it into the circle")
		t.ok(held > 45, `held for {held}s`)
		g.h:advance(1)
		for _, u in g.Units.sim.units do
			t.ok(u.player or not u.goal or u.goal.id ~= "dew_1", "none left behind")
		end

		-- half a capture, then home: the flag comes down and the first garrison stands there again
		g.Colonies.get(g.players[1]).data.stats["capture:PebbleGarrison"] = 1 -- not the easy first one
		g.h:advance(10)
		land = g.territory("pebble_1")
		g.h:request(g.players[1], "SendArmy", "1", "pebble_1")
		for _ = 1, 200 do
			g.h:advance(0.5)
			if land.progress > 0.4 then
				break
			end
		end
		t.ok(land.progress > 0.4 and land.owner == nil)
		g.h:request(g.players[1], "SendArmy", "1", nil)
		g.h:advance(150)
		t.eq(land.progress, 0)
		t.eq(land.capturer, nil)
		t.eq(land.defenders, 8)
		g.h:assertClean()
	end,
	["the Picnic follows the strongest colony: up at once, down after a while, never in a fight"] = function(
		t
	)
		local g = boot(2, true)
		g.h:shared("Config/Bots").MAX = 0
		g.h:shared("Config/Game").EVENT_CHANCE = 0 -- rain would make everybody stronger
		local Lineup, War = g.h:shared("Logic/Lineup"), g.h:shared("Config/Territories").war
		local land = g.territory("picnic")
		local floor = Lineup.strength(g.h:shared("Config/Territories").kinds.Picnic.defenders)
		local function guards()
			local dps, hp, n = 0, 0, 0
			for _, u in g.Units.sim.units do
				if u.alive and u.owner == "neutral" and u.goal.id == "picnic" then
					n += 1
					dps += u.damage / u.def.cooldown
					hp += u.maxHp
				end
			end
			return math.sqrt(dps * hp), n
		end
		g.h:advance(6)
		t.near(guards(), floor, floor * 0.01, "a young yard finds the usual garrison")
		local uids = {}
		for i = 1, 8 do
			uids[i] = g.build(1, "stag_arena", 16 + i * 4)
		end
		g.h:advance(6)
		local strong, count = guards()
		local top = g.Units.strength(g.colonies[1])
		t.eq(g.colonies[1].data.derived.power, math.round(top))
		t.ok(strong > top * 0.75 and strong < top * 1.1, `{strong} for {top}`)
		t.eq(count, 16)
		t.near(Lineup.strength(land.guards), strong, strong * 0.01, "everyone can see what stands there")

		-- barracks put away just before the attack are not forgotten
		for _, uid in uids do
			g.colonies[1]:set({ "buildings", uid }, nil)
		end
		g.Bus.buildingsChanged:Fire(g.colonies[1])
		g.h:advance(60)
		t.near(guards(), strong, strong * 0.01)
		g.h:advance(War.MEMORY)
		t.near(guards(), floor, floor * 0.01, "after a quarter of an hour they are")

		-- somebody grows while others fight there
		g.build(2, "ladybird_lodge")
		g.h:advance(20)
		g.h:request(g.players[2], "SendArmy", "1", "picnic")
		for _ = 1, 100 do
			g.h:advance(1)
			if (guards()) < floor * 0.999 or g.Units.sim.zones.picnic.awakeUntil >= g.Units.sim.tick then
				break
			end
		end
		for i = 1, 8 do
			g.build(1, "stag_arena", 16 + i * 4)
		end
		g.h:advance(5.5)
		t.ok((guards()) <= floor * 1.01, "nobody changes in the middle of a fight")
		g.h:request(g.players[2], "SendArmy", "1", nil)
		g.h:advance(60)
		t.near(guards(), strong, strong * 0.02, "but soon after")
		g.h:leave(g.players[1])
		g.h:advance(8)
		t.near(guards(), floor, floor * 0.01, "the strongest has left")
		g.h:assertClean()
	end,
	["fallen guards of the Picnic are replaced while it is fought over"] = function(t)
		local g = boot(1, true)
		g.h:shared("Config/Bots").MAX = 0
		g.build(1, "ladybird_lodge")
		g.build(1, "ladybird_lodge")
		g.h:advance(40)
		local sim, land = g.Units.sim, g.territory("picnic")
		for _, u in sim.units do -- they can only stand there
			if u.owner == "neutral" and u.goal.id == "picnic" then
				u.damage = 0
			end
		end
		g.h:request(g.players[1], "SendArmy", "1", "picnic")
		for _, u in sim.units do
			if u.owner == "1" then
				u.x, u.z, u.damage = 0, 20, 0
			end
		end
		g.h:advance(1)
		local fell = 0
		for _, u in table.clone(sim.units) do
			if u.owner == "neutral" and u.goal.id == "picnic" and fell < 3 then
				fell += 1
				sim:remove(u)
			end
		end
		g.h:advance(1)
		t.eq(land.defenders, 13)
		local relief = g.h:shared("Config/Territories").kinds.Picnic.relief
		g.h:advance(relief + 1)
		t.eq(land.defenders, 14, "one at a time")
		g.h:assertClean()
	end,
	["a wave is as heavy as the army it meets, and calling soldiers off does not shrink it much"] = function(
		t
	)
		local function first(barracks, count, trick)
			local g = boot(1, true)
			g.h:shared("Config/Bots").MAX = 0
			local uids = {}
			for i = 1, count do
				uids[i] = g.build(1, barracks, 14 + i * 5)
			end
			if trick then
				g.colonies[1]:setSource("test", { { stat = "army.slots", op = "add", value = 1 } })
				g.h:advance(0.5)
				for i = 2, count do
					g.h:advance(0.5)
					t.eq(g.h:request(g.players[1], "AssignBarracks", uids[i], "2"), true)
				end
			end
			g.h:advance(60)
			g.colonies[1]:set({ "stats", "capture" }, 1) -- not the very first camp, which sends no wave
			local heard
			g.h:shared("Net", g.h:env("client", g.players[1])).on("Effect", function(name, data)
				if name == "reinforcements" then
					heard = data
				end
			end)
			g.h:request(g.players[1], "SendArmy", "1", "twig_1")
			if trick then
				g.h:request(g.players[1], "SendArmy", "2", "twig_1")
			end
			for _ = 1, 400 do
				g.h:advance(0.25)
				if trick and g.territory("twig_1").progress > 0.2 and not heard then
					trick = false
					g.h:request(g.players[1], "SendArmy", "2", nil)
				end
				if heard then
					break
				end
			end
			t.ok(heard, "a wave came")
			local dps, hp, n = 0, 0, 0
			for _, u in g.Units.sim.units do
				if u.alive and u.owner == "neutral" and u.goal.id == "twig_1" then
					n += 1
					dps += u.damage / u.def.cooldown
					hp += u.maxHp
				end
			end
			t.eq({ n, heard.count }, { 2, 2 }, "a small one, at a camp like this")
			g.h:assertClean()
			return math.sqrt(dps * hp), g.Units.strength(g.colonies[1]), heard
		end
		local weak = first("soldier_den", 2)
		local strong, army, heard = first("stag_arena", 4)
		t.ok(strong > weak * 10, `{weak} and {strong}`)
		t.ok(strong > army * 0.25, `{strong} against {army}`)
		t.eq(heard.elite, true)
		t.ok(first("stag_arena", 4, true) > strong * 0.7, "most of the army was called off")
	end,
	["a protected camp is closed to everyone else until the timer ends"] = function(t)
		local g = boot(2)
		for _ = 1, 6 do
			g.build(2, "soldier_den")
		end
		g.h:advance(15)
		local ok, why = g.h:request(g.players[2], "SendArmy", "1", "twig_1")
		t.eq(ok, false)
		t.eq(why, "New here: safe for now", "the tutorial holds the clock")
		-- standing on it anyway changes nothing
		local zone = g.Units.sim.zones.twig_1
		for _, u in g.Units.sim.units do
			if u.owner == "2" then
				g.Units.sim:order(u, zone)
			end
		end
		g.h:advance(60)
		t.eq(g.territory("twig_1").owner, nil)
		t.eq(g.territory("twig_1").progress, 0)
		t.eq(g.territory("twig_1").defenders, 2)
		for i = 1, 2 do
			g.colonies[i].data.protection = 0
		end
		g.h:advance(1.1)
		t.eq(g.h:request(g.players[2], "SendArmy", "1", "twig_1"), true)
		g.h:advance(40)
		t.eq(g.territory("twig_1").owner, "2")
		g.h:assertClean()
	end,
	["two colonies fight over a camp: old flag down, new flag up, both told"] = function(t)
		local g = boot(2, true)
		for _ = 1, 2 do
			g.build(1, "soldier_den")
		end
		g.h:advance(12)
		g.h:request(g.players[1], "SendArmy", "1", "twig_1")
		g.h:advance(45)
		t.eq(g.territory("twig_1").owner, "1")
		for _ = 1, 3 do
			g.build(2, "bullet_den")
		end
		local flips = {}
		g.Bus.territoryChanged:Connect(function(id, new, old)
			if id == "twig_1" then -- wild colonies take land of their own meanwhile
				table.insert(flips, `{id}:{old or "-"}>{new or "-"}`)
			end
		end)
		g.h:advance(20)
		g.h:request(g.players[2], "SendArmy", "1", "twig_1")
		local sawContest, sawLowering = false, false
		for _ = 1, 400 do
			g.h:advance(0.25)
			local s = g.territory("twig_1")
			sawContest = sawContest or s.contested
			sawLowering = sawLowering or (s.owner == "1" and s.capturer == "2" and s.progress < 0.8)
			if s.owner == "2" then
				break
			end
		end
		t.eq(flips, { "twig_1:1>-", "twig_1:->2" })
		t.ok(sawLowering, "the old flag came down gradually")
		t.eq(g.colonies[1].data.derived.conquered, 0)
		t.eq(g.colonies[1]:stat("workers.bonus"), 0)
		t.eq(g.colonies[2].data.derived.conquered, 1)
		t.ok((g.metrics["2:kill:soldier"] or 0) > 0)
		g.h:assertClean()
	end,
	["allies share the field and never take each other's land"] = function(t)
		local g = boot(2, true)
		g.World.set({ "allies", "1" }, { ["2"] = true })
		g.World.set({ "allies", "2" }, { ["1"] = true })
		for i = 1, 2 do
			g.build(i, "bullet_den")
			g.build(i, "bullet_den")
		end
		g.h:advance(20)
		g.h:request(g.players[1], "SendArmy", "1", "twig_1")
		g.h:advance(50)
		t.eq(g.territory("twig_1").owner, "1")
		g.h:request(g.players[2], "SendArmy", "1", "twig_1")
		g.h:advance(70)
		local twig = g.territory("twig_1")
		t.eq({ twig.owner, twig.progress, twig.contested }, { "1", 1, false })
		t.eq({ g.living(1), g.living(2) }, { 4, 4 })
		g.World.set({ "allies", "1" }, {})
		g.World.set({ "allies", "2" }, {})
		g.h:advance(6)
		t.ok(g.living(1) < 4 or g.living(2) < 4 or twig.contested, "breaking the pact starts the fight")
		g.h:assertClean()
	end,
	["territory cap and one claim at a time"] = function(t)
		local g = boot(1)
		local colony = g.colonies[1]
		colony:setSource("test", {
			{ stat = "conquer.cap", op = "add", value = -6 },
			{ stat = "army.slots", op = "add", value = 1 },
		})
		for _ = 1, 3 do
			g.build(1, "bullet_den")
		end
		local second = g.build(1, "bullet_den")
		t.eq(g.h:request(g.players[1], "AssignBarracks", second, "2"), true)
		g.h:advance(20)
		g.h:request(g.players[1], "SendArmy", "1", "twig_1")
		g.h:request(g.players[1], "SendArmy", "2", "pebble_1")
		local both = false
		for _ = 1, 200 do
			g.h:advance(0.5)
			local a, b = g.territory("twig_1"), g.territory("pebble_1")
			both = both or (a.capturer == "1" and b.capturer == "1" and a.progress > 0 and b.progress > 0)
		end
		t.eq(both, false, "only one flag moves at a time")
		t.eq(colony.data.derived.conquered, 1, "the cap holds")
		g.h:assertClean()
	end,
	["raiding a mound skims nothing but the flag, and its owner can win it back"] = function(t)
		local g = boot(2, true)
		for _ = 1, 3 do
			g.build(2, "bullet_den")
		end
		g.h:advance(20)
		t.eq(g.h:request(g.players[2], "SendArmy", "1", "home_3"), false, "empty plots can't be raided")
		t.eq(g.h:request(g.players[2], "SendArmy", "1", "home_1"), true)
		g.h:advance(110)
		local home = g.territory("home_1")
		t.eq(home.owner, "2")
		local buildings = 0
		for _ in g.colonies[1].data.buildings do
			buildings += 1
		end
		t.eq(buildings, #g.Game.START_BUILDINGS)
		for _ = 1, 6 do
			g.build(1, "beetle_stable")
			g.build(1, "bullet_den")
		end
		g.h:request(g.players[2], "SendArmy", "1", nil)
		g.h:advance(90)
		t.eq(home.owner, nil, "resting soldiers rally and take it back unasked")
		t.eq({ home.progress, home.capturer }, { 0, nil })
		t.eq(g.metrics["2:capture:Home"], 1)
		g.h:assertClean()
	end,
	["leaving releases land, soldiers, raids and orders aimed at the leaver"] = function(t)
		local g = boot(2, true)
		g.h:shared("Config/Bots").MAX = 0 -- a wild colony would take the camp before its garrison is back
		for i = 1, 2 do
			g.build(i, "bullet_den")
			g.build(i, "bullet_den")
		end
		g.build(1, "thorn_wall")
		g.h:advance(20)
		g.h:request(g.players[1], "SendArmy", "1", "twig_1")
		g.h:advance(50)
		t.eq(g.territory("twig_1").owner, "1")
		g.h:request(g.players[2], "SendArmy", "1", "home_1")
		g.h:advance(1)
		g.h:leave(g.players[1])
		g.h:advance(1)
		t.eq(g.territory("twig_1").owner, nil)
		t.eq(g.territory("twig_1").progress, 0)
		t.eq(g.living(1), 0)
		t.eq(next(g.Units.sim.turrets), nil)
		t.eq(g.colonies[2].data.armies["1"].target, nil)
		t.eq(g.World.root.leaders["1"], nil)
		g.h:advance(60)
		t.eq(g.territory("twig_1").defenders, 2, "the wild garrison returns")
		g.h:assertClean()
	end,
	["army orders: slots, names, junk input, queued conquest"] = function(t)
		local g = boot(1)
		local p, colony = g.players[1], g.colonies[1]
		t.eq(g.h:request(p, "SendArmy", "2", "twig_1"), false, "slot not unlocked")
		t.eq(g.h:request(p, "SendArmy", "x", "twig_1"), false)
		t.eq(g.h:request(p, "SendArmy", "1", "atlantis"), false)
		t.eq(g.h:request(p, "AssignBarracks", "1", "1"), false, "an egg chamber is no barracks")
		t.eq(g.h:request(p, "RenameArmy", "1", "badword Bugs"), true)
		t.eq(colony.data.armies["1"].name, "####### Bugs")
		t.eq(g.h:request(p, "QueueConquest", "1", { "twig_1" }), false, "needs research")
		colony:set({ "research", "done", "auto_conquer" }, true)
		for _ = 1, 4 do
			g.build(1, "bullet_den")
		end
		g.h:advance(20)
		t.eq(g.h:request(p, "QueueConquest", "1", { "twig_1", "twig_1" }), false)
		t.eq(g.h:request(p, "QueueConquest", "1", { "twig_1", "pebble_1" }), true)
		g.h:advance(150)
		t.eq(g.territory("twig_1").owner, "1")
		t.eq(g.territory("pebble_1").owner, "1")
		t.eq(colony.data.armies["1"].target, "pebble_1")
		t.eq(colony.data.armies["1"].queue, nil)
		g.h:assertClean()
	end,
	["a boss takes the Picnic, is scaled to the yard, and pays by share of damage"] = function(t)
		local g = boot(3, true)
		for _ = 1, 8 do
			g.build(1, "bullet_den")
		end
		g.build(2, "bullet_den")
		g.build(2, "bullet_den")
		g.h:advance(40)
		g.Events.begin("mantis")
		t.eq(g.World.root.event.id, "mantis")
		local boss = g.World.root.boss
		t.ok(boss.maxHp < 250000 and boss.maxHp > 2000, "scaled to " .. boss.maxHp)
		t.eq(g.territory("picnic").owner, nil)
		g.h:request(g.players[1], "SendArmy", "1", "picnic")
		g.h:request(g.players[2], "SendArmy", "1", "picnic")
		local amber = g.colonies[1].data.amber
		for _ = 1, 700 do
			g.h:advance(1)
			if not g.World.root.event.id then
				break
			end
		end
		t.eq(g.World.root.boss, nil)
		t.ok(g.colonies[1].data.amber > amber, "the main attacker is paid")
		t.eq(g.colonies[3].data.amber, 0, "bystanders are not")
		t.ok((g.metrics["1:bossDamage:boss_mantis"] or 0) > 0)
		g.h:advance(5)
		g.h:assertClean()
	end,
	["termites: outposts are targets, fall one by one, then the king comes"] = function(t)
		local g = boot(1)
		for _ = 1, 10 do
			g.build(1, "bullet_den")
		end
		g.h:advance(40)
		g.Events.begin("termites")
		local outposts = g.World.root.event.outposts
		t.eq(outposts.outpost_1.defenders, 6)
		t.eq(g.World.root.boss, nil)
		for i = 1, 3 do
			t.eq(g.h:request(g.players[1], "SendArmy", "1", "outpost_" .. i), true)
			for _ = 1, 200 do
				g.h:advance(1)
				if not outposts["outpost_" .. i] then
					break
				end
			end
			t.eq(outposts["outpost_" .. i], nil, "outpost " .. i)
			t.eq(g.colonies[1].data.armies["1"].target, nil, "army recalled")
		end
		t.eq(g.colonies[1].data.amber, 30)
		t.eq(g.World.root.boss.unit, "boss_termite_king")
		g.h:advance(900)
		t.eq(g.World.root.boss, nil, "it leaves when time runs out")
		t.ok(not g.World.root.event.id or g.World.root.event.id ~= "termites")
		g.h:assertClean()
	end,
	["weather changes stats for its duration, including late joiners"] = function(t)
		local g = boot(1)
		local base = g.colonies[1]:stat("unit.damage")
		g.Events.begin("rain")
		t.eq(g.colonies[1]:stat("unit.damage"), base * 1.2)
		local late = g.h:join("Late", 99)
		g.h:advance(1)
		t.eq(g.Colonies.get(late):stat("unit.damage"), 1.2)
		g.Events.finish()
		t.eq(g.colonies[1]:stat("unit.damage"), base)
		t.eq(g.Colonies.get(late):stat("unit.damage"), 1)
		t.ok(g.World.root.event.nextAt > g.h.epoch + g.h.time)
	end,
	["clients can rebuild every unit from packets, within the size and bandwidth budget"] = function(t)
		local g = boot(6, true)
		local mix = { "bullet_den", "wing_roost", "venom_school", "spitter_perch", "drummer_hall" }
		for i = 1, 6 do
			for k = 1, 10 do
				g.build(i, mix[k % #mix + 1])
			end
		end
		g.h:advance(60)
		local seen, bytes, biggest = {}, 0, 0
		local p = g.players[1]
		local env = g.h:env("client", p)
		local Net = g.h:shared("Net", env)
		local counting = false
		local function count(b)
			if counting then
				bytes += buffer.len(b) + 10
			end
		end
		Net.on("Units", function(spawns, deaths)
			if spawns then
				count(spawns)
				for _, s in g.Codec.decodeSpawns(spawns) do
					seen[s.nid] = s
				end
			end
			if deaths then
				count(deaths)
				for _, nid in g.Codec.decodeDeaths(deaths) do
					seen[nid] = nil
				end
			end
		end)
		Net.on("UnitMoves", function(b)
			count(b)
			biggest = math.max(biggest, buffer.len(b))
			local _, moves = g.Codec.decodeMoves(b)
			for _, m in moves do
				if seen[m.nid] then
					seen[m.nid].x, seen[m.nid].z, seen[m.nid].hp = m.x, m.z, m.hp
				end
			end
		end)
		Net.on("UnitShots", function(b)
			count(b)
			biggest = math.max(biggest, buffer.len(b))
		end)
		for i = 1, 6 do
			g.h:request(g.players[i], "SendArmy", "1", "picnic")
		end
		counting = true
		g.h:advance(30)
		counting = false
		t.ok(biggest <= 900, "largest packet " .. biggest)
		local rate = bytes / 30
		t.ok(rate < 25000, `{rate} bytes/s`)
		g.h:advance(0.25)
		local unmatched = 0
		for _, u in g.Units.sim.units do
			local copy = seen[u.nid]
			if u.alive then
				unmatched += 1
				t.ok(copy, "client missed unit " .. u.nid)
				t.near(copy.x, u.x, 12)
				t.near(copy.z, u.z, 12)
			end
		end
		for _ in seen do
			unmatched -= 1
		end
		t.eq(unmatched, 0, "no ghosts")
		g.h:assertClean()
	end,
	["land can be given up: bonuses go, the army goes home, the garrison returns, and it can be retaken later"] = function(
		t
	)
		local g = lords(2)
		local colony = g.colonies[1]
		t.eq(g.ask(1, "GiveUpTerritory", "twig_1"), false, "not held yet")
		for _, junk in { "atlantis", "", 5, ("x"):rep(80) } do
			t.eq(g.ask(1, "GiveUpTerritory", junk), false)
			g.h:advance(1) -- two a second
		end
		t.eq(g.ask(1, "GiveUpTerritory"), false)
		g.h:advance(2)
		local ok, why = g.ask(1, "GiveUpTerritory", "home_1")
		t.eq({ ok, why }, { false, "You can't give up your own mound" })
		g.ask(1, "SendArmy", "1", "twig_1")
		t.ok(g.falls("twig_1", "1", 60))
		t.eq(g.metrics["1:capture:TwigCamp"], 1)
		t.eq(g.ask(2, "GiveUpTerritory", "twig_1"), false, "somebody else's")
		t.eq(g.territory("twig_1").owner, "1")
		local income = colony:stat("income")

		t.eq(g.ask(1, "GiveUpTerritory", "twig_1"), true)
		t.eq(g.ask(1, "GiveUpTerritory", "twig_1"), false, "only once")
		local twig = g.territory("twig_1")
		t.eq({ twig.owner, twig.capturer, twig.progress }, { nil, nil, 0 })
		t.eq(colony.data.derived.conquered, 0)
		t.eq(colony:stat("workers.bonus"), 0)
		t.ok(colony:stat("income") < income)
		t.eq(colony.data.armies["1"].target, nil, "the army that stood there goes home")
		t.near(colony.data.derived.leftLand.twig_1, g.h.epoch + g.h.time + g.Game.GIVE_UP_PAUSE, 1)
		for _ = 1, 400 do -- on its way out it must not raise the flag again
			g.h:advance(0.1)
			t.eq({ twig.owner, twig.capturer }, { nil, nil })
		end
		t.ok(not g.heard(1, "gone"), "and nobody is nagged about it")
		ok, why = g.ask(1, "SendArmy", "1", "twig_1")
		t.eq(ok, false)
		t.ok(why:find("You gave this up", 1, true), why)
		g.h:advance(40)
		t.eq(twig.defenders, 2, "the garrison is back")

		g.h:advance(g.Game.GIVE_UP_PAUSE - 78)
		t.eq(next(colony.data.derived.leftLand), nil)
		t.eq(g.ask(1, "SendArmy", "1", "twig_1"), true)
		t.ok(g.falls("twig_1", "1", 60))
		t.eq(g.metrics["1:capture:TwigCamp"], 2, "won against its garrison, so it counts")
		g.h:assertClean()
	end,
	["giving up makes room below the cap, and the full message says so"] = function(t)
		local g = lords(1)
		local colony = g.colonies[1]
		colony:setSource("test", { { stat = "conquer.cap", op = "add", value = -6 } })
		g.build(1, "bullet_den")
		g.build(1, "bullet_den")
		g.h:advance(20)
		g.ask(1, "SendArmy", "1", "twig_1")
		t.ok(g.falls("twig_1", "1", 60))
		g.ask(1, "SendArmy", "1", "pebble_1")
		t.eq(g.falls("pebble_1", "1", 100), false, "full")
		t.ok(g.heard(1, "Give one up in Army"), "it leads there")
		t.eq(g.ask(1, "GiveUpTerritory", "twig_1"), true)
		t.eq(colony.data.armies["1"].target, "pebble_1", "an army elsewhere stays")
		t.ok(g.falls("pebble_1", "1", 100), "and now it can be taken")
		t.eq(colony.data.derived.conquered, 1)
		g.h:assertClean()
	end,
	["surrender under attack hands the place to the attacker"] = function(t)
		local g = lords(2)
		g.ask(1, "SendArmy", "1", "twig_1")
		t.ok(g.falls("twig_1", "1", 60))
		g.ask(1, "SendArmy", "1")
		g.h:advance(20)
		g.ask(2, "SendArmy", "1", "twig_1")
		local twig = g.territory("twig_1")
		for _ = 1, 400 do
			g.h:advance(0.25)
			if twig.capturer == "2" then
				break
			end
		end
		t.eq({ twig.owner, twig.capturer }, { "1", "2" })
		t.eq(g.ask(1, "GiveUpTerritory", "twig_1"), true)
		t.ok(g.heard(2, "gave up"), "the attacker is told")
		t.ok(g.falls("twig_1", "2", 30))
		t.eq(g.metrics["2:capture:TwigCamp"], 1, "a rival's capture counts")
		t.eq(g.ask(1, "SendArmy", "1", "twig_1"), false, "no way back yet, whoever has it")
		g.h:assertClean()
	end,
	["friends may hand land over, but passing it round counts for nothing"] = function(t)
		local g = lords(2)
		pact(g, "1", "2", true)
		g.ask(1, "SendArmy", "1", "twig_1")
		t.ok(g.falls("twig_1", "1", 60))
		g.ask(2, "SendArmy", "1", "twig_1")
		g.h:advance(60)
		t.eq(g.territory("twig_1").owner, "1")
		g.ask(1, "GiveUpTerritory", "twig_1")
		t.ok(g.falls("twig_1", "2", 40), "the friend standing there takes over")
		t.eq(g.metrics["2:capture:TwigCamp"], nil)
		t.eq(g.ask(1, "SendArmy", "1", "twig_1"), true, "helping a friend hold it is fine")
		g.h:advance(60)
		g.ask(2, "GiveUpTerritory", "twig_1")
		t.eq(g.colonies[1].data.armies["1"].target, nil, "the first one is still barred")
		t.eq(g.colonies[2].data.armies["1"].target, nil)
		g.h:advance(40)
		t.eq(g.territory("twig_1").owner, nil)
		t.eq(g.metrics["1:capture:TwigCamp"], 1)
		g.h:assertClean()
	end,
	["land counts as conquered when somebody fought for it, and says how many soldiers its holder lost"] = function(
		t
	)
		local g = lords(2)
		local won = {}
		g.Bus.conquered:Connect(function(colony, id, from, fallen)
			table.insert(won, { by = colony.id, id = id, from = from, fallen = fallen })
		end)
		g.ask(1, "SendArmy", "1", "twig_1")
		t.ok(g.falls("twig_1", "1", 90))
		t.eq(
			{ #won, won[1].by, won[1].id, won[1].from, won[1].fallen },
			{ 1, "1", "twig_1", nil, 0 },
			"its garrison"
		)

		-- the holder's army is there and fights
		g.colonies[2]:setSource("test", {
			{ stat = "unit.hp", op = "mult", value = 6 },
			{ stat = "unit.damage", op = "mult", value = 6 },
		})
		g.ask(2, "SendArmy", "1", "twig_1")
		t.ok(g.falls("twig_1", "2", 120))
		t.eq({ #won, won[2].by, won[2].from }, { 2, "2", "1" })
		t.ok(won[2].fallen >= 3, won[2].fallen)

		-- handed back: the army goes home, the first one walks in
		g.ask(1, "SendArmy", "1", nil)
		g.ask(2, "SendArmy", "1", nil)
		g.h:advance(40)
		g.ask(1, "SendArmy", "1", "twig_1")
		t.ok(g.falls("twig_1", "1", 120))
		t.eq({ #won, won[3].by, won[3].from, won[3].fallen }, { 3, "1", "2", 0 }, "nobody defended it")

		-- given up and picked up before the garrison is back
		t.ok(g.ask(1, "GiveUpTerritory", "twig_1"))
		t.eq(g.territory("twig_1").bare, true)
		t.ok(g.ask(2, "SendArmy", "1", "twig_1"))
		for _ = 1, 80 do -- somebody stands by, so the garrison stays away
			g.Territory.release("twig_1")
			g.h:advance(0.5)
			if (g.territory("twig_1").progress or 0) > 0 then
				break
			end
		end
		t.ok(g.falls("twig_1", "2", 40))
		t.eq(#won, 3, "nobody lost it")
		t.eq(g.territory("twig_1").bare, nil)
		t.ok(g.ask(2, "GiveUpTerritory", "twig_1"))
		g.h:advance(g.h:shared("Config/Territories").kinds.TwigCamp.respawn + 5, 0.1)
		t.eq(g.territory("twig_1").bare, nil, "wild again")
		g.h:assertClean()
	end,
	["surrendering a place that is fought over keeps what the attacker fought for"] = function(t)
		local g = lords(2)
		local won
		g.Bus.conquered:Connect(function(colony, id, from, fallen)
			won = { colony.id, id, from, fallen > 0 }
		end)
		g.ask(1, "SendArmy", "1", "twig_1")
		t.ok(g.falls("twig_1", "1", 90))
		g.colonies[2]:setSource("test", {
			{ stat = "unit.hp", op = "mult", value = 6 },
			{ stat = "unit.damage", op = "mult", value = 6 },
		})
		g.ask(2, "SendArmy", "1", "twig_1")
		for _ = 1, 120 do
			if g.territory("twig_1").capturer == "2" then
				break
			end
			g.h:advance(0.5)
		end
		t.ok(g.ask(1, "GiveUpTerritory", "twig_1"))
		t.ok(g.falls("twig_1", "2", 60))
		t.eq(won, { "2", "twig_1", "1", true })
		g.h:assertClean()
	end,
	["an occupied mound can be given back"] = function(t)
		local g = lords(2)
		g.build(2, "bullet_den")
		g.h:advance(20)
		for _, b in g.colonies[1].data.buildings do -- nobody to defend it
			if b.id == "bullet_den" then
				b.id = "egg_chamber"
			end
		end
		g.Bus.buildingsChanged:Fire(g.colonies[1])
		g.ask(2, "SendArmy", "1", "home_1")
		t.ok(g.falls("home_1", "2", 120))
		t.eq(g.ask(1, "GiveUpTerritory", "home_1"), false, "not the resident's to give")
		t.eq(g.ask(2, "GiveUpTerritory", "home_1"), true)
		t.eq({ g.territory("home_1").owner, g.territory("home_1").progress }, { nil, 0 })
		t.eq(g.Units.sim.zones.home_1.owner, "1", "its resident controls it again")
		t.ok(g.heard(1, "left your mound"), "and is told")
		t.eq(g.ask(2, "SendArmy", "1", "home_1"), false)
		-- the next one to live there is somebody else
		g.h:leave(g.players[1])
		g.h:advance(1)
		t.eq(next(g.colonies[2].data.derived.leftLand), nil)
		g.h:assertClean()
	end,
	["a queue skips land given up, and leaving does not shorten the wait"] = function(t)
		local g = lords(1)
		local colony, p = g.colonies[1], g.players[1]
		colony:set({ "research", "done", "auto_conquer" }, true)
		g.build(1, "bullet_den")
		g.build(1, "bullet_den")
		g.h:advance(20)
		g.ask(1, "SendArmy", "1", "twig_1")
		t.ok(g.falls("twig_1", "1", 60))
		colony.data.armies["1"].queue = { "twig_1", "pebble_1" }
		t.eq(g.ask(1, "GiveUpTerritory", "twig_1"), true)
		t.eq(colony.data.armies["1"].target, "pebble_1", "straight on to the next one")
		t.eq(g.ask(1, "QueueConquest", "1", { "pebble_1", "twig_1" }), false)
		local at = colony.data.derived.leftLand.twig_1
		g.h:leave(p)
		g.h:advance(3)
		local again = g.h:join("P1", 1)
		g.h:advance(1)
		local back = g.Colonies.get(again)
		if back.slot == "1" then
			t.eq(back.data.derived.leftLand.twig_1, at)
			t.eq(g.h:request(again, "SendArmy", "1", "twig_1"), false)
		end
		t.eq(back.slot, "1", "the test needs the same plot")
		g.h:assertClean()
	end,
}
