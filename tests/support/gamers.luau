-- Scripted players of the minigames in Logic/Games. They see what is on the screen, press a little early or late, and miss
-- things now and then. For tools/games and the specs.
local Gamers = {}

-- late: most ticks a press comes too early or too late; miss: how often something is not seen, or taken wrong
Gamers.SKILLS = {
	{ name = "idle", idle = true },
	{ name = "first try", late = 5, miss = 0.36 },
	{ name = "beginner", late = 4, miss = 0.22 },
	{ name = "average", late = 3, miss = 0.12 },
	{ name = "good", late = 2, miss = 0.04 },
	{ name = "flawless", late = 0, miss = 0 },
}

function Gamers.skill(name)
	for _, skill in Gamers.SKILLS do
		if skill.name == name then
			return skill
		end
	end
	error("no skill " .. name)
end

local think = {}

function think.ant_race(Logic, skill, roll)
	local decided, delay, wrong = 0, 0, false
	local press = 0 -- ticks left to hold the button
	return function(s)
		local me = s.runners[1]
		if press > 0 then
			press -= 1
			return 4
		end
		local thing = s.things[me.next]
		if not thing then
			return 0
		end
		if decided ~= me.next then
			decided = me.next
			wrong = roll() < skill.miss
			delay = math.floor((roll() * 2 - 1) * skill.late + 0.5)
		end
		local speed = me.vx + (if me.boost > 0 then 300 else 0)
		local far = (thing.x - me.x) / speed
		if me.air > 0 or me.stun > 0 or far < 0 or far > 5 + delay then
			return 0
		end
		if (thing.kind == "spider") == wrong then
			press = if thing.kind == "puddle" then 17 else 3
			decided = me.next
			return 4
		end
		return 0
	end
end

function think.leaf_catch(Logic, skill, roll)
	local aim, wait, held = nil, 0, 0
	local unseen = {}
	return function(s)
		wait -= 1
		if wait > 0 then
			return held
		end
		wait = 2 + skill.late * 2
		-- the first good thing she can still reach; with rain in the way, a step aside
		local best, soonest = nil, math.huge
		local danger = nil
		for _, thing in s.things do
			if unseen[thing.id] == nil then
				unseen[thing.id] = roll() < skill.miss
			end
			local left = (thing.y - 6000) / thing.fall
			if thing.y < 5500 or thing.y > 29000 or unseen[thing.id] then
				continue
			elseif thing.kind == "rain" then
				if left < 16 and math.abs(thing.x - s.x) < 5400 then
					danger = thing
				end
			elseif left < soonest and math.abs(thing.x - s.x) < (left + 3) * 1130 then
				best, soonest = thing, left
			end
		end
		aim = if best then best.x else s.x
		if
			danger and (not best or math.abs(best.x - danger.x) < 4000 or (danger.x - s.x) * (aim - s.x) >= 0)
		then
			aim = if danger.x > s.x then danger.x - 6000 else danger.x + 6000
			if math.abs(aim) > 24000 then
				aim = danger.x * 2 - aim
			end
		end
		aim += (roll() * 2 - 1) * skill.late * 500
		held = if aim < s.x - 1100 then 1 elseif aim > s.x + 1100 then 2 else 0
		return held
	end
end

function think.tunnel_dash(Logic, skill, roll)
	local plans = {} -- by row: the column to be in, decided when it is close
	local rest = 0
	return function(s)
		rest -= 1
		if rest > 0 then
			return 0
		end
		local row = s.rows[s.next]
		local ticks = (row.y - 2200 - s.depth) / math.max(s.speed, 200)
		local plan = plans[s.next]
		if not plan then
			local free = {}
			for column = 1, 3 do
				local cell = row.cells[column]
				if cell ~= "rock" and (row.worm == 0 or row.worm == column) then
					table.insert(free, column)
				end
			end
			table.sort(free, function(a, b)
				local function cost(c)
					local cell = row.cells[c]
					return math.abs(c - s.column)
						- (if cell == "gem" then 1.5 elseif cell == "seed" then 0.7 else 0)
				end
				return cost(a) < cost(b) or cost(a) == cost(b) and a < b
			end)
			plan = {
				to = if roll() < skill.miss then s.column else free[1],
				-- how many ticks before it the hand moves
				at = 15 - math.floor(roll() * skill.late * 3),
			}
			plans[s.next] = plan
		end
		if ticks > plan.at or plan.to == s.column then
			return 0
		end
		-- a rock is still beside her where she wants to go
		local over = s.column + (if plan.to < s.column then -1 else 1)
		for n = s.beside, s.next - 1 do
			if s.rows[n].cells[over] == "rock" and roll() >= skill.miss then
				return 0
			end
		end
		rest = 2 + skill.late
		return if plan.to < s.column then 1 else 2
	end
end

-- Returns a function that gives the next input for a state.
function Gamers.new(id, Logic, skill, seed)
	local dice = seed % 2147483646 + 1
	local function roll()
		dice = dice * 48271 % 2147483647
		return dice / 2147483647
	end
	if skill.idle then
		return function()
			return 0
		end
	end
	return think[id](Logic, skill, roll)
end

-- Plays a game to its end. Returns the state.
function Gamers.play(id, Logic, skill, seed, listen)
	local s = Logic.new(seed)
	local nextInput = Gamers.new(id, Logic, skill, seed * 7 + 3)
	while not Logic.done(s) do
		assert(Logic.step(s, nextInput(s), listen), "refused an input")
	end
	return s
end
return Gamers
