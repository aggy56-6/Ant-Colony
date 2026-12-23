--!strict
-- Builds the yard. The game does it at boot when the place has no saved yard; `save()` puts one into the place for good.
-- In Studio, not playing, in the command bar:  require(game.ServerScriptService.Server.Map).save()
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local WorldModel = require(Shared.Models.World)
local Sky = require(Shared.Models.World.Sky)

local Map = {}

function Map.light()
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

function Map.build(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "World"
	folder:SetAttribute("Version", WorldModel.VERSION)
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
	return folder
end

local function undoPoint(name: string)
	pcall(function() -- without this the map still saves, it just cannot be undone in one step
		ChangeHistoryService:SetWaypoint(name)
	end)
end
-- Replaces the yard in the open place, hand edits to it included. Everything else in Workspace is left alone.
function Map.save()
	if RunService:IsRunning() then
		warn("Stop the playtest first: a map made while playing is thrown away when it ends.")
		return
	end
	undoPoint("Before Ant Colony map")
	local old = Workspace:FindFirstChild("World")
	if old then
		old:Destroy()
	end
	Map.light()
	local folder = Map.build()
	undoPoint("Ant Colony map")
	local parts = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	print(`Ant Colony map {WorldModel.VERSION} is in Workspace.World ({parts} parts). Now save the place.`)
end

return Map
