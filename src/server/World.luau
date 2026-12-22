--!strict
-- State everyone sees (Types.WorldState). Write with World.set; ColonyService flushes it to all clients.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Patch = require(Shared.Net.Patch)
local Game = require(Shared.Config.Game)
local Territories = require(Shared.Config.Territories)

local root: Types.WorldState = {
	plots = {},
	territories = {},
	market = { prices = {}, nextAt = 0 },
	event = { endsAt = 0, nextAt = 0 },
	nightMarket = { open = false, changesAt = 0, items = {} },
	allies = {},
	leaders = {},
}
for slot = 1, Game.MAX_PLAYERS do
	root.plots[tostring(slot)] = { land = {}, buildings = {} }
end
for _, def in Territories.list do
	root.territories[def.id] = { progress = 0, contested = false, defenders = 0 }
end

local writer = Patch.writer(root :: any)
local World = { root = root, writer = writer }
function World.set(path: Patch.Path, value: any)
	writer:set(path, value)
end
function World.areAllies(a: string, b: string): boolean
	local mine = root.allies[a]
	return mine ~= nil and mine[b] == true
end
return World
