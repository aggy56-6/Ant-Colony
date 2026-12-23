--!strict
-- The Tinker Burrow: timed recipes that turn materials and spare buildings into upgraded ones.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Recipes = require(Shared.Config.Recipes)
local Materials = require(Shared.Config.Materials)
local Buildings = require(Shared.Config.Buildings)
local Economy = require(Shared.Logic.Economy)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local ColonyService = require(script.Parent.ColonyService)
local BuildingService = require(script.Parent.BuildingService)
type Colony = ColonyService.Colony

local CraftService = {}

-- Unlocked tiers are stored as claims "craftTier2", "craftTier3".
local function tierUnlocked(colony: Colony, tier: number): boolean
	return tier == 1 or colony.data.claims["craftTier" .. tier] == true
end

local function craft(colony: Colony, id: string): (boolean, any?)
	local recipe = Recipes.byId[id]
	local data = colony.data
	if not recipe then
		return false, "Unknown recipe"
	elseif not BuildingService.hasBuilt(colony, "tinker_burrow") then
		return false, "Build a Tinker Burrow first"
	elseif not tierUnlocked(colony, recipe.tier) then
		return false, `Unlock tier {recipe.tier} first`
	end
	local slot: string? = nil
	for i = 1, math.floor(colony:stat("craft.slots")) do
		if not data.crafting[tostring(i)] then
			slot = tostring(i)
			break
		end
	end
	if not slot then
		return false, "Every workbench is busy"
	end
	for material, amount in recipe.materials do
		if (data.materials[material] or 0) < amount then
			return false,
				if Economy.held(recipe.materials) > colony:stat("goods.cap")
					then "Your stores are too small for this. Learn a bigger pantry!"
					else `Not enough {Materials.byId[material].name}`
		end
	end
	for building, amount in recipe.buildings do
		if (data.inventory[building] or 0) < amount then
			return false, `Needs a {Buildings.get(building).name} in your inventory`
		end
	end
	if not colony:spend("sugar", recipe.sugar) then
		return false, "Not enough Sugar"
	end
	for material, amount in recipe.materials do
		BuildingService.addMaterial(colony, material, -amount)
	end
	for building, amount in recipe.buildings do
		BuildingService.addItem(colony, building, -amount)
	end
	colony:set({ "crafting", slot }, {
		recipe = id,
		doneAt = Clock.now() + recipe.time / colony:stat("craft.speed"),
	})
	return true, slot
end

local function claim(colony: Colony, slot: string): (boolean, any?)
	local job = colony.data.crafting[slot]
	if not job then
		return false, "Nothing on that workbench"
	elseif Clock.now() < job.doneAt then
		return false, "Not finished yet"
	end
	colony:set({ "crafting", slot }, nil)
	local recipe = Recipes.byId[job.recipe]
	if not recipe then
		return false, "That recipe is gone"
	end
	BuildingService.addItem(colony, recipe.gives, 1)
	Bus.metric:Fire(colony, "craft", 1, recipe.id)
	return true, recipe.gives
end

function CraftService.Start()
	Bus.modifiers:Connect(function(colony: Colony)
		colony:derive("craftSlots", math.floor(colony:stat("craft.slots")))
	end)
	ColonyService.handle("Craft", craft)
	ColonyService.handle("ClaimCraft", claim)
	ColonyService.handle("UnlockCraftTier", function(colony, tier)
		if not BuildingService.hasBuilt(colony, "tinker_burrow") then
			return false, "Build a Tinker Burrow first"
		elseif tierUnlocked(colony, tier) then
			return false, "Already unlocked"
		elseif not tierUnlocked(colony, tier - 1) then
			return false, `Unlock tier {tier - 1} first`
		elseif not colony:spend("sugar", Recipes.tierCost[tier]) then
			return false, "Not enough Sugar"
		end
		colony:set({ "claims", "craftTier" .. tier }, true)
		return true
	end)
end
return CraftService
