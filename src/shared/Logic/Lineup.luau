--!strict
-- Who stands guard on wild land and who comes to help, for any strength. Strength is what UnitService.strength measures:
-- damage per second times health, rooted, so twice the soldiers is twice the number. Numbers: Config/Territories.
local Types = require(script.Parent.Parent.Types)
local Territories = require(script.Parent.Parent.Config.Territories)
local Units = require(script.Parent.Parent.Config.Units)
type Posting = Types.Posting
type Kind = Types.TerritoryKindDef

local Lineup = {}
local WAR = Territories.war
local ladders: { [string]: { Types.UnitDef } } = {}
local ladderOf: { [string]: { Types.UnitDef } } = {}

-- One soldier straight from the catalogue.
function Lineup.power(def: Types.UnitDef): number
	return math.sqrt(def.damage / def.cooldown * def.hp)
end
for _, name in { "ground", "sky", "siege", "air" } do -- a species on two ladders keeps to the first
	local rungs = {}
	for i, id in Territories.ladders[name] do
		rungs[i] = Units.byId[id]
		ladderOf[id] = ladderOf[id] or rungs
	end
	ladders[name] = rungs
end

-- How a boost is split: they survive for longer than they hit harder, so a fight stays a fight.
function Lineup.scales(boost: number?): (number, number)
	local b = boost or 1
	return b ^ (1 + WAR.TOUGH), b ^ (1 - WAR.TOUGH)
end

function Lineup.strength(list: { Posting }): number
	local dps, health = 0, 0
	for _, p in list do
		local def = Units.byId[p.unit]
		local tough, sharp = Lineup.scales(p.boost)
		dps += p.count * def.damage * sharp / def.cooldown
		health += p.count * def.hp * tough
	end
	return math.sqrt(dps * health)
end

function Lineup.count(list: { Posting }): number
	local n = 0
	for _, p in list do
		n += p.count
	end
	return n
end

local function pick(ladder: { Types.UnitDef }, want: number): Types.UnitDef
	local best = ladder[1]
	for _, def in ladder do
		if Lineup.power(def) * WAR.SLACK <= want then
			best = def
		end
	end
	return best
end

-- `base` as strong as `strength`, with as many soldiers and the same parts to play, and never weaker than it is.
-- `air`: how much of the enemy flies, 0..1; as many of those who can't reach fliers make way for some who can.
function Lineup.build(base: { Posting }, strength: number, air: number): { Posting }
	local floor = Lineup.strength(base)
	local level = math.max(1, strength / floor)
	if level == 1 and air <= 0 then
		return base
	end
	local list: { Posting } = {}
	for _, p in base do
		local want = Lineup.power(Units.byId[p.unit]) * level
		local def = pick(ladderOf[p.unit], want)
		local swapped = if def.hitsAir then 0 else math.floor(p.count * math.min(1, air) + 0.5)
		for _, part in
			{ { def = def, count = p.count - swapped }, { def = pick(ladders.sky, want), count = swapped } }
		do
			if part.count > 0 then
				table.insert(list, {
					unit = part.def.id,
					count = part.count,
					boost = want / Lineup.power(part.def),
				})
			end
		end
	end
	local fix = floor * level / Lineup.strength(list) -- a mixed company is worth a little more than its members
	for _, p in list do
		p.boost = ((p.boost :: number) * fix) ^ WAR.OVERKILL
	end
	return list
end

-- The garrison of a place, given the strongest colony here.
function Lineup.garrison(kind: Kind, strongest: number, air: number): { Posting }
	return if kind.matches
		then Lineup.build(kind.defenders, strongest * kind.matches * (1 + WAR.FLIERS * air), air)
		else kind.defenders
end

-- The wave with this number, against an army of this strength.
function Lineup.wave(kind: Kind, number: number, army: number, air: number): { Posting }
	local wave = kind.reinforcements[number]
	return Lineup.build(wave.units, army * wave.share, air)
end

-- A war party made of `base`, taken as many times over as `most` soldiers and its strength allow. `extras` = one each of
-- these, if there is room.
function Lineup.party(
	base: { Posting },
	most: number,
	strength: number,
	air: number,
	extras: { string }
): { Posting }
	local plain, heads = Lineup.strength(base), Lineup.count(base)
	local times = math.clamp(math.floor(math.min((most - #extras) / heads, strength / plain)), 1, most)
	local list: { Posting } = {}
	for _, p in base do
		table.insert(list, { unit = p.unit, count = p.count * times })
	end
	for _, unit in extras do
		local with = table.clone(list)
		table.insert(with, { unit = unit, count = 1 })
		if Lineup.strength(with) <= strength then
			list = with
		end
	end
	return Lineup.build(list, strength, air)
end

-- What an army of this strength has to get through to take a place, garrison and waves. Fights in a row add up like
-- the sides of a right angle: an army that beats 3 and then 4 is about as good as one that beats 5 at once.
function Lineup.worth(kind: Kind, guards: { Posting }, army: number): number
	local sum = Lineup.strength(guards) ^ 2
	for i in kind.reinforcements do
		sum += Lineup.strength(Lineup.wave(kind, i, army, 0)) ^ 2
	end
	return math.sqrt(sum)
end

return Lineup
