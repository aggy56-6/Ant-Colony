-- One limit for each kind of goods, for all a colony has of it: nothing is made above it, everything fits into the
-- player's hands in one round, and nothing is ever lost.
local Harness = require("../harness")

local WAR = {
	"UnitService",
	"ProtectionService", -- it needs the units
	"RaidService",
	"SpoilsService",
	"TerritoryService",
	"LandService",
	"ArmyService",
	"EventService",
	"BotService",
	"RivalService",
	"WorldService",
	"LeaderboardService",
	"DevService",
	"AdminService",
	"TrialService", -- it copies the army
	"SpellService", -- it strikes soldiers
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
-- Whole units of one kind, wherever they lie.
local function all(h, colony, id)
	local data = colony.data
	local waiting = h:shared("Logic/Production")
		.waiting(data.buildings, data.derived.output, h.epoch + h.time)
	return (data.materials[id] or 0) + (waiting[id] or 0)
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
local FULL = "No room for any more goods. Sell them at the market!"
local CRUMBS = "No room for more Crumbs. Sell them at the market!"
-- What the player reads about that. Quests and challenges have notices of their own.
local function listen(h, p)
	local heard = {}
	h:find("ReplicatedStorage/Shared/Net", h:env("client", p)).on("Toast", function(_, text)
		if text:find("^No room for") then
			table.insert(heard, text)
		end
	end)
	h:request(p, "Ready")
	return heard
end

return {
	["every forager makes room for a set amount of its goods, wherever they lie"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local function limits()
			return c.data.derived.carry
		end
		t.eq(limits(), {})
		local first = build(h, p, c, "crumb_pile", 28, 2)
		t.eq(limits(), { crumbs = 720 }, "twenty minutes of work")
		build(h, p, c, "crumb_pile", 34, 2)
		build(h, p, c, "leaf_station", 40, 2)
		t.eq(limits(), { crumbs = 1440, leaves = 720 }, "two make room for twice as many")
		-- however long it goes on, and however often one collects
		for i = 1, 60 do
			h:advance(60, 5)
			if i % 7 == 0 then
				h:request(p, if i % 2 == 0 then "CollectAll" else "Collect", first)
			end
			t.ok(all(h, c, "crumbs") <= 1440 and all(h, c, "leaves") <= 720)
		end
		h:advance(1)
		h:request(p, "CollectAll")
		t.eq(c.data.materials, { crumbs = 1440, leaves = 720 }, "to the last one")
		for uid, o in c.data.derived.output do
			t.eq(o.cap, 0, "nobody makes any more")
			t.ok(c.data.buildings[uid].stored < 1)
		end
		local refused, why = h:request(p, "Collect", first)
		t.eq({ refused, why }, { false, CRUMBS })
		-- the pass changes nothing about that
		c.data.passes.auto_collect = true
		h:advance(600, 10)
		t.eq(c.data.materials, { crumbs = 1440, leaves = 720 })
		c.data.passes.auto_collect = nil
		t.ok(h:request(p, "Sell", "crumbs"))
		h:advance(100, 1)
		local ok, got = h:request(p, "Collect", first)
		t.ok(ok)
		t.near(got.crumbs, 60, 1, "work goes on the moment they are sold")
		t.ok(h:request(p, "Sell"))
		t.ok(h:request(p, "SellBuilding", first))
		t.eq(limits(), { crumbs = 720, leaves = 720 }, "and less room with one pile less")
		h:assertClean()
	end,
	["foragers of one kind stop together, whatever their speed"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c:setSource("test", { { stat = "workers.bonus", op = "add", value = 100 } })
		local uids = {}
		for i = 1, 5 do
			uids[i] = build(h, p, c, "crumb_pile", 18 + i * 6, 2)
			h:advance(7)
		end
		c:set({ "buildings", uids[2], "mutation" }, "gilded")
		h:serverModule("Bus").buildingsChanged:Fire(c)
		h:advance(100, 1)
		h:request(p, "Collect", uids[3])
		h:advance(50, 1)
		local Production = h:shared("Logic/Production")
		local function left(uid)
			local o = c.data.derived.output[uid]
			return (o.cap - Production.stored(c.data.buildings[uid], o, h.epoch + h.time)) / o.rate
		end
		for i = 2, 5 do
			t.near(left(uids[i]), left(uids[1]), 2.5, "seconds to go")
		end
		-- and nothing is written while nothing changes
		local writes = 0
		local touch = c.touch
		c.touch = function(...)
			writes += 1
			return touch(...)
		end
		h:advance(60, 1)
		t.eq(writes, 0)
		h:advance(3600, 10)
		t.eq(all(h, c, "crumbs"), 3600)
		h:assertClean()
	end,
	["collecting takes everything, and says once when no more will be made"] = function(t)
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
		goods({ crumbs = 1000, leaves = 100, honey = 50 }) -- more than there is room for, as in an older save
		local ok, got = h:request(p, "Collect", granary)
		t.ok(ok)
		t.eq(got, { crumbs = 1000, leaves = 100, honey = 50 })
		t.eq(c.data.buildings[granary].goods, nil)
		t.eq(c.data.stats.collect - before, 1150)
		h:advance(0.5)
		t.eq(heard, { CRUMBS })
		goods({ leaves = 700, honey = 700 })
		t.ok(h:request(p, "Collect", granary))
		h:advance(0.5)
		t.eq(heard, { CRUMBS, FULL }, "once more when nothing has room")
		h:advance(20, 1)
		t.eq(#heard, 2, "not all the time")
		t.ok(h:request(p, "Sell"))
		goods({ crumbs = 800 })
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
		t.eq(all(h2, c2, "crumbs"), 90000, "the pile stands still")
		t.ok(h2:request(p2, "Sell", "crumbs"))
		h2:advance(110, 1)
		t.ok(c2.data.materials.crumbs > 55, "and works when there is room")
		h2:assertClean()
	end,
	["research and the Auto Collect pass make room for more, and the client is told"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		build(h, p, c, "crumb_pile", 28, 2)
		local function told()
			return { c.data.derived.carry.crumbs, c.data.derived.storageCap }
		end
		t.eq(told(), { 720, 8000 })
		learn(h, c, "pantry_1", "granary_2")
		t.eq(told(), { 900, 37500 })
		learn(h, c, "pantry_2", "pantry_3", "crates_1", "crates_2", "granary_3")
		t.eq(told(), { 720 * 3.25, 200000 * 3.25 })
		for _, pass in h:shared("Config/Shop").passes do
			if pass.key == "auto_collect" then
				c:setSource("passes", pass.modifiers)
			end
		end
		t.eq(told(), { 720 * 3.25 * 1.5, 200000 * 3.25 * 1.5 }, "half as much again")
		-- every description says the right number
		local Research, Format = h:shared("Config/Research"), h:shared("Util/Format")
		local cap = h:shared("Config/Game").BASE["storage.cap"]
		for _, id in { "granary_2", "granary_3" } do
			cap += Research.byId[id].modifiers[1].value
			t.ok(Research.byId[id].desc:find(Format.commas(cap), 1, true), id)
		end
		for _, id in { "pantry_1", "pantry_2", "pantry_3", "crates_1", "crates_2", "offline_1", "offline_2" } do
			local def = Research.byId[id]
			t.ok(def.desc:find(`{def.modifiers[1].value * 100}%`, 1, true), id)
		end
		h:assertClean()
	end,
	["a granary makes room for what is made in its reach, and one tap empties it all"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c:setSource("test", { { stat = "workers.bonus", op = "add", value = 100 } })
		local foragers = {}
		for i, id in { "crumb_pile", "clay_pit", "leaf_station", "seed_mill" } do
			foragers[i] = build(h, p, c, id, 22 + i * 6, 9)
		end
		local far = build(h, p, c, "crumb_pile", 60, 28)
		local limits = c.data.derived.carry
		t.eq(limits, { crumbs = 1440, clay = 720, leaves = 720, antbread = 720 })
		local granary = build(h, p, c, "granary", 36, 0)
		t.eq(limits, { crumbs = 3440, clay = 2720, leaves = 2720, antbread = 2720 }, "8,000 more in all")
		h:advance(100, 1)
		local made = c.data.buildings[granary].goods
		t.near(made.clay, 60, 7)
		t.eq(c.data.buildings[granary].goods.crumbs, made.crumbs)
		h:advance(9000, 10)
		for id, most in limits do
			t.eq(all(h, c, id), most, id)
		end
		h:request(p, "Collect", far)
		local ok, got = h:request(p, "Collect", granary)
		t.ok(ok)
		t.eq(sum(c.data.materials), 3440 + 2720 * 3, "two taps, and it is all there")
		t.eq(got.clay, 2720)
		-- gone, it leaves everything it held and less room
		t.ok(h:request(p, "Sell"))
		h:advance(60, 5)
		t.ok(h:request(p, "PickUp", granary))
		t.ok(c.data.materials.clay > 20, "nothing is lost with it")
		t.eq(limits.clay, 720)
		-- two share the load
		local two = { build(h, p, c, "granary", 24, 0), build(h, p, c, "granary", 40, 0) }
		t.eq(sum(limits), 1440 + 720 * 3 + 16000)
		h:advance(300, 5)
		local a, b = sum(c.data.buildings[two[1]].goods), sum(c.data.buildings[two[2]].goods)
		t.ok(a > 100 and b > 100, `{a} and {b}`)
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
		t.eq(sent, 620)
		t.eq(ca.data.materials.crumbs, 2380)
		t.eq(cb.data.materials, { crumbs = 720 })
		h:advance(5)
		local again, why = h:request(a, "SendMaterials", "2", "crumbs", 1)
		t.eq(again, false)
		t.eq(why, "They have no room for more Crumbs")
		t.eq(ca.data.materials.crumbs, 2380)
		h:assertClean()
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
		h:assertClean()
	end,
	["every recipe fits into a colony of its time"] = function(t)
		local h = boot()
		local Production = h:shared("Logic/Production")
		local Research, Buildings = h:shared("Config/Research"), h:shared("Config/Buildings")
		-- learned by then, and foragers of each material it wants, beside eight others, with two granaries in the middle
		local learned = {
			{ "crates_1", "pantry_1" },
			{ "crates_1", "pantry_1", "crates_2", "pantry_2", "granary_2" },
			{ "crates_1", "pantry_1", "crates_2", "pantry_2", "granary_2", "pantry_3", "granary_3" },
		}
		for _, recipe in h:shared("Config/Recipes").list do
			local mult, storage = 1, 8000
			for _, id in learned[recipe.tier] do
				local m = Research.byId[id].modifiers[1]
				if m.stat == "storage.cap" then
					storage += m.value
				else
					mult += m.value
				end
			end
			local buildings, n = {}, 0
			local function add(id)
				n += 1
				buildings[tostring(n)] = { id = id, x = 30, z = 30, rot = 0, built = true }
			end
			add("granary")
			add("granary")
			for _, id in { "honeypot_vault", "scent_lab", "crystal_grotto", "mud_kiln" } do
				add(id)
				add(id)
			end
			for _, def in Buildings.list do
				if def.material and recipe.materials[def.material] then
					add(def.id)
					add(def.id)
				end
			end
			local limits = Production.carry(buildings, mult, storage)
			for id, need in recipe.materials do
				t.ok(limits[id] >= need, `{recipe.id}: {need} {id}, room for {limits[id]}`)
			end
		end
	end,
}
