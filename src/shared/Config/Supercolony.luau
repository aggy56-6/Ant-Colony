--!strict
-- Supercolonies: cross-server groups of players. Prices, limits, shared research and weekly quests.
local Types = require(script.Parent.Parent.Types)

export type Perk = {
	id: string,
	name: string,
	desc: string,
	icon: string,
	stat: string,
	op: "add" | "pct",
	step: number, -- per level
	costs: { number }, -- shared Sugar, by level
}
export type Fact = { icon: string, text: string }
-- A way to win trophies, and how the Trophies tab tells it: a title and a few facts, each with a picture.
export type Way = {
	id: string,
	icon: string,
	title: string,
	facts: { Fact },
	metric: string?, -- a feat (Bus.feat) that pays by its argument, all of these within EXTRA_CAP a day
	pays: { [string]: number }?,
}
export type Quest = { id: string, metric: string, target: number, xp: number, text: string } -- metric as in Bus.metric

local Supercolony = {
	PRICE = 500, -- Amber to found one
	HILL = "council_hill", -- building needed to found one
	NAME_MIN = 3,
	NAME_MAX = 20,
	MAX_COUNCIL = 5,
	MAX_REQUESTS = 30,
	MAX_STRENGTH = 1000000, -- highest joining requirement
	KICK_BAN = 86400, -- seconds before someone sent away can come back without an invitation
	INVITE_TTL = 60,
	-- Members allowed by lifetime trophies
	SIZES = {
		{ trophies = 0, members = 15 },
		{ trophies = 1000, members = 20 },
		{ trophies = 10000, members = 30 },
		{ trophies = 100000, members = 50 },
	},
	VICTIM_CAP = 50, -- trophies a member can take from one rival per day, so farming a friend doesn't pay
	-- Trophies a member can win a day with everything else together. Less than one rival gives, so that rivals stay the best
	-- way, but enough that a yard without any still leads somewhere.
	EXTRA_CAP = 40,
	HANDOVER = 3600, -- seconds for which land lost by an ally or a member pays the player's friends nothing
	DONATE_MAX = 1e15,

	CHEST_XP = 5000,
	CHEST_AMBER = 60,

	FLUSH_SECONDS = 60, -- donations, trophies and quest progress travel in batches; also how often shared state is polled
	RANKING_ROWS = 20,
	RANKING_SECONDS = 300,

	ways = {} :: { Way },
	-- What trophies are good for, besides the next member limit, which has a bar of its own
	uses = {
		{ icon = "worker", text = "More room for members" },
		{ icon = "queens", text = "A place in the rankings" },
		{ icon = "yes", text = "You never lose them" },
	} :: { Fact },

	perks = {} :: { Perk },
	perkById = {} :: { [string]: Perk },
}

local LAND = {
	TwigCamp = 1,
	PebbleGarrison = 2,
	Home = 2,
	DewWell = 3,
	FlowerLab = 4,
	StumpFort = 4,
	Picnic = 15,
}
local BOSSES = { boss_mantis = 5, boss_wasp_queen = 7, boss_termite_king = 10 }

-- The best way first. A row with a `metric` is all that another way needs.
Supercolony.ways = {
	{
		id = "rivals", -- counted by SupercolonyService.scoreKill
		icon = "soldier",
		title = "Beat rival soldiers",
		facts = {
			{ icon = "trophy", text = "1 trophy for each soldier" },
			{ icon = "supercolony", text = "Rivals are in other supercolonies" },
			{ icon = "clock", text = `Up to {Supercolony.VICTIM_CAP} a day from each rival` },
		},
	},
	{
		id = "land",
		icon = "flag",
		title = "Capture land",
		metric = "capture",
		pays = LAND,
		facts = {
			{ icon = "twig", text = `{LAND.TwigCamp} for a Twig Camp, {LAND.DewWell} for a Dew Well` },
			{ icon = "picnic", text = `{LAND.Picnic} for the Picnic` },
			{ icon = "clock", text = "Each place pays once an hour" },
		},
	},
	{
		id = "bosses",
		icon = "event",
		title = "Help beat a boss",
		metric = "boss",
		pays = BOSSES,
		facts = {
			{
				icon = "trophy",
				text = `{BOSSES.boss_mantis} to {BOSSES.boss_termite_king} for everyone it rewards`,
			},
			{ icon = "clock", text = `Land and bosses: up to {Supercolony.EXTRA_CAP} a day` },
		},
	},
}

-- stylua: ignore start
Supercolony.perks = {
	{ id = "stores", name = "Common Stores", desc = "+5% Sugar from every sale", icon = "sugar", stat = "income", op = "pct", step = 0.05,
		costs = { 2.5e5, 1e7, 5e8, 5e10 } },
	{ id = "nurseries", name = "Joint Nurseries", desc = "+40 worker cap", icon = "worker", stat = "workers.cap", op = "add", step = 40,
		costs = { 5e5, 2e7, 1e9, 1e11 } },
	{ id = "digging", name = "Dig Parties", desc = "Building goes 5% faster", icon = "shovel", stat = "build.speed", op = "pct", step = 0.05,
		costs = { 1e5, 5e6, 2.5e8, 1e10 } },
	{ id = "memory", name = "Pooled Memory", desc = "Research goes 5% faster", icon = "research", stat = "research.speed", op = "pct", step = 0.05,
		costs = { 1e6, 1e8, 2e10 } },
	{ id = "front", name = "United Front", desc = "+1 territory cap", icon = "flag", stat = "conquer.cap", op = "add", step = 1,
		costs = { 5e7, 5e10 } },
}

-- One quest per slot each week, taking turns. A slot's quests share their XP, so every week adds up to the same.
local slots: { { xp: number, options: { { any } } } } = {
	{ xp = 1000, options = {
		{ "kills_s", "kill", 1000, "Defeat %s enemy units" },
		{ "builds", "build", 100, "Finish %s buildings" },
	} },
	{ xp = 1000, options = {
		{ "research", "research", 15, "Finish %s research projects" },
		{ "gifts_s", "donate", 250000, "Donate %s Sugar" },
		{ "crafts", "craft", 5, "Craft %s buildings" },
	} },
	{ xp = 1500, options = {
		{ "captures", "capture", 40, "Capture %s territories" },
		{ "play", "play", 36000, "Spend %s seconds in the yard" },
	} },
	{ xp = 1500, options = {
		{ "gifts_m", "donate", 5000000, "Donate %s Sugar" },
		{ "boss", "bossDamage", 500000, "Deal %s damage to bosses" },
	} },
	{ xp = 2000, options = {
		{ "kills_l", "kill", 5000, "Defeat %s enemy units" },
		{ "captures_l", "capture", 120, "Capture %s territories" },
	} },
}
-- stylua: ignore end

for _, perk in Supercolony.perks do
	Supercolony.perkById[perk.id] = perk
end

function Supercolony.quests(week: number): { Quest }
	local out: { Quest } = {}
	for i, slot in slots do
		local row = slot.options[week % #slot.options + 1]
		out[i] = { id = row[1], metric = row[2], target = row[3], xp = slot.xp, text = row[4] }
	end
	return out
end

function Supercolony.size(trophies: number): number
	local members = 0
	for _, row in Supercolony.SIZES do
		if trophies >= row.trophies then
			members = row.members
		end
	end
	return members
end

-- The next step up in members, nil at the top.
function Supercolony.nextSize(trophies: number): { trophies: number, members: number }?
	for _, row in Supercolony.SIZES do
		if trophies < row.trophies then
			return row
		end
	end
	return nil
end

function Supercolony.modifiers(levels: { [string]: number }): { Types.Modifier }
	local out: { Types.Modifier } = {}
	for _, perk in Supercolony.perks do
		local level = levels[perk.id] or 0
		if level > 0 then
			table.insert(out, { stat = perk.stat, op = perk.op, value = perk.step * level } :: Types.Modifier)
		end
	end
	return out
end
return Supercolony
