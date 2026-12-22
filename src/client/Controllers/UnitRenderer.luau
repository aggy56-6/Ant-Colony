--!strict
-- Draws every soldier on the map from the server's packets. Each unit is a small record; a rig is borrowed from a pool
-- only while the unit is close enough to see, and all parts move through one BulkMoveTo per frame.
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
local HATCH_TIME, DEATH_TIME = 0.45, 1.1
local BAR_DISTANCE, BAR_LIMIT = 110, 40
local OFFSCREEN_PERIOD = 15 -- frames between updates of units nobody is looking at
local TELEPORT = 40 -- studs in one snapshot; beyond this the unit jumps instead of gliding

export type Unit = {
	nid: number,
	def: Types.UnitDef,
	slot: number,
	mutated: boolean,
	hp: number,
	position: Vector3, -- as drawn, hover height included
}
type Record = Unit & {
	key: string, -- model
	fly: boolean,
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
	gait: number,
	moving: number,
	drawnAt: number,
	rig: Ants.Rig?,
	look: string,
	lod: number,
	seenAt: number,
}
type Bar = { gui: BillboardGui, fill: Frame, nid: number }

local UnitRenderer = {
	hatched = Signal.new() :: Signal.Signal<Unit>,
	died = Signal.new() :: Signal.Signal<Unit>,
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
local mySlot = 0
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

local function release(u: Record)
	local rig = u.rig
	if not rig then
		return
	end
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

local function borrow(u: Record, lod: number, mayBuild: boolean): boolean
	local color = slotColor(u.slot)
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
		local made = Ants.build(u.key, color, u.def.scale * (if u.mutated then 1.15 else 1), lod)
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
		bar.fill.BackgroundColor3 = if u.slot == mySlot
			then Color3.fromRGB(112, 214, 96)
			else Color3.fromRGB(236, 84, 68)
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
		mutated = s.flags % 2 == 1,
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
		gait = s.nid * 0.37 % 1,
		moving = 0,
		drawnAt = now,
		rig = nil,
		look = "",
		lod = 0,
		seenAt = -math.huge,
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

local function onUnits(spawns: buffer?, deaths: buffer?)
	local now = os.clock()
	if deaths then
		for _, nid in UnitCodec.decodeDeaths(deaths) do
			local u = units[nid]
			if u then
				units[nid] = nil
				total -= 1
				hideBar(nid)
				u.diesAt = now + DELAY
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
	return math.clamp(def.cooldown * 0.85, 0.35, 1.1)
end
-- Seconds between a shot packet and the moment the blow lands on screen.
function UnitRenderer.strikeDelay(def: Types.UnitDef): number
	return attackTime(def) * Ants.STRIKE_AT
end

local function onShots(packet: buffer)
	local now = os.clock()
	for _, s in UnitCodec.decodeShots(packet) do
		local u = units[s.from]
		if u and now - u.attackAt > 0.15 then
			u.attackAt = now
			u.attackTime = attackTime(u.def)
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

local pose: Ants.State = { moving = 0, attack = 0, fly = false, gait = 0 }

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
		u.moving += (math.min(1, speed / (u.def.speed * 0.5)) - u.moving) * math.min(1, dt * 10)
		local rig = u.rig
		if rig then
			-- feet follow the ground, but never whirr faster than the eye can read
			u.gait = (u.gait + math.min(dist / rig.stride, 4.5 * dt)) % 1000
		end
		-- smooth the 1.4 degree steps and snap turns of the packed heading
		u.yaw = mixAngle(u.yaw, yaw, math.min(1, dt * 12))
		u.drawnAt = now
	end
	local y = if u.fly then HOVER + math.sin(now * 1.7 + u.nid) * 0.6 else 0
	u.position = Vector3.new(x, y, z)
end

local function stepLiving(now: number, camera: Camera)
	local eye = camera.CFrame
	local eyeAt = eye.Position
	local look, right, up = eye.LookVector, eye.RightVector, eye.UpVector
	local viewport = camera.ViewportSize
	local tanY = math.tan(math.rad(camera.FieldOfView) / 2)
	local tanX = tanY * viewport.X / math.max(1, viewport.Y)
	local cap = if lowDetail then DETAIL_CAP_LOW else DETAIL_CAP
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
		local delta = u.position - eyeAt
		local size = u.def.radius * 2 + 4
		local distance = delta.Magnitude
		-- big creatures stay detailed and visible for longer
		local scale = math.max(1, u.def.radius / 2)
		local depth = delta:Dot(look)
		local visible = distance < hideAt * scale
			and depth > -size
			and math.abs(delta:Dot(right)) < depth * tanX + size * 1.5
			and math.abs(delta:Dot(up)) < depth * tanY + size * 1.5
		local period = if not visible
			then OFFSCREEN_PERIOD
			elseif distance < 110 then 1
			elseif distance < 260 then 2
			else 4
		if (frame + nid) % period ~= 0 then
			continue
		end
		advance(u, now)
		if not visible then
			if u.rig and now - u.seenAt > 0.6 then
				release(u)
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

		local root = CFrame.new(u.position) * CFrame.Angles(0, u.yaw, 0)
		local age = now - u.bornAt
		if age < HATCH_TIME then
			-- pops out of the ground and overshoots
			local k = age / HATCH_TIME
			root *= CFrame.new(0, -rig.height * (1 - k) ^ 2 + math.sin(k * math.pi) * 1.6, 0) * CFrame.Angles(
				(1 - k) * 0.7,
				0,
				0
			)
		end
		local attack = (now - u.attackAt) / u.attackTime
		pose.moving = u.moving
		pose.attack = if attack < 1 then attack else 0
		pose.fly = u.fly
		pose.gait = u.gait
		draw(u, rig, root, now)
		if showHealth and u.hp < 1 and u.hp > 0 and distance < BAR_DISTANCE * scale then
			showBar(u, rig)
		else
			hideBar(nid)
		end
	end
end

-- The fallen flip onto their backs with legs curled, rest a moment, then sink into the soil.
local function stepDying(now: number)
	for i = #dying, 1, -1 do
		local u = dying[i]
		local rig = u.rig
		local k = (now - u.diesAt) / DEATH_TIME
		if k >= 1 or not rig then
			release(u)
			dying[i] = dying[#dying]
			dying[#dying] = nil
			continue
		end
		if k < 0 then
			advance(u, now)
		end
		k = math.max(k, 0)
		local flip = math.min(1, k / 0.35)
		local sink = math.max(0, (k - 0.55) / 0.45)
		local mid = rig.height * 0.42
		local ground = Vector3.new(u.position.X, 0, u.position.Z)
		local height = u.position.Y * (1 - flip * flip)
			+ mid
			+ math.sin(flip * math.pi) * 1.8
			- sink * sink * rig.height
		local side = if u.nid % 2 == 0 then 1 else -1
		pose.moving, pose.attack, pose.fly, pose.gait = 0, 0, flip > 0.3, u.gait
		draw(
			u,
			rig,
			CFrame.new(ground + Vector3.new(0, height, 0))
				* CFrame.Angles(0, u.yaw, flip * math.pi * 0.94 * side)
				* CFrame.new(0, -mid, 0),
			now * (1 - flip)
		)
	end
end

local function step()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	frame += 1
	local now = os.clock()
	stepLiving(now, camera)
	stepDying(now)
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
	State.observe("world.plots", function(plots: { [string]: Types.PublicPlot }?)
		local mine = tostring((Players.LocalPlayer :: Player).UserId)
		mySlot = 0
		for slot = 1, 6 do
			local plot = plots and plots[tostring(slot)]
			local color = plot and plot.color and Palette.colony[plot.color] or nil
			if plot and plot.owner == mine then
				mySlot = slot
			end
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
