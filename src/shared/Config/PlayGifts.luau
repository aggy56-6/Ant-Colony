--!strict
-- Gifts for the minutes played today: a row that starts anew each day (UTC). Both sides read this: the client to show
-- what waits, the server to hand it over. The first ones come fast, because most people play half an hour.
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local Economy = require(Shared.Logic.Economy)
local Stock = require(Shared.Logic.Stock)
local Buildings = require(script.Parent.Buildings)
local Rarity = require(script.Parent.Rarity)

-- A forager by the player's shop tier: `above` it, but at least `least` and at most `most`. Whoever is past `most`
-- gets one of their own tier, never better than TOP.
export type Pick = { above: number, least: string, most: string }
export type Gift = {
	at: number, -- minutes played today
	minutes: number?, -- of the colony's own income
	least: number?, -- Sugar, whatever it earns
	amber: number?,
	forager: Pick?,
	boosts: { [string]: number }?, -- key from Config/Shop.boosts -> seconds
	egg: string?, -- for somebody who never had a queen; everybody else gets `amber`
}
-- What is inside for this player, right now
export type Haul = {
	sugar: number?,
	amber: number?,
	buildings: { [string]: number }?,
	boosts: { [string]: number }?,
	eggs: { [string]: number }?,
}

local TOP = "Legendary"
local list: { Gift } = {
	{ at = 3, minutes = 3, least = 500 },
	{ at = 8, amber = 10 },
	{ at = 15, forager = { above = 0, least = "Uncommon", most = "Epic" } },
	{ at = 25, boosts = { sugar = 600 }, amber = 10 },
	{ at = 40, forager = { above = 1, least = "Rare", most = "Epic" } },
	{ at = 60, egg = "silver", amber = 25 },
	{ at = 90, minutes = 15, least = 40000, amber = 15 },
	{ at = 120, forager = { above = 1, least = "Epic", most = "Legendary" }, amber = 20 },
}
local PlayGifts = {
	list = list,
	TICK = 5, -- seconds between counts
	NOTHING = "-", -- stands in `claimed` for a gift with neither a building nor an egg
}

function PlayGifts.today(now: number): number
	return now // 86400
end

function PlayGifts.key(index: number): string
	return tostring(index)
end

function PlayGifts.claimed(data: Types.Profile, index: number): boolean
	return data.playGifts.claimed[PlayGifts.key(index)] ~= nil
end

-- Reached and not opened yet
function PlayGifts.ready(data: Types.Profile, index: number): boolean
	local gift = list[index]
	return gift ~= nil and data.playGifts.seconds >= gift.at * 60 and not PlayGifts.claimed(data, index)
end

-- The one to open next, or the next to wait for; nil once all are opened.
function PlayGifts.next(data: Types.Profile): number?
	for index in list do
		if not PlayGifts.claimed(data, index) then
			return index
		end
	end
	return nil
end

local function rank(rarity: string): number
	return table.find(Rarity.order, rarity) :: number
end

-- The rarity it has for this player, before looking whether there is any.
function PlayGifts.rarity(pick: Pick, tier: number): string
	local most = rank(pick.most)
	return Rarity.order[if tier > most
		then math.min(tier, rank(TOP))
		else math.clamp(tier + pick.above, rank(pick.least), most)]
end

-- The same for the whole day, unless the player learns or outgrows something: what the picture shows is what comes.
local function forager(data: Types.Profile, index: number, pick: Pick): string?
	local taken: { [string]: boolean } = {}
	for _, id in data.playGifts.claimed do
		taken[id] = true
	end
	for at = rank(PlayGifts.rarity(pick, data.shop.tier)), 2, -1 do
		local pool: { string } = {}
		for _, def in Buildings.list do
			if
				def.kind == "forager"
				and def.rarity == Rarity.order[at]
				and not taken[def.id]
				and Stock.open(data, def)
			then
				table.insert(pool, def.id)
			end
		end
		if #pool > 0 then
			return pool[(data.playGifts.day + index) % #pool + 1]
		end
	end
	return nil
end

function PlayGifts.haul(data: Types.PlayerState, index: number, prices: { [string]: number }): Haul
	local gift = list[index]
	local haul: Haul = { amber = gift.amber, boosts = gift.boosts }
	if gift.minutes then
		haul.sugar = math.floor(math.max(gift.least or 0, Economy.hourly(data, prices) / 60 * gift.minutes))
	end
	if gift.forager then
		local id = forager(data, index, gift.forager)
		if id then
			haul.buildings = { [id] = 1 }
		else
			haul.amber = (haul.amber or 0) + 15
		end
	end
	if gift.egg and next(data.queens.met) == nil and next(data.eggs) == nil then
		haul.eggs, haul.amber = { [gift.egg] = 1 }, nil
	end
	return haul
end

return PlayGifts
