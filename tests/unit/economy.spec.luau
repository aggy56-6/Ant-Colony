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
	["diggers spread out first, then double up from the front"] = function(t)
		t.eq(Digging.allocate(3, 2), { 1, 1, 0 })
		t.eq(Digging.allocate(3, 5), { 2, 2, 1 })
		t.eq(Digging.allocate(1, 9), { Game.MAX_DIGGERS_PER_JOB })
		t.eq(Digging.speed(3, 1), 1.96)
		t.eq(Digging.speed(2, 2), 3.2)
	end,
	["output is capped, but a shrinking cap destroys nothing"] = function(t)
		local out = Production.output(Buildings.get("crumb_pile"), RATES, 0, nil, false)
		t.eq(out, { rate = 0.6, cap = 360 })
		local b = building("crumb_pile", 0, 0)
		t.eq(Production.stored(b, out, 100), 60)
		t.eq(Production.stored(b, out, 1e6), 360)
		b.stored = 500
		t.eq(Production.stored(b, out, 1e6), 500)
		t.eq(Production.stored(b, nil, 1e6), 500, "unstaffed foragers stand still")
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
	["workers fill foragers in placement order and majors take the best"] = function(t)
		local set = {
			["2"] = building("clay_pit", 0, 0),
			["10"] = building("leaf_station", 8, 0),
			["9"] = building("crumb_pile", 16, 0, { mutation = "gilded" }),
		}
		local out = Production.outputs(set, 2, 1, RATES)
		t.eq(out["10"], nil, "newest goes without")
		t.eq(out["2"].rate, 0.9, "major on the most valuable")
		t.eq(out["9"].rate, 1.2, "gilded doubles")
	end,
	["shop: Commons always, no locked or maxed items, luck helps"] = function(t)
		local data = Template.new(0)
		data.inventory.digger_den = 1 -- limit 1
		local seed = 0
		local function random()
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		local function epics(luck)
			local n = 0
			for _ = 1, 150 do
				local seen = {}
				for _, item in Economy.rollShop(data, luck, random) do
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
