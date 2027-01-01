--!strict
-- The yard: six identical 60-degree sectors around the Picnic. Everything is at y = 0.
-- Along a plot's axis, outward: Picnic, Stump Fort, Pebble Garrison, Twig Camp (that plot's front outpost), plot.
-- Between axes: Flower Lab, then Dew Well. The Market Log sits between plots 1 and 6, outside the fighting.
local Types = require(script.Parent.Parent.Types)
local Game = require(script.Parent.Game)

local Territories = {
	list = {} :: { Types.TerritoryDef },
	byId = {} :: { [string]: Types.TerritoryDef },
	first = nil :: any, -- set below
	kinds = {} :: { [string]: Types.TerritoryKindDef },
	PLOT_DISTANCE = 620, -- plot centre to world centre
	WORLD_RADIUS = 900,
	EGG_AT = 2, -- the capture that brings a free queen egg, once: the first one after the tutorial
	EGG = "silver",
	-- Land goes free when its holder leaves; what nobody owns when they come back they may take back without a fight, see
	-- LandService. KEEP = seconds away after which it is forgotten, OFFER = seconds the offer stands during a visit,
	-- REST = seconds after taking land back before the next offer.
	BACK = { KEEP = 7 * 86400, OFFER = 900, REST = 300 },
	FIRST_FLAG = 5, -- times faster goes the flag of a colony that never took a place, over a camp; it waits for the wave
	FIRST_RUN = 2.2, -- times faster run its soldiers until then, during the tutorial
	FIRST_HATCH = 4, -- seconds each of them takes meanwhile, one after the other, with a bar that fills up
	MARKET = CFrame.new(), -- set below; faces the centre
	MOUND = CFrame.new(), -- the way down to the challenge, beside the Night Market; faces who comes from the stalls
}

-- Species by their part in a line-up, weakest first. A garrison or wave that has to be stronger than it is written down
-- takes the best species that isn't too good, then gets the rest in health and damage. A new species joins with one word.
Territories.ladders = {
	ground = {
		"worker_guard",
		"soldier",
		"ground_beetle",
		"bullet_ant",
		"cricket",
		"weevil",
		"stag_beetle",
		"mantis",
		"tarantula",
		"hercules",
		"centipede",
	},
	sky = { "spitter", "venom_adept", "scorpion", "mantis", "hercules" }, -- on foot, but reaches fliers
	siege = { "bombardier", "antlion", "scorpion" },
	air = { "flying_ant", "wasp", "hornet", "dragonfly", "firefly", "emperor_moth" },
} :: { [string]: { string } }

Territories.war = {
	SLACK = 0.87, -- a species may be this much too good for its place, and is weakened to fit
	TOUGH = 0.15, -- how much more of a boost goes into health than into damage; 0 = the same
	OVERKILL = 0.85, -- a boost is raised to this: few very strong soldiers beat many of the same strength
	FLIERS = 0.2, -- an army of nothing but fliers is worth this much more to a garrison: it all arrives at once
	ELITE = 1.35, -- boosted beyond this, a soldier is drawn bigger and darker
	MEMORY = 900, -- seconds a colony counts as strong as it was, so that stashing barracks hides nothing
	SIEGE_MEMORY = 0.75, -- an army counts as at least this share of the most it was during this siege
	BEATEN = 0.1, -- share of the attackers of a wild place that may still live when their attack counts as beaten
	FOUGHT = 300, -- seconds for which soldiers fallen over a held place count as its defence
	REFRESH = 0.12, -- an idle garrison is changed once its strength is this far off
	LOOK = 5, -- seconds between looks at who is the strongest
	-- What the war room says, by the player's strength next to Logic/Lineup.worth. Measured with tools/war.
	odds = {
		{ from = 2, text = "An easy win", level = "good" },
		{ from = 1.3, text = "You should win", level = "good" },
		{ from = 0.7, text = "It could go either way", level = "even" },
		{ from = 0, text = "Too strong for you", level = "bad" },
	},
}

-- stylua: ignore start
local kinds: { Types.TerritoryKindDef } = {
	{ kind = "Picnic", name = "The Picnic", workers = 80, income = 0.25, research = 0, captureTime = 150, respawn = 120, difficulty = "Deadly",
		matches = 0.84, relief = 25,
		retake = { every = { 500, 830 }, share = 0.34, grows = 0.08, most = 0.75, count = { 6, 14 }, prize = { floor = 1500, minutes = 3 } },
		defenders = { { unit = "stag_beetle", count = 2 }, { unit = "bullet_ant", count = 4 }, { unit = "venom_adept", count = 4 }, { unit = "bombardier", count = 4 }, { unit = "wasp", count = 2 } },
		reinforcements = {
			{ share = 0.34, units = { { unit = "bullet_ant", count = 4 }, { unit = "venom_adept", count = 2 } } },
			{ share = 0.34, units = { { unit = "wasp", count = 3 }, { unit = "bombardier", count = 3 } } },
			{ share = 0.38, units = { { unit = "stag_beetle", count = 1 }, { unit = "bullet_ant", count = 3 }, { unit = "venom_adept", count = 3 } } },
			{ share = 0.42, units = { { unit = "stag_beetle", count = 2 }, { unit = "bombardier", count = 3 }, { unit = "venom_adept", count = 3 } } },
		} },
	{ kind = "StumpFort", name = "Stump Fort", workers = 40, income = 0.2, research = 0, captureTime = 90, respawn = 90, difficulty = "Hard",
		retake = { every = { 830, 1250 }, share = 0.26, grows = 0.04, most = 0.5, count = { 4, 8 }, prize = { floor = 400, minutes = 1.5 } },
		defenders = { { unit = "bullet_ant", count = 3 }, { unit = "bombardier", count = 2 }, { unit = "spitter", count = 4 }, { unit = "soldier", count = 4 } },
		reinforcements = {
			{ share = 0.34, units = { { unit = "bullet_ant", count = 3 }, { unit = "spitter", count = 2 } } },
			{ share = 0.34, units = { { unit = "bullet_ant", count = 4 }, { unit = "spitter", count = 2 } } },
			{ share = 0.42, units = { { unit = "bullet_ant", count = 4 }, { unit = "bombardier", count = 2 } } },
		} },
	{ kind = "FlowerLab", name = "Flower Lab", workers = 40, income = 0.2, research = 0.05, captureTime = 90, respawn = 90, difficulty = "Hard",
		defenders = { { unit = "ground_beetle", count = 3 }, { unit = "bombardier", count = 2 }, { unit = "spitter", count = 4 }, { unit = "flying_ant", count = 2 } },
		reinforcements = {
			{ share = 0.34, units = { { unit = "ground_beetle", count = 5 } } },
			{ share = 0.34, units = { { unit = "flying_ant", count = 2 }, { unit = "spitter", count = 4 } } },
			{ share = 0.42, units = { { unit = "ground_beetle", count = 4 }, { unit = "bombardier", count = 2 } } },
		} },
	{ kind = "DewWell", name = "Dew Well", workers = 30, income = 0.15, research = 0, captureTime = 70, respawn = 75, difficulty = "Medium",
		defenders = { { unit = "ground_beetle", count = 2 }, { unit = "bombardier", count = 2 }, { unit = "soldier", count = 4 }, { unit = "spitter", count = 3 } },
		reinforcements = {
			{ share = 0.3, units = { { unit = "ground_beetle", count = 2 }, { unit = "spitter", count = 2 } } },
			{ share = 0.3, units = { { unit = "ground_beetle", count = 3 }, { unit = "spitter", count = 1 } } },
			{ share = 0.38, units = { { unit = "ground_beetle", count = 3 }, { unit = "bombardier", count = 2 } } },
		} },
	{ kind = "PebbleGarrison", name = "Pebble Garrison", workers = 20, income = 0.15, research = 0, captureTime = 45, respawn = 60, difficulty = "Easy",
		defenders = { { unit = "soldier", count = 5 }, { unit = "spitter", count = 3 } },
		reinforcements = {
			{ share = 0.27, units = { { unit = "ground_beetle", count = 2 }, { unit = "spitter", count = 1 } } },
			{ share = 0.32, units = { { unit = "ground_beetle", count = 2 }, { unit = "spitter", count = 2 } } },
		} },
	{ kind = "TwigCamp", name = "Twig Camp", workers = 10, income = 0.05, research = 0, captureTime = 20, respawn = 45, difficulty = "Very easy",
		defenders = { { unit = "worker_guard", count = 2 } },
		reinforcements = { { share = 0.38, units = { { unit = "worker_guard", count = 2 } } } } },
	{ kind = "Home", name = "Home Mound", workers = 0, income = 0, research = 0, captureTime = 45, respawn = 0, difficulty = "Player",
		defenders = {}, reinforcements = {} },
}
-- stylua: ignore end
for _, k in kinds do
	Territories.kinds[k.kind] = k
end

-- The garrison of a colony that never took one, in front of its own mound: the army from the tutorial and one Soldier Den
-- more can win it. It gives what every garrison gives.
local first: Types.TerritoryKindDef = table.clone(Territories.kinds.PebbleGarrison)
first.defenders = { { unit = "worker_guard", count = 3 } }
first.reinforcements = { { share = 0.38, units = { { unit = "worker_guard", count = 2 } } } }
first.captureTime = 25
first.difficulty = "Very easy"
Territories.first = first :: Types.TerritoryKindDef

-- What a place is like right now; `land` is its public state.
function Territories.kindOf(id: string, land: Types.PublicTerritory?): Types.TerritoryKindDef
	return if land and land.easy then first else Territories.kinds[Territories.byId[id].kind]
end

-- Direction of sector `i` (1-based, fractions allowed); sector 1 points to -Z.
local function dir(i: number): Vector3
	local a = math.rad((i - 1) * 60)
	return Vector3.new(math.sin(a), 0, -math.cos(a))
end

local function add(
	id: string,
	kind: Types.TerritoryKind,
	name: string,
	i: number,
	distance: number,
	radius: number,
	homeSlot: number?
)
	local def: Types.TerritoryDef = {
		id = id,
		kind = kind,
		name = name,
		position = dir(i) * distance,
		radius = radius,
		facing = math.rad(-(i - 1) * 60),
		homeSlot = homeSlot,
	}
	table.insert(Territories.list, def)
	Territories.byId[id] = def
end

add("picnic", "Picnic", "The Picnic", 1, 0, 60)
local stumps =
	{ "Old Oak Stump", "Birch Stump", "Mossy Stump", "Split Stump", "Hollow Stump", "Charred Stump" }
local forts = {
	"Slate Garrison",
	"Quartz Garrison",
	"Flint Garrison",
	"Marble Garrison",
	"Chalk Garrison",
	"Basalt Garrison",
}
local camps = { "Acorn Camp", "Willow Camp", "Bramble Camp", "Fern Camp", "Thistle Camp", "Maple Camp" }
local labs = { "Poppy Lab", "Tulip Lab", "Aster Lab", "Violet Lab", "Marigold Lab", "Bluebell Lab" }
local wells = { "Drip Well", "Puddle Well", "Hose Well", "Bucket Well", "Birdbath Well", "Gutter Well" }
for i = 1, Game.MAX_PLAYERS do
	add("stump_" .. i, "StumpFort", stumps[i], i, 155, 36)
	add("pebble_" .. i, "PebbleGarrison", forts[i], i, 290, 32)
	add("twig_" .. i, "TwigCamp", camps[i], i, 415, 28, i)
	add("flower_" .. i, "FlowerLab", labs[i], i + 0.5, 235, 34)
	add("dew_" .. i, "DewWell", wells[i], i + 0.5, 390, 34)
	add("home_" .. i, "Home", "Home Mound " .. i, i, Territories.PLOT_DISTANCE, 45, i)
end

-- How much a kind of land is worth to its holder, only to tell weak land from strong. 10 workers weigh as much as 1%.
function Territories.worth(kind: Types.TerritoryKindDef): number
	local tribute = if kind.kind == "Home" then Game.HOME_TRIBUTE else 0
	return (kind.income + kind.research + tribute) * 100 + kind.workers / 10
end

-- Plot frame: origin at the plot centre on the ground, -Z facing the Picnic.
function Territories.plotCFrame(slot: number): CFrame
	local p = dir(slot) * Territories.PLOT_DISTANCE
	return CFrame.lookAt(p, Vector3.zero)
end

do
	local p = dir(6.5) * 640
	Territories.MARKET = CFrame.lookAt(p, Vector3.zero)
	Territories.MOUND = Territories.MARKET * CFrame.new(128, 0, -54) * CFrame.Angles(0, math.rad(48), 0)
end

return Territories
