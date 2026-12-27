-- lune run tools/stock   How long a player waits at the shop, at each stage: until one certain building of their tier or
-- the next comes, and until any forager of it does. Minutes of play, half of the players and nine in ten.
-- First, of a hundred restocks, how many hold something of each rarity, by the player's tier and luck.
-- Read it after changing Config/Rarity or what gives shop.luck and shop.slots.
local Harness = require("../tests/harness")
local h = Harness.new()
local Buildings = h:shared("Config/Buildings")
local Rarity = h:shared("Config/Rarity")
local Research = h:shared("Config/Research")
local Game = h:shared("Config/Game")
local Stock = h:shared("Logic/Stock")
local Template = h:serverModule("Data/Template")
math.randomseed(11)

local ROUNDS = 400
-- What a colony of that tier has usually learned; everything that costs up to `learned` Sugar
local STAGES = {
	{ tier = "Rare", learned = 2e4 },
	{ tier = "Epic", learned = 5e5 },
	{ tier = "Legendary", learned = 1e7 },
	{ tier = "Mythic", learned = 3e9 },
	{ tier = "Secret", learned = 1.2e11 },
	{ tier = "Divine", learned = 2e13 },
	{ tier = "Titan", learned = 1e14 },
}

local function stage(s)
	local data = Template.new(0)
	local luck, slots = Game.BASE["shop.luck"], Game.BASE["shop.slots"]
	for _, def in Research.list do
		if def.cost <= s.learned then
			data.research.done[def.id] = true
			for _, m in def.modifiers do
				luck += if m.stat == "shop.luck" then m.value else 0
				slots += if m.stat == "shop.slots" then m.value else 0
			end
		end
	end
	for _, def in Buildings.list do -- what comes only once is there already
		if def.limit and def.limit <= 3 then
			data.inventory[def.id] = def.limit
		end
	end
	data.derived = { output = {}, incomeMult = 1 }
	data.shop.tier = table.find(Rarity.order, s.tier)
	return data, luck, slots
end

local function at(list, share)
	table.sort(list)
	local n = list[math.ceil(#list * share)]
	return if n then string.format("%3d", n * Game.SHOP_RESTOCK / 60) else "  -"
end

print("of 100 restocks hold  Rare  Epic  Leg.  Myth. Secr. Div.  Titan | things past Common")
for _, s in STAGES do
	for _, luck in { 1, 2, 5, 40, 300 } do -- 5 = every luck skill, 40 = and five prestiges, 300 = and ten
		local data, _, slots = stage(s)
		local with, things, rounds = {}, 0, 4000
		for _ = 1, rounds do
			local new = Stock.restock(data, luck, slots, 1, function()
				return math.random()
			end)
			data.shop.since = new.since
			local seen = {}
			for _, item in new.items do
				local rarity = Buildings.get(item.id).rarity
				things += if rarity == "Common" then 0 else 1
				seen[rarity] = true
			end
			for rarity in seen do
				with[rarity] = (with[rarity] or 0) + 1
			end
		end
		local line = string.format("%-10s luck %3d  ", s.tier, luck)
		for i = 3, #Rarity.order do
			line ..= string.format("%6.1f", (with[Rarity.order[i]] or 0) * 100 / rounds)
		end
		print(line .. string.format(" | %4.1f", things / rounds))
	end
end
print()

print(
	"tier       luck slots |  one of the tier     any forager of it  |  one of the next     any forager of it   with a wish"
)
for _, s in STAGES do
	local data, luck, slots = stage(s)
	local line = string.format("%-10s %4.1f  %3d  |", s.tier, luck, slots)
	for step = 0, 1 do
		local rarity = Rarity.order[data.shop.tier + step]
		local goals, foragers = {}, {}
		for _, def in Buildings.list do
			if def.shop and def.rarity == rarity and Stock.open(data, def) then
				table.insert(goals, def.id)
				foragers[def.id] = def.kind == "forager" or nil
			end
		end
		local one, any, wished = {}, {}, {}
		for round = 1, if #goals > 0 then ROUNDS else 0 do
			for _, wish in { false, true } do
				data.shop.since, data.shop.wish, data.shop.wishSince = {}, nil, 0
				local goal = goals[(round - 1) % #goals + 1]
				if wish then
					data.shop.wish = goal
				end
				local seen, met, n = false, next(foragers) == nil, 0
				while not (seen and (met or wish)) and n < 5000 do
					n += 1
					local new = Stock.restock(data, luck, slots, 1, function()
						return math.random()
					end)
					data.shop.since, data.shop.wishSince = new.since, new.wishSince
					for _, item in new.items do
						if item.id == goal and not seen then
							seen = true
							table.insert(if wish then wished else one, n)
						end
						if foragers[item.id] and not met and not wish then
							met = true
							table.insert(any, n)
						end
					end
				end
			end
		end
		line ..= `  {at(one, 0.5)} / {at(one, 0.9)} min   {at(any, 0.5)} / {at(any, 0.9)} min  {if step
				== 0
			then "|"
			else ` {at(wished, 0.5)} / {at(wished, 0.9)} min`}`
	end
	print(line)
end
