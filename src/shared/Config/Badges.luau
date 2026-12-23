--!strict
-- Roblox badges, easiest first. BadgeService awards one as soon as `earned` is true, also for saves from before the badge
-- existed. Names and descriptions are for the website, see docs/BADGES.md; ids are in BadgeIds.
local Types = require(script.Parent.Parent.Types)
local Ids = require(script.Parent.BadgeIds)
local Buildings = require(script.Parent.Buildings)
local Events = require(script.Parent.Events)
local Research = require(script.Parent.Research)

export type Badge = {
	key: string,
	id: number,
	name: string,
	desc: string,
	earned: (me: Types.PlayerState, body: Vector3?) -> boolean, -- `body` is where the avatar stands
}

local function count(map: { [any]: any }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end
local function stat(name: string, least: number): (Types.PlayerState) -> boolean
	return function(me)
		return (me.stats[name] or 0) >= least
	end
end
local function best(name: string, least: number): (Types.PlayerState) -> boolean
	return function(me)
		return (me.challenges.best[name] or 0) >= least
	end
end

-- The garden gnome between plots 1 and 2, see Models/World/Clutter.
local GNOME, NEAR = CFrame.Angles(0, -math.rad(30), 0) * Vector3.new(0, 0, -690), 65

local list: { Badge } = {
	{
		key = "first_forager",
		id = Ids.first_forager,
		name = "First Crumbs",
		desc = "Dig your first forager and gather what it brings home.",
		earned = stat("collect", 1),
	},
	{
		key = "first_sale",
		id = Ids.first_sale,
		name = "Sweet Deal",
		desc = "Sell your first goods at the Market Log.",
		earned = stat("earn", 1),
	},
	{
		key = "first_camp",
		id = Ids.first_camp,
		name = "Flag Planted",
		desc = "Raise your flag over a place in the yard.",
		earned = stat("capture", 1),
	},
	{
		key = "first_instinct",
		id = Ids.first_instinct,
		name = "Bright Idea",
		desc = "Teach your colony its first instinct.",
		earned = stat("research", 1),
	},
	{
		key = "together",
		id = Ids.together,
		name = "Better Together",
		desc = "Play in the same yard as a friend.",
		earned = function(me)
			return me.derived.friendBoost > 0
		end,
	},
	{
		key = "night_market",
		id = Ids.night_market,
		name = "Night Owl",
		desc = "Buy something at the Night Market.",
		earned = stat("night", 1),
	},
	{
		key = "first_queen",
		id = Ids.first_queen,
		name = "Royal Visit",
		desc = "Welcome your first queen to the court.",
		earned = function(me)
			return next(me.queens.owned) ~= nil
		end,
	},
	{
		key = "first_boss",
		id = Ids.first_boss,
		name = "Giant Slayer",
		desc = "Help bring down a boss.",
		earned = stat("boss", 1),
	},
	{
		key = "millionaire",
		id = Ids.millionaire,
		name = "Sugar Millionaire",
		desc = "Earn a million Sugar in all.",
		earned = stat("earn", 1e6),
	},
	{
		key = "collector",
		id = Ids.collector,
		name = "Collector",
		desc = "Own 40 different kinds of buildings.",
		earned = function(me)
			return count(me.index) >= 40
		end,
	},
	{
		key = "week",
		id = Ids.week,
		name = "Seven Days Underground",
		desc = "Play on seven different days.",
		earned = best("days", 7),
	},
	{
		key = "supercolony",
		id = Ids.supercolony,
		name = "Supercolony",
		desc = "Join or found a supercolony.",
		earned = function(me)
			return me.supercolony.id ~= nil
		end,
	},
	{
		key = "picnic",
		id = Ids.picnic,
		name = "Lunch Is Served",
		desc = "Capture the Picnic.",
		earned = stat("capture:Picnic", 1),
	},
	{
		key = "all_bosses",
		id = Ids.all_bosses,
		name = "Pest Control",
		desc = "Help bring down every kind of boss.",
		earned = function(me)
			for _, event in Events.list do
				if event.boss and not me.stats["boss:" .. event.boss] then
					return false
				end
			end
			return true
		end,
	},
	{
		key = "royal_family",
		id = Ids.royal_family,
		name = "Royal Family",
		desc = "Welcome ten different queens.",
		earned = function(me)
			return count(me.queens.owned) >= 10
		end,
	},
	{
		key = "veteran",
		id = Ids.veteran,
		name = "Ten Thousand Jaws",
		desc = "Beat 10,000 enemy soldiers.",
		earned = best("kill", 10000),
	},
	{
		key = "titan",
		id = Ids.titan,
		name = "Titan",
		desc = "Own a Titan building.",
		earned = function(me)
			for id in me.index do
				if Buildings.byId[id] and Buildings.byId[id].rarity == "Titan" then
					return true
				end
			end
			return false
		end,
	},
	{
		key = "all_instincts",
		id = Ids.all_instincts,
		name = "Hive Mind",
		desc = "Learn every instinct.",
		earned = function(me)
			for _, def in Research.list do
				if not me.research.done[def.id] then
					return false
				end
			end
			return true
		end,
	},
	{
		key = "trillionaire",
		id = Ids.trillionaire,
		name = "Sugar Trillionaire",
		desc = "Earn a trillion Sugar in all.",
		earned = stat("earn", 1e12),
	},
	{
		key = "secret",
		id = Ids.secret,
		name = "???",
		desc = "Someone in the yard never blinks. Pay him a visit.",
		earned = function(_, body)
			return body ~= nil and ((body - GNOME) * Vector3.new(1, 0, 1)).Magnitude < NEAR
		end,
	},
}

return list
