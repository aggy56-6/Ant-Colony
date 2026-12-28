-- What Robux buys: boosts, packs, skips, and any building in the shop.
local Harness = require("../harness")

local function boot(options)
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	local Shop = h:shared("Config/Shop")
	for i, p in Shop.products do
		p.id = 1000 + i
	end
	return h, h:serverModule("Services/ColonyService"), Shop
end
local function join(h, name, id)
	local p = h:join(name, id)
	h:advance(1.5)
	h:request(p, "Ready")
	return p, h:serverModule("Services/ColonyService").get(p)
end
local bought = 0
local function buy(h, Shop, key, wait)
	local id
	for _, p in Shop.products do
		if p.key == key then
			id = p.id
		end
	end
	bought += 1
	local result
	h:env("server").spawn(function()
		result = h:service("MarketplaceService")
			.ProcessReceipt({ PurchaseId = "p" .. bought, ProductId = id, PlayerId = 1 }).Name
	end)
	h:advance(wait or 1)
	return result
end
local function now(h)
	return h.epoch + h.time
end

return {
	["Sugar packs: hours of income without boosts, more for each Robux in a bigger pack"] = function(t)
		local h = Harness.new({ bots = false })
		local Shop, Economy = h:shared("Config/Shop"), h:shared("Logic/Economy")
		local real, last = Economy.hourly, 0
		Economy.hourly = function()
			return 1e9
		end
		for _, product in Shop.products do
			if product.group == "sugar" then
				local me = { boosts = {} }
				local plain = Economy.paidSugar(me, product.grant, 100)
				t.near(plain, product.grant.hours * 1e9, 1)
				t.ok(product.grant.hours <= 12, "never days of play")
				t.ok(plain / product.robux > last, product.key)
				last = plain / product.robux
				me.boosts = { sugar = 200, speed = 50 }
				t.near(Economy.paidSugar(me, product.grant, 100), plain / 2, 1, "a boost still running")
			end
		end
		Economy.hourly = real
		local broke = { boosts = {}, buildings = {}, derived = { output = {}, incomeMult = 1 } }
		t.eq(Economy.paidSugar(broke, Shop.products[1].grant, 0), Shop.products[1].grant.sugar, "the floor")
	end,
	["boosts double, stack in time, run out, and wait for the player"] = function(t)
		local h, _, Shop = boot()
		local p, c = join(h, "A", 1)
		t.eq(buy(h, Shop, "boost_sugar_15"), "PurchaseGranted")
		t.eq(c.data.derived.incomeMult, 2)
		t.near(c.data.boosts.sugar - now(h), 900, 3)
		buy(h, Shop, "boost_sugar_15")
		t.eq(c.data.derived.incomeMult, 2, "more time, not more doubling")
		t.near(c.data.boosts.sugar - now(h), 1800, 4)

		h:leave(p)
		h:advance(5)
		local h2 = Harness.new({ stores = h.stores, epoch = now(h) + 7200 })
		h2:runScripts("server")
		h2:advance(0.1)
		local _, c2 = join(h2, "A", 1)
		t.near(c2.data.boosts.sugar - now(h2), 1795, 8, "time away is not used up")
		t.eq(c2.data.derived.incomeMult, 2)
		c2.data.boosts.sugar = now(h2) + 2
		h2:advance(4)
		t.eq(c2.data.boosts.sugar, nil)
		t.eq(c2.data.derived.incomeMult, 1)
		h:assertClean()
		h2:assertClean()
	end,
	["a boost does not raise what was earned while away"] = function(t)
		local function earned(boosted)
			local h, _, Shop = boot()
			local p, c = join(h, "A", 1)
			h:request(p, "Place", "crumb_pile", 28, 2, 0)
			h:advance(20)
			if boosted then
				buy(h, Shop, "boost_speed_60")
			end
			h:leave(p)
			h:advance(5)
			local h2 = Harness.new({ stores = h.stores, epoch = now(h) + 120 })
			h2:runScripts("server")
			h2:advance(0.1)
			h2:join("A", 1)
			h2:advance(0.2)
			local _, c2 = next(h2:serverModule("Services/ColonyService").all())
			local uid = next(c2.data.derived.output)
			return c2.data.derived.output[uid].rate, c.data.derived.output[uid]
		end
		t.eq(earned(true), earned(false))
	end,
	["packs grow with the colony, never below their floor"] = function(t)
		local h, _, Shop = boot()
		local p, c = join(h, "A", 1)
		local before = c.data.sugar
		buy(h, Shop, "sugar_1")
		t.eq(c.data.sugar - before, 2500)
		h:request(p, "Place", "crumb_pile", 28, 2, 0)
		h:advance(20)
		local uid = next(c.data.derived.output)
		c.data.derived.output[uid].rate = 1000
		c.data.stats.play = 0
		local Economy = h:shared("Logic/Economy")
		local worth = math.floor(Economy.hourly(c.data, {}) * 0.3)
		t.ok(
			Economy.packSugar(c.data, 2500, 0.3) < worth / 2,
			"what is paid for is never cut, prizes of a beginner are"
		)
		t.ok(worth > 100000)
		before = c.data.sugar
		buy(h, Shop, "sugar_1")
		t.eq(c.data.sugar - before, worth)
		h:assertClean()
	end,
	["a building of your choice, even when it is not in stock"] = function(t)
		local h, _, Shop = boot()
		local p, c = join(h, "A", 1)
		c:set({ "shop", "items" }, {})
		local ok, id = h:request(p, "WishBuilding", "soldier_den")
		t.ok(ok, id)
		t.eq(buy(h, Shop, "building_common"), "PurchaseGranted")
		t.eq(c.data.inventory.soldier_den, 1)
		local locked
		for _, def in h:shared("Config/Buildings").list do
			locked = locked or (def.shop and def.requires and def.id)
		end
		t.eq(h:request(p, "WishBuilding", locked), false, "still behind research")
		t.eq(h:request(p, "WishBuilding", "nonsense"), false)
		t.eq(h:request(p, "WishBuilding", "egg_chamber"), true)
		-- nobody picked one: paid for all the same
		local amber, items = c.data.amber, 0
		c.data.wishes = {}
		buy(h, Shop, "building_titan")
		for _, n in c.data.inventory do
			items += n
		end
		t.ok(c.data.amber > amber or items > 4, "something is given")
		h:assertClean()
	end,
	["finish digging and research now, or Amber when there is nothing to finish"] = function(t)
		local h, _, Shop = boot()
		local p, c = join(h, "A", 1)
		c:set({ "inventory", "soldier_den" }, 2)
		c:set({ "sugar" }, 1e9)
		h:request(p, "Place", "soldier_den", 26, 2, 0)
		t.eq(#c.data.digQueue, 1)
		buy(h, Shop, "finish_dig")
		t.eq(#c.data.digQueue, 0)
		t.eq(c.data.amber, 0)
		buy(h, Shop, "finish_dig")
		t.eq(c.data.amber, 45, "15 Robux made good")
		for _, def in h:shared("Config/Research").list do
			if #def.requires == 0 then
				t.ok(h:request(p, "StartResearch", def.id))
				buy(h, Shop, "finish_research", 1.5)
				t.ok(c.data.research.done[def.id])
				break
			end
		end
		h:assertClean()
	end,
	["a purchase left from the last visit waits for the colony to be ready"] = function(t)
		local h, Colonies, Shop = boot()
		h:join("A", 1)
		local tries = 0
		while not next(Colonies.all()) and tries < 100 do
			h:advance(0.02)
			tries += 1
		end
		t.eq(buy(h, Shop, "mega_pack", 3), "PurchaseGranted")
		local _, c = next(Colonies.all())
		t.eq(c.data.derived.incomeMult, 2)
		t.ok(c.data.boosts.dig and c.data.boosts.speed)
		h:assertClean()
	end,
	["stashing the only dig while its purchase is under way gives Amber instead"] = function(t)
		local h, _, Shop = boot()
		local p, c = join(h, "A", 1)
		h:settle(p)
		c:set({ "inventory", "soldier_den" }, 1)
		local _, uid = h:request(p, "Place", "soldier_den", 26, 2, 0)
		t.eq(#c.data.digQueue, 1)
		t.ok(h:request(p, "PickUp", uid))
		t.eq(buy(h, Shop, "finish_dig"), "PurchaseGranted")
		t.eq(c.data.inventory.soldier_den, 1)
		t.eq(c.data.amber, 45)
		h:assertClean()
	end,
}
