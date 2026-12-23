--!strict
-- Built once per (building, colony colour, mutation), then cloned. Small parts are split off so distant copies can drop them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local BuildingModels = require(Shared.Models.Buildings)
local Mutations = require(Shared.Config.Mutations)

local FINE, MEDIUM = 1.1, 7 -- studs along a part's longest side
local SHADOW = 2 -- anything smaller casts none; nobody sees it, and each caster is drawn again

export type Template = { model: Model, height: number }
local cache: { [string]: Template } = {}
local costs: { [string]: { number } } = {} -- building id -> parts shown at tiers 1, 2 and 3
local TYPICAL = { 13, 35, 39 } -- until a building has been built once
local Templates = {}

function Templates.get(id: string, colony: Color3, mutation: string?): Template
	local key = `{id}|{colony:ToHex()}|{mutation or ""}`
	local found = cache[key]
	if found then
		return found
	end
	local model = BuildingModels.build(id, colony)
	local cf, size = model:GetBoundingBox()
	local fine, medium = Instance.new("Folder"), Instance.new("Folder")
	fine.Name, medium.Name = "Fine", "Medium"
	local cost = { 0, 0, 0 }
	local tint = if mutation then Mutations.byId[mutation] else nil
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			local part = child :: BasePart
			if tint then
				part.Color = part.Color:Lerp(tint.color, 0.45)
				part.Reflectance = math.max(part.Reflectance, 0.12)
			end
			local longest = math.max(part.Size.X, part.Size.Y, part.Size.Z)
			if longest < SHADOW then
				part.CastShadow = false
			end
			local from = 1
			if longest < FINE then
				part.Parent, from = fine, 3
			elseif longest < MEDIUM then
				part.Parent, from = medium, 2
			end
			for tier = from, 3 do
				cost[tier] += 1
			end
		end
	end
	fine.Parent, medium.Parent = model, model
	local template = { model = model, height = cf.Position.Y + size.Y / 2 }
	cache[key] = template
	costs[id] = cost
	return template
end

-- How many parts a building puts in the world at a tier.
function Templates.cost(id: string, tier: number): number
	return if tier == 0 then 0 else (costs[id] or TYPICAL)[tier]
end
return Templates
