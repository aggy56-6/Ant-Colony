-- Scripted players of "Last Ant Standing" (Logic/Trial). They see only what is on the screen, think a few times a second
-- and miss things; how often is their skill. For tools/trial, tools/amber and the specs.
local Contender = {}

-- think: ticks between two decisions; see: how much of the danger is noticed; slip: how often a hand goes the wrong way;
-- dash: how often a dash is used when it would help; choose: how good the picks are, 0 = any card
Contender.SKILLS = {
	{ name = "stands still", idle = true, choose = 0 },
	{ name = "first try", think = 15, see = 0.45, slip = 0.25, dash = 0.08, choose = 0 },
	{ name = "beginner", think = 11, see = 0.62, slip = 0.15, dash = 0.2, choose = 0.3 },
	{ name = "average", think = 8, see = 0.8, slip = 0.08, dash = 0.4, choose = 0.5 },
	{ name = "good", think = 5, see = 0.93, slip = 0.03, dash = 0.75, choose = 0.8 },
	{ name = "expert", think = 3, see = 1, slip = 0, dash = 1, choose = 1 },
}
local TASTE = {
	jaws = 10,
	wide = 9,
	haste = 9,
	acid = 7,
	moon = 7,
	shell = 6,
	hunger = 6,
	strike = 5,
	feet = 5,
	meal = 5,
	reach = 4,
	dash = 4,
	thorns = 3,
	crumbs = 3,
	drill = 10,
	plates = 8,
	brood = 6,
	voice = 7,
	royal = 7,
}
-- Armies as tools/war measures them: name, UnitService.strength, soldiers
Contender.ARMIES = {
	{ "tutorial", 152, { soldier = 1, worker_guard = 2 } },
	{ "first hour", 632, { soldier = 2, worker_guard = 2, spitter = 2, ground_beetle = 1 } },
	{ "evening", 3048, { bullet_ant = 4, ladybird = 2, ground_beetle = 2, spitter = 4, soldier = 4 } },
	{ "mid", 9565, { venom_adept = 8, bombardier = 2, wasp = 3, cricket = 6, weevil = 3 } },
	{ "late", 37702, { stag_beetle = 5, firefly = 8, velvet_ant = 5, hornet = 3, medic = 2, antlion = 2 } },
	{
		"end",
		258298,
		{
			hercules = 8,
			emperor_moth = 8,
			mantis = 6,
			scorpion = 4,
			tarantula = 6,
			banner_major = 1,
			lacewing = 2,
		},
	},
	{ "best", 710290, { centipede = 17, hercules = 18 } },
}
function Contender.entry(h, army, queen)
	local Units = h:shared("Config/Units")
	local squads = {}
	for unit, count in army[3] do
		local def = Units.byId[unit]
		table.insert(squads, { unit = unit, count = count, hp = def.hp, damage = def.damage })
	end
	return h:shared("Logic/Trial").entry(queen or "nettle", army[2], squads)
end

function Contender.skill(name)
	for _, skill in Contender.SKILLS do
		if skill.name == name then
			return skill
		end
	end
	error("no skill " .. name)
end

-- Returns a function that gives the next input for a state.
function Contender.new(Trial, Config, skill, seed)
	local dice = seed % 2147483646 + 1
	local function roll()
		dice = dice * 48271 % 2147483647
		return dice / 2147483647
	end
	local wait, held = 0, 0
	local size = Config.hero.size

	local function danger(s, direction, blind)
		local hero = s.hero
		local dx, dz = Trial.direction(direction)
		local total = 0
		for _, ahead in { 7, 16 } do
			local x, z = hero.x + dx * hero.speed * ahead, hero.z + dz * hero.speed * ahead
			local out = math.sqrt(x * x + z * z)
			if out > 50 then
				total += (out - 50) * 0.3
			end
			for i, foe in s.foes do
				if blind[i] then
					continue
				end
				local def = Config.foes[foe.kind]
				local fx, fz = foe.x - x, foe.z - z
				local far = math.sqrt(fx * fx + fz * fz) - def.size - size
				if foe.move == "burst" and foe.mood == "aim" then
					total += math.max(0, Config.burster.blast + 2 - far) * 2
				elseif foe.kind == "brute" and (foe.mood == "aim" or foe.mood == "act") then
					local along = -(fx * foe.fx + fz * foe.fz)
					local aside = math.abs(fx * foe.fz - fz * foe.fx)
					if along > -2 and along < 42 then
						total += math.max(0, 6 - aside) * 2.5
					end
				elseif foe.kind == "nipper" then
					total += math.max(0, 2.4 - far) * (if foe.mood == "aim" then 2.4 else 0.8)
				elseif foe.kind == "burster" then
					total += math.max(0, 6 - far) * 0.8
				elseif foe.mood ~= "rise" then
					total += math.max(0, 3 - far) * 0.5
				end
			end
		end
		for _, shot in s.shots do
			if not blind[shot.id % 60 + 1] then
				-- how close it comes within the next second
				local px, pz = shot.x - hero.x, shot.z - hero.z
				local vx, vz = shot.vx - dx * hero.speed, shot.vz - dz * hero.speed
				local t = math.clamp(-(px * vx + pz * vz) / math.max(0.0001, vx * vx + vz * vz), 0, 26)
				local gx, gz = px + vx * t, pz + vz * t
				total += math.max(0, 4 - math.sqrt(gx * gx + gz * gz)) * 5 * (1 - t / 40)
			end
		end
		-- something to bite
		local near = math.huge
		local x, z = hero.x + dx * hero.speed * 10, hero.z + dz * hero.speed * 10
		for _, foe in s.foes do
			if foe.mood ~= "rise" then
				local fx, fz = foe.x - x, foe.z - z
				near = math.min(near, math.sqrt(fx * fx + fz * fz) - Config.foes[foe.kind].size)
			end
		end
		if near < math.huge then
			total += math.max(0, near - hero.reach) * 0.3
		end
		for _, crumb in s.crumbs do
			local gx, gz = crumb.x - x, crumb.z - z
			if hero.hp < hero.most then
				total -= math.max(0, 12 - math.sqrt(gx * gx + gz * gz)) * 0.15
			end
		end
		return total + (if direction == 0 then 0.15 else 0)
	end

	return function(s)
		if s.phase == "choose" then
			wait = 0
			local best, value = 1, -1
			for i, id in s.offer do
				local v = (TASTE[id] or 0) * skill.choose + roll() * 10 * (1 - skill.choose)
				if v > value then
					best, value = i, v
				end
			end
			return Trial.PICK + best
		elseif skill.idle then
			return 0
		end
		wait -= 1
		if wait > 0 then
			return held
		end
		wait = skill.think + math.floor(roll() * 3)
		if roll() < skill.slip then
			held = math.floor(roll() * 33)
			return held
		end
		local blind = {}
		for i = 1, 60 do
			blind[i] = roll() > skill.see
		end
		local best, least = 0, danger(s, 0, blind)
		for direction = 1, 32, 2 do
			local d = danger(s, direction, blind)
			if d < least then
				best, least = direction, d
			end
		end
		held = best
		-- through a ring, or out of a corner
		local hero = s.hero
		local tight = least > 6
		for _, ring in s.rings do
			local gx, gz = hero.x - ring.x, hero.z - ring.z
			local gap = math.sqrt(gx * gx + gz * gz) - ring.radius
			if gap > 0 and gap < 5 and not ring.hit then
				tight = true
				best = Trial.input(-gx, -gz, false) % Trial.DASH
				held = best
			end
		end
		local close = 0
		for _, foe in s.foes do
			local gx, gz = foe.x - hero.x, foe.z - hero.z
			close += if foe.mood ~= "rise" and gx * gx + gz * gz < 14 * 14
				then (if foe.kind == "matriarch" then 4 else 1)
				else 0
		end
		if s.tick >= hero.castAt and close >= 4 and roll() < skill.dash + 0.15 then
			return held + Trial.CAST
		end
		if tight and best > 0 and roll() < skill.dash and s.tick >= hero.dashAt then
			return best + Trial.DASH
		end
		return held
	end
end

-- Plays a run to its end. Returns the state.
function Contender.play(Trial, Config, skill, seed, entry, listen, most)
	local s = Trial.new(seed, entry)
	local nextInput = Contender.new(Trial, Config, skill, seed * 7 + 3)
	while s.phase ~= "over" and s.tick < (most or math.huge) do
		assert(Trial.step(s, nextInput(s), listen), "refused an input")
	end
	return s
end
return Contender
