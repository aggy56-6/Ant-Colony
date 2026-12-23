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
local Game = require(Shared.Config.Game)
local Territories = require(Shared.Config.Territories)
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
	guardMax: number,
	wild: boolean, -- not held by anyone since its garrison last stood here
	wave: number, -- reinforcements sent against the flag now going up
	leader: string?, -- player moving the flag right now
	quietFor: number, -- seconds an unheld territory has gone without visitors while short of guards
	held: number, -- seconds held since the last "hold" metric
	suspended: boolean, -- an event boss has the place
	refused: { [string]: boolean }, -- players already told why they can't capture here
	left: { [string]: number }, -- owner ids that gave it up -> when they may take it again
	gift: string?, -- who gave it up, while neither its garrison nor an attacker has made it a fight again
}
type Crowd = { [string]: number } -- owner id -> units standing in the zone

local STEP = 0.25
local REINFORCE_FROM = 26 -- studs outside the circle; inside the leash of the soldiers holding it
local HOLD_REPORT = 5 -- seconds between "hold" metrics

local TerritoryService = {}
local sim = UnitService.sim
local states: { [string]: State } = {}
local list: { State } = {}
local rng = Random.new()

for _, def in Territories.list do
	local guardMax = 0
	for _, row in Territories.kinds[def.kind].defenders do
		guardMax += row.count
	end
	local state: State = {
		def = def,
		kind = Territories.kinds[def.kind],
		zone = sim.zones[def.id],
		pub = World.root.territories[def.id],
		guards = {},
		guardCount = 0,
		guardMax = guardMax,
		wild = true,
		wave = 0,
		quietFor = math.huge,
		held = 0,
		suspended = false,
		refused = {},
		left = {},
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

-- The zone's controller decides whose marchers may cut through it.
local function syncZone(state: State)
	local owner = state.pub.owner
	if not owner and state.def.kind == "Home" then
		local host = resident(state)
		owner = if host then host.id else nil
	end
	state.zone.owner = owner
	local safe = state.pub.protectedUntil ~= nil and resident(state) or nil
	state.zone.safeFor = if safe then safe.id else nil
end

local function setOwner(state: State, owner: string?)
	local old = state.pub.owner
	if old == owner then
		return
	end
	put(state, "owner", owner)
	state.held = 0
	state.wild = state.wild and not owner
	state.refused = {}
	syncZone(state)
	for _, id in { old :: any, owner :: any } do
		local colony = ColonyService.resident(id)
		if colony then
			refreshBonuses(colony)
		end
	end
	Bus.territoryChanged:Fire(state.def.id, owner, old)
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
	local host = if state.def.kind == "Home" then resident(state) else nil
	if host then
		host:toast("good", `{colony.displayName} left your mound. It's yours again!`)
	end
	if attacker and attacker ~= host then
		attacker:toast("good", `{colony.displayName} gave up {state.def.name}. Raise your flag!`)
	end
	return true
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

local function reinforce(state: State, leader: string)
	state.wave += 1
	local zone = state.zone
	local side = rng:NextNumber(0, 2 * math.pi)
	local r = zone.radius + REINFORCE_FROM
	local seat, abreast = 0, 0
	for _, row in state.kind.reinforcements[state.wave] do
		for _ = 1, row.count do
			seat += 1
			abreast = (seat // 2) * (if seat % 2 == 0 then 5 else -5) / r
			local u = UnitService.spawnNpc({
				owner = "neutral",
				unit = row.unit,
				zone = zone,
				seat = seat,
				x = zone.x + math.cos(side + abreast) * r,
				z = zone.z + math.sin(side + abreast) * r,
			})
			state.guards[u] = false
			state.guardCount += 1
		end
	end
	local colony = ColonyService.resident(leader)
	if colony then
		colony:effect("reinforcements", {
			territory = state.def.id,
			x = zone.x + math.cos(side) * r,
			z = zone.z + math.sin(side) * r,
			left = #state.kind.reinforcements - state.wave,
		})
	end
end

local function garrison(state: State)
	local have: { [string]: number } = {}
	dismiss(state, false)
	state.wild, state.wave, state.gift = true, 0, nil
	put(state, "progress", 0)
	put(state, "capturer", nil)
	for u in state.guards do
		have[u.def.id] = (have[u.def.id] or 0) + 1
	end
	local seat = 0
	for _, row in state.kind.defenders do
		for i = 1, row.count do
			seat += 1
			if i > (have[row.unit] or 0) then
				local u = UnitService.spawnNpc({
					owner = "neutral",
					unit = row.unit,
					zone = state.zone,
					seat = seat,
				})
				state.guards[u] = true
				state.guardCount += 1
			end
		end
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

-- Wild colonies leave alone whoever is new here, and, unless Config/Bots says otherwise, everyone's own mound.
local function wildMay(state: State): boolean
	local owner = state.pub.owner
	return not (owner and sim.calm[owner]) and (state.def.kind ~= "Home" or Bots.CAPTURE_HOMES)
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
	if state.left[id] then
		return "gone" -- its armies were called home; the rest is only passing through
	end
	if TerritoryService.countHeld(id) >= math.floor(colony:stat("conquer.cap")) then
		return "You can't hold more land. Give one up in the war room to take this!"
	end
	if capturingElsewhere(state, id) >= math.floor(colony:stat("conquer.points")) then
		return "Your colony is busy claiming another territory"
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

local function finish(state: State, winner: string)
	local host = resident(state)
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
			"bad",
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
		Bus.metric:Fire(colony, "capture", 1, state.def.kind)
	end
end

local function lower(state: State, by: string)
	local old = state.pub.owner :: string
	local loser = ColonyService.resident(old)
	local host = resident(state)
	setOwner(state, nil)
	state.quietFor, state.gift = 0, nil
	if state.def.kind == "Home" and host and host.id == by then
		put(state, "capturer", nil)
		host:toast("good", "Your mound is yours again!")
		if loser then
			loser:toast("bad", `{nameOf(by)} drove you out of their mound`)
		end
	elseif loser then
		loser:toast("bad", `{nameOf(by)} took down your flag at {state.def.name}`)
	end
end

local function attack(state: State, leader: string, crowd: Crowd, dt: number)
	local crew = 0
	for _, count in crowd do
		crew += count
	end
	local step = dt / state.kind.captureTime * flagSpeed(leader, crew)
	local pub = state.pub
	if pub.owner then
		if pub.capturer ~= leader then
			put(state, "capturer", leader)
			local owner = ColonyService.resident(pub.owner)
			if owner then
				local place = if state.def.kind == "Home" then "the mound you occupy" else state.def.name
				owner:toast("bad", `{nameOf(leader)} is attacking {place}!`)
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
			host:toast("bad", `{nameOf(leader)} is raiding your mound!`)
		end
	end
	put(state, "progress", math.min(1, pub.progress + step))
	local waves = #state.kind.reinforcements
	if pub.progress >= 1 then
		finish(state, leader)
	elseif state.wild and state.wave < waves and pub.progress >= (state.wave + 1) / (waves + 1) then
		reinforce(state, leader)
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
		state.wave = 0
		put(state, "capturer", nil)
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

-- `enemies` counts event creatures standing here.
local function update(state: State, crowd: Crowd, enemies: number, dt: number)
	local pub = state.pub
	local safe = state.zone.safeFor
	if safe then
		crowd = { [safe] = crowd[safe] }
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
	end
	local blocked = enemies > 0 or state.suspended or guarded(state)
	put(state, "contested", contested or (visitors and blocked and pub.progress > 0))

	if state.def.kind == "Home" and not resident(state) then
		return
	end
	state.leader = nil
	if not contested and not (visitors and blocked) then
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
	elseif not state.suspended and (state.guardCount < state.guardMax or state.wave > 0) then
		state.quietFor += dt
		if state.quietFor >= state.kind.respawn then
			garrison(state)
		end
	end
end

local function step(dt: number)
	local crowds: { [string]: Crowd } = {}
	local enemies: { [string]: number } = {}
	for _, u in sim.units do
		local zone = u.zone
		if not u.alive then
			continue
		elseif u.player and zone then
			local crowd = crowds[zone.id]
			if not crowd then
				crowd = {}
				crowds[zone.id] = crowd
			end
			crowd[u.owner] = (crowd[u.owner] or 0) + 1
		elseif u.owner == "event" and u.goal then
			enemies[u.goal.id] = (enemies[u.goal.id] or 0) + 1
		end
	end
	local now = Clock.now()
	for _, state in list do
		if state.pub.protectedUntil and state.pub.protectedUntil <= now then
			put(state, "protectedUntil", nil)
			syncZone(state)
		end
		for id, at in state.left do
			if at <= now then
				forgive(state, id)
			end
		end
		update(state, crowds[state.def.id] or {}, enemies[state.def.id] or 0, dt)
		local host = if state.def.kind == "Home" then resident(state) else nil
		if host then
			UnitService.setRally(host, state.pub.owner ~= nil or state.pub.capturer ~= nil)
		end
	end
end

---------------------------------------------------------------- lifecycle

-- True when `id` may send soldiers there; otherwise false and the reason.
function TerritoryService.canTarget(colony: Colony, id: string): (boolean, string?)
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
		return false, "That camp shelters a new colony. Try again later"
	end
	local pause = state.left[colony.id]
	local owner = state.pub.owner
	if pause and not (owner and sim:friendly(colony.id, owner)) then
		return false, `You gave this up. Try again in {Format.time(math.max(1, pause - Clock.now()))}`
	end
	return true
end

function TerritoryService.Init()
	UnitService.onDied(function(u)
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
	Bus.settled:Connect(function(colony: Colony)
		local camp = states["twig_" .. colony.slot]
		if colony.data.protectedUntil > Clock.now() then
			local holder = camp.pub.owner and ColonyService.resident(camp.pub.owner)
			if holder then
				holder:toast("info", `A new colony moved in, so {camp.def.name} was returned to it`)
			end
			if holder or camp.pub.capturer then
				TerritoryService.release(camp.def.id)
			end
			put(camp, "protectedUntil", colony.data.protectedUntil)
		end
		syncZone(camp)
		syncZone(states["home_" .. colony.slot])
		refreshBonuses(colony)
		syncLeft(colony.id)
	end)
	Bus.vacating:Connect(function(colony: Colony)
		for _, state in list do
			local pub = state.pub
			local own = state.def.homeSlot ~= nil and tostring(state.def.homeSlot) == colony.slot
			if pub.owner == colony.id or (own and state.def.kind == "Home") then
				TerritoryService.release(state.def.id)
			elseif pub.capturer == colony.id then
				put(state, "capturer", nil)
				if not pub.owner then
					put(state, "progress", 0)
				end
			end
			if own then
				put(state, "protectedUntil", nil)
				if state.def.kind == "Home" then -- whoever moves in next is somebody else
					state.gift = nil
					for id in state.left do
						forgive(state, id)
					end
				end
				state.zone.safeFor = nil
				state.zone.owner = pub.owner
			end
		end
	end)
end

function TerritoryService.Start()
	ColonyService.handle("GiveUpTerritory", TerritoryService.giveUp)
	local lag = 0
	RunService.Heartbeat:Connect(function(dt: number)
		lag += dt
		if lag >= STEP - 1e-6 then
			local elapsed = math.min(lag, 1)
			lag = 0
			step(elapsed)
		end
	end)
end
return TerritoryService
