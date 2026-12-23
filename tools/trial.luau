-- lune run tools/trial [runs]   How far scripted players of six skills get in "Last Ant Standing", and what it pays.
-- Choosing upgrades takes a person some four seconds a wave, which is added to the minutes.
-- Aim: a first try lasts 1.5 to 3 minutes, a good player 5 to 7, and hardly anybody more than about 8.
local process = require("@lune/process")
local Harness = require("../tests/harness")
local Contender = require("../tests/support/contender")

local RUNS = tonumber(process.args[1]) or 12
local h = Harness.new({})
local Trial, Config = h:shared("Logic/Trial"), h:shared("Config/Trial")

local function spread(list, digits)
	table.sort(list)
	local sum = 0
	for _, v in list do
		sum += v
	end
	local f = `%.{digits}f`
	return string.format(
		`{f} ({f} to {f})`,
		sum / #list,
		list[math.ceil(#list * 0.1)],
		list[math.ceil(#list * 0.9)]
	)
end

print(string.format("%-14s %-20s %-18s %-24s %-16s", "player", "minutes", "wave", "score", "Amber"))
for _, skill in Contender.SKILLS do
	local minutes, waves, scores, amber = {}, {}, {}, {}
	local by, crowd = {}, 0
	local function listen(what, _x, _z, _id, kind, amount)
		if what == "hurt" then
			by[kind] = (by[kind] or 0) + amount
		end
	end
	for seed = 1, RUNS do
		local s = Contender.play(Trial, Config, skill, seed * 101, listen)
		table.insert(minutes, s.tick / Config.TICKS / 60 + s.wave * 4 / 60)
		table.insert(waves, s.wave)
		table.insert(scores, s.score)
		table.insert(amber, Config.amber(s.score))
		crowd = math.max(crowd, #s.foes)
	end
	print(
		string.format(
			"%-14s %-20s %-18s %-24s %-16s",
			skill.name,
			spread(minutes, 1),
			spread(waves, 0),
			spread(scores, 0),
			spread(amber, 0)
		)
	)
	local parts = {}
	for kind, n in by do
		table.insert(parts, `{kind} {math.round(n / RUNS)}`)
	end
	table.sort(parts)
	print("    hurt by " .. table.concat(parts, ", ") .. `; {crowd} enemies at the end`)
end
