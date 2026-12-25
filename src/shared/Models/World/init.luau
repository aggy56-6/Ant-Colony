--!strict
-- Assembles the whole static yard. Deterministic: the same map on every server.
local Types = require(script.Parent.Parent.Types)
local Territories = require(script.Parent.Parent.Config.Territories)
local Kiosks = require(script.Parent.Parent.Config.Kiosks)
local Well = require(script.Parent.Parent.Config.Well)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Layout)
local Ground = require(script.Ground)
local Backdrop = require(script.Backdrop)
local Booth = require(script.Booth)
local Clutter = require(script.Clutter)
local Scatter = require(script.Scatter)
local Market = require(script.Market)
local Mound = require(script.Mound)
local Props = require(script.Props)
local WishingWell = require(script.WishingWell)

type Site = (Model, number, Random) -> () -- built around the origin, -Z pointing away from the Picnic
local sites: { [string]: Site } = {
	Picnic = require(script.Picnic),
	StumpFort = require(script.Stump),
	PebbleGarrison = require(script.Garrison),
	TwigCamp = require(script.Camp),
	FlowerLab = require(script.Flower),
	DewWell = require(script.Dew),
}

-- Raise it with every change to the yard: places keep a saved copy, and this tells them theirs is old.
local VERSION = 7

local World = { Layout = Layout, VERSION = VERSION }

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

-- The way down to the challenge. Yards saved before there was one get it at boot, so nothing in it may need the rest.
function World.mound(parent: Instance)
	local mound = Mound.build()
	mound.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	mound:PivotTo(Territories.MOUND)
	mound.Parent = parent
end

-- The wishing well beside the shop. The same goes for it.
function World.well(parent: Instance)
	local well = WishingWell.build()
	well.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	well:PivotTo(Territories.MARKET * Well.SPOT)
	well.Parent = parent
end

-- The mounds behind the bases are solid. The same goes for that.
function World.solid(parent: Instance)
	local model = Kit.model("SolidMounds")
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	Ground.solid(model)
	model.Parent = parent
end

-- The pass booth between the queens and the moth. And for it.
function World.booth(parent: Instance)
	local booth = Booth.build()
	booth.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	booth:PivotTo(Territories.MARKET * Kiosks.BOOTH)
	booth.Parent = parent
end

-- No tall grass where the camera goes round the well. Saved yards have some there, so they get this at every boot.
function World.trim(parent: Instance)
	local at = (Territories.MARKET * Well.SPOT).Position
	local green: { [string]: boolean } = {}
	for _, color in Props.GRASS do
		green[color:ToHex()] = true
	end
	for _, part in parent:GetDescendants() do
		if not part:IsA("WedgePart") then
			continue
		end
		local blade = part :: WedgePart
		if blade.Size.Y > 5 and green[blade.Color:ToHex()] then
			local away = blade.Position - at
			if Vector2.new(away.X, away.Z).Magnitude < Well.CLEAR then
				blade:Destroy()
			end
		end
	end
end

function World.build(parent: Instance)
	local function layer(name: string, persistent: boolean, build: (Model, Random) -> ())
		local model = Kit.model(name)
		if persistent then
			-- landmarks must not stream out: they are seen from the far side of the yard
			model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		end
		build(model, Kit.random(name))
		model.Parent = parent
	end
	layer("Lawn", true, Ground.lawn)
	layer("Lanes", true, Ground.lanes)
	layer("Plots", true, Ground.plots)
	layer("Fence", true, Backdrop.fence)
	layer("House", true, Backdrop.house)
	layer("Sky", true, Backdrop.sky)
	layer("Clutter", true, Clutter.build)
	for _, def in Territories.list do
		local model = World.site(def)
		if model then
			if def.kind == "Picnic" then
				model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			end
			model:PivotTo(Layout.frame(def))
			model.Parent = parent
		end
	end
	local market = World.market()
	market.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	market:PivotTo(Territories.MARKET)
	market.Parent = parent
	World.mound(parent)
	World.well(parent)
	World.solid(parent)
	World.booth(parent)
	layer("Scatter", false, Scatter)
	World.trim(parent)
end

return World
