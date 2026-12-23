-- The daily calendar and the collection book.
local Harness = require("../harness")

local DAY = 86400
local function boot(options)
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	return h, h:serverModule("Services/ColonyService")
end
local function join(h, name, id)
	local p = h:join(name, id)
	h:advance(1)
	return p, h:serverModule("Services/ColonyService").get(p)
end
local function later(h, p, gap)
	h:leave(p)
	h:advance(1)
	local h2 = boot({ stores = h.stores, epoch = h.epoch + h.time + gap, jobId = "job-2" })
	local p2, c2 = join(h2, p.Name, p.UserId)
	return h2, p2, c2
end

return {
	["daily rewards: one a day, saved, and a missed day loses nothing"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local sugar = c.data.sugar
		local ok, got = h:request(p, "ClaimDaily")
		t.ok(ok, got)
		t.eq(got.index, 1)
		t.ok(got.sugar >= 1500, "day 1 Sugar")
		t.ok(c.data.sugar >= sugar + got.sugar, "paid")
		t.eq(h:request(p, "ClaimDaily"), false, "once a day")

		local h2, p2, c2 = later(h, p, 1)
		t.eq(c2.data.daily.claimed, 1, "saved")
		t.eq(h2:request(p2, "ClaimDaily"), false, "a new server is not a new day")

		local h3, p3, c3 = later(h2, p2, DAY * 5)
		local had = c3.data.inventory.aphid_ranch or 0
		local ok3, got3 = h3:request(p3, "ClaimDaily")
		t.ok(ok3, got3)
		t.eq(got3.index, 2, "still day 2 after five days away")
		t.eq(c3.data.inventory.aphid_ranch, had + 1)
		t.eq(h3:request(p3, "ClaimDaily"), false)
		h3:assertClean()
	end,
	["daily rewards: every day pays what the calendar shows, then it starts over"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local Daily = h:shared("Config/Daily")
		for i = 1, 8 do
			local day = Daily.days[(i - 1) % 7 + 1]
			c:set({ "daily", "day" }, 0) -- as if a night had passed
			h:advance(2)
			local amber = c.data.amber
			local items = if day.building then c.data.inventory[day.building] or 0 else 0
			local ok, got = h:request(p, "ClaimDaily")
			t.ok(ok, got)
			t.eq(got.index, (i - 1) % 7 + 1)
			t.eq(c.data.amber - amber, day.amber or 0, "Amber on day " .. i)
			if day.building then
				t.eq(c.data.inventory[day.building], items + 1, "building on day " .. i)
			end
		end
		h:assertClean()
	end,
	["index: old saves are filled in, a full page raises income once and for good"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local Index = h:shared("Config/Index")
		for id in c.data.inventory do
			t.ok(c.data.index[id], id .. " owned from the start")
		end
		for _, b in c.data.buildings do
			t.ok(c.data.index[b.id], b.id .. " placed from the start")
		end
		local BuildingService = h:serverModule("Services/BuildingService")
		local page = Index.pages[1]
		local before = c:stat("income")
		for i, def in page.items do
			if i > 1 then
				BuildingService.addItem(c, def.id, 1)
			end
		end
		c:set({ "index", page.items[1].id }, nil)
		h:serverModule("Bus").itemGained:Fire(c, page.items[1].id)
		t.near(c:stat("income") - before, page.bonus, 1e-6, "page bonus")
		BuildingService.addItem(c, page.items[1].id, 1)
		t.near(c:stat("income") - before, page.bonus, 1e-6, "only once")

		-- sold or lost buildings stay discovered
		c:set({ "inventory" }, {})
		local h2, _, c2 = later(h, p, 60)
		t.eq(Index.found(page, c2.data.index), #page.items)
		t.near(Index.bonus(c2.data.index), page.bonus, 1e-6)
		t.near(c2:stat("income") - before, page.bonus, 1e-6, "bonus is back after a rejoin")
		h2:assertClean()
	end,
}
