--!strict
-- Built once per (building, colony colour, mutation), then cloned. Small parts are split off so distant copies can drop them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local BuildingModels = require(Shared.Models.Buildings)
local Mutations = require(Shared.Config.Mutations)

local FINE, MEDIUM = 1.6, 4 -- studs along a part's longest side

export type Template = { model: Model, height: number }
local cache: { [string]: Template } = {}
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
	local tint = if mutation then Mutations.byId[mutation] else nil
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			local part = child :: BasePart
			if tint then
				part.Color = part.Color:Lerp(tint.color, 0.45)
				part.Reflectance = math.max(part.Reflectance, 0.12)
			end
			local longest = math.max(part.Size.X, part.Size.Y, part.Size.Z)
			if longest < FINE then
				part.Parent = fine
			elseif longest < MEDIUM then
				part.Parent = medium
			end
		end
	end
	fine.Parent, medium.Parent = model, model
	local template = { model = model, height = cf.Position.Y + size.Y / 2 }
	cache[key] = template
	return template
end
return Templates
