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
