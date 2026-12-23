--!strict
-- The see-through building that follows the pointer, with a green or red plate under every tile it would cover.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Grid = require(Shared.Logic.Grid)
local Kit = require(Shared.Models.Kit)
local Layers = require(Shared.Models.World.Layers)
local Templates = require(script.Parent.Templates)

local TILE = Game.TILE
local GOOD, BAD = Kit.rgb(70, 214, 48), Kit.rgb(236, 40, 34)
local AURA = Kit.rgb(255, 206, 92)
local PLATE_Y, AURA_Y = Layers.PLATE - 0.06, Layers.AURA - 0.05
local FOLLOW = 22 -- higher = the model catches up with its tile faster

export type Ghost = {
	place: (x: number, z: number, rot: number, tileFree: (number, number) -> boolean, ok: boolean) -> (),
	step: (dt: number) -> (),
	freeze: (parent: Instance) -> Model, -- a still copy marking a request in flight
	model: Model,
	destroy: () -> (),
}

local Ghost = {}

-- Flat disc over every tile an aura building reaches.
function Ghost.aura(def: Types.BuildingDef, at: CFrame, parent: Instance): BasePart?
	if not def.aura then
		return nil
	end
	return Kit.cylinder(
		parent,
		at * CFrame.new(0, AURA_Y, 0),
		0.1,
		def.aura.radius * TILE * 2,
		{ color = AURA, material = Enum.Material.Neon, transparency = 0.82, shadow = false, name = "Aura" }
	)
end

function Ghost.new(def: Types.BuildingDef, colony: Color3, plot: CFrame, parent: Instance): Ghost
	local folder = Instance.new("Folder")
	folder.Name = "Ghost"
	folder.Parent = parent
	local model = Templates.get(def.id, colony).model:Clone() :: Model
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local part = d :: BasePart
			part.Transparency = math.max(0.4, part.Transparency)
			part.CanCollide, part.CanQuery, part.CastShadow = false, false, false
		elseif d:IsA("Light") then
			d:Destroy()
		end
	end
	local warning = Instance.new("Highlight")
	warning.FillColor, warning.OutlineColor = BAD, BAD
	warning.FillTransparency = 0.55
	warning.DepthMode = Enum.HighlightDepthMode.Occluded
	warning.Adornee = model
	warning.Enabled = false
	warning.Parent = folder
	model.Parent = folder

	local plates: { BasePart } = {}
	for i = 1, def.size[1] * def.size[2] do
		plates[i] = Kit.block(
			folder,
			plot,
			Vector3.new(TILE - 0.3, 0.12, TILE - 0.3),
			{ transparency = 0.35, shadow = false }
		)
	end
	local arrow = Kit.wedge(
		folder,
		plot,
		Vector3.new(2, 0.3, 1.6),
		{ color = Kit.rgb(255, 255, 255), material = Enum.Material.Neon, transparency = 0.2, shadow = false }
	)
	local aura = Ghost.aura(def, plot, folder)
	local target: CFrame? = nil
	local current = plot

	return {
		model = model,
		place = function(x, z, rot, tileFree, ok)
			local w = Grid.footprint(def, rot)
			for i, plate in plates do
				local tx, tz = x + (i - 1) % w, z + (i - 1) // w
				plate.CFrame = plot
					* CFrame.new((tx + 0.5) * TILE - Grid.HALF, PLATE_Y, (tz + 0.5) * TILE - Grid.HALF)
				plate.Color = if tileFree(tx, tz) then GOOD else BAD
			end
			warning.Enabled = not ok
			local cf = plot * Grid.localCFrame(def, x, z, rot)
			-- a flat arrowhead just outside the front edge shows which way it will face
			arrow.CFrame = cf * CFrame.new(0, PLATE_Y, -def.size[2] * TILE / 2 - 1.2)
			if aura then
				aura.CFrame = cf * CFrame.new(0, AURA_Y, 0) * CFrame.Angles(0, 0, math.pi / 2)
			end
			if not target then
				current = cf
				model:PivotTo(cf)
			end
			target = cf
		end,
		step = function(dt)
			if target and current ~= target then
				current = current:Lerp(target, 1 - math.exp(-FOLLOW * dt))
				if
					(current.Position - target.Position).Magnitude < 0.02
					and current.LookVector:Dot(target.LookVector) > 0.9999
				then
					current = target
				end
				model:PivotTo(current)
			end
		end,
		freeze = function(into)
			local copy = model:Clone() :: Model
			copy:PivotTo(target or current)
			copy.Parent = into
			return copy
		end,
		destroy = function()
			folder:Destroy()
		end,
	}
end
return Ghost
