--!strict
-- Hourly quests, and Bus.feat: the counters behind them without what could be repeated for ever.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Hourly = require(Shared.Config.Hourly)
local Materials = require(Shared.Config.Materials)
local Research = require(Shared.Config.Research)
local Economy = require(Shared.Logic.Economy)
local Production = require(Shared.Logic.Production)
local Protection = require(Shared.Logic.Protection)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
local ProductionService = require(script.Parent.ProductionService)
type Colony = ColonyService.Colony

local TUTORIAL_DONE = 100 -- value of the "tutorial" setting once it is over
local LEARN_WITHIN = 900 -- seconds an instinct may take to be asked for

local HourlyService = {}
-- Caught up with the time away. What that brings in happens while loading and counts for nothing here.
local open: { [Colony]: boolean } = {}
local owed: { [Colony]: string } = {} -- news from before the client was ready
local lastPlace: { [string]: string } = {} -- colony id -> territory it took last

function HourlyService.learning(colony: Colony): boolean
	return (tonumber(colony.data.settings.tutorial) or 0) < TUTORIAL_DONE
end

---------------------------------------------------------------- what to ask for

local function learnable(colony: Colony, income: number): boolean
	local data = colony.data
	local running = 0
	for _ in data.research.active do
		running += 1
	end
	if running >= math.floor(colony:stat("research.slots")) then
		return false
	end
	for _, def in Research.list do
		local ready = not data.research.done[def.id]
			and not data.research.active[def.id]
			and def.time / colony:stat("research.speed") <= LEARN_WITHIN
			and def.cost <= math.max(data.sugar, income / 4)
		for _, id in def.requires do
			ready = ready and data.research.done[id] == true
		end
		if ready then
			return true
		end
	end
	return false
end

local function stageOf(colony: Colony): Hourly.Stage
	local data = colony.data
	local prices = World.root.market.prices
	local now = Clock.now()
	local rate: { [string]: number }, waiting: { [string]: number } = {}, {}
	for uid, b in data.buildings do
		local def = Buildings.byId[b.id]
		local output = data.derived.output[uid]
		if def and def.material and output then
			rate[def.material] = (rate[def.material] or 0) + output.rate * Hourly.SECONDS
			waiting[def.material] = (waiting[def.material] or 0) + Production.stored(b, output, now)
		end
		for material, n in b.goods or {} :: { [string]: number } do
			waiting[material] = (waiting[material] or 0) + n
		end
	end
	local stage: Hourly.Stage = {
		income = Economy.hourly(data, prices),
		worth = 0,
		goods = 0,
		waiting = 0,
		best = nil,
		bestGoods = 0,
		bestWaiting = 0,
		soldiers = data.derived.soldiers,
		room = data.derived.conquerCap - data.derived.conquered,
		learnable = false,
	}
	local kinds = 0
	for _, material in Materials.list do -- cheapest first
		local id = material.id
		local made, lying = rate[id] or 0, waiting[id] or 0
		stage.goods += made
		stage.waiting += lying
		stage.worth += Economy.saleValue(
			id,
			lying + (data.materials[id] or 0),
			prices[id] or 1,
			data.derived.incomeMult
		)
		if made > 0 then
			kinds += 1
			stage.best, stage.bestGoods, stage.bestWaiting = id, made, lying
		end
	end
	if kinds < 2 then
		stage.best = nil
	end
	stage.learnable = learnable(colony, stage.income)
	return stage
end

---------------------------------------------------------------- paying

local function gain(colony: Colony, amber: number): number
	return math.floor(amber * colony:stat("amber.gain"))
end

local function pay(colony: Colony, slot: Types.HourlySlot): number
	local def = Hourly.byId[slot.id]
	local amber = if def then gain(colony, def.amber) else 0
	slot.claimed = true
	colony:touch({ "hourly" })
	colony:give("amber", amber)
	Bus.metric:Fire(colony, "hourly", 1)
	return amber
end

local function payBonus(colony: Colony): number
	local amber = gain(colony, Hourly.BONUS)
	colony:set({ "hourly", "bonus" }, true)
	colony:give("amber", amber)
	return amber
end

---------------------------------------------------------------- the clock

-- Starts a new hour when there is one. Finished quests nobody claimed are paid rather than lost.
local function turn(colony: Colony, joining: boolean)
	local hourly = colony.data.hourly
	local hour = Hourly.hour(Clock.now())
	if hourly.hour >= hour then
		return
	end
	local amber = 0
	for _, slot in hourly.slots do
		if not slot.claimed and Hourly.done(slot) then
			amber += pay(colony, slot)
		end
	end
	if not hourly.bonus and Hourly.allDone(hourly.slots) then
		amber += payBonus(colony)
	end
	colony:set(
		{ "hourly" },
		{ hour = hour, slots = Hourly.pick(hour, stageOf(colony)), bonus = false, captured = {}, duels = 0 }
	)
	if joining then
		if amber > 0 and not HourlyService.learning(colony) then
			ProductionService.away(colony).quests = amber -- the welcome window tells
		elseif amber > 0 then
			owed[colony] = `Your last hourly quests paid {amber} Amber`
		end
	elseif amber > 0 then
		colony:toast("reward", `Your last hourly quests paid {amber} Amber. New ones are here!`)
	elseif not HourlyService.learning(colony) then
		colony:toast("info", "New hourly quests are here!")
	end
end

---------------------------------------------------------------- counting

local function feat(colony: Colony, metric: string, amount: number, arg: string?)
	Bus.feat:Fire(colony, metric, amount, arg)
	for i, slot in colony.data.hourly.slots do
		local def = Hourly.byId[slot.id]
		if
			def
			and def.metric == metric
			and (slot.arg == nil or slot.arg == arg)
			and not Hourly.done(slot)
		then
			colony:set({ "hourly", "slots", i, "progress" }, math.min(slot.target, slot.progress + amount))
			if Hourly.done(slot) then
				colony:toast("reward", `Hourly quest finished! Claim {gain(colony, def.amber)} Amber`)
			end
		end
	end
end

local function counts(colony: Colony): boolean
	if not open[colony] then
		return false
	end
	turn(colony, false) -- what happens after the hour belongs to the new one
	return true
end

local function onMetric(colony: Colony, metric: string, amount: number, arg: string?)
	-- kills come from unitKilled, which knows whose soldier it was; "hourly" is fired while an hour turns
	if metric == "build" or metric == "kill" or metric == "hourly" or not counts(colony) then
		return
	elseif metric == "capture" then
		local place = lastPlace[colony.id]
		if not place or colony.data.hourly.captured[place] then
			return
		end
		colony:set({ "hourly", "captured", place }, true)
	end
	feat(colony, metric, amount, arg)
end

local function onKill(colony: Colony, victim: string)
	if not counts(colony) then
		return
	end
	local rival = ColonyService.byId(victim)
	if rival and Protection.on(rival.data) then
		return
	elseif rival then
		local duels = colony.data.hourly.duels
		if duels >= Hourly.DUELS then
			return
		end
		colony:set({ "hourly", "duels" }, duels + 1)
	end
	feat(colony, "kill", 1)
end

function HourlyService.Start()
	Bus.metric:Connect(onMetric)
	Bus.unitKilled:Connect(onKill)
	Bus.territoryChanged:Connect(function(id: string, owner: string?)
		if owner and ColonyService.byId(owner) then
			lastPlace[owner] = id
		end
	end)
	Bus.joined:Connect(function(colony: Colony)
		-- Queued after the catch-up of BuildingService and ProductionService.
		task.defer(function()
			if ColonyService.get(colony.player) == colony then
				turn(colony, true)
				open[colony] = true
			end
		end)
	end)
	Bus.ready:Connect(function(colony: Colony)
		task.defer(function() -- a client can be ready before that
			local text = owed[colony]
			owed[colony] = nil
			if text then
				colony:toast("reward", text)
			end
		end)
	end)
	Bus.leaving:Connect(function(colony: Colony)
		open[colony], owed[colony], lastPlace[colony.id] = nil, nil, nil
	end)
	Every(1, function(colony)
		if open[colony] then
			turn(colony, false)
		end
	end)

	ColonyService.handle("ClaimHourly", function(colony, index)
		local slot = colony.data.hourly.slots[index]
		if not slot then
			return false, "No such quest"
		elseif slot.claimed then
			return false, "Already claimed"
		elseif not Hourly.done(slot) then
			return false, "Not finished yet"
		end
		return true, { amber = pay(colony, slot) }
	end)
	ColonyService.handle("ClaimHourlyBonus", function(colony)
		local hourly = colony.data.hourly
		if hourly.bonus then
			return false, "Already claimed"
		elseif not Hourly.allDone(hourly.slots) then
			return false, "Finish all of them first"
		end
		return true, { amber = payBonus(colony) }
	end)
end
return HourlyService
