--!strict
-- Reports how far each new player gets through the first minutes, for Analytics > Funnels > Onboarding. Steps are small
-- on purpose: a drop between two of them names the exact thing that lost people. Never reorder or renumber them.
local AnalyticsService = game:GetService("AnalyticsService")
local Server = script.Parent.Parent
local Bus = require(Server.Bus)
local ColonyService = require(script.Parent.ColonyService)
local TrackService = require(script.Parent.TrackService)
type Colony = ColonyService.Colony

local STEPS = {
	"joined",
	"placed_forager",
	"collected",
	"sold",
	"opened_gift",
	"built_barracks",
	"sent_army",
	"captured_camp",
	"bought_building",
	"researched",
	"played_10_minutes",
}
local DEVICE_WAIT = 10 -- seconds for the client to say what it runs on
local FunnelService = { STEPS = STEPS }

-- Each step counts once in a colony's life, and the first one goes first. All carry the device, to break the chart down by.
local function reach(colony: Colony, name: string)
	local key = "step_" .. name
	if colony.data.claims[key] then
		return
	end
	if name ~= "joined" then
		reach(colony, "joined")
	end
	colony:set({ "claims", key }, true)
	local fields: any = { CustomField01 = TrackService.device(colony) }
	task.spawn(function()
		pcall(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(
				colony.player,
				table.find(STEPS, name) :: number,
				name,
				fields
			)
		end)
	end)
end
FunnelService.reach = reach

function FunnelService.Start()
	Bus.ready:Connect(function(colony: Colony)
		for _ = 1, DEVICE_WAIT do
			if TrackService.device(colony) == "unknown" and colony.player.Parent then
				task.wait(1)
			end
		end
		if colony.player.Parent then
			reach(colony, "joined")
		end
	end)
	Bus.leaving:Connect(function(colony: Colony)
		reach(colony, "joined") -- gone before it was known
	end)
	Bus.metric:Connect(function(colony: Colony, metric: string, _amount: number, arg: string?)
		local stats = colony.data.stats
		if metric == "collect" then
			reach(colony, "collected")
		elseif metric == "earn" then
			reach(colony, "sold")
		elseif metric == "capture" then
			reach(colony, "captured_camp")
		elseif metric == "build" and arg == "forager" then
			reach(colony, "placed_forager")
		elseif metric == "build" and arg == "barracks" then
			reach(colony, "built_barracks")
		elseif metric == "buy" then
			reach(colony, "bought_building")
		elseif metric == "research" then
			reach(colony, "researched")
		elseif metric == "play" and (stats.play or 0) >= 600 then
			reach(colony, "played_10_minutes")
		end
	end)
	Bus.giftOpened:Connect(function(colony: Colony)
		reach(colony, "opened_gift")
	end)
	Bus.armySent:Connect(function(colony: Colony)
		reach(colony, "sent_army")
	end)
end
return FunnelService
