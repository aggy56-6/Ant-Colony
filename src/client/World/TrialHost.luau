--!strict
-- The retired champion who lives in the mound beside the Night Market, and the mound itself. When the challenge opens
-- the ground shakes, the plug flies off and he leaps out; while it is open he boxes, flexes and waves people in; at the
-- end he dives back and pulls the plug shut after him. The server only says whether it is open; everything here is drawn
-- on this device alone, and rests when nobody can see it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared
local Mound = require(Shared.Models.World.Mound)
local Trial = require(Shared.Models.Trial)
local Clock = require(Shared.Util.Clock)
local Bridge = require(Client.Bridge)
local Particles = require(Client.Effects.Particles)
local Pace = require(Client.Pace)
local State = require(Client.State)
local Motion = require(Client.UI.Motion)
local NightSign = require(Client.World.Keepers.NightSign)
local Sight = require(Client.World.Sight)

export type Phase = "shut" | "opening" | "open" | "closing"
export type Stage = {
	rig: Trial.Rig,
	-- Everything as it is `t` seconds into a phase; `yaw` = towards the visitor he looks at, `greeting` = seconds since hello.
	play: (phase: Phase, t: number, yaw: number?, greeting: number?) -> (),
	lights: (on: boolean) -> (),
}

local C, A = CFrame.new, CFrame.Angles
local sin, min, max, pi = math.sin, math.min, math.max, math.pi
-- opening, in seconds: rumble, burst, up into the air, a look round, down into the ring, a cheer
local BURST, LANDED, LOOKED, JUMPED, OPEN = 1.7, 2.7, 4.2, 5, 6.6
-- closing: a wave, up to the shaft, head first in, and the plug comes after him
local WAVED, BACK, DIVED, PULLED, SHUT = 1.3, 2.1, 3, 3.2, 4
local HELLO, MANNERS = 2.4, 14 -- seconds a greeting lasts, and before the next one
local NOTICE, GREET = 60, 34 -- studs to a visitor he looks at, and says hello to
local REACH, REACH_LOW = 240, 120 -- studs from the camera
local ROOM = 24 -- studs around the ring that all of it and its shadow fill
local SCAN = 0.2
local ACT = 4.5 -- seconds a turn on the stage takes
local ACTS = { "box", "beckon", "flex", "idle", "box", "look", "beckon", "cheer" } :: { Trial.State }
local LIFT = 1.4 -- the kerb he stands on is this much higher than the mouth of the shaft
local ASIDE = C(17.5, 5.6, 2) * A(0.1, 0.3, -0.95) -- where the plug lies while it is open
local OFF = Color3.fromRGB(96, 78, 66)
local SOIL = Color3.fromRGB(176, 128, 88)

local TrialHost = { OPEN = OPEN, SHUT = SHUT }

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end
local function share(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

-- Where the plug is: shaking, thrown off with a couple of turns, or drawn back.
local function plugAt(phase: Phase, t: number): CFrame
	local shut = Mound.SHAFT
	if phase == "shut" then
		-- it rises and falls with the snoring below
		return shut * C(0, 0.18 + 0.18 * sin(t * 1.6), 0)
	elseif phase == "open" then
		return ASIDE
	elseif phase == "opening" then
		if t < BURST then
			local force = (t / BURST) ^ 2
			-- three thumps from below, each lifting it further
			local thump = max(0, sin(t / BURST * 3 * pi)) ^ 3
			return shut
				* C(sin(t * 47) * 0.22 * force, 1.5 * thump * force, 0)
				* A(sin(t * 53) * 0.1 * force, 0, sin(t * 41) * 0.1 * force)
		end
		local k = share(t, BURST, BURST + 1.1)
		return shut:Lerp(ASIDE, k) * C(0, 15 * 4 * k * (1 - k), 0) * A(k * 4 * pi, 0, k * 2 * pi)
	end
	if t < PULLED then
		return ASIDE
	end
	local k = share(t, PULLED, SHUT - 0.25)
	k *= k
	local settle = share(t, SHUT - 0.25, SHUT)
	return ASIDE:Lerp(shut, k) * C(0, 5 * 4 * k * (1 - k) + 0.7 * sin(settle * pi), 0)
end

local RIM = Mound.SHAFT * C(0, LIFT, 0)
local function leap(from: CFrame, to: CFrame, k: number, height: number): CFrame
	return from:Lerp(to, k) + Vector3.new(0, height * 4 * k * (1 - k), 0)
end

-- Where he is, what he does and for how long, or nil while he is below.
local function hostAt(phase: Phase, t: number, yaw: number, greeting: number?): (CFrame?, Trial.State, number)
	if phase == "shut" then
		return nil, "idle", 0
	elseif phase == "opening" then
		if t < BURST + 0.12 then
			return nil, "idle", 0
		elseif t < LANDED then
			-- nose first out of the hole, a full turn in the air, down on all sixes
			local k = share(t, BURST + 0.12, LANDED)
			local at = leap(RIM * C(0, -13, 0), RIM, k, 13)
			return at * A(0, 2 * pi * smooth(k), 0) * A(1.4 * (1 - smooth(k * 1.3)), 0, 0),
				"special",
				k * 0.3,
				0
		elseif t < LOOKED then
			return RIM, "look", t - LANDED
		elseif t < JUMPED then
			local k = share(t, LOOKED, JUMPED)
			return leap(RIM, Mound.STAGE, smooth(k), 2.4),
				if k < 0.25 then "windup" else "special",
				k * 0.7,
				0
		end
		return Mound.STAGE, "cheer", t - JUMPED
	elseif phase == "closing" then
		if t < WAVED then
			return Mound.STAGE, "wave", t
		elseif t < BACK then
			local k = share(t, WAVED, BACK)
			return leap(Mound.STAGE, RIM, smooth(k), 7) * A(0, pi * smooth(k), 0), "special", k * 0.3
		elseif t < DIVED then
			-- up, over, and down the hole
			local k = share(t, BACK, DIVED)
			local fall = max(0, (k - 0.3) / 0.7)
			local at = RIM * C(0, 5.5 * sin(min(1, k * 1.6) * pi / 2) - 24 * fall * fall, 0)
			return at * A(0, pi, 0) * A(-1.5 * smooth(k * 1.7), 0, 0), "special", 0.1
		end
		return nil, "idle", 0
	end
	local turned = Mound.STAGE * A(0, yaw, 0)
	if greeting and greeting < HELLO then
		return turned, "wave", greeting
	end
	local turn = math.floor(t / ACT)
	-- never the same twice running: 3 and the number of turns share no divisor
	return turned, ACTS[turn * 3 % #ACTS + 1], t % ACT
end

-- Takes hold of a mound's moving pieces.
function TrialHost.new(mound: Model): Stage
	local ground = mound:GetPivot()
	local rig = Trial.rig("host")
	local plug = mound:FindFirstChild("Plug") :: Model
	local lid: { BasePart }, offsets: { CFrame }, frames: { CFrame } = {}, {}, {}
	local built = ground * Mound.SHAFT
	for _, part in plug:GetChildren() do
		table.insert(lid, part :: BasePart)
		table.insert(offsets, built:ToObjectSpace((part :: BasePart).CFrame))
	end
	local lamps: { { part: BasePart, color: Color3, light: Light? } } = {}
	for _, child in mound:GetChildren() do
		if child.Name == "TrialLamp" then
			local part = child :: BasePart
			table.insert(
				lamps,
				{ part = part, color = part.Color, light = part:FindFirstChildWhichIsA("Light") :: any }
			)
		end
	end
	local lit: boolean?, shown = nil, false
	return {
		rig = rig,
		play = function(phase, t, yaw, greeting)
			local at = ground * plugAt(phase, t)
			for i, offset in offsets do
				frames[i] = at * offset
			end
			Workspace:BulkMoveTo(lid :: { any }, frames, Enum.BulkMoveMode.FireCFrameChanged)
			local spot, state, since = hostAt(phase, t, yaw or 0, greeting)
			local up = spot ~= nil
			if up ~= shown then
				shown = up
				rig.model.Parent = if up then mound else nil :: any
			end
			if spot then
				rig.at = ground * spot
				Trial.pose(rig, state :: Trial.State, since, 0)
			end
		end,
		lights = function(on)
			if lit == on then
				return
			end
			lit = on
			for _, lamp in lamps do
				lamp.part.Color = if on then lamp.color else OFF
				lamp.part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				if lamp.light then
					lamp.light.Enabled = on
				end
			end
		end,
	}
end

-- What is heard and thrown up at a moment of a phase, whichever frame it falls in.
type Cue = { at: number, sound: string, dust: number, where: CFrame }
local CUES: { [string]: { Cue } } = {
	opening = {
		{ at = 0.28, sound = "dig", dust = 5, where = Mound.SHAFT },
		{ at = 0.85, sound = "dig", dust = 8, where = Mound.SHAFT },
		{ at = 1.4, sound = "dig", dust = 10, where = Mound.SHAFT },
		{ at = BURST, sound = "poof", dust = 26, where = Mound.SHAFT },
		{ at = LANDED, sound = "place", dust = 8, where = Mound.SHAFT },
		{ at = JUMPED, sound = "slam", dust = 14, where = Mound.STAGE },
	},
	closing = {
		{ at = BACK, sound = "place", dust = 8, where = Mound.SHAFT },
		{ at = DIVED - 0.3, sound = "poof", dust = 14, where = Mound.SHAFT },
		{ at = SHUT - 0.25, sound = "slam", dust = 20, where = Mound.SHAFT },
	},
}

-- Takes over a mound that has just arrived.
function TrialHost.open(mound: Model)
	mound:WaitForChild("Plug")
	local prompt = mound:WaitForChild("Stall_trial"):WaitForChild("ProximityPrompt") :: ProximityPrompt
	local stage = TrialHost.new(mound)
	local ground = mound:GetPivot()
	local middle = (ground * CFrame.new(0, 8, -2)).Position
	local sign = NightSign.new((ground * CFrame.new(Mound.SIGN)).Position, "trial")
	local phase: Phase = "shut"
	local known = false
	local began, cue = 0, 1
	local lowDetail = false
	local yaw, wants = 0, 0
	local near, greetedAt = false, -math.huge

	local function enter(now: Phase)
		phase, began, cue = now, Clock.now(), 1
		prompt.Enabled = now == "open"
		stage.lights(now == "open" or now == "closing")
		if now == "open" or now == "shut" then
			stage.play(now, 0, 0)
		end
	end
	State.observe("me.settings.lowDetail", function(value)
		lowDetail = value == true
	end)
	State.observe("world.trial.open", function(open: boolean?)
		if open == nil then
			return
		end
		local up = phase == "open" or phase == "opening"
		if not known or Motion.still() then
			known = true
			enter(if open then "open" else "shut") -- found like this on joining
		elseif open ~= up then
			enter(if open then "opening" else "closing")
		end
	end)

	-- The nearest visitor in front of him.
	local function scan(t: number)
		local best, gap = nil :: Vector3?, NOTICE
		for _, player in (Players:GetPlayers() :: any) :: { Player } do
			local character = player.Character
			local at = if character then character:GetPivot().Position else nil
			if at and (at - middle).Magnitude < gap then
				best, gap = at, (at - middle).Magnitude
			end
		end
		wants = 0
		if best then
			local to = (ground * Mound.STAGE):PointToObjectSpace(best)
			wants = math.clamp(math.atan2(-to.X, -to.Z), -1.1, 1.1)
		end
		if not near and gap < GREET and phase == "open" and t - greetedAt > MANNERS then
			greetedAt = t
		end
		near = gap < GREET * 1.3
	end

	local frame, nextScan = 0, 0
	RunService.PreRender:Connect(function(dt: number)
		frame += 1
		local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
		local far = (middle - eye).Magnitude
		local moving = phase == "opening" or phase == "closing"
		if not moving and far > REACH * 2 then
			sign.update(far, false, 0)
			return
		end
		local now = Clock.now()
		local t = now - began
		if moving and (t >= (if phase == "opening" then OPEN else SHUT) or Motion.still()) then
			enter(if phase == "opening" then "open" else "shut")
			moving, t = false, 0
		end
		if now >= nextScan then
			nextScan = now + SCAN
			local trial = State.world.trial
			if trial then
				sign.update(far, trial.open, max(0, trial.changesAt - now))
			end
			scan(now)
		end
		Sight.look()
		local seen = far < (if lowDetail then REACH_LOW else REACH) and Sight.sees(middle, ROOM)
		if moving then
			local cues = CUES[phase]
			while cues[cue] and t >= cues[cue].at do
				local one = cues[cue]
				cue += 1
				if far < REACH then
					local at = (ground * one.where).Position
					Bridge.soundAt:Fire(one.sound, at)
					if seen then
						Particles.burst("dust", at, SOIL, one.dust, 3)
					end
				end
			end
			stage.lights(if phase == "opening" then t > BURST or (t > 1 and t % 0.24 < 0.1) else t < DIVED)
		end
		if not seen or Motion.still() then
			return
		end
		local every = if moving then 1 elseif far > Pace.smooth then 3 elseif lowDetail then 2 else 1
		if frame % every ~= 0 then
			return
		end
		yaw += (wants - yaw) * min(1, dt * every * 4)
		stage.play(phase, t, yaw, now - greetedAt)
	end)
end
return TrialHost
