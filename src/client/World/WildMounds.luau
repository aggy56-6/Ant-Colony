--!strict
-- Puts the thorns of its level on every wild colony's mound (Models/WildMound).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Layout = require(Shared.Models.World.Layout)
local WildMound = require(Shared.Models.WildMound)
local State = require(Client.State)
local WildBadge = require(Client.UI.WildBadge)

local WildMounds = {}
local grown: { [string]: { level: number, model: Model } } = {} -- by plot

local function sync()
	for slot, plot in State.world.plots do
		local level, old = WildBadge.level(plot), grown[slot]
		if (if old then old.level else nil) == level then
			continue
		end
		if old then
			old.model:Destroy()
			grown[slot] = nil
		end
		if level then
			local model = WildMound.build(level)
			model:PivotTo(Layout.mound(tonumber(slot) :: number))
			model.Parent = Workspace
			grown[slot] = { level = level, model = model }
		end
	end
end

function WildMounds.Start()
	State.observe("world.plots", sync)
end
return WildMounds
