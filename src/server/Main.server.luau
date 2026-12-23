--!strict
-- Boot order matters: a service may only require services above it. Init runs for all of them before any Start.
local Services = script.Parent.Services
local ORDER = {
	"ColonyService",
	"CharacterService",
	-- economy
	"BuildingService",
	"IndexService",
	"MarketService",
	"ProductionService",
	"ShopService",
	"ResearchService",
	"QueenService",
	"CraftService",
	"QuestService",
	"DailyService",
	"MonetizationService",
	"GoalService",
	"SocialService",
	"HourlyService",
	"BonusService",
	"ChallengeService",
	"TrialService",
	-- war
	"UnitService",
	"TerritoryService",
	"ArmyService",
	"EventService",
	"SupercolonyService",
	"BotService",
	-- presentation and bookkeeping
	"WorldService",
	"LeaderboardService",
	"FunnelService",
	"TrackService",
	"BadgeService",
	"DevService", -- does nothing outside Studio
	"TrailerService", -- does nothing outside the place the trailer is filmed in
}

local loaded: { { name: string, module: any } } = {}
for _, name in ORDER do
	local module = Services:FindFirstChild(name)
	if module then
		table.insert(loaded, { name = name, module = (require :: any)(module) })
	else
		warn("[Main] missing service " .. name)
	end
end
for _, s in loaded do
	if s.module.Init then
		s.module.Init()
	end
end
for _, s in loaded do
	if s.module.Start then
		task.spawn(s.module.Start)
	end
end
