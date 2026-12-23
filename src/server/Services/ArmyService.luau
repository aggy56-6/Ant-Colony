--!strict
-- Orders: which barracks belong to which army, and where each army is sent.
-- An army's target is a territory id, an event outpost id, or nil for home. Soldiers that hatch later follow it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent

local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Research = require(Shared.Config.Research)
local Territories = require(Shared.Config.Territories)
local Bus = require(Server.Bus)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
local TerritoryService = require(script.Parent.TerritoryService)
local UnitService = require(script.Parent.UnitService)
type Colony = ColonyService.Colony

local ArmyService = {}
local researchFor: { [string]: string } = {} -- feature -> the research that unlocks it
for _, def in Research.list do
	for _, unlock in def.unlocks do
		researchFor[unlock] = def.id
	end
end

local function isOutpost(id: string): boolean
	local outposts = World.root.event.outposts
	return outposts ~= nil and outposts[id] ~= nil
end

local function check(colony: Colony, id: string): (boolean, string?)
	if isOutpost(id) then
		return true
	elseif id == "home_" .. colony.slot then
		return false, "That's your own mound"
	elseif Territories.byId[id] then
		return TerritoryService.canTarget(colony, id)
	end
	return false, "No such place"
end

local function armyFor(colony: Colony, key: string): Types.ArmySlot?
	local index = tonumber(key)
	if not index or index > colony.data.derived.armySlots then
		return nil
	end
	return colony.data.armies[key]
end

local function setTarget(colony: Colony, key: string, target: string?, queue: { string }?)
	local army = colony.data.armies[key]
	army.target = target
	army.queue = if queue and #queue > 0 then queue else nil
	colony:touch({ "armies", key })
	UnitService.applyOrders(colony)
end

-- Moves on to the next queued target that still makes sense. `idle` is where to go when none is left.
local function advance(colony: Colony, key: string, idle: string?)
	local queue = table.clone(colony.data.armies[key].queue or {})
	while #queue > 0 do
		local id = table.remove(queue, 1) :: string
		local territory = World.root.territories[id]
		local owner = territory and territory.owner
		if check(colony, id) and not (owner and UnitService.sim:friendly(colony.id, owner)) then
			setTarget(colony, key, id, queue)
			return
		end
	end
	setTarget(colony, key, idle, nil)
end

-- Recalls armies whose destination stopped being one: its colony left, came under protection, or an outpost fell.
local function dropInvalid()
	for _, colony in ColonyService.everyone() do
		for key, army in colony.data.armies do
			if army.target and not check(colony, army.target) then
				advance(colony, key, nil)
				if not colony.data.armies[key].target then
					colony:toast("info", `{army.name} is marching home`)
				end
			end
		end
	end
end
ArmyService.dropInvalid = dropInvalid

-- Marches an army to a target, or home for nil.
function ArmyService.send(colony: Colony, key: string, target: string?): (boolean, string?)
	if not armyFor(colony, key) then
		return false, "You don't have that army"
	elseif target == nil or target == "home_" .. colony.slot then
		setTarget(colony, key, nil)
		return true
	end
	local ok, reason = check(colony, target)
	if ok then
		setTarget(colony, key, target)
	end
	return ok, reason
end

local function openSlots(colony: Colony)
	local slots = math.floor(colony:stat("army.slots"))
	colony:derive("armySlots", slots)
	for i = 1, slots do
		local key = tostring(i)
		if not colony.data.armies[key] then
			colony:set({ "armies", key }, { name = "Army " .. key })
		end
	end
end

function ArmyService.Init()
	Bus.settled:Connect(function(colony: Colony)
		openSlots(colony)
		for key in colony.data.armies do
			setTarget(colony, key, nil) -- saved orders refer to another day's yard
		end
		dropInvalid() -- someone may be marching on a camp that just became protected
	end)
	Bus.modifiers:Connect(openSlots)
	Bus.vacating:Connect(function(colony: Colony)
		for key, army in colony.data.armies do
			army.target, army.queue = nil, nil
		end
		-- its mound stops being a target only once the slot is free
		task.defer(dropInvalid)
	end)
	Bus.territoryChanged:Connect(function(id: string, newOwner: string?)
		local colony = newOwner and ColonyService.resident(newOwner)
		if colony then
			for key, army in colony.data.armies do
				if army.target == id and army.queue then
					advance(colony, key, id)
				end
			end
		elseif not newOwner then
			dropInvalid() -- soldiers still there would raise the flag their colony just gave up
		end
	end)
	Bus.buildingRemoved:Connect(function(colony: Colony, uid: string)
		if colony.data.assign[uid] then
			colony:set({ "assign", uid }, nil)
		end
	end)

	ColonyService.handle("SendArmy", function(colony, key: string, target: string?)
		local ok, reason = ArmyService.send(colony, key, target)
		if ok and colony.data.armies[key].target then
			Bus.armySent:Fire(colony)
		end
		return ok, reason
	end)

	ColonyService.handle("QueueConquest", function(colony, key: string, targets: { string })
		if not colony:has(researchFor["feature:auto_conquer"]) then
			return false, "Research Instinctive Conquest first"
		elseif not armyFor(colony, key) then
			return false, "You don't have that army"
		end
		local seen: { [string]: boolean } = {}
		for _, id in targets do
			local ok, reason = check(colony, id)
			if not ok then
				return false, reason
			elseif seen[id] then
				return false, "Each target can only be queued once"
			end
			seen[id] = true
		end
		colony.data.armies[key].queue = table.clone(targets)
		advance(colony, key, nil)
		return true
	end)

	ColonyService.handle("AssignBarracks", function(colony, uid: string, key: string)
		local building = colony.data.buildings[uid]
		local def = building and Buildings.byId[building.id]
		if not (def and def.unit) then
			return false, "That isn't a barracks"
		elseif not armyFor(colony, key) then
			return false, "You don't have that army"
		end
		colony:set({ "assign", uid }, key)
		UnitService.applyOrders(colony)
		return true
	end)

	ColonyService.handle("RenameArmy", function(colony, key: string, name: string)
		if not armyFor(colony, key) then
			return false, "You don't have that army"
		end
		local ok, filtered = pcall(function()
			return TextService:FilterStringAsync(name, colony.player.UserId)
				:GetNonChatStringForBroadcastAsync()
		end)
		if not ok then
			return false, "Names can't be checked right now. Try again soon"
		end
		if ColonyService.get(colony.player) ~= colony or filtered:match("^%s*$") then
			return false, "Pick another name"
		end
		colony:set({ "armies", key, "name" }, filtered)
		return true
	end)
end
return ArmyService
