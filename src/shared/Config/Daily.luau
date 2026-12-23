--!strict
-- The seven-day reward calendar. Days are UTC. Missing a day costs nothing: the calendar waits, then repeats.
local Types = require(script.Parent.Parent.Types)
local Economy = require(script.Parent.Parent.Logic.Economy)

-- `minutes` of the colony's own income, but at least `least` Sugar, so the gift keeps its worth as the colony grows.
export type Day = { minutes: number?, least: number?, amber: number?, building: string? }
local Daily = {
	days = {
		{ minutes = 20, least = 1500 },
		{ building = "aphid_ranch" },
		{ amber = 20 },
		{ minutes = 60, least = 12000 },
		{ building = "mud_kiln" },
		{ amber = 45 },
		{ building = "honeypot_vault" },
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
function Daily.sugar(day: Day, data: Types.PlayerState, prices: { [string]: number }): number
	if not day.minutes then
		return 0
	end
	return math.floor(math.max(day.least or 0, Economy.hourly(data, prices) / 60 * day.minutes))
end
return Daily
