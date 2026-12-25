-- lune run tools/prestige [prestiges] [seed]   How long each prestige takes a sensible player who plays four hours a day.
-- Read it after changing Config/Prestige, prices or rates. Aim: two to three days for the first, then about as long or a
-- little longer each time.
local process = require("@lune/process")
local Bot = require("../tests/support/bot")

local WANTED = tonumber(process.args[1]) or 4
local DAYS = 25
-- Four hours a day: two in the afternoon, two in the evening
local visits = {}
for day = 0, DAYS - 1 do
	table.insert(visits, { day * 24, day * 24 + 2 })
	table.insert(visits, { day * 24 + 4, day * 24 + 6 })
end

local function sugar(n)
	return string.format("%.3g", n)
end
local hours = 0 -- played before this visit
local seen, since, level, noted = 0, 0, 0, 0
print("prestige   after hours played   in all   Sugar earned")
local ok, problem = pcall(Bot.play, {
	fresh = true,
	seed = tonumber(process.args[2]) or 1,
	hours = DAYS * 24,
	visits = visits,
	marks = {},
	onStep = function(h, p, colony, visit)
		if visit < seen then
			hours += seen
		end
		seen = visit
		local played = (hours + visit) / 3600
		local Prestige = h:shared("Logic/Prestige")
		colony.data.settings.tutorial = 100
		local earned = Prestige.earned(colony.data)
		if played >= noted then
			noted = math.floor(played) + 1
			print(
				string.format(
					"      %5.1f h  %s earned, %s in the purse",
					played - since,
					sugar(earned),
					sugar(colony.data.sugar)
				)
			)
		end
		if Prestige.ready(colony.data) then
			local best = h:shared("Logic/Permanent").choices(colony.data)[1]
			assert(h:request(p, "Prestige", if best then best.id else nil))
			h:advance(1)
			level += 1
			print(string.format("%5d %14.1f h %16.1f h   %s", level, played - since, played, sugar(earned)))
			since = played
			if level == WANTED then
				error("done", 0)
			end
		end
	end,
})
if not ok and problem ~= "done" then
	error(problem, 0)
end
