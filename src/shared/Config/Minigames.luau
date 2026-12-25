--!strict
-- The Ant Games: what one can play at the ant mound beside the Night Market, how long the games rest afterwards, and
-- what the prize wheel holds. The rules of a game are in Logic/Trial and Logic/Games.
local Races = require(script.Parent.Games.ant_race)
local Leaves = require(script.Parent.Games.leaf_catch)
local Tunnels = require(script.Parent.Games.tunnel_dash)
local Trial = require(script.Parent.Trial)
local Types = require(script.Parent.Parent.Types)

export type Game = {
	id: string,
	name: string,
	what: string, -- one plain line: what the player does
	tone: string,
	cooldown: number, -- seconds from the first tick of a run to the next run, also while away
	seconds: number, -- the longest a run lasts
	queen: boolean?, -- only for colonies that have a queen
	reward: "amber" | "wheel", -- the games with a wheel share one rest: playing one uses up all of them
	unit: string, -- what the score counts
	tiers: { number }, -- five rising scores; the last one reached says which wheel is spun
}
-- What a slice of the wheel may hold. The server makes a `Types.WheelSlice` of it, with this player's amounts.
export type Prize = {
	kind: "sugar" | "amber" | "goods" | "boost" | "building",
	chance: number, -- per cent
	minutes: number?, -- sugar, goods: of what the colony makes; boost: how long
	least: number?, -- sugar: at least this much
	amount: number?, -- amber
	key: string?, -- boost
	step: number?, -- building: tiers above (or below) the player's own, see Logic/Wheel.rank
}

local MINUTE = 60
local REST = 25 * MINUTE -- of the games that share one

local Minigames = {
	NAME = "Ant Games",
	-- The Power that opens them, for good. Simulated players who buy barracks between their foragers have 117 when the
	-- tutorial ends and this after 5 to 9 minutes: it is four Soldier Dens more.
	POWER = 500,
	TICKS = 30, -- a second, for every game
	DOOR = 60, -- studs from the mound within which one can play

	-- How much a player's own device may be ahead of, or behind, the server.
	AHEAD = 15, -- ticks
	BACKLOG = 10 * 30, -- most ticks saved up by a bad connection
	BATCH = 4 * 30, -- most ticks in one message
	SEND = 0.4, -- seconds between two messages
	SILENCE = 20, -- seconds without a message that end a run
	PAUSE = 180, -- seconds a run may stand still

	AMBER_PER_DAY = 40, -- most Amber from the wheel in one UTC day; after that its Amber slices hold Sugar
	OWNED = 3, -- buildings of a rarity that make it one the colony "has"

	games = {
		{
			id = "last_ant",
			name = Trial.NAME,
			what = "Fight off waves of bugs with your ants!",
			tone = "berry",
			cooldown = 35 * MINUTE,
			queen = true,
			seconds = Trial.LONGEST / Trial.TICKS,
			reward = "amber",
			unit = "points",
			tiers = { 0, 500, 1500, 3000, 6000 },
		},
		{
			id = "ant_race",
			name = "Ant Race",
			what = "Jump over the stones and win the race!",
			tone = "dew",
			cooldown = REST,
			seconds = Races.seconds,
			reward = "wheel",
			unit = "points",
			tiers = Races.tiers,
		},
		{
			id = "leaf_catch",
			name = "Leaf Catch",
			what = "Catch what falls, but not the rain!",
			tone = "leaf",
			cooldown = REST,
			seconds = Leaves.seconds,
			reward = "wheel",
			unit = "points",
			tiers = Leaves.tiers,
		},
		{
			id = "tunnel_dash",
			name = "Tunnel Dash",
			what = "Dig down fast! A mole is behind you!",
			tone = "honey",
			cooldown = REST,
			seconds = Tunnels.seconds,
			reward = "wheel",
			unit = "points",
			tiers = Tunnels.tiers,
		},
	} :: { Game },

	-- One wheel for each tier, eight slices each. One rest is 25 minutes, so nobody gets more than two or three spins an
	-- hour: a middling player some 20 minutes of income out of the Sugar and goods here. Sugar and Amber are more than
	-- half of every wheel, buildings a treat.
	-- Buildings go by the player's own tier: usually that one or the one below, never lower, and on every wheel one rare
	-- prize from the tier above.
	wheels = {
		{
			{ kind = "sugar", chance = 28, minutes = 5, least = 250 },
			{ kind = "building", chance = 6, step = -1 },
			{ kind = "sugar", chance = 19, minutes = 8, least = 400 },
			{ kind = "amber", chance = 15, amount = 3 },
			{ kind = "goods", chance = 14, minutes = 9 },
			{ kind = "boost", chance = 11, key = "speed", minutes = 5 },
			{ kind = "sugar", chance = 6, minutes = 15, least = 750 },
			{ kind = "building", chance = 1, step = 1 },
		},
		{
			{ kind = "sugar", chance = 28, minutes = 6, least = 400 },
			{ kind = "building", chance = 7, step = -1 },
			{ kind = "sugar", chance = 19, minutes = 11, least = 600 },
			{ kind = "amber", chance = 15, amount = 5 },
			{ kind = "goods", chance = 13, minutes = 12 },
			{ kind = "boost", chance = 10, key = "speed", minutes = 6 },
			{ kind = "sugar", chance = 6, minutes = 22, least = 1200 },
			{ kind = "building", chance = 2, step = 1 },
		},
		{
			{ kind = "sugar", chance = 27, minutes = 9, least = 600 },
			{ kind = "building", chance = 8, step = 0 },
			{ kind = "sugar", chance = 18, minutes = 15, least = 900 },
			{ kind = "amber", chance = 16, amount = 8 },
			{ kind = "goods", chance = 12, minutes = 15 },
			{ kind = "boost", chance = 11, key = "sugar", minutes = 6 },
			{ kind = "sugar", chance = 6, minutes = 30, least = 2300 },
			{ kind = "building", chance = 2, step = 1 },
		},
		{
			{ kind = "sugar", chance = 24, minutes = 12, least = 900 },
			{ kind = "building", chance = 9, step = -1 },
			{ kind = "sugar", chance = 20, minutes = 20, least = 1500 },
			{ kind = "amber", chance = 20, amount = 12 },
			{ kind = "boost", chance = 11, key = "speed", minutes = 9 },
			{ kind = "building", chance = 6, step = 0 },
			{ kind = "boost", chance = 7, key = "sugar", minutes = 9 },
			{ kind = "building", chance = 3, step = 1 },
		},
		{
			{ kind = "sugar", chance = 22, minutes = 18, least = 1500 },
			{ kind = "building", chance = 10, step = 0 },
			{ kind = "sugar", chance = 18, minutes = 30, least = 2700 },
			{ kind = "amber", chance = 18, amount = 18 },
			{ kind = "boost", chance = 11, key = "speed", minutes = 12 },
			{ kind = "building", chance = 5, step = 1 },
			{ kind = "boost", chance = 11, key = "sugar", minutes = 12 },
			{ kind = "amber", chance = 5, amount = 30 },
		},
	} :: { { Prize } },
	byId = {} :: { [string]: Game },
}
for _, game in Minigames.games do
	Minigames.byId[game.id] = game
end

-- When a game has rested, by the saved moments of all games. Those that share a rest wait for the latest of them, which
-- is also what a save from the time when each had its own rest comes to.
function Minigames.readyAt(ready: { [string]: number }, id: string): number
	local at = ready[id] or 0
	if Minigames.byId[id].reward == "wheel" then
		for _, game in Minigames.games do
			if game.reward == "wheel" then
				at = math.max(at, ready[game.id] or 0)
			end
		end
	end
	return at
end

-- The most Power a colony ever had. What was reached counts, so nobody is locked out again by selling barracks.
function Minigames.power(me: Types.PlayerState): number
	return me.stats.power or 0
end

-- Whether the games are open to a colony. Whoever has played one before the games asked for Power may go on.
function Minigames.unlocked(me: Types.PlayerState): boolean
	return Minigames.power(me) >= Minigames.POWER or me.trial.score > 0 or next(me.minigames.best) ~= nil
end

-- Whether a colony lacks what a game asks for: `owned` are its queens.
function Minigames.locked(game: Game, owned: { [string]: number }): boolean
	return game.queen == true and next(owned) == nil
end

-- How many runs could be played one after the other now, of how many there are for this colony, and when the next is.
function Minigames.runs(
	ready: { [string]: number },
	owned: { [string]: number },
	now: number
): (number, number, number)
	local open, all, soonest = 0, 0, math.huge
	local shared = false
	for _, game in Minigames.games do
		if Minigames.locked(game, owned) or (game.reward == "wheel" and shared) then
			continue
		end
		shared = shared or game.reward == "wheel"
		local at = Minigames.readyAt(ready, game.id)
		all += 1
		open += if at <= now then 1 else 0
		soonest = math.min(soonest, at)
	end
	return open, all, soonest
end

-- Which of the five wheels a score earns; 0 for none, below the first threshold.
function Minigames.tier(game: Game, score: number): number
	local tier = 0
	for i, from in game.tiers do
		if score >= from then
			tier = i
		end
	end
	return tier
end
return Minigames
