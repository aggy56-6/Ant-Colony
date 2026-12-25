--!strict
-- What a restock puts on the shelves: every Common, some finds up to Epic, and now and then a single treasure. Treasures
-- stay rare for everybody; the player's tier and luck only lean on the odds. So that waiting never becomes hopeless,
-- every rarity up to the next tier is promised within a number of restocks, and a wish names one building that has its
-- own promise. Counts are saved and move once per restock, and there is one restock in each
-- Game.SHOP_RESTOCK of the clock, so leaving and joining again gains nothing.
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Rarity = require(Shared.Config.Rarity)
local Economy = require(script.Parent.Economy)
local Pick = require(script.Parent.Pick)

local Stock = {}
export type Restock = {
	items: { Types.ShopItem },
	since: { [string]: number },
	wishSince: number,
}

local RANK: { [string]: number } = {}
for i, rarity in Rarity.order do
	RANK[rarity] = i
end
local TREASURE = RANK.Legendary -- this and better come one at a time
local cheapest: { [string]: number } = {} -- Sugar for the cheapest forager of a rarity
for _, def in Buildings.list do
	if def.kind == "forager" and def.shop then
		cheapest[def.rarity] = math.min(cheapest[def.rarity] or math.huge, def.cost)
	end
end

-- Can this player get it at all?
function Stock.open(data: Types.Profile, def: Types.BuildingDef): boolean
	return def.shop and Economy.unlocked(data, def) and Economy.room(data, def) > 0
end

-- The rarity of the best forager they ever had, as long as an hour's earnings would pay for one: a gift alone must not
-- take the cheap things off a beginner's shelves. Also a better one that they can easily pay for, or the shop would keep
-- a player back who was unlucky once.
function Stock.tier(data: Types.PlayerState): number
	local owned = 1
	for id in data.index do
		local def = Buildings.byId[id]
		if def and def.kind == "forager" then
			owned = math.max(owned, RANK[def.rarity])
		end
	end
	local tier, hourly = data.shop.tier, Economy.hourly(data, {})
	for rank = tier + 1, #Rarity.order do
		local cost = cheapest[Rarity.order[rank]]
		if cost <= hourly * (if rank <= owned then 1 else Rarity.easy / 3600) then
			tier = rank
		end
	end
	return tier
end

-- Every bit of luck helps, but less and less, or a few prestiges would fill the shelves with treasures.
-- `boost` = what the wishing well adds: it comes on top, so it helps whoever has all the luck there is.
local function lean(rarity: string, tier: number, luck: number, boost: number?): number
	local gap = RANK[rarity] - tier
	local near = if gap > 0
		then Rarity.above[math.min(gap, #Rarity.above)]
		elseif gap < 0 then Rarity.below[math.min(-gap, #Rarity.below)]
		else 1
	return near * math.min(Rarity.luck.most, luck ^ Rarity.luck.power) * (1 + (boost or 0))
end

function Stock.weight(rarity: string, tier: number, luck: number, boost: number?): number
	local base = Rarity.shopWeight[rarity] or 0
	return if rarity == "Uncommon" then base else base * lean(rarity, tier, luck, boost)
end

-- Chance that a restock brings a treasure of this rarity, before better ones and promises are looked at.
function Stock.chance(rarity: string, tier: number, luck: number, boost: number?): number
	return math.min(1, (Rarity.treasure[rarity] or 0) * lean(rarity, tier, luck, boost))
end

local function length(rarity: string, tier: number): number
	return Rarity.sure[rarity][if RANK[rarity] <= tier then 2 else 1]
end

-- Restocks until one of this rarity or better is sure to come: 1 = with the next. nil when nothing is promised, because
-- it is too far off or because nothing of it can be had yet.
function Stock.due(data: Types.Profile, rarity: string): number?
	local tier = data.shop.tier
	if not Rarity.sure[rarity] or RANK[rarity] > tier + 1 then
		return nil
	end
	for _, def in Buildings.list do
		if def.rarity == rarity and Stock.open(data, def) then
			return math.max(1, length(rarity, tier) - (data.shop.since[rarity] or 0))
		end
	end
	return nil
end

-- The same for the building wished for.
function Stock.wishDue(data: Types.Profile): number?
	local def = if data.shop.wish then Buildings.byId[data.shop.wish] else nil
	if not def or not Stock.wishable(data, def) then
		return nil
	end
	return math.max(1, length(def.rarity, data.shop.tier) - data.shop.wishSince)
end

-- Commons are always there.
function Stock.wishable(data: Types.Profile, def: Types.BuildingDef): boolean
	return Rarity.sure[def.rarity] ~= nil and Stock.open(data, def)
end

-- Seconds until a promise `due` restocks away is kept, when the player stays.
function Stock.wait(data: Types.Profile, due: number, now: number): number
	return math.max(0, data.shop.restockAt - now) + (due - 1) * Game.SHOP_RESTOCK
end

-- Every Common, up to `slots` different finds, and at most one treasure unless a wish and a promise fall due together.
-- `steps` is how far this restock brings the promises; `random` returns 0..1, and 0 is the worst of luck. Changes nothing
-- in `data`.
function Stock.restock(
	data: Types.PlayerState,
	luck: number,
	slots: number,
	steps: number,
	random: () -> number,
	boost: number?
): Restock
	local shop = data.shop
	local tier = shop.tier
	local pools: { [string]: { Types.BuildingDef } } = {}
	local items: { Types.ShopItem } = {}
	local here: { [string]: boolean } = {}
	local best = 1
	local function add(def: Types.BuildingDef)
		local range = Rarity.stock[def.rarity]
		local stock = range[1] + math.floor(random() * (range[2] - range[1] + 1))
		table.insert(items, { id = def.id, stock = math.min(stock, Economy.room(data, def)) })
		here[def.id] = true
		best = math.max(best, RANK[def.rarity])
	end
	for _, def in Buildings.list do
		if Stock.open(data, def) then
			if def.rarity == "Common" then
				add(def)
			else
				pools[def.rarity] = pools[def.rarity] or {}
				table.insert(pools[def.rarity], def)
			end
		end
	end
	for _ = 1, slots do
		local rarity = Pick.weighted(Rarity.order, function(r)
			return if pools[r] and #pools[r] > 0 then Stock.weight(r, tier, luck, boost) else 0
		end, random())
		if not rarity then
			break
		end
		local pool = pools[rarity]
		local def = Pick.weighted(pool, function(def)
			return if def.id == shop.wish then Rarity.wish else 1
		end, random()) :: Types.BuildingDef
		table.remove(pool, table.find(pool, def) :: number)
		add(def)
	end

	-- The wish first: it may keep a promise of its rarity as well.
	local wishSince = shop.wishSince
	local wish = if shop.wish then Buildings.byId[shop.wish] else nil
	local wishDue = Stock.wishDue(data)
	if wish and wishDue and not here[wish.id] then
		wishSince += steps
		if wishDue <= steps then
			add(wish)
		end
	end

	-- What the dice bring, or what was promised if that is better.
	local find = 0
	if best < TREASURE then
		for rank = #Rarity.order, TREASURE, -1 do
			local rarity = Rarity.order[rank]
			if 1 - random() <= Stock.chance(rarity, tier, luck, boost) and pools[rarity] then
				find = rank
				break
			end
		end
	end
	for rank = #Rarity.order, math.max(find, best) + 1, -1 do
		local due = Stock.due(data, Rarity.order[rank])
		if due and due <= steps then
			find = rank
			break
		end
	end
	if find > 0 then
		local rarity, means = Rarity.order[find], data.sugar + Economy.hourly(data, {})
		if wish and wishDue and wish.rarity == rarity then
			add(wish)
		else
			add(Pick.weighted(pools[rarity], function(def)
				return (if def.kind == "forager" then Rarity.forager else 1)
					* (if data.index[def.id] then 1 else Rarity.fresh)
					* (if def.cost <= means then Rarity.inReach else 1)
			end, random()) :: Types.BuildingDef)
		end
	end

	if wish and here[wish.id] then
		wishSince = 0
	end
	local since: { [string]: number } = {}
	for rank = best + 1, #Rarity.order do
		local rarity = Rarity.order[rank]
		if Stock.due(data, rarity) then
			since[rarity] = (shop.since[rarity] or 0) + steps
		end
	end
	return { items = items, since = since, wishSince = wishSince }
end
return Stock
