--!strict
-- Films the trailer. Does nothing unless this is Studio and Workspace has the attribute Trailer = true, which only the
-- copy of the place used for filming has; anywhere else the rest of it is not even loaded.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TrailerService = {}
function TrailerService.Start()
	if RunService:IsStudio() and Workspace:GetAttribute("Trailer") == true then
		require(script.Stage).Start()
	end
end
return TrailerService
