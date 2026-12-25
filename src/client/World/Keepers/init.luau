--!strict
-- Brings the keepers of the Market Log and of the pass booth to life: idle habits, a look and a greeting for whoever comes near, and the
-- moth's flight in and out with the Night Market. The server only says whether the market is open; everything here is
-- drawn on this device alone, and rests when nobody can see it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local Clock = require(ReplicatedStorage.Shared.Util.Clock)
local Kit = require(ReplicatedStorage.Shared.Models.Kit)
local Particles = require(Client.Effects.Particles)
local Pace = require(Client.Pace)
local State = require(Client.State)
local Motion = require(Client.UI.Motion)
local NightSign = require(script.NightSign)
local Poses = require(script.Poses)
local Rig = require(script.Rig)
local Sight = require(Client.World.Sight)

type Keeper = {
	name: string,
	rig: Rig.Rig,
	middle: Vector3,
	yaw: number,
	wants: number, -- the yaw it is turning to
	near: boolean, -- somebody is at the stall
	greetedAt: number,
	rested: boolean, -- stands as it was built
}
type Phase = "gone" | "in" | "here" | "out"

local NAMES = { "Snail", "Beetle", "Queen", "Moth" }
local FLY_IN, SETTLE = 4.6, 1.2 -- seconds in the air, then to fold the wings
local BULB, LIT = Color3.fromRGB(150, 112, 60), Color3.fromRGB(255, 240, 190) -- the lights round the pass booth's sign
local STRETCH, FLY_OUT = 1.1, 4.2 -- seconds of limbering up, then in the air
local LANDS, LEAVES = 1.7, 2 -- how fast it slows down at the pad and gathers speed from it
local FADE = 0.93 -- of the way up: beyond it the moth melts into the sky
local LANTERNS_ON, LANTERNS_OFF = { 2.4, 3.1 }, { 1.5, 2 } -- seconds into the flight
local REACH, REACH_LOW, FLIGHT_REACH = 220, 110, 700 -- studs from the camera
local ROOM, FLIGHT_ROOM = 16, 22 -- studs around a keeper that it and its shadow fill
local NOTICE, GREET, FORGET = 42, 26, 36 -- studs from a keeper to a visitor
local HELLO, MANNERS = 2.6, 14 -- seconds a greeting lasts, and before the next one
local SCAN = 0.2 -- seconds between looks around
local OFF = Color3.fromRGB(92, 84, 116)
local DUST = Color3.fromRGB(255, 228, 140)

local Keepers = { LAND = FLY_IN, IN = FLY_IN + SETTLE, OUT = STRETCH + FLY_OUT }

-- The moth `t` seconds into its arrival or departure: where its body is, how it holds itself, how high it is (0..1).
function Keepers.flight(phase: "in" | "out", t: number): (CFrame, Poses.Flight, number)
	if phase == "in" then
		if t < FLY_IN then
			local s = (1 - math.max(0, t) / FLY_IN) ^ LANDS
			return Poses.air(s, true), { fly = 1, stretch = 0, squash = 0 }, s
		end
		local since = t - FLY_IN
		local squash = math.exp(-5 * since) * math.sin(math.min(since * 14, 14)) * 1.3
		local folding = Poses.smooth(since / SETTLE)
		return CFrame.identity,
			{ fly = 1 - Poses.smooth(since / 0.25), stretch = 1 - folding, squash = squash },
			0
	elseif t < STRETCH then
		-- up on its toes with the wings wide, then a crouch
		local crouch = Poses.smooth((t - STRETCH * 0.6) / (STRETCH * 0.4))
		return CFrame.identity,
			{
				fly = Poses.smooth((t - STRETCH * 0.75) / (STRETCH * 0.25)),
				stretch = Poses.smooth(t / (STRETCH * 0.45)) * (1 - crouch * 0.5),
				squash = 0.9 * crouch,
			},
			0
	end
	local v = math.min(1, (t - STRETCH) / FLY_OUT)
	local s = v ^ LEAVES
	return Poses.air(s, false), { fly = 1, stretch = 0, squash = 0.9 * (1 - Poses.smooth(v * 10)) }, s
end

local function moths(market: Instance, prompt: ProximityPrompt)
	local model = market:WaitForChild("Moth") :: Model
	local phase: Phase? = nil
	local began, landed = 0, false
	local alpha = -1
	local from: CFrame?, fromAt = nil, 0 -- a flight that is called back swings round from here
	local last = CFrame.identity
	local lanterns: { { part: BasePart, light: Light?, color: Color3, material: Enum.Material, lit: boolean } } =
		{}
	for _, child in market:GetChildren() do
		if child.Name == "NightLantern" and child:IsA("BasePart") then
			local part = child :: BasePart
			table.insert(lanterns, {
				part = part,
				light = part:FindFirstChildWhichIsA("Light") :: any,
				color = part.Color,
				material = part.Material,
				lit = true,
			})
		end
	end

	-- a trail of glowing dust, let go along the way
	local anchor = Kit.block(
		Workspace.CurrentCamera :: any,
		model:GetPivot(),
		Vector3.one * 0.2,
		{ transparency = 1, shadow = false, name = "MothDust" }
	)
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	dust.Enabled = false
	dust.Rate = 60
	dust.Lifetime = NumberRange.new(1.2, 2.4)
	dust.Speed = NumberRange.new(0.5, 3)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Acceleration = Vector3.new(0, -2.5, 0)
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-90, 90)
	dust.LightEmission = 1
	dust.LightInfluence = 0
	dust.Color = ColorSequence.new(DUST, Color3.fromRGB(196, 150, 255))
	dust.Size = NumberSequence.new(1.5, 0)
	dust.Transparency = NumberSequence.new(0.1, 1)
	dust.Parent = anchor

	local function fade(to: number)
		if to ~= alpha then
			alpha = to
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					(part :: BasePart).LocalTransparencyModifier = to
				end
			end
		end
	end
	local function light(i: number, lit: boolean)
		local lantern = lanterns[i]
		if lantern and lantern.lit ~= lit then
			lantern.lit = lit
			lantern.part.Color = if lit then lantern.color else OFF
			lantern.part.Material = if lit then lantern.material else Enum.Material.SmoothPlastic
			if lantern.light then
				lantern.light.Enabled = lit
			end
		end
	end
	local function trail(on: boolean)
		if dust.Enabled ~= on then
			dust.Enabled = on
		end
	end
	local function settle(now: Phase)
		phase, from = now, nil
		trail(false)
		fade(if now == "here" then 0 else 1)
		for i in lanterns do
			light(i, now == "here")
		end
		prompt.Enabled = now == "here"
	end
	local jointed = model:FindFirstChild("Head") and true or false -- a map saved before the moth could move just shows and hides it

	model.DescendantAdded:Connect(function(part)
		if part:IsA("BasePart") then
			(part :: BasePart).LocalTransparencyModifier = math.max(0, alpha)
		end
	end)

	return {
		flying = function(): boolean
			return phase == "in" or phase == "out"
		end,
		gone = function(): boolean
			return phase == nil or phase == "gone"
		end,
		set = function(open: boolean)
			local now = Clock.now()
			local calm = Motion.still() or not jointed
			if phase == nil then -- found like this on joining
				settle(if open then "here" else "gone")
			elseif open == (phase == "in" or phase == "here") then
				return
			elseif calm then
				settle(if open then "here" else "gone")
			else
				-- called back halfway, it turns round where it is
				local s = 0
				if phase == "in" or phase == "out" then
					local _, _, height = Keepers.flight(phase :: any, now - began)
					s, from, fromAt = height, last, now
				end
				if open and phase == "out" and s == 0 then
					settle("here") -- it had not left the pad yet
					return
				elseif open then
					phase, landed = "in", false
					began = now - (if s > 0 then (1 - s ^ (1 / LANDS)) * FLY_IN else 0)
				else
					phase = "out"
					began = now - (if s > 0 then STRETCH + s ^ (1 / LEAVES) * FLY_OUT else 0)
				end
				prompt.Enabled = false
			end
		end,
		-- What time alone changes, seen or not. Returns the body and how it is held.
		step = function(rig: Rig.Rig, lowDetail: boolean): (CFrame, Poses.Flight?)
			if phase ~= "in" and phase ~= "out" then
				last = CFrame.identity
				return last, nil
			end
			local t = Clock.now() - began
			if Motion.still() or t >= (if phase == "in" then Keepers.IN else Keepers.OUT) then
				settle(if phase == "in" then "here" else "gone")
				last = CFrame.identity
				return last, nil
			end
			local root, flight, s = Keepers.flight(phase :: any, t)
			if from then
				local k = Poses.smooth((Clock.now() - fromAt) / 0.7)
				root = from:Lerp(root, k)
				if k == 1 then
					from = nil
				end
			end
			last = root
			-- in steps, so that a frame rarely touches every part
			fade(math.clamp(math.ceil((s - FADE) / (1 - FADE) * 5) / 5, 0, 1))
			for i in lanterns do
				if phase == "in" then
					local since = t - (LANTERNS_ON[i] or 0)
					light(i, since > 0.3 or (since > 0 and since < 0.12)) -- a flicker first
				else
					light(i, t < (LANTERNS_OFF[i] or 0))
				end
			end
			if phase == "in" and t >= FLY_IN and not landed then
				landed = true
				prompt.Enabled = true
				if Sight.sees(rig.base.Position, ROOM) then
					Particles.burst("dust", rig.base.Position + Vector3.new(0, 1.6, 0), DUST, 14, 3)
				end
			end
			trail(s > 0.004 and s < 0.99 and not lowDetail)
			anchor.CFrame = rig.base * root * CFrame.new(0, 3, 4)
			return root, flight
		end,
	}
end

-- Takes over the keepers of a market that has just arrived. A map saved by an older version may lack some of them.
function Keepers.open(market: Instance)
	local stall = market:WaitForChild("Stall_nightMarket") :: BasePart
	local prompt = stall:WaitForChild("ProximityPrompt") :: ProximityPrompt
	local moth = moths(market, prompt)
	local sign = NightSign.new((stall.CFrame * CFrame.new(0, 25, 16)).Position)
	local signAt = stall.Position
	local list: { Keeper } = {}
	local lowDetail = false

	local function enter(name: string, model: Model)
		if not model:FindFirstChild("Head") then
			return
		end
		local function build()
			return Rig.new(model)
		end
		local rig = build()
		local keeper: Keeper = {
			name = name,
			rig = rig,
			middle = rig.base.Position + Vector3.new(0, 9, 0),
			yaw = 0,
			wants = 0,
			near = false,
			greetedAt = -math.huge,
			rested = true,
		}
		-- pieces that stream out and in
		local stale = false
		local function renew()
			if not stale then
				stale = true
				task.defer(function()
					stale = false
					keeper.rig = build()
				end)
			end
		end
		model.DescendantAdded:Connect(renew)
		model.DescendantRemoving:Connect(renew)
		table.insert(list, keeper)
	end
	for _, name in NAMES do
		local model = market:FindFirstChild(name)
		if model and model:IsA("Model") then
			enter(name, model :: Model)
		end
	end

	-- The booth with the passes is a model of its own, which may come later than the market.
	local bulbs: { BasePart } = {}
	local lightAt = -1
	task.spawn(function()
		local booth = (market.Parent :: Instance):WaitForChild("Passes", 60)
		local model = booth and booth:WaitForChild("Mantis", 60)
		if not booth or not model then
			return
		end
		enter("Mantis", model :: Model)
		for i = 1, 40 do
			local bulb = booth:FindFirstChild("Bulb" .. i)
			if bulb then
				table.insert(bulbs, bulb :: BasePart)
			end
		end
	end)
	-- Every third one is out, and the gap runs round.
	local function shine(t: number)
		local at = t * 4 // 1 % 3
		if at ~= lightAt then
			lightAt = at
			for i, bulb in bulbs do
				bulb.Color = if (i + at) % 3 == 0 then BULB else LIT
			end
		end
	end

	State.observe("me.settings.lowDetail", function(value)
		lowDetail = value == true
	end)
	State.observe("world.nightMarket.open", function(open: boolean?)
		if open ~= nil then
			moth.set(open)
		end
	end)

	-- Who is at which stall. Looking and greeting go to the nearest.
	local function scan(t: number)
		local feet: { Vector3 } = {}
		for _, player in (Players:GetPlayers() :: any) :: { Player } do
			local character = player.Character
			if character then
				table.insert(feet, character:GetPivot().Position)
			end
		end
		for _, keeper in list do
			local best, gap = nil :: Vector3?, NOTICE
			for _, at in feet do
				local far = (at - keeper.middle).Magnitude
				if far < gap then
					best, gap = at, far
				end
			end
			keeper.wants = 0
			if best then
				local to = keeper.rig.base:PointToObjectSpace(best)
				local yaw = math.atan2(-to.X, -to.Z)
				if math.abs(yaw) < 1.9 then -- not at somebody behind its back
					keeper.wants = math.clamp(yaw, -0.85, 0.85)
				end
			end
			if keeper.near then
				keeper.near = gap < FORGET
			elseif gap < GREET then
				keeper.near = true
				if t - keeper.greetedAt > MANNERS then
					keeper.greetedAt = t
				end
			end
		end
	end

	local frame, nextScan = 0, 0
	local senses: Poses.Senses = { yaw = 0 }
	RunService.PreRender:Connect(function(dt: number)
		local t = os.clock()
		frame += 1
		local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
		local far = (signAt - eye).Magnitude
		local flying = moth.flying()
		if not flying and far > REACH * 2 then
			sign.update(far, false, 0)
			return
		end
		Sight.look()
		if t >= nextScan then
			nextScan = t + SCAN
			local night = State.world.nightMarket
			if night then
				sign.update(far, night.open, math.max(0, night.changesAt - Clock.now()))
			end
			if far < REACH * 2 then
				scan(t)
			end
		end
		local still = Motion.still()
		for i, keeper in list do
			local rig = keeper.rig
			local root, flight = CFrame.identity, nil :: Poses.Flight?
			local reach, room, middle = if lowDetail then REACH_LOW else REACH, ROOM, keeper.middle
			if keeper.name == "Moth" then
				root, flight = moth.step(rig, lowDetail)
				if moth.gone() then
					if not keeper.rested then
						keeper.rested = true
						Rig.rest(rig)
					end
					continue
				end
				if flight then
					reach, room = FLIGHT_REACH, FLIGHT_ROOM
					middle = (rig.base * root).Position
				end
			end
			if still then
				if not keeper.rested then
					keeper.rested = true
					Rig.rest(rig)
				end
				continue
			end
			local distance = (middle - eye).Magnitude
			if distance > reach or not Sight.sees(middle, room) then
				continue
			end
			local every = if flight then 1 elseif distance > Pace.smooth then 3 elseif lowDetail then 2 else 1
			if (frame + i) % every ~= 0 then
				continue
			end
			keeper.rested = false
			if keeper.name == "Mantis" then
				shine(t)
			end
			keeper.yaw += (keeper.wants - keeper.yaw) * math.min(1, dt * every * 4)
			senses.yaw = keeper.yaw
			local hello = (t - keeper.greetedAt) / HELLO
			senses.hello = if hello < 1 then hello else nil
			local pose = (Poses :: any)[keeper.name]
			Rig.place(rig, root * pose(rig, t, senses, flight))
		end
	end)
end
return Keepers
