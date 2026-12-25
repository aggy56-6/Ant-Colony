--!strict
-- The rules of prestige, read by both sides: how far it is, what it gives and which buildings come along. Numbers are in
-- Config/Prestige.
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Config = require(Shared.Config.Prestige)
local Eggs = require(Shared.Config.Eggs)
local Daily = require(Shared.Config.Daily)
local Game = require(Shared.Config.Game)
local Quests = require(Shared.Config.Quests)
local Rarity = require(Shared.Config.Rarity)
local Recipes = require(Shared.Config.Recipes)
local Shop = require(Shared.Config.Shop)
local Format = require(Shared.Util.Format)

local TUTORIAL_DONE = 100

local Prestige = {}

---------------------------------------------------------------- the way there

function Prestige.need(level: number): number
	local needs = Config.NEEDS
	return needs[level + 1] or needs[#needs] * Config.GROWTH ^ (level + 1 - #needs)
end

-- Sugar from sales since the last one. What was bought or given does not count.
function Prestige.earned(data: Types.Profile): number
	return math.max(0, (data.stats.earn or 0) - data.prestige.earned)
end

function Prestige.share(data: Types.Profile): number
	return math.min(1, Prestige.earned(data) / Prestige.need(data.prestige.level))
end

function Prestige.ready(data: Types.Profile): boolean
	return Prestige.share(data) >= 1 and (tonumber(data.settings.tutorial) or 0) >= TUTORIAL_DONE
end

-- Close enough to be worth a place on the screen.
function Prestige.near(data: Types.Profile): boolean
	return Prestige.share(data) >= Config.SHOW and (tonumber(data.settings.tutorial) or 0) >= TUTORIAL_DONE
end

---------------------------------------------------------------- what it gives

local function grown(row: { each: number, most: number }, level: number): number
	return math.min(row.most, row.each ^ level)
end
local function added(row: { each: number, most: number }, level: number): number
	return row.each * math.min(row.most, level)
end

function Prestige.startSugar(level: number): number
	return if level == 0
		then Game.START_SUGAR
		else math.min(Config.SUGAR.most, Config.SUGAR.first * Config.SUGAR.each ^ (level - 1))
end

function Prestige.modifiers(level: number): { Types.Modifier }
	if level < 1 then
		return {}
	end
	return {
		{ stat = "shop.luck", op = "mult", value = grown(Config.SHOP_LUCK, level) },
		{ stat = "queen.luck", op = "mult", value = grown(Config.QUEEN_LUCK, level) },
		{ stat = "income", op = "mult", value = 1 + added(Config.INCOME, level) },
		{ stat = "build.speed", op = "mult", value = 1 + added(Config.DIGGING, level) },
		{ stat = "workers.bonus", op = "add", value = added(Config.WORKERS, level) },
	}
end

export type Perk = { icon: string, name: string, value: string }
local function times(value: number): string
	return "x" .. (string.format("%.2f", value):gsub("%.?0+$", ""))
end
-- The same in words, for the screen.
function Prestige.perks(level: number): { Perk }
	return {
		{ icon = "sugar", name = "Sale income", value = times(1 + added(Config.INCOME, level)) },
		{ icon = "shop", name = "Shop luck", value = times(grown(Config.SHOP_LUCK, level)) },
		{ icon = "queens", name = "Queen luck", value = times(grown(Config.QUEEN_LUCK, level)) },
		{ icon = "shovel", name = "Dig speed", value = times(1 + added(Config.DIGGING, level)) },
		{ icon = "worker", name = "Free workers", value = `+{added(Config.WORKERS, level)}` },
		{ icon = "sell", name = "Starting Sugar", value = Format.short(Prestige.startSugar(level)) },
	}
end

-- The rewards of one level in words, for the screens.
export type Prize = { kind: "building" | "egg", id: string, count: number, name: string, text: string }
function Prestige.prizes(level: number): { Prize }
	local out: { Prize } = {}
	local reward = Config.ROADMAP[level]
	if not reward then
		return out
	end
	for id, count in reward.eggs or {} :: { [string]: number } do
		local egg = Eggs.byId[id]
		table.insert(out, {
			kind = "egg",
			id = id,
			count = count,
			name = egg.name,
			text = `Hatch a queen: {egg.least} or better for sure!`,
		})
	end
	for id, count in reward.buildings or {} :: { [string]: number } do
		local def = Buildings.byId[id]
		if def then
			table.insert(out, { kind = "building", id = id, count = count, name = def.name, text = def.desc })
		end
	end
	return out
end

---------------------------------------------------------------- which buildings come along

local crafted: { [string]: boolean } = {}
for _, recipe in Recipes.list do
	crafted[recipe.gives] = true
end

-- Never sold for Sugar and never made: from the Night Market, the calendar or a lesson. Every copy stays.
function Prestige.always(def: Types.BuildingDef): boolean
	return def.amber ~= nil or def.keep == true or not (def.shop or crafted[def.id])
end

local function owned(data: Types.Profile): { [string]: number }
	local out = table.clone(data.inventory)
	for _, b in data.buildings do
		out[b.id] = (out[b.id] or 0) + 1
	end
	return out
end

-- Everything that waits in the Stash after a prestige, besides what everyone begins with.
function Prestige.stays(data: Types.Profile): { [string]: number }
	local out: { [string]: number } = {}
	for id, count in owned(data) do
		local def = Buildings.byId[id]
		local n = if not def
			then 0
			elseif Prestige.always(def) then count
			else math.min(count, data.kept[id] or 0)
		if n > 0 then
			out[id] = n
		end
	end
	return out
end

-- Where a building came from was not written down before `kept`. Gifts can be worked out exactly, and nothing was sold for
-- Robux in those days.
function Prestige.fromOldSave(saved: Types.Profile): { [string]: number }
	local have = owned(saved)
	local kept: { [string]: number } = {}
	local function keep(id: string, count: number)
		local def = Buildings.byId[id]
		if def and not Prestige.always(def) then
			local n = math.min(have[id] or 0, (kept[id] or 0) + count)
			if n > 0 then
				kept[id] = n
			end
		end
	end
	if saved.claims.welcome then
		for id, count in Shop.welcomeGift.buildings :: { [string]: number } do
			keep(id, count)
		end
	end
	for i, day in Daily.days do
		if day.building then
			keep(day.building, math.max(0, (saved.daily.claimed - i) // #Daily.days + 1))
		end
	end
	for i, tier in Quests.tiers do
		if tier.building then
			keep(tier.building, math.max(0, (saved.quests.tierClaimed - i) // #Quests.tiers + 1))
		end
	end
	return kept
end

-- `kept` used to be guessed for older saves: some of the dearest buildings bought with Sugar became permanent. Of Mythic
-- and rarer ones from the shop only the pick of each prestige can be right, the most valuable first; what a calendar gives
-- is known. Returns the ids whose number went down.
function Prestige.unguess(kept: { [string]: number }, level: number): { string }
	local gifts: { [string]: boolean } = {}
	for _, list in { Daily.days, Quests.tiers } :: { { any } } do
		for _, prize in list do
			if prize.building then
				gifts[prize.building] = true
			end
		end
	end
	local from = table.find(Rarity.order, "Mythic") :: number
	local doubtful: { string } = {}
	for id in kept do
		local def = Buildings.byId[id]
		if
			def
			and not gifts[id]
			and not Prestige.always(def)
			and (table.find(Rarity.order, def.rarity) or 0) >= from
		then
			table.insert(doubtful, id)
		end
	end
	table.sort(doubtful, function(a, b)
		local x, y = Buildings.byId[a].cost, Buildings.byId[b].cost
		return if x == y then a < b else x > y
	end)
	local picks, changed = level, {}
	for _, id in doubtful do
		local stay = math.min(kept[id], picks)
		picks -= stay
		if stay < kept[id] then
			kept[id] = (if stay > 0 then stay else nil) :: any
			table.insert(changed, id)
		end
	end
	return changed
end
return Prestige
