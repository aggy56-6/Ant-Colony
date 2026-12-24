--!strict
-- The Ant Games: what one can play at the ant mound beside the Night Market, how long each game rests afterwards, and
-- what the prize wheel holds. The rules of a game are in Logic/Trial and Logic/Games.
local Races = require(script.Parent.Games.ant_race)
local Leaves = require(script.Parent.Games.leaf_catch)
local Tunnels = require(script.Parent.Games.tunnel_dash)
local Trial = require(script.Parent.Trial)

export type Game = {
	id: string,
	name: string,
	what: string, -- one plain line: what the player does
	icon: string,
	tone: string,
	cooldown: number, -- seconds from the first tick of a run to the next run, also while away
	seconds: number, -- the longest a run lasts
	reward: "amber" | "wheel",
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
	step: number?, -- building: rarities above (or below) the best the colony has a few of
}

local MINUTE = 60

local Minigames = {
	NAME = "Ant Games",
	TICKS = 30, -- a second, for every game
	DOOR = 60, -- studs from the mound within which one can play

	-- How much a player's own device may be ahead of, or behind, the server.
	AHEAD = 15, -- ticks
	BACKLOG = 10 * 30, -- most ticks saved up by a bad connection
	BATCH = 4 * 30, -- most ticks in one message
	SEND = 0.4, -- seconds between two messages
	SILENCE = 20, -- seconds without a message that end a run
	PAUSE = 180, -- seconds a run may stand still

	AMBER_PER_DAY = 60, -- most Amber from the wheel in one UTC day; after that its Amber slices hold Sugar
	OWNED = 3, -- buildings of a rarity that make it one the colony "has"

	games = {
		{
			id = "last_ant",
			name = Trial.NAME,
			what = "Fight off waves of bugs with your ants!",
			icon = "trial",
			tone = "berry",
			cooldown = 35 * MINUTE,
			seconds = Trial.LONGEST / Trial.TICKS,
			reward = "amber",
			unit = "points",
			tiers = { 0, 500, 1500, 3000, 6000 },
		},
		{
			id = "ant_race",
			name = "Ant Race",
			what = "Steer your ant and be first at the finish!",
			icon = "run",
			tone = "dew",
			cooldown = 20 * MINUTE,
			seconds = Races.seconds,
			reward = "wheel",
			unit = "points",
			tiers = Races.tiers,
		},
		{
			id = "leaf_catch",
			name = "Leaf Catch",
			what = "Catch the falling leaves!",
			icon = "leaf",
			tone = "leaf",
			cooldown = 25 * MINUTE,
			seconds = Leaves.seconds,
			reward = "wheel",
			unit = "points",
			tiers = Leaves.tiers,
		},
		{
			id = "tunnel_dash",
			name = "Tunnel Dash",
			what = "Run through the tunnel and don't bump!",
			icon = "shovel",
			tone = "honey",
			cooldown = 30 * MINUTE,
			seconds = Tunnels.seconds,
			reward = "wheel",
			unit = "points",
			tiers = Tunnels.tiers,
		},
	} :: { Game },

	-- One wheel for each tier, eight slices each. Amounts are measured so that somebody who plays whenever a game is
	-- ready earns about a third more than without; see `lune run tools/wheel`.
	wheels = {
		{
			{ kind = "sugar", chance = 26, minutes = 3, least = 150 },
			{ kind = "building", chance = 12, step = -2 },
			{ kind = "sugar", chance = 18, minutes = 5, least = 250 },
			{ kind = "amber", chance = 12, amount = 2 },
			{ kind = "goods", chance = 14, minutes = 6 },
			{ kind = "boost", chance = 11, key = "speed", minutes = 3 },
			{ kind = "sugar", chance = 5, minutes = 10, least = 500 },
			{ kind = "building", chance = 2, step = -1 },
		},
		{
			{ kind = "sugar", chance = 24, minutes = 4, least = 250 },
			{ kind = "building", chance = 14, step = -2 },
			{ kind = "sugar", chance = 17, minutes = 7, least = 400 },
			{ kind = "amber", chance = 12, amount = 3 },
			{ kind = "goods", chance = 13, minutes = 8 },
			{ kind = "boost", chance = 10, key = "speed", minutes = 4 },
			{ kind = "sugar", chance = 5, minutes = 14, least = 800 },
			{ kind = "building", chance = 5, step = -1 },
		},
		{
			{ kind = "sugar", chance = 22, minutes = 6, least = 400 },
			{ kind = "building", chance = 16, step = -1 },
			{ kind = "sugar", chance = 16, minutes = 10, least = 600 },
			{ kind = "amber", chance = 12, amount = 5 },
			{ kind = "goods", chance = 12, minutes = 10 },
			{ kind = "boost", chance = 11, key = "sugar", minutes = 4 },
			{ kind = "sugar", chance = 5, minutes = 20, least = 1500 },
			{ kind = "building", chance = 6, step = 0 },
		},
		{
			{ kind = "sugar", chance = 20, minutes = 8, least = 600 },
			{ kind = "building", chance = 18, step = -1 },
			{ kind = "sugar", chance = 15, minutes = 13, least = 1000 },
			{ kind = "amber", chance = 13, amount = 8 },
			{ kind = "boost", chance = 11, key = "speed", minutes = 6 },
			{ kind = "building", chance = 12, step = 0 },
			{ kind = "boost", chance = 7, key = "sugar", minutes = 6 },
			{ kind = "building", chance = 4, step = 1 },
		},
		{
			{ kind = "sugar", chance = 18, minutes = 12, least = 1000 },
			{ kind = "building", chance = 19, step = 0 },
			{ kind = "sugar", chance = 14, minutes = 20, least = 1800 },
			{ kind = "amber", chance = 14, amount = 12 },
			{ kind = "boost", chance = 11, key = "speed", minutes = 8 },
			{ kind = "building", chance = 10, step = 1 },
			{ kind = "boost", chance = 11, key = "sugar", minutes = 8 },
			{ kind = "amber", chance = 3, amount = 30 },
		},
	} :: { { Prize } },
	byId = {} :: { [string]: Game },
}
for _, game in Minigames.games do
	Minigames.byId[game.id] = game
end

-- Which of the five wheels a score earns. Everybody who plays spins at least the first.
function Minigames.tier(game: Game, score: number): number
	local tier = 1
	for i, from in game.tiers do
		if score >= from then
			tier = i
		end
	end
	return tier
end
return Minigames
