--!strict
-- Where things may stand. Units walk straight lines on y = 0, so solid scenery must stay off every lane between
-- neighbouring territories; small visual scenery only has to stay off the drawn paths.
local Types = require(script.Parent.Parent.Parent.Types)
local Territories = require(script.Parent.Parent.Parent.Config.Territories)
local Game = require(script.Parent.Parent.Parent.Config.Game)
local Events = require(script.Parent.Parent.Parent.Config.Events)

export type Lane = { a: Vector3, b: Vector3, width: number, drawn: boolean }

local PLOT_HALF = Game.PLOT_TILES * Game.TILE / 2
local Layout = {
	YARD = 940, -- half-width of the fenced lawn
	PLOT_HALF = PLOT_HALF,
	MARKET_RADIUS = 125,
	lanes = {} :: { Lane },
}

-- Territory frame: origin on the ground, -Z pointing away from the Picnic, +X towards the next sector.
function Layout.frame(def: Types.TerritoryDef): CFrame
	return CFrame.new(def.position) * CFrame.Angles(0, def.facing, 0)
end

-- Foot of a territory's flagpole and its height. The Picnic's flag is the toothpick in the sandwich; a home's stands by
-- the gate, because the middle of a plot fills up with buildings.
function Layout.flag(def: Types.TerritoryDef): (CFrame, number)
	if def.kind == "Picnic" then
		return CFrame.new(Layout.polar(135, 112) + Vector3.new(0, 46, 0)), 46
	elseif def.homeSlot and def.kind == "Home" then
		return Territories.plotCFrame(def.homeSlot) * CFrame.new(-25, 0, -PLOT_HALF - 9), 30
	end
	return Layout.frame(def), if def.kind == "StumpFort" then 44 else 28
end

-- Ground centre of the big mound behind a home's plot, its doorway facing -Z.
function Layout.mound(slot: number): CFrame
	return Territories.plotCFrame(slot) * CFrame.new(0, 0, PLOT_HALF + 46)
end

-- Point in a frame at `degrees` clockwise from -Z.
function Layout.polar(degrees: number, radius: number): Vector3
	local a = math.rad(degrees)
	return Vector3.new(math.sin(a) * radius, 0, -math.cos(a) * radius)
end

do
	local function at(id: string): Vector3
		return Territories.byId[id].position
	end
	local function lane(a: Vector3, b: Vector3, width: number, drawn: boolean)
		table.insert(Layout.lanes, { a = a, b = b, width = width, drawn = drawn })
	end
	for i = 1, Game.MAX_PLAYERS do
		local before = (i - 2) % Game.MAX_PLAYERS + 1
		local plot = Territories.plotCFrame(i)
		lane((plot * CFrame.new(0, 0, -PLOT_HALF)).Position, at("twig_" .. i), 17, true)
		lane(at("twig_" .. i), at("pebble_" .. i), 17, true)
		lane(at("pebble_" .. i), at("stump_" .. i), 17, true)
		lane(at("stump_" .. i), at("picnic"), 17, true)
		for _, side in { i, before } do
			lane(at("twig_" .. i), at("dew_" .. side), 11, true)
			lane(at("pebble_" .. i), at("flower_" .. side), 11, true)
			lane(at("home_" .. i), at("dew_" .. side), 10, false)
			lane(at("stump_" .. i), at("flower_" .. side), 10, false)
		end
		lane(at("flower_" .. i), at("dew_" .. i), 10, false)
		lane(at("flower_" .. i), at("picnic"), 10, false)
	end
	local market = Territories.MARKET.Position
	for _, slot in { 1, Game.MAX_PLAYERS } do
		local gate = (Territories.plotCFrame(slot) * CFrame.new(0, 0, -PLOT_HALF - 44)).Position
		lane(gate, market + (gate - market).Unit * 60, 13, true)
	end
end

local function distanceToSegment(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	return (p - (a + ab * t)).Magnitude
end

function Layout.laneGap(p: Vector3, drawnOnly: boolean): number
	local best = math.huge
	for _, l in Layout.lanes do
		if l.drawn or not drawnOnly then
			best = math.min(best, distanceToSegment(p, l.a, l.b) - l.width / 2)
		end
	end
	return best
end

function Layout.inPlot(p: Vector3, margin: number): boolean
	for slot = 1, Game.MAX_PLAYERS do
		local q = Territories.plotCFrame(slot):PointToObjectSpace(p)
		if math.abs(q.X) < PLOT_HALF + margin and math.abs(q.Z) < PLOT_HALF + margin then
			return true
		end
	end
	return false
end

-- Can a prop of this radius stand here? Solid props also keep off lanes that are only walked, not drawn.
function Layout.clear(p: Vector3, radius: number, solid: boolean): boolean
	if math.max(math.abs(p.X), math.abs(p.Z)) > Layout.YARD - radius then
		return false
	end
	if Layout.inPlot(p, radius + 8) or Layout.laneGap(p, not solid) < radius + 1 then
		return false
	end
	if (p - Territories.MARKET.Position).Magnitude < Layout.MARKET_RADIUS + radius then
		return false
	end
	for sector = 1, Game.MAX_PLAYERS do
		local camp = Layout.polar((sector + Events.outpost.angle - 1) * 60, Events.outpost.distance)
		if (p - camp).Magnitude < Events.outpost.radius + radius then
			return false
		end
	end
	for _, def in Territories.list do
		-- each site dresses the band just outside its own ring
		if
			(p - def.position).Magnitude
			< def.radius * (if def.kind == "Picnic" then 2.1 else 1.5) + radius
		then
			return false
		end
	end
	return true
end

return Layout
