--!strict
-- Hourly quests: three short tasks that change on the hour, for everyone at the same moment. The hour picks the themes,
-- the colony's own size the amounts, and a theme that is out of reach for a colony makes way for the next one.
local Types = require(script.Parent.Parent.Types)

-- What a colony can do right now, worked out by HourlyService.
export type Stage = {
	income: number, -- Sugar an hour
	worth: number, -- Sugar for all goods it already has lying around; those are no work any more
	goods: number, -- units an hour
	waiting: number, -- units in foragers and granaries
	best: string?, -- its most precious material, when it makes several kinds
	bestGoods: number,
	bestWaiting: number,
	soldiers: number,
	room: number, -- places it may still capture
	learnable: boolean, -- an instinct it can pay for and finish within the hour
}
export type HourlyDef = {
	id: string,
	theme: string, -- never two of one theme
	metric: string, -- as in Bus.feat
	text: string, -- "%s" is the amount
	one: string?, -- the text when it is a single one
	icon: string,
	tone: string,
	amber: number,
	target: (Stage) -> number?, -- nil = not for this colony
}

local Hourly = {
	SECONDS = 3600,
	COUNT = 3,
	BONUS = 5, -- for all of them
	DUELS = 40, -- beaten soldiers of other players that count each hour, so two friends can't trade them for ever
	byId = {} :: { [string]: HourlyDef },
	list = {} :: { HourlyDef },
}

local QUARTER, LONG = 1 / 4, 1 / 6 -- of an hour's production

-- Two digits that matter, so the amounts read well.
local function neat(n: number): number
	local step = 10 ^ math.max(0, math.floor(math.log10(math.max(1, n))) - 1)
	return math.ceil(n / step) * step
end
Hourly.neat = neat

local list: { HourlyDef } = {
	{
		id = "earn",
		theme = "sell",
		metric = "earn",
		text = "Earn %s Sugar",
		icon = "sugar",
		tone = "leaf",
		amber = 4,
		target = function(s)
			return neat(math.max(300, s.income * QUARTER + s.worth))
		end,
	},
	{
		id = "gather",
		theme = "gather",
		metric = "collect",
		text = "Collect %s goods",
		icon = "stash",
		tone = "honey",
		amber = 3,
		target = function(s)
			return neat(math.max(80, s.goods * QUARTER + s.waiting))
		end,
	},
	{
		id = "gather_best",
		theme = "gather",
		metric = "collect", -- of the slot's `arg`
		text = "Collect %s ",
		icon = "stash",
		tone = "honey",
		amber = 3,
		target = function(s)
			return if s.best then neat(math.max(20, s.bestGoods * QUARTER + s.bestWaiting)) else nil
		end,
	},
	{
		id = "spend",
		theme = "spend",
		metric = "spend",
		text = "Spend %s Sugar",
		icon = "shop",
		tone = "dew",
		amber = 3,
		target = function(s)
			return neat(math.max(250, s.income * LONG))
		end,
	},
	{
		id = "fight",
		theme = "fight",
		metric = "kill",
		text = "Beat %s enemy soldiers",
		icon = "mandibles",
		tone = "berry",
		amber = 4,
		target = function(s)
			return if s.soldiers >= 4 then neat(math.clamp(s.soldiers * 1.5, 6, 60)) else nil
		end,
	},
	{
		id = "capture",
		theme = "land",
		metric = "capture",
		text = "Capture %s places",
		one = "Capture a place",
		icon = "flag",
		tone = "plum",
		amber = 5,
		target = function(s)
			if s.soldiers < 4 or s.room < 1 then
				return nil
			end
			return if s.soldiers >= 40 and s.room >= 3
				then 3
				elseif s.soldiers >= 15 and s.room >= 2 then 2
				else 1
		end,
	},
	{
		id = "learn",
		theme = "learn",
		metric = "research",
		text = "Learn an instinct",
		icon = "research",
		tone = "dew",
		amber = 4,
		target = function(s)
			return if s.learnable then 1 else nil
		end,
	},
}
for _, def in list do
	table.insert(Hourly.list, def)
	Hourly.byId[def.id] = def
end

function Hourly.hour(now: number): number
	return now // Hourly.SECONDS
end

-- This hour's quests for one colony, all at zero.
function Hourly.pick(hour: number, stage: Stage): { Types.HourlySlot }
	local order = table.clone(list)
	local random = Random.new(hour * 7919)
	for i = #order, 2, -1 do
		local j = random:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local slots: { Types.HourlySlot }, themes: { [string]: boolean } = {}, {}
	for _, def in order do
		local target = if themes[def.theme] then nil else def.target(stage)
		if target and #slots < Hourly.COUNT then
			themes[def.theme] = true
			table.insert(slots, {
				id = def.id,
				arg = if def.id == "gather_best" then stage.best else nil,
				target = target,
				progress = 0,
				claimed = false,
			})
		end
	end
	return slots
end

function Hourly.done(slot: Types.HourlySlot): boolean
	return slot.progress >= slot.target
end
function Hourly.allDone(slots: { Types.HourlySlot }): boolean
	for _, slot in slots do
		if not Hourly.done(slot) then
			return false
		end
	end
	return #slots > 0
end
return Hourly
