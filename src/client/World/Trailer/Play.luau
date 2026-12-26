--!strict
-- The game as its player sees it: the avatar runs, the camera follows, the buttons are there. Collecting goes through the
-- function the real key calls.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Trove = require(ReplicatedStorage.Shared.Util.Trove)

local SPEED = 26 -- a sprinter's
local BACK, UP, AHEAD = 17, 8, 9 -- studs from the avatar to the camera, and to what it looks at
local FOV = 70
local STRIDE = 16 -- studs a second the running animation is made for

local Play = {}

-- Runs along `path` (on the ground of the plot), from the second `off` on. The camera is this step's own.
function Play.start(trove: Trove.Trove, plot: CFrame, path: { Vector3 }, off: number?): (number) -> ()
	local player = Players.LocalPlayer :: Player
	local last: CFrame? = nil
	local aim = 2
	trove:add(function()
		local body = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if body then
			(body :: Humanoid):Move(Vector3.zero)
		end
	end)
	local then_ = 0
	local run: AnimationTrack? = nil
	-- the film clock slows the game but not Roblox's own walking, so both the steps and the speed are slowed here
	local function dress(character: Model, body: Humanoid, pace: number)
		local script_ = character:FindFirstChild("Animate") :: any
		local set = script_ and script_:FindFirstChild("run")
		local motion = set and set:FindFirstChildWhichIsA("Animation")
		local animator = (body:FindFirstChildOfClass("Animator") :: any) :: Animator?
		if not run and motion and animator then
			script_.Enabled = false
			for _, track in animator:GetPlayingAnimationTracks() do
				track:Stop(0)
			end
			local track = animator:LoadAnimation(motion)
			track.Priority = Enum.AnimationPriority.Action
			track.Looped = true
			track:Play(0)
			run = track
			trove:add(function()
				track:Stop(0)
				script_.Enabled = true
			end)
		end
		if run then
			run:AdjustSpeed(pace * SPEED / STRIDE)
		end
	end
	return function(t: number)
		local dt = t - then_
		then_ = t
		local character = player.Character
		local body = if character
			then (character:FindFirstChildOfClass("Humanoid") :: any) :: Humanoid?
			else nil
		if not character or not body then
			return
		end
		local at = character:GetPivot().Position
		local to = plot * path[aim]
		local way = Vector3.new(to.X - at.X, 0, to.Z - at.Z)
		if way.Magnitude < 4 and aim < #path then
			aim += 1
		end
		local pace = tonumber(Workspace:GetAttribute("FilmRate")) or 1
		body.WalkSpeed = SPEED * pace
		local going = t >= (off or 0)
		if going then
			dress(character, body, pace)
		end
		body:Move(if going and way.Magnitude > 1 then way.Unit else Vector3.zero)
		local facing = if way.Magnitude > 1 then way.Unit else (plot * CFrame.new(path[1])).LookVector
		local want = CFrame.lookAt(
			at - facing * BACK + Vector3.new(0, UP, 0),
			at + facing * AHEAD + Vector3.new(0, 2, 0)
		)
		local old = last
		local now = if old and dt > 0 then old:Lerp(want, 1 - math.exp(-9 * dt)) else old or want
		last = now
		local camera = Workspace.CurrentCamera :: Camera
		camera.CFrame, camera.FieldOfView = now, FOV
	end
end
return Play
