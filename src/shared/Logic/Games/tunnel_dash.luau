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
	hit: boolean, -- she has run into its worm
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
	beside: number, -- the first her body has not left behind; equal to `next` when she is between two
	way: number, -- the column of the last row that is free for sure
	late: boolean, -- and whether she may still be in the one before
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
-- Things are met along her whole body: from this far ahead of her middle to this far behind it. A find is eaten when any
-- part of her touches it, so within GRASP of its middle sideways.
local MOUTH, REAR, GRASP = 2200, 4000, 5000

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
	local was = s.way
	local turn = throw(s, 3) - 1
	s.way = if s.late then was else math.clamp(was + turn, 1, 3)
	-- When the row before bars the way over, she can only turn once she is past it: then she may come through this one
	-- in the old column too, and the way stays where it is for one more row.
	local late = last ~= nil and s.way ~= was and (last.cells[s.way] == "rock" or last.worm > 0)
	s.late = late
	local cells: { Cell } = { "", "", "" }
	local worm = 0
	if far >= hard.worm * 1000 and throw(s, 10) < hard.worms and not late then
		worm = s.way
	elseif throw(s, 10) < hard.rock + far * 3 // 1000 then
		local two = far >= hard.two * 1000 and throw(s, 10) < hard.twos
		local first = throw(s, 2)
		local n = 0
		for column = 1, 3 do
			if column ~= s.way then
				if late and column == was then
					n += 1
					continue
				end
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
	table.insert(s.rows, { y = y, cells = cells, worm = worm, hit = false })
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
		beside = 1,
		way = 2,
		late = false,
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

-- A row that is somewhere along her body. `front`: her jaws have only just got to it.
local function meet(s: State, row: Row, front: boolean, tell: Listen)
	for column, cell in row.cells do
		if (cell == "seed" or cell == "gem") and math.abs(s.x - (column - 2) * COLUMN) <= GRASP then
			if cell == "seed" then
				s.seeds += 1
			else
				s.gems += 1
			end
			row.cells[column] = ""
			tell(cell, column, row.y, "")
		end
	end
	local column = math.clamp((s.x + COLUMN + COLUMN // 2) // COLUMN + 1, 1, 3)
	local rock = row.cells[column] == "rock"
	-- a worm that crawls into her side does nothing; turning into it does
	local turning = s.x ~= (s.column - 2) * COLUMN
	local worm = row.worm > 0 and not row.hit and (front or turning) and Tunnel.worm(row, s.tick) == column
	if rock or worm then
		s.bumps += 1
		s.stun, s.speed = BUMP, 0
		if rock then
			row.cells[column] = ""
		else
			row.hit = true
		end
		tell("bump", column, row.y, if rock then "rock" else "worm")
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
	while s.rows[s.beside].y < s.depth - REAR do
		s.beside += 1
	end
	for n = s.beside, s.next - 1 do
		meet(s, s.rows[n], false, tell)
	end
	while s.rows[s.next].y <= s.depth + MOUTH do
		s.next += 1
		meet(s, s.rows[s.next - 1], true, tell)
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
