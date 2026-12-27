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
-- Kinds of which a better one is promised, and where the count of each stands in shop.since, beside the rarities
Stock.kinds = { "forager", "chamber", "barracks" }
local BETTER: { [string]: string } =
	{ forager = "better", chamber = "betterChamber", barracks = "betterBarracks" }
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

local function near(rarity: string, tier: number): number
	local gap = RANK[rarity] - tier
	return if gap > 0
		then Rarity.above[math.min(gap, #Rarity.above)]
		elseif gap < 0 then Rarity.below[math.min(-gap, #Rarity.below)]
		else 1
end

-- `boost` = what the wishing well adds: it comes on top, so it helps whoever has all the luck there is.
function Stock.weight(rarity: string, tier: number, luck: number, boost: number?): number
	local base, under = Rarity.shopWeight[rarity] or 0, tier - RANK[rarity]
	local level = Rarity.level
	if under > 0 then
		base *= level.below[math.min(under, #level.below)]
	elseif under == 0 then
		base *= level.own
	else
		base *= near(rarity, tier)
	end
	return if rarity == "Uncommon"
		then base
		else base * math.min(Rarity.luck.most, luck ^ Rarity.luck.power) * (1 + (boost or 0))
end

-- Chance that a restock brings a treasure of this rarity, before better ones and promises are looked at.
function Stock.chance(rarity: string, tier: number, luck: number, boost: number?): number
	local row = Rarity.treasure[rarity]
	if not row then
		return 0
	end
	local x = row[1] * near(rarity, tier) * luck
	return math.min(1, row[2] * x / (row[2] + x) * (1 + (boost or 0)))
end

-- The same after the better ones have taken their room, for all rarities of which something can be had (`there`).
function Stock.chances(
	there: (string) -> boolean,
	tier: number,
	luck: number,
	boost: number?
): { [string]: number }
	local out: { [string]: number } = {}
	local best: string?, others = nil, 0
	for rank = #Rarity.order, TREASURE, -1 do
		local rarity = Rarity.order[rank]
		if there(rarity) then
			out[rarity] = Stock.chance(rarity, tier, luck, boost)
			if best then
				others += out[rarity]
			else
				best = rarity
				out[rarity] = math.min(out[rarity], Rarity.together)
			end
		end
	end
	local room = if best then Rarity.together - out[best] else 0
	if others > room then
		for rarity in out do
			out[rarity] *= if rarity == best then 1 else room / others
		end
	end
	return out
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

-- Better foragers, chambers or barracks (`kind`) than the best of this colony that it can pay for, now or after a few
-- minutes of income.
function Stock.better(data: Types.PlayerState, kind: string): { Types.BuildingDef }
	local best = 0
	local function own(id: string)
		local def = Buildings.byId[id]
		best = if def and def.kind == kind then math.max(best, def.cost) else best
	end
	for _, b in data.buildings do
		own(b.id)
	end
	for id, count in data.inventory do
		if count > 0 then
			own(id)
		end
	end
	local means = data.sugar + Economy.hourly(data, {}) * Rarity.easy / 3600
	local out: { Types.BuildingDef } = {}
	for _, def in Buildings.list do
		if
			def.kind == kind
			and def.rarity ~= "Common"
			and def.cost > best
			and def.cost <= means
			and Stock.open(data, def)
		then
			table.insert(out, def)
		end
	end
	return out
end

-- Restocks until one of those is sure to come: 1 = with the next. nil while there is none, or one is in the shop.
function Stock.betterDue(data: Types.PlayerState, kind: string): number?
	local list = Stock.better(data, kind)
	for _, item in data.shop.items do
		if item.stock > 0 and table.find(list, Buildings.byId[item.id]) then
			return nil
		end
	end
	return if #list == 0
		then nil
		else math.max(
			1,
			Rarity.better[if data.prestige.level == 0 then 1 else 2] - (data.shop.since[BETTER[kind]] or 0)
		)
end

-- How far one restock brings a wish for this building: more, the closer the player is to paying for it. What it has
-- come already stays, also when the Sugar is spent on something else.
function Stock.wishPace(data: Types.PlayerState, def: Types.BuildingDef): number
	local pace = Rarity.wishPace
	local missing = def.cost / math.max(1, data.sugar + Economy.hourly(data, {}))
	local close = 1 - math.clamp(math.log(math.max(1, missing)) / math.log(pace.far), 0, 1)
	return 1 + (pace.most - 1) * close
end

-- Restocks until a wish for this building comes true, from nothing or after it has come `since`.
function Stock.wishLength(data: Types.PlayerState, def: Types.BuildingDef, since: number?): number
	local left = length(def.rarity, data.shop.tier) - (since or 0)
	return math.max(1, math.ceil(left / Stock.wishPace(data, def) - 1e-6))
end

-- The same for the building wished for.
function Stock.wishDue(data: Types.PlayerState): number?
	local def = if data.shop.wish then Buildings.byId[data.shop.wish] else nil
	if not def or not Stock.wishable(data, def) then
		return nil
	end
	return Stock.wishLength(data, def, data.shop.wishSince)
end

-- Commons are always there.
function Stock.wishable(data: Types.Profile, def: Types.BuildingDef): boolean
	return Rarity.sure[def.rarity] ~= nil and Stock.open(data, def)
end

-- Seconds until a promise `due` restocks away is kept, when the player stays.
function Stock.wait(data: Types.Profile, due: number, now: number): number
	return math.max(0, data.shop.restockAt - now) + (due - 1) * Game.SHOP_RESTOCK
end

-- Every Common, up to `slots` different finds, and at most one treasure unless promises fall due together.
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
	local soon = data.sugar + Economy.hourly(data, {}) / 6
	for _ = 1, slots do
		local rarity = Pick.weighted(Rarity.order, function(r)
			return if pools[r] and #pools[r] > 0 then Stock.weight(r, tier, luck, boost) else 0
		end, random())
		if not rarity then
			break
		end
		local pool = pools[rarity]
		local def = Pick.weighted(pool, function(def)
			return (if def.id == shop.wish then Rarity.wish else 1)
				* (if def.cost <= soon then Rarity.level.means else 1)
		end, random()) :: Types.BuildingDef
		table.remove(pool, table.find(pool, def) :: number)
		add(def)
	end

	-- The wish first: it may keep a promise of its rarity as well.
	local wishSince = shop.wishSince
	local wish = if shop.wish then Buildings.byId[shop.wish] else nil
	local wishDue = Stock.wishDue(data)
	if wish and wishDue and not here[wish.id] then
		wishSince += steps * Stock.wishPace(data, wish)
		if wishDue <= steps then
			add(wish)
		end
	end

	-- Then a better one of a kind, if there was none for too long.
	local waited: { [string]: number } = {}
	local function improve(kind: string)
		local better = Stock.better(data, kind)
		for _, def in better do
			if here[def.id] then
				return
			end
		end
		if #better == 0 then
			return
		end
		local count = (shop.since[BETTER[kind]] or 0) + steps
		if count >= Rarity.better[if data.prestige.level == 0 then 1 else 2] then
			add(better[1 + math.floor(random() * #better)] or better[#better])
		else
			waited[kind] = count
		end
	end
	improve("forager")

	-- What the dice bring, or what was promised if that is better.
	local find = 0
	if best < TREASURE then
		local chances = Stock.chances(function(rarity)
			return pools[rarity] ~= nil
		end, tier, luck, boost)
		local dice, sum = 1 - random(), 0
		for rank = #Rarity.order, TREASURE, -1 do
			sum += chances[Rarity.order[rank]] or 0
			if dice <= sum then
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

	-- Chambers and barracks last, and beside what the rarities promise: they take no treasure's place.
	local top = best
	improve("chamber")
	improve("barracks")
	-- a treasure may have been the better forager
	for _, def in Stock.better(data, "forager") do
		if here[def.id] then
			waited.forager = nil :: any
		end
	end

	if wish and here[wish.id] then
		wishSince = 0
	end
	local since: { [string]: number } = {}
	for kind, count in waited do
		since[BETTER[kind]] = count
	end
	for rank = top + 1, #Rarity.order do
		local rarity = Rarity.order[rank]
		if Stock.due(data, rarity) then
			since[rarity] = (shop.since[rarity] or 0) + steps
		end
	end
	return { items = items, since = since, wishSince = wishSince }
end
return Stock
