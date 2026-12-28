--!strict
-- Workers, forager output, granary hauling, Amber Seeps and mutations. Output rates live in derived.output;
-- a building's stored/lastTick are only rewritten when its rate changes, it is emptied or it goes on after a stop.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Buildings = require(Shared.Config.Buildings)
local Mutations = require(Shared.Config.Mutations)
local Rarity = require(Shared.Config.Rarity)
local Economy = require(Shared.Logic.Economy)
local Production = require(Shared.Logic.Production)
local Pick = require(Shared.Logic.Pick)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
local BuildingService = require(script.Parent.BuildingService)
local MarketService = require(script.Parent.MarketService)
type Colony = ColonyService.Colony

local ProductionService = {}
local random = Random.new()
-- Present once the offline catch-up has run; until then outputs must not be touched.
-- `haulers`: the granaries that reach each forager, in the order they were placed.
local open: { [Colony]: { haulers: { [string]: { string } } } } = {}
local away: { [Colony]: Types.Away } = {} -- until the catch-up has run

-- Services that finish things while the player is away add to this when the colony joins.
function ProductionService.away(colony: Colony): Types.Away
	local summary = away[colony]
	if not summary then
		summary = {
			seconds = Clock.now() - colony.data.lastSeen,
			goods = {},
			sugar = 0,
			built = {},
			starting = 0,
			research = {},
			amber = 0,
			quests = 0,
			full = false,
		}
		away[colony] = summary
	end
	return summary
end

local function computeOutputs(colony: Colony): { [string]: Types.Output }
	local data = colony.data
	local housed, eligible = Production.housed(data.buildings, colony:stat("workers.mult"))
	local bonus = colony:stat("workers.bonus")
	local cap = math.floor(colony:stat("workers.cap") + bonus)
	local workers = math.min(cap, math.floor(housed + bonus))
	local outputs = Production.outputs(
		data.buildings,
		workers,
		math.floor(eligible * math.min(1, colony:stat("majors.chance")) + 1e-6),
		{
			rate = colony:stat("forage.rate"),
			flat = colony:stat("forage.flat"),
		}
	)
	local jobs, employed = 0, 0
	for _, o in outputs do
		jobs += o.jobs
		employed += o.crew
	end
	if not colony.wild then -- nobody looks at a wild colony's counters
		colony:derive("workers", workers)
		colony:derive("workerCap", cap)
		colony:derive("workerMult", colony:stat("workers.mult"))
		colony:derive("jobs", jobs)
		colony:derive("employed", employed)
	end
	return outputs
end

-- Everyone in the yard sees who is at work.
local function showCrew(colony: Colony, uid: string, crew: number?)
	local plot = World.root.plots[colony.slot]
	local shown = plot and plot.buildings[uid]
	if shown and shown.crew ~= crew then
		World.set({ "plots", colony.slot, "buildings", uid, "crew" }, crew)
	end
end

local function setOutput(colony: Colony, uid: string, output: Types.Output?)
	colony.data.derived.output[uid] = output :: any
	colony:touch({ "derived", "output", uid })
	showCrew(colony, uid, if output then output.crew else nil)
end

local function updateReach(colony: Colony)
	local buildings = colony.data.buildings
	local granaries: { string } = {}
	for uid, b in buildings do
		if b.built and Buildings.get(b.id).tag == "storage" then
			table.insert(granaries, uid)
		end
	end
	table.sort(granaries, function(a, b)
		return (tonumber(a) :: number) < (tonumber(b) :: number)
	end)
	local haulers: { [string]: { string } } = {}
	for uid in colony.data.derived.output do
		for _, g in granaries do
			if Production.inReach(buildings[g], buildings[uid]) then
				haulers[uid] = haulers[uid] or {}
				table.insert(haulers[uid], g)
			end
		end
	end
	open[colony].haulers = haulers
end

-- Tells every forager where to stop, so that all goods of its kind together reach the colony's limit and not one more.
-- Collecting and hauling only move goods about, so they need none of this. What did not change is not written again.
-- `anew` shares the room out again although it is the same as before: somebody else is at work, or at another speed.
-- `extra` is times the limit, for the time away: nobody has been told where to stop yet, and lastTick is when they began.
local function settle(colony: Colony, anew: boolean?, extra: number?)
	local data, now = colony.data, Clock.now()
	local outputs = data.derived.output
	local waiting = Production.waiting(data.buildings, outputs, now)
	type Group = { uids: { string }, stored: { number }, rates: { number }, whole: number, caps: number }
	local groups: { [string]: Group } = {}
	for uid, output in outputs do
		if output.rate > 0 then
			local b = data.buildings[uid]
			local material = Buildings.get(b.id).material :: string
			local group = groups[material]
			if not group then
				group = { uids = {}, stored = {}, rates = {}, whole = 0, caps = 0 }
				groups[material] = group
			end
			local stored = Production.stored(b, output, now)
			table.insert(group.uids, uid)
			table.insert(group.stored, stored)
			table.insert(group.rates, output.rate)
			group.whole += math.floor(stored + 1e-6)
			group.caps += output.cap
		end
	end
	for material, group in groups do
		local elsewhere = math.ceil(data.materials[material] or 0) + waiting[material] - group.whole
		local limit = math.floor(Economy.limit(data.derived.carry, material) * (extra or 1))
		local room = limit - elsewhere
		if group.caps == room and not anew then
			continue
		end
		for i, cap in Production.caps(room, group.stored, group.rates) do
			local uid = group.uids[i]
			local output, b = outputs[uid], data.buildings[uid]
			if cap ~= output.cap then
				if not extra and group.stored[i] >= output.cap and b.lastTick < now then -- it stood still until now
					b.stored, b.lastTick = group.stored[i], now
					colony:touch({ "buildings", uid })
				end
				output.cap = cap
				colony:touch({ "derived", "output", uid })
			end
		end
	end
end

-- Recomputes staffing and rates. Foragers whose rate changes are settled at the old rate first.
local function refresh(colony: Colony)
	if colony.wild then -- earns nothing, but its ants are at work like anyone's
		for uid, output in computeOutputs(colony) do
			showCrew(colony, uid, output.crew)
		end
		return
	elseif not open[colony] then
		return
	end
	local now = Clock.now()
	local buildings = colony.data.buildings
	local current = colony.data.derived.output
	local outputs = computeOutputs(colony)
	for _, uid in Production.foragers(buildings) do
		local b, old, new = buildings[uid], current[uid], outputs[uid]
		if not old and not new then
			continue
		end
		if not old or not new or old.rate ~= new.rate or old.crew ~= new.crew or old.jobs ~= new.jobs then
			b.stored = Production.stored(b, old, now)
			b.lastTick = now
			b.worker = new ~= nil and new.crew > 0
			colony:touch({ "buildings", uid })
			setOutput(colony, uid, new)
		end
	end
	for uid in table.clone(current) do
		if not outputs[uid] then
			setOutput(colony, uid, nil)
		end
	end
	updateReach(colony)
	settle(colony, true)
end

-- Hands over everything that waits. Returns it by material.
local function gather(colony: Colony): { [string]: number }
	local got: { [string]: number } = {}
	for uid, b in colony.data.buildings do
		if b.built and (b.goods or Buildings.get(b.id).material) then
			for material, amount in BuildingService.harvest(colony, uid) do
				got[material] = (got[material] or 0) + amount
			end
		end
	end
	return got
end

-- Haulers carry what is in reach to a granary, where one tap collects it: of several, to the one with the least in it.
-- With the Auto Collect pass they bring everything straight to the player.
local function haul(colony: Colony)
	local buildings = colony.data.buildings
	if colony:pass("auto_collect") then
		gather(colony)
	else
		for uid, granaries in open[colony].haulers do
			local n = BuildingService.take(colony, uid)
			if n > 0 then
				local least, held = granaries[1], math.huge
				for _, g in granaries do
					local holds = Economy.held(buildings[g].goods or {})
					if holds < held then
						least, held = g, holds
					end
				end
				local material = Buildings.get(buildings[uid].id).material :: string
				local goods = buildings[least].goods or {}
				goods[material] = (goods[material] or 0) + n
				buildings[least].goods = goods
				colony:touch({ "buildings", least })
			end
		end
	end
	MarketService.autoSell(colony)
	settle(colony)
end

-- `most`: what a seep gives at once, for the time away.
local function drip(colony: Colony, most: number?): number
	local now = Clock.now()
	local seep = Game.AMBER_SEEP
	local total = 0
	for uid, b in colony.data.buildings do
		if b.built and Buildings.get(b.id).tag == "amber" then
			local cycles = math.floor((now - b.lastTick) / seep.seconds)
			if cycles > 0 then
				b.lastTick += cycles * seep.seconds
				colony:touch({ "buildings", uid })
				local amber = math.min(cycles * seep.amber, most or math.huge)
				total += amber
				colony:effect("drip", { uid = uid, amber = amber })
			end
		end
	end
	if total > 0 then
		colony:give("amber", total)
	end
	return total
end

local function mutate(colony: Colony)
	local buildings = colony.data.buildings
	for _, pool in table.clone(buildings) do
		local aura = Buildings.get(pool.id).aura
		if pool.built and aura and aura.stat == "mutate" and random:NextNumber() < aura.pct then
			local candidates: { string } = {}
			for uid, b in buildings do
				local def = Buildings.get(b.id)
				if
					b.built
					and not b.mutation
					and (Buildings.isForager(def) or def.unit)
					and Production.inReach(pool, b)
				then
					table.insert(candidates, uid)
				end
			end
			if #candidates > 0 then
				local uid = candidates[random:NextInteger(1, #candidates)]
				local mutation = Pick.weighted(Mutations.list, function(m)
					return m.weight
				end, random:NextNumber()) :: Mutations.MutationDef
				local before = colony.data.derived.output[uid]
				BuildingService.setMutation(colony, uid, mutation.id)
				local after = colony.data.derived.output[uid]
				colony:effect("mutation", {
					uid = uid,
					mutation = mutation.id,
					from = if before then before.rate else nil,
					to = if after then after.rate else nil,
				})
			end
		end
	end
end

-- Who was at work while the player was away, and since when: brings each forager's lastTick to that moment.
local function clockIn(colony: Colony, outputs: { [string]: Types.Output })
	local data, now = colony.data, Clock.now()
	local lastFinish = data.lastSeen
	for _, b in data.buildings do
		if b.built and b.lastTick > data.lastSeen then
			lastFinish = math.max(lastFinish, b.lastTick) -- dug while away
		end
	end
	for _, uid in Production.foragers(data.buildings) do
		local b = data.buildings[uid]
		local staffed = outputs[uid].crew > 0
		if not staffed then
			b.lastTick = now
		elseif not b.worker then
			b.lastTick = math.max(b.lastTick, lastFinish) -- its worker may only have hatched then
		end
		b.worker = staffed
		colony:touch({ "buildings", uid })
	end
end

-- Nobody hurries while the player is away: all foragers of a material together need Game.AWAY_SECONDS to fill the room
-- there is for it, however much that is. Slow work is told as less time at the usual speed.
local function slacken(colony: Colony, outputs: { [string]: Types.Output })
	local data, now, extra = colony.data, Clock.now(), colony:stat("offline.room")
	local rates: { [string]: number } = {}
	for uid, output in outputs do
		local material = Buildings.get(data.buildings[uid].id).material :: string
		rates[material] = (rates[material] or 0) + output.rate
	end
	for uid, output in outputs do
		local b = data.buildings[uid]
		local material = Buildings.get(b.id).material :: string
		local idle = now - math.max(b.lastTick, data.lastSeen)
		if output.rate > 0 and idle > 0 then
			local room = Economy.limit(data.derived.carry, material) * extra
			local pace = math.min(1, room / (rates[material] * Game.AWAY_SECONDS))
			b.lastTick += idle * (1 - pace)
		end
	end
end

-- With both Auto passes goods were sold as they were made, so no limit held them back, for offline.minutes.
local function sellAway(colony: Colony, outputs: { [string]: Types.Output }): number?
	local data, now = colony.data, Clock.now()
	if not (colony:pass("auto_collect") and colony:pass("auto_sell")) then
		return nil
	end
	local stop = math.min(now, data.lastSeen + colony:stat("offline.minutes") * 60)
	local cut = false
	for uid, output in outputs do
		local b = data.buildings[uid]
		local material = Buildings.get(b.id).material :: string
		if output.rate > 0 and MarketService.autoSells(colony, material) then
			b.stored += output.rate * math.max(0, stop - b.lastTick)
			b.lastTick = math.max(b.lastTick, stop)
			cut = cut or stop < now
			local n = math.floor(b.stored + 1e-6)
			if n > 0 then
				b.stored = math.max(0, b.stored - n)
				BuildingService.addMaterial(colony, material, n)
				Bus.metric:Fire(colony, "collect", n, material)
			end
		end
	end
	MarketService.autoSell(colony)
	return if cut then stop - data.lastSeen else nil
end

-- Foragers want more workers than they used to. A colony from before gets chambers for them, once: the smallest one that
-- will do, or several of the best that suits its best forager.
local function housingGift(colony: Colony): { id: string, count: number }?
	local data = colony.data
	if data.claims.housing2 then
		return nil
	end
	colony:set({ "claims", "housing2" }, true)
	local missing = math.min(data.derived.jobs, data.derived.workerCap) - data.derived.workers
	local rank = 0
	for _, uid in Production.foragers(data.buildings) do
		local rarity = Buildings.get(data.buildings[uid].id).rarity
		rank = math.max(rank, table.find(Rarity.order, rarity) :: number)
	end
	local fit: Types.BuildingDef? = nil
	for _, def in Buildings.list do -- the smallest first
		if
			def.workers
			and (table.find(Rarity.order, def.rarity) :: number) <= rank
			and Economy.room(data, def) > 0
			and (not fit or (fit.workers :: number) * data.derived.workerMult < missing)
		then
			fit = def
		end
	end
	if missing <= 0 or not fit then
		return nil
	end
	local count = math.min(
		math.ceil(missing / ((fit.workers :: number) * data.derived.workerMult)),
		Economy.room(data, fit)
	)
	BuildingService.addItem(colony, fit.id, count, true)
	return { id = fit.id, count = count }
end

-- The offline catch-up. Everything that happened while away is credited in one step from timestamps. Foragers worked
-- until the colony's limit was reached, which counts offline.room times for this.
local function onOpen(colony: Colony)
	local data, now = colony.data, Clock.now()
	local summary = ProductionService.away(colony)
	away[colony] = nil
	summary.built, summary.starting = BuildingService.dugAway(colony)
	local outputs = computeOutputs(colony)
	clockIn(colony, outputs)
	local carried, sugar = table.clone(data.materials), data.sugar
	summary.limit = sellAway(colony, outputs)
	slacken(colony, outputs)
	for uid, output in outputs do
		setOutput(colony, uid, output)
	end
	settle(colony, true, colony:stat("offline.room"))
	for uid, output in outputs do
		local b = data.buildings[uid]
		b.stored, b.lastTick = Production.stored(b, output, now), now
		summary.full = summary.full or (output.crew > 0 and b.stored >= output.cap - 1e-6)
	end
	open[colony] = { haulers = {} }
	updateReach(colony)
	haul(colony)
	summary.sugar = data.sugar - sugar
	summary.amber = drip(colony, Game.AMBER_SEEP.pool)
	summary.gift = housingGift(colony)

	summary.goods = Production.waiting(data.buildings, outputs, now)
	for material, amount in data.materials do -- what Auto Collect brought
		local brought = amount - (carried[material] or 0)
		if brought > 0 then
			summary.goods[material] = (summary.goods[material] or 0) + brought
		end
	end
	for material, amount in table.clone(summary.goods) do
		if amount < 1 then
			summary.goods[material] = nil
		end
	end
	-- State, not a message: a client that is slow to start, or that turns the phone, finds it all the same.
	if summary.seconds >= Game.AWAY_GREET or summary.gift then
		colony:derive("away", summary)
	end
end

function ProductionService.Start()
	Bus.joined:Connect(function(colony: Colony)
		-- Queued after BuildingService's catch-up, once every service has added its modifiers.
		task.defer(function()
			if ColonyService.get(colony.player) == colony then
				onOpen(colony)
			end
		end)
	end)
	Bus.modifiers:Connect(refresh)
	Bus.buildingsChanged:Connect(refresh)
	Bus.goodsChanged:Connect(function(colony: Colony)
		if open[colony] then
			settle(colony)
		end
	end)
	Bus.leaving:Connect(function(colony: Colony)
		if open[colony] then
			local now = Clock.now()
			for uid, output in colony.data.derived.output do
				local b = colony.data.buildings[uid]
				b.stored, b.lastTick = Production.stored(b, output, now), now
			end
		end
		open[colony] = nil
		away[colony] = nil
	end)

	Every(Game.HAUL_SECONDS, function(colony)
		if open[colony] then
			haul(colony)
			drip(colony)
		end
	end)
	Every(Game.MUTATE_SECONDS, mutate)

	ColonyService.handle("Collect", function(colony, uid)
		local b = colony.data.buildings[uid]
		if not b then
			return false, "That building is gone"
		end
		local got = BuildingService.harvest(colony, uid)
		if next(got) == nil then
			local own = Buildings.get(b.id).material
			local full = own
				and (colony.data.materials[own] or 0) >= Economy.limit(colony.data.derived.carry, own)
			return false,
				if full then BuildingService.fullText({ own :: string }) else "Nothing to collect yet"
		end
		return true, got
	end)
	ColonyService.handle("CollectAll", function(colony)
		local got = gather(colony)
		if next(got) == nil then
			return false, "Nothing to collect yet"
		end
		return true, got
	end)
	-- The welcome window's button. Asking again brings what has come in since, so nothing can be claimed twice.
	ColonyService.handle("ClaimAway", function(colony)
		if not open[colony] then
			return false, "Still loading"
		end
		colony:derive("away", nil)
		return true, gather(colony)
	end)
end
return ProductionService
