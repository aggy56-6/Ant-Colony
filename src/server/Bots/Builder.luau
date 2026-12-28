--!strict
-- What a wild colony digs, where, and how strong its soldiers are. Nothing is paid for, but everything comes from the
-- catalogue, stands on the grid and takes its diggers a while.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Bots = require(Shared.Config.Bots)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Units = require(Shared.Config.Units)
local Grid = require(Shared.Logic.Grid)
local BuildingService = require(Server.Services.BuildingService)
local ColonyService = require(Server.Services.ColonyService)
local UnitService = require(Server.Services.UnitService)
type Colony = ColonyService.Colony
type Def = Types.BuildingDef

export type State = { nextDigAt: number, turn: number, tune: number }

local Builder = {}
local rng = Random.new()

local function between(range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

function Builder.new(now: number): State
	return { nextDigAt = now + Bots.DIG_FIRST, turn = 0, tune = 1 }
end

-- UnitService.strength of one barracks straight from the catalogue.
function Builder.squadStrength(def: Def): number
	local unit = Units.byId[def.unit :: string]
	return (def.squad or 1) * math.sqrt(unit.damage / unit.cooldown * unit.hp)
end

function Builder.flies(def: Def): boolean
	return Units.byId[def.unit or ""].class == "flying"
end

type Barracks = { uid: string, strength: number }
-- Weakest first, unfinished ones included.
local function barracksOf(colony: Colony): { Barracks }
	local list: { Barracks } = {}
	for uid, b in colony.data.buildings do
		local def = Buildings.get(b.id)
		if def.unit then
			table.insert(list, { uid = uid, strength = Builder.squadStrength(def) })
		end
	end
	table.sort(list, function(a, b)
		return if a.strength == b.strength then a.uid < b.uid else a.strength < b.strength
	end)
	return list
end

-- One of the two strongest barracks within `most`, or simply the weakest there is.
local function chooseBarracks(most: number, fliers: boolean): Def
	local best: Def?, second: Def?, weakest: Def? = nil, nil, nil
	for _, def in Buildings.list do
		local unit = Units.byId[def.unit or ""]
		if
			not unit
			or not def.shop
			or def.requires
			or unit.class == "support"
			or unit.damage <= 0 -- healers: with a strength of nothing they would be the weakest there is
			or (Builder.flies(def) and not fliers)
		then
			continue
		end
		local strength = Builder.squadStrength(def)
		if not weakest or strength < Builder.squadStrength(weakest) then
			weakest = def
		end
		if strength <= most then
			if not best or strength > Builder.squadStrength(best) then
				best, second = def, best
			elseif not second or strength > Builder.squadStrength(second) then
				second = def
			end
		end
	end
	return (if second and rng:NextNumber() < 0.4 then second else best or weakest) :: Def
end

-- Something this colony could plausibly afford: not much dearer than its best barracks, and not embarrassingly cheap.
local function choosePlain(colony: Colony, kind: string): Def
	local budget = 600
	for _, b in colony.data.buildings do
		local def = Buildings.get(b.id)
		budget = if def.unit then math.max(budget, def.cost * 1.5) else budget
	end
	local pool: { Def } = {}
	local cheapest: Def? = nil
	for _, def in Buildings.list do
		if def.kind == kind and def.shop and not def.requires and def.cost > 0 then
			if not cheapest or def.cost < cheapest.cost then
				cheapest = def
			end
			if def.cost <= budget and def.cost >= budget / 60 then
				table.insert(pool, def)
			end
		end
	end
	return if #pool > 0 then pool[rng:NextInteger(1, #pool)] else cheapest :: Def
end

-- One more chunk next to what it owns, nearest the front and the middle first. False when it has all it may have.
local function moreLand(colony: Colony): boolean
	local land = colony.data.land
	local count = 0
	for _ in land do
		count += 1
	end
	if count >= Bots.MAX_CHUNKS then
		return false
	end
	local bestX, bestZ, best = nil :: number?, 0, math.huge
	for cx = 0, Grid.CHUNKS - 1 do
		for cz = 0, Grid.CHUNKS - 1 do
			local score = cz * 1.5 + math.abs(cx - (Grid.CHUNKS - 1) / 2) + rng:NextNumber()
			if score < best and Grid.canBuyChunk(land, cx, cz) then
				bestX, bestZ, best = cx, cz, score
			end
		end
	end
	if bestX then
		BuildingService.openLand(colony, bestX, bestZ)
	end
	return bestX ~= nil
end

-- False when it had to make room first and should try again.
local function dig(colony: Colony, def: Def): boolean
	-- a tile of path on two sides keeps the mound readable
	local roomy = table.clone(def)
	roomy.size = { def.size[1] + 1, def.size[2] + 1 }
	local front = def.kind == "barracks"
	local middle = Game.PLOT_TILES / 2 - def.size[1] / 2
	local x, z = Grid.nearestFree(
		Buildings.byId,
		colony.data.land,
		colony.data.buildings,
		roomy,
		math.floor(middle + rng:NextInteger(-12, 12)),
		if front then 1 else rng:NextInteger(6, 18),
		0
	)
	if not x or not z then
		return not moreLand(colony)
	end
	local work = math.clamp(def.buildTime, Bots.DIG_WORK[1], Bots.DIG_WORK[2])
	BuildingService.digWild(colony, def.id, x, z, 0, work)
	return true
end

local function tune(colony: Colony, state: State, factor: number)
	state.tune = factor
	colony:setSource("wild", {
		{ stat = "soldiers.cap", op = "add", value = Bots.SOLDIER_CAP - Game.BASE["soldiers.cap"] },
		{ stat = "unit.damage", op = "mult", value = factor },
		{ stat = "unit.hp", op = "mult", value = factor },
	})
end

-- Matches the soldiers to `target`. Barracks far too strong for it go at once: someone weaker has moved in.
local function match(colony: Colony, state: State, target: number, fliers: boolean, now: number)
	local barracks = barracksOf(colony)
	for i = #barracks, 1, -1 do
		if not fliers and Builder.flies(Buildings.get(colony.data.buildings[barracks[i].uid].id)) then
			BuildingService.remove(colony, barracks[i].uid)
			table.remove(barracks, i)
			state.nextDigAt = now
		end
	end
	while #barracks > 0 do
		local plain = 0
		for _, row in barracks do
			plain += row.strength
		end
		if plain * Bots.DOWNGRADE <= target then
			break
		end
		BuildingService.remove(colony, (table.remove(barracks) :: Barracks).uid)
		state.nextDigAt = now
	end
	local natural = UnitService.strength(colony) / state.tune
	if natural > 0 then
		-- half built, it is not yet what it is going to be
		local share = if #barracks < 2 then 0.6 else 1
		local factor = math.clamp(target * share / natural, Bots.TUNE[1], Bots.TUNE[2])
		if math.abs(factor / state.tune - 1) > Bots.RETUNE then
			tune(colony, state, factor)
		end
	end
end

function Builder.start(colony: Colony, state: State)
	tune(colony, state, 1)
end

-- `fliers`: whether everyone it may meet has soldiers that can reach them.
function Builder.step(
	colony: Colony,
	temper: Bots.Temper,
	state: State,
	target: number,
	fliers: boolean,
	now: number
)
	match(colony, state, target, fliers, now)
	local data = colony.data
	if now < state.nextDigAt or #data.digQueue > 0 then
		return
	end
	local count = 0
	for _ in data.buildings do
		count += 1
	end
	local barracks = barracksOf(colony)
	local plain = 0
	for _, row in barracks do
		plain += row.strength
	end
	local each = target / temper.barracks * 1.4
	local done = true
	if #barracks >= temper.barracks and plain * Bots.UPGRADE < target then
		local better = chooseBarracks(each, fliers)
		if Builder.squadStrength(better) > barracks[1].strength then
			BuildingService.remove(colony, barracks[1].uid)
			done = dig(colony, better)
		end
	else
		state.turn += 1
		local kind = Bots.ORDER[(state.turn - 1) % #Bots.ORDER + 1]
		if kind == "barracks" and #barracks >= temper.barracks then
			return
		elseif count >= Bots.MAX_BUILDINGS and kind ~= "barracks" then
			state.nextDigAt = now + between(Bots.DIG_GAPS[#Bots.DIG_GAPS].gap)
			return
		end
		local def = if kind == "barracks" then chooseBarracks(each, fliers) else choosePlain(colony, kind)
		if def.unit and (plain + Builder.squadStrength(def)) * Bots.DOWNGRADE > target then
			return -- it would have to go again at once
		end
		done = dig(colony, def)
		if not done then
			state.turn -= 1 -- there is new land; the same again
		end
	end
	for _, row in Bots.DIG_GAPS do
		if count < row.count then
			state.nextDigAt = now + if done then between(row.gap) else 1
			break
		end
	end
end
return Builder
