-- How much the player carries and the granaries hold: nothing goes above a limit, and nothing is ever lost at one.
local Harness = require("../harness")

local WAR = {
	"UnitService",
	"TerritoryService",
	"ArmyService",
	"EventService",
	"BotService",
	"WorldService",
	"LeaderboardService",
	"DevService",
	"TrialService", -- it copies the army
}
local function boot(options)
	local h = Harness.new(options)
	local services = h:service("ServerScriptService"):FindFirstChild("Server"):FindFirstChild("Services")
	for _, name in WAR do
		services:FindFirstChild(name):Destroy()
	end
	h:runScripts("server")
	h:advance(0.1)
	return h
end
local function join(h, name, id)
	local p = h:join(name, id)
	h:advance(1)
	h:settle(p)
	return p, h:serverModule("Services/ColonyService").get(p)
end
local function rejoin(h, p, gap)
	h:leave(p)
	h:advance(1)
	h:assertClean()
	local h2 = boot({ stores = h.stores, epoch = h.epoch + h.time + gap, jobId = "job-2" })
	local p2, c2 = join(h2, p.Name, p.UserId)
	return h2, p2, c2
end
-- Stands there at once, dug and empty.
local function build(h, p, colony, id, x, z)
	colony:set({ "inventory", id }, (colony.data.inventory[id] or 0) + 1)
	local ok, uid = h:request(p, "Place", id, x, z, 0)
	assert(ok, uid)
	if not colony.data.buildings[uid].built then
		h:serverModule("Services/BuildingService").finishDigging(colony)
	end
	return uid
end
local function learn(h, colony, ...)
	local Research = h:shared("Config/Research")
	for _, id in { ... } do
		colony.data.research.done[id] = true
		colony:setSource(id, Research.byId[id].modifiers)
	end
end
local function sum(goods)
	local n = 0
	for _, amount in goods or {} do
		n += amount
	end
	return n
end
-- Everything there is: in the stores, in granaries and in foragers.
local function everything(h, colony)
	local Production = h:shared("Logic/Production")
	local n = sum(colony.data.materials)
	for uid, b in colony.data.buildings do
		n += sum(b.goods) + Production.stored(b, colony.data.derived.output[uid], h.epoch + h.time)
	end
	return n
end
local FULL = "You can't carry any more. Sell your goods at the market!"
local CRUMBS = "You can't carry more Crumbs. Sell some at the market!"
-- What the player reads about that. Quests and challenges have notices of their own.
local function listen(h, p)
	local heard = {}
	h:find("ReplicatedStorage/Shared/Net", h:env("client", p)).on("Toast", function(_, text)
		if text:find("^You can't carry") then
			table.insert(heard, text)
		end
	end)
	h:request(p, "Ready")
	return heard
end

return {
	["every forager lets the player carry a set amount of its goods"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local function limits()
			return c.data.derived.carry
		end
		t.eq(limits(), {})
		local first = build(h, p, c, "crumb_pile", 28, 2)
		t.eq(limits(), { crumbs = 360 }, "ten minutes of work")
		build(h, p, c, "crumb_pile", 34, 2)
		build(h, p, c, "leaf_station", 40, 2)
		t.eq(limits(), { crumbs = 720, leaves = 360 }, "two carry twice as much")
		-- however long it goes on, and however often one collects
		for _ = 1, 60 do
			h:advance(60, 5)
			h:request(p, "CollectAll")
			t.ok((c.data.materials.crumbs or 0) <= 720 and (c.data.materials.leaves or 0) <= 360)
		end
		t.eq(c.data.materials, { crumbs = 720, leaves = 360 })
		-- the client agrees
		c.data.passes.auto_collect = true
		h:advance(600, 10)
		t.eq(c.data.materials, { crumbs = 720, leaves = 360 }, "nor with the pass")
		c.data.passes.auto_collect = nil
		t.ok(h:request(p, "Sell", "crumbs"))
		t.ok(h:request(p, "Collect", first))
		t.eq(c.data.materials.crumbs, 360, "room again after selling")
		t.ok(h:request(p, "Sell"))
		t.ok(h:request(p, "SellBuilding", first))
		t.eq(limits(), { crumbs = 360, leaves = 360 }, "and less with one pile less")
		h:assertClean()
	end,
	["collecting takes what fits, says so once, and leaves the rest where it is"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local heard = listen(h, p)
		build(h, p, c, "crumb_pile", 28, 2)
		build(h, p, c, "leaf_station", 34, 2)
		local granary = build(h, p, c, "granary", 56, 26) -- out of reach, so that only this test fills it
		local function goods(value)
			c:set({ "buildings", granary, "goods" }, value)
		end
		c:set({ "materials" }, {})
		local before = c.data.stats.collect or 0
		goods({ crumbs = 1000, leaves = 100, honey = 50 })
		local ok, got = h:request(p, "Collect", granary)
		t.ok(ok)
		t.eq(got, { crumbs = 360, leaves = 100, honey = 50 })
		t.eq(c.data.buildings[granary].goods, { crumbs = 640 })
		t.eq(c.data.stats.collect - before, 510, "only what came counts for quests")
		h:advance(0.5)
		t.eq(heard, { CRUMBS })
		local refused, why = h:request(p, "Collect", granary)
		t.eq(refused, false)
		t.eq(why, CRUMBS)
		goods({ leaves = 500, honey = 500 })
		t.ok(h:request(p, "Collect", granary))
		h:advance(0.5)
		t.eq(heard, { CRUMBS, FULL }, "once more when nothing has room")
		h:advance(20, 1)
		t.eq(#heard, 2, "not all the time")
		t.ok(h:request(p, "Sell"))
		goods({ crumbs = 400 })
		t.ok(h:request(p, "Collect", granary))
		h:advance(0.5)
		t.eq(#heard, 3, "again once some were sold")
		h:assertClean()
	end,
	["a save with more than the limit keeps it and gets nothing on top"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c:set({ "materials" }, { crumbs = 90000, honey = 5 })
		local h2, p2, c2 = rejoin(h, p, 60)
		t.eq(c2.data.materials, { crumbs = 90000, honey = 5 })
		build(h2, p2, c2, "crumb_pile", 28, 2)
		c2.data.passes.auto_collect = true
		h2:advance(100, 1)
		t.eq(sum(c2.data.materials), 90005)
		t.near(everything(h2, c2), 90005 + 60, 2, "the rest waits in the pile")
		t.ok(h2:request(p2, "Sell", "crumbs"))
		h2:advance(11, 1)
		t.ok(c2.data.materials.crumbs > 60, "and comes when there is room")
		h2:assertClean()
	end,
	["research and the Auto Collect pass make room for more, and the client is told"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		build(h, p, c, "crumb_pile", 28, 2)
		local function told()
			return { c.data.derived.carry.crumbs, c.data.derived.storageCap }
		end
		t.eq(told(), { 360, 8000 })
		learn(h, c, "pantry_1", "granary_2")
		t.eq(told(), { 540, 30000 })
		learn(h, c, "pantry_2", "pantry_3", "granary_3")
		t.eq(told(), { 1440, 200000 })
		for _, pass in h:shared("Config/Shop").passes do
			if pass.key == "auto_collect" then
				c:setSource("passes", pass.modifiers)
			end
		end
		t.eq(told(), { 2160, 200000 }, "half as much again")
		-- every description says the right number
		local Research, Format = h:shared("Config/Research"), h:shared("Util/Format")
		local cap = h:shared("Config/Game").BASE["storage.cap"]
		for _, id in { "granary_2", "granary_3" } do
			cap += Research.byId[id].modifiers[1].value
			t.ok(Research.byId[id].desc:find(Format.commas(cap), 1, true), id)
		end
		for _, id in { "pantry_1", "pantry_2", "pantry_3" } do
			local def = Research.byId[id]
			t.ok(def.desc:find(`{def.modifiers[1].value * 100}%`, 1, true), id)
		end
		h:assertClean()
	end,
	["granaries fill up together, then the foragers do, and not a crumb is lost"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c:setSource("test", { { stat = "workers.bonus", op = "add", value = 100 } })
		local granaries = { build(h, p, c, "granary", 24, 0), build(h, p, c, "granary", 40, 0) }
		local foragers = {}
		for i, id in { "crumb_pile", "clay_pit", "leaf_station", "seed_mill", "crumb_pile", "clay_pit" } do
			foragers[i] = build(h, p, c, id, 22 + i * 6 - (if i > 5 then 30 else 0), if i > 5 then 14 else 9)
		end
		h:advance(10, 1)
		for _, g in granaries do
			c:set({ "buildings", g, "goods" }, { berry = 7900 })
		end
		local rate = 0
		for _, o in c.data.derived.output do
			rate += o.rate
		end
		local start = everything(h, c)
		h:advance(100, 1)
		t.near(everything(h, c), start + rate * 100, 2, "while they fill")
		for _, g in granaries do
			t.eq(sum(c.data.buildings[g].goods), 8000, "to the brim, all goods together")
		end
		local shares = {}
		for _, g in granaries do
			for id, n in c.data.buildings[g].goods do
				shares[id] = (shares[id] or 0) + n
			end
		end
		for _, id in { "crumbs", "clay", "leaves", "antbread" } do
			t.ok((shares[id] or 0) > 10, `{id} got its share: {shares[id]}`)
		end
		h:advance(900, 5)
		for _, uid in foragers do
			local stored = h:shared("Logic/Production")
				.stored(c.data.buildings[uid], c.data.derived.output[uid], h.epoch + h.time)
			t.near(stored, c.data.derived.output[uid].cap, 0.01, "then its own basket")
		end
		-- emptied by hand, round after round
		local all, brought = math.floor(everything(h, c)), 0
		for _ = 1, 60 do
			local ok, got = h:request(p, "CollectAll")
			brought += if ok then sum(got) else 0
			for id, n in c.data.materials do
				t.ok(n <= h:shared("Logic/Economy").limit(c.data.derived.carry, id), `{n} {id}`)
			end
			c:set({ "materials" }, {})
			h:advance(0.5)
		end
		t.ok(brought >= all - #foragers, `{brought} of {all}`)
		h:assertClean()
	end,
	["a building with goods in it goes only if there is room for them"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local granary = build(h, p, c, "granary", 28, 2)
		build(h, p, c, "crumb_pile", 56, 26) -- out of reach
		c:set({ "buildings", granary, "goods" }, { crumbs = 600 })
		for _, name in { "PickUp", "SellBuilding" } do
			local ok, why = h:request(p, name, granary)
			t.eq(ok, false, name)
			t.ok(why:find("no room"), why)
		end
		t.eq(sum(c.data.buildings[granary].goods), 600, "untouched")
		t.ok(h:request(p, "Move", granary, 30, 2, 0), "moving takes them along")
		t.ok(h:request(p, "Collect", granary))
		t.ok(h:request(p, "Sell"))
		t.ok(h:request(p, "PickUp", granary))
		t.eq(c.data.materials.crumbs, 240)
		h:assertClean()
	end,
	["an ally gets what fits and the sender keeps the rest"] = function(t)
		local h = boot()
		local a, ca = join(h, "A", 1)
		local b, cb = join(h, "B", 2)
		h:request(a, "RequestAlly", "2")
		h:request(b, "RequestAlly", "1")
		build(h, a, ca, "swap_post", 26, 2)
		ca:set({ "materials" }, { crumbs = 3000 })
		build(h, b, cb, "crumb_pile", 28, 2)
		cb:set({ "materials" }, { crumbs = 100 })
		local ok, sent = h:request(a, "SendMaterials", "2", "crumbs", 2000)
		t.ok(ok)
		t.eq(sent, 260)
		t.eq(ca.data.materials.crumbs, 2740)
		t.eq(cb.data.materials, { crumbs = 360 })
		h:advance(5)
		local again, why = h:request(a, "SendMaterials", "2", "crumbs", 1)
		t.eq(again, false)
		t.eq(why, "They can't carry more Crumbs")
		t.eq(ca.data.materials.crumbs, 2740)
		h:assertClean()
	end,
	["time away: stores, then granaries, then baskets, and what Auto Sell takes needs no room"] = function(t)
		-- 8 hours away, 2 of them worked
		local function away(passes, research)
			local h = boot()
			local p, c = join(h, "A", 1)
			c:setSource("test", { { stat = "workers.bonus", op = "add", value = 100 } })
			build(h, p, c, "granary", 36, 0)
			for i = 1, 5 do
				build(h, p, c, if i % 2 == 0 then "crumb_pile" else "leaf_station", 18 + i * 6, 9)
			end
			for _, id in passes do
				c.data.passes[id] = true
			end
			for _, id in research do
				c.data.research.done[id] = true
			end
			c.data.settings.autoSellAt = if table.find(passes, "auto_sell") then 0.7 else 0
			h:advance(11, 1)
			c:set({ "materials" }, {})
			local sugar = c.data.sugar
			h:leave(p)
			h:advance(1)
			local h2 = boot({ stores = h.stores, epoch = h.epoch + h.time + 8 * 3600, jobId = "job-2" })
			h2:serverModule("Bus").joined:Connect(function(colony)
				colony:setSource("test", { { stat = "workers.bonus", op = "add", value = 100 } })
			end)
			local _, c2 = join(h2, "A", 1)
			h2:assertClean()
			local made, baskets = 0, 0
			for _, o in c2.data.derived.output do
				made += o.rate * 7200
				baskets += o.cap
			end
			local carried, room = sum(c2.data.materials), sum(c2.data.derived.carry)
			return everything(h2, c2), made, baskets, carried, c2.data.sugar - sugar, room
		end
		local got, made, baskets = away({}, {})
		t.near(got, 8000 + baskets, 60, "a granary and the baskets")
		local bigger = away({}, { "crates_1", "granary_2" })
		t.ok(bigger > got * 1.5, `research shows: {bigger} after {got}`)
		t.near(bigger, made, 90, "everything that was made")
		local held, earned, room
		got, made, baskets, held, earned, room = away({ "auto_collect" }, {})
		-- (one basket stays partly empty: most of what its forager made was brought)
		t.ok(
			got > room + 8000 + baskets * 0.8 and got <= room + 8000 + baskets + 60,
			"what the player carries comes on top"
		)
		t.eq(held, room)
		got, made, baskets, held, earned = away({ "auto_collect", "auto_sell" }, {})
		t.ok(got < 60, "nothing waits")
		t.ok(earned > made * 3 * 0.99, `{made} goods sold for {earned}`)
	end,
	["both passes together keep the stores empty, also when something else fills them"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local pile = build(h, p, c, "crumb_pile", 28, 2)
		c.data.passes.auto_collect, c.data.passes.auto_sell = true, true
		c.data.settings.autoSellAt = 0.7
		c:set({ "materials" }, { crumbs = 360 })
		local sugar = c.data.sugar
		h:advance(11, 1)
		t.eq(c.data.materials, {})
		t.ok(c.data.sugar > sugar)
		t.ok(c.data.buildings[pile].stored < 7)
		-- goods whose price is too low stay and take up room; the others still go
		local prices = h:serverModule("World").root.market.prices
		prices.crumbs, prices.honey = 1.2, 0.8
		c.data.settings.autoSellAt = 1
		c:set({ "materials" }, { honey = 360 })
		sugar = c.data.sugar
		h:advance(10, 1)
		t.eq(c.data.materials, { honey = 360 })
		t.ok(c.data.sugar > sugar, "crumbs went straight to the market")
		h:assertClean()
	end,
	["crafting uses goods from granaries too, those carried first"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c.data.research.done.tinkering = true
		build(h, p, c, "tinker_burrow", 26, 2)
		local granaries = { build(h, p, c, "granary", 36, 2), build(h, p, c, "granary", 26, 14) }
		c:set({ "inventory", "scent_marker_work" }, 1)
		c:set({ "materials" }, { pollen = 300, honeydew = 100 })
		c:set({ "buildings", granaries[1], "goods" }, { pollen = 400, honeydew = 1900, crumbs = 5 })
		c:set({ "buildings", granaries[2], "goods" }, { pollen = 299 })
		local ok, why = h:request(p, "Craft", "elder_marker")
		t.eq(ok, false, "one short")
		t.ok(why:find("Gold Pollen"), why)
		t.eq(everything(h, c), 3004, "nothing taken")
		c:set({ "buildings", granaries[2], "goods" }, { pollen = 310 })
		h:advance(1)
		t.ok(h:request(p, "Craft", "elder_marker"))
		t.eq(c.data.materials, {})
		t.eq(c.data.buildings[granaries[1]].goods.crumbs, 5)
		t.eq(everything(h, c), 5 + 10)
		-- no recipe asks for more than granaries can hold
		for _, recipe in h:shared("Config/Recipes").list do
			for id, n in recipe.materials do
				t.ok(n <= 200000, `{recipe.id}: {id}`)
			end
		end
		h:assertClean()
	end,
}
