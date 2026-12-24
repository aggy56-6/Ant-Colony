local Harness = require("../harness")
local h = Harness.new()
local Digging = h:shared("Logic/Digging")
local Production = h:shared("Logic/Production")
local Economy = h:shared("Logic/Economy")
local Buildings = h:shared("Config/Buildings")
local Queens = h:shared("Config/Queens")
local Game = h:shared("Config/Game")
local Template = h:serverModule("Data/Template")

local function building(id, x, z, extra)
	local b = { id = id, x = x, z = z, rot = 0, built = true, stored = 0, lastTick = 0, worker = false }
	for k, v in extra or {} do
		b[k] = v
	end
	return b
end
local RATES = { rate = 1, flat = 0, cap = 1 }

return {
	["granaries share their room fairly, whatever the order"] = function(t)
		local function total(shares, by)
			local n = 0
			for uid, list in shares do
				for g, amount in list do
					n += if by == nil or by == uid or by == g then amount else 0
				end
			end
			return n
		end
		local both = { ["1"] = { "8", "9" }, ["2"] = { "8" }, ["3"] = { "8", "9" } }
		-- room for everybody
		local out = Production.share({ ["1"] = 7, ["2"] = 6, ["3"] = 5 }, both, { ["8"] = 100, ["9"] = 100 })
		t.eq({ total(out, "1"), total(out, "2"), total(out, "3") }, { 7, 6, 5 })
		-- one short granary: everyone gets the same share of what they offer
		local one = { ["1"] = { "8" }, ["2"] = { "8" }, ["3"] = { "8" } }
		out = Production.share({ ["1"] = 6000, ["2"] = 3000, ["3"] = 3000 }, one, { ["8"] = 1000 })
		t.eq(total(out, "8"), 1000, "no room wasted")
		t.near(total(out, "1"), 500, 3)
		t.near(total(out, "2"), 250, 3)
		t.near(total(out, "3"), 250, 3)
		-- who reaches a second granary leaves room for the one who does not
		out = Production.share({ ["1"] = 900, ["2"] = 900 }, both, { ["8"] = 1000, ["9"] = 1000 })
		t.eq(total(out), 1800)
		-- never more than offered or than there is room for, and only whole units
		local random = h:env("server").genv.Random.new(4)
		for _ = 1, 300 do
			local offers, haulers, room = {}, {}, {}
			for g = 1, random:NextInteger(1, 4) do
				room["g" .. g] = random:NextInteger(0, 3) * random:NextInteger(0, 4000)
			end
			for uid = 1, random:NextInteger(1, 12) do
				offers[tostring(uid)] = random:NextInteger(0, 5000)
				haulers[tostring(uid)] = {}
				for g in room do
					if random:NextNumber() < 0.6 then
						table.insert(haulers[tostring(uid)], g)
					end
				end
			end
			out = Production.share(offers, haulers, room)
			for uid, list in out do
				t.ok(total(out, uid) <= offers[uid])
				for g, n in list do
					t.ok(n >= 0 and n % 1 == 0 and table.find(haulers[uid], g))
				end
				if total(out, uid) < offers[uid] then
					for _, g in haulers[uid] do
						t.eq(total(out, g), room[g], "whoever keeps something reaches only full granaries")
					end
				end
			end
			for g in room do
				t.ok(total(out, g) <= room[g])
			end
		end
	end,
	["diggers spread out first, then double up from the front"] = function(t)
		t.eq(Digging.allocate(3, 2), { 1, 1, 0 })
		t.eq(Digging.allocate(3, 5), { 2, 2, 1 })
		t.eq(Digging.allocate(1, 9), { Game.MAX_DIGGERS_PER_JOB })
		t.eq(Digging.speed(3, 1), 1.96)
		t.eq(Digging.speed(2, 2), 3.2)
		t.eq(Digging.allocate(3, 7, 2), { 0, 7, 0 }, "focus")
		t.near(Digging.speed(7, 1), 1.96 + 4 * 0.36, 1e-9, "a crowd still helps")
	end,
	["output is capped, but a shrinking cap destroys nothing"] = function(t)
		local out = Production.output(Buildings.get("crumb_pile"), RATES, 0, nil, false)
		t.eq(out, { rate = 0.6, cap = 360, crew = 2, jobs = 2 })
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
		t.eq(out["2"].cap, 360, "in a basket of the usual size")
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
	["shop: Commons always, no locked or maxed items, luck helps"] = function(t)
		local data = Template.new(0)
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
				for _, item in Economy.rollShop(data, luck, 12, random) do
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
		t.ok(epics(3) > epics(1) * 1.2)
	end,
	["queen chances add up and follow luck"] = function(t)
		for _, luck in { 1, 1.75 } do
			local sum = 0
			for _, q in Queens.list do
				sum += Economy.queenChance(q, luck)
			end
			t.eq(sum, 1)
		end
		local titan = Queens.byId.primordia
		t.ok(Economy.queenChance(titan, 2) > Economy.queenChance(titan, 1))
	end,
}
