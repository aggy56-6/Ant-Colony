local Harness = require("../harness")

local function boot(options)
	local h = Harness.new(options)
	local services = h:service("ServerScriptService"):FindFirstChild("Server"):FindFirstChild("Services")
	for _, name in
		{
			"UnitService",
			"TerritoryService",
			"ArmyService",
			"EventService",
			"BotService",
			"WorldService",
			"LeaderboardService",
			"TrialService", -- it copies the army
			"DevService",
		}
	do
		local module = services:FindFirstChild(name)
		if module then
			module:Destroy()
		end
	end
	h:runScripts("server")
	h:advance(0.1)
	return h, h:serverModule("Services/ColonyService")
end
local function join(h, name, id)
	local p = h:join(name, id)
	h:advance(1)
	return p, h:serverModule("Services/ColonyService").get(p)
end
-- The same player on a fresh server after `gap` seconds.
local function rejoin(h, p, gap, setup)
	h:leave(p)
	h:advance(1)
	local h2 = boot({ stores = h.stores, epoch = h.epoch + h.time + gap, jobId = "job-2" })
	if setup then
		setup(h2)
	end
	local p2, c2 = join(h2, p.Name, p.UserId)
	return h2, p2, c2
end
local function build(h, p, colony, id, x, z)
	colony:set({ "inventory", id }, (colony.data.inventory[id] or 0) + 1)
	local ok, uid = h:request(p, "Place", id, x, z, 0)
	assert(ok, uid)
	local b = colony.data.buildings[uid]
	if not b.built then
		b.work = 0
		colony:touch({ "buildings", uid })
		h:serverModule("Bus").modifiers:Fire(colony)
		h:advance(60, 1)
	end
	return uid
end

local function named(list, key)
	for _, item in list do
		if item.key == key then
			return item
		end
	end
	error("nothing called " .. key)
end
local function product(Shop, key)
	return named(Shop.products, key)
end
local function pass(Shop, key)
	return named(Shop.passes, key)
end

return {
	["placing spends one item, once, and only where it is legal"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		t.eq(h:request(p, "Place", "nursery", 28, 2, 0), false, "not owned")
		t.eq(h:request(p, "Place", "crumb_pile", 8, 40, 0), false, "off the land")
		t.eq(h:request(p, "Place", "crumb_pile", 39, 15, 0), false, "occupied")
		t.eq(c.data.inventory.crumb_pile, 2, "failures cost nothing")
		t.ok(h:request(p, "Place", "crumb_pile", 28, 2, 0))
		t.ok(h:request(p, "Place", "crumb_pile", 32, 2, 0))
		t.eq(h:request(p, "Place", "crumb_pile", 36, 2, 0), false, "none left")
		t.eq(c.data.inventory.crumb_pile, nil)
		c:set({ "inventory", "queens_court" }, 1)
		t.eq(h:request(p, "Place", "queens_court", 38, 0, 0), false, "needs research")
		c:set({ "inventory", "digger_den" }, 2)
		t.ok(h:request(p, "Place", "digger_den", 40, 2, 0))
		t.eq(h:request(p, "Place", "digger_den", 48, 2, 0), false, "limit")
		t.eq(c.data.derived.diggers, 6, "instant building works at once")
		h:assertClean()
	end,
	["dig queue: sharing, priority, countdowns"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		h:settle(p)
		c:set({ "inventory", "nursery" }, 9)
		local uids = {}
		for i = 1, 7 do
			local ok, uid =
				h:request(p, "Place", "nursery", 24 + ((i - 1) % 5) * 6, if i > 5 then 4 else 0, 0)
			t.ok(ok, uid)
			uids[i] = uid
		end
		local b = c.data.buildings
		local now = h.epoch + h.time
		t.near(b[uids[1]].doneAt, now + 15, 0.5)
		t.ok(b[uids[6]].queued and b[uids[6]].doneAt == nil, "sixth waits for a digger")
		t.eq(c.data.derived.diggersBusy, 5)
		t.ok(h:request(p, "PrioritizeDig", uids[7]))
		t.ok(b[uids[7]].doneAt, "jumped the queue")
		t.ok(b[uids[5]].queued, "and pushed the last one out")
		h:advance(16)
		t.ok(b[uids[1]].built and b[uids[7]].built)
		-- 5 and 6 are left for 5 diggers: 3 + 2
		t.eq(c.data.derived.diggersBusy, 5)
		h:advance(15)
		t.eq(#c.data.digQueue, 0)
		t.eq(c.data.derived.workers, 2 * 4 + 7 * 9)
		local world = h:serverModule("World").root.plots["1"].buildings
		t.ok(world[uids[6]].built, "mirrored for everyone")
		-- a lone job gets three diggers: 15 s of work at 1.96x
		t.ok(h:request(p, "Place", "nursery", 36, 4, 0))
		h:advance(7)
		t.eq(#c.data.digQueue, 1)
		h:advance(1)
		t.eq(#c.data.digQueue, 0)
		h:assertClean()
	end,
	["buildings are sold straight out of the Stash, never more than are there"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c:set({ "inventory", "crumb_pile" }, 3)
		local sugar = c.data.sugar
		t.eq(h:request(p, "SellItem", "crumb_pile", 4), false)
		t.eq(h:request(p, "SellItem", "nothing", 1), false)
		t.eq(h:request(p, "SellItem", "crumb_pile", 0), false)
		t.eq(h:request(p, "SellItem", "crumb_pile", 0.5), false)
		t.eq(c.data.sugar, sugar)
		t.ok(h:request(p, "SellItem", "crumb_pile", 2))
		t.eq(c.data.inventory.crumb_pile, 1)
		t.eq(c.data.sugar, sugar + 30)
		t.ok(h:request(p, "SellItem", "crumb_pile", 1))
		t.eq(c.data.inventory.crumb_pile, nil)
		h:assertClean()
	end,
	["selling and picking up return the right things exactly once"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local uid = build(h, p, c, "crumb_pile", 28, 2)
		h:advance(20)
		local sugar = c.data.sugar
		t.ok(h:request(p, "SellBuilding", uid))
		t.eq(h:request(p, "SellBuilding", uid), false)
		t.eq(c.data.sugar, sugar + 15)
		t.ok(c.data.materials.crumbs > 10, "its output went to the stores")
		local again = build(h, p, c, "crumb_pile", 28, 2)
		local had = c.data.inventory.crumb_pile
		t.ok(h:request(p, "PickUp", again))
		t.eq(h:request(p, "PickUp", again), false)
		t.eq(c.data.inventory.crumb_pile, had + 1)
		c.data.sugar = 1500
		t.ok(h:request(p, "BuyLand", 1, 0))
		t.eq(h:request(p, "BuyLand", 1, 0), false, "already owned")
		t.eq(c.data.sugar, 0)
		t.ok(h:serverModule("World").root.plots["1"].land["1,0"])
		h:assertClean()
	end,
	["production, collecting and selling cannot be doubled"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local uid = build(h, p, c, "crumb_pile", 28, 2)
		h:request(p, "Collect", uid)
		c:set({ "materials" }, {})
		h:advance(100, 1)
		c:setSource("test", { { stat = "forage.rate", op = "pct", value = 1 } })
		h:advance(100, 1)
		local ok, got = h:request(p, "Collect", uid)
		t.ok(ok)
		t.near(got.crumbs, 180, 2, "100 s at 0.6 then 100 s at 1.2")
		t.eq(h:request(p, "Collect", uid), false)
		local sugar, price = c.data.sugar, h:serverModule("World").root.market.prices.crumbs
		local sold, sale = h:request(p, "Sell", "crumbs")
		t.ok(sold)
		t.eq(sale.total, math.floor(got.crumbs * 3 * price + 1e-6))
		t.eq(h:request(p, "Sell", "crumbs"), false)
		t.eq(c.data.sugar, sugar + sale.total)
		h:advance(5000, 5)
		local _, full = h:request(p, "Collect", uid)
		t.eq(full.crumbs, 360, "as much as one pile lets you carry")
		t.near(c.data.buildings[uid].stored, 360, 1, "capped at ten minutes of its doubled output")
		t.eq(h:request(p, "Sell", "gold"), false)
		h:assertClean()
	end,
	["shop purchases respect stock, money and limits"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local item
		for _, i in c.data.shop.items do
			if i.id == "egg_chamber" then
				item = i
			end
		end
		item.stock = 3
		t.eq(h:request(p, "BuyItem", "egg_chamber", 4), false)
		c.data.sugar = 300
		t.ok(h:request(p, "BuyItem", "egg_chamber", 2))
		t.eq(h:request(p, "BuyItem", "egg_chamber", 1), false, "broke")
		t.eq(c.data.sugar, 0)
		t.eq(item.stock, 1)
		t.eq(c.data.inventory.egg_chamber, 2)
		t.eq(h:request(p, "BuyItem", "royal_vat", 1), false, "never sold")
		table.insert(c.data.shop.items, { id = "digger_den", stock = 3 })
		c.data.sugar = 1e6
		t.eq(h:request(p, "BuyItem", "digger_den", 2), false, "limit 1")
		t.ok(h:request(p, "BuyItem", "digger_den", 1))
		t.eq(h:request(p, "BuyItem", "digger_den", 1), false)
		-- the rotation survives a rejoin, then restocks on time
		local at = c.data.shop.restockAt
		local h2, _, c2 = rejoin(h, p, 5)
		t.near(c2.data.shop.restockAt, at, 0.01)
		h2:advance(300, 1)
		t.ok(c2.data.shop.restockAt > at)
		h:assertClean()
		h2:assertClean()
	end,
	["runners buy flagged items at restock"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		t.eq(h:request(p, "SetAutoBuy", "nursery", true), false, "no post yet")
		c:set({ "research", "done", "auto_buy" }, true)
		build(h, p, c, "market_runner", 26, 2)
		c.data.sugar = 1400
		for _, i in c.data.shop.items do
			if i.id == "nursery" then
				i.stock = 5
			end
		end
		t.ok(h:request(p, "SetAutoBuy", "nursery", true))
		t.eq(c.data.inventory.nursery, 2, "as many as it can pay for")
		t.eq(c.data.sugar, 0)
		c.data.sugar = 700
		h:advance(301, 1)
		t.eq(c.data.inventory.nursery, 3)
		h:assertClean()
	end,
	["offline foraging is capped per forager, and by offline time for haulers"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local uid = build(h, p, c, "crumb_pile", 28, 2)
		h:request(p, "Collect", uid)
		c:set({ "materials" }, {})
		local h2, p2, c2 = rejoin(h, p, 86400)
		local _, got = h2:request(p2, "Collect", uid)
		t.eq(got.crumbs, 360, "ten minutes of output")
		c2:set({ "passes", "auto_collect" }, true)
		c2:set({ "materials" }, {})
		local h3, p3, c3 = rejoin(h2, p2, 86400)
		-- half as much again with the pass; the rest waits in the forager until that is full too
		t.eq(c3.data.materials.crumbs, 540)
		t.near(c3.data.buildings[uid].stored, 360, 5)
		-- a granary fills only to storage.cap
		c3:set({ "passes" }, {})
		c3:setSource("passes", {})
		c3:set({ "materials" }, { crumbs = 10 })
		local granary = build(h3, p3, c3, "granary", 32, 2)
		h3:advance(60, 5)
		t.ok(c3.data.buildings[granary].goods.crumbs > 10, "brought to the granary")
		t.eq(c3.data.materials.crumbs, 10, "not to the stores")
		c3.data.buildings[granary].goods.crumbs = 7990
		h3:advance(300, 5)
		t.eq(c3.data.buildings[granary].goods.crumbs, 8000)
		local ok, goods = h3:request(p3, "Collect", granary)
		t.ok(ok)
		t.eq(goods.crumbs, 350, "as much as one can carry")
		t.eq(c3.data.materials.crumbs, 360, "by hand")
		t.eq(c3.data.buildings[granary].goods.crumbs, 7650, "the rest stays")
		c3:set({ "materials" }, {})
		c3.data.buildings[granary].goods.crumbs = 200
		-- an empty pile, so that little more comes
		c3.data.buildings[uid].stored, c3.data.buildings[uid].lastTick = 0, h3.epoch + h3.time
		t.ok(h3:request(p3, "Collect", granary))
		t.eq(c3.data.materials.crumbs, 200)
		t.eq(h3:request(p3, "Collect", granary), false, "once")
		h3:advance(20, 5)
		local left = c3.data.buildings[granary].goods.crumbs
		t.ok(left > 0)
		t.ok(h3:request(p3, "PickUp", granary))
		t.eq(c3.data.materials.crumbs, 200 + left, "nothing is lost with the granary")
		h3:assertClean()
	end,
	["a chamber makes foragers faster, and everybody can see who works"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		h:settle(p)
		c.data.buildings["2"] = nil -- four workers
		local uids = {}
		for i = 1, 3 do
			uids[i] = build(h, p, c, "crumb_pile", 24 + i * 4, 2)
		end
		local out, shown = c.data.derived.output, h:serverModule("World").root.plots["1"].buildings
		t.eq({ out[uids[1]].crew, out[uids[2]].crew, out[uids[3]].crew }, { 2, 2, 0 })
		t.eq(shown[uids[3]].crew, 0)
		h:request(p, "Collect", uids[3])
		h:advance(30)
		t.eq(h:request(p, "Collect", uids[3]), false, "nobody there, nothing made")
		build(h, p, c, "egg_chamber", 40, 4)
		t.eq(out[uids[3]].crew, 2)
		t.eq(shown[uids[3]].crew, 2)
		t.near(out[uids[3]].rate, 0.6, 1e-9)
		h:advance(10)
		t.ok(h:request(p, "Collect", uids[3]))
		h:assertClean()
	end,
	["all diggers can be sent to one building and spread out again"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		h:settle(p)
		c:set({ "inventory", "clay_flats" }, 3)
		local uids = {}
		for i = 1, 3 do
			local _, uid = h:request(p, "Place", "clay_flats", 16 + i * 9, 2, 0)
			uids[i] = uid
		end
		local b = c.data.buildings
		t.ok(h:request(p, "FocusDig", uids[3]))
		t.eq(c.data.digFocus, uids[3])
		t.ok(b[uids[1]].queued and b[uids[2]].queued, "the others wait")
		t.near(b[uids[3]].doneAt - (h.epoch + h.time), 300 / (1.96 + 0.72), 3)
		t.ok(h:request(p, "FocusDig", uids[3]), "again")
		t.eq(c.data.digFocus, nil)
		t.ok(b[uids[1]].doneAt and b[uids[2]].doneAt, "everyone back to work")
		t.ok(h:request(p, "FocusDig", uids[2]))
		h:advance(130)
		t.ok(b[uids[2]].built)
		t.eq(c.data.digFocus, nil, "over when it is dug")
		t.ok(b[uids[1]].doneAt, "and the others go on")
		t.eq(h:request(p, "FocusDig", uids[2]), false, "finished")
		h:assertClean()
	end,
	["queued research starts by itself, in order, and pays when it starts"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		h:settle(p)
		local r = c.data.research
		c.data.sugar = 15000 + 30000
		t.ok(h:request(p, "StartResearch", "crowd_1"))
		t.eq(h:request(p, "QueueResearch", "crowd_1", true), false, "already under way")
		t.eq(h:request(p, "QueueResearch", "crowd_3", true), false, "needs crowd_2 first")
		t.ok(h:request(p, "QueueResearch", "dig_1", true))
		t.ok(h:request(p, "QueueResearch", "crowd_2", true), "its need is being learned")
		t.ok(h:request(p, "QueueResearch", "crowd_3", true), "its need is in the queue")
		t.eq(h:request(p, "QueueResearch", "dig_1", true), false, "once")
		t.eq(c.data.sugar, 30000, "waiting costs nothing")
		h:advance(121)
		t.ok(r.done.crowd_1 and r.active.dig_1)
		t.eq(r.queue, { "crowd_2", "crowd_3" })
		t.eq(c.data.sugar, 0)
		h:advance(200)
		t.ok(r.done.dig_1)
		t.eq(next(r.active), nil, "no Sugar for the next one yet")
		c.data.sugar = 1e6
		h:advance(2)
		t.ok(r.active.crowd_2)
		t.ok(h:request(p, "QueueResearch", "dig_2", true))
		t.ok(h:request(p, "QueueResearch", "dig_3", true))
		t.ok(h:request(p, "QueueResearch", "dig_2", false))
		t.eq(r.queue, { "crowd_3" }, "what needed it went too")
		h:assertClean()
	end,
	["digs and research carry on across servers"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		h:settle(p)
		c:set({ "inventory", "clay_flats" }, 1) -- 300 s of work
		local _, uid = h:request(p, "Place", "clay_flats", 26, 2, 0)
		h:request(p, "Place", "crumb_pile", 38, 2, 0)
		c.data.sugar = 1e6
		t.ok(h:request(p, "StartResearch", "crowd_1")) -- 120 s
		t.eq(h:request(p, "StartResearch", "crowd_1"), false, "no double start")
		t.eq(h:request(p, "StartResearch", "dig_1"), false, "one slot")
		t.eq(c.data.sugar, 1e6 - 15000)
		h:advance(30)
		local left = c.data.buildings[uid].doneAt - (h.epoch + h.time)
		local h2, p2, c2 = rejoin(h, p, 60)
		local b = c2.data.buildings[uid]
		t.near(b.doneAt - (h2.epoch + h2.time), left - 62, 1.5, "digging went on")
		t.eq(c2.data.research.done.crowd_1, nil)
		h2:advance(35, 1)
		t.eq(c2.data.research.done.crowd_1, true)
		t.eq(c2.data.derived.workerCap, 200)
		local h3, _, c3 = rejoin(h2, p2, 3600)
		t.ok(c3.data.buildings[uid].built)
		t.eq(#c3.data.digQueue, 0)
		t.eq(c3.data.derived.workers, 2 * 4 + 45)
		h:assertClean()
		h2:assertClean()
		h3:assertClean()
	end,
	["away, only what had diggers is finished; the rest of the queue starts at the return"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		h:settle(p)
		c:set({ "inventory" }, { nursery = 6, crumb_pile = 2 })
		local uids = {}
		for i = 0, 5 do -- 15 s each, five diggers
			local _, uid = h:request(p, "Place", "nursery", 24 + i * 6, 0, 0)
			table.insert(uids, uid)
		end
		for i = 0, 1 do
			local _, uid = h:request(p, "Place", "crumb_pile", 24 + i * 4, 8, 0)
			table.insert(uids, uid)
		end
		local due = c.data.buildings[uids[1]].doneAt
		local h2, p2, c2 = rejoin(h, p, 7200)
		local b, now = c2.data.buildings, h2.epoch + h2.time
		for i = 1, 5 do
			t.ok(b[uids[i]].built, "had a digger")
		end
		t.near(b[uids[1]].lastTick, due, 0.1, "done when its countdown said")
		t.ok(not b[uids[6]].built, "waited")
		-- three sites for five diggers, so the first gets two
		t.near(b[uids[6]].doneAt, now - 1 + 15 / 1.6, 0.2, "and starts now, from the beginning")
		t.ok(not b[uids[7]].built and not b[uids[8]].built)
		local built, starting = h2:serverModule("Services/BuildingService").dugAway(c2)
		t.eq({ built, starting }, { { nursery = 5 }, 3 })
		h2:advance(20)
		t.eq(#c2.data.digQueue, 0)
		-- a hop to another yard costs nobody anything
		c2:set({ "inventory" }, { clay_flats = 1 })
		local _, flats = h2:request(p2, "Place", "clay_flats", 26, 14, 0)
		h2:advance(100)
		local left = c2.data.buildings[flats].doneAt - (h2.epoch + h2.time)
		local h3, _, c3 = rejoin(h2, p2, 5)
		t.near(c3.data.buildings[flats].doneAt - (h3.epoch + h3.time), left - 7, 1.5)
		h:assertClean()
		h2:assertClean()
		h3:assertClean()
	end,
	["away: one site with every digger, a Digger Den, and a crash"] = function(t)
		local h, Colonies = boot()
		local p, c = join(h, "A", 1)
		h:settle(p)
		h:shared("Config/Buildings").get("digger_den").buildTime = 60
		c:set({ "inventory" }, { nursery = 6, digger_den = 1, crumb_pile = 1 })
		local _, den = h:request(p, "Place", "digger_den", 24, 14, 0)
		local others = {}
		for i = 0, 5 do
			local _, uid = h:request(p, "Place", "nursery", 24 + i * 6, 0, 0)
			table.insert(others, uid)
		end
		t.ok(h:request(p, "FocusDig", den))
		h:env("server").spawn(function()
			Colonies.save(c)
		end)
		h:advance(2)
		-- the server dies here: what it did after that save is gone, and so is the lock it held
		t.ok(h:request(p, "FocusDig", den), "after the save: everyone spreads out")
		h:advance(5)
		local h2 = boot({ stores = h.stores, epoch = h.epoch + h.time + 3600, jobId = "job-2" })
		local _, c2 = join(h2, "A", 1)
		h2:advance(30)
		if not c2 then
			c2 = h2:serverModule("Services/ColonyService").get(h2:service("Players"):GetPlayers()[1])
		end
		local b = c2.data.buildings
		t.ok(b[den].built, "the one with all the diggers")
		t.eq(c2.data.digFocus, nil)
		t.eq(c2.data.derived.diggers, 6, "the den's digger")
		local built, starting = h2:serverModule("Services/BuildingService").dugAway(c2)
		t.eq({ built, starting }, { { digger_den = 1 }, 6 }, "and all six get someone at once")
		for _, uid in others do
			t.ok(b[uid].built, "dug after the return")
		end
		h2:assertClean()
	end,
	["a forager dug away earns from the moment it was finished"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		h:settle(p)
		c:set({ "inventory" }, { clay_pit = 1 })
		local _, uid = h:request(p, "Place", "clay_pit", 26, 0, 0)
		local left = c.data.buildings[uid].doneAt - (h.epoch + h.time)
		local h2, _, c2 = rejoin(h, p, left + 98)
		local b = c2.data.buildings[uid]
		t.ok(b.built)
		local stored = h2:shared("Logic/Production")
			.stored(b, c2.data.derived.output[uid], h2.epoch + h2.time)
		t.near(stored, 0.6 * 100, 2)
		h2:assertClean()
	end,
	["a chamber dug offline does not backdate its workers"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c.data.buildings["2"] = nil -- one chamber, four workers: two foragers
		c:set({ "inventory", "crumb_pile" }, 3)
		for i = 1, 3 do
			h:request(p, "Place", "crumb_pile", 24 + i * 4, 2, 0)
		end
		h:advance(20)
		t.eq(c.data.derived.jobs, 6)
		t.eq(c.data.derived.employed, 4)
		c:set({ "inventory", "clay_flats" }, 1)
		h:request(p, "Place", "clay_flats", 26, 14, 0)
		local left = c.data.buildings["6"].doneAt - (h.epoch + h.time)
		local h2, _, c2 = rejoin(h, p, left + 48)
		local out = c2.data.derived.output["5"]
		t.eq(out.crew, 2, "third forager is staffed now")
		local stored = h2:shared("Logic/Production").stored(c2.data.buildings["5"], out, h2.epoch + h2.time)
		t.near(stored, 0.6 * 50, 2, "only since the chamber was finished")
	end,
	["everyone who comes back is welcomed, with everything the time away brought"] = function(t)
		local heard
		local function listen(h, p)
			heard = nil
			h:runScripts("client", p)
			h:find("ReplicatedStorage/Shared/Net", h:env("client", p)).on("Effect", function(name, data)
				if name == "offline" then
					heard = data
				end
			end)
			h:advance(2)
			return heard
		end
		local h = boot()
		local p, c = join(h, "A", 1)
		t.eq(listen(h, p), nil, "not on the first visit")
		-- in the middle of the tutorial there are other things to say
		local h2, p2, c2 = rejoin(h, p, 600)
		t.eq(listen(h2, p2), nil)
		h2:settle(p2)
		-- a moment away, nothing earned
		local h3, p3, c3 = rejoin(h2, p2, 2)
		t.ok(listen(h3, p3), "always")
		t.eq({ next(heard.goods), next(heard.built), heard.sugar, heard.full }, { nil, nil, 0, false })
		-- a night with both passes: sold for the player, up to the limit
		c3:set({ "passes" }, { auto_collect = true, auto_sell = true })
		c3:set({ "settings", "autoSellAt" }, 0.1)
		local uid = build(h3, p3, c3, "crumb_pile", 28, 2)
		h3:request(p3, "Collect", uid)
		h3:request(p3, "Sell")
		c3.data.sugar = 1e6
		t.ok(h3:request(p3, "StartResearch", "crowd_1"))
		local h4, p4, c4 = rejoin(h3, p3, 9 * 3600)
		local earned = c4.data.sugar - (1e6 - 15000)
		t.ok(listen(h4, p4))
		t.near(heard.sugar, earned, 30)
		t.ok(earned > 0.6 * 7200 * 3 * 0.6, "two hours of crumbs")
		t.eq(next(heard.goods), nil, "nothing left to sell")
		t.eq(heard.research, { "crowd_1" })
		t.eq(heard.limit, 7200, "the rest of the night did not count")
		for _, one in { h, h2, h3, h4 } do
			one:assertClean()
		end
		t.ok(c and c2)
	end,
	["a save from before foragers wanted so many workers goes on with what it has"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		h:settle(p)
		local b = c.data.buildings
		local function put(id, x, z)
			local uid = tostring(c.data.nextUid)
			c:set({ "nextUid" }, c.data.nextUid + 1)
			c:set(
				{ "buildings", uid },
				{ id = id, x = x, z = z, rot = 0, built = true, stored = 50, lastTick = 0, worker = true }
			)
			return uid
		end
		local vat, vault = put("jelly_vat", 24, 0), put("golden_vault", 34, 0)
		b[vat].lastTick, b[vault].lastTick = h.epoch + h.time, h.epoch + h.time
		c:set({ "materials" }, { honey = 5 })
		local h2, p2, c2 = rejoin(h, p, 60)
		local out = c2.data.derived.output
		t.eq({ out[vat].crew, out[vat].jobs }, { 8, 22 }, "the best one gets everybody there is")
		t.ok(out[vat].rate > 0)
		t.eq({ out[vault].crew, out[vault].jobs }, { 0, 15 })
		t.ok(c2.data.buildings[vault].stored >= 50, "what was made is still there")
		t.eq(c2.data.materials.honey, 5)
		t.ok(h2:request(p2, "Collect", vault))
		h:assertClean()
		h2:assertClean()
	end,
	["receipts: replayed, failed saves, unknown products"] = function(t)
		local h = boot()
		local Shop = h:shared("Config/Shop")
		product(Shop, "amber_40").id = 101
		product(Shop, "starter_pack").id = 105
		local p, c = join(h, "A", 1)
		local process = h:service("MarketplaceService").ProcessReceipt
		local function receipt(id, product, player)
			local out
			h:env("server").spawn(function()
				out = process({ PurchaseId = id, ProductId = product, PlayerId = player or 1 }).Name
			end)
			h:advance(20)
			return out
		end
		t.eq(receipt("r1", 101), "PurchaseGranted")
		t.eq(receipt("r1", 101), "PurchaseGranted")
		t.eq(c.data.amber, 40, "granted once")
		h.dataStoreFails = 3
		t.eq(receipt("r2", 101), "NotProcessedYet", "save failed")
		t.eq(receipt("r2", 101), "PurchaseGranted")
		t.eq(c.data.amber, 80, "the retry does not grant twice")
		t.eq(receipt("r3", 0), "NotProcessedYet")
		t.eq(receipt("r4", 101, 99), "NotProcessedYet", "not in this server")
		t.eq(receipt("r5", 105), "PurchaseGranted")
		t.eq(c.data.inventory.nursery, 2)
		t.ok(c.data.claims.starter_pack)
		local h2, _, c2 = rejoin(h, p, 5, function(h2)
			product(h2:shared("Config/Shop"), "amber_40").id = 101
		end)
		local again = h2:service("MarketplaceService").ProcessReceipt
		h2:env("server").spawn(function()
			again({ PurchaseId = "r1", ProductId = 101, PlayerId = 1 })
		end)
		h2:advance(2)
		t.eq(c2.data.amber, 130, "remembered across servers")
		h:assertClean()
		h2:assertClean()
	end,
	["a stale save retried late never overwrites a newer one"] = function(t)
		local h, Colonies = boot()
		local _, c = join(h, "A", 1)
		h.dataStoreFails = 1
		h:env("server").spawn(function()
			Colonies.save(c)
		end)
		h:advance(0.05)
		c:give("amber", 9)
		h:env("server").spawn(function()
			Colonies.save(c)
		end)
		h:advance(5)
		local record = require("@lune/serde").decode("json", h.stores[h:shared("Config/Game").DATASTORE].p_1)
		t.eq(record.data.amber, 9)
	end,
	["gamepasses: owned, bought, cached through an outage"] = function(t)
		local h = boot()
		local Shop = h:shared("Config/Shop")
		pass(Shop, "double_workers").id, pass(Shop, "double_sugar").id = 33, 77
		h.passes["1:33"] = true
		local p, c = join(h, "A", 1)
		t.eq(c.data.derived.workerCap, 450)
		t.eq(c.data.derived.workers, 16, "doubled chambers")
		h:_fire(h:service("MarketplaceService"), "PromptGamePassPurchaseFinished", p, 77, true)
		h:advance(5)
		t.eq(c.data.derived.incomeMult, 1, "a faked purchase signal gives nothing")
		h.passes["1:77"] = true
		h:advance(5)
		t.eq(c.data.derived.incomeMult, 2, "confirmed as soon as Roblox agrees")
		h:_fire(h:service("MarketplaceService"), "PromptGamePassPurchaseFinished", p, 0, true)
		h:assertClean()
	end,
	["queens: court needed, one free roll, duplicates, thrones, policy"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		t.eq(h:request(p, "RollQueen"), false)
		c:set({ "research", "done", "royal_court" }, true)
		build(h, p, c, "queens_court", 26, 0)
		local ok, first = h:request(p, "RollQueen")
		t.ok(ok, first)
		t.eq(first.duplicate, false)
		t.eq(h:request(p, "RollQueen"), false, "no Amber")
		t.eq(c.data.amber, 0)
		c.data.amber = 125 * 40
		local back = 0
		for i = 1, 40 do
			h:advance(1, 0.5)
			local rolled, r = h:request(p, "RollQueen")
			t.ok(rolled, r)
			t.eq(r.full or not r.duplicate, c.data.queens.pending == nil)
			if r.full then
				back += r.amber
			elseif r.duplicate then
				t.ok(r.amber >= 62)
				local before = c.data.queens.owned[r.id]
				t.ok(h:request(p, "AnswerQueen", i % 2 == 0))
				t.eq(c.data.queens.owned[r.id], before + (if i % 2 == 0 then 1 else 0))
				back += if i % 2 == 0 then 0 else r.amber
				t.eq(h:request(p, "AnswerQueen", false), false, "only once")
			end
		end
		t.eq(c.data.amber, back)
		t.ok(back > 0)
		t.eq(c.data.queens.rolls, 41)
		c.data.queens.owned = {}
		t.eq(h:request(p, "EquipQueen", "nobody", true), false)
		c.data.queens.owned.goldie = 1
		c.data.queens.owned.sorrel = 1
		t.ok(h:request(p, "EquipQueen", "goldie", true))
		t.eq(c.data.derived.incomeMult, 1.45)
		t.eq(h:request(p, "EquipQueen", "goldie", true), false)
		t.eq(h:request(p, "EquipQueen", "sorrel", true), false, "one throne")
		t.ok(h:request(p, "EquipQueen", "goldie", false))
		t.eq(c.data.derived.incomeMult, 1)
		h:assertClean()

		local strict = boot()
		strict.policy.ArePaidRandomItemsRestricted = true
		local p2, c2 = join(strict, "B", 2)
		c2:set({ "research", "done", "royal_court" }, true)
		build(strict, p2, c2, "queens_court", 26, 0)
		t.eq(strict:request(p2, "RollQueen"), false)
		t.eq(c2.data.queens.freeRollUsed, false)
	end,
	["queens: an unanswered guest survives leaving, and stays when the next one is invited"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c:set({ "research", "done", "royal_court" }, true)
		build(h, p, c, "queens_court", 26, 0)
		local Queens = h:shared("Config/Queens")
		-- everybody is here, so whoever comes was here before
		for _, q in Queens.list do
			c:set({ "queens", "owned", q.id }, 1)
		end
		c:set({ "queens", "freeRollUsed" }, true)
		c:set({ "queens", "rolls" }, 5)
		c:set({ "amber" }, 250)
		t.ok(h:request(p, "RollQueen"))
		local guest = t.ok(c.data.queens.pending)
		h:leave(p)
		h:advance(1)
		p, c = join(h, "A", 1)
		t.eq(c.data.queens.pending, guest)
		t.eq(c.data.amber, 125)
		h:advance(1)
		t.ok(h:request(p, "RollQueen"))
		t.eq(c.data.queens.owned[guest.id], 2, "kept")
		local second = c.data.queens.pending
		t.ok(h:request(p, "AnswerQueen", false))
		t.eq(c.data.amber, second.refund)
		h:advance(1)
		c:set({ "amber" }, 0)
		t.eq(h:request(p, "RollQueen"), false)
		h:assertClean()
	end,
	["queens: levels make a crown stronger; selling takes a copy, then the crown, and she stays met"] = function(
		t
	)
		local h = boot()
		local p, c = join(h, "A", 1)
		local Queens = h:shared("Config/Queens")
		t.eq(h:request(p, "SellQueen", "goldie"), false)
		t.eq(h:request(p, "SellQueen", "nobody"), false)
		c:set({ "queens", "owned" }, { goldie = 2 })
		c:set({ "queens", "met" }, { goldie = true })
		c:set({ "queens", "pending" }, { id = "goldie", refund = 62 })
		t.ok(h:request(p, "EquipQueen", "goldie", true))
		t.eq(c.data.derived.incomeMult, 1.54)
		t.ok(h:request(p, "AnswerQueen", true))
		t.eq(c.data.derived.incomeMult, 1.63, "a kept copy counts at once")
		for left = 2, 0, -1 do
			local before = c.data.amber
			t.ok(h:request(p, "SellQueen", "goldie"))
			t.eq(c.data.amber, before + Queens.sell.Legendary)
			t.eq(c.data.queens.owned.goldie, if left > 0 then left else nil)
			t.eq(#c.data.queens.equipped, if left > 0 then 1 else 0)
			h:advance(1)
		end
		t.eq(c.data.derived.incomeMult, 1)
		t.eq(h:request(p, "SellQueen", "goldie"), false)
		t.eq(c.data.queens.met.goldie, true)
		h:assertClean()
	end,
	["crafting takes its inputs once and pays out once"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c:set({ "research", "done", "tinkering" }, true)
		build(h, p, c, "tinker_burrow", 26, 2)
		c:set({ "materials" }, { pollen = 2000, honeydew = 4000 })
		c:set({ "inventory", "scent_marker_work" }, 2)
		t.ok(h:request(p, "Craft", "elder_marker"))
		t.eq(h:request(p, "Craft", "elder_marker"), false, "one bench")
		t.eq(c.data.materials, { pollen = 1000, honeydew = 2000 })
		t.eq(h:request(p, "ClaimCraft", "1"), false, "too early")
		h:advance(1201, 5)
		t.ok(h:request(p, "ClaimCraft", "1"))
		t.eq(h:request(p, "ClaimCraft", "1"), false)
		t.eq(c.data.inventory.elder_marker, 1)
		t.eq(h:request(p, "Craft", "royal_vat"), false, "tier locked")
		t.eq(h:request(p, "UnlockCraftTier", 3), false, "in order")
		c.data.sugar = 1e7
		h:advance(2)
		t.ok(h:request(p, "UnlockCraftTier", 2))
		t.eq(c.data.sugar, 0)
		h:assertClean()
	end,
	["quests count, pay once, and roll over at midnight"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local Bus = h:serverModule("Bus")
		t.eq(#c.data.quests.slots, 5)
		c.data.hourly.slots = {} -- they pay too, see amber.spec
		c.data.quests.slots = {
			{ id = "crumbs", progress = 0, claimed = false },
			{ id = "kills_s", progress = 0, claimed = false },
			{ id = "chambers", progress = 0, claimed = false },
			{ id = "earn", progress = 0, claimed = false },
			{ id = "lab", progress = 0, claimed = false },
		}
		Bus.metric:Fire(c, "collect", 400, "seeds")
		Bus.metric:Fire(c, "collect", 600, "crumbs")
		Bus.metric:Fire(c, "kill", 24, "soldier")
		t.eq(c.data.quests.slots[1].progress, 500)
		t.eq(c.data.stats.collect, 1000)
		t.ok(h:request(p, "ClaimQuest", 1))
		t.eq(h:request(p, "ClaimQuest", 1), false)
		t.eq(h:request(p, "ClaimQuest", 2), false)
		t.eq(h:request(p, "ClaimQuest", 9), false)
		t.eq(c.data.amber, 5)
		t.eq(h:request(p, "ClaimQuestTier"), false)
		Bus.metric:Fire(c, "kill", 1, "soldier")
		c.data.quests.completed = 2
		c:setSource("test", { { stat = "quest.slots", op = "add", value = 1 } })
		t.eq(#c.data.quests.slots, 6, "extra slot appears at once")
		h:advance(86400, 30)
		t.eq(c.data.quests.completed, 3, "the unclaimed one was paid")
		t.eq(c.data.amber, 10)
		t.eq(c.data.quests.slots[1].claimed, false)
		t.ok(h:request(p, "ClaimQuestTier"))
		t.eq(h:request(p, "ClaimQuestTier"), false)
		t.eq(c.data.amber, 35)
		h:assertClean()
	end,
	["codes and the welcome gift work once"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		t.ok(h:request(p, "RedeemCode", " firstdig "))
		t.eq(h:request(p, "RedeemCode", "FIRSTDIG"), false)
		t.ok(h:request(p, "ClaimWelcome"))
		h:advance(3)
		t.eq(h:request(p, "ClaimWelcome"), false)
		t.eq(h:request(p, "RedeemCode", "nope"), false)
		t.eq(c.data.amber, 75)
		h:assertClean()
	end,
	["alliances: consent, slots, gifts, cleanup"] = function(t)
		local h = boot()
		local World = h:serverModule("World")
		local a, ca = join(h, "A", 1)
		local b, cb = join(h, "B", 2)
		local c = join(h, "C", 3)
		t.eq(h:request(a, "RequestAlly", "1"), false, "not yourself")
		t.ok(h:request(a, "RequestAlly", "2"))
		t.eq(World.areAllies("1", "2"), false, "asking is not enough")
		t.ok(h:request(b, "RequestAlly", "1"))
		t.ok(World.areAllies("1", "2") and World.areAllies("2", "1"))
		t.eq(h:request(c, "RequestAlly", "1"), false, "one ally each")
		ca:set({ "materials" }, { crumbs = 100 })
		t.eq(h:request(a, "SendMaterials", "2", "crumbs", 50), false, "needs a Swap Post")
		build(h, a, ca, "swap_post", 26, 2)
		t.ok(h:request(a, "SendMaterials", "2", "crumbs", 60))
		t.eq(h:request(a, "SendMaterials", "2", "crumbs", 60), false, "only 40 left")
		t.eq(ca.data.materials.crumbs, 40)
		t.eq(cb.data.materials.crumbs, 60)
		t.eq(h:request(a, "SendMaterials", "3", "crumbs", 1), false, "not an ally")
		h:leave(b)
		h:advance(1)
		t.eq(World.areAllies("1", "2"), false)
		t.ok(h:request(a, "RequestAlly", "3"))
		t.ok(h:request(c, "BreakAlly", "1"), "decline")
		t.ok(h:request(c, "RequestAlly", "1"))
		t.eq(World.areAllies("1", "3"), false, "the declined request is gone")
		h:assertClean()
	end,
	["an alliance ends with a word to the ally, or without one"] = function(t)
		local h = boot()
		local World = h:serverModule("World")
		local a = join(h, "A", 1)
		local b, cb = join(h, "B", 2)
		local told = 0
		local toast = cb.toast
		cb.toast = function(self, kind, text)
			told += if text:find("ended the alliance") then 1 else 0
			return toast(self, kind, text)
		end
		for i, notify in { true, false } do
			t.ok(h:request(a, "RequestAlly", "2"))
			t.ok(h:request(b, "RequestAlly", "1"))
			t.ok(h:request(a, "BreakAlly", "2", notify))
			t.eq(World.areAllies("1", "2"), false)
			t.eq(told, 1, if i == 1 then "told" else "not told")
			h:advance(2)
		end
		t.eq(h:request(a, "BreakAlly", "2", "no"), false, "only yes or no")
		h:assertClean()
	end,
	["friend boost follows friends in and out"] = function(t)
		local h = boot()
		h.friends["1:2"] = true
		local _, ca = join(h, "A", 1)
		local b, cb = join(h, "B", 2)
		t.eq(ca.data.derived.friendBoost, 0.1)
		t.eq(cb.data.derived.incomeMult, 1.1)
		h:leave(b)
		h:advance(1)
		t.eq(ca.data.derived.friendBoost, 0)
		t.eq(ca.data.derived.incomeMult, 1)
		h:assertClean()
	end,
	["identity and settings are checked"] = function(t)
		local h = boot()
		local p, c = join(h, "Ünïcödé Ñamé", 1)
		join(h, "B", 2)
		local name = c.data.identity.name
		t.ok(utf8.len(name), "never cut inside a character")
		t.eq(h:request(p, "SetIdentity", "New Name", 1, "mandible"), false, "needs the pass")
		t.ok(h:request(p, "SetIdentity", name, 7, "star"))
		h:advance(3)
		t.eq(h:request(p, "SetIdentity", name, 2, "star"), false, "colour taken")
		c:set({ "passes", "custom_colony" }, true)
		h:advance(3)
		t.eq(h:request(p, "SetIdentity", "badword hill", 7, "star"), false)
		h:advance(3)
		t.ok(h:request(p, "SetIdentity", " Fern Hill ", 7, "star"))
		t.eq(h:serverModule("World").root.plots["1"].name, "Fern Hill")
		t.ok(h:request(p, "SetSetting", "music", 5))
		t.eq(c.data.settings.music, 1, "clamped")
		t.eq(h:request(p, "SetSetting", "music", "loud"), false)
		t.eq(h:request(p, "SetSetting", "autobuy:nursery", true), false)
		t.eq(h:request(p, "SetSetting", "junk", 1), false)
		h:assertClean()
	end,
	["market stays in bounds, occupiers skim, auto sell waits for its price"] = function(t)
		local h = boot()
		local World = h:serverModule("World")
		local Game = h:shared("Config/Game")
		local a, ca = join(h, "A", 1)
		local _, cb = join(h, "B", 2)
		local before = World.root.market.prices.crumbs
		for _ = 1, 40 do
			h:advance(180, 5)
			for _, price in World.root.market.prices do
				t.ok(price >= Game.MARKET_MIN and price <= Game.MARKET_MAX)
			end
		end
		t.ok(World.root.market.prices.crumbs ~= before)
		World.set({ "event", "id" }, "drought")
		h:serverModule("Bus").eventStarted:Fire("drought")
		t.ok(World.root.market.prices.crumbs >= Game.MARKET_MIN + 0.3)

		World.set({ "territories", "home_1", "owner" }, "2")
		ca:set({ "materials" }, { crumbs = 1000 })
		local sa, sb = ca.data.sugar, cb.data.sugar
		local _, sale = h:request(a, "Sell")
		t.ok(sale.tribute > 0)
		t.eq(ca.data.sugar - sa, sale.total)
		t.eq(cb.data.sugar - sb, sale.tribute)
		t.eq(sale.tribute, math.floor((sale.total + sale.tribute) * Game.HOME_TRIBUTE))

		ca:set({ "materials" }, { crumbs = 1000 })
		h:request(a, "SetSetting", "autoSellAt", 0.5)
		h:advance(11)
		t.eq(ca.data.materials.crumbs, 1000, "needs the pass")
		ca:set({ "passes", "auto_sell" }, true)
		h:request(a, "SetSetting", "autoSellAt", 3)
		h:advance(11)
		t.eq(ca.data.materials.crumbs, 1000, "price too low")
		h:request(a, "SetSetting", "autoSellAt", 0.5)
		h:advance(11)
		t.eq(ca.data.materials.crumbs, nil)
		h:assertClean()
	end,
	["every shop restocks at the same moment, and everybody hears about it"] = function(t)
		local h = boot()
		local a, ca = join(h, "A", 1)
		h:advance(47)
		local b, cb = join(h, "B", 2)
		local _, cc = join(h, "C", 3) -- still in the tutorial
		local heard = {}
		for _, p in { a, b, h:service("Players"):FindFirstChild("C") } do
			heard[p.Name] = {}
			h:settle(p)
			h:find("ReplicatedStorage/Shared/Net", h:env("client", p)).on("Toast", function(_, text)
				table.insert(heard[p.Name], text)
			end)
			h:request(p, "Ready")
		end
		for _, c in { ca, cb } do
			c:set({ "settings", "tutorial" }, 100)
			c:set({ "stats", "drop" }, 10) -- knows about amber drops, so those are not announced
		end
		cc:set({ "settings", "tutorial" }, 0)
		local at = ca.data.shop.restockAt
		t.eq(at % 300, 0)
		t.eq(cb.data.shop.restockAt, at)
		h:advance(at - (h.epoch + h.time) - 0.5, 0.25)
		t.eq(ca.data.shop.restockAt, at, "not early")
		t.eq(#heard.A, 0)
		h:advance(1, 0.25)
		for _, c in { ca, cb, cc } do
			t.eq(c.data.shop.restockAt, at + 300)
		end
		t.eq(heard.A, { "Shop has restocked!" })
		t.eq(heard.B, { "Shop has restocked!" })
		t.eq(heard.C, {})
		h:advance(2400, 5)
		t.ok(table.find(heard.A, "The night market is here!"))
		t.ok(table.find(heard.B, "The night market is here!"))
		h:assertClean()
	end,
	["night market opens on schedule and its stock is shared"] = function(t)
		local h = boot()
		local World = h:serverModule("World")
		local Game = h:shared("Config/Game")
		local a, ca = join(h, "A", 1)
		t.eq(h:request(a, "BuyNightItem", "snail_shell"), false)
		h:advance(Game.NIGHT_MARKET_CLOSED, 5)
		local market = World.root.nightMarket
		t.ok(market.open)
		t.eq(#market.items, 7)
		local best = {}
		for _, sale in market.items do
			best[h:shared("Config/Buildings").get(sale.id).rarity] = true
		end
		t.ok(best.Secret or best.Divine or best.Titan, "something for the biggest colonies every night")
		local item = market.items[1]
		item.stock = 1
		t.eq(h:request(a, "BuyNightItem", item.id), false, "no Amber")
		ca.data.amber = item.amber * 3
		t.ok(h:request(a, "BuyNightItem", item.id))
		t.eq(h:request(a, "BuyNightItem", item.id), false, "sold out")
		t.eq(ca.data.amber, item.amber * 2)
		h:advance(Game.NIGHT_MARKET_OPEN, 5)
		t.eq(World.root.nightMarket.open, false)
		h:assertClean()
	end,
	["pools mutate, seeps drip, and the player is told what happened while away"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local uid = build(h, p, c, "crumb_pile", 28, 2)
		build(h, p, c, "amber_seep", 42, 0)
		build(h, p, c, "mutation_pool", 32, 0)
		c.data.amber = 0
		h:shared("Config/Buildings").get("mutation_pool").aura.pct = 1
		h:advance(61, 1)
		local mutation = t.ok(c.data.buildings[uid].mutation, "mutated")
		local mult = h:shared("Config/Mutations").byId[mutation].mult
		t.eq(c.data.derived.output[uid].rate, 0.6 * mult)
		t.eq(h:serverModule("World").root.plots["1"].buildings[uid].mutation, mutation)
		t.eq(h:request(p, "PickUp", uid), false, "a mutation can't be lost by accident")
		h:request(p, "Collect", uid)
		c.data.hourly.slots = {} -- a finished one would pay as well
		h:settle(p)

		local h2, p2, c2 = rejoin(h, p, 3600)
		t.eq(c2.data.amber, 8)
		local summary
		h2:runScripts("client", p2)
		h2:find("ReplicatedStorage/Shared/Net", h2:env("client", p2)).on("Effect", function(name, data)
			if name == "offline" then
				summary = data
			end
		end)
		h2:advance(2)
		t.ok(summary, "offline summary sent")
		t.eq(summary.amber, 8)
		t.near(summary.goods.crumbs, 360 * mult, 3)
		t.ok(summary.full, "its basket filled up")
		t.eq(summary.limit, nil, "nothing was cut off")
		t.eq({ next(summary.built), #summary.research, summary.sugar, summary.quests }, { nil, 0, 0, 0 })
		h2:assertClean()
	end,
	["very fast digging with a long queue finishes instead of looping for ever"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c:setSource("test", { { stat = "build.speed", op = "mult", value = 5000 } })
		c:set({ "inventory", "nursery" }, 4)
		for i = 0, 3 do
			local ok, why = h:request(p, "Place", "nursery", 24 + i * 6, 4, 0)
			t.ok(ok, tostring(why))
		end
		h:advance(30, 0.5)
		t.eq(#c.data.digQueue, 0, "all dug")
		h:assertClean()
	end,
	["an unfinished building can be stashed, and its digging starts over"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		h:settle(p)
		c:set({ "inventory", "nursery" }, 3)
		local uids = {}
		for i = 1, 3 do
			local ok, uid = h:request(p, "Place", "nursery", 24 + i * 6, 0, 0)
			t.ok(ok, uid)
			uids[i] = uid
		end
		t.ok(h:request(p, "FocusDig", uids[2]))
		h:advance(2)
		local built = c.data.stats.build
		t.ok(c.data.buildings[uids[1]].queued, "everyone is on the second")
		t.ok(h:request(p, "PickUp", uids[2]))
		t.eq(h:request(p, "PickUp", uids[2]), false, "once")
		t.eq(c.data.inventory.nursery, 1)
		t.eq(c.data.buildings[uids[2]], nil)
		t.eq(h:serverModule("World").root.plots["1"].buildings[uids[2]], nil)
		t.eq(#c.data.digQueue, 2)
		t.eq(c.data.digFocus, nil)
		t.eq(c.data.derived.diggersBusy, 5, "the diggers went to the others")
		t.ok(c.data.buildings[uids[1]].doneAt)
		local ok, uid = h:request(p, "Place", "nursery", 36, 4, 0)
		t.ok(ok, uid)
		t.eq(c.data.buildings[uid].work, 15, "nothing is kept")
		t.eq(c.data.stats.build, built, "nothing counted")
		h:advance(40)
		t.eq(c.data.stats.build, built + 3)
		h:assertClean()
	end,
	["placing and stashing again and again wins nothing"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local collected = c.data.stats.collect
		local quick = h:shared("Config/Game").QUICK_DIGS
		for _ = 1, 12 do
			local ok, uid = h:request(p, "Place", "crumb_pile", 28, 2, 0)
			t.ok(ok, uid)
			t.ok(h:request(p, "PickUp", uid))
			h:advance(0.3)
		end
		t.eq(c.data.inventory.crumb_pile, 2)
		t.eq({ c.data.stats.build, c.data.stats.collect, next(c.data.materials) }, { nil, collected, nil })
		-- the quick digs of the first minutes stay as many as they were
		c:set({ "inventory", "nursery" }, 9)
		local fast = {}
		for i = 1, quick do
			local _, uid = h:request(p, "Place", "nursery", 24 + (i - 1) * 6, 0, 0)
			fast[i] = uid
			t.eq(c.data.buildings[uid].work, 1)
		end
		local _, slow = h:request(p, "Place", "nursery", 24, 6, 0)
		t.eq(c.data.buildings[slow].work, 15)
		t.ok(h:request(p, "PickUp", slow))
		_, slow = h:request(p, "Place", "nursery", 24, 6, 0)
		t.eq(c.data.buildings[slow].work, 15, "no shortcut through the Stash")
		h:advance(4)
		t.eq(c.data.stats.build, quick)
		h:assertClean()
	end,
	["stashed in the moment it is finished, a building counts as dug and gives its first haul"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local haul = h:shared("Config/Game").FIRST_HAUL
		local _, uid = h:request(p, "Place", "crumb_pile", 28, 2, 0)
		c.data.buildings[uid].work = 0
		t.ok(h:request(p, "PickUp", uid))
		t.eq(c.data.stats.build, 1)
		t.eq(c.data.materials.crumbs, haul)
		t.eq(c.data.inventory.crumb_pile, 2)
		t.eq(#c.data.digQueue, 0)
		_, uid = h:request(p, "Place", "crumb_pile", 28, 2, 0)
		h:advance(2)
		t.ok(c.data.buildings[uid].built)
		t.ok(c.data.buildings[uid].stored < haul, "only the first one is full")
		h:assertClean()
	end,
	["a stashed barracks forgets its army, and a stashed dig is not there after leaving"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		h:settle(p)
		c:set({ "inventory", "soldier_den" }, 1)
		local _, uid = h:request(p, "Place", "soldier_den", 28, 2, 0)
		h:advance(1)
		t.ok(h:request(p, "PickUp", uid))
		local h2, _, c2 = rejoin(h, p, 600)
		t.eq(c2.data.inventory.soldier_den, 1)
		t.eq(#c2.data.digQueue, 0)
		t.eq(c2.data.buildings[uid], nil)
		h:assertClean()
		h2:assertClean()
	end,
}
