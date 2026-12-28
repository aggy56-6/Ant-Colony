-- Hourly quests, challenges, amber drops and the first capture of the day: what they pay, once, and to whom.
local roblox = require("@lune/roblox")
local Harness = require("../harness")

local CFrame = roblox.CFrame

local HOUR, DAY = 3600, 86400

local function boot(options)
	options = options or {}
	if options.bots == nil then
		options.bots = false
	end
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	return h
end
local function join(h, name, id)
	local p = h:join(name, id)
	h:advance(1)
	local c = h:serverModule("Services/ColonyService").get(p)
	local toast = c.toast
	c.news = {}
	c.toast = function(self, kind, text)
		table.insert(c.news, text)
		toast(self, kind, text)
	end
	c.welcome = c.data.derived.away
	h:request(p, "Ready")
	h:advance(0.1)
	c:set({ "settings", "tutorial" }, 100)
	return p, c
end
local function now(h)
	return h.epoch + h.time
end
-- Runs the clock to a moment `into` seconds after the next full hour.
local function nextHour(h, into)
	h:advance(HOUR - now(h) % HOUR + (into or 2), 1)
end
-- The same player some time later on another server.
local function later(h, p, gap)
	h:leave(p)
	h:advance(1)
	local h2 = boot({ stores = h.stores, epoch = now(h) + gap, jobId = `job-{now(h)}` })
	local p2, c2 = join(h2, p.Name, p.UserId)
	return h2, p2, c2
end
local function finish(c, i)
	c:set({ "hourly", "slots", i, "progress" }, c.data.hourly.slots[i].target)
end
local function toasts(c, text)
	local n = 0
	for _, line in c.news do
		n += if line:find(text, 1, true) then 1 else 0
	end
	return n
end

return {
	["hourly quests: three for everyone, paid once, with a bonus for all"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local _, c2 = join(h, "B", 2)
		local slots = c.data.hourly.slots
		t.eq(#slots, 3)
		for i = 1, 3 do
			t.eq(slots[i].id, c2.data.hourly.slots[i].id, "the same tasks for equal colonies")
			t.eq(h:request(p, "ClaimHourly", i), false, "not finished yet")
		end
		t.eq(h:request(p, "ClaimHourlyBonus"), false)
		local Hourly = h:shared("Config/Hourly")
		local amber = c.data.amber
		for i = 1, 3 do
			finish(c, i)
			local ok, got = h:request(p, "ClaimHourly", i)
			t.ok(ok, got)
			amber += Hourly.byId[slots[i].id].amber
			t.eq(c.data.amber, amber)
			t.eq(h:request(p, "ClaimHourly", i), false, "only once")
		end
		t.ok(h:request(p, "ClaimHourlyBonus"))
		t.eq(h:request(p, "ClaimHourlyBonus"), false)
		t.eq(c.data.amber, amber + Hourly.BONUS)
		t.eq(c.data.stats.hourly, 3)
		h:assertClean()
	end,

	["hourly quests change on the hour, pay what was finished and say so once"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local _, c2 = join(h, "B", 2)
		c2:set({ "settings", "tutorial" }, 20)
		nextHour(h)
		local hour = c.data.hourly.hour
		t.eq(hour, now(h) // HOUR)
		t.eq(toasts(c, "New hourly quests"), 1)
		t.eq(toasts(c2, "hourly quests"), 0, "nobody is disturbed while learning")
		for i = 1, 3 do
			finish(c, i)
		end
		h:request(p, "ClaimHourly", 1)
		local amber, Hourly = c.data.amber, h:shared("Config/Hourly")
		local due = Hourly.BONUS
		for i = 2, 3 do
			due += Hourly.byId[c.data.hourly.slots[i].id].amber
		end
		local drops = c.data.stats.drop or 0
		nextHour(h)
		t.eq(c.data.stats.drop or 0, drops)
		t.eq(c.data.amber, amber + due, "two quests and the bonus")
		t.eq(c.data.hourly.hour, hour + 1)
		for _, slot in c.data.hourly.slots do
			t.eq(slot.progress, 0)
			t.eq(slot.claimed, false)
		end
		t.eq(c.data.hourly.bonus, false)
		h:assertClean()
	end,

	["hourly progress survives a rejoin within the hour, and time away brings none"] = function(t)
		local h = boot({ epoch = 1.8e9 // HOUR * HOUR + 60 })
		local p, c = join(h, "A", 1)
		c:set({ "passes", "auto_collect" }, true)
		c:set({ "hourly", "slots" }, {
			{ id = "gather", target = 5000, progress = 120, claimed = false },
			{ id = "earn", target = 5000, progress = 5000, claimed = true },
			{ id = "learn", target = 1, progress = 0, claimed = false },
		})
		t.ok(h:request(p, "Place", "crumb_pile", 28, 4, 0))
		h:advance(30)
		local before = c.data.hourly.slots[1].progress
		t.ok(before > 120, "collecting counts")
		local h2, _, c2 = later(h, p, 1200)
		t.eq(c2.data.hourly.hour, c.data.hourly.hour, "the same hour")
		t.eq(c2.data.hourly.slots[2].claimed, true)
		t.ok(c2.data.stats.collect > c.data.stats.collect + 50, "the pass did collect for the time away")
		t.ok(c2.data.hourly.slots[1].progress < before + 30, "but it was no work")

		-- finished, not claimed, and away when the hour ends
		finish(c2, 1)
		local amber = c2.data.amber
		local p2 = c2.player
		local h3, _, c3 = later(h2, p2, HOUR * 5)
		t.eq(c3.data.amber, amber + 3)
		t.eq(c3.data.hourly.hour, now(h3) // HOUR)
		t.eq(#c3.data.hourly.slots, 3)
		for _, slot in c3.data.hourly.slots do
			t.eq(slot.progress, 0, slot.id)
		end
		t.eq(c3.welcome.quests, 3, "the welcome window says so")
		t.eq(toasts(c3, "last hourly quests paid"), 0, "once")
		t.eq(c.welcome, nil, "nobody is welcomed back on their first visit")
		h3:assertClean()
	end,

	["hourly quests suit the colony: possible for a beginner, never trivial later"] = function(t)
		local h = boot()
		local Hourly = h:shared("Config/Hourly")
		local small = {
			income = 0,
			worth = 0,
			goods = 0,
			waiting = 0,
			bestGoods = 0,
			bestWaiting = 0,
			soldiers = 0,
			room = 7,
			learnable = false,
		}
		local big = {
			income = 4e9,
			worth = 2e8,
			goods = 9e5,
			waiting = 5e4,
			best = "nectar",
			bestGoods = 2e5,
			bestWaiting = 1e4,
			soldiers = 60,
			room = 4,
			learnable = false,
		}
		local seen, sets = {}, {}
		for hour = 1, 500 do
			for _, stage in { small, big } do
				local slots, themes, key = Hourly.pick(hour, stage), {}, ""
				t.eq(#slots, 3)
				for i, slot in slots do
					local def = Hourly.byId[slot.id]
					t.ok(not themes[def.theme], "two alike")
					themes[def.theme] = true
					t.ok(slot.target >= 1 and slot.target % 1 == 0, slot.id .. slot.target)
					t.eq(slot.target, Hourly.pick(hour, stage)[i].target, "the same for everybody")
					if stage == small then
						t.ok(def.theme ~= "fight" and def.theme ~= "land" and def.theme ~= "learn", slot.id)
					else
						seen[slot.id] = true
						key ..= slot.id .. " "
						t.ok(slot.id ~= "earn" or slot.target > 1e9, "earn more than what lies around")
						t.ok(slot.id ~= "capture" or slot.target == 3)
					end
				end
				sets[key] = true
			end
		end
		for _, def in Hourly.list do
			t.ok(seen[def.id] or def.id == "learn", def.id .. " never comes")
		end
		local n = 0
		for _ in sets do
			n += 1
		end
		t.ok(n > 15, `{n} different hours`)
	end,

	["no feat can be repeated for ever"] = function(t)
		local h = boot({ epoch = 1.8e9 // HOUR * HOUR + 60 })
		local p, c = join(h, "A", 1)
		local _, rival = join(h, "B", 2)
		local Bus = h:serverModule("Bus")
		local best = c.data.challenges.best
		Bus.unitKilled:Fire(c, rival.id)
		t.eq(best.kill or 0, 0, "soldiers of a protected newcomer don't count")
		c.data.protection, rival.data.protection = 0, 0
		local function take(who, id)
			Bus.territoryChanged:Fire(id, who.id, nil)
			Bus.metric:Fire(who, "capture", 1, "TwigCamp")
		end
		c:set({ "hourly", "slots" }, { { id = "capture", target = 3, progress = 0, claimed = false } })
		for _ = 1, 5 do -- two friends handing one place back and forth
			take(c, "twig_1")
			take(rival, "twig_1")
		end
		t.eq(best.capture, 1, "a place counts once an hour")
		t.eq(c.data.hourly.slots[1].progress, 1)
		take(c, "twig_2")
		t.eq(best.capture, 2)

		c:set({ "hourly", "slots" }, { { id = "fight", target = 60, progress = 0, claimed = false } })
		for _ = 1, 100 do
			Bus.unitKilled:Fire(c, rival.id)
		end
		t.eq(best.kill, h:shared("Config/Hourly").DUELS, "soldiers of players count up to a limit")
		for _ = 1, 10 do
			Bus.unitKilled:Fire(c, "neutral")
		end
		t.eq(best.kill, h:shared("Config/Hourly").DUELS + 10)

		-- and leaving for a moment does not reset it
		local h2, _, c2 = later(h, p, 30)
		local Bus2 = h2:serverModule("Bus")
		Bus2.territoryChanged:Fire("twig_1", c2.id, nil)
		Bus2.metric:Fire(c2, "capture", 1, "TwigCamp")
		t.eq(c2.data.challenges.best.capture, 2)
		nextHour(h2)
		Bus2.territoryChanged:Fire("twig_1", c2.id, nil)
		Bus2.metric:Fire(c2, "capture", 1, "TwigCamp")
		t.eq(c2.data.challenges.best.capture, 3, "a new hour, a new fight")
		h2:assertClean()
	end,

	["placing the same thing again and again builds nothing new"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local add = h:serverModule("Services/BuildingService").addItem
		add(c, "clover", 2)
		for _ = 1, 6 do
			local ok, uid = h:request(p, "Place", "clover", 26, 4, 0)
			t.ok(ok, uid)
			t.ok(h:request(p, "PickUp", uid))
			h:advance(0.5)
		end
		t.eq(c.data.stats.build, 1)
		t.ok(h:request(p, "Place", "clover", 26, 4, 0))
		t.ok(h:request(p, "Place", "clover", 30, 4, 0))
		t.eq(c.data.stats.build, 2, "a second one is one more")
		h:assertClean()
	end,

	["Sugar spent in the shop and on land counts, refused purchases do not"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		c:give("sugar", 1e5)
		local had = c.data.sugar
		h:request(p, "BuyItem", "crumb_pile", 1)
		h:request(p, "BuyLand", 1, 0)
		h:request(p, "BuyLand", 1, 0)
		h:request(p, "StartResearch", "crowd_1")
		t.ok(had - c.data.sugar > h:shared("Config/Research").byId.crowd_1.cost + 1000)
		t.eq(c.data.stats.spend, had - c.data.sugar)
		h:assertClean()
	end,

	["challenges: every step is paid once, and losing things takes nothing away"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		local Challenges = h:shared("Config/Challenges")
		t.eq(h:request(p, "ClaimChallenges"), false, "nothing yet")
		t.eq(h:request(p, "ClaimChallenges", "nonsense"), false)
		h:advance(4) -- what is there from the start is no news
		c:set({ "stats", "earn" }, 2e6) -- two steps at once
		h:advance(4)
		t.eq(toasts(c, "Sweet Success"), 1)
		local amber = c.data.amber
		local ok, got = h:request(p, "ClaimChallenges", "earn")
		t.ok(ok, got)
		t.eq(got.amber, Challenges.AMBER[1] + Challenges.AMBER[2])
		t.eq(c.data.amber, amber + got.amber)
		t.eq(h:request(p, "ClaimChallenges", "earn"), false)
		c:set({ "stats", "earn" }, 1e15)
		c:set({ "challenges", "best", "held" }, 4)
		c:derive("conquered", 0)
		ok, got = h:request(p, "ClaimChallenges")
		t.ok(ok, got)
		t.eq(got.amber, 15 + 25 + 40 + 5 + 10)
		t.eq(c.data.challenges.claimed.earn, 5)
		t.eq(h:request(p, "ClaimChallenges"), false)
		-- the best of the colony is remembered
		c:derive("workers", 210)
		h:advance(4)
		c:derive("workers", 3)
		h:advance(4)
		t.ok(c.data.challenges.best.workers >= 210)
		h:assertClean()
	end,

	["challenges: a day counts once it was played, one a day"] = function(t)
		local h = boot({ epoch = 1.8e9 // DAY * DAY + 600 })
		local p, c = join(h, "A", 1)
		h:advance(60, 1)
		t.eq(c.data.challenges.best.days, nil, "a glance is not a day")
		h:advance(300, 1)
		t.eq(c.data.challenges.best.days, 1)
		local h2, p2, c2 = later(h, p, 600)
		h2:advance(400, 1)
		t.eq(c2.data.challenges.best.days, 1)
		local h3, _, c3 = later(h2, p2, DAY)
		h3:advance(400, 1)
		t.eq(c3.data.challenges.best.days, 2)
		h3:assertClean()
	end,

	["an old save gets what it can prove and nothing else"] = function(t)
		local h = boot()
		local p, c = join(h, "A", 1)
		h:leave(p)
		h:advance(1)
		local serde = require("@lune/serde")
		local store = h.stores[h:shared("Config/Game").DATASTORE]
		local record = serde.decode("json", store.p_1)
		local data = record.data
		data.hourly, data.challenges, data.bonus = nil, nil, nil
		data.stats = { kill = 730, capture = 31, play = 50000, earn = 3e6, build = 90 }
		data.daily = { day = 5, claimed = 9 }
		store.p_1 = serde.encode("json", record)
		local h2 = boot({ stores = h.stores, epoch = now(h) + 60, jobId = "job-2" })
		local p2, c2 = join(h2, "A", 1)
		h2:advance(4)
		local best = c2.data.challenges.best
		t.eq({ best.kill, best.capture, best.days }, { 730, 31, 9 })
		t.eq(#c2.data.hourly.slots, 3)
		t.eq(toasts(c2, "Challenge done"), 0, "no flood of news for old deeds")
		local ok, got = h2:request(p2, "ClaimChallenges")
		t.ok(ok, got)
		t.eq(c2.data.challenges.claimed, { kill = 2, capture = 2, days = 2, earn = 2 })
		t.eq(got.amber, 60)
		t.eq(c.data.amber + 60, c2.data.amber)
		h2:assertClean()
	end,

	["amber drops: on free ground of their own, taken from nearby, capped each day"] = function(t)
		local h = boot({ epoch = 1.8e9 // DAY * DAY + 600 })
		h:shared("Config/Game").EVENT_CHANCE = 0 -- a shower would put them elsewhere
		local p, c = join(h, "A", 1)
		local other = join(h, "B", 2)
		local Bonus = h:shared("Config/Bonus")
		local Grid, Buildings = h:shared("Logic/Grid"), h:shared("Config/Buildings")
		local place = h:serverModule("Services/BonusService").place
		local drops = Bonus.drops
		h:advance(drops.first[1] - 5, 0.5)
		t.eq(c.data.derived.drop, nil, "not at once")
		local taken, paid, amber, waited = 0, 0, c.data.amber, 0
		while taken < drops.perDay do
			h:advance(1, 0.5)
			waited += 1
			t.ok(waited < drops.perDay * (drops.gap[2] + 60), "they keep coming")
			local drop = c.data.derived.drop
			if drop then
				t.ok(
					not Grid.blocked(
						Buildings.byId,
						c.data.land,
						c.data.buildings,
						{ size = { 1, 1 } },
						drop.x,
						drop.z,
						0
					)
				)
				local at = place(c, drop)
				h:advance(drops.settle + 0.5, 0.5)
				p.Character:PivotTo(at * CFrame.new(0, 3, drops.reach + 5))
				t.eq(h:request(p, "TakeDrop", drop.id), false, "too far")
				t.eq(h:request(other, "TakeDrop", drop.id), false, "somebody else's")
				t.eq(h:request(p, "TakeDrop", "0"), false)
				p.Character:PivotTo(at * CFrame.new(0, 3, 10))
				local ok, got = h:request(p, "TakeDrop", drop.id)
				t.ok(ok, got)
				t.eq(h:request(p, "TakeDrop", drop.id), false, "gone")
				h:advance(0.5)
				t.eq(c.data.derived.drop, nil, "the next one takes its time")
				taken += 1
				paid += got.amber
			end
		end
		t.eq(c.data.stats.drop, taken)
		t.eq(c.data.bonus.drops, taken)
		t.ok(paid >= taken and paid <= taken * 5)
		t.ok(waited > drops.perDay * drops.gap[1] * 0.9)
		t.ok(c.data.amber >= amber + paid)
		h:advance(drops.gap[2] * 3, 1)
		t.eq(c.data.derived.drop, nil, "enough for today")
		h:advance(DAY - now(h) % DAY + drops.gap[2] + 5, 5)
		t.ok(c.data.derived.drop or c.data.bonus.day == now(h) // DAY, "a new day")
		t.ok(toasts(c, "Run to the glow") <= 3, "explained only at first")
		h:assertClean()
	end,

	["amber drops fade when nobody comes, and wait for the end of the tutorial"] = function(t)
		local h = boot()
		h:shared("Config/Game").EVENT_CHANCE = 0
		local p, c = join(h, "A", 1)
		local _, novice = join(h, "B", 2)
		novice:set({ "settings", "tutorial" }, 40)
		local Service = h:serverModule("Services/BonusService")
		local stay = h:shared("Config/Bonus").drops.stay
		t.ok(Service.drop(c))
		local id = c.data.derived.drop.id
		p.Character:PivotTo(Service.place(c, c.data.derived.drop))
		t.eq(h:request(p, "TakeDrop", id), false, "still falling")
		h:advance(stay + 2, 0.5)
		t.eq(c.data.derived.drop, nil)
		t.eq(h:request(p, "TakeDrop", id), false)
		t.eq(c.data.bonus.drops, 0, "a missed one is not held against the player")
		h:advance(600, 1)
		t.eq(novice.data.derived.drop, nil)
		h:assertClean()
	end,

	["the first capture of a day pays, the others do not"] = function(t)
		local h = boot({ epoch = 1.8e9 // DAY * DAY + 600 })
		local _, c = join(h, "A", 1)
		local Bus = h:serverModule("Bus")
		local function take(id)
			Bus.territoryChanged:Fire(id, c.id, nil)
			Bus.metric:Fire(c, "capture", 1, "TwigCamp")
		end
		local amber, pays = c.data.amber, h:shared("Config/Bonus").FIRST_LAND
		take("twig_1")
		t.eq(c.data.amber, amber + pays)
		take("twig_2")
		t.eq(c.data.amber, amber + pays)
		h:advance(DAY - now(h) % DAY + 5, 10)
		amber = c.data.amber
		take("twig_1")
		t.eq(c.data.amber, amber + pays)
		h:assertClean()
	end,

	["wild colonies take no part"] = function(t)
		local h = boot({ bots = true })
		join(h, "A", 1)
		h:advance(400, 0.25)
		local wild = 0
		for _, c in h:serverModule("Services/ColonyService").everyone() do
			if c.wild then
				wild += 1
				t.eq(#c.data.hourly.slots, 0)
				t.eq(c.data.derived.drop, nil)
				t.eq(next(c.data.challenges.best), nil)
			end
		end
		t.ok(wild > 0)
		h:assertClean()
	end,

	["the quests window: tabs are marked, buttons pay, and a drop is picked up by running over it"] = function(
		t
	)
		local h = boot()
		local p = h:join("A", 1)
		h:advance(0.5)
		h:runScripts("client", p)
		h:advance(1)
		local c = h:serverModule("Services/ColonyService").get(p)
		c:set({ "settings", "tutorial" }, 100)
		local env = h:env("client", p)
		local function client(path)
			return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
		end
		local Bridge, Facts, State = client("Bridge"), client("UI/Facts"), client("State")
		local function shown(text)
			for _, d in p.PlayerGui.Windows:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == text then
					return d
				end
			end
			return nil
		end
		local function press(text)
			h:fire(
				t.ok(shown(text), "a button " .. text):FindFirstAncestorWhichIsA("TextButton"),
				"Activated"
			)
			h:advance(1)
		end
		local function marks()
			local out = {}
			for _, d in p.PlayerGui.Windows:GetDescendants() do
				if d.Name == "Mark" then
					table.insert(out, if d.Visible then d:FindFirstChildWhichIsA("TextLabel").Text else "-")
				end
			end
			return table.concat(out, " ")
		end
		h:advance(4)
		Bridge.open:Fire("quests", "hourly")
		h:advance(1)
		t.eq(marks(), "- - -")
		for i = 1, 3 do
			finish(c, i)
		end
		h:advance(1)
		t.eq(marks(), "- 4 -")
		t.eq(Facts.claims(State.me), 4, "the badge on the menu counts them all")
		for _ = 1, 4 do
			press("Claim")
		end
		t.eq(marks(), "- - -")
		t.eq(c.data.hourly.bonus, true)

		Bridge.open:Fire("quests", "challenges")
		h:advance(1)
		c:set({ "stats", "craft" }, 1)
		c:set({ "stats", "collect" }, 30000)
		h:advance(1)
		t.eq(marks(), "- - 2")
		press("Claim 5")
		t.eq(c.data.challenges.claimed, { craft = 1 })
		press("Claim all")
		t.eq(c.data.challenges.claimed, { craft = 1, collect = 2 })
		t.eq(shown("Claim all"):FindFirstAncestorWhichIsA("TextButton").Name, "Wait")

		Bridge.open:Fire("premium", "amber")
		h:advance(1)
		press("Quests")
		t.ok(shown("Challenges") and shown("Hourly"), "the amber page leads to the quests")
		Bridge.open:Fire(nil)
		h:advance(1)

		local Service = h:serverModule("Services/BonusService")
		p.Character:PivotTo(CFrame.new(0, 4, 0))
		t.ok(Service.drop(c))
		h:advance(3)
		local gui = t.ok(p.PlayerGui:FindFirstChild("AmberDrop"))
		h:fire(gui.Take, "Activated")
		h:advance(1)
		t.eq(c.data.stats.drop, nil, "too far away")
		local amber, drop = c.data.amber, c.data.derived.drop
		p.Character:PivotTo(Service.place(c, drop) * CFrame.new(2, 3, 0))
		h:advance(1.5)
		t.eq(c.data.amber, amber + drop.amber)
		t.eq(p.PlayerGui:FindFirstChild("AmberDrop"), nil)
		t.eq(h:service("Workspace").CurrentCamera:FindFirstChild("AmberDrop"), nil)
		h:assertClean()
	end,
}
