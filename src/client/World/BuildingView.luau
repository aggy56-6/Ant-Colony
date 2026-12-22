--!strict
-- The picture of one placed building: finished model or dig site, detail level, idle animation and the finishing pop.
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
type Moving = { part: BasePart, base: CFrame, kind: string, phase: number, clear: number }

export type View = {
	uid: string,
	slot: string,
	mine: boolean,
	def: Types.BuildingDef,
	built: boolean,
	color: Color3,
	mutation: string?,
	cframe: CFrame, -- ground centre
	half: number, -- half of the footprint's longer side, studs
	height: number,
	tier: Tier,
	model: Model?,
	hidden: boolean,
	groups: { Instance }, -- { fine, medium }
	moving: { Moving },
	lights: { Light },
	rising: { BasePart }, -- dig site only: the building's parts from the ground up
	raised: number, -- how many of `rising` are showing
	popAt: number?,
}

local FOREIGN_PROGRESS = 0.4 -- other players' sites don't replicate a finish time
local POP = 0.45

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
		cframe = plot * Grid.localCFrame(def, b.x, b.z, b.rot),
		half = math.max(def.size[1], def.size[2]) * Game.TILE / 2,
		height = 8,
		tier = 0,
		hidden = false,
		groups = {},
		moving = {},
		lights = {},
		rising = {},
		raised = 0,
	}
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
	v.groups, v.moving, v.lights, v.rising = {}, {}, {}, {}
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
			if d:IsA("BasePart") and (d.Name == "Spin" or d.Name == "Bob" or d.Name == "Glow") then
				local part = d :: BasePart
				local moving: Moving = {
					part = part,
					base = part.CFrame,
					kind = part.Name,
					phase = (#v.moving * 1.7 + v.cframe.X) % (2 * math.pi),
					clear = part.Transparency,
				}
				table.insert(v.moving, moving)
			elseif d:IsA("Light") then
				local light = d :: Light
				light.Enabled = false
				table.insert(v.lights, light)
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

-- Loads, unloads or swaps detail. `parent` receives the model.
function View.setTier(v: View, tier: Tier, parent: Instance)
	if tier == 0 then
		View.unload(v)
		return
	end
	if not v.model then
		load(v)
	end
	v.tier = tier
	local model = v.model :: Model
	if v.built then
		attach(v.groups[1], if tier >= 3 then model else nil)
		attach(v.groups[2], if tier >= 2 then model else nil)
		for _, light in v.lights do
			light.Enabled = tier >= 3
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

function View.pop(v: View, now: number)
	v.popAt = now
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

-- One animation step for a near building. Moves are appended to `parts`/`frames` so the caller can apply them in bulk.
function View.animate(v: View, now: number, glow: boolean, parts: { BasePart }, frames: { CFrame })
	local model = v.model
	if not model then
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
		end
		return
	end
	for _, m in v.moving do
		if m.kind == "Glow" then
			if glow then
				m.part.Transparency = m.clear + (1 - m.clear) * 0.22 * (1 + math.sin(now * 2.2 + m.phase))
			end
		else
			table.insert(parts, m.part)
			table.insert(
				frames,
				if m.kind == "Spin"
					then CFrame.new(m.base.Position)
						* CFrame.Angles(0, now * 1.4 % (2 * math.pi), 0)
						* m.base.Rotation
					else m.base + Vector3.new(0, math.sin(now * 1.8 + m.phase) * 0.35, 0)
			)
		end
	end
end
return View
