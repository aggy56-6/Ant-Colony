--!strict
-- Daily quests, the quest reward track, and lifetime counters. Everything counts through Bus.metric.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Quests = require(Shared.Config.Quests)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local ColonyService = require(script.Parent.ColonyService)
local BuildingService = require(script.Parent.BuildingService)
type Colony = ColonyService.Colony

-- Counters that are also kept by what it was, as "capture:Picnic".
local DETAILED = { build = true, capture = true, boss = true }

local QuestService = {}
local random = Random.new()

local function today(): number
	return Clock.now() // 86400
end

-- Fills empty slots up to quest.slots, following the difficulty pattern and never asking for the same thing twice.
local function fill(colony: Colony)
	local slots = colony.data.quests.slots
	local want = math.floor(colony:stat("quest.slots"))
	if #slots >= want then
		return
	end
	local taken: { [string]: boolean } = {}
	for _, slot in slots do
		local def = Quests.byId[slot.id]
		if def then
			taken[def.metric .. (def.filter or "")] = true
		end
	end
	while #slots < want do
		local difficulty = Quests.pattern[#slots % #Quests.pattern + 1]
		local exact: { Types.QuestDef }, any: { Types.QuestDef } = {}, {}
		for _, def in Quests.list do
			if not taken[def.metric .. (def.filter or "")] then
				table.insert(any, def)
				if def.difficulty == difficulty then
					table.insert(exact, def)
				end
			end
		end
		local pool = if #exact > 0 then exact else any
		if #pool == 0 then
			break
		end
		local def = pool[random:NextInteger(1, #pool)]
		taken[def.metric .. (def.filter or "")] = true
		table.insert(slots, { id = def.id, progress = 0, claimed = false })
	end
	colony:touch({ "quests", "slots" })
end

local function pay(colony: Colony, slot: Types.QuestSlot): number
	local quests = colony.data.quests
	local amber = math.floor(Quests.byId[slot.id].amber * colony:stat("amber.gain"))
	slot.claimed = true
	quests.completed += 1
	colony:touch({ "quests" })
	colony:give("amber", amber)
	return amber
end

local function finished(slot: Types.QuestSlot): boolean
	local def = Quests.byId[slot.id]
	return def ~= nil and not slot.claimed and slot.progress >= def.target
end

local function rollDay(colony: Colony)
	local quests = colony.data.quests
	if quests.day == today() then
		return
	end
	-- Finished but unclaimed quests pay out rather than vanish at midnight.
	local amber = 0
	for _, slot in quests.slots do
		if finished(slot) then
			amber += pay(colony, slot)
		end
	end
	if amber > 0 then
		colony:toast("reward", `Yesterday's quests paid {amber} Amber`)
	end
	quests.day = today()
	quests.slots = {}
	colony:touch({ "quests" })
	fill(colony)
end

local function count(colony: Colony, metric: string, amount: number, arg: string?)
	if ColonyService.get(colony.player) ~= colony then
		return
	end
	local function add(name: string)
		colony:set({ "stats", name }, (colony.data.stats[name] or 0) + amount)
	end
	add(metric)
	if arg and DETAILED[metric] then
		add(`{metric}:{arg}`)
	elseif arg and metric == "buy" and Buildings.byId[arg] and Buildings.byId[arg].amber then
		add("night")
	end
	for i, slot in colony.data.quests.slots do
		local def = Quests.byId[slot.id]
		if
			def
			and def.metric == metric
			and (def.filter == nil or def.filter == arg)
			and slot.progress < def.target
		then
			colony:set({ "quests", "slots", i, "progress" }, math.min(def.target, slot.progress + amount))
			if slot.progress >= def.target then
				colony:toast("reward", `Quest finished! Claim {def.amber} Amber`)
			end
		end
	end
end

function QuestService.Start()
	Bus.metric:Connect(count)
	Bus.joined:Connect(function(colony: Colony)
		rollDay(colony)
	end)
	Bus.modifiers:Connect(function(colony: Colony)
		if colony.data.quests.day == today() then
			fill(colony)
		end
	end)
	Every(5, rollDay)

	ColonyService.handle("ClaimQuest", function(colony, index)
		local slot = colony.data.quests.slots[index]
		if not slot then
			return false, "No such quest"
		elseif slot.claimed then
			return false, "Already claimed"
		elseif not finished(slot) then
			return false, "Not finished yet"
		end
		return true, { amber = pay(colony, slot) }
	end)
	-- completed and tierClaimed only ever grow; the track of rewards repeats.
	ColonyService.handle("ClaimQuestTier", function(colony)
		local quests = colony.data.quests
		if quests.completed < (quests.tierClaimed + 1) * Game.QUEST_TIER_SIZE then
			return false, "Finish more quests first"
		end
		local tier = Quests.tiers[quests.tierClaimed % #Quests.tiers + 1]
		colony:set({ "quests", "tierClaimed" }, quests.tierClaimed + 1)
		if tier.amber then
			colony:give("amber", tier.amber)
		end
		if tier.building then
			BuildingService.addItem(colony, tier.building, 1, true)
		end
		return true, tier
	end)
end
return QuestService
