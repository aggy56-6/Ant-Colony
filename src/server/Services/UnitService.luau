--!strict
-- Runs the war simulation: hatches soldiers from barracks, keeps their stats current, and streams units to clients.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent

local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Mutations = require(Shared.Config.Mutations)
local Shop = require(Shared.Config.Shop)
local Spells = require(Shared.Config.Spells)
local Territories = require(Shared.Config.Territories)
local Clock = require(Shared.Util.Clock)
local Units = require(Shared.Config.Units)
local Grid = require(Shared.Logic.Grid)
local Protection = require(Shared.Logic.Protection)
local Net = require(Shared.Net)
local UnitCodec = require(Shared.Net.UnitCodec)
local Bus = require(Server.Bus)
local World = require(Server.World)
local Combat = require(Server.Sim.Combat)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony
type Unit = Combat.Unit
type Zone = Combat.Zone

type Barracks = {
	uid: string,
	def: Types.BuildingDef,
	unit: Types.UnitDef,
	alive: number,
	nextAt: number,
	mutation: string?,
}
type Force = {
	barracks: { [string]: Barracks },
	waits: { [string]: number }, -- by building id: when one put back after being taken away hatches again
	order: { Barracks }, -- strongest first, so they fill the soldier cap first
	units: { Unit },
	seats: { [number]: boolean },
	turrets: { string },
	rally: boolean, -- home is under attack: resting soldiers gather on the mound
	toughest: number, -- health of its strongest soldier, which its supports and champions grow with
	fiercest: number, -- damage per second of its best one, for the champions
}
export type Npc = {
	owner: string, -- "neutral" or "event"
	unit: string,
	zone: Zone,
	seat: number,
	x: number?, -- where it appears; at its post if left out
	z: number?,
	hpScale: number?,
	damageScale: number?,
	elite: boolean?, -- drawn bigger and darker
	raider: boolean?, -- came to win the place back
}
-- A soldier of a wild colony's war party. It belongs to no barracks and fills no soldier cap.
export type Raider = {
	colony: Colony,
	unit: string,
	seat: number,
	x: number,
	z: number,
	goal: Zone,
	hpScale: number,
	damageScale: number,
	speed: number,
	elite: boolean,
	keeper: boolean?, -- one that guards its own mound instead
}

local STEP = 1 / Game.SIM_HZ
local SNAPSHOT = 1 / Game.SNAPSHOT_HZ
local HOME_REGION = 125 -- defenders cover the whole plot, corner to corner of the owned front
local SPAWNS_PER_PACKET = 500
local REFRESH = 12 -- units re-sent each snapshot even if nothing changed, in case a packet was lost
local MAX_SHOTS = 220 -- 4 bytes each
local SLOT_OF = { neutral = 0, event = 7 } :: { [string]: number }

local UnitService = {}
local sim = Combat.new(World.root.allies)
UnitService.sim = sim
local deathHandlers: { (Unit, string?) -> () } = {}

for _, def in Territories.list do
	local p = def.position
	sim:addZone(def.id, p.X, p.Z, def.radius, if def.kind == "Home" then HOME_REGION else nil)
end

local forces: { [string]: Force } = {} -- by owner id
local byNid: { [number]: Unit } = {}
local elites: { [Unit]: boolean } = {}
local lastNid = 0
local spawnQueue: { Unit } = {}
local deathQueue: { number } = {}
local turretQueue: { { slot: string, uid: string, target: number } } = {}
local sequence = 0
local refreshAt = 0

-- Ids are handed out in order, so one comes back only after 65,000 other hatchings.
local function newNid(): number
	repeat
		lastNid = lastNid % 65535 + 1
	until not byNid[lastNid]
	return lastNid
end

local function homeZone(colony: Colony): Zone
	return sim.zones["home_" .. colony.slot]
end

---------------------------------------------------------------- stats

-- Bonus from war markers and domes around a barracks; only the best of each kind counts.
local function auraBonus(colony: Colony, uid: string, stat: string): number
	local buildings = colony.data.buildings
	local mine = buildings[uid]
	local best: { [string]: number } = {}
	for _, b in buildings do
		local def = Buildings.byId[b.id]
		local aura = def and def.aura
		if
			aura
			and b.built
			and aura.stat == stat
			and Grid.distance(Buildings.byId, mine, b) <= aura.radius
		then
			best[b.id] = math.max(best[b.id] or 0, aura.pct)
		end
	end
	local total = 1
	for _, pct in best do
		total += pct
	end
	return total
end

local function champion(def: Types.UnitDef): boolean
	local power = Units.powers[def.id]
	return power ~= nil and power.kind == "champion"
end

-- The soldiers of the tutorial's own barracks keep nobody waiting before the first camp is taken; all others are as ever.
local function green(colony: Colony, building: string): boolean
	return building == Shop.tutorialGive.barracks
		and not colony.wild
		and (colony.data.stats.capture or 0) == 0
		and Protection.learning(colony.data)
end
local function pause(colony: Colony, def: Types.BuildingDef): number
	local usual = def.spawnInterval or 10
	return if green(colony, def.id) then math.min(usual, Territories.FIRST_HATCH) else usual
end
-- The bar on the tutorial's card.
local function showHatching(colony: Colony, barracks: Barracks)
	if green(colony, barracks.def.id) and barracks.alive < (barracks.def.squad or 1) then
		local now, wait = Clock.now(), math.max(0, barracks.nextAt - sim.time)
		local old = colony.data.derived.hatching
		if not old or math.abs(old.ends - (now + wait)) > 0.5 then
			colony:derive("hatching", { from = now, ends = now + wait })
		end
	elseif colony.data.derived.hatching then
		colony:derive("hatching", nil)
	end
end

local function statsOf(colony: Colony, uid: string, def: Types.UnitDef): Combat.Stats
	local mutation = Mutations.byId[colony.data.buildings[uid].mutation or ""]
	local mutated = if mutation then mutation.soldiers else 1
	local health = colony:stat("unit.hp", def.class, def.hp)
	local damage = colony:stat("unit.damage", def.class, def.damage)
	if champion(def) then
		local force, share = forces[colony.id], Units.powers[def.id].share :: number
		health = math.max(health, force.toughest * share)
		damage = math.max(damage, force.fiercest * share * def.cooldown)
	elseif def.class == "support" then
		-- a drummer is worth having beside giants only if it lives as long as they do; a medic heals more with it
		health = math.max(health, forces[colony.id].toughest * Units.SUPPORT_SHARE)
	end
	return {
		hp = health * auraBonus(colony, uid, "unit.hp") * mutated,
		damage = damage * auraBonus(colony, uid, "unit.damage") * mutated,
		range = colony:stat("unit.range", def.class, def.range),
		speed = colony:stat("unit.speed", def.class, def.speed)
			* (if green(colony, colony.data.buildings[uid].id) then Territories.FIRST_RUN else 1),
	}
end

-- Who makes room for whom when there are more barracks than the soldier cap allows. A support serves the whole army,
-- so it never has to go for one more fighter; a champion outranks every fighter by definition.
local function rank(def: Types.UnitDef): number
	return if def.class == "support" or champion(def) then math.huge else def.tier
end

local function weakestOf(force: Force): Unit?
	local weakest: Unit? = nil
	for _, u in force.units do
		if not weakest or rank(u.def) < rank(weakest.def) then
			weakest = u
		end
	end
	return weakest
end

-- A smaller cap applies at once, so a queen can't be crowned just to hatch extra soldiers. The weakest go first.
local function disband(force: Force, cap: number)
	while #force.units > cap do
		sim:remove(weakestOf(force) :: Unit)
	end
end

local function restat(colony: Colony)
	local force = forces[colony.id]
	if not force then
		return
	end
	force.toughest, force.fiercest = 0, 0
	for _, barracks in force.order do
		local def = barracks.unit
		if def.class ~= "support" and not champion(def) then
			force.toughest = math.max(force.toughest, colony:stat("unit.hp", def.class, def.hp))
			force.fiercest =
				math.max(force.fiercest, colony:stat("unit.damage", def.class, def.damage) / def.cooldown)
		end
	end
	local cache: { [string]: Combat.Stats } = {}
	for _, u in force.units do
		local uid = u.barracks :: string
		if colony.data.buildings[uid] then
			cache[uid] = cache[uid] or statsOf(colony, uid, u.def)
			sim:setStats(u, cache[uid])
		end
	end
	for _, uid in force.turrets do
		sim.turrets[colony.slot .. ":" .. uid].damage = colony:stat("unit.damage", nil, Units.turret.damage)
	end
	local cap = math.floor(colony:stat("soldiers.cap"))
	colony:derive("soldierCap", cap)
	local power = math.round((UnitService.strength(colony)))
	colony:derive("power", power)
	if ColonyService.get(colony.player) == colony and power > (colony.data.stats.power or 0) then
		colony:set({ "stats", "power" }, power) -- the most a player ever had, which opens the Ant Games
	end
	disband(force, cap)
end

---------------------------------------------------------------- barracks

-- Soldiers rest in a loose group outside their barracks' door.
local function restSpot(colony: Colony, uid: string, seat: number): (number, number)
	local b = colony.data.buildings[uid]
	local def = Buildings.get(b.id)
	local p = Territories.plotCFrame(tonumber(colony.slot) :: number)
		* Grid.localCFrame(def, b.x, b.z, b.rot)
		* Vector3.new(0, 0, -def.size[2] * Game.TILE / 2 - 5)
	local a = seat * 2.4
	return p.X + math.cos(a) * 3, p.Z + math.sin(a) * 3
end

local function armyOf(colony: Colony, uid: string): string
	local key = colony.data.assign[uid]
	return if key and colony.data.armies[key] then key else "1"
end

-- Where a soldier of this army should stand: its target, or the mound when it is under attack.
local function goalOf(colony: Colony, key: string): Zone?
	local army = colony.data.armies[key]
	local target = army and army.target
	local zone = target and sim.zones[target]
	if zone then
		return zone
	end
	return if forces[colony.id].rally then homeZone(colony) else nil
end

local function hatch(colony: Colony, force: Force, barracks: Barracks)
	local seat = 1
	while force.seats[seat] do
		seat += 1
	end
	force.seats[seat] = true
	local x, z = restSpot(colony, barracks.uid, seat)
	local army = armyOf(colony, barracks.uid)
	local nid = newNid()
	local u = sim:spawn({
		nid = nid,
		owner = colony.id,
		player = true,
		slot = tonumber(colony.slot) :: number,
		def = barracks.unit,
		stats = statsOf(colony, barracks.uid, barracks.unit),
		x = x,
		z = z,
		army = tonumber(army) :: number,
		barracks = barracks.uid,
		seat = seat,
		home = homeZone(colony),
		goal = goalOf(colony, army),
	})
	byNid[nid] = u
	table.insert(force.units, u)
	table.insert(spawnQueue, u)
	barracks.alive += 1
end

local function hatchAll(now: number)
	for _, colony in ColonyService.everyone() do
		local force = forces[colony.id]
		if force then
			local cap = colony.data.derived.soldierCap
			for _, barracks in force.order do
				if barracks.alive < (barracks.def.squad or 1) and now >= barracks.nextAt then
					if #force.units >= cap then
						-- better soldiers replace weaker ones, or a full colony could never upgrade its army
						local weakest = weakestOf(force)
						if not weakest or rank(weakest.def) >= rank(barracks.unit) then
							break
						end
						sim:remove(weakest)
					end
					barracks.nextAt = now + pause(colony, barracks.def)
					hatch(colony, force, barracks)
				end
				if barracks.def.id == Shop.tutorialGive.barracks then
					showHatching(colony, barracks)
				end
			end
			colony:derive("soldiers", #force.units)
		end
	end
end

-- Brings barracks, turrets and living units in line with the colony's buildings.
local function rescan(colony: Colony)
	local force = forces[colony.id]
	if not force then
		return
	end
	local buildings = colony.data.buildings
	for uid, gone in force.barracks do
		if not (buildings[uid] and buildings[uid].built) then
			force.barracks[uid] = nil
			-- a finished one stands again at once; that must not be a quicker way to a fresh soldier
			force.waits[gone.def.id] = sim.time + (gone.def.spawnInterval or 10)
			for _, u in table.clone(force.units) do
				if u.barracks == uid then
					sim:remove(u)
				end
			end
		end
	end
	local reload: { [string]: number } = {}
	for _, uid in force.turrets do
		local key = colony.slot .. ":" .. uid
		reload[key] = sim.turrets[key].readyAt
		sim.turrets[key] = nil
	end
	force.turrets = {}
	force.order = {}
	for uid, b in buildings do
		local def = Buildings.byId[b.id]
		if not (def and b.built) then
			continue
		end
		if def.unit then
			local barracks = force.barracks[uid]
			if not barracks then
				barracks = {
					uid = uid,
					def = def,
					unit = Units.byId[def.unit],
					alive = 0,
					nextAt = force.waits[def.id]
						or if green(colony, def.id) then sim.time + pause(colony, def) else 0,
					mutation = b.mutation,
				}
				force.barracks[uid] = barracks
			elseif barracks.mutation ~= b.mutation then
				barracks.mutation = b.mutation
				for _, u in force.units do
					if u.barracks == uid then
						table.insert(spawnQueue, u) -- a repeated spawn updates the client's copy
					end
				end
			end
			table.insert(force.order, barracks)
		elseif def.tag == "turret" then
			local at = Territories.plotCFrame(tonumber(colony.slot) :: number)
				* Grid.localCFrame(def, b.x, b.z, b.rot).Position
			local key = colony.slot .. ":" .. uid
			table.insert(force.turrets, uid)
			sim.turrets[key] = {
				owner = colony.id,
				x = at.X,
				z = at.Z,
				damage = Units.turret.damage,
				range = Units.turret.range,
				cooldown = Units.turret.cooldown,
				readyAt = reload[key] or 0, -- moving things about must not reload it
			}
		end
	end
	table.sort(force.order, function(a, b)
		local x, y = rank(a.unit), rank(b.unit)
		if x ~= y then
			return x > y
		elseif a.def.order ~= b.def.order then
			return a.def.order > b.def.order
		end
		return a.uid < b.uid
	end)
	for _, u in force.units do -- the barracks may have moved
		u.homeX, u.homeZ = restSpot(colony, u.barracks :: string, u.seat)
		if not u.goal then
			sim:order(u, nil)
		end
	end
	restat(colony)
end

---------------------------------------------------------------- orders, used by the services below

-- Re-reads the army's target and marches everyone who isn't already going there.
function UnitService.applyOrders(colony: Colony)
	local force = forces[colony.id]
	if not force then
		return
	end
	for _, u in force.units do
		local key = armyOf(colony, u.barracks :: string)
		local army = tonumber(key) :: number
		if u.army ~= army then
			u.army = army
			table.insert(spawnQueue, u) -- a repeated spawn updates the client's copy
		end
		local goal = goalOf(colony, key)
		if u.goal ~= goal then
			sim:order(u, goal)
		end
	end
end

-- Living soldiers of each army.
function UnitService.living(colony: Colony): { [string]: number }
	local out: { [string]: number } = {}
	local force = forces[colony.id]
	if force then
		for _, u in force.units do
			local key = armyOf(colony, u.barracks :: string)
			out[key] = (out[key] or 0) + 1
		end
	end
	return out
end

-- While set, soldiers with no orders gather on their own mound to defend or retake it.
function UnitService.setRally(colony: Colony, rally: boolean)
	local force = forces[colony.id]
	if force and force.rally ~= rally then
		force.rally = rally
		UnitService.applyOrders(colony)
	end
end

function UnitService.spawnNpc(npc: Npc): Unit
	local def = Units.byId[npc.unit]
	local nid = newNid()
	local r = math.min(npc.zone.radius * 0.7, 4 * math.sqrt(npc.seat))
	local a = npc.seat * 2.4
	local u = sim:spawn({
		nid = nid,
		owner = npc.owner,
		player = false,
		slot = SLOT_OF[npc.owner],
		def = def,
		stats = {
			hp = def.hp * (npc.hpScale or 1),
			damage = def.damage * (npc.damageScale or 1),
			range = def.range,
			speed = def.speed,
		},
		x = npc.x or npc.zone.x + math.cos(a) * r,
		z = npc.z or npc.zone.z + math.sin(a) * r,
		yaw = a,
		seat = npc.seat,
		goal = npc.zone,
		guard = true,
		raider = npc.raider,
	})
	byNid[nid] = u
	elites[u] = npc.elite == true
	table.insert(spawnQueue, u)
	return u
end

function UnitService.spawnRaider(raider: Raider): Unit
	local def, colony = Units.byId[raider.unit], raider.colony
	local nid = newNid()
	local u = sim:spawn({
		nid = nid,
		owner = colony.id,
		player = true,
		slot = tonumber(colony.slot) :: number,
		def = def,
		stats = {
			hp = def.hp * raider.hpScale,
			damage = def.damage * raider.damageScale,
			range = def.range,
			speed = raider.speed,
		},
		x = raider.x,
		z = raider.z,
		seat = raider.seat,
		home = homeZone(colony),
		goal = raider.goal,
		raider = not raider.keeper,
		keeper = raider.keeper,
	})
	byNid[nid] = u
	elites[u] = raider.elite
	table.insert(spawnQueue, u)
	return u
end

-- Makes a guard stronger or weaker where it stands. It keeps its share of health.
function UnitService.scaleNpc(u: Unit, hpScale: number, damageScale: number, elite: boolean)
	local def = u.def
	sim:setStats(
		u,
		{ hp = def.hp * hpScale, damage = def.damage * damageScale, range = def.range, speed = def.speed }
	)
	if (elites[u] or false) ~= elite then
		elites[u] = elite
		table.insert(spawnQueue, u) -- a repeated spawn updates the client's copy
	end
end

function UnitService.onDied(handler: (Unit, string?) -> ())
	table.insert(deathHandlers, handler)
end

-- What a colony's barracks can field, wounded or not: a full army, one row for each barracks that counts.
function UnitService.squads(colony: Colony): { { unit: string, count: number, hp: number, damage: number } }
	local force = forces[colony.id]
	local list = {}
	if not force then
		return list
	end
	local room = colony.data.derived.soldierCap
	for _, barracks in force.order do
		local count = math.min(room, barracks.def.squad or 1)
		room -= count
		if count > 0 then
			local stats = statsOf(colony, barracks.uid, barracks.unit)
			table.insert(
				list,
				{ unit = barracks.unit.id, count = count, hp = stats.hp, damage = stats.damage }
			)
		end
	end
	return list
end

-- Damage per second and health of that army, multiplied, rooted. Twice the soldiers is twice the number. Also returns
-- how much of that health flies, 0..1.
function UnitService.strength(colony: Colony): (number, number)
	local dps, health, flying = 0, 0, 0
	for _, squad in UnitService.squads(colony) do
		local def = Units.byId[squad.unit]
		local worth = squad.count * Units.worth(squad.unit)
		dps += worth * squad.damage / def.cooldown
		health += worth * squad.hp
		flying += if def.class == "flying" then worth * squad.hp else 0
	end
	return math.sqrt(dps * health), if health > 0 then flying / health else 0
end

-- Damage per second of a colony's full army.
function UnitService.fierceness(colony: Colony): number
	local dps = 0
	for _, squad in UnitService.squads(colony) do
		dps += squad.count * squad.damage / Units.byId[squad.unit].cooldown
	end
	return dps
end

-- Combined damage per second of the players' soldiers, and their average health. Bosses are sized by these.
function UnitService.yardStrength(): (number, number)
	local dps, health, count = 0, 0, 0
	for _, colony in ColonyService.all() do
		local force = forces[colony.id]
		if force then
			for _, u in force.units do
				dps += u.damage / u.def.cooldown
				health += u.maxHp
				count += 1
			end
		end
	end
	return dps, health / math.max(1, count)
end

-- Helpers a spell calls: `count` that share this much strength and leave after `seconds`. They fill no barracks and no
-- soldier cap, take no land, and beating them earns nothing.
function UnitService.conjure(
	colony: Colony,
	unit: string,
	count: number,
	strength: number,
	seconds: number,
	x: number,
	z: number,
	goal: Zone?
)
	local def = Units.byId[unit]
	local master = ({ alive = false, raised = count } :: any) :: Unit -- nobody: they follow the spell
	local each = strength / count
	for i = 1, count do
		local a = i / count * 2 * math.pi
		local nid = newNid()
		local u = sim:spawn({
			nid = nid,
			owner = colony.id,
			player = true,
			slot = tonumber(colony.slot) :: number,
			def = def,
			stats = {
				hp = each * Spells.TOUGH,
				damage = each / Spells.TOUGH * def.cooldown,
				range = def.range,
				speed = def.speed,
			},
			x = x + math.cos(a) * 6,
			z = z + math.sin(a) * 6,
			yaw = a,
			seat = i,
			goal = goal,
			master = master,
			conjured = true,
			fadesAt = sim.time + seconds,
		})
		byNid[nid] = u
		table.insert(spawnQueue, u)
	end
end

-- The fallen gets up on the side of the wasp that stung it, for a few seconds. It fills no barracks and no soldier cap.
sim.onRise = function(victim: Unit, by: Unit): boolean
	local force = forces[by.owner]
	local power = by.power
	if not force or not power then
		return false
	end
	local nid = newNid()
	local u = sim:spawn({
		nid = nid,
		owner = by.owner,
		player = true,
		slot = by.slot,
		def = victim.def,
		stats = {
			hp = victim.maxHp * power.health :: number,
			damage = victim.damage,
			range = victim.range,
			speed = victim.speed,
		},
		x = victim.x,
		z = victim.z,
		yaw = victim.yaw,
		army = by.army,
		seat = by.seat,
		home = by.home,
		goal = by.goal,
		master = by,
		fadesAt = sim.time + power.seconds :: number,
	})
	byNid[nid] = u
	table.insert(spawnQueue, u)
	return true
end

sim.onDeath = function(u: Unit, killer: string?)
	byNid[u.nid] = nil
	elites[u] = nil
	table.insert(deathQueue, u.nid)
	if u.master then
		return -- it had died before, and that was counted
	end
	if u.player and not u.raider and not u.keeper then
		local force = forces[u.owner]
		if force then
			table.remove(force.units, table.find(force.units, u) :: number)
			force.seats[u.seat] = nil
			local barracks = force.barracks[u.barracks :: string]
			if barracks then
				barracks.alive -= 1
				if barracks.nextAt <= sim.time then -- otherwise a replacement is already on its way
					barracks.nextAt = sim.time
						+ pause(ColonyService.resident(u.owner) :: Colony, barracks.def)
				end
			end
		end
	end
	local winner = killer and ColonyService.byId(killer)
	if winner then
		Bus.metric:Fire(winner, "kill", 1, u.def.id)
		Bus.unitKilled:Fire(winner, u.owner)
	end
	for _, handler in deathHandlers do
		handler(u, killer)
	end
end

sim.onTurretShot = function(key: string, target: Unit)
	local parts = string.split(key, ":")
	table.insert(turretQueue, { slot = parts[1], uid = parts[2], target = target.nid })
end

---------------------------------------------------------------- packets

local function fireReady(name: string, ...: any)
	for player, colony in ColonyService.all() do
		if colony.ready then
			Net.fire(player, name, ...)
		end
	end
end

local function spawnRow(u: Unit): UnitCodec.Spawn
	local force = forces[u.owner]
	local barracks = force and force.barracks[u.barracks or ""]
	return {
		nid = u.nid,
		def = Units.index[u.def.id],
		slot = u.slot,
		army = u.army,
		x = u.x,
		z = u.z,
		hp = u.hp / u.maxHp,
		flags = (if barracks and barracks.mutation then 1 else 0) + 2 * sim:status(u) + (if elites[u]
			then UnitCodec.ELITE
			else 0),
	}
end

local function sendMoves(list: { UnitCodec.Move })
	sequence = (sequence + 1) % 65536
	fireReady("UnitMoves", UnitCodec.encodeMoves(sequence, list))
end

local function snapshot()
	local marks: { UnitCodec.Mark } = {}
	for _, u in sim.units do
		local status = sim:status(u)
		if status ~= u.sentStatus and u.alive then
			u.sentStatus = status
			table.insert(marks, { nid = u.nid, status = status })
		end
	end
	if #spawnQueue > 0 or #deathQueue > 0 or #marks > 0 then
		local rows: { UnitCodec.Spawn } = {}
		for _, u in spawnQueue do
			if u.alive then
				table.insert(rows, spawnRow(u))
			end
		end
		fireReady(
			"Units",
			if #rows > 0 then UnitCodec.encodeSpawns(rows) else nil,
			if #deathQueue > 0 then UnitCodec.encodeDeaths(deathQueue) else nil,
			if #marks > 0 then UnitCodec.encodeMarks(marks) else nil
		)
		table.clear(spawnQueue)
		table.clear(deathQueue)
	end

	local units = sim.units
	local count = #units
	local moves: { UnitCodec.Move } = {}
	local first = refreshAt % math.max(1, count)
	refreshAt = first + REFRESH
	for i, u in units do
		local hp = u.hp / u.maxHp
		if not u.alive then
			continue -- removed since the last tick; its death is already on its way
		elseif
			(i - 1 - first) % count < REFRESH
			or math.abs(u.x - u.sentX) + math.abs(u.z - u.sentZ) > 0.3
			or math.abs(hp - u.sentHp) > 0.004
			or math.abs(u.yaw - u.sentYaw) > 0.4
		then
			u.sentX, u.sentZ, u.sentHp, u.sentYaw = u.x, u.z, hp, u.yaw
			table.insert(moves, { nid = u.nid, x = u.x, z = u.z, hp = hp, yaw = u.yaw })
			if #moves == UnitCodec.MAX_MOVES then
				sendMoves(moves)
				moves = {}
			end
		end
	end
	if #moves > 0 then
		sendMoves(moves)
	end

	local shots = sim.shots
	if #shots > 0 then
		if #shots > MAX_SHOTS then
			shots = table.move(shots, 1, MAX_SHOTS, 1, {})
		end
		fireReady("UnitShots", UnitCodec.encodeShots(shots))
		table.clear(sim.shots)
	end
	if #turretQueue > 0 then
		fireReady("Effect", "thornShots", turretQueue)
		table.clear(turretQueue)
	end
end

local function sendEveryone(colony: Colony)
	local rows: { UnitCodec.Spawn } = {}
	for _, u in sim.units do
		if u.alive then
			table.insert(rows, spawnRow(u))
			if #rows == SPAWNS_PER_PACKET then
				Net.fire(colony.player, "Units", UnitCodec.encodeSpawns(rows))
				rows = {}
			end
		end
	end
	if #rows > 0 then
		Net.fire(colony.player, "Units", UnitCodec.encodeSpawns(rows))
	end
end

---------------------------------------------------------------- lifecycle

function UnitService.Init()
	Bus.settled:Connect(function(colony: Colony)
		forces[colony.id] = {
			barracks = {},
			order = {},
			units = {},
			seats = {},
			waits = {},
			turrets = {},
			rally = false,
			toughest = 0,
			fiercest = 0,
		}
		rescan(colony)
	end)
	Bus.buildingsChanged:Connect(rescan)
	Bus.modifiers:Connect(restat)
	Bus.ready:Connect(sendEveryone)
	Bus.vacating:Connect(function(colony: Colony)
		local force = forces[colony.id]
		forces[colony.id] = nil
		for _, u in table.clone(force.units) do
			sim:remove(u)
		end
		for _, u in sim.units do
			if (u.master or u.raider or u.keeper) and u.owner == colony.id then
				sim:remove(u)
			end
		end
		for _, uid in force.turrets do
			sim.turrets[colony.slot .. ":" .. uid] = nil
		end
	end)
end

function UnitService.Start()
	Bus.metric:Connect(function(colony: Colony, metric: string)
		if metric == "capture" then -- QuestService started earlier and has counted it, so nobody is `green` any more
			restat(colony)
		end
	end)
	local simLag, sendLag = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		simLag = math.min(simLag + dt, STEP * 3) -- after a stall, slow down rather than spiral
		while simLag >= STEP - 1e-6 do
			simLag -= STEP
			sim:step(STEP)
			hatchAll(sim.time)
		end
		sendLag += dt
		if sendLag >= SNAPSHOT - 1e-6 then
			sendLag = 0
			snapshot()
		end
	end)
end
return UnitService
