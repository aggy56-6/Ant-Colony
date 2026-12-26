--!strict
-- Life around the game: weather per event, butterflies, strolling workers, falling amber, the Market Log's boards, moth
-- and stalls, the mound of the Ant Games.
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Events = require(Shared.Config.Events)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local AmberDrop = require(Client.World.AmberDrop)
local GroupGift = require(Client.World.GroupGift)
local AmberRain = require(Client.World.AmberRain)
local Boards = require(Client.World.Boards)
local Butterflies = require(Client.World.Butterflies)
local Keepers = require(Client.World.Keepers)
local GameHost = require(Client.World.GameHost)
local Stalls = require(Client.World.Stalls)
local Walkers = require(Client.World.Walkers)
local Weather = require(Client.World.Weather)
local WishingWell = require(Client.World.WishingWell)

local FLYING_WEATHER = { seeds = true, petals = true, pollen = true }
local AmbientController = {}
local lowDetail = false

local function butterflies()
	Butterflies.show(not lowDetail and FLYING_WEATHER[Weather.current().particles :: string] == true)
end

local function openMarket(market: Instance)
	Boards.prices(market:WaitForChild("PriceBoard") :: BasePart)
	Boards.leaders(market:WaitForChild("LeaderBoard") :: BasePart)
	Keepers.open(market)
	Stalls.open(market)
end

-- The yard streams in piece by piece.
local function arrived(piece: Instance)
	if piece.Name == "Sky" then
		Weather.addClouds(piece)
	elseif piece.Name == "Market" then
		openMarket(piece)
	elseif piece.Name == "Passes" then
		piece:WaitForChild("Stall_passes"):WaitForChild("ProximityPrompt")
		Stalls.open(piece)
	elseif piece.Name == "Mound" then
		GameHost.open(piece :: Model)
	elseif piece.Name == "Well" then
		WishingWell.attach(piece :: Model)
	end
end

function AmbientController.Start()
	local folder = Instance.new("Folder")
	folder.Name = "Ambient"
	folder.Parent = Workspace
	Weather.Start(folder)
	Butterflies.Start(folder)
	Walkers.Start(folder)
	AmberDrop.Start()
	AmberRain.Start()
	GroupGift.Start()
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
		if screen == "well" then
			WishingWell.open()
		elseif screen == "games" then
			Bridge.open:Fire("games")
		end
	end)
	Stalls.Start()
	Bridge.play:Connect(function(on)
		ProximityPromptService.Enabled = not on -- the avatar waits right beside the mound's
	end)
	local yard = Workspace:WaitForChild("World")
	yard.ChildAdded:Connect(arrived)
	for _, child in yard:GetChildren() do
		task.spawn(arrived, child)
	end
end
return AmbientController
