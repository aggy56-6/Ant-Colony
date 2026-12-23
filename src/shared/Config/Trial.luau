--!strict
-- "Last Ant Standing": the mound beside the Night Market opens for a while, and whoever goes in steers one ant against
-- waves without end. Everybody gets the same ant, so a new and a rich colony compete as equals. The rules are in
-- Logic/Trial. After changing a number here run `lune run tools/trial`.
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
}

local TICKS = 30

local Trial = {
	NAME = "Last Ant Standing",
	RADIUS = 60, -- studs, of the open floor of the arena
	TICKS = TICKS, -- a second

	-- When the mound is open, in seconds. Forty minutes a round, against the Night Market's sixty.
	FIRST = 300, -- after a server starts
	OPEN = 480,
	CLOSED = 1920,

	DOOR = 170, -- studs from the middle of the market within which one can go in

	-- How much a player's own device may be ahead of, or behind, the server.
	AHEAD = 15, -- ticks before the server's clock says so
	BACKLOG = 10 * TICKS, -- most ticks saved up by a bad connection
	BATCH = 4 * TICKS, -- most ticks in one message
	SEND = 0.5, -- seconds between two messages
	SILENCE = 20, -- seconds without a message that end a run
	PAUSE = 240, -- seconds a run may stand still
	LONGEST = 15 * 60 * TICKS, -- no run is longer than this

	-- Amber by score, in a straight line between two rows. Only the best run of an opening counts: playing again pays
	-- what it improved. Measured against everything else that is free with `lune run tools/amber`.
	pay = {
		{ score = 1, amber = 3 },
		{ score = 600, amber = 8 },
		{ score = 2000, amber = 14 },
		{ score = 5000, amber = 21 },
		{ score = 10000, amber = 28 },
		{ score = 20000, amber = 36 },
		{ score = 35000, amber = 40 },
	},
	PER_DAY = 80, -- most Amber from it in one UTC day

	hero = {
		hp = 100,
		speed = 20,
		size = 1.6,
		damage = 10,
		reach = 6, -- from its edge to that of its prey
		bite = 13, -- ticks between two bites
		jaws = 2, -- enemies in one bite
		dash = 7, -- ticks
		dashSpeed = 72,
		dashRest = 66, -- ticks from one dash to the next
		mercy = 16, -- ticks nothing hurts after a hit
		rest = 15, -- health back after each wave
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
			size = 1.2,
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
			size = 1.5,
			points = 25,
		},
		brute = {
			kind = "brute",
			name = "Brute",
			hint = "It winds up, then charges",
			from = 3,
			cost = 5,
			weight = 2.4,
			hp = 95,
			damage = 20,
			speed = 7,
			size = 2.6,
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
			size = 1.7,
			points = 25,
		},
		matriarch = {
			kind = "matriarch",
			name = "Matriarch",
			hint = "Dash through her ring!",
			from = 5, -- and every fifth wave after it
			cost = 0,
			weight = 0,
			hp = 290,
			damage = 16,
			speed = 6.5,
			size = 4.2,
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
		aim = 27, -- ticks of winding up; it turns with its prey for all but the last `lock`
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
		strength = { 7, 2.5, 0.16 }, -- 7 + 2.5 w + 0.16 w^2, in `cost`
		hp = { 0.07, 0.014 }, -- times 1 + 0.07 w + 0.014 w^2
		damage = { 0.035, 0.005 },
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
		points = 40, -- for clearing a wave, times its number
	},

	crumb = { chance = 0.05, heal = 8, size = 2.5, life = 12 * TICKS }, -- dropped by the beaten; eaten by walking over it

	upgrades = {
		{ id = "jaws", name = "Sharp Jaws", desc = "Bites hurt 25% more", icon = "mandibles", most = 8 },
		{ id = "haste", name = "Quick Jaws", desc = "Bite 15% faster", icon = "clock", most = 5 },
		{ id = "reach", name = "Long Neck", desc = "Bite from further away", icon = "worker", most = 4 },
		{ id = "wide", name = "Wide Bite", desc = "Bite one more enemy", icon = "swarm", most = 5 },
		{ id = "shell", name = "Thick Shell", desc = "+25 health, and heal 25", icon = "shield", most = 6 },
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
		{ id = "moon", name = "Amber Moon", desc = "Amber circles you and hits", icon = "amber", most = 5 },
		{ id = "acid", name = "Acid Cloud", desc = "Burns everything close to you", icon = "dew", most = 5 },
		{
			id = "crumbs",
			name = "Lucky Crumbs",
			desc = "More healing crumbs drop",
			icon = "m:crumbs",
			most = 3,
		},
	} :: { Upgrade },
	-- What one of each does
	effect = {
		jaws = 0.25,
		haste = 0.85,
		reach = 1.3, -- studs
		shell = 25,
		feet = 0.09,
		dash = 0.8,
		strike = 28,
		meal = 0.5,
		hunger = 0.8,
		thorns = 18,
		moon = { damage = 9, out = 8, size = 1.8, rest = 14 }, -- `rest`: ticks before it hits the same enemy again
		acid = { damage = 3, out = 7.5, more = 0.9, every = 10 },
		crumbs = 0.05,
	},
}

local byUpgrade: { [string]: Upgrade } = {}
for _, upgrade in Trial.upgrades do
	byUpgrade[upgrade.id] = upgrade
end
Trial.byUpgrade = byUpgrade

function Trial.amber(score: number): number
	local pay = Trial.pay
	if score < pay[1].score then
		return 0
	end
	for i = 2, #pay do
		local a, b = pay[i - 1], pay[i]
		if score < b.score then
			return math.floor(a.amber + (b.amber - a.amber) * (score - a.score) / (b.score - a.score))
		end
	end
	return pay[#pay].amber
end
return Trial
