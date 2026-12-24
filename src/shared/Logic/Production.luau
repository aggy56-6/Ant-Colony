--!strict
-- Workers, staffing, forager output and the colony's limits. The server stores (stored, lastTick, output); live amounts
-- are derived from them.
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Buildings = require(Shared.Config.Buildings)
local Materials = require(Shared.Config.Materials)
local Mutations = require(Shared.Config.Mutations)
local Grid = require(script.Parent.Grid)

type Placed = { [string]: Types.Building }
export type Rates = { rate: number, flat: number } -- the forage.* stats

local Production = {}

-- Workers housed before the cap, and how many of them may become majors.
function Production.housed(buildings: Placed, mult: number): (number, number)
	local workers, majors = 0, 0
	for _, b in buildings do
		local def = Buildings.byId[b.id]
		if b.built and def and def.workers then
			workers += def.workers * mult
			majors += def.majors or 0
		end
	end
	return math.floor(workers), majors
end

-- Built foragers in placement order.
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

-- The most a colony has of each material it makes, in the player's hands, foragers and granaries together. Every built
-- forager adds CARRY_SECONDS of its catalogue output, at work or not. A granary adds `storage` goods, shared between
-- the foragers in its reach by their catalogue output, so all of them can go on for the same time longer.
function Production.carry(buildings: Placed, mult: number, storage: number): { [string]: number }
	local limits: { [string]: number } = {}
	local foragers = Production.foragers(buildings)
	local function add(uid: string, amount: number)
		local material = Buildings.get(buildings[uid].id).material :: string
		limits[material] = (limits[material] or 0) + amount
	end
	for _, uid in foragers do
		add(uid, (Buildings.get(buildings[uid].id).rate or 0) / 10 * Game.CARRY_SECONDS)
	end
	for _, b in buildings do
		local def = Buildings.byId[b.id]
		if b.built and def and def.tag == "storage" then
			local reached: { string }, output = {}, 0
			for _, uid in foragers do
				if Production.inReach(b, buildings[uid]) then
					table.insert(reached, uid)
					output += Buildings.get(buildings[uid].id).rate or 0
				end
			end
			for _, uid in reached do
				add(uid, storage * (Buildings.get(buildings[uid].id).rate or 0) / output)
			end
		end
	end
	for material, n in limits do
		limits[material] = math.floor(n * mult + 1e-6)
	end
	return limits
end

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
	major: boolean,
	crew: number?
): Types.Output
	local mutated = if mutation and Mutations.byId[mutation] then Mutations.byId[mutation].mult else 1
	local per10 = (def.rate or 0) * rates.rate * (1 + auraPct) * mutated + rates.flat
	if major then
		per10 *= 1 + Game.MAJOR_BONUS
	end
	local full = math.max(0, per10 / 10)
	local jobs = def.jobs or 1
	local there = crew or jobs
	return {
		rate = full * there / jobs,
		cap = 0, -- depends on all the goods the colony has; see Production.caps
		crew = there,
		jobs = jobs,
	}
end

-- Output of every forager. Workers fill the most valuable jobs first, one building after the other; majors go to the
-- best foragers that have anyone at work.
function Production.outputs(
	buildings: Placed,
	workers: number,
	majors: number,
	rates: Rates
): { [string]: Types.Output }
	local order = Production.foragers(buildings)
	local function value(uid: string): number -- per worker
		local def = Buildings.get(buildings[uid].id)
		return (def.rate or 0) * Materials.byId[def.material :: string].price / (def.jobs or 1)
	end
	table.sort(order, function(a, b)
		local va, vb = value(a), value(b)
		return if va == vb then (tonumber(a) :: number) < (tonumber(b) :: number) else va > vb
	end)
	local out: { [string]: Types.Output } = {}
	local left = workers
	for i, uid in order do
		local b = buildings[uid]
		local def = Buildings.get(b.id)
		local crew = math.clamp(left, 0, def.jobs or 1)
		left -= crew
		local aura = Production.auraPct(buildings, b, "forage.rate")
		out[uid] = Production.output(def, rates, aura, b.mutation, i <= majors and crew > 0, crew)
	end
	return out
end

-- How much more all foragers would bring in with `extra` more workers, as a share of what they do now at normal prices; nil
-- when nothing comes in yet. Workers go where `outputs` would send them.
function Production.gain(
	buildings: Placed,
	outputs: { [string]: Types.Output },
	extra: number
): number?
	local free: { { each: number, jobs: number } }, now, more = {}, 0, 0
	for uid, o in outputs do
		local b = buildings[uid]
		local def = if b then Buildings.byId[b.id] else nil
		if def and def.material and def.rate then
			local each = def.rate * Materials.byId[def.material].price / o.jobs
			now += each * o.crew
			if o.crew < o.jobs then
				table.insert(free, { each = each, jobs = o.jobs - o.crew })
			end
		end
	end
	table.sort(free, function(a, b)
		return a.each > b.each
	end)
	for _, f in free do
		local sent = math.min(extra, f.jobs)
		more += sent * f.each
		extra -= sent
	end
	return if now > 0 then more / now else nil
end

-- Whole units of each material that lie in foragers and granaries.
function Production.waiting(
	buildings: Placed,
	outputs: { [string]: Types.Output },
	now: number
): { [string]: number }
	local total: { [string]: number } = {}
	for uid, b in buildings do
		local def = Buildings.byId[b.id]
		if b.built and def and def.material then
			local n = math.floor(Production.stored(b, outputs[uid], now) + 1e-6)
			total[def.material] = (total[def.material] or 0) + n
		end
		for material, n in b.goods or {} :: { [string]: number } do
			total[material] = (total[material] or 0) + n
		end
	end
	return total
end

-- Where the foragers of one material stop. `room` is how many whole units may lie in all of them together, `stored` what
-- does already. Each may go on for the same time, so they all stop at the same moment. The caps are whole and add up to
-- exactly `room`, unless there is more than that already: then nobody makes any more.
function Production.caps(room: number, stored: { number }, rates: { number }): { number }
	local lying, whole, rate = 0, 0, 0
	for i, n in stored do
		lying += n
		whole += math.floor(n + 1e-6)
		rate += rates[i]
	end
	local caps: { number }, rest: { { i: number, part: number } } = {}, {}
	if room <= whole or rate <= 0 then
		for i, n in stored do
			caps[i] = math.floor(n + 1e-6)
		end
		return caps
	end
	local seconds = math.max(0, room - lying) / rate
	local left = room
	for i, n in stored do
		local full = n + rates[i] * seconds
		caps[i] = math.floor(full + 1e-6)
		left -= caps[i]
		rest[i] = { i = i, part = full - caps[i] }
	end
	table.sort(rest, function(a, b)
		return if a.part == b.part then a.i < b.i else a.part > b.part
	end)
	for k = 1, left do -- the odd units rounding left over
		caps[rest[k].i] += 1
	end
	return caps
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
