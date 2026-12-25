-- lune run tools/amber [days] [seed] [army]   What free Amber a casual (1 h a day) and an active player (4 h a day) earn.
-- The colony is played by tests/support/bot, everything that can be claimed is claimed, and the war is a modest script:
-- a handful of places each visit, one boss an hour. `army` is the one taken into Last Ant Standing, a number in
-- tests/support/contender (4 = mid game, 5 = late; 0 = none). Read it after changing any Amber reward.
local process = require("@lune/process")
local Bot = require("../tests/support/bot")
local Contender = require("../tests/support/contender")

local DAYS = tonumber(process.args[1]) or 7
local SEED = tonumber(process.args[2]) or 1
local ARMY = tonumber(process.args[3]) or 4
-- Minutes into a visit, place, kind, soldiers beaten there. After these, one more place every half hour.
local WAR = {
	{ 6, "twig_1", "TwigCamp", 4 },
	{ 12, "pebble_1", "PebbleGarrison", 15 },
	{ 20, "twig_2", "TwigCamp", 4 },
	{ 26, "pebble_2", "PebbleGarrison", 15 },
	{ 36, "dew_1", "DewWell", 24 },
	{ 50, "stump_1", "StumpFort", 30 },
}
local LATER = { "FlowerLab", "DewWell", "PebbleGarrison", "StumpFort" }
local FIRST_HOUR_OF_LAND = 0.4 -- the share of the script a colony manages on its first day
local BOSS_AMBER = 22 -- 15 to 60 for each boss; one shows up in about three hours of four
-- Last Ant Standing: how often somebody who is there while the mound is open goes in, and with what skill
local TRIAL = { share = 0.6, skill = "average" }
local SEEPS = { count = 2, from = 2 } -- bought after this day
local PLAYERS = {
	{ name = "casual, 1 h a day", visits = { { 18.2, 19.2 } } },
	{ name = "active, 4 h a day", visits = { { 9.1, 10.6 }, { 17.2, 19.7 } } },
}
local ORDER = {
	"daily quests",
	"quest track",
	"calendar",
	"goals",
	"bosses",
	"hourly quests",
	"hourly bonus",
	"challenges",
	"amber drops",
	"first land",
	"last ant",
	"amber seeps",
}

local function dice(seed)
	local v = seed * 7919 + 1
	return function()
		v = v * 48271 % 2147483647
		return v / 2147483647
	end
end

for _, who in PLAYERS do
	local visits = {}
	for day = 0, DAYS - 1 do
		for _, v in who.visits do
			table.insert(visits, { day * 24 + v[1] - who.visits[1][1], day * 24 + v[2] - who.visits[1][1] })
		end
	end
	local earned = {} -- [source][day]
	local function note(source, day, amount)
		earned[source] = earned[source] or {}
		earned[source][day] = (earned[source][day] or 0) + amount
	end
	local start, seen, stage, bosses, lastVisit = nil, nil, 0, 0, -1
	local soldiers = 0
	local dripped = 0
	local trialDice, trialReady, trialDay, trialToday = dice(SEED), 0, 0, 0
	Bot.play({
		fresh = true,
		seed = SEED,
		hours = DAYS * 24,
		visits = visits,
		marks = {},
		onStep = function(h, p, colony, played)
			local now = h.epoch + h.time
			start = start or now
			local day = (now - start) // 86400 + 1
			local Bus = h:serverModule("Bus")
			local data = colony.data
			if played < lastVisit or seen ~= colony then
				seen, stage, bosses = colony, 0, 0
				soldiers = 0
			end
			if day > SEEPS.from then
				local seep = h:shared("Config/Game").AMBER_SEEP
				if played < dripped then -- a new visit: what the time away has filled
					dripped = 0
					note("amber seeps", day, SEEPS.count * seep.pool)
				end
				while played - dripped >= seep.seconds do
					dripped += seep.seconds
					note("amber seeps", day, SEEPS.count * seep.amber)
				end
			end
			lastVisit = played
			if soldiers == 0 then
				soldiers = math.min(40, 6 + day * 4)
				colony:set({ "settings", "tutorial" }, 100)
			end
			colony:derive("soldiers", soldiers)
			local function claim(source, name, ...)
				local before = data.amber
				local ok = h:request(p, name, ...)
				if ok and data.amber > before then
					note(source, day, data.amber - before)
				end
				return ok
			end
			---------------------------------------------------------------- the war
			local function take(id, kind, kills)
				for _ = 1, kills do
					Bus.metric:Fire(colony, "kill", 1, "soldier")
					Bus.unitKilled:Fire(colony, "neutral")
				end
				local before = data.amber
				Bus.territoryChanged:Fire(id, colony.id, nil)
				Bus.metric:Fire(colony, "capture", 1, kind)
				if data.amber > before then
					note("first land", day, data.amber - before)
				end
				colony:derive("conquered", math.min(7, data.derived.conquered + 1))
			end
			if stage == 0 then
				colony:derive("conquered", 0)
				colony:derive("conquerCap", 7)
			end
			local reach = if day == 1 then math.ceil(#WAR * FIRST_HOUR_OF_LAND) else #WAR
			while stage < reach and played >= WAR[stage + 1][1] * 60 do
				stage += 1
				take(WAR[stage][2], WAR[stage][3], WAR[stage][4])
			end
			while stage >= #WAR and played >= (50 + 30 * (stage - #WAR + 1)) * 60 do
				stage += 1
				local kind = LATER[stage % #LATER + 1]
				colony:derive("conquered", math.max(0, data.derived.conquered - 1)) -- lost one meanwhile
				take("later_" .. stage, kind, 24)
			end
			if played >= (bosses + 0.75) * 3600 then
				bosses += 1
				Bus.metric:Fire(colony, "bossDamage", 9000 * day, "boss_mantis")
				Bus.metric:Fire(colony, "boss", 1, "boss_mantis")
				colony:give("amber", BOSS_AMBER)
				note("bosses", day, BOSS_AMBER)
			end
			---------------------------------------------------------------- everything there is to claim
			claim("calendar", "ClaimDaily")
			for i = 1, #data.quests.slots do
				claim("daily quests", "ClaimQuest", i)
			end
			claim("quest track", "ClaimQuestTier")
			local goal = h:shared("Config/Goals").current(data)
			if goal and goal.have(data) >= goal.need then
				claim("goals", "ClaimGoal", goal.id)
			end
			if data.hourly then
				for i = 1, #data.hourly.slots do
					claim("hourly quests", "ClaimHourly", i)
				end
				claim("hourly bonus", "ClaimHourlyBonus")
				claim("challenges", "ClaimChallenges")
				local T = h:shared("Config/Trial")
				if ARMY > 0 and now >= trialReady then
					trialReady = now + h:shared("Config/Minigames").byId.last_ant.cooldown
					if trialDice() < TRIAL.share then
						local entry = Contender.entry(h, Contender.ARMIES[ARMY])
						local skill, seed = Contender.skill(TRIAL.skill), math.floor(trialDice() * 1e6)
						local wave = Contender.play(h:shared("Logic/Trial"), T, skill, seed, entry).wave
						if now // 86400 ~= trialDay then
							trialDay, trialToday = now // 86400, 0
						end
						local amber = math.min(T.amber(wave, entry.start), T.PER_DAY - trialToday)
						trialToday += amber
						colony:give("amber", amber)
						note("last ant", day, amber)
					end
				end
				local drop = data.derived.drop
				if drop and p.Character and now % 7 < 5 then -- now and then nobody looks
					p.Character:PivotTo(h:serverModule("Services/BonusService").place(colony, drop))
					claim("amber drops", "TakeDrop", drop.id)
				end
			end
		end,
	})
	print(`\n{who.name}, {DAYS} days: Amber a day (goals and challenges are paid once)`)
	local sums = {}
	for _, source in ORDER do
		if earned[source] then
			local cells, total = {}, 0
			for day = 1, DAYS do
				local n = earned[source][day] or 0
				sums[day] = (sums[day] or 0) + n
				total += n
				table.insert(cells, string.format("%4d", n))
			end
			print(string.format("  %-14s %s   average %5.1f", source, table.concat(cells, " "), total / DAYS))
		end
	end
	local cells, total = {}, 0
	for day = 1, DAYS do
		total += sums[day] or 0
		table.insert(cells, string.format("%4d", sums[day] or 0))
	end
	print(string.format("  %-14s %s   average %5.1f", "all", table.concat(cells, " "), total / DAYS))
end
