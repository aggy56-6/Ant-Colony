-- The shop's promises over a session, and the events that change digging, the shop, workers, prices and Amber.
local Harness = require("../harness")

local function boot(options)
	options = options or {}
	options.bots = false
	local h = Harness.new(options)
	h:shared("Config/Game").EVENT_CHANCE = 0
	h:runScripts("server")
	h:advance(0.1)
	return h
end
local function join(h, name, id)
	local p = h:join(name, id)
	h:advance(1)
	h:settle(p)
	local c = h:serverModule("Services/ColonyService").get(p)
	c:set({ "settings", "tutorial" }, 100)
	return p, c
end
local function now(h)
	return h.epoch + h.time
end
local function site(h, p, c, id)
	c:set({ "inventory", id }, 1)
	c:set({ "stats", "built" }, 100) -- past the quick first digs
	local ok, uid = h:request(p, "Place", id, 26, 2, 0)
	assert(ok, uid)
	return uid
end

return {
	["promises move once per restock, survive a rejoin and can't be hurried by one"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c.data.shop.tier = 6
		t.ok(h:request(p, "WishItem", "twin_termitary"))
		t.eq(h:request(p, "WishItem", "moonwell"), false, "not learned")
		t.eq(h:request(p, "WishItem", "egg_chamber"), false)
		t.eq(h:request(p, "WishItem", "nonsense"), false)
		c.data.shop.wishSince = 5
		h:request(p, "WishItem", "twin_termitary")
		t.eq(c.data.shop.wishSince, 5, "the same wish again changes nothing")
		c.data.shop.since = { Secret = 7 }
		local at = c.data.shop.restockAt
		for i = 1, 3 do -- in and out before the next restock
			h:leave(p)
			h:advance(2)
			h = boot({ stores = h.stores, epoch = now(h), jobId = "job-" .. i })
			p, c = join(h, "A", 1)
			t.eq(c.data.shop.restockAt, at)
			t.eq(c.data.shop.since.Secret, 7)
			t.eq(c.data.shop.wish, "twin_termitary")
			t.eq(c.data.shop.wishSince, 5)
		end
		h:advance(at - now(h) + 1, 0.5)
		local since = c.data.shop.since.Secret or 0
		t.ok(since == 8 or since == 0, "one step, or one came")
		c.data.shop.wishSince = h:shared("Config/Rarity").sure.Secret[1] - 1
		h:advance(300, 1)
		local found
		for _, item in c.data.shop.items do
			found = found or item.id == "twin_termitary"
		end
		t.ok(found, "the wish")
		t.eq(c.data.shop.wishSince, 0)
		c.data.shop.wishSince = 4
		t.ok(h:request(p, "WishItem", "stag_arena"))
		t.eq(c.data.shop.wishSince, 0, "another wish starts anew")
		t.ok(h:request(p, "WishItem", nil))
		t.eq(c.data.shop.wish, nil)
		h:assertClean()
	end,
	["Digging Day speeds up a dig under way, and its end slows it down again"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local Events = h:serverModule("Services/EventService")
		local uid = site(h, p, c, "spiral_mound")
		h:advance(2)
		local b = c.data.buildings[uid]
		local left = b.doneAt - now(h)
		t.ok(left > 100, "long enough to tell")
		Events.begin("digging")
		h:advance(0.2)
		t.near(b.doneAt - now(h), left / 2, 1)
		h:advance(20, 0.5)
		Events.finish()
		h:advance(0.2)
		t.near(b.doneAt - now(h), left - 40, 1.5)
		t.eq(c:stat("build.speed"), 1)
		-- leaving during it: what the countdown said is what happens
		Events.begin("digging")
		h:advance(0.5)
		local doneAt = b.doneAt
		h:leave(p)
		h:advance(2)
		local h2 = boot({ stores = h.stores, epoch = doneAt + 5, jobId = "job-2" })
		local _, c2 = join(h2, "A", 1)
		t.ok(c2.data.buildings[uid].built)
		h:assertClean()
		h2:assertClean()
	end,
	["the good events change what they say, and leave nothing behind"] = function(t)
		local h = boot()
		local _, c = join(h, "A", 1)
		local Events = h:serverModule("Services/EventService")
		local World = h:serverModule("World")
		local function stats()
			local out = {}
			for _, stat in { "build.speed", "shop.luck", "shop.steps", "workers.bonus", "forage.rate" } do
				out[stat] = c:stat(stat)
			end
			return out
		end
		local before, price = stats(), World.root.market.prices.crumbs
		local changed = {
			digging = { "build.speed", 2 },
			lucky = { "shop.luck", before["shop.luck"] * 3 },
			helpers = { "workers.bonus", 40 },
		}
		for _, id in { "digging", "lucky", "helpers", "sugar", "shower" } do
			Events.begin(id)
			local want = changed[id]
			if want then
				t.eq(c:stat(want[1]), want[2], id)
			elseif id == "sugar" then
				t.near(World.root.market.prices.crumbs, price + 0.6, 0.02)
			end
			if id == "lucky" then
				c.data.shop.tier, c.data.shop.since = 6, { Secret = 3 }
				h:advance(300, 1)
				local since = c.data.shop.since.Secret or 0
				t.ok(since == 5 or since == 0, "two steps")
				price = World.root.market.prices.crumbs
			end
			Events.finish()
			t.eq(stats(), before, id)
			t.near(World.root.market.prices.crumbs, price, 0.02, id)
		end
		h:assertClean()
	end,
}
