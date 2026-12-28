--!strict
-- Every name Roblox's analytics hears from this game: funnels, custom events and where Sugar and Amber come from and go.
-- Before the release anything here may change. After it, a renamed or reordered step makes the old and the new chart
-- unreadable: only add at the end. Limits: 10 funnels (FunnelService's onboarding counts as one), 100 event names, three
-- custom fields. How to read the charts: docs/ANALYTICS.md.
local Types = require(script.Parent.Parent.Types)
local Goals = require(script.Parent.Goals)

-- What a step may look at: the colony's state, the world, and what the player has open.
export type Look = { me: Types.PlayerState, world: Types.WorldState, doing: string }
export type Step = { name: string, reached: (Look) -> boolean }
export type Flow = { sku: string, kind: string }

-- Systems that may not be there yet: looked up by name, so that this file does not depend on them.
local prestige: any = script.Parent.Parent.Logic:FindFirstChild("Prestige")
local Prestige: any = if prestige then (require :: any)(prestige) else nil

local function has(map: { [any]: any }): boolean
	return next(map) ~= nil
end
local function stat(name: string, least: number): (Look) -> boolean
	return function(look)
		return (look.me.stats[name] or 0) >= least
	end
end
local function days(least: number): (Look) -> boolean
	return function(look)
		return (look.me.challenges.best.days or 0) >= least
	end
end
local function standing(id: string): (Look) -> boolean
	return function(look)
		for _, b in look.me.buildings do
			if b.id == id and b.built then
				return true
			end
		end
		return false
	end
end

-- How often this colony started over.
local function prestiges(least: number): (Look) -> boolean
	return function(look)
		local mine = (look.me :: any).prestige
		return mine ~= nil and mine.level >= least
	end
end
local function played(minutes: number): (Look) -> boolean
	return stat("play", minutes * 60)
end
local function goal(look: Look): boolean
	for _, def in Goals.list do
		if look.me.claims[Goals.claimKey(def.id)] then
			return true
		end
	end
	return false
end
local function crewed(least: number): (Look) -> boolean
	return function(look)
		local n = 0
		for _, b in look.me.buildings do
			n += if b.built and b.worker == true then 1 else 0
		end
		return n >= least
	end
end
local function skilled(look: Look): boolean
	return has(look.me.research.done)
end

local Tracking = {
	-- The tutorial, step by step: `key` in UI/Facts, counted when the player is shown it. Its own funnel, so that the
	-- onboarding funnel stays as it is.
	TUTORIAL = "FirstMinutes", -- "Tutorial" was the one from before workers had to move in
	tutorial = {
		"arrived", -- the save is loaded
		"game_ready", -- the loading screen is over
		"place",
		"dig",
		"still", -- which building brings workers?
		"placeChamber",
		"digChamber",
		"collect",
		"sell",
		"gift",
		"whichArmy", -- which building hatches soldiers?
		"barracks",
		"hatch",
		"camp",
		"march",
		"learn_conquered",
		"buyNext",
		"placeNext",
		"power", -- what the leaderboard says about the army
		"help", -- where Help is
		"done", -- the last card
		"finished",
	},
	-- Detours of a step above
	alias = { buyForager = "place", chamber = "placeChamber", buyBarracks = "barracks", give = "arrived" } :: { [string]: string },

	-- Once in a colony's life each, in this order; TrackService looks every few seconds.
	funnels = {
		-- What comes after the tutorial. A colony counts at a step as soon as it is there or at a later one.
		FirstHour = {
			{
				name = "tutorial_over",
				reached = function(look)
					return look.me.settings.tutorial == 100
				end,
			},
			{ name = "second_forager_works", reached = crewed(2) },
			{ name = "first_goal_claimed", reached = goal },
			{ name = "first_skill", reached = skilled },
			{ name = "second_place", reached = stat("capture", 2) },
			{ name = "played_30_minutes", reached = played(30) },
			{ name = "played_60_minutes", reached = played(60) },
		},
		Prestige = {
			{
				name = "in_sight",
				reached = function(look)
					return Prestige ~= nil and Prestige.near(look.me)
				end,
			},
			{
				name = "can_prestige",
				reached = function(look)
					return Prestige ~= nil and Prestige.ready(look.me)
				end,
			},
			{
				name = "opened_it_ready",
				reached = function(look)
					return look.doing == "prestige" and Prestige ~= nil and Prestige.ready(look.me)
				end,
			},
			{ name = "did_it", reached = prestiges(1) },
			{ name = "did_it_twice", reached = prestiges(2) },
			{ name = "did_it_five_times", reached = prestiges(5) },
		},
		FirstWar = {
			{ name = "built_barracks", reached = stat("build:barracks", 1) },
			{
				name = "sent_army",
				reached = function(look)
					return look.me.claims.step_sent_army == true
				end,
			},
			{ name = "took_a_place", reached = stat("capture", 1) },
			{ name = "took_a_garrison", reached = stat("capture:PebbleGarrison", 1) },
			{
				name = "took_a_well_lab_or_fort",
				reached = function(look)
					local s = look.me.stats
					return (s["capture:DewWell"] or s["capture:FlowerLab"] or s["capture:StumpFort"]) ~= nil
				end,
			},
			{ name = "took_the_picnic", reached = stat("capture:Picnic", 1) },
		},
		NightMarket = {
			{
				name = "was_here_at_night",
				reached = function(look)
					return look.world.nightMarket.open and look.me.settings.tutorial == 100
				end,
			},
			{
				name = "opened_the_stall",
				reached = function(look)
					return look.doing == "nightMarket"
				end,
			},
			{ name = "bought_something", reached = stat("night", 1) },
			{ name = "bought_five", reached = stat("night", 5) },
		},
		Queens = {
			{
				name = "learned_the_court",
				reached = function(look)
					return look.me.research.done.royal_court == true
				end,
			},
			{ name = "built_the_court", reached = standing("queens_court") },
			{
				name = "first_queen",
				reached = function(look)
					return has(look.me.queens.met)
				end,
			},
			{
				name = "crowned_one",
				reached = function(look)
					return has(look.me.queens.equipped)
				end,
			},
			{ name = "rolled_ten", reached = stat("roll", 10) },
		},
		-- Different days with five minutes of play, not days in a row
		ComeBack = {
			{ name = "day_1", reached = days(1) },
			{ name = "day_2", reached = days(2) },
			{ name = "day_3", reached = days(3) },
			{ name = "day_7", reached = days(7) },
			{ name = "day_14", reached = days(14) },
			{ name = "day_30", reached = days(30) },
		},
	} :: { [string]: { Step } },

	-- Every visit to the Robux shop is a run of its own.
	SHOP = "RobuxShop",
	shop = { "opened", "looked", "prompt", "bought" },
	SHOPS = { premium = true, passes = true } :: { [string]: boolean }, -- what counts as that shop in `doing`
	LOOKED = 3, -- seconds in the shop that count as looking
	-- Every card that suggests a pass, too; its third field is the pass.
	CARD = "PassCard",
	card = { "shown", "tapped", "prompt", "bought" },

	-- Things worth knowing the moment of: once in a colony's life each, with the minutes played until then. Unlike the
	-- steps of a funnel none of them stands for another.
	milestones = {
		{ name = "goal claimed", reached = goal },
		{ name = "five buildings bought", reached = stat("buy", 5) },
		{ name = "skill learned", reached = skilled },
		{ name = "second place", reached = stat("capture", 2) },
		{ name = "boss beaten", reached = stat("boss", 1) },
		{ name = "Ant Game played", reached = stat("game", 1) },
		{
			name = "queen met",
			reached = function(look)
				return has(look.me.queens.met)
			end,
		},
		{
			name = "spell cast",
			reached = function(look)
				local spells = (look.me :: any).spells
				return spells ~= nil and spells.cast >= 1
			end,
		},
		{
			name = "supercolony joined",
			reached = function(look)
				return look.me.supercolony.id ~= nil
			end,
		},
		{ name = "prestige", reached = prestiges(1) },
		{
			name = "group gift opened",
			reached = function(look)
				return look.me.groupGift.count > 0
			end,
		},
		{
			name = "member",
			reached = function(look)
				return look.me.derived.member
			end,
		},
		{ name = "play gift opened", reached = stat("playGift", 1) },
	} :: { Step },

	events = {
		visit = "Visit", -- value: days since the first visit; fields: device, stage, age
		quit = "SessionEnd", -- value: minutes; fields: doing, stage, length
		lost = "LeftWhileLoading", -- value: seconds waited
		moments = "LastMoments", -- sent with SessionEnd, same value; fields: trouble, last thing done, length
		firstEnd = "FirstVisitEnd", -- value: minutes; fields: step of FirstHour reached, length, device
		second = "SecondVisit", -- the first one on another day. value: days since the first; fields: the same, of that first visit
		milestone = "Milestone", -- value: minutes played; fields: name, device
		walk = "Walkthrough", -- value: steps done; fields: which one, what happened, device
		rain = "AmberRain", -- value: Amber got; fields: "saw it" | "collected", how far, device
		skipped = "TutorialSkipped", -- value: seconds since joining; fields: step, device
		offered = "OfferShown", -- the next three have the price as value; fields: product, stage, device
		bought = "OfferBought",
		refused = "OfferClosed",
		prestige = "Prestiged", -- value: the level reached; fields: hours of play (as the save counts them), device
	},

	walks = { "offered", "started", "finished", "put_off" }, -- what may happen to a walkthrough
	TROUBLE_SECONDS = 180, -- after this long something bad is forgotten
	-- Requests that are no deed of the player's
	silent = { Track = true, Ready = true, SetSetting = true, Admin = true } :: { [string]: boolean },

	-- What the client may say the player has open or is busy with. "tutorial_<step>" is allowed too. A screen that is not
	-- listed is not counted; a test compares this with UI/Screens.
	doing = {
		"admin",
		"film",
		"idle", -- no input for a while
		"walking",
		"overhead", -- the War Table's view
		"place",
		"move",
		"land",
		"hammer",
		"allies",
		"colony",
		"craft",
		"daily",
		"games",
		"gifts", -- the row for the minutes played today
		"index",
		"inventory",
		"nightMarket",
		"passes", -- that tab of the shop
		"premium",
		"prestige",
		"queens",
		"quests",
		"research",
		"sell",
		"settings",
		"shop",
		"supercolony",
		"trial", -- a run of Last Ant Standing
	},
	devices = { "phone", "tablet", "computer", "console" },

	-- How far a colony is, by Sugar ever earned. Few and wide, so that every bar in a chart has people in it.
	stages = {
		{ name = "1 new", from = 0 },
		{ name = "2 earned 10K", from = 1e4 },
		{ name = "3 earned 1M", from = 1e6 },
		{ name = "4 earned 100M", from = 1e8 },
		{ name = "5 earned 10B", from = 1e10 },
		{ name = "6 earned 1T", from = 1e12 },
	},
	lengths = { -- of a visit, in minutes
		{ name = "1 under 1 min", from = 0 },
		{ name = "2 1 to 5 min", from = 1 },
		{ name = "3 5 to 15 min", from = 5 },
		{ name = "4 15 to 60 min", from = 15 },
		{ name = "5 over an hour", from = 60 },
	},
	ages = { -- days since the first visit
		{ name = "1 first day", from = 0 },
		{ name = "2 day 1", from = 1 },
		{ name = "3 days 2 to 6", from = 2 },
		{ name = "4 days 7 to 29", from = 7 },
		{ name = "5 day 30 and later", from = 30 },
	},

	-- Money is added up and sent this often, one event for each line below that moved.
	MONEY_SECONDS = 300,
	-- By the service that called give() or spend(), or by the reason it named. `kind` is one of Roblox's transaction types.
	sources = {
		MarketService = { sku = "sales", kind = "Gameplay" },
		QuestService = { sku = "daily_quests", kind = "Gameplay" },
		HourlyService = { sku = "hourly_quests", kind = "Gameplay" },
		ChallengeService = { sku = "challenges", kind = "Gameplay" },
		GoalService = { sku = "goals", kind = "Gameplay" },
		MinigameService = { sku = "prize_wheel", kind = "Gameplay" },
		TrialService = { sku = "last_ant_standing", kind = "Gameplay" },
		BonusService = { sku = "amber_drops", kind = "Gameplay" },
		RainService = { sku = "amber_rain", kind = "Gameplay" },
		EventService = { sku = "bosses", kind = "Gameplay" },
		BotService = { sku = "wild_colonies", kind = "Gameplay" },
		RivalService = { sku = "rival", kind = "Gameplay" },
		DailyService = { sku = "calendar", kind = "TimedReward" },
		PlayGiftService = { sku = "play_gifts", kind = "TimedReward" },
		GroupGiftService = { sku = "group_gift", kind = "TimedReward" },
		MemberService = { sku = "member_gift", kind = "TimedReward" },
		ProductionService = { sku = "amber_seeps", kind = "TimedReward" },
		QueenService = { sku = "duplicate_queens", kind = "Gameplay" },
		queen_sold = { sku = "sold_queens", kind = "Shop" },
		ShopService = { sku = "codes", kind = "Gameplay" },
		BuildingService = { sku = "sold_buildings", kind = "Shop" },
		SupercolonyService = { sku = "supercolony", kind = "Gameplay" },
		welcome = { sku = "welcome_gift", kind = "Onboarding" },
		robux = { sku = "robux", kind = "IAP" },
	} :: { [string]: Flow },
	sinks = {
		ShopService = { sku = "buildings", kind = "Shop" },
		BuildingService = { sku = "land", kind = "Shop" },
		ResearchService = { sku = "research", kind = "Shop" },
		CraftService = { sku = "crafting", kind = "Shop" },
		WellService = { sku = "wishing_well", kind = "Shop" },
		QueenService = { sku = "queens", kind = "Shop" },
		SupercolonyService = { sku = "supercolony", kind = "Shop" },
	} :: { [string]: Flow },
}

-- The row of `stages`, `lengths` or `ages` that a value falls in.
function Tracking.band(rows: { { name: string, from: number } }, value: number): string
	local name = rows[1].name
	for _, row in rows do
		name = if value >= row.from then row.name else name
	end
	return name
end

return Tracking
