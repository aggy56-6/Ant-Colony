--!strict
-- Starting over by choice. The change happens in one step without a pause and is saved at once, so a crash leaves either
-- the old colony or the new one. For everything in the yard it is as if the colony moved out and back in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Config = require(Shared.Config.Prestige)
local Permanent = require(Shared.Logic.Permanent)
local Prestige = require(Shared.Logic.Prestige)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local Rebirth = require(Server.Data.Rebirth)
local BuildingService = require(script.Parent.BuildingService)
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

-- Hands out every reward of the roadmap up to this level that was not paid yet. The first ones were reached before there
-- was a roadmap.
local function pay(colony: Colony): number
	local data = colony.data
	local paid = data.prestige.paid
	for level = paid + 1, math.min(data.prestige.level, #Config.ROADMAP) do
		local reward = Config.ROADMAP[level]
		colony:set({ "prestige", "paid" }, level)
		for id, count in reward.buildings or {} :: { [string]: number } do
			BuildingService.addItem(colony, id, count, true)
		end
		for kind, count in reward.eggs or {} :: { [string]: number } do
			colony:set({ "eggs", kind }, (data.eggs[kind] or 0) + count)
		end
	end
	return data.prestige.paid - paid
end

-- Yields only to save, at the very end. `free` = whether it was earned doesn't matter. `keep` = the building that goes
-- into the permanent stash.
function PrestigeService.perform(colony: Colony, free: boolean?, keep: string?): (boolean, any?)
	if not free and not Prestige.ready(colony.data) then
		return false, "You haven't earned enough Sugar yet"
	elseif MinigameService.playing(colony) then
		return false, "Finish your game first"
	elseif not MonetizationService.isSettled(colony) then
		return false, "Still loading"
	end
	local picked = if keep == Permanent.NOTHING then nil else keep
	if not free or picked then
		local choices = Permanent.choices(colony.data)
		local found = false
		for _, choice in choices do
			found = found or choice.id == picked
		end
		if picked and not found then
			return false, "You can't keep that one"
		elseif not keep and #choices > 0 then
			return false, "Pick a building to keep first"
		end
	end
	ChallengeService.look(colony) -- how far it came counts, although it is gone in a moment
	MinigameService.settlePrize(colony) -- it is worth what the colony earns now
	local from = colony.data.prestige.level
	-- Before anything changes: the player's film begins with the yard as it was.
	colony:effect("prestige", { from = from, level = from + 1 })
	ColonyService.startOver(colony, function()
		for field, value in Rebirth.changes(colony.data, Clock.now(), picked) do
			colony:set({ field }, value)
		end
		colony:set({ "digFocus" }, nil)
		colony:derive("away", nil)
		publish(colony)
		pay(colony)
	end)
	ShopService.newShelves(colony)
	Bus.metric:Fire(colony, "prestige", 1)
	ColonyService.save(colony)
	return true, { level = from + 1 }
end

function PrestigeService.Start()
	Bus.joined:Connect(publish)
	Bus.ready:Connect(function(colony: Colony)
		local missed = pay(colony)
		if missed > 0 then
			colony:toast(
				"reward",
				if missed == 1
					then "Your prestige reward is here! Look in your Stash and Queens"
					else `{missed} prestige rewards are here! Look in your Stash and Queens`
			)
		end
	end)
	ColonyService.handle("Prestige", function(colony, keep)
		return PrestigeService.perform(colony, false, keep)
	end)
end
return PrestigeService
