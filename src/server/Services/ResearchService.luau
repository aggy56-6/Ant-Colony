--!strict
-- The Instinct Tree: timed research that finishes by timestamp, offline included.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Research = require(Shared.Config.Research)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local ColonyService = require(script.Parent.ColonyService)
local ProductionService = require(script.Parent.ProductionService)
type Colony = ColonyService.Colony

local ResearchService = {}

-- Marks everything due as done and re-applies the modifiers. Returns the ids so the caller can announce them.
local function complete(colony: Colony): { string }
	local research = colony.data.research
	local due: { string } = {}
	for id, doneAt in research.active do
		if Clock.now() >= doneAt then
			table.insert(due, id)
		end
	end
	for _, id in due do
		colony:set({ "research", "active", id }, nil)
		colony:set({ "research", "done", id }, true)
	end
	return due
end

local function apply(colony: Colony)
	local list: { Types.Modifier } = {}
	for id in colony.data.research.done do
		local def = Research.byId[id]
		if def then
			for _, m in def.modifiers do
				table.insert(list, m)
			end
		end
	end
	colony:setSource("research", list)
end

local function announce(colony: Colony, due: { string })
	for _, id in due do
		Bus.researchDone:Fire(colony, id)
		Bus.metric:Fire(colony, "research", 1, id)
	end
end

local function start(colony: Colony, id: string): (boolean, any?)
	local def = Research.byId[id]
	local research = colony.data.research
	if not def then
		return false, "Unknown instinct"
	elseif research.done[id] or research.active[id] then
		return false, "Already learned"
	end
	for _, needed in def.requires do
		if not research.done[needed] then
			return false, `Learn {Research.byId[needed].name} first`
		end
	end
	local running = 0
	for _ in research.active do
		running += 1
	end
	if running >= math.floor(colony:stat("research.slots")) then
		return false, "The colony is already learning"
	elseif not colony:spend("sugar", def.cost) then
		return false, "Not enough Sugar"
	end
	colony:set({ "research", "active", id }, Clock.now() + def.time / colony:stat("research.speed"))
	return true
end

-- Everything being learned is due now. False when there is nothing.
function ResearchService.finishNow(colony: Colony): boolean
	local active = colony.data.research.active
	if not next(active) then
		return false
	end
	for id in active do
		colony:set({ "research", "active", id }, Clock.now())
	end
	return true
end

function ResearchService.Start()
	Bus.joined:Connect(function(colony: Colony)
		local due = complete(colony)
		apply(colony)
		for _, id in due do
			table.insert(ProductionService.away(colony).research, id)
		end
		task.defer(announce, colony, due) -- after every service has seen the join
	end)
	Bus.modifiers:Connect(function(colony: Colony)
		colony:derive("researchSlots", math.floor(colony:stat("research.slots")))
	end)
	Every(0.5, function(colony)
		local due = complete(colony)
		if #due > 0 then
			apply(colony)
			announce(colony, due)
			for _, id in due do
				local def = Research.byId[id]
				colony:toast("good", if def then `Learned {def.name}: {def.desc}` else "Research finished")
			end
		end
	end)
	ColonyService.handle("StartResearch", start)
end
return ResearchService
