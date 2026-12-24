--!strict
--!native
--!optimize 2
-- "Leaf Catch" as a pure simulation, like Logic/Games/ant_race: whole numbers only (a stud is 1000, a second 30 ticks),
-- so a phone and the server always agree.
local Config = require(script.Parent.Parent.Parent.Config.Games.leaf_catch)
local Dice = require(script.Parent.Dice)

export type Thing = {
	id: number,
	kind: string, -- "seed" "leaf" "gold" "rain"
	x: number, -- where it will land
	y: number,
	fall: number, -- units a tick
	age: number,
}
export type State = {
	tick: number,
	dice: number,
	x: number,
	vx: number,
	stun: number, -- ticks she shakes off the water
	things: { Thing },
	born: number, -- things so far
	food: number, -- ticks until the next good one
	rain: number,
	last: number, -- where the last good one landed: the next one is within reach of it
	streak: number,
	best: number,
	caught: number,
	score: number,
}
-- "catch" "wet" "miss" "times" "shower", where, the kind and an amount
export type Listen = (what: string, x: number, y: number, kind: string, amount: number) -> ()

local TICKS, STUD = 30, 1000
local LEFT, RIGHT = 1, 2

local function whole(n: number): number
	return math.floor(n + 0.5)
end
local function pace(studs: number): number
	return whole(studs * STUD / TICKS)
end
local HALF, REACH = Config.half * STUD, whole(Config.reach * STUD)
local TOP, BASKET = Config.top * STUD, Config.basket * STUD
local SPEED, PUSH = pace(Config.speed), whole(Config.push * STUD / TICKS / TICKS)
local STUN = whole(Config.rain.stun * TICKS)
local END = Config.seconds * TICKS
local SHOWER = END - Config.shower.lasts * TICKS
local KINDS = { "seed", "leaf", "gold" } -- in this order, everywhere
type Rule = { worth: number, from: number, weight: number, fall: number, sway: number?, swing: number? }
local RULES = (Config.things :: any) :: { [string]: Rule }

local Catch = { TICKS = TICKS, STUD = STUD, LEFT = LEFT, RIGHT = RIGHT, SHOWER = SHOWER }

local function throw(s: State, count: number): number
	s.dice = Dice.turn(s.dice)
	return Dice.pick(s.dice, count)
end
-- From one value to another over the whole game, in ticks or units.
local function blend(s: State, from: number, to: number): number
	return whole(from) + (whole(to) - whole(from)) * math.min(s.tick, SHOWER) // SHOWER
end

function Catch.new(seed: number, _entry: any?): State
	return {
		tick = 0,
		dice = Dice.seed(seed),
		x = 0,
		vx = 0,
		stun = 0,
		things = {},
		born = 0,
		food = 10,
		rain = whole(Config.rain.from * END),
		last = 0,
		streak = 0,
		best = 0,
		caught = 0,
		score = 0,
	}
end

-- A leaf swings to and fro on its way down, in straight lines; it ends where its shadow is.
function Catch.where(thing: Thing): number
	local rule = RULES[thing.kind]
	if not rule or not rule.sway then
		return thing.x
	end
	local round = whole((rule.swing :: number) * TICKS)
	local at = thing.age % round
	local quarter = if at * 2 < round then at * 4 - round else 3 * round - at * 4 -- -round .. round
	local high = math.clamp((thing.y - BASKET) * 1000 // (TOP - BASKET), 0, 1000)
	return thing.x + (rule.sway :: number) * quarter * high // round
end

local function drop(s: State, kind: string, x: number, share: number)
	s.born += 1
	local fall = blend(s, Config.fall.from * STUD / TICKS, Config.fall.to * STUD / TICKS)
	table.insert(s.things, {
		id = s.born,
		kind = kind,
		x = math.clamp(x, -HALF, HALF),
		y = TOP,
		fall = fall * whole(share * 1000) // 1000,
		age = 0,
	})
end

local function food(s: State)
	local far = s.tick * 1000 // END
	local total = 0
	for _, kind in KINDS do
		total += if far >= RULES[kind].from * 1000 then RULES[kind].weight else 0
	end
	local n = throw(s, total)
	local chosen = KINDS[1]
	for _, kind in KINDS do
		local rule = RULES[kind]
		if far >= rule.from * 1000 then
			if n < rule.weight then
				chosen = kind
				break
			end
			n -= rule.weight
		end
	end
	local wait = blend(s, Config.every.from * TICKS, Config.every.to * TICKS)
	-- as far from the last one as she can run meanwhile, minus a little
	local far1 = math.min(SPEED * wait * 8 // 10, HALF * 2 * 6 // 10)
	local x = s.last + throw(s, far1 * 2 + 1) - far1
	if x > HALF then
		x = HALF * 2 - x
	elseif x < -HALF then
		x = -HALF * 2 - x
	end
	s.last = math.clamp(x, -HALF, HALF)
	drop(s, chosen, s.last, RULES[chosen].fall)
	s.food = wait
end

function Catch.times(s: State): number
	local times = 1
	for _, step in Config.streak do
		if s.streak >= step.from then
			times = step.times
		end
	end
	return times
end

local function silence() end

function Catch.done(s: State): boolean
	return s.tick >= END
end

function Catch.step(s: State, input: number, listen: Listen?): boolean
	if Catch.done(s) or input < 0 or input > 7 or input % 1 ~= 0 then
		return false
	end
	local tell: Listen = listen or silence
	s.tick += 1
	-- her
	local way = (if input // RIGHT % 2 == 1 then 1 else 0) - input % 2
	if s.stun > 0 then
		s.stun -= 1
		way = 0
	end
	local wanted = way * SPEED
	s.vx = if s.vx < wanted then math.min(wanted, s.vx + PUSH) else math.max(wanted, s.vx - PUSH)
	s.x += s.vx
	if math.abs(s.x) > HALF then
		s.x, s.vx = math.clamp(s.x, -HALF, HALF), 0
	end

	-- the tree
	if s.tick == SHOWER then
		tell("shower", 0, TOP, "gold", 0)
	end
	-- nothing is let go that cannot arrive in time
	if s.tick > SHOWER then
		if
			s.tick < END - TOP * TICKS // (Config.fall.to * STUD)
			and s.tick % whole(Config.shower.every * TICKS) == 0
		then
			s.last = throw(s, HALF * 2) - HALF
			drop(s, "gold", s.last, RULES.gold.fall)
		end
	else
		s.food -= 1
		if s.food <= 0 then
			food(s)
		end
		s.rain -= 1
		if s.rain <= 0 then
			-- somewhere near her, so that standing still is no shelter
			local near = Config.rain.near * STUD
			drop(s, "rain", s.x + throw(s, near * 2) - near, Config.rain.fall)
			local every = Config.rain.every
			s.rain = blend(s, every.from * TICKS, every.to * TICKS)
		end
	end

	for i = #s.things, 1, -1 do
		local thing = s.things[i]
		thing.age += 1
		local before = thing.y
		thing.y -= thing.fall
		local x = Catch.where(thing)
		if before > BASKET - STUD and thing.y <= BASKET and math.abs(x - s.x) <= REACH then
			table.remove(s.things, i)
			if thing.kind == "rain" then
				s.streak, s.stun = 0, STUN
				tell("wet", x, thing.y, thing.kind, 0)
			else
				local was = Catch.times(s)
				s.streak += 1
				s.best = math.max(s.best, s.streak)
				s.caught += 1
				local times = Catch.times(s)
				local worth = RULES[thing.kind].worth * times
				s.score += worth
				tell("catch", x, thing.y, thing.kind, worth)
				if times > was then
					tell("times", x, thing.y, thing.kind, times)
				end
			end
		elseif thing.y <= 0 then
			table.remove(s.things, i)
			tell("miss", x, 0, thing.kind, 0)
		end
	end
	return true
end

function Catch.score(s: State): number
	return s.score
end
return Catch
