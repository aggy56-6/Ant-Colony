--!strict
-- Workers, staffing and forager output. The server stores (stored, lastTick, output); live amounts are derived from them.
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Buildings = require(Shared.Config.Buildings)
local Materials = require(Shared.Config.Materials)
local Mutations = require(Shared.Config.Mutations)
local Grid = require(script.Parent.Grid)

type Placed = { [string]: Types.Building }
export type Rates = { rate: number, flat: number, cap: number } -- the forage.* stats

local Production = {}

-- Workers housed before the cap, and how many of them may become majors.
function Production.housed(buildings: Placed, perChamber: number, mult: number): (number, number)
	local workers, majors = 0, 0
	for _, b in buildings do
		local def = Buildings.byId[b.id]
		if b.built and def and def.workers then
			workers += (def.workers + perChamber) * mult
			majors += def.majors or 0
		end
	end
	return math.floor(workers), majors
end

-- Built foragers in placement order; the first `workers` of them are staffed.
function Production.foragers(buildings: Placed): { string }
	local uids: { string } = {}
	for uid, b in buildings do
		local def = Buildings.byId[b.id]
		if b.built and def and Buildings.isForager(def) then
			table.insert(uids, uid)
		end
	end
	table.sort(uids, function(a, b)
		return (tonumber(a) :: number) < (tonumber(b) :: number)
	end)
	return uids
end

-- Whether a built aura building reaches another building.
function Production.inReach(source: Types.Building, target: Types.Building): boolean
	local aura = Buildings.get(source.id).aura
	return source.built and aura ~= nil and Grid.distance(Buildings.byId, source, target) <= aura.radius
end

-- Summed aura percentages on a building for one stat. Auras of the same building id don't stack.
function Production.auraPct(buildings: Placed, target: Types.Building, stat: string): number
	local seen: { [string]: boolean } = {}
	local total = 0
	for _, b in buildings do
		local def = Buildings.byId[b.id]
		if
			def
			and def.aura
			and def.aura.stat == stat
			and not seen[b.id]
			and Production.inReach(b, target)
		then
			seen[b.id] = true
			total += def.aura.pct
		end
	end
	return total
end

function Production.output(
	def: Types.BuildingDef,
	rates: Rates,
	auraPct: number,
	mutation: string?,
	major: boolean
): Types.Output
	local mutated = if mutation and Mutations.byId[mutation] then Mutations.byId[mutation].mult else 1
	local per10 = (def.rate or 0) * rates.rate * (1 + auraPct) * mutated + rates.flat
	if major then
		per10 *= 1 + Game.MAJOR_BONUS
	end
	local rate = math.max(0, per10 / 10)
	return { rate = rate, cap = rate * Game.FORAGER_CAP_SECONDS * rates.cap }
end

-- Output of every staffed forager. Majors go to the most valuable ones.
function Production.outputs(
	buildings: Placed,
	workers: number,
	majors: number,
	rates: Rates
): { [string]: Types.Output }
	local staffed = Production.foragers(buildings)
	for i = #staffed, workers + 1, -1 do
		staffed[i] = nil
	end
	local function value(uid: string): number
		local def = Buildings.get(buildings[uid].id)
		return (def.rate or 0) * Materials.byId[def.material :: string].price
	end
	table.sort(staffed, function(a, b)
		local va, vb = value(a), value(b)
		return if va == vb then (tonumber(a) :: number) < (tonumber(b) :: number) else va > vb
	end)
	local out: { [string]: Types.Output } = {}
	for i, uid in staffed do
		local b = buildings[uid]
		local aura = Production.auraPct(buildings, b, "forage.rate")
		out[uid] = Production.output(Buildings.get(b.id), rates, aura, b.mutation, i <= majors)
	end
	return out
end

-- Units waiting in a forager right now. A cap that shrinks never destroys what is already there.
function Production.stored(b: Types.Building, output: Types.Output?, now: number): number
	if not output then
		return b.stored
	end
	local grown = b.stored + output.rate * math.max(0, now - b.lastTick)
	return math.max(b.stored, math.min(grown, output.cap))
end
return Production
