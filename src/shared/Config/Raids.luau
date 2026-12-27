--!strict
-- Who attacks players, how often, how hard, and what it costs or brings. Three things: war parties of wild colonies, wild
-- ants that want their land back, and players who beat another player's base. The first two go for land only; a
-- player's own mound is a goal for wild colonies from the first prestige on (`bold`). Times are in seconds, strength is
-- UnitService.strength. Nobody under new-player protection or in the tutorial is part of any of it.
local Types = require(script.Parent.Parent.Types)

-- Sugar only: minutes of the player's own income, never less than the floor.
export type Prize = { floor: number, minutes: number }
export type Size = {
	share: number, -- strength next to the victim's whole army
	count: { number }, -- soldiers, fewest and most
	warning: number, -- wild ants are announced this long before they come; a wild colony's march takes what it takes
	prize: Prize, -- for beating it
}

local Raids = {
	FIRST = { 40, 90 }, -- after a player's peace ends (Bots.PEACE_AFTER_JOINING, protection, the tutorial)
	GAP = { 235, 465 }, -- from the start of one to the start of the next
	REST = 40, -- at least this long after one is over
	-- After a loss: a longer pause, longer still each time, and the next ones are weaker. One win ends that.
	LOSS_PAUSE = 480,
	LOSS_GROWS = 1.6,
	LOSS_MOST = 1500,
	MERCY = 0.85,
	MERCY_LEAST = 0.55,

	PUSH_EVERY = 4, -- each fourth one is a big push
	small = { share = 0.35, count = { 2, 6 }, warning = 20, prize = { floor = 40, minutes = 0.25 } } :: Size,
	big = { share = 0.72, count = { 4, 12 }, warning = 40, prize = { floor = 250, minutes = 1.25 } } :: Size,
	-- Stronger players get relatively more, up to HARDER more at HARD_AT; nothing ever goes over MOST of their army.
	HARDER = 0.3,
	EASY_AT = 300,
	HARD_AT = 50000,
	MOST = 0.95,
	TWO_AT = 5000, -- from this strength on two can come at once
	MAX_UNITS = 60, -- attackers alive in the yard, all raids together

	SPEED = 19, -- all of a party march alike, so they arrive together
	STAY = 170, -- after arriving, then they give up
	KEEP = 75, -- a party guards what it took for this long

	-- Against whoever has prestiged this often, wild colonies come sooner and stronger, and for the mound as well. They
	-- hold it for `keep` seconds at most, unless they are driven out before.
	bold = {
		from = 1,
		gap = 0.65, -- of the usual time between two raids
		share = 1.15,
		pushEvery = 3,
		pause = 0.6, -- of the usual pause after a loss
		mound = 0.35, -- how many of the raids go there; all of them while there is no land to take
		keep = 180,
		rest = 600, -- seconds of peace right after a prestige
	},

	TURRET_BITE = 0.06, -- a Thorn Tower takes at least this share of a passing raider's health with each shot

	-- The least a party is made of; Logic/Lineup turns it into any strength.
	parties = {
		{ { unit = "worker_guard", count = 1 }, { unit = "soldier", count = 1 } },
		{ { unit = "worker_guard", count = 2 }, { unit = "spitter", count = 1 } },
		{ { unit = "soldier", count = 1 }, { unit = "ground_beetle", count = 1 } },
	} :: { { Types.Posting } },

	-- Wild colonies learn. A mound taken from one, land taken from one and a raid of it beaten all give it points; for
	-- POINTS of them it goes up a level, which it keeps when it comes back after being driven out. Raids it wins take
	-- points away again. Only in this yard, for as long as it is open. One of the top level whose mound is taken is wiped
	-- out: see `wiped` in Config/Bots.
	level = {
		MOST = 5,
		POINTS = 6,
		mound = 6,
		land = 2,
		raid = 1,
		win = -2,
		-- What each level is like. `strength` multiplies its army and its raids: the first two are for learning how to win,
		-- the last two stay a real fight. Word and colour are the same wherever a wild colony is named (UI/WildBadge).
		ranks = {
			{ strength = 0.65, word = "Easy", color = Color3.fromRGB(112, 196, 84) },
			{ strength = 0.85, word = "Medium", color = Color3.fromRGB(240, 196, 52) },
			{ strength = 1.05, word = "Hard", color = Color3.fromRGB(246, 138, 40) },
			{ strength = 1.21, word = "Brutal", color = Color3.fromRGB(226, 58, 58) },
			{ strength = 1.28, word = "Deadly", color = Color3.fromRGB(150, 66, 214) },
		},
		RICHER = 0.25, -- and what beating it pays
		SIEGE = 2, -- from this level on its big pushes bring one that hits groups,
		AIR = 3, -- a flier, if the player can hit fliers,
		CAPTAIN = 4, -- and a captain, bigger and stronger than the rest
	},
	CAPTAIN_BOOST = 1.8,
	numerals = { "I", "II", "III", "IV", "V" },

	-- What a player gets for beating another player's base, see SpoilsService.
	spoils = {
		SHARE = 0.2, -- of the goods waiting there
		prize = { floor = 300, minutes = 6 } :: Prize, -- the most it brings, by the winner's own income
		FALLEN = 2, -- soldiers the defender has to lose: an empty base pays nothing, and friends can't just swap
		COOLDOWN = 1800, -- a base that was beaten has nothing to take for this long
		PAIR_DAY = 3, -- times one player can earn from the same other one in PAIR_TIME
		PAIR_TIME = 86400,
		BOOST = 0.2, -- on every sale
		BOOST_TIME = 600,
		-- The beaten player may take revenge: it pays whatever the cooldown says, more, and their flags go up faster.
		REVENGE_TIME = 1200,
		REVENGE_TIMES = 1.5,
		REVENGE_SPEED = 0.5,
	},
}

function Raids.rank(level: number): { strength: number, word: string, color: Color3 }
	return Raids.level.ranks[math.clamp(level, 1, Raids.level.MOST)]
end

function Raids.richer(level: number): number
	return 1 + Raids.level.RICHER * (level - 1)
end

function Raids.isBold(prestige: number): boolean
	return prestige >= Raids.bold.from
end

-- Share of a player's strength that a raid has. `losses` = lost in a row; `level` of the colony that sends it, nil for
-- wild ants, who belong to none; `prestige` of the player.
function Raids.share(size: Size, strength: number, losses: number, level: number?, prestige: number?): number
	local span = math.log(Raids.HARD_AT / Raids.EASY_AT)
	local hard = math.clamp(math.log(math.max(1, strength) / Raids.EASY_AT) / span, 0, 1)
	local mercy = math.max(Raids.MERCY_LEAST, Raids.MERCY ^ losses)
	return math.min(
		Raids.MOST,
		size.share
			* (1 + Raids.HARDER * hard)
			* (if level then Raids.rank(level).strength else 1)
			* (if Raids.isBold(prestige or 0) then Raids.bold.share else 1)
	) * mercy
end

function Raids.pause(losses: number): number
	return math.min(Raids.LOSS_MOST, Raids.LOSS_PAUSE * Raids.LOSS_GROWS ^ (losses - 1))
end
return Raids
