--!strict
-- Running: hold Shift, click the left stick, or tap the button on a touch screen. The server sets the walking speed
-- (attribute "Walk" on the Humanoid); this only multiplies it for the player's own avatar, which their device moves anyway.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Bridge = require(script.Parent.Parent.Bridge)
local SPRINT = require(ReplicatedStorage.Shared.Config.Game).SPRINT

local RAMP = 0.3 -- seconds from walking to running
local REST = 0.4 -- a stick run ends after standing still this long
local VIEW, WIDER = 70, 9 -- normal field of view, and how much running adds

local SprintController = {}
local held, latched = false, false -- a key held down; switched on by stick or button
local byStick = false
local pace, still = 0, 0

function SprintController.speed(walk: number, share: number): number
	local run = math.max(walk, math.min(walk * SPRINT.times, SPRINT.most))
	return walk + (run - walk) * share
end

local function change(newHeld: boolean, newLatched: boolean)
	local before = held or latched
	held, latched = newHeld, newLatched
	if (held or latched) ~= before then
		Bridge.sprinting:Fire(not before)
	end
end

local function step(dt: number)
	local character = (Players.LocalPlayer :: Player).Character
	local humanoid = character and (character:FindFirstChildOfClass("Humanoid") :: any) :: Humanoid?
	local walk = humanoid and tonumber(humanoid:GetAttribute("Walk"))
	if not humanoid or not walk then
		return
	end
	local moving = humanoid.MoveDirection.Magnitude > 0.1
	still = if moving then 0 else still + dt
	if latched and byStick and still > REST then
		change(held, false)
	end
	local on = held or latched
	pace = math.clamp(pace + (if on and moving then dt else -dt) / RAMP, 0, 1)
	local speed = SprintController.speed(walk, pace)
	if math.abs(humanoid.WalkSpeed - speed) > 0.01 then
		humanoid.WalkSpeed = speed
	end
	-- only the normal camera: films and the overhead view set their own
	local camera = Workspace.CurrentCamera
	if camera and camera.CameraType == Enum.CameraType.Custom then
		local view = VIEW
			+ (if GuiService.ReducedMotionEnabled then 0 else WIDER * pace * pace * (3 - 2 * pace))
		if math.abs(camera.FieldOfView - view) > 0.01 then
			camera.FieldOfView = view
		end
	end
end

local function isShift(input: InputObject): boolean
	return input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift
end

function SprintController.Init()
	UserInputService.InputBegan:Connect(function(input: InputObject, sunk: boolean)
		if isShift(input) and not UserInputService:GetFocusedTextBox() then
			change(true, latched)
		elseif input.KeyCode == Enum.KeyCode.ButtonL3 and not sunk and not GuiService.SelectedObject then
			byStick, still = true, 0
			change(held, not latched)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if isShift(input) then
			change(false, latched)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function() -- the key's release goes to another window
		change(false, latched)
	end)
	Bridge.sprint:Connect(function()
		byStick = false
		change(held, not latched)
	end)
	RunService.Heartbeat:Connect(step)
end
return SprintController
