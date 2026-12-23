--!strict
-- The way to the Market Log. Goods are only sold there: selling from anywhere is what Auto Sell is for.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Territories = require(ReplicatedStorage.Shared.Config.Territories)
local Bridge = require(script.Parent.Parent.Bridge)
local Actions = require(script.Parent.Actions)
local Ui = require(script.Parent.Ui)

local REACH = 125 -- studs from the middle of the clearing that still count as being there

local Market = {}

function Market.here(): boolean
	local character = (Players.LocalPlayer :: Player).Character
	return if character
		then (character:GetPivot().Position - Territories.MARKET.Position).Magnitude < REACH
		else false
end

-- Takes the player to the merchant, and opens the window once they stand there.
function Market.sell(button: Ui.Button?)
	Actions.send(button, function()
		Bridge.sound:Fire("travel")
		Bridge.open:Fire("sell", "sell")
	end, "Teleport", "market")
end
return Market
