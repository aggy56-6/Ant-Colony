-- The rules of the minigames at the ant mound (Logic/Games): the same on every machine, and prizes that fit the skill.
local Harness = require("../harness")
local Gamers = require("../support/gamers")
local IDS = { "ant_race", "leaf_catch", "tunnel_dash" }

local h = Harness.new({})
local Minigames = h:shared("Config/Minigames")
local function tier(id, skill, seed)
	local Logic = h:shared("Logic/Games/" .. id)
	local s = Gamers.play(id, Logic, Gamers.skill(skill), seed)
	return Minigames.tier(Minigames.byId[id], Logic.score(s)), s, Logic
end
local function mean(id, skill)
	local sum = 0
	for seed = 1, 12 do
		sum += tier(id, skill, seed * 7919) / 12
	end
	return sum
end

local spec = {}
for _, id in IDS do
	spec[id .. ": the same seed and presses give the same game, in whole numbers"] = function(t)
		local Logic = h:shared("Logic/Games/" .. id)
		local pressed = {}
		local s = Logic.new(77)
		local think = Gamers.new(id, Logic, Gamers.skill("average"), 5)
		while not Logic.done(s) do
			local input = think(s)
			table.insert(pressed, input)
			t.ok(Logic.step(s, input))
			local score = Logic.score(s)
			assert(score >= 0 and score % 1 == 0, "not a whole score")
		end
		local again = Logic.new(77)
		for _, input in pressed do
			Logic.step(again, input)
		end
		t.eq(Logic.score(again), Logic.score(s))
		t.eq(Logic.done(again), true)
		t.eq(Logic.step(again, 0), false)
		local function whole(value)
			if type(value) == "number" then
				assert(value % 1 == 0, "not a whole number")
			elseif type(value) == "table" then
				for _, v in value do
					whole(v)
				end
			end
		end
		whole(s)
	end
	spec[id .. ": bytes that no button makes are refused"] = function(t)
		local Logic = h:shared("Logic/Games/" .. id)
		local s = Logic.new(3)
		for _, input in { -1, 8, 255, 0.5 } do
			t.eq(Logic.step(s, input), false)
		end
		t.eq(s.tick, 0)
	end
	spec[id .. ": doing nothing earns the first prize, skill the better ones"] = function(t)
		for seed = 1, 12 do
			t.eq(tier(id, "idle", seed), 1)
		end
		local first, average, good = mean(id, "first try"), mean(id, "average"), mean(id, "good")
		t.ok(first >= 1 and first < 2.6, `first try {first}`)
		t.ok(average > first and average < 4, `average {average}`)
		t.ok(good > average and good >= 3.4, `good {good}`)
	end
	spec[id .. ": it ends within its time"] = function(t)
		for _, skill in { "idle", "average", "flawless" } do
			local _, s = tier(id, skill, 5)
			t.ok(s.tick <= Minigames.byId[id].seconds * 30)
		end
	end
end

spec["ant_race: a middling player has company, and Bolt is not the only one to race"] = function(t)
	local Logic = h:shared("Logic/Games/ant_race")
	local near, ticks, places = 0, 0, {}
	for seed = 1, 20 do
		local s = Logic.new(seed * 7919)
		local think = Gamers.new("ant_race", Logic, Gamers.skill("average"), seed)
		while not Logic.done(s) do
			Logic.step(s, think(s))
			local me = s.runners[1]
			ticks += 1
			for i = 3, #s.runners do -- all but Bolt
				if math.abs(s.runners[i].x - me.x) < 25 * Logic.STUD then
					near += 1
					break
				end
			end
		end
		local place = s.runners[1].place
		places[place] = (places[place] or 0) + 1
	end
	t.ok(near / ticks > 0.6, `somebody near in {near / ticks} of the race`)
	t.ok((places[2] or 0) + (places[3] or 0) + (places[4] or 0) >= 15, "in the middle of the field")
	local wins = 0
	for seed = 1, 20 do
		local _, s = tier("ant_race", "flawless", seed)
		wins += if s.runners[1].place == 1 then 1 else 0
	end
	t.ok(wins >= 14, `a flawless player won {wins} of 20`)
end

-- Tunnel Dash with one thing lying in the right column; she hops there once her middle is `past` units beyond it.
local function hopInto(cell, past)
	local Logic = h:shared("Logic/Games/tunnel_dash")
	local s = Logic.new(1)
	for _, row in s.rows do
		row.cells, row.worm = { "", "", "" }, 0
	end
	local row = s.rows[2]
	row.cells[3] = cell
	while s.depth < row.y + past do
		Logic.step(s, 0)
	end
	Logic.step(s, Logic.RIGHT)
	for _ = 1, 8 do
		Logic.step(s, 0)
	end
	return s
end
spec["tunnel_dash: a find is eaten with any part of her body, a rock hurts from the side too"] = function(t)
	for _, past in { -2000, 0, 1500 } do
		t.eq(hopInto("seed", past).seeds, 1, `a seed {past} behind her middle`)
		t.eq(hopInto("gem", past).gems, 1)
		t.eq(hopInto("rock", past).bumps, 1, `a rock {past} behind her middle`)
	end
	t.eq(hopInto("seed", 5000).seeds, 0, "all of her is past it")
	t.eq(hopInto("rock", 5000).bumps, 0)
end
spec["tunnel_dash: nobody has to squeeze between two rows"] = function(t)
	local Logic = h:shared("Logic/Games/tunnel_dash")
	for seed = 1, 12 do
		local s = Logic.new(seed * 7919)
		while not Logic.done(s) do
			s.lead = Logic.STUD * 20 -- the mole stays away
			Logic.step(s, 0)
		end
		local free = { [2] = true } -- columns she can be in at a row, turning only where nothing is beside her
		for i, row in s.rows do
			local before, now = s.rows[i - 1], {}
			for from in free do
				for to = math.max(1, from - 1), math.min(3, from + 1) do
					local open = row.cells[to] ~= "rock" and (row.worm == 0 or row.worm == to)
					local side = before
						and (before.cells[to] == "rock" or before.worm > 0 and before.worm ~= to)
					if open and (to == from or not side) then
						now[to] = true
					end
				end
			end
			-- rocks she broke on the way are gone, which only opens more
			t.ok(next(now), `seed {seed}: no way through row {i}`)
			free = now
		end
	end
end
return spec
