--!strict
-- Boot order matters: a service may only require services above it. Init runs for all of them before any Start.
local Services = script.Parent.Services
local ORDER = {
	"ColonyService",
	"CharacterService",
	-- economy
	"MemberService", -- first, so that the time away is worked out with its benefits
	"BuildingService",
	"IndexService",
	"MarketService",
	"ProductionService",
	"WellService",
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
	"GroupGiftService",
	"RainService",
	"ChallengeService",
	"MinigameService",
	"TrialService",
	"PrestigeService",
	-- war
	"UnitService",
	"ProtectionService",
	"TerritoryService",
	"ArmyService",
	"SpellService",
	"EventService",
	"SupercolonyService",
	"BotService",
	"RaidService",
	"SpoilsService",
	-- presentation and bookkeeping
	"WorldService",
	"LeaderboardService",
	"FunnelService",
	"TrackService",
	"BadgeService",
	"DevService", -- its chat commands exist in Studio only
	"AdminService", -- the owner's console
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
