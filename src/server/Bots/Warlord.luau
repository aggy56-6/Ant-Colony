--!strict
-- Where a wild colony's one army goes. It rests, takes free land, answers attacks on its own and now and then raids
-- someone else's; `Yard` is what BotService has seen of everybody.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Bots = require(Shared.Config.Bots)
local Buildings = require(Shared.Config.Buildings)
local Territories = require(Shared.Config.Territories)
local Units = require(Shared.Config.Units)
local World = require(Server.World)
local ArmyService = require(Server.Services.ArmyService)
local ColonyService = require(Server.Services.ColonyService)
local TerritoryService = require(Server.Services.TerritoryService)
local UnitService = require(Server.Services.UnitService)
type Colony = ColonyService.Colony

export type Plan = "rest" | "expand" | "defend" | "raid"
export type State = {
	plan: Plan,
	target: string?,
	victim: string?, -- whom a raid is against
	untilAt: number, -- when the plan ends by itself
	threat: string?, -- own land under attack, noticed but not yet answered
	reactAt: number,
	nextRaidAt: number,
	shun: { [string]: number }, -- territory id -> not before
}
export type Yard = {
	present: { [string]: { [string]: number } }, -- territory id -> owner id -> strength standing there
	wanted: { [string]: boolean }, -- where players' armies are headed
	calm: { [string]: boolean }, -- players to be left alone
	front: { [string]: boolean }, -- land in front of those players' plots
	strength: { [string]: number }, -- of every player
	raids: { [string]: number }, -- owner id -> not raided again before; math.huge during a raid
}
type Temper = Bots.Temper

local ARMY = "1"
local Warlord = {}
local rng = Random.new()

local function between(range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

-- What a wild garrison and its reinforcements are worth, on the scale of UnitService.strength
local garrison: { [string]: number } = {}
for kind, row in Territories.kinds do
	local dps, health = 0, 0
	for _, d in row.defenders do
		local unit = Units.byId[d.unit]
		dps += d.count * unit.damage / unit.cooldown
		health += d.count * unit.hp
	end
	for _, wave in row.reinforcements do -- these come later, against soldiers who have healed or been replaced
		for _, d in wave do
			health += d.count * Units.byId[d.unit].hp / 2
		end
	end
	garrison[kind] = math.sqrt(dps * health)
end

function Warlord.new(now: number): State
	return {
		plan = "rest",
		untilAt = now,
		reactAt = 0,
		nextRaidAt = now + 120,
		shun = {},
	}
end

local function send(colony: Colony, target: string?)
	if colony.data.armies[ARMY].target ~= target then
		ArmyService.send(colony, ARMY, target)
	end
end

local function rest(state: State, temper: Temper, now: number, pause: { number }?)
	state.plan, state.target, state.victim = "rest", nil, nil
	state.untilAt = now + between(pause or Bots.REST) * temper.rest
end

-- Calls the army home and closes the books on a raid.
local function giveUp(colony: Colony, state: State, temper: Temper, now: number)
	if state.target then
		state.shun[state.target] = now + 120
	end
	send(colony, nil)
	rest(state, temper, now)
end

-- True when a player who is to be left alone stands there or is on the way.
local function belongsToCalm(yard: Yard, id: string): boolean
	local owner = World.root.territories[id].owner
	if (owner and yard.calm[owner]) or yard.front[id] then
		return true
	end
	for who in yard.present[id] or {} :: { [string]: number } do
		if yard.calm[who] then
			return true
		end
	end
	return false
end

-- Its own land that someone else stands on or is lowering the flag of, and how strong they are.
local function threatened(colony: Colony, state: State, yard: Yard, now: number): (string?, number)
	local home = "home_" .. colony.slot
	for id, land in World.root.territories do
		if (land.owner == colony.id or id == home) and (state.shun[id] or 0) <= now then
			local enemies = 0
			for who, strength in yard.present[id] or {} :: { [string]: number } do
				if who ~= colony.id then
					enemies += strength
				end
			end
			if enemies > 0 or (id == home and land.owner ~= nil) then
				return id, enemies
			end
		end
	end
	return nil, 0
end

local function share(colony: Colony): number
	local full = 0
	for _, b in colony.data.buildings do
		local def = Buildings.byId[b.id]
		full += if b.built and def and def.unit then def.squad or 1 else 0
	end
	return if full > 0
		then colony.data.derived.soldiers / math.min(full, colony.data.derived.soldierCap)
		else 0
end

local function someone(list: { Types.TerritoryDef }, from: Vector3): Types.TerritoryDef?
	local best: Types.TerritoryDef?, bestScore = nil, math.huge
	for _, def in list do
		local score = (def.position - from).Magnitude + rng:NextNumber(0, 160)
		if score < bestScore then
			best, bestScore = def, score
		end
	end
	return best
end

-- The person or wild colony that would lose this territory, if a raid on it is fair.
local function victimAt(
	colony: Colony,
	def: Types.TerritoryDef,
	yard: Yard,
	mine: number,
	now: number
): string?
	local owner = World.root.territories[def.id].owner
	if not owner and def.kind == "Home" then
		local resident = ColonyService.bySlot(tostring(def.homeSlot))
		owner = if resident then resident.id else nil
	end
	local victim = if owner and owner ~= colony.id then ColonyService.resident(owner) else nil
	if not victim or (yard.raids[victim.id] or 0) > now then
		return nil
	elseif victim.wild then
		return victim.id
	end
	local fair = now - victim.joinedAt >= Bots.PEACE_AFTER_JOINING
		and (yard.strength[victim.id] or 0) >= mine * Bots.RAID_UPWARD
	return if fair then victim.id else nil
end

local function decide(colony: Colony, temper: Temper, state: State, yard: Yard, now: number)
	local mine = UnitService.strength(colony)
	if mine <= 0 or share(colony) < 0.75 then
		send(colony, nil)
		rest(state, temper, now)
		return
	end
	local free: { Types.TerritoryDef }, raids: { Types.TerritoryDef } = {}, {}
	local own: { string } = {}
	local held = 0
	local mayRaid = temper.raidGap ~= nil and now >= state.nextRaidAt
	for _, def in Territories.list do
		local land = World.root.territories[def.id]
		if land.owner == colony.id then
			held += 1
			table.insert(own, def.id)
		elseif
			(temper.kinds[def.kind] or (def.kind == "Home" and Bots.CAPTURE_HOMES))
			and (state.shun[def.id] or 0) <= now
			and not belongsToCalm(yard, def.id)
			and TerritoryService.canTarget(colony, def.id)
		then
			if land.owner or def.kind == "Home" then
				if mayRaid and victimAt(colony, def, yard, mine, now) then
					table.insert(raids, def)
				end
			elseif
				not land.capturer
				and not yard.wanted[def.id]
				and next(yard.present[def.id] or {}) == nil
				and mine >= (if land.defenders > 0 then garrison[def.kind] * Bots.EXPAND_ODDS else 0)
			then
				table.insert(free, def)
			end
		end
	end
	local from = Territories.plotCFrame(tonumber(colony.slot) :: number).Position
	if held > temper.land then -- a raid brought more than it wants: the farthest place goes back to the wild
		table.sort(own, function(a, b)
			local da = (Territories.byId[a].position - from).Magnitude
			local db = (Territories.byId[b].position - from).Magnitude
			return if da == db then a < b else da < db
		end)
		local spare = table.remove(own) :: string
		held -= 1
		state.shun[spare] = now + 300
		TerritoryService.giveUp(colony, spare)
	end
	local wantsMore = held < temper.land
	local prize = if held <= temper.land then someone(raids, from) else nil
	local spot = if wantsMore then someone(free, from) else nil
	if prize and (not spot or rng:NextNumber() < 0.5) then
		local victim = victimAt(colony, prize, yard, mine, now) :: string
		state.plan, state.target, state.victim = "raid", prize.id, victim
		state.untilAt = now + Bots.RAID_TIME
		state.nextRaidAt = now + (temper.raidGap :: number) * rng:NextNumber(0.85, 1.3)
		yard.raids[victim] = math.huge
		send(colony, prize.id)
	elseif spot then
		state.plan, state.target = "expand", spot.id
		state.untilAt = now + Bots.EXPAND_TIME
		send(colony, spot.id)
	else
		-- nothing to gain: show the flag somewhere, or sit at home
		local post = if held > 0 and rng:NextNumber() < 0.75 then own[rng:NextInteger(1, #own)] else nil
		send(colony, post)
		rest(state, temper, now, Bots.PATROL)
	end
end

function Warlord.step(colony: Colony, temper: Temper, state: State, yard: Yard, now: number)
	local target = colony.data.armies[ARMY].target
	local home = "home_" .. colony.slot
	local lands = World.root.territories

	-- wherever it is, it makes way for someone who is to be left alone
	if target and lands[target] and lands[target].owner ~= colony.id and belongsToCalm(yard, target) then
		giveUp(colony, state, temper, now)
		return
	end

	local threat, enemies = threatened(colony, state, yard, now)
	if threat and state.plan ~= "defend" then
		if state.threat ~= threat then
			state.threat, state.reactAt = threat, now + between(Bots.REACT)
		elseif now >= state.reactAt then
			state.threat = nil
			if threat == home or UnitService.strength(colony) * share(colony) * temper.courage >= enemies then
				state.plan, state.target, state.victim = "defend", threat, nil
				state.untilAt = now + Bots.RAID_TIME
				send(colony, if threat == home then nil else threat)
			else
				state.shun[threat] = now + 60 -- not worth dying for
			end
		end
		return
	end
	state.threat = nil

	local plan: Plan = state.plan
	if plan == "rest" then
		if now >= state.untilAt then
			decide(colony, temper, state, yard, now)
		end
		return
	end
	local goal = state.target :: string
	local land = lands[goal]
	if plan == "defend" then
		if threat ~= goal and (goal == home or land.owner == colony.id) then
			rest(state, temper, now) -- seen off; it stays a while in case they come back
		elseif now >= state.untilAt or (goal ~= home and share(colony) < Bots.RETREAT) then
			giveUp(colony, state, temper, now)
		end
	elseif land.owner == colony.id then
		rest(state, temper, now)
	elseif
		now >= state.untilAt
		or share(colony) < Bots.RETREAT
		or target ~= goal
		or (land.owner and land.owner ~= state.victim) -- someone else was faster
	then
		giveUp(colony, state, temper, now)
	end
end
return Warlord
