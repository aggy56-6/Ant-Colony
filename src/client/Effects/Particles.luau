--!strict
-- One hidden part holds a few attachments per emitter kind. A burst moves the next attachment and emits there, so no
-- instances are created while playing.

local Particles = {}
export type Kind = "dust" | "spark" | "splash"

local SLOTS = 6
type Slot = { at: Attachment, emitter: ParticleEmitter }
local slots: { [string]: { Slot } } = {}
local cursor: { [string]: number } = {}

local function fade(from: number, to: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, from),
		NumberSequenceKeypoint.new(0.6, (from + to) / 2),
		NumberSequenceKeypoint.new(1, to),
	})
end

local styles: { [string]: (ParticleEmitter) -> () } = {
	dust = function(e)
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Lifetime = NumberRange.new(0.5, 0.9)
		e.Speed = NumberRange.new(2, 6)
		e.Drag = 4
		e.Acceleration = Vector3.new(0, 2, 0)
		e.Transparency = fade(0.45, 1)
		e.SpreadAngle = Vector2.new(80, 80)
	end,
	spark = function(e)
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Lifetime = NumberRange.new(0.4, 0.9)
		e.Speed = NumberRange.new(8, 16)
		e.Drag = 3
		e.Acceleration = Vector3.new(0, -14, 0)
		e.LightEmission = 0.8
		e.LightInfluence = 0
		e.Transparency = fade(0, 1)
		e.SpreadAngle = Vector2.new(70, 70)
	end,
	splash = function(e)
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Lifetime = NumberRange.new(0.25, 0.5)
		e.Speed = NumberRange.new(5, 11)
		e.Drag = 3
		e.Acceleration = Vector3.new(0, -30, 0)
		e.LightEmission = 0.3
		e.Transparency = fade(0.2, 1)
		e.SpreadAngle = Vector2.new(75, 75)
	end,
}

function Particles.Init(parent: Instance)
	local host = Instance.new("Part")
	host.Name = "Emitters"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Transparency = 1
	host.Size = Vector3.one
	host.CFrame = CFrame.identity -- so an attachment's local position is its world position
	host.Parent = parent
	for kind, style in styles do
		local list: { Slot } = {}
		for i = 1, SLOTS do
			local at = Instance.new("Attachment")
			at.Name = kind .. i
			local emitter = Instance.new("ParticleEmitter")
			emitter.Enabled = false
			emitter.EmissionDirection = Enum.NormalId.Top
			emitter.Rotation = NumberRange.new(0, 360)
			style(emitter)
			emitter.Parent = at
			at.Parent = host
			list[i] = { at = at, emitter = emitter }
		end
		slots[kind] = list
		cursor[kind] = 0
	end
end

function Particles.burst(kind: Kind, position: Vector3, color: Color3, count: number, size: number)
	local list = slots[kind]
	if not list then
		return
	end
	local i = cursor[kind] % SLOTS + 1
	cursor[kind] = i
	local slot = list[i]
	slot.at.Position = position
	slot.emitter.Color = ColorSequence.new(color)
	slot.emitter.Size = NumberSequence.new(size * 0.6, if kind == "dust" then size * 1.5 else size * 0.2)
	slot.emitter:Emit(count)
end
return Particles
