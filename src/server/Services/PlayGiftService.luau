--!strict
-- Counts the minutes played today and hands out the gifts for them. The rules live in Config/PlayGifts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local PlayGifts = require(Shared.Config.PlayGifts)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local World = require(Server.World)
local BuildingService = require(script.Parent.BuildingService)
local ColonyService = require(script.Parent.ColonyService)
local MonetizationService = require(script.Parent.MonetizationService)
type Colony = ColonyService.Colony

local TUTORIAL_DONE = 100 -- value of the "tutorial" setting once it is over
local LAST = PlayGifts.list[#PlayGifts.list].at * 60
local PlayGiftService = {}
local here: { [Colony]: boolean } = {} -- their client is ready: they see what happens

local function open(colony: Colony, index: number): PlayGifts.Haul
	local haul = PlayGifts.haul(colony.data, index, World.root.market.prices)
	local building = if haul.buildings then next(haul.buildings) else nil
	local egg = if haul.eggs then next(haul.eggs) else nil
	colony:set({ "playGifts", "claimed", PlayGifts.key(index) }, building or egg or PlayGifts.NOTHING)
	if haul.sugar then
		colony:give("sugar", haul.sugar)
	end
	if haul.amber then
		colony:give("amber", haul.amber)
	end
	if building then
		BuildingService.addItem(colony, building, 1, true)
	end
	for key, seconds in haul.boosts or {} :: { [string]: number } do
		MonetizationService.addBoost(colony, key, seconds)
	end
	if egg then
		colony:set({ "eggs", egg }, (colony.data.eggs[egg] or 0) + 1)
	end
	Bus.metric:Fire(colony, "playGift", 1)
	return haul
end

-- A new day starts the row again. What was earned but not opened is handed over rather than lost.
local function turn(colony: Colony)
	local today = PlayGifts.today(Clock.now())
	if colony.data.playGifts.day >= today then
		return
	end
	local n = 0
	for index in PlayGifts.list do
		if PlayGifts.ready(colony.data, index) then
			open(colony, index)
			n += 1
		end
	end
	colony:set({ "playGifts" }, { day = today, seconds = 0, claimed = {} })
	if n > 0 then
		colony:toast(
			"reward",
			if n == 1
				then "Your last gift was opened for you. New ones are here!"
				else `Your last {n} gifts were opened for you. New ones are here!`
		)
	end
end

function PlayGiftService.Start()
	Bus.ready:Connect(function(colony: Colony)
		here[colony] = true
	end)
	Bus.leaving:Connect(function(colony: Colony)
		here[colony] = nil
	end)
	Every(PlayGifts.TICK, function(colony)
		if not here[colony] or (tonumber(colony.data.settings.tutorial) or 0) < TUTORIAL_DONE then
			return
		end
		turn(colony)
		local seconds = colony.data.playGifts.seconds
		if seconds < LAST then
			colony:set({ "playGifts", "seconds" }, math.min(LAST, seconds + PlayGifts.TICK))
		end
	end)
	ColonyService.handle("ClaimPlayGift", function(colony, index)
		if PlayGifts.claimed(colony.data, index) then
			return false, "Already claimed"
		elseif not PlayGifts.ready(colony.data, index) then
			return false, "Not ready yet"
		end
		return true, { index = index, haul = open(colony, index) }
	end)
end
return PlayGiftService
