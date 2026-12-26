--!strict
-- What a coin in the wishing well costs and what it brings. Read by both sides.
local Shared = script.Parent.Parent
local Config = require(Shared.Config.Well)
local Game = require(Shared.Config.Game)
local Types = require(Shared.Types)
local Economy = require(script.Parent.Economy)

local Well = {}

-- The restock the coins thrown now are for: the moment it comes.
function Well.round(now: number): number
	return (now // Game.SHOP_RESTOCK + 1) * Game.SHOP_RESTOCK
end

-- Coins this player threw for Sugar since the last restock.
function Well.thrown(data: Types.PlayerState, now: number): number
	return if data.well.round == Well.round(now) then data.well.thrown else 0
end

-- What the first coin costs. It is written down when that one is thrown, so that neither spending nor storing buildings
-- away makes the next ones cheaper.
function Well.base(data: Types.PlayerState, now: number): number
	if data.well.round == Well.round(now) and data.well.base > 0 then
		return data.well.base
	end
	local rule, hourly = Config.SUGAR, Economy.hourly(data, {})
	local fair = math.clamp(hourly * rule.hours, data.sugar * rule.purse[1], data.sugar * rule.purse[2])
	return math.ceil(math.max(rule.least, hourly * rule.floor, fair))
end

function Well.price(data: Types.PlayerState, now: number): number
	return math.ceil(Well.base(data, now) * Config.SUGAR.grows ^ Well.thrown(data, now))
end

-- By how much a restock is luckier with so many coins in the well: 1 = 100% more, twice the chance.
function Well.luck(coins: number): number
	return Config.LUCK.most * coins / (coins + Config.LUCK.coins)
end

return Well
