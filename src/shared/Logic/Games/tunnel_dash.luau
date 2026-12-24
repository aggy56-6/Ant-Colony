--!strict
--!native
--!optimize 2
-- "Tunnel Dash" as a pure simulation, like Logic/Games/ant_race: whole numbers only (a stud is 1000, a second 30 ticks),
-- so a phone and the server always agree.
local Config = require(script.Parent.Parent.Parent.Config.Games.tunnel_dash)
local Dice = require(script.Parent.Dice)

export type Cell = "" | "seed" | "gem" | "rock" | "worm"
export type Row = {
	y: number, -- how deep
	cells: { Cell }, -- left, middle, right
	worm: number, -- the column a worm keeps out of, 0 = no worm here
	met: boolean,
}
export type State = {
	tick: number,
	dice: number,
	depth: number,
	speed: number, -- units a tick
	column: number, -- 1..3, where she is going
	x: number, -- where she is, from the middle
	stun: number,
	lead: number, -- how far the mole is behind her
	held: number,
	rows: { Row }, -- every one so far; there are always some ahead of her
	next: number, -- the first she has not met
	way: number, -- the column of the last row that is free for sure
	seeds: number,
	gems: number,
	bumps: number,
	over: string, -- "" "caught" "bottom"
}
-- "seed" "gem" "bump" "hop" "caught" "bottom", with the column, the depth and a detail
export type Listen = (what: string, column: number, depth: number, detail: string) -> ()

local TICKS, STUD = 30, 1000
local LEFT, RIGHT = 1, 2
local VIEW = 70 * STUD -- how far ahead rows exist

local function whole(n: number): number
	return math.floor(n + 0.5)
end
local COLUMN, HOP = Config.column * STUD, whole(Config.hop * STUD / TICKS)
local FROM, TO = whole(Config.speed.from * STUD / TICKS), whole(Config.speed.to * STUD / TICKS)
local GAIN = whole(Config.speed.gain * STUD / TICKS / TICKS)
local BUMP = whole(Config.bump * TICKS)
local LEAD, SHARE = Config.mole.most * STUD, whole(Config.mole.share * 1000)
local END = Config.seconds * TICKS
local CRAWL = whole(Config.hard.crawl * TICKS)
local MOUTH = 2200 -- units ahead of her middle where things are met

local Tunnel = { TICKS = TICKS, STUD = STUD, LEFT = LEFT, RIGHT = RIGHT, COLUMN = COLUMN }

local function throw(s: State, count: number): number
	s.dice = Dice.turn(s.dice)
	return Dice.pick(s.dice, count)
end

-- One more row. The column `way` is always free, and never more than one hop from the free one before.
local function dig(s: State)
	local last = s.rows[#s.rows]
	local far = s.tick * 1000 // END
	local gap = whole(Config.rows.from * STUD) - whole((Config.rows.from - Config.rows.to) * far)
	local y = if last then last.y + gap else whole(Config.rows.first * STUD)
	local hard = Config.hard
	s.way = math.clamp(s.way + throw(s, 3) - 1, 1, 3)
	local cells: { Cell } = { "", "", "" }
	local worm = 0
	if far >= hard.worm * 1000 and throw(s, 10) < hard.worms then
		worm = s.way
	elseif throw(s, 10) < hard.rock + far * 3 // 1000 then
		local two = far >= hard.two * 1000 and throw(s, 10) < hard.twos
		local first = throw(s, 2)
		local n = 0
		for column = 1, 3 do
			if column ~= s.way then
				if two or n == first then
					cells[column] = "rock"
				end
				n += 1
			end
		end
	end
	-- seeds mark the way; a gem lies wherever there is room, often not on it
	if throw(s, Config.gems) == 0 then
		local column = throw(s, 3) + 1
		if cells[column] == "rock" or worm > 0 then
			column = s.way
		end
		cells[column] = "gem"
	elseif throw(s, 5) < 3 then
		cells[s.way] = "seed"
	end
	table.insert(s.rows, { y = y, cells = cells, worm = worm, met = false })
end

function Tunnel.new(seed: number, _entry: any?): State
	local s: State = {
		tick = 0,
		dice = Dice.seed(seed),
		depth = 0,
		speed = FROM,
		column = 2,
		x = 0,
		stun = 0,
		lead = Config.mole.start * STUD,
		held = 0,
		rows = {},
		next = 1,
		way = 2,
		seeds = 0,
		gems = 0,
		bumps = 0,
		over = "",
	}
	repeat
		dig(s)
	until s.rows[#s.rows].y > VIEW
	return s
end

-- Where the worm of a row is: it crawls between the two columns that are not free, and there is always a way past it.
function Tunnel.worm(row: Row, tick: number): number
	local other = tick // CRAWL % 2
	for column = 1, 3 do
		if column ~= row.worm then
			if other == 0 then
				return column
			end
			other -= 1
		end
	end
	return 0
end

local function silence() end

local function meet(s: State, row: Row, tell: Listen)
	local column = math.clamp((s.x + COLUMN + COLUMN // 2) // COLUMN + 1, 1, 3)
	local cell = row.cells[column]
	if cell == "seed" then
		s.seeds += 1
		row.cells[column] = ""
		tell("seed", column, row.y, "")
	elseif cell == "gem" then
		s.gems += 1
		row.cells[column] = ""
		tell("gem", column, row.y, "")
	elseif cell == "rock" or row.worm > 0 and Tunnel.worm(row, s.tick) == column then
		s.bumps += 1
		s.stun, s.speed = BUMP, 0
		row.cells[column] = ""
		tell("bump", column, row.y, if cell == "rock" then "rock" else "worm")
	end
end

function Tunnel.done(s: State): boolean
	return s.over ~= ""
end

function Tunnel.step(s: State, input: number, listen: Listen?): boolean
	if s.over ~= "" or input < 0 or input > 7 or input % 1 ~= 0 then
		return false
	end
	local tell: Listen = listen or silence
	s.tick += 1
	-- one press, one column
	for _, side in { LEFT, RIGHT } do
		if input // side % 2 == 1 and s.held // side % 2 == 0 then
			local to = math.clamp(s.column + (if side == LEFT then -1 else 1), 1, 3)
			if to ~= s.column then
				s.column = to
				tell("hop", to, s.depth, "")
			end
		end
	end
	s.held = input % 4
	local goal = (s.column - 2) * COLUMN
	s.x = if s.x < goal then math.min(goal, s.x + HOP) else math.max(goal, s.x - HOP)

	local usual = FROM + (TO - FROM) * s.tick // END
	if s.stun > 0 then
		s.stun -= 1
	else
		s.speed = math.min(usual, s.speed + GAIN)
	end
	s.depth += s.speed
	s.lead = math.min(LEAD, s.lead + s.speed - usual * SHARE // 1000)
	while s.rows[s.next].y <= s.depth + MOUTH do
		local row = s.rows[s.next]
		row.met = true
		s.next += 1
		meet(s, row, tell)
	end
	while s.rows[#s.rows].y < s.depth + VIEW do
		dig(s)
	end
	if s.lead <= 0 then
		s.lead, s.over = 0, "caught"
		tell("caught", s.column, s.depth, "")
	elseif s.tick >= END then
		s.over = "bottom"
		tell("bottom", s.column, s.depth, "")
	end
	return true
end

function Tunnel.score(s: State): number
	return s.depth // (Config.depth * STUD)
		+ s.seeds * Config.seed
		+ s.gems * Config.gem
		+ if s.over == "bottom" then Config.bottom else 0
end
return Tunnel
