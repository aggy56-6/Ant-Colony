-- lune run tools/trophies [NAME=value ...]   How long supercolonies take to 100, 250, 500, 1,000 ... trophies.
-- First it plays short wars on the real server, to learn how fast a colony of each age takes land and beats an equal
-- rival's soldiers. Then it lets groups live through 400 days with the real rules (Logic/Supercolony). A NAME=value
-- replaces a number of Config/Supercolony, or the pay for a kind of land or a boss, for a try. How people behave is
-- assumed, and printed. Read it after changing trophies, soldiers or land.
local process = require("@lune/process")
local Harness = require("../tests/harness")

local TOUR = 1500 -- seconds of taking land that are watched
local DUEL = 240 -- and of fighting an equal
local RUNS = 7
local DAYS = 400
local MARKS = { 100, 250, 500, 1000, 2500, 10000, 100000 }

-- From so many hours of play on, this is what a colony has; the barracks are those of tools/war.
local MID = { "bite_1", "bite_2", "shell_1", "shell_2", "swarm_1", "legs_1" }
local AGES = {
	{
		name = "first hours",
		from = 0,
		has = { sentry_mound = 1, soldier_den = 2, spitter_perch = 1, beetle_stable = 1 },
		learned = {},
		goes = { "twig", "pebble" },
	},
	{
		name = "evening",
		from = 3,
		has = { bullet_den = 2, ladybird_lodge = 1, beetle_stable = 2, spitter_perch = 2, soldier_den = 2 },
		learned = MID,
		goes = { "twig", "pebble", "dew" },
	},
	{
		name = "mid",
		from = 10,
		has = { venom_school = 2, bombardier_pit = 1, wasp_nest = 1, cricket_camp = 2, weevil_bastion = 1 },
		learned = MID,
		goes = { "stump", "flower", "dew", "pebble", "twig" },
	},
}
-- days = of a week; war = the share of the time spent at war; minutes = a day
local PEOPLE = {
	casual = { days = 5, minutes = 20, war = 0.4 },
	active = { days = 6, minutes = 90, war = 0.4 },
	keen = { days = 7, minutes = 240, war = 0.5 },
}
local GROUPS = {
	{ "1 casual", { casual = 1 } },
	{ "1 active", { active = 1 } },
	{ "3 casual", { casual = 3 } },
	{ "3, one active", { active = 1, casual = 2 } },
	{ "5 active", { active = 5 } },
	{ "5, two active", { active = 2, casual = 3 } },
	{ "10, half active", { active = 5, casual = 5 } },
	{ "15 active", { active = 15 } },
	{ "15 keen", { keen = 15 } },
	{ "20, half active", { active = 10, casual = 10 } },
	{ "50 active", { active = 50 } },
}
local SEATS = 5 -- others in the yard
local RIVAL = 0.3 -- how likely a seat is taken by a member of another supercolony who has soldiers and comes out to fight
local REGULAR = 0.25 -- of those, how many are met again and again,
local REGULARS = 6 -- among so many
local PICNIC = 0.15 -- how likely a mid colony gets the Picnic on a day with half an hour of war
local BOSS_SHARE = 0.8 -- how many bosses that come while playing are helped with

---------------------------------------------------------------- what the server says

local function boot(age, players)
	local h = Harness.new({ bots = false, seed = 7 })
	h:runScripts("server")
	h:advance(0.1)
	h:shared("Config/Game").EVENT_CHANCE = 0
	local Bus = h:serverModule("Bus")
	local out = { h = h, players = {}, colonies = {} }
	for i = 1, players do
		local p = h:join("P" .. i, i)
		h:advance(0.5)
		h:settle(p)
		h:request(p, "Ready")
		local me = h:serverModule("Services/ColonyService").get(p)
		me.data.protectedUntil = 0
		h:serverModule("World").set({ "territories", "twig_" .. i, "protectedUntil" }, h.epoch)
		local mods = {}
		for _, id in age.learned do
			table.move(h:shared("Config/Research").byId[id].modifiers, 1, 9, #mods + 1, mods)
		end
		me:setSource("test", mods)
		local uid = 500
		for id, count in age.has do
			for _ = 1, count do
				uid += 1
				me:set({ "buildings", tostring(uid) }, {
					id = id,
					x = 20 + uid * 7 % 50,
					z = 2 + uid * 5 % 20,
					rot = 0,
					built = true,
					stored = 0,
					lastTick = 0,
					worker = false,
				})
			end
		end
		Bus.buildingsChanged:Fire(me)
		out.players[i], out.colonies[i] = p, me
	end
	h:advance(90, 0.1)
	return out
end

-- The places a colony takes one after the other, and the seconds each took. When it holds all it may, it gives one up.
local function tour(age)
	local g = boot(age, 1)
	local h, p = g.h, g.players[1]
	local land = h:serverModule("World").root.territories
	local took = {}
	h:serverModule("Bus").conquered:Connect(function(_, id)
		table.insert(took, id)
	end)
	local out, spent = {}, 0
	for _, i in { 1, 2, 6 } do
		for _, kind in age.goes do
			if spent >= TOUR then
				break
			end
			local id = `{kind}_{i}`
			if g.colonies[1].data.derived.conquered >= g.colonies[1].data.derived.conquerCap then
				h:request(p, "GiveUpTerritory", took[1])
				table.remove(took, 1)
			end
			h:request(p, "SendArmy", "1", id)
			local start = spent
			while land[id].owner ~= "1" and spent - start < 300 do
				h:advance(1, 0.1)
				spent += 1
			end
			if land[id].owner == "1" then
				table.insert(out, { id = id, seconds = spent - start })
			end
		end
	end
	return out, spent
end

-- Soldiers beaten in a minute by one of two equal colonies at each other's throat over a place between them.
local function duel(age)
	local g = boot(age, 2)
	local n = 0
	g.h:serverModule("Bus").unitKilled:Connect(function(_, owner)
		n += if g.h:serverModule("Services/ColonyService").byId(owner) then 1 else 0
	end)
	for i = 1, 2 do
		g.h:request(g.players[i], "SendArmy", "1", "dew_1")
	end
	g.h:advance(DUEL, 0.1)
	return n / 2 / (DUEL / 60)
end

---------------------------------------------------------------- a life of days

local shared = Harness.new({})
local Config, Logic = shared:shared("Config/Supercolony"), shared:shared("Logic/Supercolony")
local Game, Events, Territories =
	shared:shared("Config/Game"), shared:shared("Config/Events"), shared:shared("Config/Territories")
for _, arg in process.args do
	local name, value = arg:match("^([%w_]+)=([%d%.]+)$")
	local number = tonumber(value)
	assert(name and number, `not NAME=value: {arg}`)
	local found = false
	if Config[name] then
		Config[name], found = number, true
	end
	for _, way in Config.ways do
		if way.pays and way.pays[name] then
			way.pays[name], found = number, true
		end
	end
	assert(found, `no such number: {name}`)
end

local bosses, bossOdds, length = {}, 0, 0
for _, event in Events.list do
	length += event.chance / 100 * event.duration
	if event.boss then
		table.insert(bosses, { unit = event.boss, chance = event.chance / 100 })
		bossOdds += event.chance / 100
	end
end
local BOSSES_AN_HOUR = 3600 / (Game.EVENT_GAP + Game.EVENT_CHANCE * length) * Game.EVENT_CHANCE * bossOdds

print(
	"Assumed: rivals who fight in a yard "
		.. SEATS * RIVAL
		.. " on average, one in four an old acquaintance; at war"
)
print("  casual 20 min on 5 days a week, active 90 min on 6, keen 4 h on 7; 40% of it at war (keen 50%).")
print(string.format("From Config/Events: %.1f bosses an hour. Measured on the server:", BOSSES_AN_HOUR))
for _, age in AGES do
	local places, spent = tour(age)
	age.tour, age.spent = places, spent
	age.beaten = duel(age)
	local worth, names = 0, {}
	for _, place in places do
		worth += Logic.landPay(Territories.byId[place.id].kind)
		table.insert(names, `{place.id} {place.seconds}s`)
	end
	print(
		string.format(
			"  %-12s %4.1f soldiers beaten a minute; %d places worth %d in %d min: %s",
			age.name,
			age.beaten,
			#places,
			worth,
			spent // 60,
			table.concat(names, ", ")
		)
	)
end

local function dice(seed)
	local v = seed * 7919 + 1
	return function(from, to)
		v = v * 48271 % 2147483647
		return (from or 0) + v / 2147483647 * ((to or 1) - (from or 0))
	end
end

local function playDay(who, me, day, rng, note)
	local kind = PEOPLE[who]
	if rng() > kind.days / 7 then
		return
	end
	local now = day * 86400 + 43200
	local age = AGES[1]
	for _, row in AGES do
		age = if me.hours >= row.from then row else age
	end
	me.hours += kind.minutes / 60
	local minutes = kind.minutes * kind.war * rng(0.6, 1.4)
	local rivals = {}
	for _ = 1, SEATS do
		if rng() < RIVAL then
			me.met += 1
			table.insert(
				rivals,
				if rng() < REGULAR then "r" .. rng(1, REGULARS + 1) // 1 else "s" .. day .. "/" .. me.met
			)
		end
	end
	-- Half of the war goes to rivals when there are any, the rest to land.
	local share = if #rivals > 0 then minutes / 2 / #rivals else 0
	local function fight()
		for _, rival in rivals do
			local beaten = math.floor(share * age.beaten + rng())
			for _ = 1, math.min(beaten, Logic.trophiesLeft(me.mine, rival, now)) do
				note("rivals", Logic.winSoldier(me.mine, rival, now))
			end
		end
	end
	local function conquer()
		local left = (if #rivals > 0 then minutes / 2 else minutes) * 60
		for _, place in age.tour do
			left -= place.seconds
			if left < 0 then
				break
			end
			local kind = Territories.byId[place.id].kind
			note("land", Logic.winLand(me.mine, place.id, kind, nil, 0, now))
		end
		if age == AGES[3] and rng() < PICNIC * minutes / 30 then
			note("land", Logic.winLand(me.mine, "picnic", "Picnic", nil, 0, now))
		end
	end
	local function hunt()
		for _ = 1, math.floor(kind.minutes / 60 * BOSSES_AN_HOUR * BOSS_SHARE + rng()) do
			local roll = rng() * bossOdds
			for _, boss in bosses do
				roll -= boss.chance
				if roll <= 0 then
					note("bosses", Logic.winBoss(me.mine, boss.unit, now))
					break
				end
			end
		end
	end
	-- What comes first gets the most of the day's trophies.
	local todo = { fight, conquer, hunt }
	while #todo > 0 do
		table.remove(todo, rng(1, #todo + 1) // 1)()
	end
end

local function live(people, seed)
	local rng = dice(seed)
	local members = {}
	for who, count in people do
		for _ = 1, count do
			table.insert(members, {
				who = who,
				hours = 0,
				met = 0,
				mine = { day = 0, victims = {}, won = 0, extra = 0, places = {} },
			})
		end
	end
	local total, reached, from = 0, {}, { rivals = 0, land = 0, bosses = 0 }
	for day = 1, DAYS do
		local room = Config.size(total)
		for i, me in members do
			if i > room then
				break -- they join once there is room
			end
			playDay(me.who, me, day, rng, function(source, n)
				total += n
				from[source] += n
			end)
		end
		for _, mark in MARKS do
			if total >= mark and not reached[mark] then
				reached[mark] = day
			end
		end
	end
	return reached, from, total / DAYS / #members
end

print(`\nDays until a group has so many trophies (half of the groups are faster), - = more than {DAYS}`)
local head = string.format("%-17s", "")
for _, mark in MARKS do
	head ..= string.format("%8d", mark)
end
print(head .. "   a day each   rivals/land/bosses")
for _, group in GROUPS do
	local all, sum, each = {}, { rivals = 0, land = 0, bosses = 0 }, 0
	for seed = 1, RUNS do
		local reached, from, mean = live(group[2], seed)
		each += mean / RUNS
		for source, n in from do
			sum[source] += n
		end
		for _, mark in MARKS do
			all[mark] = all[mark] or {}
			table.insert(all[mark], reached[mark] or math.huge)
		end
	end
	local line = string.format("%-17s", group[1])
	for _, mark in MARKS do
		table.sort(all[mark])
		local days = all[mark][RUNS // 2 + 1]
		line ..= if days == math.huge then "       -" else string.format("%8d", days)
	end
	local whole = sum.rivals + sum.land + sum.bosses
	print(
		string.format(
			"%s   %10.1f   %d/%d/%d%%",
			line,
			each,
			sum.rivals / whole * 100,
			sum.land / whole * 100,
			sum.bosses / whole * 100
		)
	)
end
