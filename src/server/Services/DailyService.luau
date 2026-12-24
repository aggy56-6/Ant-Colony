--!strict
-- Hands out the daily calendar. The rules live in Config/Daily, which the client reads too.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Daily = require(Shared.Config.Daily)
local Clock = require(Shared.Util.Clock)
local World = require(script.Parent.Parent.World)
local BuildingService = require(script.Parent.BuildingService)
local ColonyService = require(script.Parent.ColonyService)
local MemberService = require(script.Parent.MemberService)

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
		local instead = Daily.instead(day, data)
		local amber = instead or day.amber
		if amber then
			colony:give("amber", amber)
		end
		local building = if instead then nil else day.building
		if building then
			BuildingService.addItem(colony, building, 1, true)
		end
		local extra = MemberService.gift(colony) -- so that no subscriber has to remember it
		if extra > 0 then
			colony:toast("reward", `Member gift: +{extra} Amber`)
		end
		local have = if day.star then Daily.set(day, data) else nil
		return true, { index = index, sugar = sugar, amber = amber, building = building, have = have }
	end)
end
return DailyService
