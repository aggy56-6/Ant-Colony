-- Supercolonies on real servers: two of them share DataStores and messages, stores fail, players crash out.
local serde = require("@lune/serde")
local Harness = require("../harness")

local function boot(options)
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	return h
end
-- Two servers at the same moment
local function twins()
	local stores, topics = {}, {}
	return boot({ stores = stores, topics = topics, jobId = "a" }),
		boot({ stores = stores, topics = topics, jobId = "b" })
end
local function advance(seconds, ...)
	local steps = math.ceil(seconds / 0.5)
	for _ = 1, steps do
		for _, h in { ... } do
			h:advance(0.5, 0.25)
		end
	end
end
-- Moves another server's clock up to the first one's
local function together(a, b)
	if a.time > b.time then
		b:advance(a.time - b.time)
	else
		a:advance(b.time - a.time)
	end
end
local function join(h, id, rich)
	local p = h:join("P" .. id, id)
	h:advance(1)
	local c = h:serverModule("Services/ColonyService").get(p)
	if rich then
		c:give("amber", 1000)
		c:give("sugar", 1e9)
		c:set({ "buildings", "900" }, {
			id = "council_hill",
			x = 30,
			z = 0,
			rot = 0,
			built = true,
			stored = 0,
			lastTick = h.epoch + h.time,
			worker = false,
		})
	end
	return p, c
end
local function found(h, id, tag)
	local p, c = join(h, id, true)
	assert(h:request(p, "FoundSupercolony", "Order of " .. tag, tag, 1, "leaf"))
	return p, c, c.data.supercolony.id
end
local function read(h, key)
	local text = h.stores.AntColonyGroups_v1[key]
	return text and serde.decode("json", text)
end
local function doc(h, id)
	return read(h, "g_" .. id)
end
local function count(map)
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end
local function crash(h)
	-- The server dies: nothing it still meant to do happens.
	h.timers = {}
	h.advance = function()
		error("this server is dead")
	end
end

return {
	["founding costs Amber once, filters its texts, shows the tag and survives a rejoin"] = function(t)
		local h = boot()
		local Config = h:shared("Config/Supercolony")
		local p, c = join(h, 1)
		c:give("amber", 1000)
		local function try(name, tag, color, emblem)
			h:advance(1.1)
			return h:request(p, "FoundSupercolony", name, tag, color or 1, emblem or "leaf")
		end
		t.ok(not try("Red Ants", "RED"), "needs a Council Hill")
		c:set({ "buildings", "900" }, {
			id = "council_hill",
			x = 30,
			z = 0,
			rot = 0,
			built = true,
			stored = 0,
			lastTick = 0,
			worker = false,
		})
		t.ok(not try("ab", "RED"))
		t.ok(not try(("x"):rep(21), "RED"))
		t.ok(not try("Red Ants", "R"))
		t.ok(not try("Red Ants", "R3D"))
		t.ok(not try("Red Ants", "RED", 1, "skull"))
		t.ok(not try("badword ants", "RED"))
		h.filterFails = true
		t.ok(not try("Red Ants", "RED"), "fails closed")
		h.filterFails = false
		t.eq(c.data.amber, 1000)
		t.ok(try("  Red Ants ", "red"))
		t.eq(c.data.amber, 1000 - Config.PRICE)
		local id = c.data.supercolony.id
		t.eq(
			{ doc(h, id).name, doc(h, id).tag, doc(h, id).members["1"].role },
			{ "Red Ants", "RED", "matriarch" }
		)
		t.eq(c.data.derived.supercolony.name, "Red Ants")
		t.ok(not try("Second", "TWO"), "one at a time")
		h:advance(3)
		local World = h:serverModule("World")
		t.eq(World.root.plots[c.slot].tag, "RED")
		t.eq(World.root.leaders["1"].name, "[RED] P1")
		h:leave(p)
		h:advance(2)
		t.eq(World.root.plots[c.slot].tag, nil)
		p, c = join(h, 1)
		t.eq(c.data.derived.supercolony.id, id)
		h:assertClean()
	end,
	["two servers can't both found the same tag"] = function(t)
		local a, b = twins()
		local p1, c1 = join(a, 1, true)
		local p2, c2 = join(b, 2, true)
		together(a, b)
		local results = {}
		for i, pair in { { a, p1 }, { b, p2 } } do
			local h, p = pair[1], pair[2]
			h:_spawn(function()
				h.callingPlayer = p
				results[i] = h:service("ReplicatedStorage")
					:FindFirstChild("Remotes")
					:FindFirstChild("FoundSupercolony")
					:InvokeServer("Twins " .. i, "DUO", 1, "leaf")
			end)
		end
		for _ = 1, 200 do
			a:advance(0.05)
			b:advance(0.05)
		end
		t.ok(results[1] ~= results[2], "exactly one wins")
		local winner, loser = c1, c2
		if results[2] then
			winner, loser = c2, c1
		end
		t.eq(read(a, "t_DUO").group, winner.data.supercolony.id)
		t.eq(loser.data.supercolony.id, nil)
		t.eq(loser.data.supercolony.op, nil)
		t.eq({ winner.data.amber, loser.data.amber }, { 500, 1000 })
		a:assertClean()
		b:assertClean()
	end,
	["a crash while founding gives the Amber back or the supercolony, never neither or both"] = function(t)
		for step = 1, 14 do
			local h = boot()
			local p, c = join(h, 1, true)
			h:advance(121, 1) -- autosaved: the wealth is on record
			local calls = h.dataStoreCalls
			h:_spawn(function()
				h.callingPlayer = p
				h:service("ReplicatedStorage")
					:FindFirstChild("Remotes")
					:FindFirstChild("FoundSupercolony")
					:InvokeServer("Phoenix", "PHX", 1, "leaf")
			end)
			for _ = 1, 400 do
				if h.dataStoreCalls >= calls + step then
					break
				end
				h:advance(0.05)
			end
			local epoch, stores = h.epoch + h.time + 700, h.stores -- the old lock has expired by then
			crash(h)
			local h2 = boot({ stores = stores, epoch = epoch, jobId = "job-2" })
			local _, c2 = join(h2, 1)
			h2:advance(5)
			local mine = c2.data.supercolony
			t.eq(mine.op, nil, "settled")
			t.eq(c2.data.amber, if mine.id then 500 else 1000, `amber after a crash at call {step}`)
			local tag = read(h2, "t_PHX")
			if mine.id then
				t.eq(tag.group, mine.id)
				t.ok(doc(h2, mine.id).members["1"])
			else
				t.ok(tag == nil or tag.group == "", "tag is free again")
			end
			h2:assertClean()
		end
	end,
	["founding while the stores stumble ends in one clear state"] = function(t)
		for _, trouble in { "dataStoreFails", "dataStoreLies", "dataStoreConflicts" } do
			for n = 1, 9, 2 do
				local h = boot()
				local p, c = join(h, 1, true)
				h[trouble] = n
				local ok = h:request(p, "FoundSupercolony", "Phoenix", "PHX", 1, "leaf")
				h:advance(130, 0.5)
				local mine = c.data.supercolony
				t.eq(mine.op, nil)
				t.eq(c.data.amber, if mine.id then 500 else 1000, `{trouble} {n}`)
				t.ok(not ok or mine.id, "accepted means founded")
				t.eq((read(h, "t_PHX") or { group = "" }).group, mine.id or "")
				h:assertClean()
			end
		end
	end,
	["requests: asked on one server, accepted on another, enrolled by the nudge or the poll"] = function(t)
		for _, deaf in { false, true } do
			local a, b = twins()
			local p1, _, id = found(a, 1, "ANT")
			t.ok(a:request(p1, "SetSupercolonyDoor", false, 0))
			local p2, c2 = join(b, 2)
			local _, how = b:request(p2, "JoinSupercolony", id)
			t.eq(how, "asked")
			t.eq(c2.data.supercolony.request, id)
			t.ok(not b:request(p2, "AnswerSupercolonyRequest", "2", true), "can't let oneself in")
			a.messagesFail, b.messagesFail = deaf, deaf
			advance(62, a, b)
			t.ok(a:request(p1, "AnswerSupercolonyRequest", "2", true))
			advance(65, a, b)
			t.eq({ c2.data.supercolony.id, c2.data.supercolony.request }, { id })
			t.eq(b:serverModule("World").root.plots[c2.slot].tag, "ANT")
			a:assertClean()
			b:assertClean()
		end
	end,
	["a request can be taken back, and a full search finds the group by tag"] = function(t)
		local h = boot()
		local p1, _, id = found(h, 1, "ANT")
		h:request(p1, "SetSupercolonyDoor", false, 0)
		local p2, c2 = join(h, 2)
		h:request(p2, "JoinSupercolony", id)
		t.eq(count(doc(h, id).requests), 1)
		t.ok(h:request(p2, "CancelSupercolonyRequest"))
		t.eq(count(doc(h, id).requests), 0)
		t.eq(c2.data.supercolony.request, nil)
		local _, hit = h:request(p2, "BrowseSupercolonies", "ant")
		t.eq(hit.found[1].id, id)
		h:advance(1)
		local _, miss = h:request(p2, "BrowseSupercolonies", "ZZZ")
		t.eq(#miss.found, 0)
		h:advance(1)
		local _, all = h:request(p2, "BrowseSupercolonies")
		t.eq({ all.top[1].tag, all.yard[1].tag, all.top[1].members }, { "ANT", "ANT", 1 })
		h:assertClean()
	end,
	["donations from two servers at once all arrive, exactly once"] = function(t)
		local a, b = twins()
		local p1, c1, id = found(a, 1, "ANT")
		local p2, c2 = join(b, 2, true)
		together(a, b)
		t.ok(b:request(p2, "JoinSupercolony", id))
		together(a, b)
		local before = c1.data.sugar
		a:request(p1, "DonateToSupercolony", 1000)
		t.eq(before - c1.data.sugar, 1000, "paid at once")
		b:request(p2, "DonateToSupercolony", 500)
		b.dataStoreConflicts, a.dataStoreLies = 5, 2
		advance(75, a, b)
		t.eq(doc(a, id).funds, 1500)
		t.eq(#c1.data.supercolony.outbox, 0)
		t.eq(#c2.data.supercolony.outbox, 0)
		a:request(p1, "DonateToSupercolony", 7)
		a.dataStoreFails = 50 -- a long outage
		advance(70, a, b)
		t.eq(doc(a, id).funds, 1500)
		a.dataStoreFails = 0
		advance(130, a, b)
		t.eq(doc(a, id).funds, 1507)
		a:assertClean()
		b:assertClean()
	end,
	["a crash at any moment of a delivery neither loses nor doubles Sugar"] = function(t)
		for step = 0, 6 do
			local h = boot()
			local p, c, id = found(h, 1, "ANT")
			c:set({ "sugar" }, 10000)
			h:advance(125, 1)
			h:request(p, "DonateToSupercolony", 4000)
			local calls = h.dataStoreCalls
			for _ = 1, 4000 do
				if h.dataStoreCalls >= calls + step then
					break
				end
				h:advance(0.05)
			end
			local epoch, stores = h.epoch + h.time + 700, h.stores
			crash(h)
			local h2 = boot({ stores = stores, epoch = epoch, jobId = "job-2" })
			local _, c2 = join(h2, 1)
			h2:advance(70, 0.5)
			t.eq(#c2.data.supercolony.outbox, 0)
			t.eq(c2.data.sugar + doc(h2, id).funds, 10000, `sum after a crash at call {step}`)
			h2:assertClean()
		end
	end,
	["leaving the server delivers after the save, and a failed delivery waits for the next visit"] = function(
		t
	)
		local h = boot()
		local p, _, id = found(h, 1, "ANT")
		h:request(p, "DonateToSupercolony", 100)
		h:leave(p)
		h:advance(2)
		t.eq(doc(h, id).funds, 100)
		p = join(h, 1)
		h:advance(1)
		h:request(p, "DonateToSupercolony", 11)
		h:leave(p)
		h:advance(0.05) -- the save is through, the delivery is not
		h.dataStoreFails = 10
		h:advance(20)
		t.eq(doc(h, id).funds, 100)
		h.dataStoreFails = 0
		join(h, 1)
		h:advance(2)
		t.eq(doc(h, id).funds, 111)
		h:assertClean()
	end,
	["shutdown with six members in one group finishes in time and delivers everything once"] = function(t)
		for _, trouble in { 0, 12 } do
			local h = boot()
			local _, _, id = found(h, 1, "ANT")
			local players = {}
			for i = 2, 6 do
				local p = join(h, i, true)
				t.ok(h:request(p, "JoinSupercolony", id))
				players[i] = p
			end
			for i = 2, 6 do
				h:request(players[i], "DonateToSupercolony", 10 ^ (i - 2))
			end
			h.dataStoreFails, h.dataStoreLies = trouble, trouble / 2
			local calls, start = h.dataStoreCalls, h.time
			h:shutdown() -- fails past 30 s
			t.ok(h.time - start < 28, "within the limit")
			if trouble == 0 then
				t.ok(h.time - start < 3, "quick when nothing is wrong")
				t.ok(h.dataStoreCalls - calls <= 6 + 6 + 1, "one save each, shared deliveries")
			end
			h.dataStoreFails, h.dataStoreLies = 0, 0
			local h2 = boot({ stores = h.stores, epoch = h.epoch + h.time + 1, jobId = "job-2" })
			for i = 2, 6 do
				join(h2, i)
			end
			h2:advance(3)
			t.eq(doc(h2, id).funds, 11111)
			h:assertClean()
			h2:assertClean()
		end
	end,
	["kicked while offline: out on the next visit, undelivered Sugar comes back"] = function(t)
		local a, b = twins()
		local p1, _, id = found(a, 1, "ANT")
		local p2, c2 = join(b, 2, true)
		together(a, b)
		b:request(p2, "JoinSupercolony", id)
		together(a, b)
		c2:set({ "sugar" }, 5000)
		b:request(p2, "DonateToSupercolony", 2000)
		b:leave(p2)
		b:advance(0.05)
		b.dataStoreFails = 10
		b:advance(20)
		b.dataStoreFails = 0
		t.eq(doc(a, id).funds, 0)
		together(a, b)
		t.ok(a:request(p1, "KickFromSupercolony", "2"))
		t.ok(not a:request(p1, "KickFromSupercolony", "1"), "not oneself")
		together(a, b)
		p2, c2 = join(b, 2)
		b:advance(2)
		t.eq(c2.data.supercolony.id, nil)
		t.eq(c2.data.derived.supercolony, nil)
		t.eq(c2.data.sugar, 5000)
		t.eq(b:serverModule("World").root.plots[c2.slot].tag, nil)
		t.ok(not b:request(p2, "JoinSupercolony", id), "sent away for a day")
		a:assertClean()
		b:assertClean()
	end,
	["kicked while playing elsewhere: perks and tag go within seconds"] = function(t)
		local a, b = twins()
		local p1, c1, id = found(a, 1, "ANT")
		local p2, c2 = join(b, 2)
		together(a, b)
		b:request(p2, "JoinSupercolony", id)
		local plain = c2:stat("build.speed")
		together(a, b)
		advance(1, a, b) -- long enough to be listening for news
		a:request(p1, "DonateToSupercolony", 1e6)
		t.ok(a:request(p1, "BuySupercolonyPerk", "digging", 1), "funds on their way are fetched first")
		t.near(c1:stat("build.speed"), 1.05, 1e-6)
		advance(2, a, b)
		t.near(c2:stat("build.speed"), plain + 0.05, 1e-6)
		t.ok(not b:request(p2, "BuySupercolonyPerk", "digging", 2), "members can't spend")
		t.ok(not b:request(p2, "SetSupercolonyRole", "2", "matriarch"))
		t.ok(not b:request(p2, "KickFromSupercolony", "1"))
		t.ok(not b:request(p2, "SetSupercolonyDoor", true, 0))
		t.ok(a:request(p1, "KickFromSupercolony", "2"))
		advance(2, a, b)
		t.eq(c2.data.supercolony.id, nil)
		t.near(c2:stat("build.speed"), plain, 1e-6)
		a:assertClean()
		b:assertClean()
	end,
	["the matriarch leaves: an heir on another server takes over; the last member out frees the tag"] = function(
		t
	)
		local a, b = twins()
		local p1, _, id = found(a, 1, "ANT")
		local p2, c2 = join(b, 2, true)
		together(a, b)
		b:request(p2, "JoinSupercolony", id)
		together(a, b)
		advance(1, a, b)
		t.ok(a:request(p1, "LeaveSupercolony"))
		advance(2, a, b)
		t.eq(c2.data.derived.supercolony.members["2"].role, "matriarch")
		t.ok(b:request(p2, "LeaveSupercolony"))
		advance(2, a, b)
		t.ok(doc(a, id).disbanded)
		t.eq(count(a.stores.AntColonyGroupRanks_v1), 0)
		b:advance(1)
		t.ok(b:request(p2, "FoundSupercolony", "Second try", "ANT", 1, "leaf"), "the tag is free")
		a:assertClean()
		b:assertClean()
	end,
	["trophies: only from rival supercolonies, capped per victim and day, and they rank the group"] = function(
		t
	)
		local h = boot()
		local Config = h:shared("Config/Supercolony")
		local _, c1, id = found(h, 1, "ANT")
		local _, c2 = join(h, 2, true)
		local Units = h:serverModule("Services/UnitService")
		local function kill(n, victim, killer)
			for _ = 1, n do
				Units.sim.onDeath(
					{ id = 0, nid = 0, owner = victim, def = h:shared("Config/Units").list[1] },
					killer
				)
			end
		end
		local function waiting()
			local n = 0
			for _, b in c1.data.supercolony.outbox do
				n += b.trophies
			end
			return n
		end
		kill(5, "2", "1")
		t.eq(waiting(), 0, "no supercolony, no trophy")
		h:advance(1)
		t.ok(h:request(c2.player, "FoundSupercolony", "Rivals", "RIV", 2, "sun"))
		kill(Config.VICTIM_CAP + 20, "2", "1")
		t.eq(waiting(), Config.VICTIM_CAP)
		h:advance(65, 0.5)
		t.eq(doc(h, id).trophies, Config.VICTIM_CAP)
		t.eq(serde.decode("json", h.stores.AntColonyGroupRanks_v1[id]), Config.VICTIM_CAP)
		h:leave(c1.player)
		h:advance(2)
		_, c1 = join(h, 1)
		h:advance(1)
		kill(3, "2", "1")
		t.eq(waiting(), 0, "a rejoin doesn't reset the cap")
		h:advance(86400, 30)
		kill(3, "2", "1")
		t.eq(waiting(), 3)
		h:assertClean()
	end,
	["trophies: land and bosses pay a little, each place once an hour, and friends cannot pass land around"] = function(
		t
	)
		local h = boot()
		local Config = h:shared("Config/Supercolony")
		local Bus, World = h:serverModule("Bus"), h:serverModule("World")
		local p1, c1 = found(h, 1, "ANT")
		local _, c2 = join(h, 2, true)
		local _, c3 = join(h, 3)
		h:advance(1)
		local function waiting()
			local n = 0
			for _, b in c1.data.supercolony.outbox do
				n += b.trophies
			end
			return n
		end
		-- what TerritoryService says when a flag goes up; `from` lost the place just before
		local function capture(colony, id, from)
			if from then
				Bus.territoryChanged:Fire(id, nil, from)
			end
			Bus.territoryChanged:Fire(id, colony.id, nil)
			Bus.metric:Fire(colony, "capture", 1, h:shared("Config/Territories").byId[id].kind)
		end
		local function gains(fn)
			local before = waiting()
			fn()
			return waiting() - before
		end
		t.eq(
			gains(function()
				capture(c1, "twig_4")
			end),
			1
		)
		t.eq(
			gains(function()
				capture(c1, "twig_4", "wild_1")
				capture(c1, "twig_4", "2")
			end),
			0,
			"the same place again"
		)
		t.eq(
			gains(function()
				capture(c1, "stump_4", "2")
			end),
			4,
			"a stranger's land"
		)
		World.set({ "allies" }, { ["1"] = { ["2"] = true }, ["2"] = { ["1"] = true } })
		t.eq(
			gains(function()
				capture(c1, "stump_5", "2")
				capture(c1, "home_" .. c2.slot)
			end),
			0,
			"an ally's land and mound"
		)
		World.set({ "allies" }, {})
		World.set({ "plots", c3.slot, "tag" }, "ANT")
		t.eq(
			gains(function()
				capture(c1, "stump_3", "3")
				capture(c1, "home_" .. c3.slot)
			end),
			0,
			"a member's land and mound"
		)
		World.set({ "plots", c3.slot, "tag" }, nil)
		t.eq(
			gains(function()
				capture(c1, "home_" .. c2.slot, nil)
			end),
			0,
			"their mound counted for this hour already"
		)
		t.eq(
			gains(function()
				capture(c1, "picnic", "2")
			end),
			15
		)
		t.eq(
			gains(function()
				Bus.metric:Fire(c1, "boss", 1, "boss_termite_king")
			end),
			10
		)
		h:advance(3600, 30)
		t.eq(c1.data.supercolony.extra, 30)
		t.eq(
			gains(function()
				capture(c1, "picnic", "2")
			end),
			Config.EXTRA_CAP - 30,
			"an hour later it pays again, up to the daily limit"
		)
		t.eq(
			gains(function()
				capture(c1, "flower_1")
				Bus.metric:Fire(c1, "boss", 1, "boss_mantis")
			end),
			0
		)
		h:advance(65, 0.5)
		t.eq(doc(h, c1.data.supercolony.id).trophies, Config.EXTRA_CAP)
		h:leave(p1)
		h:advance(2)
		local _, again = join(h, 1)
		t.eq(again.data.supercolony.extra, Config.EXTRA_CAP, "a rejoin doesn't reset it")
		capture(c2, "flower_1")
		t.eq(c2.data.supercolony.extra, 0, "nothing without a supercolony")
		h:assertClean()
	end,
	["every way to win trophies names real places and bosses, and an old save gets the new count"] = function(
		t
	)
		local h = Harness.new()
		local Config = h:shared("Config/Supercolony")
		local Territories, Units = h:shared("Config/Territories"), h:shared("Config/Units")
		local ids = {}
		for _, way in Config.ways do
			t.ok(not ids[way.id], way.id)
			ids[way.id] = true
			t.eq(way.metric ~= nil, way.pays ~= nil, way.id)
			for arg, pay in way.pays or {} do
				t.ok(Territories.kinds[arg] or Units.byId[arg], arg)
				t.ok(pay >= 1 and pay <= 15, arg)
			end
		end
		for kind in Territories.kinds do
			t.ok(Config.ways[2].pays[kind], kind)
		end
		for _, event in h:shared("Config/Events").list do
			t.ok(not event.boss or Config.ways[3].pays[event.boss], event.id)
		end
		t.ok(Config.EXTRA_CAP < Config.VICTIM_CAP, "rivals stay the best way")
		local saved = h:serverModule("Data/Template").new(0)
		saved.supercolony.extra = nil
		saved.supercolony.day = 5
		local upgraded = h:serverModule("Data/Template").upgrade(saved, 0)
		t.eq({ upgraded.supercolony.extra, upgraded.supercolony.day }, { 0, 5 })
	end,
	["the weekly chest opens once per player and week, even after changing groups"] = function(t)
		local h = boot()
		local Config, Logic = h:shared("Config/Supercolony"), h:shared("Logic/Supercolony")
		local Bus = h:serverModule("Bus")
		local p, c = found(h, 1, "ANT")
		t.ok(not h:request(p, "OpenSupercolonyChest"))
		local function finishWeek()
			for _, quest in Config.quests(Logic.week(h.epoch + h.time)) do
				Bus.metric:Fire(c, quest.metric, quest.target)
			end
			h:advance(65, 0.5)
		end
		finishWeek()
		local amber = c.data.amber
		t.ok(h:request(p, "OpenSupercolonyChest"))
		t.eq(c.data.amber, amber + Config.CHEST_AMBER)
		h:advance(1)
		t.ok(not h:request(p, "OpenSupercolonyChest"))
		h:request(p, "LeaveSupercolony")
		c:give("amber", 500)
		h:advance(1)
		t.ok(h:request(p, "FoundSupercolony", "Again", "TWO", 1, "leaf"))
		finishWeek()
		t.ok(not h:request(p, "OpenSupercolonyChest"), "not twice in a week")
		h:assertClean()
	end,
	["invitations open a closed door; mates ally without using a slot until they part"] = function(t)
		local h = boot()
		local p1, c1, id = found(h, 1, "ANT")
		h:request(p1, "SetSupercolonyDoor", false, 1000000)
		local p2, c2 = join(h, 2)
		local p3 = join(h, 3)
		t.ok(not h:request(p2, "InviteToSupercolony", "3"))
		t.ok(not h:request(p2, "JoinSupercolony", id), "too weak without an invitation")
		t.ok(h:request(p1, "InviteToSupercolony", "2"))
		h:advance(1)
		local _, how = h:request(p2, "JoinSupercolony", id)
		t.eq(how, "joined")
		local World = h:serverModule("World")
		t.ok(not World.areAllies("1", "2"), "mates are not allies by themselves")
		local function ally(a, idA, b, idB)
			h:request(a, "RequestAlly", idB)
			h:request(b, "RequestAlly", idA)
			return World.areAllies(idA, idB)
		end
		t.ok(ally(p1, "1", p3, "3"), "takes the only slot")
		t.ok(ally(p1, "1", p2, "2"), "a mate needs none")
		t.eq(c1:stat("ally.slots"), 1)
		h:request(p2, "LeaveSupercolony")
		t.ok(not World.areAllies("1", "2"))
		t.ok(World.areAllies("1", "3"))
		t.eq(c2.data.supercolony.id, nil)
		h:assertClean()
	end,
	["old saves without supercolony data load"] = function(t)
		local h = boot()
		local p = join(h, 1)
		h:leave(p)
		h:advance(2)
		local store = h.stores[h:shared("Config/Game").DATASTORE]
		local record = serde.decode("json", store.p_1)
		record.data.supercolony = nil
		store.p_1 = serde.encode("json", record)
		local _, c = join(h, 1)
		t.eq(c.data.supercolony.outbox, {})
		h:assertClean()
	end,
}
