--!strict
-- Prices, ownership rules and odds shared by the server and the shop screens.
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Buildings = require(Shared.Config.Buildings)
local Materials = require(Shared.Config.Materials)
local Rarity = require(Shared.Config.Rarity)
local Pick = require(script.Parent.Pick)
local Production = require(script.Parent.Production)

local Economy = {}

-- Sugar for a sale, before an occupier's tribute. `income` is derived.incomeMult.
function Economy.saleValue(material: string, amount: number, marketMult: number, income: number): number
	return math.floor(Materials.byId[material].price * amount * marketMult * income + 1e-6)
end

-- Goods in a store or a granary, all materials together.
function Economy.held(goods: { [string]: number }): number
	local total = 0
	for _, amount in goods do
		total += amount
	end
	return total
end

-- Most a colony has of one material: carried, in foragers and in granaries together. `carry` is derived.carry. Goods no
-- forager here makes, such as those an ally sends, get as much room as the best of the others.
function Economy.limit(carry: { [string]: number }, material: string): number
	local own = carry[material]
	if own then
		return own
	end
	local best = Game.CARRY_LOOSE
	for _, n in carry do
		best = math.max(best, n)
	end
	return best
end

-- What crafting can use: the goods carried and those in granaries.
function Economy.owned(data: Types.PlayerState, material: string): number
	local total = data.materials[material] or 0
	for _, b in data.buildings do
		total += if b.goods then b.goods[material] or 0 else 0
	end
	return total
end

-- Its materials, the most precious first.
function Economy.dearest(goods: { [string]: number }): { string }
	local ids: { string } = {}
	for id in goods do
		table.insert(ids, id)
	end
	local function price(id: string): number
		return if Materials.byId[id] then Materials.byId[id].price else 0
	end
	table.sort(ids, function(a, b)
		return if price(a) == price(b) then a < b else price(a) > price(b)
	end)
	return ids
end

-- Sugar an hour from everything the staffed foragers bring in, at the given prices.
function Economy.hourly(data: Types.PlayerState, prices: { [string]: number }): number
	local total = 0
	for uid, output in data.derived.output do
		local b = data.buildings[uid]
		local def = if b then Buildings.byId[b.id] else nil
		if def and def.material then
			total += output.rate * 3600 * Materials.byId[def.material].price * (prices[def.material] or 1)
		end
	end
	return total * data.derived.incomeMult
end

-- What all goods waiting in foragers and granaries would sell for at normal prices, by this colony's own bonuses.
function Economy.waitingWorth(data: Types.PlayerState, now: number): number
	local total = 0
	for material, n in Production.waiting(data.buildings, data.derived.output, now) do
		total += Economy.saleValue(material, n, 1, data.derived.incomeMult)
	end
	return total
end

-- Sugar in a Robux pack: a share of what this colony earns at normal prices, so it stays useful, but never below its floor.
function Economy.packSugar(data: Types.PlayerState, floor: number?, hours: number?): number
	return math.max(floor or 0, math.floor(Economy.hourly(data, {}) * (hours or 0)))
end

function Economy.sellBack(def: Types.BuildingDef): (number, number) -- sugar, amber
	return math.floor(def.cost * Game.SELL_BACK), math.floor((def.amber or 0) * Game.SELL_BACK)
end

function Economy.placed(data: Types.Profile, id: string): number
	local n = 0
	for _, b in data.buildings do
		if b.id == id then
			n += 1
		end
	end
	return n
end

-- Sugar for the next `count` copies.
function Economy.price(data: Types.Profile, def: Types.BuildingDef, count: number?): number
	local n, dearer = count or 1, def.dearer
	if not dearer then
		return def.cost * n
	end
	local each = def.cost * dearer ^ (Economy.placed(data, def.id) + (data.inventory[def.id] or 0))
	local total = 0
	for _ = 1, n do
		total += each
		each *= dearer
	end
	return total
end

-- Copies a colony may still get before the building's limit, counting its inventory.
function Economy.room(data: Types.Profile, def: Types.BuildingDef): number
	if not def.limit then
		return math.huge
	end
	return math.max(0, def.limit - Economy.placed(data, def.id) - (data.inventory[def.id] or 0))
end

function Economy.unlocked(data: Types.Profile, def: Types.BuildingDef): boolean
	return def.requires == nil or data.research.done[def.requires] == true
end

-- How many of a kind the player has, standing or in the Stash; for barracks how many soldiers those keep.
function Economy.has(data: Types.Profile, kind: string): number
	local n = 0
	local function add(id: string, count: number)
		local def = Buildings.byId[id]
		if def and def.kind == kind then
			n += count * (if kind == "barracks" then def.squad or 1 else 1)
		end
	end
	for _, b in data.buildings do
		add(b.id, 1)
	end
	for id, count in data.inventory do
		add(id, count)
	end
	return n
end

-- The cheapest building of a kind that is on the shelf and can be paid for right now.
function Economy.cheapest(data: Types.Profile, kind: string): Types.BuildingDef?
	local best: Types.BuildingDef? = nil
	for _, item in data.shop.items do
		local def = Buildings.byId[item.id]
		if
			def
			and def.kind == kind
			and item.stock > 0
			and def.cost <= data.sugar
			and Economy.unlocked(data, def)
			and Economy.room(data, def) > 0
			and (not best or def.cost < best.cost)
		then
			best = def
		end
	end
	return best
end

-- Uncommon is the floor of a rotating slot, so luck lifts everything above it.
function Economy.shopWeight(rarity: string, luck: number): number
	local weight = Rarity.shopWeight[rarity] or 0
	return if rarity == "Uncommon" then weight else weight * luck
end

-- Today's shop with every unlocked building in stock as well.
function Economy.fullShelves(data: Types.Profile): { Types.ShopItem }
	local items = table.clone(data.shop.items)
	for _, def in Buildings.list do
		if def.shop and Economy.unlocked(data, def) then
			local stock = math.min(Rarity.stock[def.rarity][2], Economy.room(data, def))
			local found = false
			for i, item in items do
				if item.id == def.id then
					found = true
					items[i] = { id = item.id, stock = math.max(item.stock, stock) }
				end
			end
			if not found and stock > 0 then
				table.insert(items, { id = def.id, stock = stock })
			end
		end
	end
	return items
end

-- A fresh shop: every unlocked Common, then up to `slots` different rarer items. `random` returns 0..1.
function Economy.rollShop(
	data: Types.Profile,
	luck: number,
	slots: number,
	random: () -> number
): { Types.ShopItem }
	local pools: { [string]: { Types.BuildingDef } } = {}
	local items: { Types.ShopItem } = {}
	local function add(def: Types.BuildingDef)
		local range = Rarity.stock[def.rarity]
		local stock = range[1] + math.floor(random() * (range[2] - range[1] + 1))
		table.insert(items, { id = def.id, stock = math.min(stock, Economy.room(data, def)) })
	end
	for _, def in Buildings.list do
		if def.shop and Economy.unlocked(data, def) and Economy.room(data, def) > 0 then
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
			return if pools[r] and #pools[r] > 0 then Economy.shopWeight(r, luck) else 0
		end, random())
		if not rarity then
			break
		end
		local pool = pools[rarity]
		add(table.remove(pool, math.min(#pool, 1 + math.floor(random() * #pool))) :: Types.BuildingDef)
	end
	return items
end
return Economy
