--!strict
-- The retired champion who runs the Ant Games at the mound beside the Night Market: he boxes, flexes and waves people in.
-- Everything here is drawn on this device alone, and rests when nobody can see it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared
local Minigames = require(Shared.Config.Minigames)
local Mound = require(Shared.Models.World.Mound)
local Trial = require(Shared.Models.Trial)
local Clock = require(Shared.Util.Clock)
local Pace = require(Client.Pace)
local State = require(Client.State)
local Motion = require(Client.UI.Motion)
local NightSign = require(Client.World.Keepers.NightSign)
local Sight = require(Client.World.Sight)

export type Stage = {
	rig: Trial.Rig,
	-- Everything as it is at `t` seconds; `yaw` = towards the visitor he looks at, `greeting` = seconds since hello.
	play: (t: number, yaw: number?, greeting: number?) -> (),
}

local C, A = CFrame.new, CFrame.Angles
local HELLO, MANNERS = 2.4, 14 -- seconds a greeting lasts, and before the next one
local NOTICE, GREET = 60, 34 -- studs to a visitor he looks at, and says hello to
local REACH, REACH_LOW = 240, 120 -- studs from the camera
local ROOM = 24 -- studs around the ring that all of it and its shadow fill
local SCAN = 0.2
local ACT = 4.5 -- seconds a turn on the stage takes
local ACTS = { "box", "beckon", "flex", "idle", "box", "look", "beckon", "cheer" } :: { Trial.State }
local ASIDE = C(17.5, 5.6, 2) * A(0.1, 0.3, -0.95) -- where the plug of the shaft lies
local GameHost = {}

-- Where he is, what he does and for how long.
local function hostAt(t: number, yaw: number, greeting: number?): (CFrame, Trial.State, number)
	local turned = Mound.STAGE * A(0, yaw, 0)
	if greeting and greeting < HELLO then
		return turned, "wave", greeting
	end
	local turn = math.floor(t / ACT)
	-- never the same twice running: 3 and the number of turns share no divisor
	return turned, ACTS[turn * 3 % #ACTS + 1], t % ACT
end

-- Puts him on his stage, and the plug beside the way down.
function GameHost.new(mound: Model): Stage
	local ground = mound:GetPivot()
	local rig = Trial.rig("host")
	local built = ground * Mound.SHAFT
	for _, part in (mound:FindFirstChild("Plug") :: Model):GetChildren() do
		local piece = part :: BasePart
		piece.CFrame = ground * ASIDE * built:ToObjectSpace(piece.CFrame)
	end
	rig.model.Parent = mound
	return {
		rig = rig,
		play = function(t, yaw, greeting)
			local spot, state, since = hostAt(t, yaw or 0, greeting)
			rig.at = ground * spot
			Trial.pose(rig, state :: Trial.State, since, 0)
		end,
	}
end

-- Takes over a mound that has just arrived.
function GameHost.open(mound: Model)
	mound:WaitForChild("Plug")
	local prompt = mound:WaitForChild("Stall_trial"):WaitForChild("ProximityPrompt") :: ProximityPrompt
	local stage = GameHost.new(mound)
	local ground = mound:GetPivot()
	local middle = (ground * CFrame.new(0, 8, -2)).Position
	local sign = NightSign.new((ground * CFrame.new(Mound.SIGN)).Position, "trial")
	local lowDetail = false
	local yaw, wants = 0, 0
	local near, greetedAt = false, -math.huge

	prompt.ObjectText, prompt.ActionText = Minigames.NAME, "Look"
	prompt:SetAttribute("Screen", "games")
	prompt.Enabled = true
	local board = mound:FindFirstChild("Sign")
	local title = board and (board:FindFirstChildWhichIsA("TextLabel", true) :: any) :: TextLabel?
	if title then
		title.Text = Minigames.NAME
	end
	stage.play(0)
	State.observe("me.settings.lowDetail", function(value)
		lowDetail = value == true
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
		if not near and gap < GREET and t - greetedAt > MANNERS then
			greetedAt = t
		end
		near = gap < GREET * 1.3
	end

	local frame, nextScan = 0, 0
	RunService.PreRender:Connect(function(dt: number)
		frame += 1
		local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
		local far = (middle - eye).Magnitude
		if far > REACH * 2 then
			sign.update(far, false)
			return
		end
		local now = Clock.now()
		if now >= nextScan then
			nextScan = now + SCAN
			local _, _, soonest = Minigames.runs(State.me.minigames.ready, State.me.queens.owned, now)
			local wait = soonest - now
			local unlocked = Minigames.unlocked(State.me)
			prompt.ActionText = if unlocked then "Play" else "Look"
			if unlocked then
				sign.update(far, wait <= 0, if wait > 0 then wait else nil)
			else
				sign.update(far, false, nil, `Reach {Minigames.POWER} Power`)
			end
			scan(now)
		end
		Sight.look()
		local seen = far < (if lowDetail then REACH_LOW else REACH) and Sight.sees(middle, ROOM)
		if not seen or Motion.still() then
			return
		end
		local every = if far > Pace.smooth then 3 elseif lowDetail then 2 else 1
		if frame % every ~= 0 then
			return
		end
		yaw += (wants - yaw) * math.min(1, dt * every * 4)
		stage.play(now, yaw, now - greetedAt)
	end)
end
return GameHost
