--!strict
-- The prize wheel of the Ant Games: what its slices hold for one player. The server draws from it; nothing here gives
-- anything away.
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Minigames = require(Shared.Config.Minigames)
local Rarity = require(Shared.Config.Rarity)
local Economy = require(script.Parent.Economy)
local Pick = require(script.Parent.Pick)
local Stock = require(script.Parent.Stock)

local LOWEST = 2 -- Uncommon: a Common building is no prize
local Wheel = {}

-- Two digits that count, so that the numbers on the wheel can be read while it turns.
local function neat(n: number): number
	if n < 10 then
		return math.max(1, math.floor(n))
	end
	local unit = 10 ^ (math.floor(math.log10(n)) - 1)
	return math.floor(n / unit) * unit
end

-- How far the colony is, as a place in Rarity.order: the best rarity of which it has a few buildings, or the shop's tier
-- if that is higher.
function Wheel.rank(data: Types.PlayerState): number
	local least = math.max(LOWEST, Stock.tier(data))
	local counts: { [number]: number } = {}
	local function add(id: string, n: number)
		local def = Buildings.byId[id]
		if def and def.shop then
			local rank = table.find(Rarity.order, def.rarity) :: number
			counts[rank] = (counts[rank] or 0) + n
		end
	end
	for _, b in data.buildings do
		add(b.id, 1)
	end
	for id, n in data.inventory do
		add(id, n)
	end
	local above = 0
	for rank = #Rarity.order, least, -1 do
		above += counts[rank] or 0
		if above >= Minigames.OWNED then
			return rank
		end
	end
	return least
end

-- A building of rarity `rank` that the player may have and has room for, or the next one below, down to `least`.
local function building(
	data: Types.Profile,
	rank: number,
	least: number,
	taken: { [string]: boolean },
	random: () -> number
): string?
	for r = math.clamp(rank, LOWEST, #Rarity.order), math.max(least, LOWEST), -1 do
		local pool: { string } = {}
		for _, def in Buildings.list do
			if
				def.shop
				and def.rarity == Rarity.order[r]
				and not taken[def.id]
				and Economy.unlocked(data, def)
				and Economy.room(data, def) > 0
			then
				table.insert(pool, def.id)
			end
		end
		if #pool > 0 then
			return pool[math.min(#pool, 1 + math.floor(random() * #pool))]
		end
	end
	return nil
end

-- The goods that bring in the most, and how many of them a minute.
local function goods(data: Types.PlayerState): (string?, number)
	local rates: { [string]: number } = {}
	for uid, output in data.derived.output do
		local b = data.buildings[uid]
		local def = if b then Buildings.byId[b.id] else nil
		if def and def.material then
			rates[def.material] = (rates[def.material] or 0) + output.rate * 60
		end
	end
	local best: string?, most = nil, 0
	for _, id in Economy.dearest(rates) do
		local worth = Economy.saleValue(id, 1000, 1, 1) * rates[id]
		if worth > most then
			best, most = id, worth
		end
	end
	return best, if best then rates[best] else 0
end

-- The eight slices of a tier. Whatever can't be had now is Sugar on the wheel, so the wheel never promises too much.
-- `amberLeft`: what the day still allows. `random` returns 0..1.
function Wheel.slices(
	data: Types.PlayerState,
	tier: number,
	amberLeft: number,
	random: () -> number
): { Types.WheelSlice }
	local prizes = Minigames.wheels[tier]
	local perMinute = Economy.hourly(data, {}) / 60
	local rank = Wheel.rank(data)
	local material, rate = goods(data)
	local taken: { [string]: boolean } = {}
	local slices: { Types.WheelSlice } = {}
	for _, prize in prizes do
		local slice: Types.WheelSlice? = nil
		if prize.kind == "amber" and (prize.amount :: number) <= amberLeft then
			slice = { kind = "amber", chance = prize.chance, amount = prize.amount :: number }
		elseif prize.kind == "boost" then
			slice = {
				kind = "boost",
				chance = prize.chance,
				amount = (prize.minutes :: number) * 60,
				id = prize.key,
			}
		elseif prize.kind == "goods" and material then
			local amount = neat(rate * (prize.minutes :: number))
			slice = { kind = "goods", chance = prize.chance, amount = amount, id = material }
		elseif prize.kind == "building" then
			local id = building(data, rank + (prize.step :: number), rank - 1, taken, random)
			if id then
				taken[id] = true
				slice = { kind = "building", chance = prize.chance, amount = 1, id = id }
			end
		end
		if not slice then
			local sugar = if prize.kind == "sugar" then prize else prizes[1]
			slice = {
				kind = "sugar",
				chance = prize.chance,
				amount = neat(math.max(sugar.least :: number, perMinute * (sugar.minutes :: number))),
			}
		end
		table.insert(slices, slice :: Types.WheelSlice)
	end
	return slices
end

-- Which slice it stops on.
function Wheel.draw(slices: { Types.WheelSlice }, random: () -> number): number
	local slice = Pick.weighted(slices, function(s: Types.WheelSlice)
		return s.chance
	end, random())
	return table.find(slices, slice :: any) or 1
end
return Wheel
