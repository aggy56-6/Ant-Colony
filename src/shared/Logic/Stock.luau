--!strict
-- What a restock puts on the shelves. Waiting must never be the game, so three things work together: the shelves follow
-- the player's tier, every rarity up to the next tier is promised within a number of restocks, and a wish names one
-- building that has its own promise. Counts are saved and move once per restock, and there is one restock in each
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

function Stock.weight(rarity: string, tier: number, luck: number): number
	local rank, base = RANK[rarity], Rarity.shopWeight[rarity]
	if base == 0 then
		return 0
	elseif rank < tier then
		return Rarity.fade[math.min(tier - rank, #Rarity.fade)]
	end
	local climb = Rarity.climb[math.min(rank - tier + 1, #Rarity.climb)]
	return math.max(base, climb * (Rarity.scarce[rarity] or 1)) * (if rarity == "Uncommon" then 1 else luck)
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

-- Every Common, then up to `slots` different finds, then whatever was promised and has not come by itself. `steps` is how
-- far this restock brings the promises; `random` returns 0..1. Changes nothing in `data`.
function Stock.restock(
	data: Types.PlayerState,
	luck: number,
	slots: number,
	steps: number,
	random: () -> number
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
		if RANK[def.rarity] < tier then
			stock *= Rarity.pile
		end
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
			return if pools[r] and #pools[r] > 0 then Stock.weight(r, tier, luck) else 0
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
	if wish and here[wish.id] then
		wishSince = 0
	elseif wishDue then
		wishSince += steps
		if wishDue <= steps then
			add(wish :: Types.BuildingDef)
			wishSince = 0
		end
	end
	local means = data.sugar + Economy.hourly(data, {})
	local since: { [string]: number } = {}
	for rank = #Rarity.order, 1, -1 do -- the best first: it keeps the promises below it
		local rarity = Rarity.order[rank]
		local due = Stock.due(data, rarity)
		if best >= rank or not due then
			continue
		elseif due > steps then
			since[rarity] = (shop.since[rarity] or 0) + steps
		elseif wish and wishDue and wish.rarity == rarity then
			add(wish)
			wishSince = 0
		else
			add(Pick.weighted(pools[rarity], function(def)
				return (if data.index[def.id] then 1 else Rarity.fresh)
					* (if def.cost <= means then Rarity.inReach else 1)
			end, random()) :: Types.BuildingDef)
		end
	end
	return { items = items, since = since, wishSince = wishSince }
end
return Stock
