-- Last Ant Standing as pure rules: the same everywhere, complete, and further with a stronger army.
local Harness = require("../harness")
local Contender = require("../support/contender")

local h = Harness.new({})
local Trial, Config = h:shared("Logic/Trial"), h:shared("Config/Trial")
local Queens = h:shared("Config/Queens")

local function copy(value)
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = copy(v)
	end
	return out
end

local function mean(army, skill, runs)
	local sum = 0
	local entry = Contender.entry(h, army)
	for seed = 1, runs do
		sum += Contender.play(Trial, Config, Contender.skill(skill), seed * 101, entry).wave
	end
	return sum / runs
end

return {
	["The same seed, army and inputs give the same fight, also from a copy of its middle"] = function(t)
		for i, queen in Queens.list do
			local entry = Contender.entry(h, Contender.ARMIES[2 + i % 5], queen.id)
			local think = Contender.new(Trial, Config, Contender.skill("good"), 4)
			local a, b = Trial.new(77, entry), Trial.new(77, copy(entry))
			local casts = 0
			for n = 1, 1500 do
				if a.phase == "over" then
					break
				end
				local input = think(a)
				Trial.step(a, input, function(what)
					casts += if what == "cast" then 1 else 0
				end)
				Trial.step(b, input)
				if n == 400 then
					b = copy(b) -- as sent to a device that went wrong
				end
				if n % 50 == 0 then
					assert(Trial.mark(a) == Trial.mark(b), `{queen.id} differs after {n}`)
				end
			end
			t.ok(casts > 0, `{queen.id} never used her ability`)
			t.eq(Trial.mark(a), Trial.mark(b))
		end
	end,

	["No matriarch or brute stands on the queen"] = function(t)
		local s = Trial.new(5, Contender.entry(h, Contender.ARMIES[5], "ember"))
		local think = Contender.new(Trial, Config, Contender.skill("average"), 8)
		local hero, covered, seen = s.hero, 0, 0
		while s.phase ~= "over" and s.tick < 9000 do
			Trial.step(s, think(s))
			hero = s.hero
			for _, foe in s.foes do
				if
					(foe.kind == "matriarch" or foe.kind == "brute")
					and foe.mood ~= "rise"
					and foe.mood ~= "act"
				then
					seen += 1
					local far = math.sqrt((foe.x - hero.x) ^ 2 + (foe.z - hero.z) ^ 2)
					covered += if far < Config.foes[foe.kind].size * 0.8 then 1 else 0
				end
			end
		end
		t.ok(seen > 500)
		t.ok(covered / seen < 0.01, `{covered} of {seen}`) -- the moments after a dash or a charge
	end,

	["Every queen has an ability of her own, and everything has its picture"] = function(t)
		local Icons = Harness.new({})
		local p = Icons:join("P", 1)
		local env = Icons:env("client", p)
		local Has = Icons:find("StarterPlayer/StarterPlayerScripts/Client/UI/Icons", env).has
		local names = {}
		for _, queen in Queens.list do
			local ability = t.ok(Config.abilities[queen.id], `{queen.name} can do nothing`)
			t.ok(#ability.name <= 16 and #ability.text <= 84, `{queen.name}: too long`)
			t.eq(names[ability.name], nil)
			names[ability.name] = true
			t.ok(Has(ability.icon), ability.icon)
			t.ok(ability.rest > 0 and #ability.parts > 0)
		end
		for _, upgrade in Config.upgrades do
			t.ok(Has(upgrade.icon), upgrade.icon)
		end
	end,

	["Pay rises with every few waves and has an end"] = function(t)
		local before = 0
		for wave = 1, 60 do
			local amber = Config.amber(wave, 1)
			t.ok(amber >= before)
			before = amber
		end
		t.eq(before, 100)
	end,

	["Waves given to a strong army pay once it has fought"] = function(t)
		t.eq(Config.amber(14, 14), Config.amber(1, 1), "just stood there")
		t.ok(Config.amber(16, 14) < Config.amber(16, 1))
		t.eq(Config.amber(20, 14), Config.amber(20, 1), "all of it after a few")
	end,

	["An army becomes at most fourteen ants, a stronger one stronger ones"] = function(t)
		local before = 0
		for _, army in Contender.ARMIES do
			local entry = Contender.entry(h, army)
			local count, sum = 0, 0
			for _, n in army[3] do
				count += n
			end
			t.eq(#entry.ants, math.min(14, count))
			for _, ant in entry.ants do
				sum += ant.hp
			end
			t.ok(sum > before or army[1] == "first hour", army[1])
			before = sum
		end
		local alone = Trial.entry("nettle", 0, {})
		t.eq(#alone.ants, 0)
		t.eq(alone.start, 1)
	end,

	["The army decides the stage, skill a few waves"] = function(t)
		local first, mid = mean(Contender.ARMIES[2], "average", 3), mean(Contender.ARMIES[4], "average", 3)
		local late, best = mean(Contender.ARMIES[5], "average", 3), mean(Contender.ARMIES[7], "average", 3)
		t.ok(first >= 3 and first <= 6, `first queen: wave {first}`)
		t.ok(mid >= 9 and mid <= 14, `mid game: wave {mid}`)
		t.ok(late >= 14 and late <= 19, `late game: wave {late}`)
		t.ok(best >= 22, `best army: wave {best}`)
	end,
}
