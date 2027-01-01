--!strict
-- Every type that crosses a module boundary. State tables here are replicated as-is, so:
--   * maps are keyed by STRING (user ids and plot slots included); arrays are dense
--   * no Instances, functions or metatables

export type Rarity =
	"Common"
	| "Uncommon"
	| "Rare"
	| "Epic"
	| "Legendary"
	| "Mythic"
	| "Secret"
	| "Divine"
	| "Titan"

export type BuildingKind = "forager" | "chamber" | "barracks" | "special" | "decor"

export type BuildingDef = {
	id: string,
	name: string,
	desc: string,
	kind: BuildingKind,
	rarity: Rarity,
	order: number, -- sort key inside its kind
	cost: number, -- sugar; 0 when not sold for sugar
	dearer: number?, -- every further copy costs this many times the one before; see Economy.price
	amber: number?, -- amber price (Night Market or amber-priced specials)
	robux: number?, -- suggested Robux price; needs a product id in Config/Passes to be sold
	shop: boolean, -- can appear in the rotating shop
	buildTime: number, -- seconds of work for one digger
	size: { number }, -- { width, depth } in tiles at rotation 0
	limit: number?, -- max owned per colony
	keep: boolean?, -- given once and never again, so it can be stashed but not sold
	requires: string?, -- research id
	prestige: number?, -- given by the prestige of this level and by nothing else; see Config/Rebirths
	-- kind-specific
	material: string?, -- forager
	rate: number?, -- forager: units per 10 s with every job filled
	jobs: number?, -- forager: workers it needs for its full rate
	workers: number?, -- chamber: workers housed
	majors: number?, -- chamber: how many of those can be majors (super workers)
	unit: string?, -- barracks
	squad: number?, -- barracks: units kept alive by this building
	spawnInterval: number?, -- barracks: seconds per unit
	aura: Aura?, -- special: buff to buildings/units around it
	modifiers: { Modifier }?, -- special: colony-wide while built
	tag: string?, -- special behaviour key, e.g. "storage", "craft", "queens"
}

export type Aura = { radius: number, stat: string, pct: number } -- radius in tiles, half the side of a square; same-id auras don't stack

export type MaterialDef = { id: string, name: string, price: number, color: Color3, order: number }

export type UnitClass = "infantry" | "heavy" | "flying" | "artillery" | "support" | "titan"
-- What a unit nobody can buy with Sugar does beyond fighting; see Config/Units.
export type Power = {
	kind: "aura"
		| "mend"
		| "web"
		| "ambush"
		| "drain"
		| "raise"
		| "cloud"
		| "eclipse"
		| "champion"
		| "burn"
		| "reborn"
		| "pull",
	name: string,
	text: string, -- one sentence for its card
	worth: number?, -- see Units.worth
	seconds: number?,
	rest: number?,
	bossSeconds: number?,
	bossRest: number?,
	times: number?,
	share: number?,
	health: number?,
	delay: number?,
	most: number?,
	radius: number?,
	every: number?,
	speed: number?,
}
export type UnitDef = {
	id: string,
	name: string,
	class: UnitClass,
	tier: number,
	hp: number,
	damage: number, -- per hit
	cooldown: number, -- seconds between hits
	range: number, -- studs, edge to edge
	speed: number, -- studs/s
	radius: number, -- collision radius in studs
	splash: number?, -- blast radius in studs
	hitsAir: boolean,
	hitsGround: boolean,
	projectile: "melee" | "spit" | "glob" | "sting" | "beam",
	heal: number?, -- support: hp restored per action to allies
	model: string, -- key into Models/Ants
	scale: number,
}

export type TerritoryKind =
	"Picnic"
	| "StumpFort"
	| "FlowerLab"
	| "DewWell"
	| "PebbleGarrison"
	| "TwigCamp"
	| "Home"
export type TerritoryDef = {
	id: string,
	kind: TerritoryKind,
	name: string,
	position: Vector3,
	radius: number, -- capture radius
	facing: number, -- radians about Y
	homeSlot: number?, -- TwigCamp/Home: the plot it belongs to
}
-- Soldiers of one species in a wild garrison or a wave of reinforcements. `boost` multiplies what they are worth.
export type Posting = { unit: string, count: number, boost: number? }
export type Wave = {
	share: number, -- its strength next to the army it is sent against; never less than `units` as they stand
	units: { Posting }, -- how many come, and the least they are; see Logic/Lineup
}
-- Strength next to the garrison of the place, or next to the holder's army where the garrison follows nobody.
export type Retake = {
	every: { number }, -- seconds between two attempts, least and most
	share: number,
	grows: number, -- added for each attempt that was beaten back
	most: number,
	count: { number }, -- soldiers in the first one, and the most there ever are
	prize: { floor: number, minutes: number }, -- Sugar for beating one back, see Config/Raids
}
export type TerritoryKindDef = {
	kind: TerritoryKind,
	name: string,
	workers: number,
	income: number, -- 0.05 = +5% sale income
	research: number, -- +research speed
	captureTime: number, -- seconds of uncontested occupation
	defenders: { Posting }, -- the least that stands there
	matches: number?, -- its garrison has this share of the strength of the strongest colony here
	relief: number?, -- seconds until one fallen guard is replaced while the fight for the place goes on
	reinforcements: { Wave }, -- evenly spread over the rise of a flag
	respawn: number, -- seconds before neutral defenders return when nobody holds it
	retake: Retake?, -- how the wild garrison tries to win it back from a player
	difficulty: string,
}

-- op "add" is summed onto the base, "pct" percentages are summed then multiplied, "mult" multiplies.
export type Modifier = { stat: string, op: "add" | "pct" | "mult", value: number }

export type ResearchBranch = "Swarm" | "Foraging" | "Colony"
export type ResearchDef = {
	id: string,
	name: string,
	desc: string,
	branch: ResearchBranch,
	cost: number,
	time: number,
	requires: { string },
	modifiers: { Modifier },
	unlocks: { string }, -- feature or building ids
}

export type QueenDef = {
	id: string,
	name: string,
	title: string,
	rarity: Rarity,
	modifiers: { Modifier }, -- at her first level, see Logic/Court
	color: Color3,
}

export type RecipeDef = {
	id: string,
	name: string,
	tier: number,
	time: number,
	materials: { [string]: number },
	buildings: { [string]: number },
	sugar: number,
	gives: string, -- building id
}

export type QuestDef = {
	id: string,
	text: string, -- "%s" is replaced by the target
	difficulty: "Easy" | "Medium" | "Hard" | "Insane",
	metric: string, -- a Bus metric name, see docs/ARCHITECTURE.md
	filter: string?, -- optional metric argument
	target: number,
	amber: number,
}

export type EventDef = {
	id: string,
	name: string,
	desc: string,
	chance: number, -- weight at each roll
	duration: number,
	modifiers: { Modifier }, -- applied to every colony while active
	marketShift: number, -- added to every price, 0.25 = +25%
	boss: string?, -- unit id of the boss placed at the Picnic
	drops: boolean?, -- the Amber Rain, see Config/Rain
	outposts: number?, -- event outposts held by enemies
	sky: string, -- key into Models/World/Sky
}

---------------------------------------------------------------- saved + replicated player state

export type Building = {
	id: string,
	x: number, -- tile of the footprint's min corner
	z: number,
	rot: number, -- 0..3 quarter turns
	doneAt: number?, -- server time it finishes; nil while queued or when finished
	queued: boolean?, -- true until a digger picks it up
	built: boolean,
	stored: number, -- forager output waiting
	lastTick: number, -- server time `stored` was last brought up to date
	worker: boolean, -- somebody works here
	mutation: string?,
	goods: { [string]: number }?, -- granary: what haulers brought in, by material, until its owner collects it
	stays: boolean?, -- a copy of the permanent stash; see Logic/Permanent
	work: number?, -- unfinished only: digger-seconds left at `lastTick`
}

export type QuestSlot = { id: string, progress: number, claimed: boolean }
export type HourlySlot = {
	id: string,
	arg: string?, -- the material it is about
	target: number, -- set for this colony when the hour began
	progress: number,
	claimed: boolean,
}
-- target = territory or event outpost id, nil = home; queue = targets still to come (Instinctive Conquest)
export type ArmySlot = { name: string, target: string?, queue: { string }? }
export type CraftSlot = { recipe: string, doneAt: number }
export type ShopItem = { id: string, stock: number }

-- See Logic/Stock for everything but the shelves
export type ShopState = {
	restockAt: number,
	items: { ShopItem },
	tier: number, -- place in Rarity.order the player has reached; never goes down
	since: { [string]: number }, -- rarity -> restocks since one of it or better came
	wish: string?, -- the building the player asked for
	wishSince: number,
}

export type Profile = {
	version: number,
	sugar: number,
	amber: number,
	createdAt: number,
	lastSeen: number,
	materials: { [string]: number },
	inventory: { [string]: number },
	buildings: { [string]: Building },
	nextUid: number,
	land: { [string]: boolean }, -- "cx,cz" chunk keys
	digQueue: { string }, -- uids in priority order
	digFocus: string?, -- the building every digger works on
	research: { done: { [string]: boolean }, active: { [string]: number }, queue: { string } }, -- active: id -> doneAt
	-- owned: copies kept, which are her level; met: everyone who ever came, sold ones too; pending: a guest who is here
	-- already, waiting for "keep" or "refund", with the Amber that would come back
	queens: {
		owned: { [string]: number },
		met: { [string]: boolean },
		equipped: { string },
		rolls: number,
		freeRollUsed: boolean,
		pending: { id: string, refund: number }?,
	},
	crafting: { [string]: CraftSlot }, -- "1", "2"...
	quests: { day: number, slots: { QuestSlot }, completed: number, tierClaimed: number },
	-- hour = of the unix clock; captured = territory ids that counted this hour; duels = beaten soldiers of players that did
	hourly: {
		hour: number,
		slots: { HourlySlot },
		bonus: boolean, -- claimed
		captured: { [string]: boolean },
		duels: number,
	},
	challenges: { claimed: { [string]: number }, best: { [string]: number }, day: number }, -- steps paid; see Config/Challenges; last UTC day counted
	trial: Trial,
	minigames: Minigames,
	spells: { readyAt: number, cast: number }, -- when the next one can be cast, server time; how many ever were
	bonus: { day: number, drops: number, land: boolean }, -- of UTC `day`: amber drops picked up, first capture paid
	shop: ShopState,
	armies: { [string]: ArmySlot }, -- "1".."4"
	assign: { [string]: string }, -- barracks uid -> army key
	stats: { [string]: number }, -- lifetime counters
	settings: { [string]: boolean | number | string },
	identity: { name: string, color: number, emblem: string }, -- color = palette index
	passes: { [string]: boolean }, -- owned gamepasses (cached)
	boosts: { [string]: number }, -- bought boosts: key -> when it ends; moved on by the time spent away
	wishes: { [string]: string }, -- rarity -> building id picked before paying for it
	receipts: { string }, -- recent purchase ids, newest last
	codes: { [string]: boolean },
	claims: { [string]: boolean }, -- one-time rewards
	daily: { day: number, claimed: number }, -- UTC day of the last calendar claim, claims ever made
	-- The UTC day, seconds played on it, and what was opened: number of the gift -> building id, kind of egg or PlayGifts.NOTHING
	playGifts: { day: number, seconds: number, claimed: { [string]: string } },
	index: { [string]: boolean }, -- building ids ever owned
	track: { [string]: number }, -- analytics: steps of each funnel in Config/Tracking that were sent
	badges: { [string]: boolean }, -- keys from Config/Badges: true = Roblox has awarded it, false = earned in the first minutes, to be awarded after them
	supercolony: SupercolonyMembership,
	-- stats.earn and stats.build when it was last done, and the levels whose reward was handed out; see Logic/Prestige
	prestige: { level: number, earned: number, built: number, paid: number },
	eggs: { [string]: number }, -- queen eggs waiting to be hatched, by kind from Config/Eggs
	groupGift: { readyAt: number, count: number }, -- the gift beside the gate, see Config/GroupGift; 0 = not started
	well: { round: number, thrown: number, base: number }, -- coins thrown for Sugar until the restock at `round`, see Logic/Well
	member: { day: number, was: boolean }, -- UTC day of the last gift for subscribers; whether the player was one last time
	kept: { [string]: number }, -- copies of ordinary buildings that were paid for or given, which a prestige leaves in the Stash
	dug: { [string]: number }, -- copies that were finished once and stand at once from then on; see Logic/Permanent
	everBuilt: { [string]: boolean }, -- building ids of which any copy was ever finished; one picked at a prestige then counts as dug
	landBack: LandBack, -- land this player held, to take back at the next visit; see LandService
	protection: number, -- seconds of play for which other players still can't attack a new colony; 0 = never again
}

-- `held` = what flies the player's flag right now, by territory id; false = under attack when they left. `offer` = what did
-- at the end of the visit before: place near today's plot -> the place it was then. Both are meant for plot `slot`. `most` =
-- how many places it was then, `leftAt` = when, `nextAt` = no offer before that.
export type LandBack = {
	slot: string,
	held: { [string]: boolean },
	offer: { [string]: string },
	most: number,
	leftAt: number,
	nextAt: number,
}
-- What the card about it says, most valuable first. Why not: "room" = holds as much as before, or as much as one can;
-- "taken" by somebody (`by`), "fight" = others are there, "boss", "new" = kept for a new player, "home" = somebody's mound,
-- "lost" = it was under attack when the player left.
export type LandOffer = {
	places: { { id: string, was: string?, state: string, by: string? } },
	free: number, -- how many of them come back with one press
	ends: number,
}

-- Last Ant Standing: the best run ever, what came of the last one, and the Amber of UTC `day`
export type Trial = {
	score: number,
	wave: number,
	lastWave: number,
	lastAmber: number,
	day: number,
	today: number,
}

-- One slice of the prize wheel, with what this player would get
export type WheelSlice = {
	kind: "sugar" | "amber" | "goods" | "boost" | "building",
	chance: number, -- per cent
	amount: number, -- Sugar, Amber, goods, seconds of a boost, buildings
	id: string?, -- material, boost key or building
}
export type WheelSpin = { game: string, tier: number, slices: { WheelSlice }, index: number }
-- The Ant Games, by id from Config/Minigames
export type Minigames = {
	ready: { [string]: number }, -- when it can be played again, server time
	best: { [string]: number }, -- highest score; Last Ant Standing keeps its own in `trial`
	day: number, -- the UTC day of `today`
	today: number, -- Amber won on the wheel
	spin: WheelSpin?, -- earned and already drawn, but not handed over yet
}

-- A player's side of a supercolony. The shared document decides who is a member; this only remembers where to look.
export type SupercolonyMembership = {
	id: string?,
	request: string?, -- asked to join, not answered yet
	op: { kind: "found" | "join", id: string, at: number, tag: string?, amber: number? }?, -- under way; settled on the next visit
	seq: number, -- last batch number handed out
	outbox: { SupercolonyBatch }, -- not confirmed in the shared document yet
	chestWeek: number, -- last weekly chest opened
	day: number, -- the UTC day of the counts below; Logic/Supercolony brings them up to date
	victims: { [string]: number }, -- rival user id -> trophies taken from their purse; some come back every day
	won: number, -- this day's trophies
	extra: number, -- and those of them from land and bosses
	places: { [string]: boolean }, -- territory ids that paid this day
}
-- Once sealed a batch never changes, and its number makes sure the shared document counts it once.
export type SupercolonyBatch = {
	seq: number,
	sealed: boolean,
	sugar: number,
	trophies: number,
	week: number,
	quests: { [string]: number },
}
export type SupercolonyRole = "matriarch" | "council" | "member"
export type SupercolonyMember = {
	name: string,
	role: SupercolonyRole,
	joinedAt: number,
	strength: number,
	trophies: number,
	donated: number,
	seq: number, -- last batch received
	helped: number, -- last week they added to a quest
}
-- The document all servers share, see server/Data/GroupStore
export type Supercolony = {
	id: string,
	rev: number, -- goes up with every write
	tag: string,
	name: string,
	color: number, -- palette index
	emblem: string,
	open: boolean, -- anyone strong enough may join; otherwise they ask
	minStrength: number,
	createdAt: number,
	disbanded: boolean?,
	funds: number,
	trophies: number,
	members: { [string]: SupercolonyMember },
	requests: { [string]: { name: string, strength: number, seq: number, at: number } },
	-- Former members, or people who took a request back; `mate` tells them apart. Empty on clients
	left: { [string]: { seq: number, at: number, banned: number?, mate: boolean? } },
	research: { [string]: number }, -- perk id -> level
	week: { id: number, progress: { [string]: number } },
}
export type SupercolonySummary = {
	id: string,
	tag: string,
	name: string,
	color: number,
	emblem: string,
	open: boolean,
	minStrength: number,
	trophies: number,
	members: number,
	size: number,
}

-- Computed on the server from the modifier stack; never saved.
export type Derived = {
	workers: number,
	workerCap: number,
	workerMult: number, -- times the workers a chamber houses
	jobs: number, -- workers wanted by all built foragers together
	employed: number, -- workers at a forager right now
	soldiers: number,
	soldierCap: number,
	hatching: { from: number, ends: number }?, -- the next of a new player's first soldiers, by the clock
	power: number, -- UnitService.strength: what all barracks together can field
	diggers: number,
	diggersBusy: number,
	conquered: number,
	conquerCap: number,
	drop: AmberDrop?, -- lying on the player's own land right now
	parted: { [string]: boolean }, -- user ids here who were in one supercolony with the player lately: no trophies
	protectedUntil: number?, -- see Logic/Protection
	rival: Rival?, -- the wild colony to beat, while there is one
	spoils: number?, -- until when every sale brings more, for beating another player's base
	revenge: { id: string, name: string, place: string, ends: number }?, -- who beat this player's base, and until when hitting back pays more
	landBack: LandOffer?, -- land to take back after coming back, until it is answered or the time is up
	bossShare: { share: number, amber: number }?, -- of the boss that is here: damage dealt, 0..1, and the Amber it is worth so far; 0 = not enough yet
	leftLand: { [string]: number }, -- territory id -> when it can be taken again after giving it up
	armySlots: number,
	incomeMult: number, -- everything a sale is multiplied by besides the market price
	friendBoost: number,
	researchSlots: number,
	member: boolean, -- subscribed to Roblox Plus or Premium, see Config/Members
	giftGroup: number?, -- Roblox group the gift beside the gate is for; 0 = none needed (Studio), nil = no gift
	admin: boolean?, -- the owner of the game, who may open the console; the server checks again at every request
	noInvites: boolean?, -- Roblox forbids paid random items where this player lives, so no queen can be invited
	queenSlots: number,
	craftSlots: number,
	queenLuck: number,
	shopLuck: number, -- 1 = none; what the wishing well adds is not in it
	landMult: number, -- for Grid.chunkPrice
	carry: { [string]: number }, -- most the colony has of each material the foragers make, wherever it lies; see Economy.limit
	storageCap: number, -- goods one granary makes room for
	away: Away?, -- what a returning player is welcomed with, until it is claimed
	supercolony: Supercolony?, -- latest copy of the shared document
	output: { [string]: Output }, -- by building uid; every built forager, also with nobody at work. Logic/Production.stored turns it into a live count
}

-- The plot it lives on; `fresh` = the first this player ever had; `late` = its goal no longer holds up the others
export type Rival = { name: string, slot: string, fresh: boolean, late: boolean }

export type AmberDrop = { id: string, x: number, z: number, amber: number, at: number, gone: number } -- tile; lands and fades

-- Units per second, how many it holds when the colony's limit for its goods is reached, workers there now and workers
-- wanted. rate = full rate * crew / jobs.
export type Output = { rate: number, cap: number, crew: number, jobs: number }

-- What a returning player is greeted with. Everything but `seconds` may be empty.
export type Away = {
	seconds: number,
	goods: { [string]: number }, -- what there is to claim: all that waits, and what Auto Collect brought meanwhile
	sugar: number, -- what Auto Sell got for the rest
	built: { [string]: number },
	starting: number, -- buildings that waited for a digger and get one now
	research: { string },
	amber: number, -- from Amber Seeps
	quests: number, -- Amber for hourly quests finished before leaving
	limit: number?, -- seconds Auto Collect and Auto Sell went on, when they stopped before the return
	gift: { id: string, count: number }?, -- chambers for a colony whose foragers want more workers than when it was built
	full: boolean, -- foragers stopped because there was no more room for their goods
}

export type PlayerState = Profile & { derived: Derived }

---------------------------------------------------------------- world state replicated to everyone

export type PublicBuilding = {
	id: string,
	x: number,
	z: number,
	rot: number,
	built: boolean,
	mutation: string?,
	crew: number?, -- forager: workers there now, for the ants drawn at it
}
export type PublicPlot = {
	owner: string?, -- user id, or "wild_n"
	ownerName: string?,
	wild: boolean?, -- a colony run by the server, not a player
	name: string?,
	color: number?,
	emblem: string?,
	tag: string?, -- supercolony; unique, so equal tags are mates
	crest: { name: string, color: number, emblem: string }?, -- and what that supercolony looks like
	protectedUntil: number?, -- a new player lives here; see Logic/Protection
	level: number?, -- of a wild colony that has learned: 2 and up, see Config/Raids
	beatenTill: number?, -- this base was beaten lately and has nothing to take until then
	prestige: number?, -- how often its owner started over
	member: boolean?, -- its owner subscribes to Roblox Plus or Premium
	queens: { string }?, -- crowned ones, for everybody to see at the Queen's Court
	land: { [string]: boolean },
	buildings: { [string]: PublicBuilding },
}
export type PublicTerritory = {
	owner: string?, -- PublicPlot.owner; nil = neutral
	capturer: string?, -- owner id currently filling the bar
	progress: number, -- 0..1
	contested: boolean,
	wave: boolean?, -- a new player's first reinforcements are still alive: their flag waits
	protectedUntil: number?, -- kept for the new player it belongs to; see Logic/Protection
	defenders: number, -- hostile units left inside
	easy: boolean?, -- the first fort of a new player: a smaller garrison, see Territories.first
	bare: boolean?, -- held until a moment ago: free, and its garrison is not back yet
	guards: { Posting }?, -- a garrison that follows the strongest colony (`matches`): what it is made of now
}
-- Enemy camps during an event; their ids are valid SendArmy targets while they stand
export type EventOutpost = { name: string, x: number, z: number, radius: number, defenders: number }
export type PublicRaid = {
	place: string, -- territory id
	victim: string, -- owner id of the player it is against
	by: string, -- "Amberjaw II"
	level: number?, -- of the wild colony that sent it
	slot: string?, -- plot of the wild colony that sent it; nil = wild ants
	big: boolean,
	arrives: number, -- when they get there, or climb out of the ground
}
export type LeaderRow = {
	name: string,
	prestige: number?, -- how often they started over
	sugar: number,
	kills: number,
	conquered: number,
	soldiers: number,
	power: number?,
}
export type WorldState = {
	plots: { [string]: PublicPlot },
	territories: { [string]: PublicTerritory },
	market: { prices: { [string]: number }, nextAt: number }, -- multiplier, 1 = normal
	event: { id: string?, endsAt: number, nextAt: number, outposts: { [string]: EventOutpost }? },
	boss: { unit: string, name: string, hp: number, maxHp: number }?,
	nightMarket: { open: boolean, changesAt: number, items: { { id: string, amber: number, stock: number } } },
	allies: { [string]: { [string]: boolean } }, -- symmetric
	raids: { [string]: PublicRaid }, -- on their way to a player, or there
	leaders: { [string]: LeaderRow },
	rain: RainState?, -- while the Amber Rain falls
	well: WellState,
}
-- The wishing well: coins of the whole yard since the last restock, and who threw the last one (user id, name).
export type WellState = { coins: number, by: string?, name: string? }
-- Worth of the tokens the yard has collected, and wants to; the best collectors, best first.
export type RainState = { goal: number, total: number, top: { RainRow } }
export type RainRow = { id: string, name: string, tokens: number }

return nil
