--!strict
-- Awards the badges in Config/Badges. Who has earned one is worked out from the save, so older saves get theirs as well;
-- what was awarded is remembered there (true), so that Roblox isn't asked again. Roblox's notice covers the bottom right of
-- a phone, where a new player's buttons are, so in the first minutes a badge is only noted (false) and comes afterwards.
local BadgeApi = game:GetService("BadgeService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Badges = require(ReplicatedStorage.Shared.Config.Badges)
local Walkthroughs = require(ReplicatedStorage.Shared.Config.Walkthroughs)
local Bus = require(script.Parent.Parent.Bus)
local Every = require(script.Parent.Parent.Every)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local LOOK = 5 -- seconds between looks at every colony
local PAUSE = 6 -- between two awards; Roblox allows far more, but each notice stays that long and they would pile up
local RETRY = 120 -- seconds after one that failed

local BadgeService = {}
local busy: { [Colony]: boolean } = {}
local after: { [Colony]: { [string]: number } } = {} -- badge key -> not again before

-- Yields. True when the player has it now.
local function award(player: Player, id: number): boolean
	local ran, awarded = pcall(BadgeApi.AwardBadgeAsync, BadgeApi, player.UserId :: any, id)
	if ran and awarded then
		return true
	end
	-- also refused when it was awarded before and that never reached the save
	local asked, owned = pcall(BadgeApi.UserHasBadgeAsync, BadgeApi, player.UserId :: any, id)
	return asked and owned == true
end

local function look(colony: Colony)
	if busy[colony] or not colony.ready then
		return
	end
	busy[colony] = true
	local pauses = after[colony] or {}
	after[colony] = pauses
	for _, badge in Badges do
		local mark = colony.data.badges[badge.key]
		local character = colony.player.Character
		local body = if character then character:GetPivot().Position else nil
		if
			badge.id ~= 0
			and not mark
			and os.clock() >= (pauses[badge.key] or 0)
			and (mark == false or badge.earned(colony.data, body))
		then
			if Walkthroughs.opening(colony.data) then
				if mark == nil then
					colony:set({ "badges", badge.key }, false) -- also what is only true for a moment, or before leaving
				end
				continue
			end
			local given = award(colony.player, badge.id)
			if ColonyService.get(colony.player) ~= colony then
				break
			elseif given then
				colony:set({ "badges", badge.key }, true)
			else
				pauses[badge.key] = os.clock() + RETRY
			end
			task.wait(PAUSE)
		end
	end
	busy[colony] = nil
end

function BadgeService.Start()
	if RunService:IsStudio() then
		return -- Roblox awards none there
	end
	Every(LOOK, look)
	Bus.left:Connect(function(colony: Colony)
		busy[colony], after[colony] = nil, nil
	end)
end
return BadgeService
