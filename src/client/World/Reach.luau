--!strict
-- How far a building with an aura reaches: a square on the ground with a bright rim, and a frame round every building
-- of the player's that it helps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Production = require(Shared.Logic.Production)
local Kit = require(Shared.Models.Kit)
local Layers = require(Shared.Models.World.Layers)
local BuildingView = require(script.Parent.BuildingView)
type View = BuildingView.View
type Spot = { id: string, x: number, z: number, rot: number }
type Frame = { sides: { BasePart }, glow: Highlight?, at: CFrame? }

export type Reach = {
	-- The building as it stands or would stand, its ground, and the player's buildings with their pictures.
	show: (
		source: Spot,
		at: CFrame,
		buildings: { [string]: Types.Building },
		views: { [string]: View }
	) -> (),
	hide: () -> (),
	destroy: () -> (),
}

local TILE = Game.TILE
local GOLD, DEEP = Kit.rgb(255, 206, 92), Kit.rgb(255, 150, 20)
local RIM, RIM_HIGH = 0.7, 0.9
local EDGE, EDGE_HIGH = 0.45, 1.1 -- the frame round a building in reach
local GLOWS = 20 -- Roblox draws about 31 highlights at once, and others want some

local function bar(parent: Instance, color: Color3, name: string): BasePart
	return Kit.block(
		parent,
		CFrame.identity,
		Vector3.one,
		{ color = color, material = Enum.Material.Neon, shadow = false, name = name }
	)
end

-- Four bars round a w x d rectangle, on its inside.
local function fence(bars: { BasePart }, at: CFrame, w: number, d: number, thick: number, high: number)
	for i, b in bars do
		local side = if i % 2 == 0 then 1 else -1
		if i <= 2 then
			b.Size = Vector3.new(w, high, thick)
			b.CFrame = at * CFrame.new(0, high / 2, side * (d - thick) / 2)
		else
			b.Size = Vector3.new(thick, high, d - 2 * thick)
			b.CFrame = at * CFrame.new(side * (w - thick) / 2, high / 2, 0)
		end
	end
end

local Reach = {}

-- Does this kind of aura do anything for that kind of building?
function Reach.helps(aura: Types.Aura, def: Types.BuildingDef): boolean
	if aura.stat == "mutate" then
		return Buildings.isForager(def) or def.kind == "barracks"
	elseif aura.stat:sub(1, 5) == "unit." then
		return def.kind == "barracks"
	end
	return Buildings.isForager(def)
end

-- `glow`: light the helped buildings up too. Not while others use the highlights.
function Reach.new(parent: Instance, glow: boolean): Reach
	local folder = Instance.new("Folder")
	folder.Name = "Reach"
	folder.Parent = parent
	local floor: BasePart?, rim: { BasePart } = nil, {}
	local frames: { [View]: Frame } = {}
	local glows = 0

	local function drop(v: View)
		local f = frames[v]
		for _, side in f.sides do
			side:Destroy()
		end
		if f.glow then
			f.glow:Destroy()
			glows -= 1
		end
		frames[v] = nil
	end
	local function hide()
		if floor then
			floor:Destroy()
			floor = nil
			for _, b in rim do
				b:Destroy()
			end
			table.clear(rim)
		end
		for v in frames do
			drop(v)
		end
	end

	return {
		show = function(source, at, buildings, views)
			local aura = Buildings.get(source.id).aura
			if not aura then
				hide()
				return
			end
			local side = 2 * aura.radius * TILE
			if not floor then
				floor = Kit.block(folder, at, Vector3.one, {
					color = GOLD,
					material = Enum.Material.Neon,
					transparency = 0.8,
					shadow = false,
					name = "Aura",
				})
				for i = 1, 4 do
					rim[i] = bar(folder, DEEP, "Rim")
				end
			end
			local ground = floor :: BasePart
			local want = at * CFrame.new(0, Layers.AURA - 0.05, 0)
			if ground.CFrame ~= want or ground.Size.X ~= side then
				ground.Size = Vector3.new(side, 0.1, side)
				ground.CFrame = want
				fence(rim, at, side, side, RIM, RIM_HIGH)
			end
			-- as if it stood there finished, whether it does or not
			local standing: any =
				{ id = source.id, x = source.x, z = source.z, rot = source.rot, built = true }
			local inside: { [View]: boolean } = {}
			for uid, v in views do
				local b = buildings[uid]
				if
					b
					and v.model
					and not v.hidden
					and Reach.helps(aura, v.def)
					and Production.inReach(standing, b)
				then
					inside[v] = true
					local f: Frame = frames[v] or { sides = {} }
					if not frames[v] then
						for i = 1, 4 do
							f.sides[i] = bar(folder, GOLD, "InReach")
						end
						if glow and glows < GLOWS then
							glows += 1
							local h = Instance.new("Highlight")
							h.FillColor, h.OutlineColor = GOLD, GOLD
							h.FillTransparency = 0.6
							h.DepthMode = Enum.HighlightDepthMode.Occluded
							h.Parent = folder
							f.glow = h
						end
						frames[v] = f
					end
					if f.at ~= v.cframe then
						f.at = v.cframe
						local size = v.def.size
						fence(f.sides, v.cframe, size[1] * TILE, size[2] * TILE, EDGE, EDGE_HIGH)
					end
					if f.glow and (f.glow.Adornee :: any) ~= v.model then
						f.glow.Adornee = v.model
					end
				end
			end
			for v in frames do
				if not inside[v] then
					drop(v)
				end
			end
		end,
		hide = hide,
		destroy = function()
			hide()
			folder:Destroy()
		end,
	}
end
return Reach
