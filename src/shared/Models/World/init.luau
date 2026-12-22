--!strict
-- Assembles the whole static yard. Deterministic: the same map on every server.
local Types = require(script.Parent.Parent.Types)
local Territories = require(script.Parent.Parent.Config.Territories)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Layout)
local Ground = require(script.Ground)
local Backdrop = require(script.Backdrop)
local Scatter = require(script.Scatter)
local Market = require(script.Market)

type Site = (Model, number, Random) -> () -- built around the origin, -Z pointing away from the Picnic
local sites: { [string]: Site } = {
	Picnic = require(script.Picnic),
	StumpFort = require(script.Stump),
	PebbleGarrison = require(script.Garrison),
	TwigCamp = require(script.Camp),
	FlowerLab = require(script.Flower),
	DewWell = require(script.Dew),
}

local World = { Layout = Layout }

-- Territory scenery at the origin, or nil for home mounds (the plot bed is theirs).
function World.site(def: Types.TerritoryDef): Model?
	local build = sites[def.kind]
	if not build then
		return nil
	end
	local model = Kit.model(def.id)
	build(model, tonumber(def.id:match("%d+$")) or 1, Kit.random(def.id))
	return model
end

function World.market(): Model
	local model = Kit.model("Market")
	Market(model, Kit.random("market"))
	return model
end

-- Ordered build steps, so the server can spread them over several frames.
function World.steps(parent: Instance): { () -> () }
	local steps: { () -> () } = {}
	local function layer(name: string, always: boolean, build: (Model, Random) -> ())
		table.insert(steps, function()
			local model = Kit.model(name)
			if always then
				-- landmarks must not stream out: they are seen from the far side of the yard
				model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			end
			build(model, Kit.random(name))
			model.Parent = parent
		end)
	end
	layer("Lawn", true, Ground.lawn)
	layer("Lanes", true, Ground.lanes)
	layer("Plots", true, Ground.plots)
	layer("Fence", true, Backdrop.fence)
	layer("House", true, Backdrop.house)
	layer("Sky", true, Backdrop.sky)
	layer("Clutter", true, Backdrop.clutter)
	for _, def in Territories.list do
		if sites[def.kind] then
			table.insert(steps, function()
				local model = World.site(def) :: Model
				if def.kind == "Picnic" then
					model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
				end
				model:PivotTo(Layout.frame(def))
				model.Parent = parent
			end)
		end
	end
	table.insert(steps, function()
		local model = World.market()
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		model:PivotTo(Territories.MARKET)
		model.Parent = parent
	end)
	layer("Scatter", false, Scatter)
	return steps
end

return World
