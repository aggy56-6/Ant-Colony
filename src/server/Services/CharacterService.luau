--!strict
-- Avatar spawning, walk speed and the Home / Market / Picnic / challenge teleports.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Territories = require(Shared.Config.Territories)
local Game = require(Shared.Config.Game)
local Bus = require(script.Parent.Parent.Bus)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local RESPAWN_TIME = 3
local STREAM_TIMEOUT = 2 -- seconds to let the destination reach the client, so nobody lands on missing ground
local ASTRAY = 30 -- studs from the gate after spawning; beyond this the pad did not work
local CharacterService = {}

local function homeCFrame(slot: string): CFrame
	-- just outside the front edge, looking back at the mound
	local plot = Territories.plotCFrame(tonumber(slot) :: number)
	return plot * CFrame.new(0, 4, -(Game.PLOT_TILES * Game.TILE / 2 + 10)) * CFrame.Angles(0, math.pi, 0)
end

-- An invisible spawn pad at every gate. The engine moves a new character to a pad after CharacterAdded has fired, so
-- moving it ourselves in that event is not enough.
local pads: { [string]: SpawnLocation } = {}
local function buildPads()
	local folder = Instance.new("Folder")
	folder.Name = "Gates"
	for slot = 1, Game.MAX_PLAYERS do
		local pad = Instance.new("SpawnLocation")
		pad.Name = "Gate" .. slot
		pad.Anchored = true
		pad.CanCollide, pad.CanQuery, pad.CanTouch = false, false, false
		pad.Transparency = 1
		pad.Neutral = true
		pad.Duration = 0
		pad.Size = Vector3.new(6, 1, 6)
		pad.CFrame = homeCFrame(tostring(slot)) * CFrame.new(0, -3.5, 0)
		pad.Parent = folder
		pads[tostring(slot)] = pad
	end
	folder.Parent = Workspace
end

local function applySpeed(colony: Colony)
	if colony.wild then
		return
	end
	local character = colony.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local speed = colony:stat("walk.speed")
		humanoid:SetAttribute("Walk", speed); -- what SprintController multiplies
		(humanoid :: Humanoid).WalkSpeed = speed
	end
end

local function spawnCharacter(colony: Colony)
	while ColonyService.get(colony.player) == colony do
		colony.player.RespawnLocation = pads[colony.slot]
		if pcall(colony.player.LoadCharacterAsync, colony.player) then
			local character = colony.player.Character
			local home = homeCFrame(colony.slot)
			if character and (character:GetPivot().Position - home.Position).Magnitude > ASTRAY then
				character:PivotTo(home)
			end
			return
		end
		task.wait(RESPAWN_TIME) -- characters never load by themselves here, so nobody else would try again
	end
end

function CharacterService.Start()
	buildPads()
	Bus.joined:Connect(function(colony: Colony)
		colony.player.CharacterAdded:Connect(function(character)
			local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
			if not humanoid or ColonyService.get(colony.player) ~= colony then
				return
			end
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
			target = homeCFrame(colony.slot)
		elseif where == "market" then
			target = Territories.MARKET * CFrame.new(0, 4, -34) * CFrame.Angles(0, math.pi, 0)
		elseif where == "trial" then
			target = Territories.MOUND * CFrame.new(0, 4, -28) * CFrame.Angles(0, math.pi, 0)
		else
			target = CFrame.new(0, 4, 70)
		end
		pcall(colony.player.RequestStreamAroundAsync, colony.player, target.Position, STREAM_TIMEOUT)
		if colony.player.Character ~= character then
			return false, "Try again in a moment"
		end
		character:PivotTo(target)
		return true
	end)
end
return CharacterService
