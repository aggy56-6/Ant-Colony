--!strict
-- The Market Log: shared prices that wander, and selling into them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Game = require(Shared.Config.Game)
local Materials = require(Shared.Config.Materials)
local Events = require(Shared.Config.Events)
local Economy = require(Shared.Logic.Economy)
local Format = require(Shared.Util.Format)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local MarketService = {}
local random = Random.new()
local base: { [string]: number } = {} -- prices before the event shift

local function publishPrices()
	local event = World.root.event.id
	local shift = if event and Events.byId[event] then Events.byId[event].marketShift else 0
	local prices: { [string]: number } = {}
	for id, price in base do
		prices[id] = math.round((price + shift) * 100) / 100
	end
	World.set({ "market", "prices" }, prices)
end

local function step()
	for id, price in base do
		local moved = price + (random:NextNumber() * 2 - 1) * Game.MARKET_STEP
		base[id] = math.clamp(moved, Game.MARKET_MIN, Game.MARKET_MAX)
	end
	World.set({ "market", "nextAt" }, Clock.now() + Game.MARKET_INTERVAL)
	publishPrices()
end

-- Whoever holds a colony's home mound skims HOME_TRIBUTE of its sales.
function MarketService.occupier(colony: Colony): Colony?
	local owner = World.root.territories["home_" .. colony.slot].owner
	return if owner and owner ~= colony.id then ColonyService.byId(owner) else nil
end

export type Sale = { total: number, tribute: number, items: { [string]: number }, auto: boolean }

local function sell(colony: Colony, ids: { string }, auto: boolean): Sale?
	local income = colony.data.derived.incomeMult
	local sale: Sale = { total = 0, tribute = 0, items = {}, auto = auto }
	for _, id in ids do
		local amount = colony.data.materials[id] or 0
		if amount > 0 and Materials.byId[id] then
			local value = Economy.saleValue(id, amount, World.root.market.prices[id], income)
			if value > 0 then
				colony:set({ "materials", id }, nil)
				sale.total += value
				sale.items[id] = amount
			end
		end
	end
	if sale.total == 0 then
		return nil
	end
	Bus.goodsChanged:Fire(colony)
	local occupier = MarketService.occupier(colony)
	if occupier then
		sale.tribute = math.floor(sale.total * Game.HOME_TRIBUTE)
		sale.total -= sale.tribute
		occupier:give("sugar", sale.tribute)
		occupier:effect("tribute", { from = colony.player.DisplayName, amount = sale.tribute })
	end
	colony:give("sugar", sale.total)
	Bus.metric:Fire(colony, "earn", sale.total)
	colony:effect("sale", sale)
	return sale
end

-- Auto Sell pass: settings.autoSellAt is the lowest price multiplier to sell at; 0 or missing means off.
function MarketService.autoSells(colony: Colony, material: string): boolean
	local threshold = colony.data.settings.autoSellAt
	return type(threshold) == "number"
		and threshold > 0
		and colony:pass("auto_sell")
		and (World.root.market.prices[material] or 0) >= threshold
end

-- ProductionService calls this after every haul, so that new goods are gone again in the same moment.
function MarketService.autoSell(colony: Colony)
	local ids: { string } = {}
	for id in colony.data.materials do
		if MarketService.autoSells(colony, id) then
			table.insert(ids, id)
		end
	end
	if #ids > 0 then
		sell(colony, ids, true)
	end
end

function MarketService.Init()
	for _, m in Materials.list do
		base[m.id] = 1
	end
	step()
end

function MarketService.Start()
	task.spawn(function()
		while true do
			task.wait(Game.MARKET_INTERVAL)
			step()
		end
	end)
	Bus.eventStarted:Connect(publishPrices)
	Bus.eventEnded:Connect(publishPrices)
	local function applyIncome(colony: Colony)
		colony:derive("incomeMult", colony:stat("income") * colony:stat("sell.price"))
	end
	Bus.joined:Connect(applyIncome)
	Bus.modifiers:Connect(applyIncome)

	ColonyService.handle("Sell", function(colony, id: string?)
		local ids: { string } = {}
		if id then
			if not Materials.byId[id] then
				return false, "Nobody buys that"
			end
			ids[1] = id
		else
			for material in colony.data.materials do
				table.insert(ids, material)
			end
		end
		local sale = sell(colony, ids, false)
		if not sale then
			return false, "Nothing to sell"
		end
		if sale.tribute > 0 then
			colony:toast(
				"bad",
				`The colony on your mound took {Format.short(sale.tribute)} Sugar. Win your mound back!`
			)
		end
		return true, sale
	end)
end
return MarketService
