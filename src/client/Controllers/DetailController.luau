--!strict
-- Low-detail mode hides the yard's purely decorative parts, which its models keep in folders named "Fine", and turns
-- shadows off. A device that is slow without it gets quieter help from Pace.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent
local Pace = require(Client.Pace)
local State = require(Client.State)

local DetailController = {}
local lowDetail = false

local function dress(part: Instance)
	if part:IsA("BasePart") and part:FindFirstAncestor("Fine") then
		(part :: BasePart).LocalTransparencyModifier = if lowDetail then 1 else 0
	end
end

function DetailController.Start()
	Pace.Start()
	local yard = Workspace:WaitForChild("World")
	-- the yard streams in piece by piece, so parts can arrive after the setting is known
	yard.DescendantAdded:Connect(function(part)
		if lowDetail then
			dress(part)
		end
	end)
	State.observe("me.settings.lowDetail", function(value: any)
		if lowDetail == (value == true) then
			return
		end
		lowDetail = value == true
		Lighting.GlobalShadows = not lowDetail
		for _, part in yard:GetDescendants() do
			dress(part)
		end
	end)
end
return DetailController
