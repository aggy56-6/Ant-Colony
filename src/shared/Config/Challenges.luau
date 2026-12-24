--!strict
-- Lifetime challenges: a few steps each, every step paid once. Both sides read these: the client to show, the server to
-- pay. What a colony had at its best is in `challenges.best`, so selling or losing something takes no progress away.
local Types = require(script.Parent.Parent.Types)
local Game = require(script.Parent.Game)

export type Challenge = {
	id: string,
	name: string,
	text: string, -- "%s" is the amount of the next step
	one: string?, -- the text when that is a single one
	icon: string,
	tone: string,
	steps: { number },
	have: (me: Types.PlayerState) -> number,
}

local function count(map: { [any]: any }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end
local function stat(name: string): (Types.PlayerState) -> number
	return function(me)
		return me.stats[name] or 0
	end
end
local function best(name: string): (Types.PlayerState) -> number
	return function(me)
		return me.challenges.best[name] or 0
	end
end

local Challenges = {
	AMBER = { 5, 10, 15, 25, 40 }, -- for each step
	DAY_SECONDS = 300, -- play this long for a day to count
	byId = {} :: { [string]: Challenge },
	-- What is measured on the living colony; only the highest value is kept.
	measures = {
		foragers = function(me: Types.PlayerState): number
			local n = 0
			for _, output in me.derived.output do
				n += if output.crew > 0 then 1 else 0
			end
			return n
		end,
		workers = function(me: Types.PlayerState): number
			return me.derived.workers
		end,
		held = function(me: Types.PlayerState): number
			return me.derived.conquered
		end,
		land = function(me: Types.PlayerState): number -- a prestige gives it back
			return math.max(0, count(me.land) - #Game.START_CHUNKS)
		end,
	} :: { [string]: (Types.PlayerState) -> number },
	-- Counted from Bus.feat, one name for both.
	counted = { "kill", "capture" },
}

-- stylua: ignore start
local list: { Challenge } = {
	{ id = "foragers", name = "Busy Yard", text = "Have %s foragers at work", icon = "m:berry", tone = "leaf",
		steps = { 5, 12, 25, 40, 60 }, have = best("foragers") },
	{ id = "collect", name = "Heavy Baskets", text = "Collect %s goods", icon = "stash", tone = "honey",
		steps = { 1000, 25000, 250000, 2500000, 25000000 }, have = stat("collect") },
	{ id = "earn", name = "Sweet Success", text = "Earn %s Sugar", icon = "sugar", tone = "leaf",
		steps = { 1e4, 1e6, 1e8, 1e10, 1e12 }, have = stat("earn") },
	{ id = "workers", name = "Full House", text = "House %s workers", icon = "worker", tone = "honey",
		steps = { 40, 120, 300, 600, 1000 }, have = best("workers") },
	{ id = "land", name = "Room to Grow", text = "Buy %s patches of land", icon = "shovel", tone = "bark",
		steps = { 2, 8, 16, 28, 45 }, have = best("land") },
	{ id = "index", name = "Collector", text = "Find %s kinds of buildings", icon = "book", tone = "dew",
		steps = { 12, 25, 40, 60, 80 }, have = function(me)
			return count(me.index)
		end },
	{ id = "research", name = "Bright Ideas", text = "Learn %s skills", icon = "research", tone = "dew",
		steps = { 4, 12, 25, 45, 70 }, have = function(me)
			return count(me.research.done)
		end },
	{ id = "craft", name = "Handy Ants", text = "Craft %s things", one = "Craft something", icon = "craft", tone = "bark",
		steps = { 1, 5, 15, 40, 100 }, have = stat("craft") },
	{ id = "capture", name = "Flag Bearer", text = "Capture %s places", icon = "flag", tone = "berry",
		steps = { 5, 25, 75, 200, 500 }, have = best("capture") },
	{ id = "held", name = "Big Borders", text = "Hold %s places at once", icon = "twig", tone = "berry",
		steps = { 2, 4, 6, 7, 9 }, have = best("held") },
	{ id = "kill", name = "Sharp Jaws", text = "Beat %s enemy soldiers", icon = "mandibles", tone = "berry",
		steps = { 50, 500, 2500, 10000, 40000 }, have = best("kill") },
	{ id = "boss", name = "Giant Slayer", text = "Help bring down %s bosses", one = "Help bring down a boss", icon = "event", tone = "plum",
		steps = { 1, 5, 15, 40, 100 }, have = stat("boss") },
	{ id = "queens", name = "Royal Guests", text = "Hatch %s different queens", one = "Hatch a queen", icon = "queens", tone = "plum",
		steps = { 1, 3, 6, 10, 15 }, have = function(me)
			return count(me.queens.met)
		end },
	{ id = "quests", name = "Quest Master", text = "Finish %s daily or hourly quests", icon = "quests", tone = "leaf",
		steps = { 5, 30, 100, 300, 800 }, have = function(me)
			return me.quests.completed + (me.stats.hourly or 0)
		end },
	{ id = "drops", name = "Glow Hunter", text = "Pick up %s amber drops", icon = "amber", tone = "honey",
		steps = { 3, 25, 75, 200, 500 }, have = stat("drop") },
	{ id = "days", name = "Old Friend", text = "Play on %s different days", icon = "calendar", tone = "dew",
		steps = { 2, 7, 14, 30, 60 }, have = best("days") },
}
-- stylua: ignore end
for _, c in list do
	Challenges.byId[c.id] = c
end
Challenges.list = list

function Challenges.reached(me: Types.PlayerState, c: Challenge): number
	local have, n = c.have(me), 0
	for i, step in c.steps do
		n = if have >= step then i else n
	end
	return n
end
-- Steps of one challenge that are reached and not paid yet, and the Amber for them.
function Challenges.waiting(me: Types.PlayerState, c: Challenge): (number, number)
	local paid, reached = me.challenges.claimed[c.id] or 0, Challenges.reached(me, c)
	local amber = 0
	for i = paid + 1, reached do
		amber += Challenges.AMBER[i]
	end
	return math.max(0, reached - paid), amber
end

-- For a save from before there were challenges: what it can prove. Everything else starts at zero.
function Challenges.fromOldSave(saved: Types.Profile): { [string]: number }
	return {
		kill = saved.stats.kill,
		capture = saved.stats.capture,
		days = math.max(if (saved.stats.play or 0) > 0 then 1 else 0, saved.daily.claimed), -- one a day
	}
end
return Challenges
