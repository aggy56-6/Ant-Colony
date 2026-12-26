--!strict
-- Draws every soldier on the map from the server's packets. Each unit is a small record; a rig is borrowed from a pool
-- only while the unit is close enough to see, and all parts move through one BulkMoveTo per frame.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Units = require(Shared.Config.Units)
local Palette = require(Shared.Config.Palette)
local Net = require(Shared.Net)
local UnitCodec = require(Shared.Net.UnitCodec)
local Signal = require(Shared.Util.Signal)
local Ants = require(Shared.Models.Ants)
local State = require(script.Parent.Parent.State)
local Pace = require(script.Parent.Parent.Pace)
local Sides = require(script.Parent.Parent.World.Sides)
local Spells = require(script.Parent.Parent.World.Spells)
local Sight = require(script.Parent.Parent.World.Sight)

local DELAY = 0.22 -- seconds behind the newest snapshot, so there are always two to blend between
local HOVER = 7
local EVENT_COLOR = Color3.fromRGB(64, 24, 44) -- event enemies: no colony wears this
local PARK = CFrame.new(0, 9000, 0)
local POOL_LIMIT = 24 -- idle rigs kept per look
local POOL_TOTAL = 160 -- and in all; there are over 200 looks once colony colours count
local DETAIL_CAP, DETAIL_CAP_LOW = 1440, 560 -- parts in jointed rigs shown at once: about 50 and 20 soldiers
local FULL, FAR, CROWD = 1, 2, 3 -- Ants.build's versions: every detail, a few blocks, or jointed without the small parts
local FULL_AT = 48 -- studs within which every detail shows
local BUILDS_PER_FRAME = 8
local HATCH_TIME = Ants.falls.HATCH_TIME
local LATE = 0.8 -- seconds a death may wait for the blow that causes it
local HURT_TIME, CHEER_TIME, GREET_TIME = 0.45, 1.7, 2.4
local FLASHES, FLASH_TIME = 6, 0.09 -- hits lit up at once, and for how long
local LOOK_ROUND = 41 -- frames between two looks at who is near, per unit
local WARY_AT = 26 -- studs at which an enemy makes a unit take guard
local BAR_DISTANCE, BAR_LIMIT = 110, 40
local OFFSCREEN_PERIOD = 15 -- frames between updates of units nobody is looking at
local POWER_TIME = { web = 0.8, raise = 1, eclipse = 1.7, reborn = 1.2, pull = 1.1 } :: { [string]: number } -- how long using a power takes to watch
local GHOST_OWN, GHOST_ENEMY = 0.5, 0.86 -- how clear hidden ones are to their own side, and to the others
local TELEPORT = 40 -- studs in one snapshot; beyond this the unit jumps instead of gliding

export type Unit = {
	nid: number,
	def: Types.UnitDef,
	slot: number,
	army: number, -- 1..4 for soldiers of a barracks
	mutated: boolean,
	elite: boolean,
	hp: number,
	position: Vector3, -- as drawn, hover height included
	fly: boolean,
}
type Record = Unit & {
	key: string, -- model
	yaw: number,
	-- snapshot times and values, oldest first
	t0: number,
	x0: number,
	z0: number,
	a0: number,
	t1: number,
	x1: number,
	z1: number,
	a1: number,
	t2: number,
	x2: number,
	z2: number,
	a2: number,
	bornAt: number, -- -inf when it was already there on joining
	diesAt: number,
	attackAt: number,
	attackTime: number,
	special: boolean, -- the attack is the use of its power
	powerAt: number, -- when that begins; inf = not waiting to
	status: number, -- UnitCodec.STATUS bits
	ghost: number, -- how clear its parts are now
	sunk: number, -- 0..1, how far a flier has been pulled out of the sky
	spells: { [Spells.Kind]: Spells.Spell },
	target: number, -- who it strikes at
	far: number, -- a stinging flier's way to the target, along and down
	below: number,
	hurtAt: number, -- the moment a blow lands; may still lie ahead
	hurtPower: number,
	hurtX: number, -- direction of the push, world
	hurtZ: number,
	flashed: boolean,
	cheerAt: number,
	greetAt: number,
	greetYaw: number,
	wary: boolean,
	alert: number, -- 0..1, `wary` eased
	turn: number,
	surge: number,
	advance: number,
	spin: number,
	way: Ants.Way,
	gait: number,
	moving: number,
	drawnAt: number,
	rig: Ants.Rig?,
	look: string,
	lod: number,
	seenAt: number,
	mark: Sides.Mark?,
}
type Bar = { gui: BillboardGui, fill: Frame, nid: number }

local UnitRenderer = {
	hatched = Signal.new() :: Signal.Signal<Unit>,
	died = Signal.new() :: Signal.Signal<Unit>,
	power = Signal.new() :: Signal.Signal<Unit, Unit?, number>, -- who uses it, on whom, seconds until it shows
}
local STATUS = UnitCodec.STATUS
local SPELLS: { { kind: Spells.Kind, bit: number } } = {
	{ kind = "web", bit = STATUS.pinned },
	{ kind = "shield", bit = STATUS.shield },
	{ kind = "raised", bit = STATUS.raised },
}

local units: { [number]: Record } = {}
local dying: { Record } = {}
local total = 0
local newestSeq: number? = nil
local startedAt = 0
local frame = 0
local lowDetail = false
local showHealth = true
local detailed = 0 -- parts in jointed rigs now
local reach = 1 -- shrinks the full-detail distance while a crowd is over the cap
local sides: { [number]: Sides.Side } = {} -- by slot; whoever is not in here is an enemy
local folder: Folder

---------------------------------------------------------------- colours

local slotColors: { [number]: Color3 } = {}
local function slotColor(slot: number): Color3
	return slotColors[slot] or (if slot == 7 then EVENT_COLOR else Palette.neutral)
end

---------------------------------------------------------------- rig pool

local pool: { [string]: { Ants.Rig } } = {}
local idleCount = 0
local bulkParts: { BasePart } = {}
local bulkFrames: { CFrame } = {}

local function fade(u: Record, rig: Ants.Rig, ghost: number)
	if u.ghost ~= ghost then
		u.ghost = ghost
		for _, part in rig.parts do
			part.LocalTransparencyModifier = ghost
		end
	end
end

local function release(u: Record)
	local rig = u.rig
	if not rig then
		return
	end
	fade(u, rig, 0) -- the next to wear it may have nothing to hide
	u.rig = nil
	if u.lod ~= FAR then
		detailed -= #rig.parts
	end
	local idle = pool[u.look]
	if not idle then
		idle = {}
		pool[u.look] = idle
	end
	if #idle >= POOL_LIMIT or idleCount >= POOL_TOTAL then
		rig.model:Destroy()
		return
	end
	table.insert(idle, rig)
	idleCount += 1
	for _, part in rig.parts do
		table.insert(bulkParts, part)
		table.insert(bulkFrames, PARK)
	end
end

local function lift(u: Record, kind: Spells.Kind)
	local spell = u.spells[kind]
	if spell then
		Spells.put(spell, bulkParts, bulkFrames)
		u.spells[kind] = nil
	end
end

local function unmark(u: Record)
	for _, s in SPELLS do
		lift(u, s.kind)
	end
	if u.mark then
		Sides.put(u.mark, bulkParts, bulkFrames)
		u.mark = nil
	end
end

local function borrow(u: Record, lod: number, mayBuild: boolean): boolean
	local color = if u.elite then Palette.elite else slotColor(u.slot)
	local look = `{u.def.id}/{color:ToHex()}/{lod}/{u.mutated}`
	local idle = pool[look]
	local rig: Ants.Rig
	if idle and #idle > 0 then
		rig = table.remove(idle) :: Ants.Rig
		idleCount -= 1
	else
		if not mayBuild then
			return false
		end
		local grown = if u.elite then Palette.ELITE_SCALE elseif u.mutated then 1.15 else 1
		local made = Ants.build(u.key, color, u.def.scale * grown, lod)
		if u.mutated then
			for _, part in made.parts do
				part.Reflectance = 0.3
			end
		end
		made.model.Parent = folder
		rig = made
	end
	release(u)
	u.rig, u.look, u.lod = rig, look, lod
	if lod ~= FAR then
		detailed += #rig.parts
	end
	return true
end

---------------------------------------------------------------- health bars

local bars: { [number]: Bar } = {}
local freeBars: { Bar } = {}
local barCount = 0

local function makeBar(): Bar
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthBar"
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Active = false
	gui.Enabled = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(30, 24, 22)
	back.BorderSizePixel = 0
	back.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.Parent = back
	local round = corner:Clone()
	round.Parent = fill
	gui.Parent = folder
	return { gui = gui, fill = fill, nid = 0 }
end

local function hideBar(nid: number)
	local bar = bars[nid]
	if bar then
		bars[nid] = nil
		barCount -= 1
		bar.gui.Enabled = false
		bar.gui.Adornee = nil :: any
		table.insert(freeBars, bar)
	end
end

local function showBar(u: Record, rig: Ants.Rig)
	local shown = bars[u.nid]
	if not shown and barCount >= BAR_LIMIT then
		return
	end
	local bar: Bar = shown or table.remove(freeBars) or makeBar()
	if not shown then
		bars[u.nid] = bar
		barCount += 1
		bar.nid = u.nid
		local width = math.clamp(u.def.radius * 1.9, 2.6, 12)
		bar.gui.Size = UDim2.fromScale(width, width * 0.13 + 0.12)
		bar.fill.BackgroundColor3 = Sides.colors[UnitRenderer.side(u.nid)]
		bar.gui.Enabled = true
	end
	if bar.gui.Adornee ~= rig.parts[1] :: Instance then
		bar.gui.Adornee = rig.parts[1]
		bar.gui.StudsOffsetWorldSpace = Vector3.new(0, rig.height - rig.rest[1].Position.Y + 0.9, 0)
	end
	bar.fill.Size = UDim2.fromScale(math.max(0.04, u.hp), 1)
end

---------------------------------------------------------------- packets

local function add(s: UnitCodec.Spawn, now: number)
	local def = Units.list[s.def]
	if not def then
		return
	end
	local old = units[s.nid]
	if old then
		release(old)
		unmark(old)
		hideBar(s.nid)
	else
		total += 1
	end
	local fly = def.class == "flying" or def.id == "boss_wasp_queen"
	-- face the Picnic until the first move says otherwise
	local yaw = math.atan2(s.x, s.z)
	local u: Record = {
		nid = s.nid,
		def = def,
		slot = s.slot,
		army = s.army,
		mutated = s.flags % 2 == 1,
		elite = s.flags // UnitCodec.ELITE % 2 == 1,
		hp = s.hp,
		position = Vector3.new(s.x, if fly then HOVER else 0, s.z),
		key = Ants.keyFor(def),
		fly = fly,
		yaw = yaw,
		t0 = now,
		x0 = s.x,
		z0 = s.z,
		a0 = yaw,
		t1 = now,
		x1 = s.x,
		z1 = s.z,
		a1 = yaw,
		t2 = now,
		x2 = s.x,
		z2 = s.z,
		a2 = yaw,
		bornAt = if now - startedAt < 2 then -math.huge else now,
		diesAt = math.huge,
		attackAt = -math.huge,
		attackTime = 1,
		special = false,
		powerAt = math.huge,
		status = s.flags // 2 % 16,
		ghost = 0,
		sunk = 0,
		spells = {},
		target = 0,
		far = 0,
		below = 0,
		hurtAt = -math.huge,
		hurtPower = 0,
		hurtX = 0,
		hurtZ = 0,
		flashed = true,
		cheerAt = -math.huge,
		greetAt = -math.huge,
		greetYaw = 0,
		wary = false,
		alert = 0,
		turn = 0,
		surge = 0,
		advance = 1,
		spin = 0,
		way = Ants.falls.way(fly, def.tier >= 12, s.nid),
		gait = s.nid * 0.37 % 1,
		moving = 0,
		drawnAt = now,
		rig = nil,
		look = "",
		lod = 0,
		seenAt = -math.huge,
		mark = nil,
	}
	units[s.nid] = u
	if u.bornAt > 0 then
		UnitRenderer.hatched:Fire(u)
	end
end

local function move(m: UnitCodec.Move, now: number)
	local u = units[m.nid]
	if not u then
		return
	end
	u.hp = m.hp
	if m.hp >= 1 then
		hideBar(m.nid)
	end
	local jumped = math.abs(m.x - u.x2) + math.abs(m.z - u.z2) > TELEPORT
	-- Units at rest are sent rarely. Hold the old spot until just now, or the first step would be smeared over the pause.
	if now - u.t2 > 0.35 or jumped then
		u.t1, u.x1, u.z1, u.a1 = now - 0.2, u.x2, u.z2, u.a2
		u.t2 = now - 0.2
		if jumped then
			u.x1, u.z1, u.a1 = m.x, m.z, m.yaw
			u.x2, u.z2, u.a2 = m.x, m.z, m.yaw
		end
	end
	u.t0, u.x0, u.z0, u.a0 = u.t1, u.x1, u.z1, u.a1
	u.t1, u.x1, u.z1, u.a1 = u.t2, u.x2, u.z2, u.a2
	u.t2, u.x2, u.z2, u.a2 = now, m.x, m.z, m.yaw
end

local function onUnits(spawns: buffer?, deaths: buffer?, marks: buffer?)
	local now = os.clock()
	if deaths then
		for _, nid in UnitCodec.decodeDeaths(deaths) do
			local u = units[nid]
			if u then
				units[nid] = nil
				total -= 1
				hideBar(nid)
				-- a blow still on its way lands first
				unmark(u)
				u.status = 0
				u.diesAt = math.max(now + DELAY, math.min(u.hurtAt, now + LATE))
				table.insert(dying, u)
				UnitRenderer.died:Fire(u)
			end
		end
	end
	if spawns then
		for _, s in UnitCodec.decodeSpawns(spawns) do
			add(s, now)
		end
	end
	if marks then
		for _, m in UnitCodec.decodeMarks(marks) do
			local u = units[m.nid]
			if u then
				u.status = m.status
			end
		end
	end
end

local function onMoves(packet: buffer)
	local seq, list = UnitCodec.decodeMoves(packet)
	if newestSeq then
		local ahead = (seq - newestSeq) % 65536
		if ahead == 0 or ahead >= 32768 then
			return
		end
	end
	newestSeq = seq
	local now = os.clock()
	for _, m in list do
		move(m, now)
	end
end

local function attackTime(def: Types.UnitDef): number
	-- bosses take their time, so everybody sees it coming
	return if def.tier >= 12
		then math.min(def.cooldown * 0.9, 1.5)
		else math.clamp(def.cooldown * 0.85, 0.35, 1.1)
end
-- Seconds between a shot packet and the moment the blow lands on screen.
function UnitRenderer.strikeDelay(def: Types.UnitDef): number
	return attackTime(def) * Ants.STRIKE_AT
end

-- Seconds a shot is in the air; matches the speeds in EffectsController.
function UnitRenderer.flight(def: Types.UnitDef, distance: number): number
	return if def.projectile == "glob"
		then distance / 60
		elseif def.projectile == "spit" then distance / 85
		else 0
end

local function hurt(u: Record, at: number, power: number, dx: number, dz: number)
	-- one flinch at a time, or a unit under fire would only shiver
	if power < 0.15 or at < u.hurtAt + HURT_TIME + 0.1 then
		return
	end
	local long = math.max(0.01, math.sqrt(dx * dx + dz * dz))
	u.hurtAt, u.hurtPower, u.hurtX, u.hurtZ, u.flashed = at, power, dx / long, dz / long, false
	u.wary = true
end
-- How hard a hit from one kind of unit shakes another.
local function force(from: Types.UnitDef, to: Types.UnitDef): number
	return math.min(1, math.sqrt(from.damage / to.hp * 6))
end

local function fallen(nid: number): Record?
	for i = #dying, 1, -1 do
		if dying[i].nid == nid then
			return dying[i]
		end
	end
	return nil
end

local function strike(u: Record, target: Record, now: number)
	local def = u.def
	local dx, dz = target.position.X - u.position.X, target.position.Z - u.position.Z
	local distance = math.sqrt(dx * dx + dz * dz)
	if u.fly and def.projectile == "sting" then
		local size = def.scale
		u.far = math.clamp(distance - target.def.radius * 0.6 - 0.4 * size, 0, 9 + 2 * size)
		u.below =
			math.clamp(u.position.Y - target.position.Y - target.def.radius * 0.7 - 1.7 * size, 0, HOVER)
	end
	if def.heal then
		return
	end
	local at = now + UnitRenderer.strikeDelay(def) + UnitRenderer.flight(def, distance)
	hurt(target, at, force(def, target.def), dx, dz)
	if target.diesAt < math.huge and target.diesAt < at then -- the death arrived before the shot that caused it
		target.diesAt = math.min(at, now + LATE)
	end
	local splash = def.splash
	if splash and target.rig then
		for _, other in units do
			local ox, oz = other.position.X - target.position.X, other.position.Z - target.position.Z
			if
				other ~= target
				and other.rig
				and other.slot ~= u.slot
				and ox * ox + oz * oz < splash * splash
			then
				hurt(other, at, 0.7 * force(def, other.def), ox, oz)
			end
		end
	end
end

-- An ambush is the blow that follows in the same packet and a phoenix rises where it fell; every other power waits until
-- the last blow is over.
local function usePower(u: Record, now: number)
	local power = Units.powers[u.def.id]
	if not power then
		return
	end
	local delay = 0
	if power.kind == "ambush" then
		u.special, u.attackAt, u.attackTime = true, now, attackTime(u.def)
		u.status -= bit32.band(u.status, STATUS.hidden)
	elseif power.kind == "reborn" then
		u.powerAt = now
	else
		u.powerAt = math.max(now, u.attackAt + u.attackTime)
		delay = u.powerAt - now
	end
	UnitRenderer.power:Fire(u, units[u.target] or fallen(u.target), delay)
end

local function onShots(packet: buffer)
	local now = os.clock()
	for _, s in UnitCodec.decodeShots(packet) do
		local u = units[s.from]
		if u and s.from == s.to then
			usePower(u, now)
		elseif u and (now - u.attackAt > 0.15 or u.special) then
			if not u.special or now - u.attackAt >= u.attackTime then -- a power is played to its end
				u.special = false
				u.attackAt = now
				u.attackTime = attackTime(u.def)
			end
			u.target = s.to
			u.wary = not u.def.heal
			local target = units[s.to] or fallen(s.to)
			if target then
				strike(u, target, now)
			end
		end
	end
end

---------------------------------------------------------------- drawing

local TAU = 2 * math.pi
local function mixAngle(a: number, b: number, k: number): number
	return a + ((b - a + math.pi) % TAU - math.pi) * k
end

-- Position on the ground and heading at `at` (already delayed).
local function sample(u: Record, at: number): (number, number, number)
	if at >= u.t2 then
		return u.x2, u.z2, u.a2
	elseif at >= u.t1 then
		local k = (at - u.t1) / (u.t2 - u.t1)
		return u.x1 + (u.x2 - u.x1) * k, u.z1 + (u.z2 - u.z1) * k, mixAngle(u.a1, u.a2, k)
	elseif at > u.t0 then
		local k = (at - u.t0) / (u.t1 - u.t0)
		return u.x0 + (u.x1 - u.x0) * k, u.z0 + (u.z1 - u.z0) * k, mixAngle(u.a0, u.a1, k)
	end
	return u.x0, u.z0, u.a0
end

-- One state for everybody; every field is set anew before each use.
local pose: Ants.State = { moving = 0, attack = 0, fly = false, gait = 0 }
local function resetPose(u: Record)
	pose.moving, pose.attack, pose.fly, pose.gait = u.moving, 0, u.fly, u.gait
	pose.seed = u.nid
	pose.advance, pose.spin, pose.turn, pose.surge = u.advance, u.spin, u.turn, u.surge
	pose.alert, pose.hurt, pose.cheer, pose.greet = u.alert, nil, nil, nil
	pose.special = u.special
	pose.limp, pose.splay, pose.crouch = 0, 0.6 * u.sunk, 0
end

local flashes: { { light: Highlight, till: number } } = {}
local function flash(rig: Ants.Rig, now: number)
	if lowDetail or GuiService.ReducedMotionEnabled then
		return
	end
	for i = 1, FLASHES do
		local f = flashes[i]
		if not f then
			local light = Instance.new("Highlight")
			light.FillColor = Color3.new(1, 1, 1)
			light.FillTransparency = 0.4
			light.OutlineTransparency = 1
			light.DepthMode = Enum.HighlightDepthMode.Occluded
			light.Enabled = false
			light.Parent = folder
			f = { light = light, till = 0 }
			flashes[i] = f
		end
		if f.till == 0 then
			f.light.Adornee = rig.model
			f.light.Enabled = true
			f.till = now + FLASH_TIME
			return
		end
	end
end
local function fadeFlashes(now: number)
	for _, f in flashes do
		if f.till > 0 and now >= f.till then
			f.till = 0
			f.light.Enabled = false
			f.light.Adornee = nil :: any
		end
	end
end

-- The blow it is reeling from, turned into its own space.
local function reel(u: Record, now: number)
	local p = (now - u.hurtAt) / HURT_TIME
	if p <= 0 or p >= 1 then
		return
	end
	local c, s = math.cos(u.yaw), math.sin(u.yaw)
	pose.hurt, pose.hurtPower = p, u.hurtPower
	pose.hurtX, pose.hurtZ = u.hurtX * c - u.hurtZ * s, u.hurtX * s + u.hurtZ * c
	if not u.flashed then
		u.flashed = true
		if u.rig and u.lod ~= FAR and u.hurtPower > 0.3 then
			flash(u.rig, now)
		end
	end
end

local function draw(u: Record, rig: Ants.Rig, root: CFrame, now: number)
	local n = #bulkParts
	Ants.pose(rig, root, now + u.nid * 0.73, pose, bulkFrames, n)
	table.move(rig.parts, 1, #rig.parts, n + 1, bulkParts)
end

local function advance(u: Record, now: number)
	local x, z, yaw = sample(u, now - DELAY)
	local old = u.position
	local dt = now - u.drawnAt
	if dt > 0 then
		local dx, dz = x - old.X, z - old.Z
		local dist = math.sqrt(dx * dx + dz * dz)
		local speed = dist / dt
		-- look the target in the eye while striking
		local foe = if now - u.attackAt < u.attackTime * 0.6 then units[u.target] else nil
		if foe and foe ~= u then
			local fx, fz = foe.position.X - x, foe.position.Z - z
			if fx * fx + fz * fz > 1 then
				yaw = math.atan2(-fx, -fz)
			end
		end
		-- smooth the 1.4 degree steps and snap turns of the packed heading
		local turned = mixAngle(u.yaw, yaw, math.min(1, dt * 12)) - u.yaw
		u.yaw += turned
		u.alert += ((if u.wary then 1 else 0) - u.alert) * math.min(1, dt * 4)
		Ants.follow(u, if u.rig then u.rig.stride else 3, speed / (u.def.speed * 0.5), dist, turned, dt)
		u.drawnAt = now
	end
	local y = 0
	if u.fly then
		local down = if bit32.btest(u.status, STATUS.pinned) then 1 else 0
		u.sunk += (down - u.sunk) * math.min(1, dt * 9)
		y = (HOVER + math.sin(now * 1.7 + u.nid) * 0.6) * (1 - u.sunk)
	end
	u.position = Vector3.new(x, y, z)
end

-- Now and then each drawn unit looks about: enemies put it on guard, an idle nestmate gets its antennae touched.
local function lookRound(u: Record, now: number)
	local at, mate = u.position, nil :: Record?
	local close = math.huge
	local wary = now - u.attackAt < 3 or now - u.hurtAt < 3
	for _, other in units do
		local delta = other.position - at
		local gap = math.sqrt(delta.X * delta.X + delta.Z * delta.Z) - other.def.radius
		if other.slot ~= u.slot then
			wary = wary or gap < WARY_AT
		elseif
			gap < close
			and other ~= u
			and other.moving < 0.03
			and now - other.greetAt > 9
			and other.fly == u.fly
		then
			mate, close = other, gap
		end
	end
	u.wary = wary
	if mate and not wary and close < u.def.radius + 2.5 and u.moving < 0.03 and now - u.greetAt > 9 then
		local delta = mate.position - at
		local heading = math.atan2(-delta.X, -delta.Z)
		local mine = mixAngle(0, heading - u.yaw, 1)
		local theirs = mixAngle(0, heading + math.pi - mate.yaw, 1)
		if math.abs(mine) < 2 and math.abs(theirs) < 2 then
			u.greetAt, u.greetYaw = now, mine
			mate.greetAt, mate.greetYaw = now, theirs
		end
	end
end

local function stepLiving(now: number, eye: Vector3)
	local cap = if lowDetail then DETAIL_CAP_LOW else DETAIL_CAP * Pace.crowd
	if detailed > cap then
		reach = math.max(0.1, reach * 0.97)
	elseif detailed < cap * 0.8 then
		reach = math.min(1, reach * 1.004)
	end
	local farAt = (if lowDetail then 70 else 140) * reach
	local fullAt = if lowDetail then 0 else FULL_AT * reach
	local hideAt = if lowDetail then 380 else 850
	local budget = BUILDS_PER_FRAME

	for nid, u in units do
		local size = u.def.radius * 2 + 4
		local distance = (u.position - eye).Magnitude
		-- big creatures stay detailed and visible for longer
		local scale = math.max(1, u.def.radius / 2)
		local visible = distance < hideAt * scale and Sight.sees(u.position, size * 1.5)
		local period = if not visible
			then OFFSCREEN_PERIOD
			elseif distance < Pace.smooth then 1
			elseif distance < 260 then 2
			else 4
		if (frame + nid) % period ~= 0 then
			continue
		end
		advance(u, now)
		if not visible then
			if u.rig and now - u.seenAt > 0.6 then
				release(u)
				unmark(u)
				hideBar(nid)
			end
			continue
		end
		u.seenAt = now
		-- a little hysteresis so units on the border don't flicker between versions
		local limit = farAt * scale * (if u.lod == FAR then 0.92 else 1.05)
		local near = fullAt * scale * (if u.lod == FULL then 1.08 else 0.95)
		local lod = if distance > limit then FAR elseif distance > near then CROWD else FULL
		if not u.rig or u.lod ~= lod then
			local before = u.rig
			if not borrow(u, lod, budget > 0) then
				if not before then
					continue
				end
			else
				budget -= 1
			end
		end
		local rig = u.rig :: Ants.Rig

		if lod ~= FAR and (frame + nid) % LOOK_ROUND == 0 then
			lookRound(u, now)
		end
		if now >= u.powerAt then
			u.special, u.attackAt, u.powerAt = true, u.powerAt, math.huge
			u.attackTime = POWER_TIME[(Units.powers[u.def.id] :: Types.Power).kind] or 1
		end
		resetPose(u)
		local root = CFrame.new(u.position) * CFrame.Angles(0, u.yaw, 0)
		local age = now - u.bornAt
		if age < HATCH_TIME then
			local ground = Vector3.new(u.position.X, 0, u.position.Z)
			root = CFrame.new(ground)
				* CFrame.Angles(0, u.yaw, 0)
				* Ants.falls.hatch(age / HATCH_TIME, rig, u.position.Y, pose)
		end
		local attack = (now - u.attackAt) / u.attackTime
		if attack < 1 then
			pose.attack, pose.far, pose.below = attack, u.far, u.below
		end
		reel(u, now)
		local cheer = (now - u.cheerAt) / CHEER_TIME
		if cheer > 0 and cheer < 1 then
			pose.cheer = cheer
		end
		local greet = (now - u.greetAt) / GREET_TIME
		if greet < 1 then
			local e = math.min(1, 4 * greet, 4 * (1 - greet)) * math.max(0, 1 - u.moving * 4) * (1 - u.alert)
			pose.greet, pose.greetYaw = e, u.greetYaw
		end
		draw(u, rig, root, now)
		local side: Sides.Side = sides[u.slot] or "enemy"
		local hidden = bit32.btest(u.status, STATUS.hidden)
		local secret = hidden and side == "enemy" -- a shimmer is all the others get
		fade(u, rig, if secret then GHOST_ENEMY elseif hidden then GHOST_OWN else 0)
		if u.mark and (secret or u.mark.side ~= side) then
			unmark(u)
		end
		if not secret then
			if not u.mark then
				u.mark = Sides.take(side, u.def.radius, folder)
			end
			Sides.place(u.mark :: Sides.Mark, u.position, rig.height, now, nid, bulkParts, bulkFrames)
		end
		for _, s in SPELLS do
			if lod == FAR or not bit32.btest(u.status, s.bit) then
				lift(u, s.kind)
				continue
			end
			local spell = u.spells[s.kind] or Spells.take(s.kind, u.def.radius, folder)
			u.spells[s.kind] = spell
			Spells.place(spell, u.position, rig.height, now, nid, bulkParts, bulkFrames)
		end
		if showHealth and not secret and u.hp < 1 and u.hp > 0 and distance < BAR_DISTANCE * scale then
			showBar(u, rig)
		else
			hideBar(nid)
		end
	end
end

-- The fallen go down each in their own way, rest a moment, then sink into the soil.
local function stepDying(now: number)
	for i = #dying, 1, -1 do
		local u = dying[i]
		local rig = u.rig
		local k = (now - u.diesAt) / Ants.falls.time[u.way]
		if k >= 1 or not rig then
			release(u)
			dying[i] = dying[#dying]
			dying[#dying] = nil
			continue
		end
		if k < 0 then
			advance(u, now)
		end
		resetPose(u)
		local before = math.max(0, 1 - 6 * math.max(0, k)) -- what it was doing fades out as it falls
		pose.moving, pose.turn, pose.surge, pose.alert =
			u.moving * before, u.turn * before, u.surge * before, u.alert * before
		local attack = (now - u.attackAt) / u.attackTime
		if attack < 1 then
			pose.attack, pose.far, pose.below = attack, u.far * before, u.below * before
		end
		reel(u, now)
		local ground = CFrame.new(u.position.X, 0, u.position.Z) * CFrame.Angles(0, u.yaw, 0)
		local side = if u.nid % 2 == 0 then 1 else -1
		local root = ground * Ants.falls.die(u.way, k, rig, side, u.position.Y, pose)
		if Sight.sees(u.position, u.def.radius * 3 + 6) then
			draw(u, rig, root, now)
		end
	end
end

local function step()
	if not Workspace.CurrentCamera then
		return
	end
	frame += 1
	local now = os.clock()
	stepLiving(now, Sight.look())
	stepDying(now)
	fadeFlashes(now)
	if #bulkParts > 0 then
		Workspace:BulkMoveTo(bulkParts :: any, bulkFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(bulkParts)
		table.clear(bulkFrames)
	end
end

---------------------------------------------------------------- public

function UnitRenderer.count(): number
	return total
end
-- Where the unit is drawn (fliers at hover height), or nil if it is gone.
function UnitRenderer.position(nid: number): Vector3?
	local u = units[nid]
	return if u then u.position else nil
end
function UnitRenderer.get(nid: number): Unit?
	return units[nid]
end
-- Network ids of living units within `radius` studs of a point, height ignored.
function UnitRenderer.near(point: Vector3, radius: number): { number }
	local out = {}
	local limit = radius * radius
	for nid, u in units do
		local dx, dz = u.position.X - point.X, u.position.Z - point.Z
		if dx * dx + dz * dz <= limit then
			table.insert(out, nid)
		end
	end
	return out
end
-- The living soldiers of one of the player's armies.
function UnitRenderer.own(army: string): { Unit }
	local key = tonumber(army)
	local out: { Unit } = {}
	for _, u in units do
		if u.army == key and sides[u.slot] == "mine" then
			table.insert(out, u)
		end
	end
	return out
end
-- World point a unit's shot will leave from at its next strike; nil when it has none or is only a few blocks far away.
local muzzles: { [string]: Vector3 } = {} -- zero = shoots nothing
function UnitRenderer.muzzle(nid: number): Vector3?
	local u = units[nid]
	local rig = u and u.rig
	if not rig or u.lod == FAR then
		return nil
	end
	local offset: Vector3 = muzzles[u.def.id] or Ants.muzzle(rig) or Vector3.zero
	muzzles[u.def.id] = offset
	if offset == Vector3.zero then
		return nil
	end
	return CFrame.new(u.position) * CFrame.Angles(0, u.yaw, 0) * offset
end
-- Everybody of one colony around a point dances, not quite together.
function UnitRenderer.cheer(slot: number, point: Vector3, radius: number)
	local now = os.clock()
	for _, nid in UnitRenderer.near(point, radius) do
		local u = units[nid]
		if u.slot == slot and now - u.cheerAt > CHEER_TIME then
			u.cheerAt = now + 0.2 + nid * 0.137 % 0.8
		end
	end
end
-- Whose side a unit is on, as seen by this player.
function UnitRenderer.side(nid: number): Sides.Side
	local u = units[nid]
	return if u then sides[u.slot] or "enemy" else "enemy"
end
function UnitRenderer.color(nid: number): Color3
	local u = units[nid]
	return slotColor(if u then u.slot else 0)
end

function UnitRenderer.Init()
	startedAt = os.clock()
	folder = Instance.new("Folder")
	folder.Name = "Units"
	folder.Parent = Workspace
	Net.on("Units", onUnits)
	Net.on("UnitMoves", onMoves)
	Net.on("UnitShots", onShots)
end

function UnitRenderer.Start()
	startedAt = os.clock()
	local mine = tostring((Players.LocalPlayer :: Player).UserId)
	local function choose()
		local allies = (State.world.allies or {})[mine] or {}
		for slot = 1, 6 do
			local plot = (State.world.plots or {})[tostring(slot)]
			local owner = plot and plot.owner
			local side: Sides.Side? = if owner == mine
				then "mine"
				elseif owner and allies[owner] then "ally"
				else nil
			if sides[slot] ~= side then
				sides[slot] = side :: any
				for nid, u in units do
					if u.slot == slot then
						hideBar(nid) -- comes back in its new colour
					end
				end
			end
		end
	end
	State.observe("world.allies", choose)
	State.observe("world.plots", function(plots: { [string]: Types.PublicPlot }?)
		choose()
		for slot = 1, 6 do
			local plot = plots and plots[tostring(slot)]
			local color = plot and plot.color and Palette.colony[plot.color] or nil
			if slotColors[slot] ~= color then
				slotColors[slot] = color :: any
				for _, u in units do
					if u.slot == slot then
						release(u)
					end
				end
			end
		end
	end)
	State.observe("me.settings.lowDetail", function(value: any)
		lowDetail = value == true
	end)
	State.observe("me.settings.showHealth", function(value: any)
		showHealth = value ~= false
	end)
	RunService.PreRender:Connect(step)
end
return UnitRenderer
