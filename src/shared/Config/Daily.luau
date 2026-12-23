--!strict
-- The seven-day reward calendar. Days are UTC. Missing a day costs nothing: the calendar waits, then repeats.
local Types = require(script.Parent.Parent.Types)
local Economy = require(script.Parent.Parent.Logic.Economy)

-- `minutes` of the colony's own income, but at least `least` Sugar, so the gift keeps its worth as the colony grows.
-- `star` marks the days worth coming back for: nobody sells what they hold, the calendar shows them big from the first
-- day on, and the words say why one wants it. Both grow with the colony (the spider's strength, a share of every
-- forager's output) and add up, so another one is as welcome in the tenth week as in the first.
export type Day = { minutes: number?, least: number?, amber: number?, building: string?, star: string? }
local Daily = {
	days = {
		{ minutes = 20, least = 1500 },
		{ building = "peacock_stage", star = "A giant champion. Always stronger than your best soldier!" },
		{ amber = 20 },
		{ building = "rainbow_falls", star = "All your foragers work faster, for ever!" },
		{ building = "mud_kiln" },
		{ amber = 45 },
		{ building = "golden_vault", amber = 50, minutes = 120, least = 40000 },
	} :: { Day },
}

function Daily.today(now: number): number
	return now // 86400
end
-- Which day of the calendar is next, 1 to 7.
function Daily.next(data: Types.Profile): number
	return data.daily.claimed % #Daily.days + 1
end
function Daily.ready(data: Types.Profile, now: number): boolean
	return Daily.today(now) > data.daily.day
end
-- The next star of the calendar, and in how many days it can be claimed (0 = right now).
function Daily.nextStar(data: Types.Profile, now: number): (number, number)
	local first, wait = Daily.next(data), if Daily.ready(data, now) then 0 else 1
	for ahead = 0, #Daily.days - 1 do
		local index = (first - 1 + ahead) % #Daily.days + 1
		if Daily.days[index].star then
			return index, ahead + wait
		end
	end
	error("the calendar has no star")
end
function Daily.sugar(day: Day, data: Types.PlayerState, prices: { [string]: number }): number
	if not day.minutes then
		return 0
	end
	return math.floor(math.max(day.least or 0, Economy.hourly(data, prices) / 60 * day.minutes))
end
return Daily
