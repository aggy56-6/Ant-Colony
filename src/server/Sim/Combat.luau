--!strict
--!native
--!optimize 2
-- The war, as plain data: units, zones and turrets on a flat plane. Nothing here touches Instances, players or
-- remotes; UnitService feeds it orders and turns its output into packets.
--
-- Units march to a post (their seat in the goal zone, or their spot at home), fight whatever they are allowed to
-- fight on the way, and return to it. Per-unit thinking is staggered across ticks to keep a full yard cheap.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Units = require(Shared.Config.Units)

export type Zone = {
	id: string,
	x: number,
	z: number,
	radius: number,
	region: number, -- units posted here never chase further than this from the centre
	watch: number, -- they start fights inside this distance; marchers detour just outside it
	owner: string?, -- who controls it; its marchers may pass straight through
	safeFor: string?, -- while set, no other player can fight this zone's guards, or this owner inside it
	awakeUntil: number, -- tick until which its guards need simulating
}
export type Stats = { hp: number, damage: number, range: number, speed: number }
export type Unit = {
	nid: number,
	owner: string,
	player: boolean, -- owned by a player (not neutral or event)
	slot: number,
	def: Types.UnitDef,
	air: boolean,
	army: number,
	barracks: string?, -- uid of the building that hatched it
	x: number,
	z: number,
	yaw: number,
	hp: number,
	maxHp: number,
	damage: number,
	range: number,
	speed: number,
	radius: number,
	seat: number, -- place in formation
	homeX: number,
	homeZ: number,
	postX: number,
	postZ: number,
	goal: Zone?, -- nil = at home
	home: Zone?, -- region defended while at home
	guard: boolean, -- belongs to its goal zone and never leaves it
	zone: Zone?, -- where it stands, refreshed a few times a second
	avoid: Zone?,
	target: Unit?,
	chaseX: number, -- where the current chase began, for marchers
	chaseZ: number,
	calmUntil: number, -- a marcher that gave up a chase keeps walking until this tick
	readyAt: number,
	foughtAt: number,
	walking: boolean,
	alive: boolean,
	index: number,
	cell: number,
	cellIndex: number,
	buffs: { [string]: number }?, -- aura carrier def id -> tick it wears off
	credit: { [string]: number }?, -- damage by owner; set it to start tracking. Such units don't heal
	sentX: number, -- last values sent to clients, owned by UnitService
	sentZ: number,
	sentHp: number,
	sentYaw: number,
}
export type Spec = {
	nid: number,
	owner: string,
	player: boolean,
	slot: number,
	def: Types.UnitDef,
	stats: Stats,
	x: number,
	z: number,
	yaw: number?,
	army: number?,
	barracks: string?,
	seat: number?,
	goal: Zone?,
	home: Zone?,
	guard: boolean?,
}
export type Turret = {
	owner: string,
	x: number,
	z: number,
	damage: number,
	range: number,
	cooldown: number,
	readyAt: number,
}
type Hit = {
	source: Unit, -- may be dead by the time it lands
	owner: string,
	target: Unit,
	damage: number,
	splash: number?,
	hitsAir: boolean,
	hitsGround: boolean,
}

local C = Units.combat
local AURAS, NO_AIR = Units.auras, Units.noAirTarget
local CELL = 14 -- a separation query touches at most 3x3 cells
local ROW = 4096
local THINK, SENSE = 4, 5 -- ticks between target choices and between zone scans
local AURA_TICKS = SENSE * 3
local GOLDEN = 2.399963
local floor, sqrt, max, min, atan2, cos, sin =
	math.floor, math.sqrt, math.max, math.min, math.atan2, math.cos, math.sin

local Combat = {}
Combat.__index = Combat

export type Combat = typeof(setmetatable(
	{} :: {
		tick: number,
		time: number,
		units: { Unit },
		zones: { [string]: Zone },
		zoneList: { Zone },
		turrets: { [string]: Turret },
		allies: { [string]: { [string]: boolean } },
		wild: { [string]: boolean }, -- owners run by the server
		calm: { [string]: boolean }, -- owners that wild ones leave in peace, unless attacked on their own land
		cells: { [number]: { Unit } },
		pending: { [number]: { Hit } },
		widest: number,
		dead: { Unit },
		shots: { { from: number, to: number } },
		onDeath: (Unit, string?) -> (), -- (unit, killer's owner id)
		onTurretShot: (string, Unit) -> (),
	},
	Combat
))

local function nothing() end

-- `allies` is read live, so pass World's own table.
function Combat.new(allies: { [string]: { [string]: boolean } }): Combat
	return setmetatable({
		tick = 0,
		time = 0,
		units = {},
		zones = {},
		zoneList = {},
		turrets = {},
		allies = allies,
		wild = {},
		calm = {},
		cells = {},
		pending = {},
		widest = 4,
		dead = {},
		shots = {},
		onDeath = nothing :: any,
		onTurretShot = nothing :: any,
	}, Combat)
end

---------------------------------------------------------------- spatial hash

local function cellOf(x: number, z: number): number
	return (floor(x / CELL) + 2048) * ROW + floor(z / CELL) + 2048
end

local function enter(cells: { [number]: { Unit } }, u: Unit, key: number)
	local cell = cells[key]
	if not cell then
		cell = {}
		cells[key] = cell
	end
	local n = #cell + 1
	cell[n] = u
	u.cell = key
	u.cellIndex = n
end

local function exit(cells: { [number]: { Unit } }, u: Unit)
	local cell = cells[u.cell]
	local n = #cell
	local last = cell[n]
	cell[u.cellIndex] = last
	last.cellIndex = u.cellIndex
	cell[n] = nil
end

local function moveTo(self: Combat, u: Unit, x: number, z: number)
	u.x = x
	u.z = z
	local key = cellOf(x, z)
	if key ~= u.cell then
		exit(self.cells, u)
		enter(self.cells, u, key)
	end
end

---------------------------------------------------------------- zones, units, orders

function Combat.addZone(self: Combat, id: string, x: number, z: number, radius: number, region: number?): Zone
	assert(not self.zones[id], "duplicate zone " .. id)
	local zone: Zone = {
		id = id,
		x = x,
		z = z,
		radius = radius,
		region = region or radius + C.leash,
		watch = region or radius + C.notice,
		awakeUntil = 0,
	}
	self.zones[id] = zone
	table.insert(self.zoneList, zone)
	return zone
end

-- Remove its guards first. Soldiers posted there go home.
function Combat.removeZone(self: Combat, zone: Zone)
	self.zones[zone.id] = nil
	table.remove(self.zoneList, table.find(self.zoneList, zone) :: number)
	for _, u in self.units do
		if u.zone == zone then
			u.zone = nil
		end
		if u.avoid == zone then
			u.avoid = nil
		end
		if u.goal == zone then
			self:order(u, nil)
		end
	end
end

function Combat.order(self: Combat, u: Unit, goal: Zone?)
	u.goal = goal
	u.avoid = nil
	u.target = nil
	u.walking = true
	if goal then
		local r = min(goal.radius * 0.7, 3.4 * sqrt(u.seat))
		local a = u.seat * GOLDEN
		u.postX = goal.x + cos(a) * r
		u.postZ = goal.z + sin(a) * r
	else
		u.postX = u.homeX
		u.postZ = u.homeZ
	end
end

-- Without an explicit home, a unit's home is where it appears (its post, for guards).
function Combat.spawn(self: Combat, spec: Spec): Unit
	local def, stats = spec.def, spec.stats
	local u: Unit = {
		nid = spec.nid,
		owner = spec.owner,
		player = spec.player,
		slot = spec.slot,
		def = def,
		air = def.class == "flying",
		army = spec.army or 0,
		barracks = spec.barracks,
		x = spec.x,
		z = spec.z,
		yaw = spec.yaw or 0,
		hp = stats.hp,
		maxHp = stats.hp,
		damage = stats.damage,
		range = stats.range,
		speed = stats.speed,
		radius = def.radius,
		seat = spec.seat or 0,
		homeX = spec.x,
		homeZ = spec.z,
		postX = spec.x,
		postZ = spec.z,
		home = spec.home,
		guard = spec.guard == true,
		chaseX = 0,
		chaseZ = 0,
		calmUntil = 0,
		readyAt = 0,
		foughtAt = -math.huge,
		walking = false,
		alive = true,
		index = #self.units + 1,
		cell = 0,
		cellIndex = 0,
		sentX = spec.x,
		sentZ = spec.z,
		sentHp = 1,
		sentYaw = spec.yaw or 0,
	}
	self.units[u.index] = u
	enter(self.cells, u, cellOf(u.x, u.z))
	self.widest = max(self.widest, u.radius)
	self:order(u, spec.goal)
	return u
end

-- Keeps the health fraction, so a bonus never heals or kills.
function Combat.setStats(_: Combat, u: Unit, stats: Stats)
	u.hp = u.hp / u.maxHp * stats.hp
	u.maxHp = stats.hp
	u.damage = stats.damage
	u.range = stats.range
	u.speed = stats.speed
end

local function kill(self: Combat, u: Unit, killer: string?)
	u.alive = false
	u.hp = 0
	u.target = nil
	exit(self.cells, u)
	table.insert(self.dead, u)
	self.onDeath(u, killer)
end

function Combat.remove(self: Combat, u: Unit)
	if u.alive then
		kill(self, u, nil)
	end
end

---------------------------------------------------------------- fighting

function Combat.friendly(self: Combat, a: string, b: string): boolean
	local mine = self.allies[a]
	return a == b or (mine ~= nil and mine[b] == true)
end

-- The owner whose protected zone this unit is sheltered by, if any.
local function shelter(u: Unit): string?
	local zone = if u.guard then u.goal else u.zone
	local safe = zone and zone.safeFor
	return if safe and (u.guard or u.owner == safe) then safe else nil
end

local function hostile(self: Combat, a: Unit, b: Unit): boolean
	if a.owner == b.owner then
		return false
	elseif not a.player and not b.player then
		return false
	end
	if a.player and b.player then
		local mine = self.allies[a.owner]
		if mine and mine[b.owner] then
			return false
		end
		if self.wild[a.owner] then
			if self.calm[b.owner] and not (b.goal and b.goal.owner == a.owner) then
				return false
			end
		elseif self.wild[b.owner] and self.calm[a.owner] and not (a.goal and a.goal.owner == b.owner) then
			return false
		end
	end
	local sa = shelter(a)
	if sa and b.player and b.owner ~= sa then
		return false
	end
	local sb = shelter(b)
	return not (sb and a.player and a.owner ~= sb)
end
Combat.hostile = hostile

local function canHit(u: Unit, v: Unit): boolean
	if v.air then
		return u.def.hitsAir
	end
	return u.def.hitsGround and not (u.air and NO_AIR[v.def.id])
end

local function buffed(u: Unit, stat: string, tick: number): number
	local buffs = u.buffs
	if not buffs then
		return 1
	end
	local total = 1
	for id, untilTick in buffs do
		local aura = AURAS[id]
		if untilTick >= tick and aura.stat == stat then
			total += aura.pct
		end
	end
	return total
end

local function posted(u: Unit): Zone?
	local zone = u.goal or u.home
	if not zone then
		return nil
	end
	local dx, dz = u.x - zone.x, u.z - zone.z
	return if dx * dx + dz * dz <= zone.region * zone.region then zone else nil
end

local function hurt(self: Combat, v: Unit, amount: number, owner: string, source: Unit?)
	if not v.alive then
		return
	end
	local credit = v.credit
	if credit then
		credit[owner] = (credit[owner] or 0) + min(amount, v.hp)
	end
	v.hp -= amount
	v.foughtAt = self.time
	if v.guard and v.goal then
		(v.goal :: Zone).awakeUntil = self.tick + SENSE * 4
	end
	if v.hp <= 0 then
		kill(self, v, owner)
	elseif source and source.alive and not v.target and canHit(v, source) and hostile(self, v, source) then
		v.target = source
		v.chaseX, v.chaseZ = v.x, v.z
	end
end

local function land(self: Combat, hit: Hit)
	local target = hit.target
	local x, z = target.x, target.z
	hurt(self, target, hit.damage, hit.owner, hit.source)
	local splash = hit.splash
	if not splash then
		return
	end
	local cells = self.cells
	local share = hit.damage * C.splashShare
	local victims: { Unit } = {}
	for cx = floor((x - splash) / CELL) + 2048, floor((x + splash) / CELL) + 2048 do
		for cz = floor((z - splash) / CELL) + 2048, floor((z + splash) / CELL) + 2048 do
			local cell = cells[cx * ROW + cz]
			if cell then
				for _, v in cell do
					local dx, dz = v.x - x, v.z - z
					local reach = splash + v.radius
					if v ~= target and dx * dx + dz * dz <= reach * reach then
						table.insert(victims, v)
					end
				end
			end
		end
	end
	local source = hit.source
	for _, v in victims do
		if hostile(self, source, v) and (if v.air then hit.hitsAir else hit.hitsGround) then
			hurt(self, v, share, hit.owner, source)
		end
	end
end

local function nearest(self: Combat, u: Unit, radius: number, zone: Zone?): Unit?
	local x, z = u.x, u.z
	local cells = self.cells
	local best: Unit? = nil
	local bestD = radius * radius
	local goal = u.goal
	local watchSq = if zone then zone.watch * zone.watch else 0
	for cx = floor((x - radius) / CELL) + 2048, floor((x + radius) / CELL) + 2048 do
		local base = cx * ROW
		for cz = floor((z - radius) / CELL) + 2048, floor((z + radius) / CELL) + 2048 do
			local cell = cells[base + cz]
			if cell then
				for _, v in cell do
					local dx, dz = v.x - x, v.z - z
					local d = dx * dx + dz * dz
					if d < bestD and v.owner ~= u.owner and hostile(self, u, v) and canHit(u, v) then
						local allowed = true
						if zone then
							local ex, ez = v.x - zone.x, v.z - zone.z
							allowed = ex * ex + ez * ez <= watchSq
						elseif v.guard then
							allowed = v.goal == goal -- marchers walk past garrisons they weren't sent to
						end
						if allowed then
							best, bestD = v, d
						end
					end
				end
			end
		end
	end
	return best
end

-- The most hurt friend in reach; nil when everyone is healthy.
local function patient(self: Combat, u: Unit, radius: number): Unit?
	local x, z = u.x, u.z
	local best: Unit? = nil
	local worst = 0.98
	for cx = floor((x - radius) / CELL) + 2048, floor((x + radius) / CELL) + 2048 do
		for cz = floor((z - radius) / CELL) + 2048, floor((z + radius) / CELL) + 2048 do
			local cell = self.cells[cx * ROW + cz]
			if cell then
				for _, v in cell do
					local dx, dz = v.x - x, v.z - z
					if
						v ~= u
						and v.hp < v.maxHp * worst
						and dx * dx + dz * dz <= radius * radius
						and self:friendly(u.owner, v.owner)
					then
						best, worst = v, v.hp / v.maxHp
					end
				end
			end
		end
	end
	return best
end

local function choose(self: Combat, u: Unit)
	local reach = u.range + u.radius
	if u.def.heal then
		u.target = patient(self, u, max(reach, C.aggro))
		return
	end
	local zone = posted(u)
	local current = u.target
	if current then
		if current.alive and hostile(self, u, current) then
			local cx, cz = current.x, current.z
			local ox, oz, limit
			if zone then
				ox, oz, limit = zone.x, zone.z, zone.region
			else
				ox, oz, limit = u.chaseX, u.chaseZ, C.leash + u.range
			end
			if (cx - ox) ^ 2 + (cz - oz) ^ 2 <= limit * limit then
				local dx, dz = cx - u.x, cz - u.z
				local touch = reach + current.radius
				if dx * dx + dz * dz <= touch * touch then
					return -- already hitting it
				end
			else
				u.target = nil
				if not zone then
					u.calmUntil = self.tick + 20
					return
				end
			end
		else
			u.target = nil
		end
	end
	if not zone and self.tick < u.calmUntil then
		return
	end
	-- Posted soldiers watch their whole territory; marchers only what is close.
	local sight = if zone then max(reach, min(zone.region, 60)) else max(reach, C.aggro)
	local found = nearest(self, u, sight, zone)
	if found then
		if not u.target then
			u.chaseX, u.chaseZ = u.x, u.z
		end
		u.target = found
	end
end

-- Where am I, whom do I wake, what must I walk around, and whom does my aura reach?
local function sense(self: Combat, u: Unit)
	local x, z = u.x, u.z
	local inside: Zone? = nil
	local avoid: Zone? = nil
	local tick = self.tick
	for _, zone in self.zoneList do
		local dx, dz = x - zone.x, z - zone.z
		local reach = zone.region + 45 -- artillery outranges the region
		local d = dx * dx + dz * dz
		if d < reach * reach then
			zone.awakeUntil = tick + SENSE + 1
			if d <= zone.radius * zone.radius then
				inside = zone
			end
			local wide = zone.radius + C.detour
			if
				zone ~= u.goal
				and zone ~= u.home
				and d < wide * wide
				and not (zone.owner and self:friendly(u.owner, zone.owner))
			then
				avoid = zone
			end
		end
	end
	u.zone = inside
	u.avoid = avoid
end

local function spreadAura(self: Combat, u: Unit, id: string, radius: number)
	local x, z = u.x, u.z
	local untilTick = self.tick + AURA_TICKS
	for cx = floor((x - radius) / CELL) + 2048, floor((x + radius) / CELL) + 2048 do
		for cz = floor((z - radius) / CELL) + 2048, floor((z + radius) / CELL) + 2048 do
			local cell = self.cells[cx * ROW + cz]
			if cell then
				for _, v in cell do
					local dx, dz = v.x - x, v.z - z
					if dx * dx + dz * dz <= radius * radius and self:friendly(u.owner, v.owner) then
						local buffs = v.buffs
						if buffs then
							buffs[id] = untilTick
						else
							v.buffs = { [id] = untilTick }
						end
					end
				end
			end
		end
	end
end

local function strike(self: Combat, u: Unit, target: Unit, distance: number, dt: number)
	local def = u.def
	u.readyAt = self.time + def.cooldown
	u.foughtAt = self.time
	table.insert(self.shots, { from = u.nid, to = target.nid })
	local heal = def.heal
	if heal then
		target.hp = min(target.maxHp, target.hp + heal * u.maxHp / def.hp) -- stronger medics heal more
		return
	end
	local hit: Hit = {
		source = u,
		owner = u.owner,
		target = target,
		damage = u.damage * buffed(u, "unit.damage", self.tick),
		splash = def.splash,
		hitsAir = def.hitsAir,
		hitsGround = def.hitsGround,
	}
	local flight = if def.projectile == "spit"
		then distance / C.spitSpeed
		elseif def.projectile == "glob" then distance / C.globSpeed
		else 0
	if flight == 0 then
		land(self, hit)
		return
	end
	local at = self.tick + max(1, floor(flight / dt + 0.5))
	local list = self.pending[at]
	if list then
		table.insert(list, hit)
	else
		self.pending[at] = { hit }
	end
end

---------------------------------------------------------------- movement

local function walk(self: Combat, u: Unit, tx: number, tz: number, step: number, detour: boolean)
	local x, z = u.x, u.z
	local dx, dz = tx - x, tz - z
	local d = sqrt(dx * dx + dz * dz)
	if d < 1e-3 then
		return
	end
	local avoid = u.avoid
	if detour and avoid then
		local ax, az = avoid.x - x, avoid.z - z
		if dx * ax + dz * az > 0 then
			-- slide around the circle on the shorter side, easing outward when too deep
			local away = sqrt(ax * ax + az * az)
			local sx, sz = -az, ax
			if sx * dx + sz * dz < 0 then
				sx, sz = az, -ax
			end
			local deep = max(0, (avoid.radius + C.detour - away) / C.detour)
			dx, dz = sx - ax * deep, sz - az * deep
			d = max(1e-3, sqrt(dx * dx + dz * dz))
			step = min(step, d)
		end
	end
	local k = min(1, step / d)
	u.yaw = atan2(-dx, -dz)
	moveTo(self, u, x + dx * k, z + dz * k)
end

-- Overlapping neighbours of the same layer nudge each other apart; heavier units barely move.
local function separate(self: Combat, u: Unit)
	local x, z, r = u.x, u.z, u.radius
	local reach = r + self.widest
	local cells = self.cells
	local air = u.air
	local px, pz = 0, 0
	for cx = floor((x - reach) / CELL) + 2048, floor((x + reach) / CELL) + 2048 do
		local base = cx * ROW
		for cz = floor((z - reach) / CELL) + 2048, floor((z + reach) / CELL) + 2048 do
			local cell = cells[base + cz]
			if cell then
				for _, v in cell do
					local dx, dz = x - v.x, z - v.z
					local gap = r + v.radius
					local d = dx * dx + dz * dz
					if d < gap * gap and v ~= u and v.air == air then
						d = sqrt(d)
						if d < 0.01 then
							local a = u.nid * GOLDEN
							dx, dz, d = cos(a), sin(a), 1
						end
						local overlap = gap - d
						if overlap > 0.25 then
							local share = v.radius * v.radius / (r * r + v.radius * v.radius)
							px += dx / d * overlap * share
							pz += dz / d * overlap * share
						end
					end
				end
			end
		end
	end
	if px ~= 0 or pz ~= 0 then
		local d = sqrt(px * px + pz * pz)
		local k = min(1, 1.2 / d)
		moveTo(self, u, x + px * k, z + pz * k)
	end
end

---------------------------------------------------------------- the tick

local function act(self: Combat, u: Unit, dt: number)
	local target = u.target
	if target and not target.alive then
		target = nil
		u.target = nil
		choose(self, u)
		target = u.target
	end
	if target then
		local dx, dz = target.x - u.x, target.z - u.z
		local d = sqrt(dx * dx + dz * dz)
		local edge = d - u.radius - target.radius
		local range = u.range * buffed(u, "unit.range", self.tick)
		if edge <= range then
			if d > 0.01 then
				u.yaw = atan2(-dx, -dz)
			end
			if self.time >= u.readyAt then
				strike(self, u, target, max(0, edge), dt)
			end
		else
			walk(self, u, target.x, target.z, min(u.speed * dt, edge - range * 0.9), false)
		end
		return
	end
	local dx, dz = u.postX - u.x, u.postZ - u.z
	local d = dx * dx + dz * dz
	if d > 36 then
		u.walking = true -- jostled well away from its post
	elseif d < 1 then
		u.walking = false
	end
	if u.walking then
		walk(self, u, u.postX, u.postZ, u.speed * dt, not u.guard)
	end
	if u.hp < u.maxHp and self.time - u.foughtAt >= C.restDelay then
		if u.guard then
			if u.credit then
				return -- the yard's work on a boss is never undone
			end
			u.hp = min(u.maxHp, u.hp + u.maxHp * C.guardHeal * dt)
		elseif not u.goal and not u.walking then
			u.hp = min(u.maxHp, u.hp + u.maxHp * C.homeHeal * dt)
		end
	end
end

local function fireTurret(self: Combat, key: string, turret: Turret)
	local cells = self.cells
	local x, z, radius = turret.x, turret.z, turret.range
	local best: Unit? = nil
	local bestD = math.huge
	for cx = floor((x - radius) / CELL) + 2048, floor((x + radius) / CELL) + 2048 do
		for cz = floor((z - radius) / CELL) + 2048, floor((z + radius) / CELL) + 2048 do
			local cell = cells[cx * ROW + cz]
			if cell then
				for _, v in cell do
					local dx, dz = v.x - x, v.z - z
					local reach = radius + v.radius
					local d = dx * dx + dz * dz
					if
						d < bestD
						and d <= reach * reach
						and v.player
						and not self:friendly(turret.owner, v.owner)
					then
						best, bestD = v, d
					end
				end
			end
		end
	end
	if best then
		turret.readyAt = self.time + turret.cooldown
		self.onTurretShot(key, best)
		hurt(self, best, turret.damage, turret.owner, nil)
	else
		turret.readyAt = self.time + 0.5
	end
end

function Combat.step(self: Combat, dt: number)
	self.tick += 1
	self.time += dt
	local tick, units = self.tick, self.units

	local hits = self.pending[tick]
	if hits then
		self.pending[tick] = nil
		for _, hit in hits do
			land(self, hit)
		end
	end
	for key, turret in self.turrets do
		if self.time >= turret.readyAt then
			fireTurret(self, key, turret)
		end
	end

	for i = 1, #units do
		local u = units[i]
		if not u.alive then
			continue
		end
		local turn = tick + u.nid
		if u.guard then
			local zone = u.goal :: Zone
			if zone.awakeUntil < tick and not u.walking and not u.target and u.hp >= u.maxHp then
				continue
			end
		elseif turn % SENSE == 0 then
			sense(self, u)
		end
		local aura = AURAS[u.def.id]
		if aura and turn % (AURA_TICKS - SENSE) == 0 then
			spreadAura(self, u, u.def.id, aura.radius)
		end
		if turn % THINK == 0 then
			choose(self, u)
		end
		act(self, u, dt)
		if turn % 2 == 0 and u.alive then
			separate(self, u)
		end
	end

	if #self.dead > 0 then
		for _, u in self.dead do
			local last = units[#units]
			units[u.index] = last
			last.index = u.index
			units[#units] = nil
		end
		self.dead = {}
	end
end

return Combat
