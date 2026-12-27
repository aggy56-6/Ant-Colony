-- The first hour of a sensible player. `lune run tools/pacing` shows whole days.
local Bot = require("../support/bot")

return {
	["a greedy player meets the pacing targets"] = function(t)
		local log = Bot.play({ seed = 3, hours = 1.01, marks = { 10, 60 } })
		local early, longest, last = 0, 0, 0
		for _, b in log.buys do
			if b.played <= 600 then
				early += 1
				longest = math.max(longest, b.played - last)
				last = b.played
			end
		end
		local rare, epic = log.reach.Rare or math.huge, log.reach.Epic or math.huge
		print(
			string.format(
				"  bot: %d purchases in 10 min; a forager for 3 minutes' income: Rare %.0f min, Epic %.0f min; %.0f/s after an hour",
				early,
				rare,
				epic,
				log.marks[60].rate
			)
		)
		t.ok(log.buys[1].played < 10, "first purchase within seconds")
		t.ok(early >= 20, "a purchase about every 30 s early on")
		t.ok(longest <= 90, "never a long wait early on")
		t.ok(rare > 7 and rare < 20, "Rare around 10-18 minutes: a visit is 30 to 40")
		t.ok(epic > 20 and epic < 50, "Epic within a long visit")
		-- luck with the shop makes one player four times as rich as another by then
		local rates = log.marks[60].rate
		for seed = 4, 5 do
			rates += Bot.play({ seed = seed, hours = 1.01, marks = { 60 } }).marks[60].rate
		end
		t.ok(rates / 3 * 300 > 2e6, "the better Epics in sight after an hour")
	end,
}
