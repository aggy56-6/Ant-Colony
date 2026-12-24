-- lune run tools/games [runs] [id]     What scripted players of several skills score in the minigames of Logic/Games.
-- Aim: idle and a first try get prize 1 or 2, average 3, good 4, and only a flawless run 5.
local process = require("@lune/process")
local Harness = require("../tests/harness")
local Gamers = require("../tests/support/gamers")

local RUNS = tonumber(process.args[1]) or 30
local h = Harness.new({})
local Minigames = h:shared("Config/Minigames")
for _, id in { "ant_race", "leaf_catch", "tunnel_dash" } do
	if process.args[2] and process.args[2] ~= id then
		continue
	end
	local Logic, game = h:shared("Logic/Games/" .. id), Minigames.byId[id]
	print(id, table.concat(game.tiers, " "))
	for _, skill in Gamers.SKILLS do
		local places = { 0, 0, 0, 0, 0 }
		local scores, tiers, seconds, heard = {}, { 0, 0, 0, 0, 0 }, 0, {}
		for seed = 1, RUNS do
			local s = Gamers.play(id, Logic, skill, seed * 7919, function(what, who)
				if who == 1 or id ~= "ant_race" then
					heard[what] = (heard[what] or 0) + 1 / RUNS
				end
			end)
			local score = Logic.score(s)
			table.insert(scores, score)
			if s.runners then
				places[s.runners[1].place] += 1
			end
			tiers[Minigames.tier(game, score)] += 1
			seconds += s.tick / Minigames.TICKS / RUNS
		end
		table.sort(scores)
		local events = {}
		for what, count in heard do
			table.insert(events, string.format("%s %.1f", what, count))
		end
		table.sort(events)
		print(
			string.format(
				"  %-10s %5d - %5d - %5d  prizes %-14s %4.1f s  %s",
				skill.name,
				scores[1],
				scores[math.ceil(RUNS / 2)],
				scores[RUNS],
				table.concat(tiers, " "),
				seconds,
				table.concat(events, ", ")
					.. (if places[1] + places[5] > 0 then ", places " .. table.concat(places, " ") else "")
			)
		)
	end
end
