--!strict
-- Fills in the collection book and keeps its income bonus applied.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Buildings = require(Shared.Config.Buildings)
local Index = require(Shared.Config.Index)
local Bus = require(script.Parent.Parent.Bus)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local IndexService = {}

local function apply(colony: Colony)
	local bonus = Index.bonus(colony.data.index)
	colony:setSource("index", if bonus > 0 then { { stat = "income", op = "pct", value = bonus } } else {})
end

function IndexService.Start()
	Bus.joined:Connect(function(colony: Colony)
		-- What is already owned counts, which also covers saves from before the book existed.
		local seen = colony.data.index
		for _, b in colony.data.buildings do
			seen[b.id] = true
		end
		for id in colony.data.inventory do
			seen[id] = true
		end
		for id in seen do
			if not Buildings.byId[id] then
				seen[id] = nil -- retired from the catalogue
			end
		end
		colony:touch({ "index" })
		apply(colony)
	end)
	Bus.itemGained:Connect(function(colony: Colony, id: string)
		if colony.data.index[id] then
			return
		end
		local before = Index.bonus(colony.data.index)
		colony:set({ "index", id }, true)
		local after = Index.bonus(colony.data.index)
		if after > before then
			apply(colony)
			colony:toast(
				"reward",
				`{Index.pageOf(Buildings.get(id))} page complete! +{math.round((after - before) * 100)}% income for good`
			)
		end
	end)
end
return IndexService
