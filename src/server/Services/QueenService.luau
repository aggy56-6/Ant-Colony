--!strict
-- The Queen's Court: visiting queens, rolled with Amber, crowned for passive bonuses.
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Queens = require(Shared.Config.Queens)
local Economy = require(Shared.Logic.Economy)
local Pick = require(Shared.Logic.Pick)
local Bus = require(Server.Bus)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
local BuildingService = require(script.Parent.BuildingService)
type Colony = ColonyService.Colony

local QueenService = {}
local random = Random.new()
-- nil until the policy is known. Rolls stay blocked until then: Amber can be bought, so they are paid random items.
local allowed: { [Colony]: boolean } = {}
local applied: { [Colony]: number } = {} -- throne count the current modifiers were built for

local function checkPolicy(colony: Colony)
	local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, colony.player)
	if ok and ColonyService.get(colony.player) == colony then
		allowed[colony] = (policy :: any).ArePaidRandomItemsRestricted == false
	end
end

local function apply(colony: Colony)
	local slots = math.floor(colony:stat("queen.slots"))
	applied[colony] = slots
	local list: { Types.Modifier } = {}
	local reigning: { string } = {}
	for i, id in colony.data.queens.equipped do
		local def = Queens.byId[id]
		if def and i <= slots then
			table.insert(reigning, id)
			for _, m in def.modifiers do
				table.insert(list, m)
			end
		end
	end
	colony:setSource("queens", list)
	local shown = World.root.plots[colony.slot].queens
	if table.concat(shown or {}, " ") ~= table.concat(reigning, " ") then
		World.set({ "plots", colony.slot, "queens" }, if #reigning > 0 then reigning else nil)
	end
end

local function rollQueen(colony: Colony): (boolean, any?)
	local queens = colony.data.queens
	if not BuildingService.hasBuilt(colony, "queens_court") then
		return false, "Build a Queen's Court first"
	elseif allowed[colony] == nil then
		task.spawn(checkPolicy, colony)
		return false, "The court is getting ready, try again"
	elseif not allowed[colony] then
		return false, "Queen visits aren't available in your region"
	end
	if not queens.freeRollUsed then
		queens.freeRollUsed = true
	elseif not colony:spend("amber", Game.QUEEN_ROLL_COST) then
		return false, "Not enough Amber"
	end
	local luck = colony:stat("queen.luck")
	local queen = Pick.weighted(Queens.list, function(q)
		return Economy.queenWeight(q, luck)
	end, random:NextNumber()) :: Types.QueenDef
	local owned = queens.owned[queen.id] or 0
	local amber = if owned > 0 then Queens.duplicateAmber[queen.rarity] else 0
	queens.owned[queen.id] = owned + 1
	queens.rolls += 1
	colony:touch({ "queens" })
	colony:give("amber", amber)
	Bus.metric:Fire(colony, "roll", 1, queen.id)
	local result = { id = queen.id, duplicate = owned > 0, amber = amber }
	colony:effect("queenRoll", result)
	return true, result
end

local function equip(colony: Colony, id: string, on: boolean): (boolean, any?)
	local queens = colony.data.queens
	local at = table.find(queens.equipped, id)
	if on then
		if not queens.owned[id] then
			return false, "She hasn't visited you yet"
		elseif at then
			return false, "Already crowned"
		elseif #queens.equipped >= math.floor(colony:stat("queen.slots")) then
			return false, "Every throne is taken"
		end
		table.insert(queens.equipped, id)
	else
		if not at then
			return false, "She isn't crowned"
		end
		table.remove(queens.equipped, at)
	end
	colony:touch({ "queens", "equipped" })
	apply(colony)
	return true
end

function QueenService.Start()
	Bus.joined:Connect(function(colony: Colony)
		apply(colony)
		checkPolicy(colony)
	end)
	Bus.leaving:Connect(function(colony: Colony)
		allowed[colony] = nil
		applied[colony] = nil
	end)
	Bus.modifiers:Connect(function(colony: Colony)
		local slots = math.floor(colony:stat("queen.slots"))
		colony:derive("queenSlots", slots)
		colony:derive("queenLuck", colony:stat("queen.luck"))
		if applied[colony] and applied[colony] ~= slots then
			apply(colony)
		end
	end)
	ColonyService.handle("RollQueen", rollQueen)
	ColonyService.handle("EquipQueen", equip)
end
return QueenService
