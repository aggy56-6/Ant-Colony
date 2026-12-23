--!strict
-- Life around the game: weather per event, butterflies, strolling workers, the Market Log's boards, moth and stalls.
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Events = require(Shared.Config.Events)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Boards = require(Client.World.Boards)
local Butterflies = require(Client.World.Butterflies)
local Walkers = require(Client.World.Walkers)
local Weather = require(Client.World.Weather)

local FLYING_WEATHER = { seeds = true, petals = true, pollen = true }
local AmbientController = {}
local lowDetail = false

local function butterflies()
	Butterflies.show(not lowDetail and FLYING_WEATHER[Weather.current().particles :: string] == true)
end

local function openMarket(market: Instance)
	Boards.prices(market:WaitForChild("PriceBoard") :: BasePart)
	Boards.leaders(market:WaitForChild("LeaderBoard") :: BasePart)
	local moth = market:WaitForChild("Moth")
	local prompt = market:WaitForChild("Stall_nightMarket"):WaitForChild("ProximityPrompt") :: ProximityPrompt
	local here = false
	local function dress(part: Instance)
		if part:IsA("BasePart") then
			(part :: BasePart).LocalTransparencyModifier = if here then 0 else 1
		end
	end
	State.observe("world.nightMarket.open", function(open: boolean?)
		here = open == true
		prompt.Enabled = here
		for _, part in moth:GetDescendants() do
			dress(part)
		end
	end)
	moth.DescendantAdded:Connect(dress)
end

-- The yard streams in piece by piece.
local function arrived(piece: Instance)
	if piece.Name == "Sky" then
		Weather.addClouds(piece)
	elseif piece.Name == "Market" then
		openMarket(piece)
	end
end

function AmbientController.Start()
	local folder = Instance.new("Folder")
	folder.Name = "Ambient"
	folder.Parent = Workspace
	Weather.Start(folder)
	Butterflies.Start(folder)
	Walkers.Start(folder)
	State.observe("me.settings.lowDetail", function(value)
		lowDetail = value == true
		Weather.setLowDetail(lowDetail)
		butterflies()
	end)
	local function sky()
		local id = State.world.event.id
		local event = if id then Events.byId[id] else nil
		Weather.set(if event then event.sky else nil, State.world.nightMarket.open)
		butterflies()
	end
	State.observe("world.event.id", sky)
	State.observe("world.nightMarket.open", sky)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local screen = prompt:GetAttribute("Screen")
		if type(screen) == "string" then
			Bridge.open:Fire(screen)
		end
	end)
	local yard = Workspace:WaitForChild("World")
	yard.ChildAdded:Connect(arrived)
	for _, child in yard:GetChildren() do
		task.spawn(arrived, child)
	end
end
return AmbientController
