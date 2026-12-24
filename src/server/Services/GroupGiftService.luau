--!strict
-- The gift beside the gate: every half hour for members of the game's group. Whether somebody liked the game can't be
-- asked of Roblox, so the card asks for that and only the group is checked.
local GroupService = game:GetService("GroupService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Gift = require(Shared.Config.GroupGift)
local Territories = require(Shared.Config.Territories)
local Economy = require(Shared.Logic.Economy)
local Pick = require(Shared.Logic.Pick)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local BuildingService = require(script.Parent.BuildingService)
local ColonyService = require(script.Parent.ColonyService)
local HourlyService = require(script.Parent.HourlyService)
local MonetizationService = require(script.Parent.MonetizationService)
type Colony = ColonyService.Colony

local GroupGiftService = {}
local random = Random.new()
local asking: { [Colony]: boolean } = {}

-- 0 = none, and everybody counts as a member (Studio only); nil = there is no gift.
function GroupGiftService.group(): number?
	if Gift.GROUP ~= 0 then
		return Gift.GROUP
	elseif game.CreatorType == Enum.CreatorType.Group and game.CreatorId ~= 0 then
		return game.CreatorId
	end
	return if RunService:IsStudio() then 0 else nil
end

-- Yields. nil when Roblox can't say. The quick question remembers its answer for a whole visit, so whoever joined a
-- moment ago is looked for in the list of their groups.
local function isMember(player: Player, group: number): boolean?
	if group == 0 then
		return true
	end
	local ok, member = pcall(function(): any
		return player:IsInGroupAsync(group :: any)
	end)
	if ok and member then
		return true
	end
	local listed, groups = pcall(function(): any
		return GroupService:GetGroupsAsync(player.UserId :: any)
	end)
	if not listed then
		return if ok then false else nil
	end
	for _, row in groups do
		if row.Id == group then
			return true
		end
	end
	return false
end

local function near(colony: Colony): boolean
	local character = colony.player.Character
	if not character then
		return false
	end
	local at = Territories.plotCFrame(tonumber(colony.slot) :: number) * Gift.AT
	return ((character:GetPivot().Position - at) * Vector3.new(1, 0, 1)).Magnitude <= Gift.REACH
end

local function open(colony: Colony): any
	local count = colony.data.groupGift.count
	local first = count == 0
	local box = if first then Gift.first else Gift.later
	local prizes: { Gift.Prize } = if first
		then Gift.first.prizes
		else {
			(Pick.weighted(Gift.later.one, function(row)
				return row.weight
			end, random:NextNumber()) :: any).prize,
		}
	local sugar = Economy.packSugar(colony.data, box.sugar, box.hours)
	colony:set({ "groupGift" }, { readyAt = Clock.now() + Gift.WAIT, count = count + 1 })
	colony:give("sugar", sugar)
	for _, prize in prizes do
		if prize.amber then
			colony:give("amber", prize.amber)
		elseif prize.building then
			BuildingService.addItem(colony, prize.building, 1, true)
		elseif prize.boost then
			MonetizationService.addBoost(colony, prize.boost, prize.seconds or 0)
		end
	end
	return { sugar = sugar, prizes = prizes, first = first }
end

function GroupGiftService.ready(colony: Colony)
	colony:set({ "groupGift", "readyAt" }, Clock.now())
end

function GroupGiftService.Start()
	Bus.settled:Connect(function(colony: Colony)
		if colony.wild then
			return
		end
		colony:derive("giftGroup", GroupGiftService.group())
		if colony.data.groupGift.readyAt == 0 then
			GroupGiftService.wait(colony)
		end
	end)
	Bus.left:Connect(function(colony: Colony)
		asking[colony] = nil
	end)
	-- Result: { sugar, prizes, first }, or "join" for whoever isn't in the group.
	ColonyService.handle("ClaimGroupGift", function(colony)
		local group = GroupGiftService.group()
		if not group or HourlyService.learning(colony) then
			return false, "Not yet"
		elseif Clock.now() < colony.data.groupGift.readyAt then
			return false, "It isn't ready yet"
		elseif not near(colony) then
			return false, "Go to the gift beside your gate"
		elseif asking[colony] then
			return false, "One moment"
		end
		asking[colony] = true
		local member = isMember(colony.player, group)
		asking[colony] = nil
		if ColonyService.get(colony.player) ~= colony or Clock.now() < colony.data.groupGift.readyAt then
			return false, "It isn't ready yet"
		elseif member == nil then
			return false, "Roblox didn't answer. Try again!"
		elseif not member then
			return false, "join"
		end
		return true, open(colony)
	end)
end

function GroupGiftService.wait(colony: Colony)
	colony:set({ "groupGift", "readyAt" }, Clock.now() + Gift.FIRST)
end
return GroupGiftService
