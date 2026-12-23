--!strict
-- Sets the yard up for filming the trailer (client half: World/Trailer). Does nothing unless this is Studio and
-- Workspace has the attribute Trailer = true, which only the copy of the place used for filming has.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Bus = require(script.Parent.Parent.Bus)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local PAST_TUTORIAL = 100 -- value of the "tutorial" setting once it is over

local TrailerService = {}

function TrailerService.enabled(): boolean
	return RunService:IsStudio() and Workspace:GetAttribute("Trailer") == true
end

function TrailerService.Start()
	if not TrailerService.enabled() then
		return
	end
	-- the yard around the camera is loaded, not the yard around the avatar
	local focus = Instance.new("Part")
	focus.Name = "TrailerFocus"
	focus.Anchored = true
	focus.CanCollide, focus.CanQuery, focus.CanTouch = false, false, false
	focus.Transparency = 1
	focus.Size = Vector3.one
	focus.Position = Vector3.new(0, 10, 0)
	focus.Parent = Workspace
	local function settle(colony: Colony)
		colony:set({ "settings", "tutorial" }, PAST_TUTORIAL) -- no opening film, no arrows
		if colony.player then
			colony.player.ReplicationFocus = focus
		end
	end
	Bus.joined:Connect(settle)
	for _, colony in ColonyService.all() do
		settle(colony)
	end
end
return TrailerService
