-- The shop's tier, promises and wishes (Logic/Stock).
local Harness = require("../harness")
local h = Harness.new()
local Stock = h:shared("Logic/Stock")
local Rarity = h:shared("Config/Rarity")
local Buildings = h:shared("Config/Buildings")
local Template = h:serverModule("Data/Template")

local function colony(tier)
	local data = Template.new(0)
	data.derived = { output = {}, incomeMult = 1 }
	data.shop.tier = table.find(Rarity.order, tier)
	return data
end
local function rarest(items)
	local best = 1
	for _, item in items do
		best = math.max(best, table.find(Rarity.order, Buildings.get(item.id).rarity))
	end
	return best
end
local function has(items, id)
	for _, item in items do
		if item.id == id then
			return item.stock
		end
	end
	return nil
end
local function keep(data, new)
	data.shop.items, data.shop.since, data.shop.wishSince = new.items, new.since, new.wishSince
end
local function unlucky() -- the first of everything: the commonest rarity there is
	return 0
end
local function dice(seed)
	local random = h:env("server").genv.Random.new(seed)
	return function()
		return random:NextNumber()
	end
end

return {
	["what was promised comes in time, however unlucky"] = function(t)
		for _, tier in { "Common", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Divine" } do
			for seed = 1, 5 do
				local data, roll = colony(tier), dice(seed)
				for _, id in { "stormglass", "elder" } do
					data.research.done["unlock_" .. id] = true
				end
				local rank = data.shop.tier + 1
				local due = Stock.due(data, Rarity.order[rank])
				t.eq(due, Rarity.sure[Rarity.order[rank]][1], tier)
				for _ = 1, 200 do
					local new = Stock.restock(data, 1, 3, 1, roll)
					if rarest(new.items) >= rank then
						keep(data, new)
						due = Stock.due(data, Rarity.order[rank])
						t.eq(due, Rarity.sure[Rarity.order[rank]][1], "from the start again")
					else
						t.ok(due > 1, tier .. ": a promise was broken")
						keep(data, new)
						t.eq(Stock.due(data, Rarity.order[rank]), due - 1)
						due -= 1
					end
				end
			end
		end
	end,
	["nothing is promised that is too far off or can't be had"] = function(t)
		local data = colony("Mythic")
		t.ok(Stock.due(data, "Secret"))
		t.eq(Stock.due(data, "Divine"), nil, "too far off")
		data = colony("Divine")
		t.eq(Stock.due(data, "Titan"), nil, "nothing learned yet")
		data.research.done.unlock_elder = true
		t.ok(Stock.due(data, "Titan"))
		t.eq(Stock.due(data, "Common"), nil)
	end,
	["a wish comes in time and leaves limits, locks and Commons alone"] = function(t)
		local data = colony("Mythic")
		data.shop.wish = "twin_termitary"
		local due = Stock.wishDue(data)
		t.eq(due, Rarity.sure.Secret[1])
		while due > 1 do
			local new = Stock.restock(data, 1, 0, 1, unlucky)
			t.eq(has(new.items, "twin_termitary"), nil)
			-- somebody lucky with another Secret has not lost a step of the wish
			new.since.Secret = 0
			keep(data, new)
			due -= 1
			t.eq(Stock.wishDue(data), due)
		end
		local new = Stock.restock(data, 1, 0, 1, unlucky)
		t.eq(has(new.items, "twin_termitary"), 1)
		t.eq(new.wishSince, 0)
		t.ok(not Stock.wishable(data, Buildings.get("moonwell")), "not learned")
		t.ok(not Stock.wishable(data, Buildings.get("crumb_pile")), "always there")
		t.ok(not Stock.wishable(data, Buildings.get("royal_vat")), "never sold")
		data.shop.wish = "mutation_pool"
		data.inventory.mutation_pool = Buildings.get("mutation_pool").limit
		t.eq(Stock.wishDue(data), nil, "has them all")
		for _ = 1, 10 do
			new = Stock.restock(data, 1, 12, 1, dice(3))
			keep(data, new)
			t.eq(has(new.items, "mutation_pool"), nil)
		end
	end,
	["the promise of its rarity brings the wish"] = function(t)
		local data = colony("Legendary")
		data.shop.wish = "stag_arena"
		data.shop.since.Mythic = Rarity.sure.Mythic[1] - 1
		t.ok(has(Stock.restock(data, 1, 0, 1, unlucky).items, "stag_arena"))
	end,
	["treasures come alone and stay rare, whatever the tier and the luck"] = function(t)
		local ROUNDS = 1500
		local treasure = table.find(Rarity.order, "Legendary")
		for _, tier in { "Legendary", "Mythic", "Titan" } do
			local rank, last = table.find(Rarity.order, tier), 0
			for _, luck in { 1, 1000 } do -- far more than all boosts together give
				local data, roll, own = colony(tier), dice(5), 0
				data.research.done.unlock_elder = true
				for _ = 1, ROUNDS do
					local new, treasures = Stock.restock(data, luck, 11, 1, roll), 0
					for _, item in new.items do
						local at = table.find(Rarity.order, Buildings.get(item.id).rarity)
						treasures += if at >= treasure then 1 else 0
						own += if at >= rank then 1 else 0
					end
					t.ok(treasures <= 1, "one at a time")
					keep(data, new)
				end
				t.ok(own > last, "luck helps")
				last = own
			end
			t.ok(last < ROUNDS * 0.65, `{tier}: {last} of {ROUNDS}`)
			t.ok(rank < 6 or last < ROUNDS / 3, `{tier}: {last} of {ROUNDS}`)
		end
	end,
	["a beginner soon finds something better than Common"] = function(t)
		local found, rare = 0, 0
		for seed = 1, 200 do
			local best = rarest(Stock.restock(colony("Common"), 1, 8, 1, dice(seed)).items)
			found += if best >= 2 then 1 else 0
			rare += if best >= 3 then 1 else 0
		end
		t.eq(found, 200)
		t.ok(rare > 100, rare)
	end,
	["double steps halve the wait"] = function(t)
		local data, n = colony("Mythic"), 0
		repeat
			local new = Stock.restock(data, 1, 0, 2, unlucky)
			keep(data, new)
			n += 1
		until rarest(new.items) >= 7
		t.eq(n, Rarity.sure.Secret[1] / 2)
	end,
	["the tier follows what a colony has and earns, and never goes back"] = function(t)
		local data = colony("Common")
		data.index.elder_root = true
		t.eq(Stock.tier(data), 1, "a gift alone means nothing")
		data.buildings["1"] = { id = "spore_archive", built = true }
		data.derived.output["1"] = { rate = 1, cap = 1, crew = 1, jobs = 1 }
		local price = h:shared("Config/Materials").byId[Buildings.get("spore_archive").material].price
		data.derived.incomeMult = Buildings.get("honeypot_vault").cost / Rarity.easy / price * 1.01
		t.eq(Rarity.order[Stock.tier(data)], "Epic", "easily paid for")
		data.derived.incomeMult = Buildings.get("jelly_vat").cost / 3600 / price * 1.01
		t.eq(Rarity.order[Stock.tier(data)], "Legendary", "earned in an hour, and has a better one")
		data.shop.tier = 6
		t.eq(Stock.tier(data), 6)
	end,
}
