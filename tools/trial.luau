-- lune run tools/trial [runs]           How far armies of several ages get in "Last Ant Standing", by skill.
-- lune run tools/trial [runs] queens    The same for every queen, with one mid game army.
-- Choosing upgrades takes a person some four seconds a wave, which is added to the minutes.
-- Aim for average skill: first queen wave 3 to 5, mid game 8 to 12, late 15 to 20, the best armies 25 and more; every
-- doubling of strength is good for about two waves, skill for a few, and no run takes much more than ten minutes.
local process = require("@lune/process")
local Harness = require("../tests/harness")
local Contender = require("../tests/support/contender")

local RUNS = tonumber(process.args[1]) or 8
local h = Harness.new({})
local Trial, Config = h:shared("Logic/Trial"), h:shared("Config/Trial")

local function mean(list)
	local sum = 0
	for _, v in list do
		sum += v
	end
	return sum / #list
end

local function runs(entry, skill)
	local waves, minutes, amber, scores = {}, {}, {}, {}
	for seed = 1, RUNS do
		local s = Contender.play(Trial, Config, Contender.skill(skill), seed * 101, entry)
		table.insert(waves, s.wave)
		table.insert(minutes, s.tick / Config.TICKS / 60 + (s.wave - entry.start + 1) * 4 / 60)
		table.insert(amber, Config.amber(s.wave, s.entry.start))
		table.insert(scores, s.score)
	end
	table.sort(waves)
	return string.format(
		"wave %4.1f (%d-%d)  %4.1f min  %3d Amber  score %d",
		mean(waves),
		waves[1],
		waves[#waves],
		mean(minutes),
		mean(amber),
		mean(scores)
	)
end

if process.args[2] == "queens" then
	for _, queen in h:shared("Config/Queens").list do
		local entry = Contender.entry(h, Contender.ARMIES[4], queen.id)
		print(string.format("%-10s %-10s %s", queen.id, queen.rarity, runs(entry, "average")))
	end
else
	for _, army in Contender.ARMIES do
		local entry = Contender.entry(h, army)
		print(`{army[1]}: strength {army[2]}, {#entry.ants} ants, from wave {entry.start}`)
		for _, skill in { "stands still", "first try", "average", "expert" } do
			print(string.format("  %-13s %s", skill, runs(entry, skill)))
		end
	end
end
