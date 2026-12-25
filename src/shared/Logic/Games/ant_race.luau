--!strict
--!native
--!optimize 2
-- "Ant Race" as a pure simulation: the same seed and the same inputs give the same race on every machine, so the server
-- can run it again and trust only itself. Everything is a whole number (a stud is 1000, a second 30 ticks): nothing can be
-- rounded differently on another processor.
local Config = require(script.Parent.Parent.Parent.Config.Games.ant_race)
local Dice = require(script.Parent.Dice)

export type Kind = "pebble" | "log" | "puddle" | "spider"
export type Thing = { kind: Kind, x: number }
export type Sugar = { x: number, y: number, eaten: boolean }
export type Runner = {
	name: string, -- "" = the player
	skill: number,
	tempo: { number }, -- top speed in thousandths, for each third of the way
	wait: number, -- rivals: the most they slow down when ahead of her
	hurry: number, -- and the most they speed up when behind
	x: number,
	y: number,
	vx: number,
	vy: number,
	air: number, -- ticks since she left the ground, 0 = on it
	hold: boolean, -- rivals: for how far this jump has to go
	stun: number, -- ticks of stumbling left
	safe: number,
	boost: number,
	wet: boolean,
	next: number, -- the first thing not yet behind her
	plan: number, -- rivals: what they decided about it, 0 = nothing yet, 1 = right, 2 = wrong
	finish: number, -- tick, 0 = still running
	place: number,
}
export type State = {
	tick: number,
	dice: number,
	things: { Thing },
	sugars: { Sugar },
	runners: { Runner }, -- the player first
	held: boolean,
	wish: number, -- ticks a press still waits for the ground
	eaten: number,
	finished: number, -- runners in the goal
	ending: number, -- ticks of running out left, -1 = the race is on
	over: boolean,
}
-- "jump" "land" "hit" "splash" "sugar" "finish", with the runner's number and a detail
export type Listen = (what: string, runner: number, detail: string) -> ()

local TICKS = 30
local STUD = 1000
local NEAR = Config.near
local ACTION = 4 -- the bit of the one button

local function whole(n: number): number
	return math.floor(n + 0.5)
end
local function pace(studs: number): number -- a second, into units a tick
	return whole(studs * STUD / TICKS)
end
local function ticks(seconds: number): number
	return whole(seconds * TICKS)
end
local LENGTH = Config.length * STUD
local MOST, START, TROT = pace(Config.speed.most), pace(Config.speed.start), pace(6)
local GAIN = whole(Config.speed.gain * STUD / TICKS / TICKS)
local STUMBLE, AFTER = pace(Config.speed.stumble), pace(Config.speed.after)
local UP = pace(Config.jump.up)
local GRAVITY = whole(Config.jump.gravity * STUD / TICKS / TICKS)
local HELD = whole(Config.jump.held * STUD / TICKS / TICKS)
local HOLD, EARLY = ticks(Config.jump.holdFor), ticks(Config.jump.early)
local STUN, SAFE = ticks(Config.stumble.lasts), ticks(Config.stumble.safe)
local WET = pace(Config.puddleSpeed)
local EXTRA, SWEET = pace(Config.sugar.extra), ticks(Config.sugar.lasts)
local REACH, HIGH = whole(Config.sugar.reach * STUD), whole(Config.sugar.high * STUD)
local LAST = ticks(Config.seconds) - ticks(Config.outro) - 1
local THINGS = {} :: { [string]: { long: number, tall: number } }
for kind, thing in Config.things :: { [string]: { long: number, tall: number } } do
	THINGS[kind] = { long = whole(thing.long * STUD), tall = whole(thing.tall * STUD) }
end

local Race = { TICKS = TICKS, STUD = STUD, ACTION = ACTION, LENGTH = LENGTH, THINGS = THINGS }

local function throw(s: State, count: number): number
	s.dice = Dice.turn(s.dice)
	return Dice.pick(s.dice, count)
end

-- What comes next on the track; the same special thing never twice in a row.
local function draw(s: State, far: number, before: string): Kind
	local total = 0
	for _, m in Config.mix do
		if far >= m.from * 1000 and m.kind ~= before then
			total += m.weight
		end
	end
	local n = throw(s, total)
	for _, m in Config.mix do
		if far >= m.from * 1000 and m.kind ~= before then
			if n < m.weight then
				return m.kind :: Kind
			end
			n -= m.weight
		end
	end
	return "pebble"
end

-- The whole track: gentle first, denser and more mixed towards the end. The same for every lane.
local function lay(s: State)
	local gap = Config.gap
	local x = gap.first * STUD
	local before = ""
	while x < LENGTH - gap.finish * STUD do
		local far = x * 1000 // LENGTH
		local kind = draw(s, far, before)
		before = if kind == "pebble" then "" else kind
		table.insert(s.things, { kind = kind, x = x } :: Thing)
		local long = THINGS[kind].long
		-- sugar over something that wants a jump, or at one's feet where a jump would hurt
		if throw(s, 2) == 0 then
			local y = if kind == "spider" then 0 else HIGH
			table.insert(s.sugars, { x = x + long // 2, y = y, eaten = false })
		end
		local space = (gap.from * 1000 - (gap.from - gap.to) * far) * STUD // 1000
		x += long + space + throw(s, gap.spread * STUD)
		if throw(s, 3) == 0 then
			table.insert(s.sugars, { x = x - space // 2, y = 0, eaten = false })
		end
	end
	table.sort(s.sugars, function(a, b)
		return a.x < b.x
	end)
end

local function runner(name: string, skill: number, tempo: { number }, wait: number, hurry: number): Runner
	return {
		name = name,
		skill = skill,
		tempo = tempo,
		wait = wait,
		hurry = hurry,
		x = 0,
		y = 0,
		vx = START,
		vy = 0,
		air = 0,
		hold = false,
		stun = 0,
		safe = 0,
		boost = 0,
		wet = false,
		next = 1,
		plan = 0,
		finish = 0,
		place = 0,
	}
end

function Race.new(seed: number, _entry: any?): State
	local s: State = {
		tick = 0,
		dice = Dice.seed(seed),
		things = {},
		sugars = {},
		runners = { runner("", 1000, { 1000, 1000, 1000 }, 0, 0) },
		held = false,
		wish = 0,
		eaten = 0,
		finished = 0,
		ending = -1,
		over = false,
	}
	for _, rival in Config.rivals do
		table.insert(s.runners, runner(rival.name, rival.skill, rival.tempo, rival.wait, rival.hurry))
	end
	lay(s)
	return s
end

-- What a rival presses: it sees the thing in front of it in time and gets it right as often as its skill says.
local function think(s: State, r: Runner): boolean
	local thing = s.things[r.next]
	if not thing or r.finish > 0 or r.air > 0 then
		return false
	end
	local far = thing.x - r.x
	if far > r.vx * 5 or far < 0 then
		return false
	end
	if r.plan == 0 then
		r.plan = if throw(s, 1000) < r.skill then 1 else 2
	end
	r.hold = THINGS[thing.kind].long > 10 * STUD
	return (r.plan == 1) ~= (thing.kind == "spider")
end

local function move(s: State, i: number, r: Runner, press: boolean, hold: boolean, tell: Listen)
	local most = MOST * r.tempo[math.min(3, r.x * 3 // LENGTH + 1)] // 1000
	if i > 1 and r.finish == 0 then
		local lead = math.clamp((r.x - s.runners[1].x) // STUD, -NEAR, NEAR)
		most = most * (1000 - lead * (if lead > 0 then r.wait else r.hurry) // NEAR) // 1000
	end
	r.safe = math.max(0, r.safe - 1)
	r.boost = math.max(0, r.boost - 1)
	if r.stun > 0 then
		r.stun -= 1
		r.vx = if r.stun == 0 then AFTER else STUMBLE
	elseif r.finish > 0 then
		r.vx = math.max(TROT, r.vx - GAIN * 2) -- trots to a halt behind the line
	else
		r.vx = if r.vx < most then math.min(most, r.vx + GAIN) else most
		if r.wet then
			r.vx = math.min(r.vx, WET)
		end
	end
	if r.air == 0 and press and r.stun == 0 then
		r.air, r.vy = 1, UP
		tell("jump", i, "")
	end
	if r.air > 0 then
		r.vy -= if hold and r.vy > 0 and r.air <= HOLD then HELD else GRAVITY
		r.y += r.vy
		r.air += 1
		if r.y <= 0 then
			r.y, r.vy, r.air, r.hold = 0, 0, 0, false
			tell("land", i, "")
		end
	end
	r.x += r.vx + if r.boost > 0 and r.stun == 0 then EXTRA else 0
	if r.finish == 0 and r.x >= LENGTH then
		r.finish = s.tick
		s.finished += 1
		r.place = s.finished
		tell("finish", i, tostring(r.place))
	end
end

-- What she runs into, or through.
local function meet(s: State, i: number, r: Runner, tell: Listen)
	local was = r.wet
	r.wet = false
	local thing = s.things[r.next]
	if thing and r.x > thing.x + THINGS[thing.kind].long then
		r.next += 1
		r.plan = 0
		thing = s.things[r.next]
	end
	if not thing or r.x < thing.x then
		return
	end
	local low = r.y < THINGS[thing.kind].tall
	if thing.kind == "puddle" then
		r.wet = low
		if low and not was then
			r.boost = 0
			tell("splash", i, "")
		end
	elseif r.safe == 0 and low ~= (thing.kind == "spider") then
		r.stun, r.safe, r.boost, r.vy = STUN, STUN + SAFE, 0, math.min(r.vy, 0)
		tell("hit", i, thing.kind)
	end
end

local function silence() end

-- One tick. False when the byte is none, or nothing is left to play.
function Race.step(s: State, input: number, listen: Listen?): boolean
	if s.over or input < 0 or input > 7 or input % 1 ~= 0 then
		return false
	end
	local tell: Listen = listen or silence
	s.tick += 1
	local hold = input // ACTION % 2 == 1
	local me = s.runners[1]
	s.wish = if hold and not s.held then EARLY else math.max(0, s.wish - 1)
	s.held = hold
	local press = s.wish > 0 and me.finish == 0
	if press and me.air == 0 and me.stun == 0 then
		s.wish = 0
	end
	move(s, 1, me, press, hold, tell)
	meet(s, 1, me, tell)
	for _, sugar in s.sugars do
		if sugar.x > me.x + REACH then
			break
		end
		if not sugar.eaten and math.abs(sugar.x - me.x) <= REACH and math.abs(sugar.y - me.y) <= REACH then
			sugar.eaten = true
			s.eaten += 1
			me.boost = SWEET
			tell("sugar", 1, "")
		end
	end
	for i = 2, #s.runners do
		local r = s.runners[i]
		local jump = think(s, r)
		move(s, i, r, jump, r.hold, tell)
		meet(s, i, r, tell)
	end
	if s.ending >= 0 then
		s.ending -= 1
		s.over = s.ending <= 0
	elseif me.finish > 0 or s.tick >= LAST then
		if me.finish == 0 then
			me.place = #s.runners
		end
		s.ending = ticks(Config.outro)
	end
	return true
end

-- Her place, also while the race is on.
function Race.place(s: State): number
	local me = s.runners[1]
	if me.place > 0 then
		return me.place
	end
	local place = 1
	for i = 2, #s.runners do
		if s.runners[i].x > me.x then
			place += 1
		end
	end
	return place
end

function Race.score(s: State): number
	local rule, me = Config.score, s.runners[1]
	if me.finish == 0 then -- so far, or for whoever never arrives
		return math.min(me.x, LENGTH) * rule.places[#rule.places] // LENGTH + s.eaten * rule.sugar
	end
	local early = math.max(0, rule.par * TICKS - me.finish)
	return rule.places[me.place] + early * rule.second // TICKS + s.eaten * rule.sugar
end

function Race.done(s: State): boolean
	return s.over
end
return Race
