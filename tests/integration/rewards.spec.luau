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
		local had = c3.data.inventory.peacock_stage or 0
		local ok3, got3 = h3:request(p3, "ClaimDaily")
		t.ok(ok3, got3)
		t.eq(got3.index, 2, "still day 2 after five days away")
		t.eq(c3.data.inventory.peacock_stage, had + 1)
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
	["daily rewards: days 2 and 4 are stars nobody sells, usable at once, and the next one is always known"] = function(
		t
	)
		local h = boot()
		local p, c = join(h, "A", 1)
		local Daily, Buildings = h:shared("Config/Daily"), h:shared("Config/Buildings")
		local Recipes, Quests = h:shared("Config/Recipes"), h:shared("Config/Quests")
		for i, day in Daily.days do
			t.eq(day.star ~= nil, i == 2 or i == 4, "day " .. i)
			local def = if day.building then Buildings.get(day.building) else nil
			if def then
				t.ok(not def.requires, def.id .. " can always be placed")
				-- a set of three to collect, then Amber; what has no star comes every week
				t.eq({ def.limit, day.full }, if day.star then { 3, i == 2 and 60 or 80 } else {}, def.id)
			end
			if day.star then
				t.ok(not def.shop and not def.amber, def.id .. " is for sale")
				for _, r in Recipes.list do
					t.ok(r.gives ~= def.id)
				end
				for _, tier in Quests.tiers do
					t.ok(tier.building ~= def.id)
				end
			end
		end
		local now = h.epoch + h.time
		local function star(claimed, ready)
			c.data.daily = { day = Daily.today(now) - (if ready then 1 else 0), claimed = claimed }
			return { Daily.nextStar(c.data, now) }
		end
		t.eq(star(0, true), { 2, 1 }, "day 1 waits, the stage comes tomorrow")
		t.eq(star(1, false), { 2, 1 }, "day 1 is claimed: still tomorrow")
		t.eq(star(1, true), { 2, 0 }, "today")
		t.eq(star(2, false), { 4, 2 })
		t.eq(star(4, true), { 2, 4 }, "round the end of the week")
		-- the falls work for every forager, and a second one adds up
		local before = c:stat("forage.rate")
		local BuildingService = h:serverModule("Services/BuildingService")
		BuildingService.addItem(c, "rainbow_falls", 2)
		c:set({ "land" }, {})
		for cx = 0, 7 do
			for cz = 0, 7 do
				c:set({ "land", h:shared("Logic/Grid").chunkKey(cx * 12, cz * 12) }, true)
			end
		end
		local function place()
			for z = 0, 86, 2 do
				for x = 0, 86, 2 do
					if h:request(p, "Place", "rainbow_falls", x, z, 0) then
						return true
					end
				end
			end
			return false
		end
		for i = 1, 2 do
			t.ok(place(), "room for number " .. i)
			BuildingService.finishDigging(c)
			h:advance(1)
			t.near(c:stat("forage.rate"), before + 0.2 * i, 1e-6)
		end
		h:assertClean()
	end,
	["daily rewards: a complete set pays Amber instead, whether it is placed or in the Stash"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local Daily, Economy = h:shared("Config/Daily"), h:shared("Logic/Economy")
		local function claim(day)
			h:advance(1)
			c:set({ "daily" }, { day = 0, claimed = day - 1 })
			local ok, got = h:request(p, "ClaimDaily")
			t.ok(ok, got)
			return got
		end
		for _, i in { 2, 4 } do
			local day = Daily.days[i]
			local id, amber = day.building, c.data.amber
			for n = 1, 3 do
				local got = claim(i)
				t.eq({ got.building, got.amber, got.have }, { id, nil, n })
			end
			t.eq({ c.data.inventory[id], c.data.amber }, { 3, amber })
			local uid = "90" .. i -- one of them stands in the colony: still three
			c:set({ "inventory", id }, 2)
			c:set({ "buildings", uid }, {
				id = id,
				x = 2,
				z = 2,
				rot = 0,
				built = true,
				stored = 0,
				lastTick = 0,
				worker = false,
			})
			local got = claim(i)
			t.eq({ got.building, got.amber, got.have }, { nil, day.full, 3 })
			t.eq({ c.data.inventory[id], c.data.amber }, { 2, amber + day.full })
			-- giving one up pays nothing, so the calendar can't be milked; then there is room again
			t.eq({ Economy.sellBack(h:shared("Config/Buildings").get(id)) }, { 0, 0 })
			local sugar = c.data.sugar
			amber = c.data.amber
			t.ok(h:request(p, "SellItem", id, 1))
			t.eq({ c.data.sugar, c.data.amber, c.data.inventory[id] }, { sugar, amber, 1 })
			t.eq(claim(i).building, id)
		end
		-- ordinary days don't change
		t.eq(claim(3).amber, 20)
		-- Sugar grows through the week, for a new colony and for one that earns
		local function sugar(index, hourly)
			local Real = Economy.hourly
			Economy.hourly = function()
				return hourly
			end
			local n = Daily.sugar(Daily.days[index], c.data, {})
			Economy.hourly = Real
			return n
		end
		t.eq({ sugar(1, 0), sugar(5, 0), sugar(7, 0) }, { 1500, 20000, 40000 })
		c.data.stats.play = 7200
		t.eq({ sugar(1, 3e6), sugar(5, 3e6), sugar(7, 3e6) }, { 1e6, 3e6, 6e6 })
		c.data.stats.play = 600
		t.eq({ sugar(1, 3e6), sugar(7, 3e6) }, { 125000, 125000 }, "ten minutes old: a few minutes of income")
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
