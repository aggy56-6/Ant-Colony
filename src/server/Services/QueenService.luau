--!strict
-- The Queen's Court: visiting queens, rolled with Amber, crowned for passive bonuses.
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Eggs = require(Shared.Config.Eggs)
local Queens = require(Shared.Config.Queens)
local Territories = require(Shared.Config.Territories)
local Court = require(Shared.Logic.Court)
local Economy = require(Shared.Logic.Economy)
local Pick = require(Shared.Logic.Pick)
local Bus = require(Server.Bus)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
local BuildingService = require(script.Parent.BuildingService)
type Colony = ColonyService.Colony

-- What the reveal shows. `level` is the one she has, or gets when she is kept; `amber` what a refund brings; `full` = she
-- had every level, so that was paid at once; `egg` = the kind she hatched from.
export type Roll =
	{ id: string, duplicate: boolean, level: number, amber: number, full: boolean, egg: string? }

local QueenService = {}
local random = Random.new()
-- nil until the policy is known. Rolls stay blocked until then: Amber can be bought, so they are paid random items.
local allowed: { [Colony]: boolean } = {}
local applied: { [Colony]: number } = {} -- throne count the current modifiers were built for

local function checkPolicy(colony: Colony)
	local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, colony.player)
	if ok and ColonyService.get(colony.player) == colony then
		allowed[colony] = (policy :: any).ArePaidRandomItemsRestricted == false
		colony:derive("noInvites", if allowed[colony] then nil else true)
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
			for _, m in Court.modifiers(def, colony.data.queens.owned[id] or 1) do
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

-- The court is a gift for learning about queens, once; also for a colony that learned it when it still had to be bought.
local function giveCourt(colony: Colony)
	local data = colony.data
	if not data.research.done.royal_court or data.claims.queens_court then
		return
	end
	colony:set({ "claims", "queens_court" }, true)
	if (data.inventory.queens_court or 0) + Economy.placed(data, "queens_court") == 0 then
		BuildingService.addItem(colony, "queens_court", 1)
		colony:toast("reward", "A free Queen's Court for you! Build it from your hotbar")
	end
end

-- The second place somebody takes brings an egg, once. Whoever has several queens already played before this was a gift.
local function giveEgg(colony: Colony)
	local data = colony.data
	if colony.wild or data.claims.second_flag or (data.stats.capture or 0) < Territories.EGG_AT then
		return
	end
	colony:set({ "claims", "second_flag" }, true)
	local first = next(data.queens.met)
	if first and next(data.queens.met, first) then
		return
	end
	colony:set({ "eggs", Territories.EGG }, (data.eggs[Territories.EGG] or 0) + 1)
	colony:toast("reward", "You found a queen egg! Hatch it at your Queen's Court")
end

-- Settles the guest who is waiting for an answer.
local function answer(colony: Colony, keep: boolean): (boolean, any?)
	local queens = colony.data.queens
	local guest = queens.pending
	if not guest then
		return false, "Nobody is waiting"
	end
	queens.pending = nil
	if keep then
		queens.owned[guest.id] = math.min((queens.owned[guest.id] or 0) + 1, Queens.LEVELS)
	end
	colony:touch({ "queens" })
	if keep then
		if table.find(queens.equipped, guest.id) then
			apply(colony)
		end
	else
		colony:give("amber", guest.refund)
	end
	return true
end

local function draw(chances: { [string]: number }): Types.QueenDef
	return Pick.weighted(Queens.list, function(q)
		return chances[q.id]
	end, random:NextNumber()) :: Types.QueenDef
end

-- She arrives: somebody new stays, one who is here already waits for an answer, and one with every level brings Amber.
local function welcome(colony: Colony, queen: Types.QueenDef, worth: number, egg: string?): Roll
	local queens = colony.data.queens
	local copies = queens.owned[queen.id] or 0
	local refund = if copies > 0 then worth else 0
	local full = copies >= Queens.LEVELS
	queens.met[queen.id] = true
	if copies == 0 then
		queens.owned[queen.id] = 1
	elseif not full then
		queens.pending = { id = queen.id, refund = refund }
	end
	colony:touch({ "queens" })
	if full then
		colony:give("amber", refund)
	end
	local result: Roll = {
		id = queen.id,
		duplicate = copies > 0,
		level = math.min(copies + 1, Queens.LEVELS),
		amber = refund,
		full = full,
		egg = egg,
	}
	colony:effect("queenRoll", result)
	return result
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
	local cost = if queens.freeRollUsed then Game.QUEEN_ROLL_COST else 0
	if not colony:spend("amber", cost) then
		return false, "Not enough Amber"
	end
	queens.freeRollUsed = true
	if queens.pending then
		answer(colony, true) -- who gets no answer stays: she can still be sold, a refund can't be undone
	end
	local queen = draw(Court.chances(queens.rolls, colony:stat("queen.luck"), queens.owned))
	queens.rolls += 1
	Bus.metric:Fire(colony, "roll", 1, queen.id)
	return true, welcome(colony, queen, Court.refund(queen, cost))
end

-- An egg is earned, so it needs no permission for paid random items, and it neither counts for Royal Favour nor uses it up.
local function hatchEgg(colony: Colony, kind: string): (boolean, any?)
	local egg = Eggs.byId[kind]
	local count = colony.data.eggs[kind] or 0
	if not egg or count < 1 then
		return false, "You have no such egg"
	elseif not BuildingService.hasBuilt(colony, "queens_court") then
		return false, "Build a Queen's Court first"
	end
	if colony.data.queens.pending then
		answer(colony, true)
	end
	colony:set({ "eggs", kind }, if count > 1 then count - 1 else nil)
	local queen = draw(Court.eggChances(egg.least, colony:stat("queen.luck")))
	return true, welcome(colony, queen, Court.eggRefund(queen), kind)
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

local function sell(colony: Colony, id: string): (boolean, any?)
	local queens = colony.data.queens
	local queen, copies = Queens.byId[id], queens.owned[id]
	if not queen or not copies then
		return false, "She isn't at your court"
	end
	local crowned = table.find(queens.equipped, id)
	if copies > 1 then
		queens.owned[id] = copies - 1
	else
		if crowned then
			table.remove(queens.equipped, crowned)
		end
		queens.owned[id] = nil
	end
	colony:touch({ "queens" })
	if crowned then
		apply(colony)
	end
	local price = Queens.sell[queen.rarity]
	colony:give("amber", price, "queen_sold")
	return true, price
end

function QueenService.Start()
	Bus.joined:Connect(function(colony: Colony)
		apply(colony)
		giveCourt(colony)
		checkPolicy(colony)
	end)
	Bus.researchDone:Connect(giveCourt)
	Bus.metric:Connect(function(colony: Colony, metric: string)
		if metric == "capture" then
			task.defer(giveEgg, colony) -- once it has been counted
		end
	end)
	Bus.leaving:Connect(function(colony: Colony)
		allowed[colony] = nil
		applied[colony] = nil
	end)
	Bus.modifiers:Connect(function(colony: Colony)
		local slots = math.floor(colony:stat("queen.slots"))
		colony:derive("queenSlots", slots)
		colony:derive("queenLuck", colony:stat("queen.luck"))
		colony:derive("shopLuck", colony:stat("shop.luck"))
		if applied[colony] and applied[colony] ~= slots then
			apply(colony)
		end
	end)
	ColonyService.handle("RollQueen", rollQueen)
	ColonyService.handle("HatchEgg", hatchEgg)
	ColonyService.handle("AnswerQueen", answer)
	ColonyService.handle("EquipQueen", equip)
	ColonyService.handle("SellQueen", sell)
end
return QueenService
