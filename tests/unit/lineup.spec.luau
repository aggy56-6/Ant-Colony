local Harness = require("../harness")
local h = Harness.new()
local Lineup = h:shared("Logic/Lineup")
local Territories = h:shared("Config/Territories")
local Units = h:shared("Config/Units")
local kinds = Territories.kinds

return {
	["ladders climb, and every wild soldier stands on one"] = function(t)
		for name, ladder in Territories.ladders do
			local last = 0
			for _, id in ladder do
				local def = t.ok(Units.byId[id], id)
				t.ok(Lineup.power(def) > last, `{id} is out of order in {name}`)
				last = Lineup.power(def)
				t.ok(
					name ~= "sky" or (def.hitsAir and def.class ~= "flying"),
					id .. " can't answer fliers from the ground"
				)
				t.eq(def.class == "flying", name == "air", id)
			end
		end
		for _, kind in kinds do
			local lists = { kind.defenders }
			for _, wave in kind.reinforcements do
				table.insert(lists, wave.units)
			end
			for _, list in lists do
				for _, p in list do
					local found = false
					for _, ladder in Territories.ladders do
						found = found or table.find(ladder, p.unit) ~= nil
					end
					t.ok(found, `{p.unit} at {kind.name} has no ladder`)
				end
			end
		end
	end,
	["a stronger line-up keeps its numbers, brings better species, and never falls below its floor"] = function(
		t
	)
		local base = kinds.Picnic.defenders
		t.eq(Lineup.build(base, 0, 0), base)
		local floor, tier, last = Lineup.strength(base), 0, Lineup.strength(base)
		for _, times in { 1.5, 4, 12, 40, 120 } do
			local list = Lineup.build(base, floor * times, 0)
			t.eq(Lineup.count(list), Lineup.count(base))
			t.ok(Lineup.strength(list) > last, "stronger")
			last = Lineup.strength(list)
			t.ok(last > floor * times * 0.6 and last <= floor * times * 1.1, `{last / floor} of {times}`)
			local sum = 0
			for _, p in list do
				sum += p.count * Units.byId[p.unit].tier
			end
			t.ok(sum >= tier, "better species")
			tier = sum
		end
		t.ok(tier / Lineup.count(base) > 8, "the best there are, in the end")
	end,
	["against fliers, those who can't reach them make way"] = function(t)
		for name, kind in kinds do
			for i in kind.reinforcements do
				for _, army in { 100, 50000 } do
					for _, p in Lineup.wave(kind, i, army, 1) do
						t.ok(Units.byId[p.unit].hitsAir, `{p.unit} at {name}`)
					end
				end
			end
		end
	end,
	["harder places send more, and every wave follows the army it meets"] = function(t)
		local most = {}
		for name, kind in kinds do
			most[name] = 0
			for i, wave in kind.reinforcements do
				local n = Lineup.count(wave.units)
				most[name] = math.max(most[name], n)
				local weak = Lineup.strength(Lineup.wave(kind, i, 0, 0))
				local strong = Lineup.strength(Lineup.wave(kind, i, 250000, 0))
				t.eq(Lineup.count(Lineup.wave(kind, i, 250000, 0)), n)
				t.ok(strong > 250000 * 0.15 and strong > weak * 20, `{name} {i}: {strong}`)
			end
		end
		t.ok(most.TwigCamp <= 3)
		for i, pair in
			{
				{ "TwigCamp", "PebbleGarrison" },
				{ "PebbleGarrison", "DewWell" },
				{ "DewWell", "StumpFort" },
				{ "StumpFort", "Picnic" },
				{ "FlowerLab", "Picnic" },
			}
		do
			t.ok(most[pair[1]] < most[pair[2]], `{pair[1]} and {pair[2]}`)
		end
		local need = 0
		for _, army in { 500, 5000, 50000 } do
			local now = Lineup.worth(kinds.TwigCamp, kinds.TwigCamp.defenders, army)
			t.ok(now > need)
			need = now
		end
	end,
	["powers count when armies are weighed, wild land has none of them"] = function(t)
		for id, power in Units.powers do
			if power.worth then
				t.ok(power.worth > 1, id)
				for _, ladder in Territories.ladders do
					t.ok(not table.find(ladder, id), id .. " belongs to the Night Market alone")
				end
			end
		end
		t.eq(Units.worth("soldier"), 1)
		t.ok(Units.worth("jewel_wasp") > 1)
	end,
}
