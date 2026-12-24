--!strict
-- Starting over by choice. The change happens in one step without a pause and is saved at once, so a crash leaves either
-- the old colony or the new one. For everything in the yard it is as if the colony moved out and back in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Prestige = require(Shared.Logic.Prestige)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local Rebirth = require(Server.Data.Rebirth)
local ChallengeService = require(script.Parent.ChallengeService)
local ColonyService = require(script.Parent.ColonyService)
local MinigameService = require(script.Parent.MinigameService)
local MonetizationService = require(script.Parent.MonetizationService)
local ShopService = require(script.Parent.ShopService)
type Colony = ColonyService.Colony

local PrestigeService = {}

local function publish(colony: Colony)
	local level = colony.data.prestige.level
	colony:setSource("prestige", Prestige.modifiers(level))
	World.set({ "plots", colony.slot, "prestige" }, if level > 0 then level else nil)
end

-- Yields only to save, at the very end. `free` = whether it was earned doesn't matter.
function PrestigeService.perform(colony: Colony, free: boolean?): (boolean, any?)
	if not free and not Prestige.ready(colony.data) then
		return false, "You haven't earned enough Sugar yet"
	elseif MinigameService.playing(colony) then
		return false, "Finish your game first"
	elseif not MonetizationService.isSettled(colony) then
		return false, "Still loading"
	end
	ChallengeService.look(colony) -- how far it came counts, although it is gone in a moment
	MinigameService.settlePrize(colony) -- it is worth what the colony earns now
	local from = colony.data.prestige.level
	ColonyService.startOver(colony, function()
		for field, value in Rebirth.changes(colony.data, Clock.now()) do
			colony:set({ field }, value)
		end
		colony:set({ "digFocus" }, nil)
		colony:derive("away", nil)
		publish(colony)
	end)
	ShopService.newShelves(colony)
	Bus.metric:Fire(colony, "prestige", 1)
	colony:effect("prestige", { from = from, level = from + 1 })
	ColonyService.save(colony)
	return true, { level = from + 1 }
end

function PrestigeService.Start()
	Bus.joined:Connect(publish)
	ColonyService.handle("Prestige", function(colony)
		return PrestigeService.perform(colony)
	end)
end
return PrestigeService
