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
local Raids = require(Shared.Config.Raids)
local Spells = require(Shared.Config.Spells)
local Units = require(Shared.Config.Units)

export type Zone = {
	id: string,
	x: number,
	z: number,
	radius: number,
	region: number, -- units posted here never chase further than this from the centre
	watch: number, -- they start fights inside this distance; marchers detour just outside it
	owner: string?, -- who controls it; its marchers may pass straight through
	host: string?, -- the wild colony that lives there, whoever's flag flies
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
	-- powers of the Night Market's ants, and what they do to others. Moments are in `time`, 0 = never
	power: Types.Power?,
	powerAt: number, -- when it may be used next
	pinnedTill: number, -- glued to the ground
	freeTill: number, -- can't be glued again before this
	slow: number, -- times its usual speed until `slowTill`
	slowTill: number,
	conjured: boolean, -- called by a spell for a while: it takes no land
	hidden: boolean, -- nobody can target it
	shield: number, -- damage it soaks up
	shieldTill: number,
	burntAt: number, -- tick; clouds don't add up
	scorch: number, -- damage a second from hot ash until `scorchTill`; nothing heals it meanwhile
	scorchTill: number,
	scorchBy: Unit?,
	master: Unit?, -- whose sting raised it. Such a unit belongs to no barracks and falls apart at `fadesAt`
	fadesAt: number,
	raised: number, -- how many of its own are up now, or about to get up
	raider: boolean, -- came to attack somebody: from no barracks, and Thorn Towers bite it hard
	keeper: boolean, -- belongs to a wild colony\'s mound and never leaves it; it has no barracks
	sentX: number, -- last values sent to clients, owned by UnitService
	sentZ: number,
	sentHp: number,
	sentYaw: number,
	sentStatus: number,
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
	master: Unit?,
	fadesAt: number?,
	raider: boolean?,
	keeper: boolean?,
	conjured: boolean?,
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
type Pull = { source: Unit, speed: number, radius: number, till: number }
type Cloud = { source: Unit, x: number, z: number, radius: number, damage: number, till: number }

local C = Units.combat
local AURAS, NO_AIR = Units.auras, Units.noAirTarget
local BOOSTS: { [string]: { [string]: number } } = { rally = Spells.rally.stats } -- what a buff of this name adds
for id, aura in AURAS do
	BOOSTS[id] = aura.stats
end
local CELL = 14 -- a separation query touches at most 3x3 cells
local ROW = 4096
local THINK, SENSE = 4, 5 -- ticks between target choices and between zone scans
local AURA_TICKS = SENSE * 3
local CLOUD_TICKS = 5
local POWERS, BOSS = Units.powers, Units.BOSS_TIER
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
		shielded: { [string]: boolean }, -- new players: they and other players leave each other alone
		spared: { [string]: number }, -- owners new to bosses: the most of a soldier's health one blow of a boss takes
		cells: { [number]: { Unit } },
		pending: { [number]: { Hit } },
		widest: number,
		dead: { Unit },
		clouds: { Cloud },
		pulls: { Pull },
		scorched: { Unit },
		rising: { [number]: { { victim: Unit, by: Unit } } }, -- by tick
		shots: { { from: number, to: number } }, -- a unit "shooting" itself uses its power
		onRise: (Unit, Unit) -> boolean, -- (who fell, whose sting did it); true = it was spawned anew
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
		shielded = {},
		spared = {},
		cells = {},
		pending = {},
		widest = 4,
		dead = {},
		clouds = {},
		pulls = {},
		scorched = {},
		rising = {},
		shots = {},
		onRise = nothing :: any,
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
	local power: Types.Power? = POWERS[def.id]
	if power and power.kind == "raise" and spec.master then
		power = nil -- or the fallen would never stop getting up
	end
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
		sentStatus = 0,
		power = power,
		powerAt = 0,
		pinnedTill = 0,
		freeTill = 0,
		slow = 1,
		slowTill = 0,
		conjured = spec.conjured == true,
		hidden = power ~= nil and power.kind == "ambush",
		shield = 0,
		shieldTill = 0,
		burntAt = 0,
		scorch = 0,
		scorchTill = 0,
		master = spec.master,
		fadesAt = spec.fadesAt or 0,
		raised = 0,
		raider = spec.raider == true,
		keeper = spec.keeper == true,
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
	if u.master then
		u.master.raised -= 1
	end
	table.insert(self.dead, u)
	self.onDeath(u, killer)
end

function Combat.remove(self: Combat, u: Unit)
	if u.alive then
		kill(self, u, nil)
	end
end

-- What clients should show on it: 1 = glued down, 2 = hidden, 4 = shielded, 8 = raised from the dead.
function Combat.status(self: Combat, u: Unit): number
	return (if u.pinnedTill > 0 then 1 else 0)
		+ (if u.hidden then 2 else 0)
		+ (if u.shield > 0 and u.shieldTill > self.time then 4 else 0)
		+ (if u.master then 8 else 0)
end

---------------------------------------------------------------- fighting

function Combat.friendly(self: Combat, a: string, b: string): boolean
	local mine = self.allies[a]
	return a == b or (mine ~= nil and mine[b] == true)
end

-- Whether new-player protection stands between two owners. Wild colonies have rules of their own.
local function apart(self: Combat, a: string, b: string): boolean
	local shielded = self.shielded
	return (shielded[a] or shielded[b]) == true and a ~= b and not self.wild[a] and not self.wild[b]
end

-- The exception: land out in the yard that a new player holds is open to everyone, so its garrison and those sent to
-- take it do fight. Otherwise protected soldiers could block it.
local function besieged(self: Combat, holder: Unit, other: Unit): boolean
	local goal = holder.goal
	return goal ~= nil
		and goal == other.goal
		and goal.owner == holder.owner
		and not goal.safeFor
		and self.shielded[holder.owner] == true
		and not self.shielded[other.owner]
end

-- The owner whose protected zone this unit is sheltered by, if any.
local function shelter(u: Unit): string?
	local zone = if u.guard then u.goal else u.zone
	local safe = zone and zone.safeFor
	return if safe and (u.guard or u.owner == safe) then safe else nil
end

-- Whoever is sent to a wild colony's land, or to its mound even once the flag there is another one, wants that fight.
local function came(u: Unit, wild: string): boolean
	local goal = u.goal
	return goal ~= nil and (goal.owner == wild or goal.host == wild)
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
		if apart(self, a.owner, b.owner) and not besieged(self, a, b) and not besieged(self, b, a) then
			return false
		end
		if self.wild[a.owner] then
			if self.calm[b.owner] and not came(b, a.owner) then
				return false
			end
		elseif self.wild[b.owner] and self.calm[a.owner] and not came(a, b.owner) then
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
	if v.hidden then
		return false
	elseif v.air then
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
		local pct = BOOSTS[id][stat]
		if pct and untilTick >= tick then
			total += pct
		end
	end
	return total
end

-- How far from the middle of its post a unit chases, and starts fights. Those who live there cover the whole plot; who
-- was sent there stays by the flag as at any other place, or it sinks again while they run after every ant at the gate.
local function limits(u: Unit, zone: Zone): (number, number)
	if u.home == zone or u.owner == zone.host or u.guard then
		return zone.region, zone.watch
	end
	return min(zone.region, zone.radius + C.leash), min(zone.watch, zone.radius + C.notice)
end

local function posted(u: Unit): Zone?
	local zone = u.goal or u.home
	if not zone then
		return nil
	end
	local dx, dz = u.x - zone.x, u.z - zone.z
	local region = limits(u, zone)
	return if dx * dx + dz * dz <= region * region then zone else nil
end

-- The sting of a jewel wasp: whoever dies of it gets up again a moment later, on the wasp's side. It really died, so
-- kills, garrisons and barracks need no second rule; what rises is a new unit.
local function raise(self: Combat, v: Unit, by: Unit, power: Types.Power)
	if v.def.tier >= BOSS or v.master or not by.alive or by.raised >= power.most :: number then
		return
	end
	by.raised += 1
	table.insert(self.shots, { from = by.nid, to = by.nid })
	local at = self.tick + floor(power.delay :: number * 10)
	local list = self.rising[at]
	if list then
		table.insert(list, { victim = v, by = by })
	else
		self.rising[at] = { { victim = v, by = by } }
	end
end

-- Returns how much health it really took.
local function hurt(self: Combat, v: Unit, amount: number, owner: string, source: Unit?): number
	if not v.alive then
		return 0
	end
	local most = self.spared[v.owner]
	if most and source and source.credit and source.def.tier >= BOSS then
		amount = min(amount, v.maxHp * most)
	end
	if v.shield > 0 and v.shieldTill > self.time then
		local held = min(v.shield, amount)
		v.shield -= held
		amount -= held
	end
	v.hidden = false -- a blow meant for somebody else gives it away too
	local dealt = min(amount, v.hp)
	local credit = v.credit
	if credit then
		credit[owner] = (credit[owner] or 0) + dealt
	end
	v.hp -= amount
	v.foughtAt = self.time
	if v.guard and v.goal then
		(v.goal :: Zone).awakeUntil = self.tick + SENSE * 4
	end
	local own = v.power
	if v.hp <= 0 and own and own.kind == "reborn" and self.time >= v.powerAt then
		v.hp = own.share :: number * v.maxHp
		v.powerAt = self.time + own.rest :: number
		v.scorchTill, v.pinnedTill = 0, 0
		v.air = v.def.class == "flying"
		table.insert(self.shots, { from = v.nid, to = v.nid })
	elseif v.hp <= 0 then
		kill(self, v, owner)
		local power = source and source.power
		if power and power.kind == "raise" then
			raise(self, v, source :: Unit, power)
		end
	elseif source and source.alive and not v.target and canHit(v, source) and hostile(self, v, source) then
		v.target = source
		v.chaseX, v.chaseZ = v.x, v.z
	end
	return dealt
end

-- Everybody whose body reaches into a circle. A copy, because blows change the cells.
local function around(self: Combat, x: number, z: number, radius: number): { Unit }
	local cells = self.cells
	local found: { Unit } = {}
	for cx = floor((x - radius) / CELL) + 2048, floor((x + radius) / CELL) + 2048 do
		for cz = floor((z - radius) / CELL) + 2048, floor((z + radius) / CELL) + 2048 do
			local cell = cells[cx * ROW + cz]
			if cell then
				for _, v in cell do
					local dx, dz = v.x - x, v.z - z
					local reach = radius + v.radius
					if dx * dx + dz * dz <= reach * reach then
						table.insert(found, v)
					end
				end
			end
		end
	end
	return found
end

-- Whom medics, drummers and moths serve. Not from under protection: nobody could stop them helping in someone's war.
local function serves(self: Combat, a: string, b: string): boolean
	return a == b or (not self.shielded[a] and self:friendly(a, b))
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
						and v.scorchTill <= self.time
						and dx * dx + dz * dz <= radius * radius
						and serves(self, u.owner, v.owner)
					then
						best, worst = v, v.hp / v.maxHp
					end
				end
			end
		end
	end
	return best
end

-- Glued to the ground: it can bite what is in reach but not walk, and a flier is down where everybody can hit it.
local function pin(self: Combat, v: Unit, by: Unit, power: Types.Power)
	if not v.alive or self.time < v.freeTill then
		return
	end
	local boss = v.def.tier >= BOSS
	v.pinnedTill = self.time + (if boss then power.bossSeconds else power.seconds) :: number
	v.freeTill = v.pinnedTill + (if boss then power.bossRest else power.rest) :: number
	v.air = false
	if by.alive then
		table.insert(self.shots, { from = by.nid, to = by.nid })
	end
end

local function land(self: Combat, hit: Hit)
	local target, source = hit.target, hit.source
	local x, z = target.x, target.z
	local dealt = hurt(self, target, hit.damage, hit.owner, source)
	local splash = hit.splash
	if splash then
		local share = hit.damage * C.splashShare
		for _, v in around(self, x, z, splash) do
			if
				v ~= target
				and hostile(self, source, v)
				and (if v.air then hit.hitsAir else hit.hitsGround)
			then
				hurt(self, v, share, hit.owner, source)
			end
		end
	end
	local power = source.power
	if not power then
		return
	elseif power.kind == "web" then
		pin(self, target, source, power)
	elseif power.kind == "cloud" then
		table.insert(self.clouds, {
			source = source,
			x = x,
			z = z,
			radius = power.radius :: number,
			damage = hit.damage * power.share :: number * CLOUD_TICKS / 10,
			till = self.time + power.seconds :: number,
		})
	elseif power.kind == "burn" then
		if target.alive then
			if target.scorchTill <= self.time then
				table.insert(self.scorched, target)
			end
			target.scorch = hit.damage * power.share :: number
			target.scorchTill = self.time + power.seconds :: number
			target.scorchBy = source
		end
	elseif power.kind == "drain" and source.alive and source.scorchTill <= self.time then
		local gain = dealt * power.share :: number
		local need = source.maxHp - source.hp
		source.hp += min(gain, need)
		local friend = if gain > need then patient(self, source, C.aggro) else nil
		if friend then
			friend.hp = min(friend.maxHp, friend.hp + gain - need)
		end
	end
end

local function burn(self: Combat)
	local clouds = self.clouds
	for i = #clouds, 1, -1 do
		local cloud = clouds[i]
		if cloud.till <= self.time then
			table.remove(clouds, i)
			continue
		end
		for _, v in around(self, cloud.x, cloud.z, cloud.radius) do
			if v.burntAt ~= self.tick and hostile(self, cloud.source, v) then
				v.burntAt = self.tick
				hurt(self, v, cloud.damage, cloud.source.owner, cloud.source)
			end
		end
	end
end

-- Hot ash: each that burns loses a little, whoever else hits it.
local function smoulder(self: Combat, dt: number)
	local list = self.scorched
	for i = #list, 1, -1 do
		local v = list[i]
		local by = v.scorchBy
		if not v.alive or not by or v.scorchTill <= self.time then
			table.remove(list, i)
		elseif hostile(self, by, v) then
			hurt(self, v, v.scorch * dt, by.owner, by)
		end
	end
end

-- The dark sun: everybody it could fight is dragged up to it, step by step.
local function pull(self: Combat, dt: number)
	local list = self.pulls
	for i = #list, 1, -1 do
		local p = list[i]
		local by = p.source
		if not by.alive or p.till <= self.time then
			table.remove(list, i)
			continue
		end
		for _, v in around(self, by.x, by.z, p.radius) do
			local gap = sqrt((v.x - by.x) ^ 2 + (v.z - by.z) ^ 2) - v.radius - by.radius
			if gap > 0.5 and hostile(self, by, v) and not v.hidden then
				self:drag(v, by.x, by.z, min(gap, p.speed * dt))
			end
		end
	end
end

-- `loose` = only those that no web holds yet.
local function nearest(self: Combat, u: Unit, radius: number, zone: Zone?, loose: boolean?): Unit?
	local x, z = u.x, u.z
	local cells = self.cells
	local best: Unit? = nil
	local bestD = radius * radius
	local goal = u.goal
	local watch = if zone then select(2, limits(u, zone)) else 0
	local watchSq = watch * watch
	for cx = floor((x - radius) / CELL) + 2048, floor((x + radius) / CELL) + 2048 do
		local base = cx * ROW
		for cz = floor((z - radius) / CELL) + 2048, floor((z + radius) / CELL) + 2048 do
			local cell = cells[base + cz]
			if cell then
				for _, v in cell do
					local dx, dz = v.x - x, v.z - z
					local d = dx * dx + dz * dz
					if
						d < bestD
						and v.owner ~= u.owner
						and hostile(self, u, v)
						and canHit(u, v)
						and not (loose and self.time < v.freeTill)
					then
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

local function choose(self: Combat, u: Unit)
	local reach = u.range + u.radius
	if u.def.heal then
		u.target = patient(self, u, max(reach, C.aggro))
		return
	end
	local zone = posted(u)
	local region = if zone then (limits(u, zone)) else 0
	local current = u.target
	local power = u.power
	local webs = power ~= nil and power.kind == "web"
	if current then
		if current.alive and hostile(self, u, current) and canHit(u, current) then
			local cx, cz = current.x, current.z
			local ox, oz, limit
			if zone then
				ox, oz, limit = zone.x, zone.z, region
			else
				ox, oz, limit = u.chaseX, u.chaseZ, C.leash + u.range
			end
			if (cx - ox) ^ 2 + (cz - oz) ^ 2 <= limit * limit then
				local dx, dz = cx - u.x, cz - u.z
				local touch = reach + current.radius
				if dx * dx + dz * dz <= touch * touch and not (webs and self.time < current.freeTill) then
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
	local sight = if zone then max(reach, min(region, 60)) else max(reach, C.aggro)
	local found = if webs then nearest(self, u, sight, zone, true) else nil
	found = found or nearest(self, u, sight, zone)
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
					if dx * dx + dz * dz <= radius * radius and serves(self, u.owner, v.owner) then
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

-- The moon goes dark: every friend around gets a shield that takes blows in place of its health.
local function eclipse(self: Combat, u: Unit, power: Types.Power)
	u.powerAt = self.time + power.every :: number
	table.insert(self.shots, { from = u.nid, to = u.nid })
	for _, v in around(self, u.x, u.z, power.radius :: number) do
		if serves(self, u.owner, v.owner) then
			v.shield = power.share :: number * v.maxHp
			v.shieldTill = self.time + power.seconds :: number
		end
	end
end

local function strike(self: Combat, u: Unit, target: Unit, distance: number, dt: number)
	local def = u.def
	u.readyAt = self.time + def.cooldown / buffed(u, "unit.haste", self.tick)
	u.foughtAt = self.time
	local times = 1
	if u.hidden then
		u.hidden = false
		times = (u.power :: Types.Power).times :: number
		table.insert(self.shots, { from = u.nid, to = u.nid })
	end
	table.insert(self.shots, { from = u.nid, to = target.nid })
	local heal = def.heal
	if heal then
		if target.scorchTill > self.time then
			return
		end
		target.hp = min(target.maxHp, target.hp + heal * u.maxHp / def.hp) -- stronger medics heal more
		return
	end
	local hit: Hit = {
		source = u,
		owner = u.owner,
		target = target,
		damage = u.damage * times * buffed(u, "unit.damage", self.tick),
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

---------------------------------------------------------------- spells

-- Whom a spell of this owner may hurt inside a circle: exactly those its soldiers could fight if they had been sent to
-- `goal`, the place aimed at. Hidden ones too, as with any blow that hits a whole area.
function Combat.prey(self: Combat, owner: string, goal: Zone?, x: number, z: number, radius: number): { Unit }
	local caster = ({ owner = owner, player = true, guard = false, goal = goal } :: any) :: Unit
	local out: { Unit } = {}
	for _, v in around(self, x, z, radius) do
		if hostile(self, caster, v) then
			table.insert(out, v)
		end
	end
	return out
end

-- Whom it helps there.
function Combat.friends(self: Combat, owner: string, x: number, z: number, radius: number): { Unit }
	local out: { Unit } = {}
	for _, v in around(self, x, z, radius) do
		if v.player and serves(self, owner, v.owner) then
			table.insert(out, v)
		end
	end
	return out
end

-- Damage without a soldier behind it, so nobody runs after anyone. Returns how much health it took.
function Combat.wound(self: Combat, v: Unit, amount: number, owner: string): number
	return hurt(self, v, amount, owner, nil)
end

function Combat.mend(self: Combat, v: Unit, share: number)
	if v.scorchTill <= self.time then
		v.hp = min(v.maxHp, v.hp + share * v.maxHp)
	end
end

function Combat.cover(self: Combat, v: Unit, share: number, seconds: number)
	v.shield = max(if v.shieldTill > self.time then v.shield else 0, share * v.maxHp)
	v.shieldTill = max(v.shieldTill, self.time + seconds)
end

function Combat.rally(self: Combat, v: Unit, seconds: number)
	local buffs: { [string]: number } = v.buffs or {} :: any
	v.buffs = buffs
	buffs.rally = self.tick + floor(seconds * 10)
end

-- Holds it where it is, like a web does.
function Combat.hold(self: Combat, v: Unit, seconds: number)
	if not v.alive or self.time < v.freeTill then
		return
	end
	v.pinnedTill = self.time + (if v.def.tier >= BOSS then seconds * Spells.BOSS_HOLD else seconds)
	v.freeTill = v.pinnedTill + (POWERS.bolas_spider.rest :: number)
	v.air = false
end

function Combat.hinder(self: Combat, v: Unit, slow: number, seconds: number)
	if v.def.tier < BOSS then
		v.slow, v.slowTill = slow, self.time + seconds
	end
end

-- Towards a point, or away from it for a distance below 0. Bosses stand too firmly.
function Combat.drag(self: Combat, v: Unit, x: number, z: number, distance: number)
	local dx, dz = x - v.x, z - v.z
	local d = sqrt(dx * dx + dz * dz)
	if v.alive and v.def.tier < BOSS and d > 0.5 then
		local k = min(distance, d * 0.8) / d
		moveTo(self, v, v.x + dx * k, v.z + dz * k)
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
	local pace = if self.time < u.slowTill then u.speed * u.slow else u.speed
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
		elseif u.pinnedTill == 0 then
			walk(self, u, target.x, target.z, min(pace * dt, edge - range * 0.9), false)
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
	if u.walking and u.pinnedTill == 0 then
		walk(self, u, u.postX, u.postZ, pace * dt, not u.guard)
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
						and (v.player or v.raider)
						and not v.hidden
						and not self:friendly(turret.owner, v.owner)
						and not apart(self, turret.owner, v.owner)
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
		local bite = if best.raider then best.maxHp * Raids.TURRET_BITE else 0
		hurt(self, best, max(turret.damage, bite), turret.owner, nil)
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
	if tick % CLOUD_TICKS == 0 then
		burn(self)
		smoulder(self, CLOUD_TICKS * dt)
	end
	pull(self, dt)
	local rising = self.rising[tick]
	if rising then
		self.rising[tick] = nil
		for _, r in rising do
			if not self.onRise(r.victim, r.by) then
				r.by.raised -= 1
			end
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
		if u.pinnedTill > 0 and self.time >= u.pinnedTill then
			u.pinnedTill = 0
			u.air = u.def.class == "flying"
		end
		if u.master and self.time >= u.fadesAt then
			kill(self, u, nil)
			continue
		end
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
			local power = u.power
			if not power then
				-- nothing special about it
			elseif power.kind == "eclipse" then
				if u.target and self.time >= u.powerAt then
					eclipse(self, u, power)
				end
			elseif power.kind == "pull" then
				if u.target and self.time >= u.powerAt then
					u.powerAt = self.time + power.every :: number
					table.insert(self.shots, { from = u.nid, to = u.nid })
					table.insert(self.pulls, {
						source = u,
						speed = power.speed :: number,
						radius = power.radius :: number,
						till = self.time + power.seconds :: number,
					})
				end
			elseif
				power.kind == "ambush"
				and not u.target
				and self.time - u.foughtAt >= power.rest :: number
			then
				u.hidden = true
			end
		end
		act(self, u, dt)
		if turn % 2 == 0 and u.alive and u.pinnedTill == 0 then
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
