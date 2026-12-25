--!strict
-- Entry point for building models. Each sibling module returns { [buildingId]: Builder }.
local Types = require(script.Parent.Parent.Types)
local Config = require(script.Parent.Parent.Config.Buildings)
local Game = require(script.Parent.Parent.Config.Game)
local Kit = require(script.Parent.Kit)

export type Context = {
	def: Types.BuildingDef,
	w: number, -- footprint in studs, at DRAWN studs per tile; stay inside +-w/2, +-d/2 (small overhangs above ground are fine)
	d: number,
	colony: Color3, -- owner's colour, for banners, trim and lights
	rng: Random, -- seeded by building id: every copy looks the same
}
export type Builder = (model: Model, ctx: Context) -> ()

local DRAWN = 3 -- studs per tile the builders draw at; the finished model is shrunk to Game.TILE
local FLOOR = Vector3.new(0, 0.3, 0) -- just over owned land; shrinking towards it keeps floors clear of the moss
local builders: { [string]: Builder } = {}
for _, module in script:GetChildren() do
	if module:IsA("ModuleScript") then
		for id, builder in (require :: any)(module) do
			assert(not builders[id], "two builders for " .. id)
			builders[id] = builder
		end
	end
end

local BuildingModels = {}

-- By hand rather than Model:ScaleTo, which would leave a scale on the model for later animations to trip over.
local function shrink(model: Model, k: number)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local part = d :: BasePart
			local pivot = part.PivotOffset
			local cf = part.CFrame
			part.Size *= k
			part.CFrame = cf.Rotation + FLOOR:Lerp(cf.Position, k)
			part.PivotOffset = pivot.Rotation + pivot.Position * k
		elseif d:IsA("PointLight") then
			(d :: PointLight).Range *= k
		end
	end
end

function BuildingModels.has(id: string): boolean
	return builders[id] ~= nil
end

-- Pivot at the footprint's ground centre, front facing -Z. Parts named "Spin", "Bob", "Glow",
-- "Wave" (turns about its pivot) or "Hang" (swings from it) are animated by BuildingView; a see-through "Bob" is a puff of smoke.
-- "Orbit" circles round its pivot's Y axis and "Float" hovers with it; "Flap" (a wing) and "Strike" (a hammer) turn about their pivot's Z axis.
function BuildingModels.build(id: string, colony: Color3): Model
	local def = Config.get(id)
	local model = Kit.model(id)
	local ctx: Context = {
		def = def,
		w = def.size[1] * DRAWN,
		d = def.size[2] * DRAWN,
		colony = colony,
		rng = Kit.random(id),
	}
	local builder = builders[id]
	if builder then
		builder(model, ctx)
	else
		Kit.block(
			model,
			CFrame.new(0, 2, 0),
			Vector3.new(ctx.w * 0.8, 4, ctx.d * 0.8),
			{ color = colony, collide = true }
		)
	end
	shrink(model, Game.TILE / DRAWN)
	return model
end
return BuildingModels
