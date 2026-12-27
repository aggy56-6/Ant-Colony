local Harness = require("../harness")
local h = Harness.new()
local Digging = h:shared("Logic/Digging")
local Production = h:shared("Logic/Production")
local Economy = h:shared("Logic/Economy")
local Stock = h:shared("Logic/Stock")
local Buildings = h:shared("Config/Buildings")
local Game = h:shared("Config/Game")
local Template = h:serverModule("Data/Template")

local function building(id, x, z, extra)
	local b = { id = id, x = x, z = z, rot = 0, built = true, stored = 0, lastTick = 0, worker = false }
	for k, v in extra or {} do
		b[k] = v
	end
	return b
end
local RATES = { rate = 1, flat = 0 }

return {
	["foragers stop together, at whole units that add up to exactly the room there is"] = function(t)
		t.eq(Production.caps(720, { 0 }, { 0.6 }), { 720 })
		t.eq(Production.caps(300, { 0, 0 }, { 1, 2 }), { 100, 200 }, "the fast one makes more")
		t.eq(Production.caps(130, { 100, 0 }, { 1, 1 }), { 115, 15 }, "both go on for as long")
		t.eq(Production.caps(100, { 90.7, 40 }, { 1, 1 }), { 90, 40 }, "nothing more once there is too much")
		t.eq(Production.caps(-5, { 3.5 }, { 1 }), { 3 })
		t.eq(Production.caps(11, { 5.9, 5.1 }, { 1, 1 }), { 6, 5 }, "not one short")
		local random = h:env("server").genv.Random.new(4)
		for _ = 1, 300 do
			local stored, rates, whole = {}, {}, 0
			for i = 1, random:NextInteger(1, 12) do
				stored[i], rates[i] = random:NextNumber() * 500, random:NextNumber() * 9 + 0.01
				whole += math.floor(stored[i])
			end
			local room, sum = random:NextInteger(0, 9000), 0
			for i, cap in Production.caps(room, stored, rates) do
				t.ok(cap % 1 == 0 and cap >= math.floor(stored[i]))
				sum += cap
			end
			t.eq(sum, math.max(room, whole))
		end
	end,
	["diggers spread out first, then double up from the front"] = function(t)
		t.eq(Digging.allocate(3, 2), { 1, 1, 0 })
		t.eq(Digging.allocate(3, 5), { 2, 2, 1 })
		t.eq(Digging.allocate(1, 9), { 9 }, "nobody stands idle")
		t.eq(Digging.allocate(0, 5), {})
		t.eq(Digging.speed(1, 1), 1)
		t.eq(Digging.speed(5, 1), 5, "five diggers, five times as fast")
		t.eq(Digging.speed(2, 2), 4)
		t.eq(Digging.allocate(3, 7, 2), { 0, 7, 0 }, "focus")
	end,
	["output is capped, but a shrinking cap destroys nothing"] = function(t)
		local out = Production.output(Buildings.get("crumb_pile"), RATES, 0, nil, false)
		t.eq(out, { rate = 0.6, cap = 0, crew = 2, jobs = 2 })
		out.cap = 360
		local b = building("crumb_pile", 0, 0)
		t.eq(Production.stored(b, out, 100), 60)
		t.eq(Production.stored(b, out, 1e6), 360)
		b.stored = 500
		t.eq(Production.stored(b, out, 1e6), 500)
		t.eq(Production.stored(b, nil, 1e6), 500, "unstaffed foragers stand still")
	end,
	["the reach of a building is a square"] = function(t)
		local granary = building("granary", 40, 40)
		local r = Buildings.get("granary").aura.radius -- from the middle of its 8 x 8 tiles
		local function reaches(dx, dz)
			return Production.inReach(granary, building("crumb_pile", 42 + dx, 42 + dz))
		end
		t.ok(reaches(r, 0) and reaches(0, -r))
		t.ok(reaches(r, r) and reaches(-r, r), "corners too")
		t.ok(not reaches(r + 1, 0) and not reaches(0, r + 1))
	end,
	["same markers don't stack, different ones do"] = function(t)
		local set = {
			["1"] = building("crumb_pile", 20, 10),
			["2"] = building("scent_marker_work", 24, 10),
			["3"] = building("scent_marker_work", 16, 10),
			["4"] = building("elder_marker", 20, 14),
			["5"] = building("elder_marker", 20, 60, {}),
			["6"] = building("scent_marker_war", 20, 6),
		}
		t.eq(Production.auraPct(set, set["1"], "forage.rate"), 0.3)
		set["4"].built = false
		t.eq(Production.auraPct(set, set["1"], "forage.rate"), 0.1)
	end,
	["workers fill the best jobs first, a short crew makes less and nobody makes nothing"] = function(t)
		local set = {
			["2"] = building("clay_pit", 0, 0),
			["10"] = building("leaf_station", 8, 0),
			["9"] = building("crumb_pile", 16, 0, { mutation = "gilded" }),
		}
		local out = Production.outputs(set, 3, 1, RATES)
		local crews, best = { out["2"].crew, out["10"].crew, out["9"].crew }, nil
		table.sort(crews)
		t.eq(crews, { 0, 1, 2 }, "one full, one half, one empty")
		for uid, o in out do
			t.eq(o.jobs, 2)
			best = if o.crew == 2 then uid else best
		end
		t.eq(best, "10", "the most valuable is full")
		t.near(out["10"].rate, 0.6 * 1.5, 1e-9, "and has the major")
		t.near(out["2"].rate, 0.3, 1e-9, "half a crew, half the goods")
		t.eq(out["9"].rate, 0)
		out = Production.outputs(set, 99, 0, RATES)
		t.near(out["9"].rate, 1.2, 1e-9, "gilded doubles")
	end,
	["foragers want more and more workers, and each is worth more per worker than the one before"] = function(
		t
	)
		local Materials = h:shared("Config/Materials")
		local jobs, worth = 0, 0
		for _, def in Buildings.list do
			if def.kind == "forager" then
				local each = def.rate * Materials.byId[def.material].price / def.jobs
				t.ok(def.jobs >= jobs, def.id .. " wants fewer")
				t.ok(each > worth, def.id .. " is worth less per worker")
				jobs, worth = def.jobs, each
				t.ok(def.rarity ~= "Epic" or def.jobs >= 15, "Epics want at least 15")
			end
			t.ok(def.material == nil or (def.jobs or 0) > 0, def.id .. " wants nobody")
		end
	end,
	["a rarer chamber houses more, also for its size, and there is a limit to each"] = function(t)
		local workers, dense = 0, {}
		for _, def in Buildings.list do
			if def.kind == "chamber" then
				t.ok(def.workers > workers and def.limit, def.id)
				workers = def.workers
				dense[def.rarity] = math.max(dense[def.rarity] or 0, workers / (def.size[1] * def.size[2]))
			end
		end
		local least = 0
		for _, rarity in h:shared("Config/Rarity").order do
			if dense[rarity] then
				t.ok(dense[rarity] > least, rarity .. " chambers are no better for their size")
				least = dense[rarity]
			end
		end
	end,
	["shop: Commons always, no locked or maxed items, luck helps"] = function(t)
		local data = Template.new(0)
		data.derived = { output = {}, incomeMult = 1 }
		data.inventory.digger_den = Buildings.get("digger_den").limit
		local seed = 0
		local function random()
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		local function epics(luck)
			local n = 0
			for _ = 1, 150 do
				local seen = {}
				for _, item in Stock.restock(data, luck, 8, 1, random).items do
					local def = Buildings.get(item.id)
					t.ok(not seen[item.id], "duplicate row")
					seen[item.id] = true
					t.ok(item.stock >= 1 and def.shop and not def.requires, item.id)
					t.ok(item.id ~= "digger_den", "over the limit")
					n += if def.rarity == "Epic" then 1 else 0
				end
				for _, def in Buildings.list do
					t.ok(def.rarity ~= "Common" or not def.shop or seen[def.id], def.id .. " missing")
				end
			end
			return n
		end
		data.shop.tier = 3 -- a Rare colony: Epics are still above it
		local plain, lucky = epics(1), epics(30)
		t.ok(lucky > plain * 1.2, `{plain} without luck, {lucky} with it`)
	end,
}
