-- The ants of the Night Market on a live server: barracks, soldier cap, kills, and what clients are told.
local Harness = require("../harness")

local function boot(count)
	local h = Harness.new()
	h:runScripts("server")
	h:shared("Config/Bots").MAX = 0
	h:advance(0.1)
	local g = {
		h = h,
		Colonies = h:serverModule("Services/ColonyService"),
		Units = h:serverModule("Services/UnitService"),
		Bus = h:serverModule("Bus"),
		Config = h:shared("Config/Units"),
		Codec = h:shared("Net/UnitCodec"),
		cap = h:shared("Config/Game").BASE["soldiers.cap"],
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
	end
	h:advance(0.3)
	local uid = 500
	function g.build(i, id)
		uid += 1
		g.colonies[i]:set({ "buildings", tostring(uid) }, {
			id = id,
			x = 16 + (uid * 9) % 24,
			z = 2,
			rot = 0,
			built = true,
			stored = 0,
			lastTick = 0,
			worker = false,
		})
		g.Bus.buildingsChanged:Fire(g.colonies[i])
		return tostring(uid)
	end
	function g.of(i, id)
		local list = {}
		for _, u in g.Units.sim.units do
			if u.alive and u.owner == g.colonies[i].id and (not id or u.def.id == id) then
				table.insert(list, u)
			end
		end
		return list
	end
	-- a wild ant that dies of the next touch, unless it is given more health, beside a unit
	function g.victim(by, id, hp)
		local nid = 60000 + #g.Units.sim.units
		local def = g.Config.byId[id]
		return g.Units.sim:spawn({
			nid = nid,
			owner = "neutral",
			player = false,
			slot = 0,
			def = def,
			stats = { hp = hp or 1, damage = 0, range = def.range, speed = def.speed },
			x = by.x + 4,
			z = by.z,
			seat = 1,
		})
	end
	return g
end

return {
	["every barracks of the Night Market hatches its squad"] = function(t)
		local g = boot(1)
		local Barracks = g.h:shared("Config/Barracks")
		for _, def in Barracks do
			if def.amber then
				local key = g.build(1, def.id)
				g.h:advance(def.spawnInterval * def.squad / 2 + 1)
				t.ok(#g.of(1, def.unit) > 0, def.id)
				g.colonies[1]:set({ "buildings", key }, nil)
				g.Bus.buildingRemoved:Fire(g.colonies[1], key)
				g.Bus.buildingsChanged:Fire(g.colonies[1])
			end
		end
		g.h:assertClean()
	end,
	["a raised enemy fights along without a seat, a kill or a place in the save"] = function(t)
		local g = boot(1)
		local colony = g.colonies[1]
		g.build(1, "jewel_spire")
		for _ = 1, 12 do
			g.build(1, "soldier_den")
		end
		g.h:advance(80)
		t.eq(#g.of(1), g.cap, "full")
		t.eq(#g.of(1, "jewel_wasp"), 2, "the strong ones first")
		local wasp = g.of(1, "jewel_wasp")[1]
		for _, u in g.of(1) do -- only the wasps fight, so it is their kill
			if u.def.id ~= "jewel_wasp" then
				u.damage = 0
			end
		end
		for _ = 1, 2 do
			g.victim(wasp, "spitter")
		end
		g.h:advance(4)
		local raised = g.of(1, "spitter")
		t.ok(#raised > 0, "up again")
		t.eq(#g.of(1), g.cap + #raised, "nobody had to make room")
		t.eq(colony.data.derived.soldiers, g.cap, "and the counter only knows its own")
		local kills = g.metrics["1:kill:spitter"]
		t.eq(kills, 2, "each counted once")
		g.h:advance(14)
		t.eq(#g.of(1, "spitter"), 0, "gone")
		t.eq(g.metrics["1:kill:spitter"], kills, "fading is nobody's kill")
		t.eq(#g.of(1), g.cap)

		-- the owner leaves in the middle of it
		g.victim(g.of(1, "jewel_wasp")[1], "spitter")
		g.h:advance(3)
		t.eq(#g.of(1, "spitter"), 1)
		g.h:leave(g.players[1])
		g.h:advance(2)
		t.eq(#g.of(1), 0)
		g.h:assertClean()
	end,
	["supports stay when stronger soldiers come, and live as long as they do"] = function(t)
		local g = boot(1)
		g.build(1, "drummer_hall")
		for _ = 1, 12 do
			g.build(1, "soldier_den")
		end
		g.h:advance(40)
		t.eq(#g.of(1, "drummer"), 1)
		local weak = g.of(1, "drummer")[1].maxHp
		for _ = 1, 12 do
			g.build(1, "stag_arena")
		end
		g.h:advance(200)
		t.eq(#g.of(1), g.cap)
		t.eq(#g.of(1, "drummer"), 1, "still drumming")
		t.eq(#g.of(1, "stag_beetle"), g.cap - 1)
		local drummer, beetle = g.of(1, "drummer")[1], g.of(1, "stag_beetle")[1]
		t.ok(drummer.maxHp > weak)
		t.near(drummer.maxHp, beetle.maxHp * g.Config.SUPPORT_SHARE, 1)
		g.h:assertClean()
	end,
	["the calendar's champion always beats the colony's best soldier and never makes room"] = function(t)
		local g = boot(1)
		g.build(1, "peacock_stage")
		g.build(1, "soldier_den")
		g.h:advance(30)
		local star = g.of(1, "peacock_spider")[1]
		local own, share = g.Config.byId.peacock_spider, g.Config.powers.peacock_spider.share
		t.near(star.maxHp, own.hp, 1, "a young colony gets the full size of it")
		t.near(star.damage, own.damage, 1)
		for _ = 1, 12 do
			g.build(1, "hercules_forge")
		end
		g.h:advance(700)
		t.eq(#g.of(1), g.cap)
		t.eq(#g.of(1, "peacock_spider"), 1, "still on stage")
		star = g.of(1, "peacock_spider")[1]
		local best = g.of(1, "hercules")[1]
		t.near(star.maxHp, best.maxHp * share, 1)
		t.near(star.damage / own.cooldown, best.damage / best.def.cooldown * share, 1)
		-- a second one is no reason for the first to grow
		g.build(1, "peacock_stage")
		g.h:advance(40)
		t.eq(#g.of(1, "peacock_spider"), 2)
		t.near(g.of(1, "peacock_spider")[1].maxHp, best.maxHp * share, 1)
		g.h:assertClean()
	end,
	["clients hear of a status once when it comes and once when it goes"] = function(t)
		local g = boot(1)
		g.build(1, "ambush_log")
		local seen = {}
		local born
		g.h:shared("Net", g.h:env("client", g.players[1])).on("Units", function(spawns, _, marks)
			for _, s in spawns and g.Codec.decodeSpawns(spawns) or {} do
				if g.Config.list[s.def].id == "assassin_bug" then
					born = born or s
				end
			end
			for _, m in marks and g.Codec.decodeMarks(marks) or {} do
				if born and m.nid == born.nid then
					table.insert(seen, m.status)
				end
			end
		end)
		g.h:advance(26)
		local hidden = g.Codec.STATUS.hidden
		t.ok(born, "hatched")
		t.eq(born.flags // 2, hidden, "hidden from the start")
		local bug
		for _, u in g.of(1, "assassin_bug") do
			bug = if u.nid == born.nid then u else bug
		end
		table.clear(seen)
		g.victim(bug, "worker_guard", 9000) -- enough for both bugs to come out
		g.h:advance(4)
		t.eq(table.concat(seen, " "), "0", "seen once")
		g.h:advance(18)
		t.eq(table.concat(seen, " "), `0 {hidden}`)
		g.h:assertClean()
	end,
}
