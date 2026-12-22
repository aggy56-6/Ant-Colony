--!strict
-- Avatar spawning, walk speed and the Home / Market / Picnic teleports.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Territories = require(Shared.Config.Territories)
local Game = require(Shared.Config.Game)
local Bus = require(script.Parent.Parent.Bus)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local RESPAWN_TIME = 3
local CharacterService = {}

local function homeCFrame(colony: Colony): CFrame
	-- just outside the front edge, looking back at the mound
	local plot = Territories.plotCFrame(tonumber(colony.slot) :: number)
	return plot * CFrame.new(0, 4, -(Game.PLOT_TILES * Game.TILE / 2 + 10)) * CFrame.Angles(0, math.pi, 0)
end

local function applySpeed(colony: Colony)
	local character = colony.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		(humanoid :: Humanoid).WalkSpeed = colony:stat("walk.speed")
	end
end

local function spawnCharacter(colony: Colony)
	if ColonyService.get(colony.player) == colony then
		pcall(colony.player.LoadCharacterAsync, colony.player)
	end
end

function CharacterService.Start()
	Bus.joined:Connect(function(colony: Colony)
		colony.player.CharacterAdded:Connect(function(character)
			local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
			if not humanoid or ColonyService.get(colony.player) ~= colony then
				return
			end
			character:PivotTo(homeCFrame(colony))
			applySpeed(colony)
			humanoid.Died:Once(function()
				task.wait(RESPAWN_TIME)
				spawnCharacter(colony)
			end)
		end)
		spawnCharacter(colony)
	end)
	Bus.modifiers:Connect(applySpeed)

	ColonyService.handle("Teleport", function(colony, where)
		local character = colony.player.Character
		if not character then
			return false, "No body to move"
		end
		local target: CFrame
		if where == "home" then
			target = homeCFrame(colony)
		elseif where == "market" then
			target = Territories.MARKET * CFrame.new(0, 4, -34) * CFrame.Angles(0, math.pi, 0)
		else
			target = CFrame.new(0, 4, 70)
		end
		character:PivotTo(target)
		return true
	end)
end
return CharacterService
