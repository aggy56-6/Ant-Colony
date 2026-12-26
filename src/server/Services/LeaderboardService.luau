--!strict
-- The colony ranking everyone sees: World.leaders for the game's own list, and Roblox's player list.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent

local Format = require(Shared.Util.Format)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local INTERVAL = 2
local LeaderboardService = {}
local boards: { [string]: { prestige: IntValue, sugar: StringValue, conquered: IntValue } } = {}

local function update(colony: Colony)
	local board = boards[colony.id]
	if not board then
		return
	end
	local data = colony.data
	local tag = World.root.plots[colony.slot].tag
	local row = {
		name = (if tag then `[{tag}] ` else "") .. colony.player.DisplayName,
		prestige = data.prestige.level,
		sugar = math.floor(data.sugar),
		kills = data.stats.kill or 0,
		conquered = data.derived.conquered,
		soldiers = data.derived.soldiers,
		power = data.derived.power,
	}
	local old = World.root.leaders[colony.id]
	if
		not old
		or old.name ~= row.name
		or old.prestige ~= row.prestige
		or old.sugar ~= row.sugar
		or old.kills ~= row.kills
		or old.conquered ~= row.conquered
		or old.soldiers ~= row.soldiers
		or old.power ~= row.power
	then
		World.set({ "leaders", colony.id }, row)
	end
	board.prestige.Value = row.prestige
	board.sugar.Value = Format.short(row.sugar)
	board.conquered.Value = row.conquered
end

function LeaderboardService.Init()
	Bus.joined:Connect(function(colony: Colony)
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats" -- the name Roblox looks for
		local prestige = Instance.new("IntValue")
		prestige.Name = "Prestige"
		prestige.Parent = folder
		local sugar = Instance.new("StringValue")
		sugar.Name = "Sugar"
		sugar.Parent = folder
		local conquered = Instance.new("IntValue")
		conquered.Name = "Conquered"
		conquered.Parent = folder
		folder.Parent = colony.player
		boards[colony.id] = { prestige = prestige, sugar = sugar, conquered = conquered }
		update(colony)
	end)
	Bus.leaving:Connect(function(colony: Colony)
		boards[colony.id] = nil
	end)
end

function LeaderboardService.Start()
	Every(INTERVAL, update)
end
return LeaderboardService
