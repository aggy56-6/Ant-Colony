--!strict
-- Who holds what. Neutral garrisons, flag captures, new-colony protection, and the bonuses land gives.
-- `progress` is how high the current flag flies: a holder's flag is lowered from 1 to 0, then the newcomer's is
-- raised from 0 to 1. While a flag goes up over wild land, reinforcements climb out of the ground nearby; it stops
-- rising as long as any of them stand in the circle. A Home Mound with no owner is under its resident's control.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent

local Types = require(Shared.Types)
local Bots = require(Shared.Config.Bots)
local Raids = require(Shared.Config.Raids)
local Game = require(Shared.Config.Game)
local Territories = require(Shared.Config.Territories)
local Lineup = require(Shared.Logic.Lineup)
local Protection = require(Shared.Logic.Protection)
local Units = require(Shared.Config.Units)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bus = require(Server.Bus)
local World = require(Server.World)
local Combat = require(Server.Sim.Combat)
local ColonyService = require(script.Parent.ColonyService)
local UnitService = require(script.Parent.UnitService)
type Colony = ColonyService.Colony
type Unit = Combat.Unit

type State = {
	def: Types.TerritoryDef,
	kind: Types.TerritoryKindDef,
	zone: Combat.Zone,
	pub: Types.PublicTerritory,
	guards: { [Unit]: boolean }, -- true: posted here; false: came as reinforcements
	guardCount: number,
	lineup: { Types.Posting }, -- the garrison, complete or not
	guardMax: number, -- soldiers in it
	strength: number, -- what the lineup is worth
	reliefIn: number, -- seconds until the next fallen guard is replaced
	army: { [string]: Siege }, -- the most each colony has had ordered here since the flag last lay on the ground
	wild: boolean, -- not held by anyone since its garrison last stood here
	wave: number, -- reinforcements sent against the flag now going up
	waited: number, -- seconds a new player's flag has waited for them
	leader: string?, -- player moving the flag right now
	quietFor: number, -- seconds an unheld territory has gone without visitors while short of guards
	held: number, -- seconds held since the last "hold" metric
	suspended: boolean, -- an event boss has the place
	refused: { [string]: boolean }, -- players already told why they can't capture here
	left: { [string]: number }, -- owner ids that gave it up -> when they may take it again
	from: string?, -- whose flag was taken down by force, until the next one flies or the garrison is back
	fallen: { [string]: { count: number, at: number } }, -- killer -> soldiers its holder lost here, and when the last one
	attacks: { [string]: Attack }, -- colonies that lost soldiers over this wild place, until their armies leave
	gift: string?, -- who gave it up, while neither its garrison nor an attacker has made it a fight again
}
type Siege = { now: number, most: number, air: number } -- strength; `air` = share of it that flies
type Attack = { party: { Unit }, size: number, told: boolean } -- who was sent, how many; those who hatch later don't count
type Crowd = { [string]: number } -- owner id -> units standing in the zone
type Force = { dps: number, health: number, flying: number } -- soldiers added up; `flying` = the fliers' health

local WAR = Territories.war
local STEP = 0.25
local REINFORCE_FROM = 26 -- studs outside the circle; inside the leash of the soldiers holding it
local FIRST_FROM = 12 -- the same for the very first wave of a new player, who is waiting for it
local FIRST_WAIT = 20 -- seconds that flag waits for them at most, should one get lost
local HOLD_REPORT = 5 -- seconds between "hold" metrics

local TerritoryService = {}
local sim = UnitService.sim
local states: { [string]: State } = {}
local list: { State } = {}
local rng = Random.new()

for _, def in Territories.list do
	local kind = Territories.kinds[def.kind]
	local state: State = {
		def = def,
		kind = kind,
		zone = sim.zones[def.id],
		pub = World.root.territories[def.id],
		guards = {},
		guardCount = 0,
		lineup = kind.defenders,
		guardMax = Lineup.count(kind.defenders),
		strength = Lineup.strength(kind.defenders),
		reliefIn = 0,
		army = {},
		wild = true,
		wave = 0,
		waited = 0,
		quietFor = math.huge,
		held = 0,
		suspended = false,
		refused = {},
		left = {},
		fallen = {},
		attacks = {},
	}
	states[def.id] = state
	table.insert(list, state)
end

local function put(state: State, key: string, value: any)
	if (state.pub :: any)[key] ~= value then
		World.set({ "territories", state.def.id, key }, value)
	end
end

local function resident(state: State): Colony?
	return if state.def.homeSlot then ColonyService.bySlot(tostring(state.def.homeSlot)) else nil
end

local function nameOf(id: string): string
	local colony = ColonyService.resident(id)
	return if colony then colony.displayName else "Someone"
end

---------------------------------------------------------------- ownership and bonuses

function TerritoryService.countHeld(id: string): number
	local count = 0
	for _, state in list do
		if state.pub.owner == id then
			count += 1
		end
	end
	return count
end

local function refreshBonuses(colony: Colony)
	local workers, income, research = 0, 0, 0
	for _, state in list do
		if state.pub.owner == colony.id then
			workers += state.kind.workers
			income += state.kind.income
			research += state.kind.research
		end
	end
	colony:derive("conquered", TerritoryService.countHeld(colony.id))
	colony:setSource("territories", {
		{ stat = "workers.bonus", op = "add", value = workers },
		{ stat = "income", op = "pct", value = income },
		{ stat = "research.speed", op = "pct", value = research },
	})
end

-- The new player this place is kept for, if any. A garrison somebody else holds is not taken from them; it is kept once
-- it is wild again.
local function keptFor(state: State): Colony?
	local host = ColonyService.bySlot(Protection.slotOf(state.def) or "")
	local owner = state.pub.owner
	if not host or not sim.shielded[host.id] then
		return nil
	end
	local free = owner == nil and (state.wild or state.def.homeSlot ~= nil)
	return if free or owner == host.id then host else nil
end

-- The zone's controller decides whose marchers may cut through it.
local function syncZone(state: State)
	local owner = state.pub.owner
	if not owner and state.def.kind == "Home" then
		local host = resident(state)
		owner = if host then host.id else nil
	end
	state.zone.owner = owner
	local lives = if state.def.kind == "Home" then resident(state) else nil
	state.zone.host = if lives and lives.wild then lives.id else nil
	local safe = keptFor(state)
	local before = state.zone.safeFor
	state.zone.safeFor = if safe then safe.id else nil
	put(state, "protectedUntil", if safe then safe.data.derived.protectedUntil else nil)
	if safe and not before then
		Bus.sheltered:Fire(state.def.id)
	end
end

local function setOwner(state: State, owner: string?, back: boolean?)
	local old = state.pub.owner
	if old == owner then
		return
	end
	put(state, "owner", owner)
	state.held = 0
	state.wild = state.wild and not owner
	state.refused = {}
	syncZone(state)
	put(state, "bare", if owner == nil and state.guardMax > 0 then true else nil)
	for _, id in { old :: any, owner :: any } do
		local colony = ColonyService.resident(id)
		if colony then
			refreshBonuses(colony)
		end
	end
	Bus.territoryChanged:Fire(state.def.id, owner, old, back)
end

-- A smaller cap applies at once, or a queen could be crowned just long enough to grab land. The poorest land goes first.
local function giveUpExtra(colony: Colony)
	local cap = math.floor(colony:stat("conquer.cap"))
	while TerritoryService.countHeld(colony.id) > cap do
		local poorest: State? = nil
		for _, state in list do
			if state.pub.owner == colony.id and (not poorest or state.kind.income < poorest.kind.income) then
				poorest = state
			end
		end
		local lost = poorest :: State
		TerritoryService.release(lost.def.id)
		colony:toast("bad", `You can't hold that much land any more. {lost.def.name} was abandoned`)
	end
end

-- Drops any flag and lets the wild garrison return in its own time.
function TerritoryService.release(id: string)
	local state = states[id]
	put(state, "capturer", nil)
	put(state, "progress", 0)
	put(state, "contested", false)
	state.quietFor = 0
	state.from = nil
	setOwner(state, nil)
end

-- Tells the client which places it has to stay away from for a while.
local function syncLeft(id: string)
	local colony = ColonyService.resident(id)
	if colony then
		local places: { [string]: number } = {}
		for _, state in list do
			places[state.def.id] = state.left[id]
		end
		colony:derive("leftLand", places)
	end
end

local function forgive(state: State, id: string)
	state.left[id] = nil
	syncLeft(id)
end

-- A colony lets go of land it holds. It can't take the place back for a while, so that nothing is won by dropping and
-- retaking, and an army standing there goes home instead of raising the same flag again. Anyone else may take it at
-- once; the wild garrison returns when nobody does.
function TerritoryService.giveUp(colony: Colony, id: string): (boolean, string?)
	local state = states[id]
	if not state then
		return false, "No such place"
	elseif state.def.kind == "Home" and resident(state) == colony then
		return false, "You can't give up your own mound"
	elseif state.pub.owner ~= colony.id then
		return false, "You don't hold that"
	end
	local attacker = state.pub.capturer and ColonyService.resident(state.pub.capturer)
	state.left[colony.id] = Clock.now() + Game.GIVE_UP_PAUSE
	state.gift = colony.id
	syncLeft(colony.id)
	TerritoryService.release(id)
	state.from = if attacker then colony.id else nil -- what the attacker has fought for so far still counts
	local host = if state.def.kind == "Home" then resident(state) else nil
	if host then
		host:toast("good", `{colony.displayName} left your mound. It's yours again!`)
	end
	if attacker and attacker ~= host then
		attacker:toast("good", `{colony.displayName} gave up {state.def.name}. Raise your flag!`)
	end
	return true
end

-- Why this colony can't simply raise its flag again over land it held before it left: "yours", "taken" and by whom, "home",
-- "fight", "boss", "new", "left"; nil when nobody owns the place and nobody is after it. See Types.LandOffer.
function TerritoryService.unfree(colony: Colony, id: string): (string?, string?)
	local state = states[id]
	local owner, safe = state.pub.owner, state.zone.safeFor
	if owner == colony.id then
		return "yours"
	elseif state.def.kind == "Home" then
		return "home" -- it has somebody living in it, who holds it without a flag
	elseif owner then
		return "taken", nameOf(owner)
	elseif state.suspended then
		return "boss"
	elseif safe and safe ~= colony.id then
		return "new"
	elseif state.left[colony.id] then
		return "left"
	elseif state.pub.capturer then
		return "fight"
	end
	for _, u in sim.units do
		if u.alive and u.player and u.zone == state.zone and not sim:friendly(colony.id, u.owner) then
			return "fight"
		end
	end
	return nil
end

-- Raises the flag of a returning holder at once. No fight, so no "captured", no metric and nothing for anybody to win.
function TerritoryService.takeBack(colony: Colony, id: string): boolean
	local state = states[id]
	if
		TerritoryService.unfree(colony, id)
		or TerritoryService.countHeld(colony.id) >= math.floor(colony:stat("conquer.cap"))
	then
		return false
	end
	state.from, state.gift = nil, nil
	table.clear(state.fallen)
	setOwner(state, colony.id, true)
	put(state, "progress", 1)
	for u in table.clone(state.guards) do
		sim:remove(u)
	end
	return true
end

---------------------------------------------------------------- the strongest colony

-- How strong each player's colony was at its best lately. Taking barracks away right before an attack changes nothing.
local peaks: { [string]: { strength: number, air: number, at: number } } = {}

local function remember()
	local now = Clock.now()
	for id in peaks do
		if not ColonyService.byId(id) then
			peaks[id] = nil
		end
	end
	for _, colony in ColonyService.all() do
		local strength, air = UnitService.strength(colony)
		local peak = peaks[colony.id]
		if not peak or strength >= peak.strength or now - peak.at >= WAR.MEMORY then
			peaks[colony.id] = { strength = strength, air = air, at = now }
		end
	end
end

-- Strength of the strongest player's colony here and how much of it flies.
local function strongest(): (number, number)
	local best, air = 0, 0
	for _, peak in peaks do
		if peak.strength > best then
			best, air = peak.strength, peak.air
		end
	end
	return best, air
end

-- What an army of this strength would have to beat at a wild place, reinforcements included.
function TerritoryService.worth(id: string, army: number): number
	local state = states[id]
	return Lineup.worth(state.kind, state.lineup, army)
end

---------------------------------------------------------------- garrisons

-- Sends the reinforcements away, and with `all` the garrison too.
local function dismiss(state: State, all: boolean)
	for u, posted in table.clone(state.guards) do
		if all or not posted then
			sim:remove(u)
		end
	end
end

local function post(state: State, posting: Types.Posting, seat: number, x: number?, z: number?): Unit
	local hp, damage = Lineup.scales(posting.boost)
	return UnitService.spawnNpc({
		owner = "neutral",
		unit = posting.unit,
		zone = state.zone,
		seat = seat,
		x = x,
		z = z,
		hpScale = hp,
		damageScale = damage,
		elite = (posting.boost or 1) >= WAR.ELITE,
	})
end

-- Strength of everyone fighting for this flag, and how much of it flies. Calling soldiers off shortly before a wave
-- helps little, because the most there has been still counts.
local function besiegers(state: State, leader: string): (number, number)
	local total, flying = 0, 0
	for id, siege in state.army do
		if sim:friendly(leader, id) then
			local strength = math.max(siege.now, siege.most * WAR.SIEGE_MEMORY)
			total += strength
			flying += strength * siege.air
		end
	end
	return total, if total > 0 then flying / total else 0
end

local function reinforce(state: State, leader: string, first: boolean)
	state.wave += 1
	local zone = state.zone
	local wave = Lineup.wave(state.kind, state.wave, besiegers(state, leader))
	local side = rng:NextNumber(0, 2 * math.pi)
	local r = zone.radius + (if first then FIRST_FROM else REINFORCE_FROM)
	local seat, abreast = 0, 0
	local best = wave[1]
	for _, row in wave do
		if Lineup.power(Units.byId[row.unit]) > Lineup.power(Units.byId[best.unit]) then
			best = row
		end
		for _ = 1, row.count do
			seat += 1
			abreast = (seat // 2) * (if seat % 2 == 0 then 5 else -5) / r
			local a = side + abreast
			local u = post(state, row, seat, zone.x + math.cos(a) * r, zone.z + math.sin(a) * r)
			state.guards[u] = false
			state.guardCount += 1
		end
	end
	for id in state.army do
		local colony = if sim:friendly(leader, id) then ColonyService.resident(id) else nil
		if colony then
			colony:effect("reinforcements", {
				territory = state.def.id,
				x = zone.x + math.cos(side) * r,
				z = zone.z + math.sin(side) * r,
				left = #state.kind.reinforcements - state.wave,
				count = seat,
				unit = best.unit,
				elite = (best.boost or 1) >= WAR.ELITE,
			})
		end
	end
end

-- Fills gaps in the line-up with at most `most` new guards. Whoever already stands there and fits stays, with the
-- strength of the line-up as it is now; whoever doesn't goes.
local function man(state: State, most: number)
	local have: { [string]: { Unit } } = {}
	local taken: { [number]: boolean } = {}
	for u, posted in state.guards do
		if posted then
			have[u.def.id] = have[u.def.id] or {}
			table.insert(have[u.def.id], u)
		end
	end
	local missing: { Types.Posting } = {}
	for _, row in state.lineup do
		for _ = 1, row.count do
			local u = table.remove(have[row.unit] or {})
			if u then
				local hp, damage = Lineup.scales(row.boost)
				UnitService.scaleNpc(u, hp, damage, (row.boost or 1) >= WAR.ELITE)
				taken[u.seat] = true
			else
				table.insert(missing, row)
			end
		end
	end
	for _, list in have do
		for _, u in list do
			sim:remove(u)
		end
	end
	local seat = 0
	for i = 1, math.min(most, #missing) do
		repeat
			seat += 1
		until not taken[seat]
		state.guards[post(state, missing[i], seat)] = true
		state.guardCount += 1
	end
	state.reliefIn = state.kind.relief or 0
end

-- The fort in front of a player who never took one is a beginner's fight.
local function kindNow(state: State): Types.TerritoryKindDef
	local host = if state.def.kind == "PebbleGarrison"
		then ColonyService.bySlot(state.def.id:match("%d+$") :: string)
		else nil
	return if host
			and not host.wild
			and (host.data.stats["capture:PebbleGarrison"] or 0) == 0
		then Territories.first
		else Territories.kinds[state.def.kind]
end

local function garrison(state: State)
	dismiss(state, false)
	local kind = kindNow(state)
	if state.kind ~= kind then
		state.kind, state.lineup = kind, kind.defenders
		state.guardMax, state.strength = Lineup.count(kind.defenders), Lineup.strength(kind.defenders)
		put(state, "easy", if kind == Territories.first then true else nil)
	end
	if state.kind.matches then
		state.lineup = Lineup.garrison(state.kind, strongest())
		state.guardMax = Lineup.count(state.lineup)
		state.strength = Lineup.strength(state.lineup)
		put(state, "guards", state.lineup)
	end
	table.clear(state.army)
	state.wild, state.wave, state.gift, state.from = true, 0, nil, nil
	syncZone(state)
	put(state, "bare", nil)
	put(state, "progress", 0)
	put(state, "capturer", nil)
	man(state, math.huge)
end

-- While the fight for its circle goes on, fallen guards of the hardest place are replaced one by one, so that it can't
-- be worn down by a trickle of soldiers. Once a flag goes up, the waves take over.
local function relieve(state: State, dt: number)
	if state.kind.relief and state.wild and state.guardCount < state.guardMax and state.pub.progress == 0 then
		state.reliefIn -= dt
		if state.reliefIn <= 0 then
			man(state, 1)
		end
	end
end

-- A garrison that follows the strongest colony, or its host, is changed only while it stands there complete and nobody is
-- near.
local function refresh(state: State)
	if state.guardCount < state.guardMax or state.wave > 0 or state.zone.awakeUntil >= sim.tick then
		return
	end
	if state.kind ~= kindNow(state) then
		garrison(state)
		return
	elseif not state.kind.matches then
		return
	end
	local wanted = Lineup.strength(Lineup.garrison(state.kind, strongest()))
	if math.abs(wanted / state.strength - 1) > WAR.REFRESH then
		garrison(state)
	end
end

-- While suspended the wild garrison stays away and nobody can capture; an event boss is there instead.
function TerritoryService.suspend(id: string, suspended: boolean)
	local state = states[id]
	state.suspended = suspended
	state.quietFor = 0
	if suspended then
		TerritoryService.release(id)
		dismiss(state, true)
	end
end

---------------------------------------------------------------- raids, for RaidService

-- What a player's colony could field at its best lately, and how much of it flies.
function TerritoryService.peak(id: string): (number, number)
	local peak = peaks[id]
	if peak then
		return peak.strength, peak.air
	end
	return 0, 0
end

-- Strength of the wild ants that want this place back, the `attempt`th time in a row.
function TerritoryService.retakers(id: string, holder: string, attempt: number): { Types.Posting }
	local state = states[id]
	local retake = state.kind.retake :: Types.Retake
	local own, air = TerritoryService.peak(holder)
	local against = if state.kind.matches
		then Lineup.strength(Lineup.garrison(state.kind, strongest()))
		else own
	local share = math.min(retake.most, retake.share + retake.grows * (attempt - 1))
	local heads = math.min(retake.count[2], retake.count[1] + 2 * (attempt - 1))
	return Lineup.party(state.kind.reinforcements[1].units, heads, against * share, air, {})
end

-- They climb out of the ground beside the circle, like reinforcements, but of nobody's garrison.
function TerritoryService.assault(id: string, party: { Types.Posting }): { Unit }
	local zone = states[id].zone
	local side, r = rng:NextNumber(0, 2 * math.pi), zone.radius + REINFORCE_FROM
	local units: { Unit } = {}
	for _, row in party do
		local hp, damage = Lineup.scales(row.boost)
		for _ = 1, row.count do
			local seat = #units + 1
			local a = side + (seat // 2) * (if seat % 2 == 0 then 5 else -5) / r
			units[seat] = UnitService.spawnNpc({
				owner = "neutral",
				unit = row.unit,
				zone = zone,
				seat = seat,
				x = zone.x + math.cos(a) * r,
				z = zone.z + math.sin(a) * r,
				hpScale = hp,
				damageScale = damage,
				elite = (row.boost or 1) >= WAR.ELITE,
				raider = true,
			})
		end
	end
	return units
end

-- Whether somebody's fight for this place, or an event, leaves no room for a raid.
function TerritoryService.fought(id: string): boolean
	local state = states[id]
	return state.suspended or state.pub.contested or state.pub.capturer ~= nil
end

---------------------------------------------------------------- capturing

local function capturingElsewhere(here: State, id: string): number
	local count = 0
	for _, state in list do
		if state ~= here and state.leader == id then
			count += 1
		end
	end
	return count
end

-- Wild colonies leave alone whoever is new here, and the own mound of everyone who has not prestiged yet.
local function wildMay(state: State): boolean
	local owner = state.pub.owner
	if owner and sim.calm[owner] then
		return false
	elseif state.def.kind ~= "Home" or Bots.CAPTURE_HOMES then
		return true
	end
	local host = resident(state)
	return host ~= nil and not host.wild and not sim.calm[host.id] and Raids.isBold(host.data.prestige.level)
end

-- nil when this colony may raise a flag here, otherwise the reason to show them.
local function barred(state: State, id: string): string?
	local colony = ColonyService.resident(id)
	if not colony then
		return "gone"
	end
	if state.def.kind == "Home" and resident(state) == colony then
		return nil -- taking your own mound back is never refused
	end
	if colony.wild and not wildMay(state) then
		return "off limits"
	end
	if colony.wild and state.def.kind == "Home" then
		return nil -- it won't stay, so it needs no room for it
	end
	if state.left[id] then
		return "gone" -- its armies were called home; the rest is only passing through
	end
	if TerritoryService.countHeld(id) >= math.floor(colony:stat("conquer.cap")) then
		return "You can't hold more land. Give one up in Army to take this!"
	end
	if capturingElsewhere(state, id) >= math.floor(colony:stat("conquer.points")) then
		return "You are already capturing another place"
	end
	return nil
end

local function warn(state: State, id: string, reason: string)
	local colony = ColonyService.resident(id)
	if colony and not state.refused[id] and not state.left[id] then
		state.refused[id] = true
		colony:toast("bad", reason)
	end
end

local function flagSpeed(id: string, crew: number): number
	local colony = ColonyService.resident(id)
	local bonus = math.min(Game.CAPTURE_CREW_MAX, 1 + Game.CAPTURE_CREW_BONUS * (crew - 1))
	return if colony then colony:stat("conquer.speed") * bonus else 0
end

-- Whoever is already raising a flag keeps the claim, otherwise the biggest group does.
local function leaderOf(state: State, crowd: Crowd): string?
	local claim = state.pub.capturer
	if claim and crowd[claim] and not barred(state, claim) then
		return claim
	end
	local best: string? = nil
	for id, count in crowd do
		if not best or count > crowd[best] or (count == crowd[best] and id < best) then
			local reason = barred(state, id)
			if reason then
				warn(state, id, reason)
			else
				best = id
			end
		end
	end
	return best
end

-- How many soldiers the holder lost here lately to the winner and their friends.
local function fallenTo(state: State, winner: string): number
	local n = 0
	for id, row in state.fallen do
		if sim:friendly(winner, id) and Clock.now() - row.at < WAR.FOUGHT then
			n += row.count
		end
	end
	return n
end

local function finish(state: State, winner: string)
	local host = resident(state)
	local from = state.from or (if state.def.kind == "Home" and host then host.id else nil)
	local fallen, beaten = fallenTo(state, winner), state.wild and state.def.kind ~= "Home"
	state.from = nil
	table.clear(state.fallen)
	local gift = state.gift ~= nil and sim:friendly(winner, state.gift)
	setOwner(state, winner)
	put(state, "capturer", nil)
	dismiss(state, true)
	local colony = ColonyService.resident(winner)
	if not colony then
		return
	end
	local place = state.def.name
	if host and state.def.kind == "Home" then
		place = host.data.identity.name
		host:toast(
			"war",
			`{nameOf(winner)} has taken over your mound. March soldiers to its centre to win it back!`
		)
	end
	colony:toast("good", `Your flag flies over {place}!`)
	colony:effect("captured", { territory = state.def.id })
	if not gift then
		state.gift = nil
	end
	-- Land handed over by a friend, or picked up again before its garrison is back, was no conquest.
	if not colony.wild and not gift then
		if from or beaten then
			Bus.conquered:Fire(colony, state.def.id, from, fallen)
		end
		Bus.metric:Fire(colony, "capture", 1, state.def.kind)
	end
end

local function lower(state: State, by: string)
	local old = state.pub.owner :: string
	local loser = ColonyService.resident(old)
	local host = resident(state)
	setOwner(state, nil)
	state.quietFor, state.gift, state.from = 0, nil, old
	if state.def.kind == "Home" and host and host.id == by then
		state.from = nil
		put(state, "capturer", nil)
		host:toast("good", "Your mound is yours again!")
		if loser then
			loser:toast(
				"war",
				`{nameOf(by)} took their mound back.{if host.wild then " Your army comes home!" else ""}`
			)
			if host.wild then
				Bus.drivenOut:Fire(loser, state.def.id)
			end
		end
	elseif loser then
		loser:toast("war", `{nameOf(by)} took down your flag at {state.def.name}`)
	end
end

local function attack(state: State, leader: string, crowd: Crowd, dt: number)
	local crew = 0
	for _, count in crowd do
		crew += count
	end
	local step = dt / state.kind.captureTime * flagSpeed(leader, crew)
	local colony = if state.wild and state.def.kind == "TwigCamp" then ColonyService.resident(leader) else nil
	local newcomer = colony ~= nil and not colony.wild and (colony.data.stats.capture or 0) == 0
	if newcomer then
		step *= Territories.FIRST_FLAG
		-- they are told what a wave is, so the flag does not finish before it has been fought
		local coming = false
		for _, posted in state.guards do
			coming = coming or not posted
		end
		coming = coming and state.waited < FIRST_WAIT
		put(state, "wave", if coming then true else nil)
		if coming then
			state.waited += dt
			return
		end
	end
	local pub = state.pub
	if pub.owner then
		if pub.capturer ~= leader then
			put(state, "capturer", leader)
			local owner = ColonyService.resident(pub.owner)
			local raider = ColonyService.resident(leader)
			if owner and not (raider and raider.wild) then -- raids are announced by RaidService
				local place = if state.def.kind == "Home" then "the mound you occupy" else state.def.name
				owner:toast("war", `{nameOf(leader)} is attacking {place}!`)
			end
		end
		put(state, "progress", math.max(0, pub.progress - step))
		if pub.progress <= 0 then
			lower(state, leader)
		end
		return
	end
	if pub.capturer ~= leader and pub.progress > 0 then
		put(state, "progress", math.max(0, pub.progress - step)) -- another colony's half-raised flag comes down first
		return
	end
	if pub.capturer ~= leader then
		put(state, "capturer", leader)
		local host = resident(state)
		if host and state.def.kind == "Home" then
			host:toast("war", `{nameOf(leader)} is raiding your mound!`)
		end
	end
	put(state, "progress", math.min(1, pub.progress + step))
	local waves = #state.kind.reinforcements
	if pub.progress >= 1 then
		finish(state, leader)
	elseif state.wild and state.wave < waves and pub.progress >= (state.wave + 1) / (waves + 1) then
		reinforce(state, leader, newcomer)
	end
end

-- Wild ants have come to win a place back from its holder. Their garrison returns the moment the flag is down.
local function reclaim(state: State, dt: number)
	local pub = state.pub
	put(state, "capturer", "neutral")
	put(state, "progress", math.max(0, pub.progress - dt / state.kind.captureTime))
	if pub.progress <= 0 then
		local loser = ColonyService.resident(pub.owner :: string)
		setOwner(state, nil)
		garrison(state)
		if loser then
			loser:toast("war", `The wild ants took back {state.def.name}`)
		end
	end
end

-- Nobody is attacking: a holder's flag climbs back up, an unfinished one slides down.
local function settle(state: State, dt: number)
	local pub = state.pub
	local step = dt / state.kind.captureTime * Game.CAPTURE_DECAY
	if pub.owner then
		if pub.progress < 1 then
			put(state, "progress", math.min(1, pub.progress + step))
		end
		put(state, "capturer", nil)
	elseif pub.progress > 0 then
		put(state, "progress", math.max(0, pub.progress - step))
	else
		state.wave, state.waited = 0, 0
		put(state, "wave", nil)
		table.clear(state.army)
		put(state, "capturer", nil)
		if state.def.kind == "Home" then
			state.from = nil -- its resident controls it again
		end
	end
end

-- Posted guards must fall before a flag goes up; reinforcements only count once they reach the circle.
local function guarded(state: State): boolean
	local zone = state.zone
	for u, posted in state.guards do
		if posted or (u.x - zone.x) ^ 2 + (u.z - zone.z) ^ 2 <= zone.radius * zone.radius then
			return true
		end
	end
	return false
end

-- Keeps the books on who has how much of an army ordered here.
local function count(state: State, army: { [string]: Force })
	for id, siege in state.army do
		if not army[id] then
			siege.now = 0
		end
	end
	for id, force in army do
		local siege = state.army[id]
		if not siege then
			siege = { now = 0, most = 0, air = 0 }
			state.army[id] = siege
		end
		siege.now = math.sqrt(force.dps * force.health)
		siege.air = force.flying / force.health
		siege.most = math.max(siege.most, siege.now)
	end
end

-- Soldiers of protected colonies can't be fought, so where other players meet they are only onlookers, and of several
-- protected colonies on wild land only one counts. What a colony holds itself it defends like anyone else.
local function withoutOnlookers(state: State, crowd: Crowd): Crowd
	local holder = state.zone.owner
	local people, guests = holder ~= nil and ColonyService.byId(holder) ~= nil, 0
	for id in crowd do
		if not sim.shielded[id] then
			people = people or ColonyService.byId(id) ~= nil
		elseif id ~= holder then
			guests += 1
		end
	end
	if guests == 0 or (guests == 1 and not people) then
		return crowd
	end
	local first: string? = nil
	if not people then
		for id, count in crowd do
			if
				sim.shielded[id]
				and (not first or count > crowd[first] or (count == crowd[first] and id < first))
			then
				first = id
			end
		end
		local claim = state.pub.capturer
		first = if claim and crowd[claim] and sim.shielded[claim] then claim else first
	end
	local out: Crowd = {}
	for id, count in crowd do
		if not sim.shielded[id] or id == holder or id == first then
			out[id] = count
		else
			warn(state, id, "Others are here. While protected, your soldiers stand aside")
		end
	end
	return out
end

-- `enemies` counts event creatures standing here, `army` everyone with orders to be here, `intruders` wild ants that want
-- the place back.
local function update(
	state: State,
	crowd: Crowd,
	enemies: number,
	army: { [string]: Force }?,
	intruders: number,
	dt: number
)
	local pub = state.pub
	local safe = state.zone.safeFor
	if safe then
		crowd = { [safe] = crowd[safe] }
	else
		crowd = withoutOnlookers(state, crowd)
	end
	local controller = state.zone.owner
	local defenders = state.guardCount + enemies
	if controller then
		defenders += crowd[controller] or 0
	end
	put(state, "defenders", defenders)

	local visitors = next(crowd) ~= nil
	local controllerSide, contested = false, false
	for id in crowd do
		if controller and sim:friendly(controller, id) then
			controllerSide = true
		end
		for other in crowd do
			contested = contested or not sim:friendly(id, other)
		end
	end
	if not visitors then
		state.refused = {}
	elseif army and not controller then
		count(state, army)
	end
	local blocked = enemies > 0 or state.suspended or guarded(state)
	put(state, "contested", contested or (visitors and blocked and pub.progress > 0))

	if state.def.kind == "Home" and not resident(state) then
		return
	end
	state.leader = nil
	if intruders > 0 and pub.owner then
		put(state, "contested", visitors)
		if not visitors then
			reclaim(state, dt)
		end
	elseif not contested and not (visitors and blocked) then
		local leader = if visitors and not controllerSide then leaderOf(state, crowd) else nil
		state.leader = leader
		if leader then
			attack(state, leader, crowd, dt)
		else
			settle(state, dt)
		end
	end

	if pub.owner then
		state.held += dt
		if state.held >= HOLD_REPORT then
			state.held -= HOLD_REPORT
			local holder = ColonyService.resident(pub.owner)
			if holder and not holder.wild then
				Bus.metric:Fire(holder, "hold", HOLD_REPORT, state.def.kind)
			end
		end
	elseif visitors then
		state.quietFor = 0
		if guarded(state) and not state.suspended then
			relieve(state, dt)
		end
	elseif not state.suspended and (state.guardCount < state.guardMax or state.wave > 0) then
		state.quietFor += dt
		if state.quietFor >= state.kind.respawn then
			garrison(state)
		end
	end
end

-- The first soldier lost over a wild place: from now on see whether the others live.
local function mourn(state: State, id: string)
	local colony = ColonyService.byId(id)
	if state.attacks[id] or state.pub.owner or state.def.kind == "Home" or not colony or colony.wild then
		return
	end
	local party: { Unit } = {}
	for _, u in sim.units do
		if u.alive and u.owner == id and u.goal == state.zone and not u.conjured and not u.master then
			table.insert(party, u)
		end
	end
	state.attacks[id] = { party = party, size = #party + 1, told = false }
end

-- Tells a colony when nearly everyone it sent to a wild place has fallen, once per attack.
local function grieve(state: State)
	for id, attack in state.attacks do
		local colony = ColonyService.byId(id)
		local ordered = false
		if colony and not state.pub.owner then
			for _, army in colony.data.armies do
				ordered = ordered or army.target == state.def.id
			end
		end
		if not colony or not ordered then
			state.attacks[id] = nil
		elseif not attack.told and attack.size > 1 and state.guardCount > 0 then
			local left = 0
			for _, u in attack.party do
				left += if u.alive then 1 else 0
			end
			if left <= attack.size * WAR.BEATEN then
				attack.told = true
				colony:effect("beaten", { territory = state.def.id })
			end
		end
	end
end

local function step(dt: number)
	local armies: { [string]: { [string]: Force } } = {}
	local crowds: { [string]: Crowd } = {}
	local enemies: { [string]: number } = {}
	local intruders: { [string]: number } = {}
	for _, u in sim.units do
		local zone = u.zone
		if not u.alive or u.conjured then
			continue
		end
		local goal = u.goal
		if u.player and goal and not goal.owner then -- only wild land sends reinforcements
			local army = armies[goal.id] or {}
			armies[goal.id] = army
			local force = army[u.owner] or { dps = 0, health = 0, flying = 0 }
			army[u.owner] = force
			local worth = Units.worth(u.def.id)
			force.dps += u.damage / u.def.cooldown * worth
			force.health += u.maxHp * worth
			force.flying += if u.air then u.maxHp * worth else 0
		end
		if u.player and zone then
			local crowd = crowds[zone.id]
			if not crowd then
				crowd = {}
				crowds[zone.id] = crowd
			end
			crowd[u.owner] = (crowd[u.owner] or 0) + 1
		elseif u.owner == "event" and goal then
			enemies[goal.id] = (enemies[goal.id] or 0) + 1
		elseif u.raider and goal and (u.x - goal.x) ^ 2 + (u.z - goal.z) ^ 2 <= goal.radius ^ 2 then
			intruders[goal.id] = (intruders[goal.id] or 0) + 1
		end
	end
	local now = Clock.now()
	for _, state in list do
		for id, at in state.left do
			if at <= now then
				forgive(state, id)
			end
		end
		local id = state.def.id
		grieve(state)
		update(state, crowds[id] or {}, enemies[id] or 0, armies[id], intruders[id] or 0, dt)
		local host = if state.def.kind == "Home" then resident(state) else nil
		if host then
			UnitService.setRally(host, state.pub.owner ~= nil or state.pub.capturer ~= nil)
		end
	end
end

---------------------------------------------------------------- lifecycle

-- Whether this colony is so much stronger than the one it wants to attack that it has to leave them their front camp.
function TerritoryService.outclasses(colony: Colony, victim: Colony): boolean
	local mine, theirs = peaks[colony.id], peaks[victim.id]
	return mine ~= nil
		and theirs ~= nil
		and mine.strength > Game.BULLY * math.max(Game.BULLY_FLOOR, theirs.strength)
end

-- True when the colony may send soldiers there; otherwise false and the reason. With `defy` a protected colony may go
-- where that ends its protection.
function TerritoryService.canTarget(colony: Colony, id: string, defy: boolean?): (boolean, string?)
	local state = states[id]
	local host = resident(state)
	if state.def.kind == "Home" and not host then
		return false, "Nobody lives in that mound"
	end
	if colony.wild and not wildMay(state) then
		return false, "Wild colonies leave that alone"
	end
	local safe = state.zone.safeFor
	if safe and safe ~= colony.id then
		return false, Protection.sign(state.pub.protectedUntil or 0, Clock.now())
	end
	local pause = state.left[colony.id]
	local owner = state.pub.owner
	if pause and not (owner and sim:friendly(colony.id, owner)) then
		return false, `You gave this up. Try again in {Format.time(math.max(1, pause - Clock.now()))}`
	end
	if state.def.kind == "TwigCamp" and host and owner == host.id and not host.wild and not colony.wild then
		if not sim:friendly(colony.id, host.id) and TerritoryService.outclasses(colony, host) then
			return false, `{host.displayName} is far weaker. Leave them their camp`
		end
	end
	if not defy and sim.shielded[colony.id] and Protection.isAttack(World.root, colony.id, id) then
		return false, Protection.ENDS
	end
	return true
end

function TerritoryService.Init()
	UnitService.onDied(function(u, killer)
		local at = u.zone and states[u.zone.id] or (u.goal and states[u.goal.id])
		if killer and u.player and at and (u.owner == at.zone.owner or u.owner == at.from) then
			local now = Clock.now()
			local row = at.fallen[killer]
			local before = if row and now - row.at < WAR.FOUGHT then row.count else 0
			at.fallen[killer] = { count = before + 1, at = now }
		end
		local besieged = if u.player and u.goal and not u.conjured then states[u.goal.id] else nil
		if besieged then -- not one of an event's outposts
			mourn(besieged, u.owner)
		end
		if u.owner == "neutral" and u.goal then
			local state = states[u.goal.id]
			if state.guards[u] ~= nil then
				state.guards[u] = nil
				state.guardCount -= 1
				state.quietFor = 0
			end
		end
	end)
	Bus.modifiers:Connect(function(colony: Colony)
		colony:derive("conquerCap", math.floor(colony:stat("conquer.cap")))
		giveUpExtra(colony)
	end)
	local function syncPlot(colony: Colony)
		for _, state in list do
			if Protection.slotOf(state.def) == colony.slot then
				syncZone(state)
			end
		end
	end
	Bus.protection:Connect(syncPlot)
	Bus.settled:Connect(function(colony: Colony)
		local camp = states["twig_" .. colony.slot]
		if sim.shielded[colony.id] then
			local holder = camp.pub.owner and ColonyService.resident(camp.pub.owner)
			if holder then
				holder:toast("info", `A new colony moved in, so {camp.def.name} was returned to it`)
			end
			if holder or camp.pub.capturer then
				TerritoryService.release(camp.def.id)
			end
		end
		syncPlot(colony)
		refreshBonuses(colony)
		syncLeft(colony.id)
	end)
	Bus.vacating:Connect(function(colony: Colony)
		peaks[colony.id] = nil -- whoever starts over is as strong as what they start with
		local freed: { [string]: boolean } = {}
		for _, state in list do
			state.army[colony.id] = nil
			local pub = state.pub
			local own = state.def.homeSlot ~= nil and tostring(state.def.homeSlot) == colony.slot
			if pub.owner == colony.id then
				freed[state.def.id] = pub.capturer == nil
			end
			if pub.owner == colony.id or (own and state.def.kind == "Home") then
				TerritoryService.release(state.def.id)
			elseif pub.capturer == colony.id then
				put(state, "capturer", nil)
				if not pub.owner then
					put(state, "progress", 0)
				end
			end
			if Protection.slotOf(state.def) == colony.slot then
				put(state, "protectedUntil", nil)
				state.zone.safeFor = nil
			end
			if own then
				if state.def.kind == "Home" then -- whoever moves in next is somebody else
					state.gift = nil
					for id in state.left do
						forgive(state, id)
					end
				end
				state.zone.owner = pub.owner
			end
		end
		Bus.landFreed:Fire(colony, freed)
	end)
end

function TerritoryService.Start()
	ColonyService.handle("GiveUpTerritory", TerritoryService.giveUp)
	local lag, look = 0, math.huge
	RunService.Heartbeat:Connect(function(dt: number)
		lag += dt
		look += dt
		if look >= WAR.LOOK then
			look = 0
			remember()
			for _, state in list do
				if state.wild and not state.suspended and state.def.kind ~= "Home" then
					refresh(state)
				end
			end
		end
		if lag >= STEP - 1e-6 then
			local elapsed = math.min(lag, 1)
			lag = 0
			step(elapsed)
		end
	end)
end
return TerritoryService
