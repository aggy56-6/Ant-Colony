--!strict
-- The seven-day reward calendar. Days are UTC. Missing a day costs nothing: the calendar waits, then repeats.
local Types = require(script.Parent.Parent.Types)
local Economy = require(script.Parent.Parent.Logic.Economy)
local Buildings = require(script.Parent.Buildings)

-- `minutes` of the colony's own income, but at least `least` Sugar, so the gift keeps its worth as the colony grows.
-- `star` marks the days worth coming back for: nobody sells what they hold, the calendar shows them big from the first
-- day on, and the words say why one wants it. Both grow with the colony (the spider's strength, a share of every
-- forager's output) and add up to the building's limit: a set to collect. Whoever has the set gets `full` Amber instead.
export type Day = {
	minutes: number?,
	least: number?,
	amber: number?,
	building: string?,
	star: string?,
	full: number?,
}
local Daily = {
	days = {
		{ minutes = 20, least = 1500 },
		{
			building = "peacock_stage",
			star = "A giant champion. Always stronger than your best soldier!",
			full = 60,
		},
		{ amber = 20 },
		{ building = "rainbow_falls", star = "All your foragers work faster, for ever!", full = 80 },
		{ minutes = 60, least = 20000 },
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
-- How many of a star day's building the colony has, placed or in the Stash, and how many make the set.
function Daily.set(day: Day, data: Types.Profile): (number, number)
	local def = Buildings.get(day.building :: string)
	local most = def.limit :: number
	return most - Economy.room(data, def), most
end
-- The Amber a star day pays in place of its building; nil while there is room for another one.
function Daily.instead(day: Day, data: Types.Profile): number?
	if not day.star then
		return nil
	end
	local have, most = Daily.set(day, data)
	return if have >= most then day.full else nil
end
function Daily.sugar(day: Day, data: Types.PlayerState, prices: { [string]: number }): number
	if not day.minutes then
		return 0
	end
	return math.floor(math.max(day.least or 0, Economy.hourly(data, prices) / 60 * day.minutes))
end
return Daily
