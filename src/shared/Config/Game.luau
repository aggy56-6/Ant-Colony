--!strict
-- World-wide constants. Balance numbers live in the catalogue files next to this one.
local Game = {
	DATA_VERSION = 4,
	DATASTORE = "AntColony_v1",

	MAX_PLAYERS = 6,
	SPRINT = { times = 2.2, most = 90 }, -- running, compared with walk.speed; studs a second at most
	TRAVEL = { COOLDOWN = 3, GAP = 12 }, -- "Go there" on the map: seconds between two, studs outside a place's ring
	TILE = 2, -- studs per tile; building models are shrunk to fit
	PLOT_TILES = 96,
	CHUNK_TILES = 12, -- land is bought in 12x12-tile chunks
	START_CHUNKS = { "2,0", "3,0", "4,0", "5,0", "2,1", "3,1", "4,1", "5,1", "2,2", "3,2", "4,2", "5,2" },
	LAND_BASE_COST = 1500,
	LAND_GROWTH = 1.25,

	START_SUGAR = 500,
	START_AMBER = 0,
	-- No chamber stands at the start: the first forager is idle until the player has built one, which is how the
	-- tutorial shows what workers are for.
	START_INVENTORY = { crumb_pile = 1, egg_chamber = 1, sentry_mound = 1 },
	-- The first minutes: nobody waits for their first few digs, and the first workers have a haul ready at once.
	QUICK_DIGS = 8,
	QUICK_DIG_TIME = 1,
	FIRST_HAUL = 40,
	STASH_ASK = 60, -- digger-seconds of work on an unfinished building above which stashing it asks first
	START_BUILDINGS = { -- what a wild colony arrives with, already built; tile coordinates of the min corner
		{ id = "egg_chamber", x = 39, z = 15, rot = 0 },
		{ id = "egg_chamber", x = 51, z = 15, rot = 0 },
	},

	-- Bases for the modifier stack (Logic/Modifiers).
	BASE = {
		["forage.rate"] = 1,
		["forage.flat"] = 0, -- extra units per 10 s per staffed forager
		["storage.cap"] = 8000, -- goods one granary makes room for, shared by the foragers in its reach
		["goods.carry"] = 1, -- times all the room for goods, see CARRY_SECONDS
		["sell.price"] = 1,
		["income"] = 1,
		["workers.cap"] = 200,
		["workers.mult"] = 1,
		["workers.bonus"] = 0, -- workers that come from territories; they also raise the cap
		["majors.chance"] = 0,
		["soldiers.cap"] = 20,
		["diggers"] = 5,
		["build.speed"] = 1,
		["land.price"] = 1,
		["army.slots"] = 1,
		["conquer.cap"] = 7,
		["conquer.speed"] = 1,
		["conquer.points"] = 1,
		["research.speed"] = 1,
		["research.slots"] = 1,
		["craft.slots"] = 1,
		["craft.speed"] = 1,
		["shop.luck"] = 1.5,
		["shop.slots"] = 8, -- finds up to Epic on the shelves, plus every Common item, which never leaves the rotation
		["shop.steps"] = 1, -- how far each restock brings the promises of Logic/Stock closer
		["queen.luck"] = 1,
		["queen.slots"] = 1,
		["quest.slots"] = 5,
		["amber.gain"] = 1,
		["offline.minutes"] = 120, -- how long Auto Collect and Auto Sell go on together while away
		["offline.room"] = 1, -- times the room for goods, for those made while away
		["walk.speed"] = 20,
		["ally.slots"] = 1,
		["unit.damage"] = 1, -- also "unit.damage:<class>"; same for hp, range, speed
		["unit.hp"] = 1,
		["unit.range"] = 1,
		["unit.speed"] = 1,
	} :: { [string]: number },

	-- A colony has room for this much of every forager's catalogue output, so two make room for twice as many. It covers
	-- what is carried and what waits in foragers and granaries together: one round always empties everything.
	CARRY_SECONDS = 1200,
	AWAY_SECONDS = 4 * 3600, -- away, foragers take it slowly: an empty colony is full after this long, never sooner
	AWAY_GREET = 60, -- seconds away from which a returning player is welcomed back
	CARRY_LOOSE = 100, -- at least this much of goods no forager here makes, such as gifts
	-- Free Sugar is told in minutes of the colony's income. In the first two hours it is at most LEAST minutes and this
	-- share of the time played, see Economy.prizeMinutes.
	PRIZES = { LEAST = 1, SHARE = 0.15, GROWN = 120 },
	SELL_BACK = 0.1, -- share of cost returned when a building is sold
	SELL_ASK = { -- what is dear enough that selling it asks first
		RARITY = "Legendary", -- this rarity or a better one
		MINUTES = 10, -- or when new ones would cost more than the colony earns in this many minutes
		QUIET = 30 * 60, -- seconds without questions once the player ticked the box
	},

	MARKET_INTERVAL = 180,
	MARKET_MIN = 0.7,
	MARKET_MAX = 1.5,
	MARKET_STEP = 0.22, -- largest price change per interval
	SHOP_RESTOCK = 180, -- seconds; the clock is the same for everyone everywhere

	-- Together with the lengths in Config/Events: something every 13 minutes or so, and a boss every 50.
	EVENT_GAP = 240, -- seconds between event rolls
	EVENT_CHANCE = 0.8,
	NIGHT_MARKET_OPEN = 1200,
	NIGHT_MARKET_CLOSED = 2400,

	SIM_HZ = 10,
	SNAPSHOT_HZ = 5,
	CAPTURE_DECAY = 0.5, -- of capture speed, when a contender leaves
	CAPTURE_CREW_BONUS = 0.05, -- extra capture speed per unit after the first
	CAPTURE_CREW_MAX = 1.5,
	GIVE_UP_PAUSE = 300, -- seconds before a colony can retake land it gave up; longer than any garrison needs to return
	-- New players and everyone else leave each other alone for a while; see ProtectionService.
	PROTECTION = {
		SECONDS = 3000, -- of play after the tutorial; time away does not count
		TUTORIAL_MAX_PLAY = 3600, -- a tutorial nobody finishes stops holding the clock after this much play
		WARN = 300, -- seconds before the end at which they are told
		-- Kept for the newcomer next to whose plot it lies. All other land stays open to everyone.
		KINDS = { Home = true, TwigCamp = true, PebbleGarrison = true } :: { [string]: boolean },
	},
	-- Protection or not, nobody this many times stronger can take the front camp a player holds.
	BULLY = 10,
	BULLY_FLOOR = 150, -- a weaker colony than this counts as this strong: what the tutorial leaves you with
	HOME_TRIBUTE = 0.15, -- share of sale income a home's occupier skims; the owner loses nothing else
	FRIEND_BOOST = 0.1, -- per friend in the server
	FRIEND_BOOST_MAX = 0.3,

	QUEEN_ROLL_COST = 125,
	QUEST_TIER_SIZE = 3,
	RESEARCH_QUEUE = 5, -- most researches waiting for a free slot

	HAUL_SECONDS = 10, -- how often granaries, auto collect and auto sell run
	MAJOR_BONUS = 0.5, -- extra output of a forager staffed by a major
	-- Drips while its owner plays; while they are away its pool fills up to `pool` and then waits for them. Dripping day and
	-- night, five seeps would bring in twice as much as everything else a player can do.
	AMBER_SEEP = { amber = 10, seconds = 1800, pool = 40 },
	MUTATE_SECONDS = 60, -- each Mutation Pool rolls this often

	AUTOSAVE_SECONDS = 120,
}
return Game
