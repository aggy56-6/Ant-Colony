--!strict
-- "Last Ant Standing": the mound beside the Night Market opens for a while, and whoever goes in steers one of their
-- queens, with a copy of their own soldiers around her, against waves without end. The rules are in Logic/Trial. After
-- changing a number here run `lune run tools/trial`.
local Rarity = require(script.Parent.Rarity)
local Queens = require(script.Parent.Queens)

export type Kind = "nipper" | "spitter" | "brute" | "burster" | "matriarch"
export type Foe = {
	kind: Kind,
	name: string,
	hint: string, -- shown when it first appears
	from: number, -- the first wave it comes in
	cost: number, -- share of a wave's strength
	weight: number,
	hp: number,
	damage: number,
	speed: number, -- studs a second
	size: number, -- radius
	points: number,
}
export type Upgrade = {
	id: string,
	name: string,
	desc: string, -- five words at most
	icon: string,
	most: number, -- times it can be taken
	swarm: boolean?, -- of no use to a queen without ants
}

-- One thing an ability does. Which fields count depends on `act`; damage is in blows of the queen, times in ticks.
export type Part = {
	act: string, -- "gust" "nova" "crumbs" "shots" "shield" "frenzy" "field" "call" "mend" "rush" "unseen" "taunt" "decoys" "bolt"
	wait: number?, -- after the cast
	times: number?, -- how often, `gap` apart
	gap: number?,
	radius: number?,
	length: number?,
	damage: number?,
	push: number?, -- studs a tick at first
	daze: number?,
	count: number?,
	life: number?,
	speed: number?,
	queen: number?, -- share of her health
	ants: number?, -- share of theirs
	back: number?, -- fallen ants that get up
	power: number?, -- times the usual
	slow: number?, -- times the usual speed of enemies inside
	ahead: number?, -- how far from her it may be put: on the nearest enemy
	out: number?, -- `count` of them in a circle this wide
	follow: boolean?,
	share: number?, -- of a blow that still gets through
}
export type Ability = {
	name: string,
	text: string,
	icon: string,
	rest: number, -- ticks from one cast to the next
	parts: { Part },
}

local TICKS = 30

local Trial = {
	NAME = "Last Ant Standing",
	RADIUS = 60, -- studs, of the open floor of the arena
	TICKS = TICKS, -- a second

	-- The mound opens by the clock, at the same moment on every server: in the first OPEN seconds of each PERIOD.
	PERIOD = 2400,
	OPEN = 480,

	DOOR = 60, -- studs from the mound within which one can go in

	-- How much a player's own device may be ahead of, or behind, the server.
	AHEAD = 15, -- ticks before the server's clock says so
	BACKLOG = 10 * TICKS, -- most ticks saved up by a bad connection
	BATCH = 4 * TICKS, -- most ticks in one message
	SEND = 0.5, -- seconds between two messages
	SILENCE = 20, -- seconds without a message that end a run
	PAUSE = 240, -- seconds a run may stand still
	LONGEST = 15 * 60 * TICKS, -- no run is longer than this

	-- Amber by the wave that was reached, in a straight line between two rows. One run an opening. Measured against
	-- everything else that is free with `lune run tools/amber`.
	pay = {
		{ wave = 1, amber = 4 },
		{ wave = 4, amber = 10 },
		{ wave = 8, amber = 24 },
		{ wave = 12, amber = 34 },
		{ wave = 18, amber = 54 },
		{ wave = 25, amber = 78 },
		{ wave = 32, amber = 100 },
	},
	GIVEN = 4, -- waves that count for each one fought through: who starts late and just stands there gets next to nothing
	PER_DAY = 160, -- most Amber from it in one UTC day

	-- From an army to a wave. Strength is UnitService.strength; twice the strength is good for two more waves.
	army = {
		base = 800, -- the strength that is a match for the first waves
		-- Health and damage of the queen and her ants grow with this power of the strength, and `wave.grow` is 2 to the
		-- half of it. A small one makes for long fights in which skill counts, a big one for short ones.
		weight = 0.7,
		least = 350, -- a queen alone counts as this much
		early = 7, -- waves before an even match at which a strong army comes in; the ones before are given to it
		ants = 14, -- most that come along
	},
	swarm = {
		hp = 270, -- of all of them together, for an army of strength `base`
		damage = 24, -- of one blow by each of them, together
		rest = 24, -- ticks between two blows
		speed = 23,
		size = 1.3,
		sight = 27, -- they go for enemies this close to their queen
		range = 17, -- of those that shoot
		soft = 0.7, -- share of a blow they take
		mend = 1.1, -- a healer's lick, in blows
		heal = 0.35, -- of their health back after each wave
		back = 0.34, -- of the fallen get up after each wave
		half = 0.6, -- with this much health
	},

	hero = { -- a queen, for an army of strength `base`; a rarer one has `noble` more of health and damage per step
		noble = 0.04,
		hp = 100,
		speed = 20,
		size = 2,
		damage = 10,
		reach = 6, -- from its edge to that of its prey
		bite = 13, -- ticks between two bites
		jaws = 2, -- enemies in one bite
		dash = 7, -- ticks
		dashSpeed = 72,
		dashRest = 66, -- ticks from one dash to the next
		mercy = 19, -- ticks nothing hurts after a hit
		rest = 0.2, -- of her health back after each wave
	},

	foes = {
		nipper = {
			kind = "nipper",
			name = "Nipper",
			hint = "Small and quick. Keep moving!",
			from = 1,
			cost = 1,
			weight = 10,
			hp = 18,
			damage = 6,
			speed = 13,
			size = 1.8,
			points = 10,
		},
		spitter = {
			kind = "spitter",
			name = "Spitter",
			hint = "Step aside of its slow glob",
			from = 2,
			cost = 2.5,
			weight = 3,
			hp = 24,
			damage = 9,
			speed = 9,
			size = 2,
			points = 25,
		},
		brute = {
			kind = "brute",
			name = "Brute",
			hint = "It winds up, then charges",
			from = 3,
			cost = 5,
			weight = 1.9,
			hp = 95,
			damage = 16,
			speed = 7,
			size = 3.7,
			points = 50,
		},
		burster = {
			kind = "burster",
			name = "Burster",
			hint = "Run when it swells up!",
			from = 4,
			cost = 2.5,
			weight = 2.6,
			hp = 34,
			damage = 22,
			speed = 11.5,
			size = 2.1,
			points = 25,
		},
		matriarch = {
			kind = "matriarch",
			name = "Matriarch",
			hint = "Dash through her ring!",
			from = 5, -- and every fifth wave after it
			cost = 0,
			weight = 0,
			hp = 215,
			damage = 14,
			speed = 6.5,
			size = 5.6,
			points = 250,
		},
	} :: { [string]: Foe },

	spitter = {
		near = 12, -- it backs off below this distance
		retreat = 0.6, -- of its speed: it can be caught
		far = 27, -- and spits from here
		aim = 20, -- ticks of taking aim, the warning
		rest = 75,
		glob = { speed = 17, size = 1.7, life = 120 },
	},
	nipper = { reach = 1.6, aim = 11, rest = 24 },
	brute = {
		far = 30,
		aim = 30, -- ticks of winding up; it turns with its prey for all but the last `lock`
		lock = 10,
		charge = 26,
		chargeSpeed = 46,
		rest = 48, -- out of breath: the moment to bite back
	},
	burster = { near = 4.5, swell = 24, blast = 9.5, crowd = 2 }, -- `crowd`: what its blast does to its friends, times damage
	matriarch = {
		every = 5,
		rest = 80,
		aim = 32,
		ring = { speed = 27, width = 1.6, reach = 46 },
		calls = 4, -- nippers, and one more each time she returns
	},

	-- How waves grow. `w` below is the wave minus one.
	wave = {
		strength = { 7, 2.2, 34 }, -- 7 + 2.2 w, at most 34, in `cost`
		grow = 1.2745606273192622, -- health and damage from one wave to the next, see army.weight
		speed = { 0.012, 1.4 }, -- times 1 + 0.012 w, at most 1.4
		crowd = 60, -- most enemies at once
		group = 5, -- come up together
		gap = 60, -- ticks between two groups, shorter with every wave
		gapLeast = 24,
		rise = 22, -- ticks an enemy needs to dig itself out; it neither bites nor bleeds meanwhile
		start = 40, -- ticks before the first group
		cheer = 34, -- ticks of rest after the last enemy
		patience = 30 * TICKS, -- after this long in one wave they hurry, so nobody runs in circles for ever
		hurry = 0.0006, -- faster by this much a tick
		anger = 0.003, -- and their blows harder by this much
		points = 40, -- for clearing a wave, times its number
		credit = 150, -- score for each wave a strong army skips, next to that
	},

	crumb = { chance = 0.05, heal = 0.08, size = 2.5, life = 12 * TICKS }, -- dropped by the beaten; eaten by walking over it

	upgrades = {
		{ id = "jaws", name = "Sharp Jaws", desc = "Bites hurt 35% more", icon = "mandibles", most = 8 },
		{ id = "haste", name = "Quick Jaws", desc = "Bite 15% faster", icon = "clock", most = 5 },
		{ id = "reach", name = "Long Neck", desc = "Bite from further away", icon = "worker", most = 4 },
		{ id = "wide", name = "Wide Bite", desc = "Bite one more enemy", icon = "swarm", most = 5 },
		{ id = "shell", name = "Thick Shell", desc = "+35% health, and heal", icon = "shield", most = 6 },
		{ id = "feet", name = "Fleet Feet", desc = "Run 9% faster", icon = "speed", most = 4 },
		{ id = "dash", name = "Fresh Legs", desc = "Dash again 20% sooner", icon = "event", most = 4 },
		{
			id = "strike",
			name = "Dash Strike",
			desc = "Dashing cuts through enemies",
			icon = "soldier",
			most = 5,
		},
		{ id = "meal", name = "Big Meal", desc = "Heal half your health", icon = "picnic", most = 99 },
		{ id = "hunger", name = "Hungry Jaws", desc = "Kills heal you a bit", icon = "heart", most = 4 },
		{ id = "thorns", name = "Thorny Shell", desc = "Hurt whoever hits you", icon = "twig", most = 4 },
		{ id = "moon", name = "Amber Moon", desc = "Orbits you and hits enemies", icon = "amber", most = 5 },
		{ id = "acid", name = "Acid Cloud", desc = "Burns everything close to you", icon = "dew", most = 5 },
		{
			id = "crumbs",
			name = "Lucky Crumbs",
			desc = "More healing crumbs drop",
			icon = "m:crumbs",
			most = 3,
		},
		{
			id = "drill",
			name = "Swarm Drill",
			desc = "Your ants hit 35% harder",
			icon = "soldier",
			most = 8,
			swarm = true,
		},
		{
			id = "plates",
			name = "Swarm Plates",
			desc = "Your ants get 35% tougher",
			icon = "shield",
			most = 6,
			swarm = true,
		},
		{
			id = "brood",
			name = "Fresh Brood",
			desc = "More fallen ants return",
			icon = "swarm",
			most = 2,
			swarm = true,
		},
		{
			id = "voice",
			name = "Royal Voice",
			desc = "Your ability is ready sooner",
			icon = "clock",
			most = 4,
		},
		{
			id = "royal",
			name = "Royal Might",
			desc = "Your ability is 30% stronger",
			icon = "queens",
			most = 6,
		},
	} :: { Upgrade },
	-- What one of each does
	effect = {
		jaws = 0.35,
		haste = 0.85,
		reach = 1.3, -- studs
		shell = 0.35,
		feet = 0.09,
		dash = 0.8,
		strike = 2.8, -- blows
		meal = 0.5,
		hunger = 0.008, -- of her health
		thorns = 1.8,
		moon = { damage = 0.9, out = 8, size = 1.8, rest = 14 }, -- `rest`: ticks before it hits the same enemy again
		acid = { damage = 0.3, out = 7.5, more = 0.9, every = 10 },
		crumbs = 0.05,
		drill = 0.35,
		plates = 0.35,
		brood = 0.33,
		voice = 0.82,
		royal = 0.3,
	},

	-- What each queen can do. Rarer ones do more, and more to look at.
	abilities = {
		breeze = {
			name = "Gust",
			text = "Blows everyone in front of her away",
			icon = "speed",
			rest = 270,
			parts = { { act = "gust", length = 28, damage = 2.6, push = 2.6, daze = 20 } },
		},
		clove = {
			name = "Harvest Sweep",
			text = "Mows down all around her and drops healing crumbs",
			icon = "m:crumbs",
			rest = 330,
			parts = { { act = "nova", radius = 12, damage = 3, push = 0.6 }, { act = "crumbs", count = 2 } },
		},
		nettle = {
			name = "Sting Burst",
			text = "Twelve stings fly out in every direction",
			icon = "twig",
			rest = 270,
			parts = { { act = "shots", count = 12, damage = 3.2, speed = 40, life = 30 } },
		},
		cobble = {
			name = "Shell Wall",
			text = "Shields her and the whole swarm for 8 seconds",
			icon = "shield",
			rest = 420,
			parts = { { act = "shield", queen = 0.3, ants = 0.7, life = 240 } },
		},
		bristle = {
			name = "War Drill",
			text = "Her swarm runs and bites twice as fast for 6 seconds",
			icon = "soldier",
			rest = 420,
			parts = { { act = "frenzy", power = 2, life = 180 }, { act = "nova", radius = 8, damage = 2.4 } },
		},
		fern = {
			name = "Root Snare",
			text = "Roots grab enemies and hold them for 4 seconds",
			icon = "twig",
			rest = 390,
			parts = {
				{ act = "field", radius = 11, life = 120, ahead = 22, slow = 0.12, damage = 0.35 },
			},
		},
		sorrel = {
			name = "Old Guard",
			text = "Four old diggers climb out and fight for 14 seconds",
			icon = "worker",
			rest = 480,
			parts = {
				{ act = "call", count = 4, life = 420, damage = 0.6 },
				{ act = "nova", radius = 6, damage = 1, push = 0.8 },
			},
		},
		marigold = {
			name = "Petal Court",
			text = "A ring of petals that heals all friends inside",
			icon = "heart",
			rest = 480,
			parts = { { act = "field", radius = 13, life = 210, queen = 0.018, ants = 0.04, slow = 0.7 } },
		},
		ember = {
			name = "Fire Ring",
			text = "Flames burst out and keep burning on the ground",
			icon = "event",
			rest = 390,
			parts = {
				{ act = "nova", radius = 13, damage = 2.4, push = 0.5 },
				{ act = "field", radius = 13, life = 130, damage = 0.42, wait = 5 },
			},
		},
		swift = {
			name = "Storm Rush",
			text = "Races across the sand and cuts through all in her way",
			icon = "speed",
			rest = 240,
			parts = { { act = "rush", life = 13, damage = 4.2 } },
		},
		umbra = {
			name = "Unseen Strike",
			text = "Nobody sees her for 4 seconds, and her next bite hits 8 times as hard",
			icon = "night",
			rest = 360,
			parts = { { act = "unseen", life = 120, power = 8 }, { act = "nova", radius = 5, damage = 1 } },
		},
		sage = {
			name = "Slow Time",
			text = "All enemies move at a third of their speed for 5 seconds",
			icon = "clock",
			rest = 480,
			parts = { { act = "field", radius = 120, life = 150, slow = 0.33, damage = 0.06 } },
		},
		thorn = {
			name = "Thorn Maze",
			text = "Eight thickets grow around her and tear at whoever comes near",
			icon = "twig",
			rest = 450,
			parts = {
				{ act = "field", radius = 4, count = 8, out = 11, life = 220, slow = 0.5, damage = 0.85 },
				{ act = "frenzy", power = 1.3, life = 220 },
			},
		},
		goldie = {
			name = "Gold Rain",
			text = "Heavy coins fall on her enemies, and some leave crumbs",
			icon = "sugar",
			rest = 390,
			parts = {
				{ act = "bolt", times = 16, gap = 4, damage = 2.6, radius = 3 },
				{ act = "crumbs", count = 2, wait = 60 },
			},
		},
		aurora = {
			name = "New Dawn",
			text = "Heals her and the swarm, and two fallen ants get up",
			icon = "heart",
			rest = 510,
			parts = {
				{ act = "mend", radius = 18, queen = 0.28, ants = 0.6, back = 2 },
				{ act = "nova", radius = 18, damage = 2.5, push = 1.4, daze = 25 },
			},
		},
		obsidian = {
			name = "Iron Court",
			text = "All enemies turn on her, and her iron shell throws their blows back",
			icon = "shield",
			rest = 450,
			parts = {
				{ act = "taunt", radius = 34, life = 180, share = 0.15, damage = 2.2 },
				{ act = "nova", radius = 20, damage = 2 },
			},
		},
		mirage = {
			name = "Vanishing Act",
			text = "She fades, and three mirages draw the enemies in and burst",
			icon = "queens",
			rest = 420,
			parts = {
				{ act = "decoys", count = 3, out = 13, life = 105, radius = 9, damage = 6 },
				{ act = "unseen", life = 100, power = 3 },
			},
		},
		tempest = {
			name = "Thunderhead",
			text = "Twelve bolts of lightning strike and stun",
			icon = "event",
			rest = 390,
			parts = { { act = "bolt", times = 12, gap = 4, damage = 4.4, radius = 4.5, daze = 40 } },
		},
		solstice = {
			name = "Long Day",
			text = "A sun walks with her for 8 seconds: it burns enemies and heals friends",
			icon = "queens",
			rest = 480,
			parts = {
				{
					act = "field",
					radius = 15,
					life = 240,
					follow = true,
					damage = 0.5,
					queen = 0.01,
					ants = 0.03,
				},
			},
		},
		primordia = {
			name = "First Swarm",
			text = "Three great waves, a shield for all, and every fallen ant returns",
			icon = "queens",
			rest = 540,
			parts = {
				{ act = "mend", radius = 20, queen = 0.2, ants = 0.5, back = 14 },
				{ act = "shield", queen = 0.25, ants = 0.5, life = 240 },
				{ act = "nova", radius = 14, damage = 2.5, push = 1, daze = 15 },
				{ act = "nova", radius = 22, damage = 2.5, push = 1, daze = 15, wait = 14 },
				{ act = "nova", radius = 30, damage = 2.5, push = 1, daze = 15, wait = 28 },
				{ act = "frenzy", power = 1.5, life = 200 },
			},
		},
	} :: { [string]: Ability },
}

local byUpgrade: { [string]: Upgrade } = {}
for _, upgrade in Trial.upgrades do
	byUpgrade[upgrade.id] = upgrade
end
Trial.byUpgrade = byUpgrade

-- For a run that began at wave `start` and got to `wave`.
function Trial.amber(reached: number, start: number): number
	local wave = math.min(reached, 1 + (reached - start) * Trial.GIVEN)
	local pay = Trial.pay
	for i = 2, #pay do
		local a, b = pay[i - 1], pay[i]
		if wave < b.wave then
			return math.floor(
				a.amber + (b.amber - a.amber) * math.max(0, wave - a.wave) / (b.wave - a.wave) + 0.5
			)
		end
	end
	return pay[#pay].amber
end

-- How much of a queen this one is: health and damage, times those of a common one.
function Trial.noble(queen: string): number
	return 1 + Trial.hero.noble * ((table.find(Rarity.order, Queens.byId[queen].rarity) or 1) - 1)
end

-- Which opening a moment belongs to, whether the mound is open then, and when that changes.
function Trial.opening(now: number): (number, boolean, number)
	local n = now // Trial.PERIOD
	local from = n * Trial.PERIOD
	if now < from + Trial.OPEN then
		return n, true, from + Trial.OPEN
	end
	return n, false, from + Trial.PERIOD
end
-- When the mound opens the next time, whatever it does now.
function Trial.again(now: number): number
	return (now // Trial.PERIOD + 1) * Trial.PERIOD
end
return Trial
