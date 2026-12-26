--!strict
-- Avatar spawning, walk speed, the Home / market stall / Picnic / challenge / group gift teleports and the visits from the war map.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Gift = require(Shared.Config.GroupGift)
local Kiosks = require(Shared.Config.Kiosks)
local Territories = require(Shared.Config.Territories)
local Game = require(Shared.Config.Game)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Bus = require(script.Parent.Parent.Bus)
local World = require(script.Parent.Parent.World)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local RESPAWN_TIME = 3
local STREAM_TIMEOUT = 2 -- seconds to let the destination reach the client, so nobody lands on missing ground
local ASTRAY = 30 -- studs from the gate after spawning; beyond this the pad did not work
local HEIGHT = 4 -- studs over the ground at which a moved avatar is let go
local TUTORIAL_DONE = 100 -- value of the "tutorial" setting once it is over
local CharacterService = {}

local function homeCFrame(slot: string): CFrame
	-- just outside the front edge, looking back at the mound
	local plot = Territories.plotCFrame(tonumber(slot) :: number)
	return plot
		* CFrame.new(0, HEIGHT, -(Game.PLOT_TILES * Game.TILE / 2 + 10))
		* CFrame.Angles(0, math.pi, 0)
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

-- Where a visitor stands: just outside the ring of the place, on a trail, which the yard keeps clear, looking in. That is
-- the side of the player's own base where there is a trail on it. Nil for a place that isn't there.
function CharacterService.arrival(id: string, slot: string): CFrame?
	local def = Territories.byId[id]
	local outposts: { [string]: Types.EventOutpost } = World.root.event.outposts or {}
	local outpost = outposts[id]
	local middle, side: Vector3, radius
	if def and def.kind == "Home" then
		return homeCFrame(tostring(def.homeSlot))
	elseif def then
		middle, radius = def.position, def.radius
		if def.kind == "Picnic" then
			side = Territories.plotCFrame(tonumber(slot) :: number).Position.Unit
		else -- outward; a well has its trail on the inner side
			side = if def.kind == "DewWell" then middle.Unit * -1 else middle.Unit
		end
	elseif outpost then
		middle, radius = Vector3.new(outpost.x, 0, outpost.z), outpost.radius
		side = middle.Unit * -1
	else
		return nil
	end
	local up = Vector3.new(0, HEIGHT, 0)
	return CFrame.lookAt(middle + side * (radius + Game.TRAVEL.GAP) + up, middle + up)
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

-- Takes the avatar somewhere, once that part of the yard has reached the player's device.
local function moveTo(colony: Colony, target: CFrame): (boolean, string?)
	local character = colony.player.Character
	if not character then
		return false, "No body to move"
	end
	pcall(colony.player.RequestStreamAroundAsync, colony.player, target.Position, STREAM_TIMEOUT)
	if colony.player.Character ~= character then
		return false, "Try again in a moment"
	end
	local root = (character:FindFirstChild("HumanoidRootPart") :: any) :: BasePart?
	local humanoid = (character:FindFirstChildOfClass("Humanoid") :: any) :: Humanoid?
	if humanoid and humanoid.Health <= 0 then
		return false, "Get back on your feet first"
	elseif root and root.Anchored then -- MinigameService holds it at the mound for as long as a run lasts
		return false, "Finish your fight first"
	end
	character:PivotTo(target)
	return true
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
		local kiosk = if type(where) == "string" then Kiosks.byId[where] else nil
		if kiosk then
			return moveTo(
				colony,
				Kiosks.stand(kiosk, tonumber(colony.slot) :: number) * CFrame.new(0, HEIGHT, 0)
			)
		end
		if where == "home" then
			return moveTo(colony, homeCFrame(colony.slot))
		elseif where == "trial" then
			return moveTo(
				colony,
				Territories.MOUND * CFrame.new(0, HEIGHT, -28) * CFrame.Angles(0, math.pi, 0)
			)
		end
		if where == "gift" then -- before the present beside their own gate, facing it
			return moveTo(
				colony,
				Territories.plotCFrame(tonumber(colony.slot) :: number)
					* CFrame.new(Gift.AT)
					* CFrame.Angles(0, Gift.TURN, 0)
					* CFrame.new(0, HEIGHT, -11)
					* CFrame.Angles(0, math.pi, 0)
			)
		end
		return moveTo(colony, CFrame.new(0, HEIGHT, 70))
	end)

	local visited: { [Colony]: number } = {}
	Bus.left:Connect(function(colony: Colony)
		visited[colony] = nil
	end)
	ColonyService.handle("Visit", function(colony, id)
		local target = CharacterService.arrival(id, colony.slot)
		if not target then
			return false, "That place is gone"
		elseif (tonumber(colony.data.settings.tutorial) or 0) < TUTORIAL_DONE then
			return false, "Finish your first lessons, then explore the yard!"
		elseif Clock.now() - (visited[colony] or 0) < Game.TRAVEL.COOLDOWN then
			return false, "Catch your breath first"
		end
		local before = visited[colony]
		visited[colony] = Clock.now() -- first: moving takes a while, and another request may come meanwhile
		local ok, reason = moveTo(colony, target)
		if not ok then
			visited[colony] = before
			return false, reason
		end
		return true, target.Position
	end)
end
return CharacterService
