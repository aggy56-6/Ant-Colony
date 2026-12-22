--!strict
-- Hands out the daily calendar. The rules live in Config/Daily, which the client reads too.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Daily = require(Shared.Config.Daily)
local Clock = require(Shared.Util.Clock)
local World = require(script.Parent.Parent.World)
local BuildingService = require(script.Parent.BuildingService)
local ColonyService = require(script.Parent.ColonyService)

local DailyService = {}
function DailyService.Start()
	ColonyService.handle("ClaimDaily", function(colony)
		local data = colony.data
		if not Daily.ready(data, Clock.now()) then
			return false, "Come back tomorrow"
		end
		local index = Daily.next(data)
		local day = Daily.days[index]
		local sugar = Daily.sugar(day, data, World.root.market.prices)
		colony:set({ "daily" }, { day = Daily.today(Clock.now()), claimed = data.daily.claimed + 1 })
		if sugar > 0 then
			colony:give("sugar", sugar)
		end
		if day.amber then
			colony:give("amber", day.amber)
		end
		if day.building then
			BuildingService.addItem(colony, day.building, 1)
		end
		return true, { index = index, sugar = sugar, amber = day.amber, building = day.building }
	end)
end
return DailyService
