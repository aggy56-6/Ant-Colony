--!strict
-- Camera shake for things that land hard. It moves the camera's own offset on the avatar, so it never fights the camera.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local State = require(Client.State)
local Motion = require(Client.UI.Motion)

local FADE = 5 -- a second; strength falls away exponentially
local MOST = 0.9 -- studs
local Shake = {}
local strength = 0
local running = false

local function humanoid(): Humanoid?
	local character = (Players.LocalPlayer :: Player).Character
	return if character then (character:FindFirstChildOfClass("Humanoid") :: any) :: Humanoid? else nil
end

local function step(dt: number)
	local body = humanoid()
	if not body then
		return
	end
	strength *= math.exp(-FADE * dt)
	if strength < 0.01 then
		strength = 0
		if running then
			running = false
			RunService:UnbindFromRenderStep("Shake")
			body.CameraOffset = Vector3.zero
		end
		return
	end
	local t = os.clock() * 28
	body.CameraOffset = Vector3.new(math.noise(t, 0.5), math.noise(0.5, t), math.noise(t, t * 0.7))
		* strength
		* 2
end

-- `push` in studs. With a place it weakens over distance and is nothing past `reach`.
function Shake.add(push: number, at: Vector3?, reach: number?)
	if Motion.still() or State.me.settings.cameraShake == false then
		return
	end
	if at then
		local away = (at - (Workspace.CurrentCamera :: Camera).CFrame.Position).Magnitude
		push *= math.max(0, 1 - away / (reach or 120))
	end
	if push < 0.03 then
		return
	end
	strength = math.min(MOST, math.max(strength, push))
	if not running then
		running = true
		RunService:BindToRenderStep("Shake", Enum.RenderPriority.Camera.Value - 2, step)
	end
end
return Shake
