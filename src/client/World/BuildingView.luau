--!strict
-- The picture of one placed building: finished model or dig site, detail level, idle animation and the finishing pop.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Grid = require(Shared.Logic.Grid)
local Kit = require(Shared.Models.Kit)
local Scaffold = require(script.Parent.Scaffold)
local Templates = require(script.Parent.Templates)

export type Tier = number -- 0 unloaded, 1 far, 2 middle, 3 near
type Moving = {
	part: BasePart,
	base: CFrame,
	kind: string,
	phase: number,
	clear: number,
	late: number, -- half a beat behind when its hinge is on the building's right, so two hammers take turns
}
type Bounce = "drop" | "finish" | "collect" | "boost"
type Still = { part: BasePart, base: CFrame }

export type View = {
	uid: string,
	slot: string,
	mine: boolean,
	def: Types.BuildingDef,
	built: boolean,
	color: Color3,
	mutation: string?,
	crew: number, -- forager: workers there now. Without any it stands still and its lamps are out
	staffedAt: number, -- when that last changed
	cframe: CFrame, -- ground centre
	half: number, -- half of the footprint's longer side, studs
	height: number,
	tier: Tier,
	model: Model?,
	hidden: boolean,
	seen: boolean, -- was in view in the last frame
	groups: { Instance }, -- { fine, medium }
	moving: { Moving },
	lights: { Light },
	rising: { BasePart }, -- dig site only: the building's parts from the ground up
	raised: number, -- how many of `rising` are showing
	popAt: number?,
	bounce: Bounce?,
	bounceAt: number,
	still: { Still }, -- while it bounces: every part `moving` leaves alone
}

local FOREIGN_PROGRESS = 0.4 -- other players' sites don't replicate a finish time
local POP = 0.45
local BOUNCE: { [string]: { time: number, size: number, swings: number } } = {
	drop = { time = 0.75, size = 0.2, swings = 1.5 }, -- a new dig site falls into place
	finish = { time = 0.6, size = 0.13, swings = 2 },
	collect = { time = 0.45, size = 0.075, swings = 1.5 },
	boost = { time = 0.9, size = 0.17, swings = 2.5 },
}
local FALL, FALL_FROM = 0.3, 5 -- share of a drop spent in the air, and from how high
local ANIMATED = {
	Spin = true,
	Bob = true,
	Glow = true,
	Wave = true,
	Hang = true,
	Orbit = true,
	Float = true,
	Flap = true,
	Strike = true,
}
local TAU = 2 * math.pi

local View = {}

-- The type definitions don't admit a nil Parent, which is how detached detail is kept.
local function attach(inst: Instance, parent: Instance?)
	(inst :: any).Parent = parent
end

function View.new(
	uid: string,
	slot: string,
	mine: boolean,
	b: Types.PublicBuilding,
	plot: CFrame,
	color: Color3
): View
	local def = Buildings.get(b.id)
	return {
		uid = uid,
		slot = slot,
		mine = mine,
		def = def,
		built = b.built,
		color = color,
		mutation = b.mutation,
		crew = if def.jobs then b.crew or 0 else 0,
		staffedAt = -math.huge,
		cframe = plot * Grid.localCFrame(def, b.x, b.z, b.rot),
		half = math.max(def.size[1], def.size[2]) * Game.TILE / 2,
		height = 8,
		tier = 0,
		hidden = false,
		seen = false,
		groups = {},
		moving = {},
		lights = {},
		rising = {},
		raised = 0,
		bounceAt = 0,
		still = {},
	}
end

-- Ends every motion with each part back where it belongs. Needed before anything else moves the model.
local function settle(v: View)
	v.bounce = nil
	for _, s in v.still do
		s.part.CFrame = s.base
	end
	for _, m in v.moving do
		m.part.CFrame = m.base
	end
	table.clear(v.still)
end

function View.unload(v: View)
	if v.model then
		v.model:Destroy()
		v.model = nil
	end
	-- detached pieces are not under the model, so they need their own Destroy
	for _, group in v.groups do
		group:Destroy()
	end
	for _, part in v.rising do
		part:Destroy()
	end
	v.groups, v.moving, v.lights, v.rising, v.still = {}, {}, {}, {}, {}
	v.bounce, v.popAt = nil, nil
	v.raised, v.tier = 0, 0
end

-- Shows a dig site's building rising out of the ground, 0..1.
function View.setProgress(v: View, progress: number)
	local want = math.floor(math.clamp(progress, 0, 1) * #v.rising * 0.95)
	while v.raised < want do
		v.raised += 1
		attach(v.rising[v.raised], v.model)
	end
end

local function load(v: View)
	local template = Templates.get(v.def.id, v.color, v.mutation)
	v.height = template.height
	local model = template.model:Clone() :: Model
	if v.built then
		local fine, medium =
			model:FindFirstChild("Fine") :: Instance, model:FindFirstChild("Medium") :: Instance
		model:PivotTo(v.cframe)
		v.model = model
		v.groups = { fine, medium }
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and ANIMATED[d.Name] then
				local part = d :: BasePart
				local smoke = part.Name == "Bob"
					and part.Transparency >= 0.2
					and part.Material ~= Enum.Material.Glass
				local moving: Moving = {
					part = part,
					base = part.CFrame,
					kind = if smoke then "Puff" else part.Name,
					phase = (#v.moving * 1.7 + v.cframe.X) % (2 * math.pi),
					clear = part.Transparency,
					late = if v.cframe:PointToObjectSpace(part:GetPivot().Position).X > 0 then 0.5 else 0,
				}
				table.insert(v.moving, moving)
			elseif d:IsA("Light") then
				local lamp = d :: Light
				lamp.Enabled = false
				table.insert(v.lights, lamp)
			end
		end
	else
		local site = Scaffold(v.def.size[1] * Game.TILE, v.def.size[2] * Game.TILE, v.height)
		model:PivotTo(v.cframe)
		site:PivotTo(v.cframe)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(v.rising, d :: BasePart)
			end
		end
		table.sort(v.rising, function(a, b)
			return a.Position.Y - a.Size.Y / 2 < b.Position.Y - b.Size.Y / 2
		end)
		for _, part in v.rising do
			attach(part, nil)
		end
		model:Destroy()
		v.model = site
		if not v.mine then
			View.setProgress(v, FOREIGN_PROGRESS)
		end
	end
end

local function idle(v: View): boolean
	return v.def.jobs ~= nil and v.crew == 0
end

-- Smoke and glow of a forager go out with its last worker.
local function light(v: View)
	local off = idle(v)
	for _, m in v.moving do
		if m.kind == "Puff" then
			m.part.Transparency = if off then 1 else m.clear
		elseif m.kind == "Glow" then
			m.part.Transparency = if off then math.max(m.clear, 0.35) else m.clear
		end
	end
	for _, l in v.lights do
		l.Enabled = v.tier >= 3 and not off
	end
end

function View.staff(v: View, crew: number)
	if crew ~= v.crew then
		v.crew, v.staffedAt = crew, os.clock()
		light(v)
	end
end

-- Loads, unloads or swaps detail. `parent` receives the model.
function View.setTier(v: View, tier: Tier, parent: Instance)
	if tier == 0 then
		View.unload(v)
		return
	end
	local fresh = not v.model
	if fresh then
		load(v)
	end
	if tier ~= v.tier then
		settle(v)
	end
	v.tier = tier
	local model = v.model :: Model
	if v.built then
		attach(v.groups[1], if tier >= 3 then model else nil)
		attach(v.groups[2], if tier >= 2 then model else nil)
		if fresh or #v.lights > 0 then
			light(v)
		end
	end
	attach(model, if v.hidden then nil else parent)
end

function View.setHidden(v: View, hidden: boolean, parent: Instance)
	v.hidden = hidden
	if v.model then
		attach(v.model, if hidden then nil else parent)
	end
end

local function reattached(v: View, fn: () -> ())
	local parents: { [number]: Instance? } = {}
	for i, group in v.groups do
		parents[i] = group.Parent
		attach(group, v.model)
	end
	fn()
	for i, group in v.groups do
		attach(group, parents[i])
	end
end

local function rebase(v: View)
	for _, m in v.moving do
		m.base = m.part.CFrame
	end
end

function View.moveTo(v: View, cframe: CFrame)
	settle(v)
	local delta = cframe * v.cframe:Inverse()
	v.cframe = cframe
	if v.model then
		reattached(v, function()
			(v.model :: Model):PivotTo(cframe)
		end)
		for i = v.raised + 1, #v.rising do
			v.rising[i].CFrame = delta * v.rising[i].CFrame
		end
		rebase(v)
	end
end

-- A springy squash: on landing, when finished, emptied or improved.
function View.spring(v: View, kind: Bounce, now: number)
	local model = v.model
	if not model or v.popAt or GuiService.ReducedMotionEnabled then
		return
	end
	settle(v)
	local moves: { [BasePart]: boolean } = {}
	for _, m in v.moving do
		moves[m.part] = true
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and not moves[d :: BasePart] then
			local part = d :: BasePart
			table.insert(v.still, { part = part, base = part.CFrame })
		end
	end
	v.bounce, v.bounceAt = kind, now
end

function View.pop(v: View, now: number)
	if not GuiService.ReducedMotionEnabled then
		settle(v)
		v.popAt = now
	end
end

-- Soil clods thrown up when a dig finishes. Returned for the caller to animate and destroy.
function View.clods(v: View, parent: Instance): { { part: BasePart, velocity: Vector3 } }
	local out: { { part: BasePart, velocity: Vector3 } } = {}
	for i = 1, 9 do
		local a = i / 9 * 2 * math.pi
		local away = Vector3.new(math.cos(a), 0, math.sin(a))
		local part: BasePart = Kit.ball(
			parent,
			CFrame.new(v.cframe.Position + away * v.half * 0.8 + Vector3.yAxis),
			0.8 + i % 3 * 0.4,
			{ color = Kit.rgb(168, 118, 76), material = Enum.Material.Ground, shadow = false }
		)
		table.insert(
			out,
			{ part = part, velocity = away * (9 + i % 4 * 3) + Vector3.new(0, 22 + i % 3 * 6, 0) }
		)
	end
	return out
end

-- Flattens or stretches everything appended since `first`: height by `tall`, width by about half as much the other way.
local function squash(v: View, frames: { CFrame }, first: number, tall: number, lift: number)
	local ground = v.cframe.Position
	local wide = 1 - 0.55 * (tall - 1)
	for i = first, #frames do
		local d = frames[i].Position - ground
		frames[i] += Vector3.new(d.X * (wide - 1), d.Y * (tall - 1) + lift, d.Z * (wide - 1))
	end
end

-- A hammer: hauled up, let go, a short bounce. 0 = down, 1 = up.
local function hammer(k: number): number
	if k < 0.6 then
		local u = k / 0.6
		return u * u * (3 - 2 * u)
	elseif k < 0.74 then
		return 1 - ((k - 0.6) / 0.14) ^ 2
	end
	return 0.13 * math.sin(math.min(1, (k - 0.74) / 0.16) * math.pi)
end

-- One animation step for a near building. Moves are appended to `parts`/`frames` so the caller can apply them in bulk.
function View.animate(v: View, now: number, glow: boolean, parts: { BasePart }, frames: { CFrame })
	local model = v.model
	if not model or v.hidden then
		return
	end
	if v.popAt then
		local t = math.min(1, (now - v.popAt) / POP)
		-- ease out with a little overshoot
		local s = 1 + 2.7 * (t - 1) ^ 3 + 1.7 * (t - 1) ^ 2
		reattached(v, function()
			model:ScaleTo(if t >= 1 then 1 else math.max(0.1, 0.4 + 0.6 * s))
		end)
		if t >= 1 then
			v.popAt = nil
			model:PivotTo(v.cframe)
			rebase(v)
			View.spring(v, "finish", now)
		end
		return
	end
	local off = idle(v)
	if off and not v.bounce then
		return
	end
	local first = #frames + 1
	local calm = GuiService.ReducedMotionEnabled or off
	for _, m in v.moving do
		local kind, phase, base = m.kind, m.phase, m.base
		if kind == "Glow" then
			if glow and not off then
				m.part.Transparency = m.clear + (1 - m.clear) * 0.22 * (1 + math.sin(now * 2.2 + phase))
			end
			if v.bounce then
				table.insert(parts, m.part)
				table.insert(frames, base)
			end
			continue
		end
		table.insert(parts, m.part)
		if calm then
			table.insert(frames, base)
		elseif kind == "Spin" then
			table.insert(
				frames,
				CFrame.new(base.Position) * CFrame.Angles(0, now * 1.4 % TAU, 0) * base.Rotation
			)
		elseif kind == "Puff" then
			-- rises, drifts and thins out, then starts again at the chimney
			local k = (now * 0.28 + phase) % 1
			table.insert(
				frames,
				base + Vector3.new(k * 0.9 + math.sin(now * 1.3 + phase) * 0.25 * k, k * 3.2 - 0.6, k * 0.4)
			)
			if glow then
				local seen = math.min(1, k * 7) * (1 - k * k)
				m.part.Transparency = 1 - (1 - m.clear) * seen
			end
		elseif kind == "Wave" or kind == "Hang" then
			-- a gust now and then on top of a steady flutter
			local gust = 0.6 + 0.4 * math.sin(now * 0.7 + phase * 0.3)
			local swing = math.sin(now * 3.1 + phase) * gust
			local hinge = m.part.PivotOffset
			local turn = if kind == "Wave"
				then CFrame.Angles(0, 0.3 * swing + 0.06 * math.sin(now * 8.3 + phase), 0.05 * swing)
				else CFrame.Angles(0.11 * swing, 0, 0.015 * swing)
			table.insert(frames, base * hinge * turn * hinge:Inverse())
		elseif kind == "Orbit" or kind == "Float" then
			-- all of a building's rise and fall as one, whether they circle or not
			local lift = Vector3.new(0, 0.45 * math.sin(now * 1.1 + v.cframe.X), 0)
			if kind == "Float" then
				table.insert(frames, base + lift)
			else
				local hinge = m.part.PivotOffset
				local centre = base * hinge
				local round = centre * CFrame.Angles(0, now * 0.6 % TAU, 0) * hinge:Inverse()
				-- a wheel that stands upright is held by its building, and what lies on the ground stays there
				local free = centre.UpVector.Y > 0.7 and centre.Position.Y > v.cframe.Position.Y + 4
				table.insert(frames, if free then round + lift else round)
			end
		elseif kind == "Flap" or kind == "Strike" then
			local hinge = m.part.PivotOffset
			local angle = if kind == "Flap"
				then 0.13 * math.sin(now * 1.5 + v.cframe.X) + 0.03 * math.sin(now * 3.7)
				else 0.95 * hammer((now * 0.55 + m.late) % 1)
			table.insert(frames, base * hinge * CFrame.Angles(0, 0, angle) * hinge:Inverse())
		else
			table.insert(frames, base + Vector3.new(0, math.sin(now * 1.8 + phase) * 0.35, 0))
		end
	end
	local bounce = v.bounce
	if bounce then
		local how = BOUNCE[bounce]
		local p = (now - v.bounceAt) / how.time
		if p >= 1 then
			for i = #frames, first, -1 do
				parts[i], frames[i] = nil, nil
			end
			settle(v)
			return
		end
		for _, s in v.still do
			table.insert(parts, s.part)
			table.insert(frames, s.base)
		end
		local lift, from = 0, if bounce == "drop" then FALL else 0
		if p < from then
			lift = FALL_FROM * (1 - (p / from) ^ 2)
			squash(v, frames, first, 1 + 0.08 * p / from, lift)
		else
			local q = (p - from) / (1 - from)
			local tall = 1 - how.size * math.sin(q * how.swings * TAU) * (1 - q) ^ 2
			squash(v, frames, first, tall, 0)
		end
	end
end
return View
