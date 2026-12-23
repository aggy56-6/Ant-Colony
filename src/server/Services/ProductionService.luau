--!strict
-- Workers, forager output, granary hauling, Amber Seeps and mutations. Output rates live in derived.output;
-- a building's stored/lastTick are only rewritten when its rate changes or it is emptied.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Buildings = require(Shared.Config.Buildings)
local Mutations = require(Shared.Config.Mutations)
local Production = require(Shared.Logic.Production)
local Pick = require(Shared.Logic.Pick)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
local BuildingService = require(script.Parent.BuildingService)
type Colony = ColonyService.Colony

local AWAY_NOTICE = 60 -- shorter absences get no summary

export type Away = {
	seconds: number,
	materials: { [string]: number }, -- collected into the stores by the Auto Collect pass
	waiting: { [string]: number }, -- sitting in the foragers and granaries
	built: { [string]: number },
	research: { string },
	amber: number,
}

local ProductionService = {}
local random = Random.new()
-- Present once the offline catch-up has run; until then outputs must not be touched.
-- `haulers`: the granaries that reach each forager, in the order they were placed.
local open: { [Colony]: { haulers: { [string]: { string } } } } = {}
local away: { [Colony]: Away } = {}

-- Services that finish things while the player is away add to this before the client is ready.
function ProductionService.away(colony: Colony): Away
	local summary = away[colony]
	if not summary then
		summary = {
			seconds = Clock.now() - colony.data.lastSeen,
			materials = {},
			waiting = {},
			built = {},
			research = {},
			amber = 0,
		}
		away[colony] = summary
	end
	return summary
end

local function computeOutputs(colony: Colony): { [string]: Types.Output }
	local data = colony.data
	local housed, eligible =
		Production.housed(data.buildings, colony:stat("workers.perChamber"), colony:stat("workers.mult"))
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
			cap = colony:stat("forage.cap"),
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
		if not old or not new or old.rate ~= new.rate or old.cap ~= new.cap or old.crew ~= new.crew then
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
end

-- Haulers carry what is in reach to their granary, which holds storage.cap of each material until its owner collects it.
-- The Auto Collect pass brings everything straight to the stores; what it brought is returned.
local function haul(colony: Colony): { [string]: number }
	local buildings = colony.data.buildings
	local moved: { [string]: number } = {}
	if colony:pass("auto_collect") then
		for uid in buildings do
			for material, amount in BuildingService.harvest(colony, uid) do
				moved[material] = (moved[material] or 0) + amount
			end
		end
		return moved
	end
	local limit = colony:stat("storage.cap")
	for uid, granaries in open[colony].haulers do
		local material = Buildings.get(buildings[uid].id).material :: string
		for _, g in granaries do
			local granary = buildings[g]
			local goods = granary.goods or {}
			local amount = BuildingService.take(colony, uid, math.max(0, limit - (goods[material] or 0)))
			if amount > 0 then
				goods[material] = (goods[material] or 0) + amount
				granary.goods = goods
				colony:touch({ "buildings", g })
			end
		end
	end
	return moved
end

local function drip(colony: Colony): number
	local now = Clock.now()
	local seep = Game.AMBER_SEEP
	local total = 0
	for uid, b in colony.data.buildings do
		if b.built and Buildings.get(b.id).tag == "amber" then
			local cycles = math.floor((now - b.lastTick) / seep.seconds)
			if cycles > 0 then
				b.lastTick += cycles * seep.seconds
				colony:touch({ "buildings", uid })
				total += cycles * seep.amber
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
				BuildingService.setMutation(colony, uid, mutation.id)
				colony:effect("mutation", { uid = uid, mutation = mutation.id })
				local def = Buildings.get(buildings[uid].id)
				local gain = if def.unit
					then `soldiers {math.round((mutation.soldiers - 1) * 100)}% stronger`
					else `x{mutation.mult} output`
				colony:toast("reward", `{def.name} turned {mutation.name}: {gain}!`)
			end
		end
	end
end

-- The offline catch-up. Everything that happened while away is credited in one step from timestamps.
local function onOpen(colony: Colony)
	local data = colony.data
	local now = Clock.now()
	local earliest = now - math.clamp(now - data.lastSeen, 0, colony:stat("offline.minutes") * 60)
	local lastFinish = earliest
	local summary = ProductionService.away(colony)
	summary.built = BuildingService.finishedAway(colony)

	local wasStaffed: { [string]: boolean } = {}
	for uid, b in data.buildings do
		if b.built then
			wasStaffed[uid] = b.worker
			if b.lastTick > data.lastSeen then
				lastFinish = math.max(lastFinish, b.lastTick) -- dug while away
			end
			if b.lastTick < earliest then
				b.lastTick = earliest
			end
		end
	end
	local outputs = computeOutputs(colony)
	for _, uid in Production.foragers(data.buildings) do
		local b = data.buildings[uid]
		local staffed = outputs[uid].crew > 0
		if staffed and not wasStaffed[uid] then
			b.lastTick = math.max(b.lastTick, lastFinish) -- its worker may only have hatched then
		elseif not staffed then
			b.lastTick = now
		end
		b.worker = staffed
		colony:touch({ "buildings", uid })
	end
	for uid, output in outputs do
		setOutput(colony, uid, output)
	end
	open[colony] = { haulers = {} }
	updateReach(colony)

	-- Haulers kept emptying their foragers, so those are not held back by the forager's own cap.
	local everywhere = colony:pass("auto_collect")
	for uid, output in outputs do
		if everywhere or open[colony].haulers[uid] then
			local b = data.buildings[uid]
			b.stored += output.rate * (now - b.lastTick)
			b.lastTick = now
		end
	end
	summary.materials = haul(colony)
	summary.amber = drip(colony)
	for uid, output in outputs do
		local b = data.buildings[uid]
		if everywhere or open[colony].haulers[uid] then
			b.stored = math.min(b.stored, output.cap)
		end
		local material = Buildings.get(b.id).material :: string
		local waiting = math.floor(Production.stored(b, output, now))
		if waiting > 0 then
			summary.waiting[material] = (summary.waiting[material] or 0) + waiting
		end
	end
	for _, b in data.buildings do
		for material, amount in b.goods or {} :: { [string]: number } do
			summary.waiting[material] = (summary.waiting[material] or 0) + amount
		end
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
	Bus.ready:Connect(function(colony: Colony)
		task.defer(function() -- a client can be ready before the catch-up has run
			local summary = away[colony]
			away[colony] = nil
			if
				summary
				and summary.seconds >= AWAY_NOTICE
				and (
					next(summary.materials)
					or next(summary.waiting)
					or next(summary.built)
					or #summary.research > 0
					or summary.amber > 0
				)
			then
				colony:effect("offline", summary)
			end
		end)
	end)
	Bus.modifiers:Connect(refresh)
	Bus.buildingsChanged:Connect(refresh)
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
			return false, "Nothing to collect yet"
		end
		return true, got
	end)
	ColonyService.handle("CollectAll", function(colony)
		local got: { [string]: number } = {}
		for uid in colony.data.buildings do
			for material, amount in BuildingService.harvest(colony, uid) do
				got[material] = (got[material] or 0) + amount
			end
		end
		if next(got) == nil then
			return false, "Nothing to collect yet"
		end
		return true, got
	end)
end
return ProductionService
