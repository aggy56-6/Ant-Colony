--!strict
-- The Instinct Tree: timed research that finishes by timestamp, offline included.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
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

-- Right after the tutorial comes the first skill, so nobody has to save up for it. Once.
local function firstSkill(colony: Colony)
	local data = colony.data
	if data.claims.first_skill or next(data.research.done) or next(data.research.active) then
		return
	end
	colony:set({ "claims", "first_skill" }, true)
	local short = Research.byId.forage_1.cost - data.sugar
	if short > 0 then
		colony:give("sugar", math.ceil(short))
	end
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

local function unqueue(colony: Colony, id: string)
	local queue = colony.data.research.queue
	local at = table.find(queue, id)
	if at then
		table.remove(queue, at)
		colony:touch({ "research", "queue" })
	end
end

local function start(colony: Colony, id: string): (boolean, any?)
	local def = Research.byId[id]
	local research = colony.data.research
	if not def then
		return false, "Unknown skill"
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
		return false, "Your ants are already learning something"
	elseif not colony:spend("sugar", def.cost) then
		return false, "Not enough Sugar"
	end
	Bus.metric:Fire(colony, "spend", def.cost)
	unqueue(colony, id)
	colony:set({ "research", "active", id }, Clock.now() + def.time / colony:stat("research.speed"))
	return true
end

-- Whether everything `id` needs is learned, being learned, or comes earlier in the queue.
local function reachable(colony: Colony, id: string, before: { string }): (boolean, string?)
	local research = colony.data.research
	for _, needed in Research.byId[id].requires do
		if not research.done[needed] and not research.active[needed] and not table.find(before, needed) then
			return false, needed
		end
	end
	return true
end

local function enqueue(colony: Colony, id: string, on: boolean): (boolean, any?)
	local research = colony.data.research
	local queue = research.queue
	if not Research.byId[id] then
		return false, "Unknown skill"
	elseif not on then
		if not table.find(queue, id) then
			return false, "Not in the queue"
		end
		unqueue(colony, id)
		local kept: { string } = {}
		for _, other in queue do -- whatever waited for it goes too
			if reachable(colony, other, kept) then
				table.insert(kept, other)
			end
		end
		colony:set({ "research", "queue" }, kept)
		return true
	elseif research.done[id] or research.active[id] then
		return false, "Already learned"
	elseif table.find(queue, id) then
		return false, "Already in the queue"
	elseif #queue >= Game.RESEARCH_QUEUE then
		return false, `Only {Game.RESEARCH_QUEUE} fit in the queue`
	end
	local ok, needed = reachable(colony, id, queue)
	if not ok then
		return false, `Learn {Research.byId[needed :: string].name} first`
	end
	table.insert(queue, id)
	colony:touch({ "research", "queue" })
	return true
end

-- Fills free slots from the front of the queue. One that still waits for another or for Sugar holds up the rest, so
-- the order stays the player's.
local function nextUp(colony: Colony)
	local queue = colony.data.research.queue
	while queue[1] do
		local def = Research.byId[queue[1]]
		if not def or colony.data.research.done[queue[1]] then
			unqueue(colony, queue[1]) -- retired from the tree
		elseif colony.data.sugar < def.cost or not start(colony, queue[1]) then
			return
		else
			colony:toast("info", `Now learning {def.name}`)
		end
	end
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
	Bus.tutorialDone:Connect(firstSkill)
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
		nextUp(colony)
	end)
	ColonyService.handle("StartResearch", start)
	ColonyService.handle("QueueResearch", enqueue)
end
return ResearchService
