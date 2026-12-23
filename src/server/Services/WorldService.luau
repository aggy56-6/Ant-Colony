--!strict
-- Puts the static yard into Workspace once at boot. A yard already saved into the place wins, so it can be edited by hand.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local WorldModel = require(Shared.Models.World)
local Sky = require(Shared.Models.World.Sky)

local WorldService = {}

local function light()
	local sky = Sky.sunny
	Lighting.ClockTime = sky.clock
	Lighting.GeographicLatitude = 32
	Lighting.Brightness = sky.brightness
	Lighting.Ambient = sky.ambient
	Lighting.OutdoorAmbient = sky.outdoor
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4
end

function WorldService.Init()
	light()
	if Workspace:FindFirstChild("World") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "World"
	WorldModel.build(folder)
	-- characters are moved to their plots at once; this only keeps them off the void for that first frame
	local pad = Instance.new("SpawnLocation")
	pad.Name = "Arrival"
	pad.Anchored = true
	pad.CanCollide = false
	pad.CanQuery = false
	pad.CanTouch = false
	pad.Transparency = 1
	pad.Neutral = true
	pad.Duration = 0
	pad.Size = Vector3.new(12, 1, 12)
	pad.CFrame = CFrame.new(0, 0, 72)
	pad.Parent = folder
	folder.Parent = Workspace
end
return WorldService
