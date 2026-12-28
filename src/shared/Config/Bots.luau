--!strict
-- Wild colonies: rivals run by the server that move into free plots while a yard is quiet. Times are in seconds.
-- "Strength" is UnitService.strength: what a colony's barracks can field, about 35 for a lone Guard Ant.
local Raids = require(script.Parent.Raids)

export type Temper = {
	id: string,
	strength: number, -- of the people it is measured against; under 1, so a fair fight is theirs to win
	land: number, -- territories it wants to hold
	kinds: { [string]: boolean }, -- what it goes for
	rest: number, -- multiplies every pause
	raidGap: number?, -- between raids on other wild colonies; nil = never. Those on players: Config/Raids
	courage: number, -- stands and fights unless the enemy is this many times stronger
	barracks: number, -- it builds at most this many
}
export type Bonus = { floor: number, minutes: number }

local Bots = {
	MAX = 3,
	FREE_PLOTS = 1, -- always left empty, so whoever joins has a plot at once
	THINK = 0.5, -- seconds between looks at the yard; each colony decides on every second one

	FIRST_ARRIVAL = { 25, 40 }, -- after the first player settled in
	ARRIVAL_GAP = { 70, 130 },
	MOVED_ON = 300, -- a colony whose mound stays occupied this long gives up and leaves

	CAPTURE_HOMES = false, -- true lets their own armies occupy anybody's mound; war parties: `bold` in Config/Raids

	-- Peace. New colonies (Game.PROTECTION) and anyone still in the tutorial are left alone altogether.
	PEACE_AFTER_JOINING = 180,
	RAID_GAP = 360, -- before another wild colony raids the same wild one again; never two at once
	RAID_TIME = 210, -- marching included, then they go home
	RETREAT = 0.35, -- share of the army left when an attack is called off

	EXPAND_ODDS = 1.1, -- how strong it must be next to a wild garrison and its waves (Logic/Lineup.worth) to try
	EXPAND_TIME = 280,
	REACT = { 1.5, 5 }, -- before it answers an attack
	REST = { 18, 45 }, -- between plans
	PATROL = { 50, 110 }, -- standing guard at one place while there is nothing to win

	-- Strength. The first colony is measured against the weakest player here, the others against the average.
	MIN_REFERENCE = 150, -- what the tutorial leaves you with: a Guard Ant and two Soldier Ants
	LEAST = 112, -- about what wins a Twig Camp from the wild: with less it would hold no land to fight over
	TUNE = { 0.25, 3 }, -- how far soldiers may differ from the catalogue to match the target
	RETUNE = 0.08, -- smaller changes than this are not worth it
	UPGRADE = 1.5, -- a target this far above the catalogue strength of its barracks: replace the weakest one
	DOWNGRADE = 0.4, -- this far below: the strongest goes at once
	SOLDIER_CAP = 14, -- far below a player's

	-- Building
	DIG_WORK = { 30, 115 }, -- digger-seconds, whatever the catalogue says; all five diggers share it
	DIG_FIRST = 4,
	DIG_GAPS = {
		{ count = 7, gap = { 7, 15 } },
		{ count = 12, gap = { 25, 45 } },
		{ count = 99, gap = { 60, 120 } },
	},
	MAX_BUILDINGS = 26, -- the two it arrives with included
	MAX_CHUNKS = 24, -- land, of 64
	ORDER = {
		"barracks",
		"forager",
		"barracks",
		"forager",
		"chamber",
		"decor",
		"barracks",
		"forager",
		"decor",
	},

	-- What a player gets for beating them, on top of the usual quests. Sugar only: minutes of the player's own income,
	-- never less than the floor.
	LAND_BONUS = { floor = 200, minutes = 2 } :: Bonus,
	MOUND_BONUS = { floor = 1000, minutes = 4 } :: Bonus,
	BONUS_GAP = 180,
	BONUS_PER_HOUR = 4,

	-- A colony of the top level (Raids.level.MOST) whose mound a player takes is gone from this yard for good. Its plot
	-- stays free of wild colonies this long, and there is one fewer of them; whoever comes then is a stranger of level I.
	wiped = { EMPTY = 1800, bonus = { floor = 5000, minutes = 20 } :: Bonus },

	-- Guard Ants that never leave the mound, on top of the army, so it is never empty: many and weak, a crowd to cut
	-- through. `share` = the strength of all of them together, next to what the army should have.
	keepers = {
		unit = "worker_guard",
		count = { 8, 10, 12, 14, 16 }, -- by level
		share = 0.25,
		GAP = 1.5, -- seconds from one to the next
		QUIET = 25, -- seconds without an enemy on the mound before new ones come
	},

	-- The rival: one wild colony of level I or so that a player who never beat one is asked to beat, see RivalService.
	rival = {
		AFTER = 600, -- seconds of play before there is one
		-- Until they have beaten one it is this strong at most, next to their whole army, and weaker with every EASIER
		-- seconds of play it takes them: a mound is besieged where its soldiers hatch, so an even fight is lost there.
		SHARE = 0.2,
		GROWN = { strength = 2000, share = 0.32 }, -- for whoever has an army like that, more than an hour of play brings
		EASIER = 300,
		EASING = 0.88,
		KEEPERS = 18, -- of them at its mound, a horde,
		HORDE = 1.5, -- as strong together as its army, times this
		LEAST = 30, -- of strength; about one Guard Ant
		PATIENCE = 1200, -- seconds the goal stands first in line; then those after it go on without it
		amber = 40,
		sugar = { floor = 5000, minutes = 8 } :: Bonus,
		building = "pebble_mine",
	},

	tempers = {} :: { Temper },
	names = {
		"Amberjaw",
		"Thornback",
		"Mudfoot",
		"Rustleg",
		"Nettle",
		"Gravelback",
		"Duskmarch",
		"Briar",
		"Flintmaw",
		"Mosscap",
		"Cinderleg",
		"Hollowroot",
	},
}
local EASY = { TwigCamp = true, PebbleGarrison = true }
local MEDIUM = { TwigCamp = true, PebbleGarrison = true, DewWell = true }
local ALL = { TwigCamp = true, PebbleGarrison = true, DewWell = true, FlowerLab = true, StumpFort = true }
-- In the order they arrive, so a quiet yard starts with a mild one.
Bots.tempers = {
	{
		id = "steady",
		strength = 0.75,
		land = 3,
		kinds = MEDIUM,
		rest = 1,
		raidGap = 600,
		courage = 1.6,
		barracks = 4,
	},
	{ id = "timid", strength = 0.65, land = 2, kinds = EASY, rest = 1.5, courage = 1, barracks = 3 },
	{
		id = "bold",
		strength = 0.9,
		land = 4,
		kinds = ALL,
		rest = 0.6,
		raidGap = 420,
		courage = 3,
		barracks = 4,
	},
}

-- "Wild Amberjaw II": the level is part of the name, so every message about it tells how strong it is.
function Bots.colonyName(name: string, level: number): string
	return `Wild {Bots.shortName(name, level)}`
end

function Bots.shortName(name: string, level: number): string
	return `{name} {Raids.numerals[level]}`
end
return Bots
