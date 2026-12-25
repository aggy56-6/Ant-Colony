--!strict
-- The rules of the Queen's Court, read by both sides: what the screen says about chances and prices is what the server
-- does. Numbers are in Config/Queens.
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local Queens = require(Shared.Config.Queens)
local Rarity = require(Shared.Config.Rarity)

type Def = Types.QueenDef
type Owned = { [string]: number }

local Court = {}

local RANK: { [string]: number } = {}
for i, rarity in Rarity.order do
	RANK[rarity] = i
end

-- The rarity the next guest has at least, after `rolls` invites; nil when anybody may come.
function Court.sure(rolls: number): Types.Rarity?
	for i = #Queens.favour, 1, -1 do
		local step = Queens.favour[i]
		if (rolls + 1) % step.every == 0 then
			return step.rarity
		end
	end
	return nil
end

-- Invites until the one that brings this step's rarity, that one included.
function Court.left(rolls: number, every: number): number
	return every - rolls % every
end

-- `fresh` = queens who are not here yet come first
local function draw(least: number, luck: number, owned: Owned, fresh: boolean): { [string]: number }
	local total = 0
	local weights: { [string]: number } = {}
	for rarity, percent in Queens.chance do
		if RANK[rarity] >= least then
			weights[rarity] = percent * (if rarity == "Common" then 1 else luck)
			total += weights[rarity]
		end
	end
	local out: { [string]: number } = {}
	for rarity, queens in Queens.byRarity do
		local coming = queens
		if fresh then
			local new: { Def } = {}
			for _, queen in queens do
				if not owned[queen.id] then
					table.insert(new, queen)
				end
			end
			coming = if #new > 0 then new else queens
		end
		for _, queen in queens do
			out[queen.id] = if weights[rarity] and table.find(coming, queen)
				then weights[rarity] / total / #coming
				else 0
		end
	end
	return out
end

-- True chance (0..1) of each queen to be the next guest. The server draws from this and the screen shows it.
function Court.chances(rolls: number, luck: number, owned: Owned): { [string]: number }
	local sure = Court.sure(rolls)
	return draw(if sure then RANK[sure] else 1, luck, owned, sure ~= nil)
end

-- The same for an egg: a normal guest, only that nobody below `least` can be in it.
function Court.eggChances(least: string, luck: number): { [string]: number }
	return draw(RANK[least], luck, {}, false)
end

-- Boosts that count places or turns: a level never adds to them.
local FIXED: { [string]: boolean } = {
	["quest.slots"] = true,
	["research.slots"] = true,
	["conquer.points"] = true,
}

-- What she gives at a level, 1 to Queens.LEVELS. Rounded to what the words say.
function Court.modifiers(queen: Def, level: number): { Types.Modifier }
	local times = 1 + Queens.LEVEL * (math.clamp(level, 1, Queens.LEVELS) - 1)
	local out: { Types.Modifier } = {}
	for i, m in queen.modifiers do
		local value = m.value
		if m.op == "pct" then
			value = math.round(value * times * 100) / 100
		elseif not FIXED[m.stat] then
			value = math.round(value * times)
		end
		out[i] = { stat = m.stat, op = m.op, value = value }
	end
	return out
end

-- { what it is of, what it is }: neighbours with the same percentage share it, "+10% unit damage and health"
local WORDS: { [string]: { string } } = {
	["forage.rate"] = { "", "forager speed" },
	["income"] = { "", "Sugar from sales" },
	["workers.mult"] = { "", "workers in chambers" },
	["soldiers.cap"] = { "", "soldier room" },
	["storage.cap"] = { "", "Granary room" },
	["diggers"] = { "", "diggers" },
	["build.speed"] = { "", "dig speed" },
	["quest.slots"] = { "", "daily quest" },
	["research.slots"] = { "", "skill learned at once" },
	["research.speed"] = { "", "learning speed" },
	["conquer.cap"] = { "", "places to hold" },
	["conquer.points"] = { "", "place captured at once" },
	["conquer.speed"] = { "", "capture speed" },
	["walk.speed"] = { "", "walk speed" },
	["unit.damage"] = { "soldier ", "damage" },
	["unit.hp"] = { "soldier ", "health" },
	["unit.range"] = { "soldier ", "range" },
	["unit.speed"] = { "soldier ", "speed" },
}

-- Her boosts at a level in words, for example "+18% sale income, +10% workers in chambers, +1 daily quest".
function Court.words(queen: Def, level: number): string
	local groups: { { amount: string, names: { string }, of: string } } = {}
	for _, m in Court.modifiers(queen, level) do
		local amount = if m.op == "pct" then `+{math.round(m.value * 100)}%` else `+{m.value}`
		local parts = m.stat:split(":")
		local word = WORDS[parts[1]]
		local of = if parts[2] then parts[2] .. " " else word[1]
		local last = groups[#groups]
		if last and last.amount == amount and m.op == "pct" then
			table.insert(last.names, (if last.of == of then "" else of) .. word[2])
			last.of = of
		else
			table.insert(groups, { amount = amount, names = { of .. word[2] }, of = of })
		end
	end
	local out: { string } = {}
	for i, group in groups do
		local n = #group.names
		out[i] = group.amount
			.. " "
			.. (
				if n > 1
					then table.concat(group.names, ", ", 1, n - 1) .. " and " .. group.names[n]
					else group.names[1]
			)
	end
	return table.concat(out, ", ")
end

-- Amber back for a guest one already has, from what this invite cost: nothing for the free one.
function Court.refund(queen: Def, spent: number): number
	return math.floor(spent * Queens.refund[queen.rarity])
end

-- Nothing was paid for an egg, so a guest from one brings no more than selling her would.
function Court.eggRefund(queen: Def): number
	return Queens.sell[queen.rarity]
end
return Court
