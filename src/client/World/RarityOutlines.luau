--!strict
-- While building, every one of the player's buildings shows its rarity: a glowing tile in the rarity's colour under it,
-- with a pale rim that sets the dark and the grey ones off too, and on those nearest the ghost a bold outline and a tint.
-- Roblox draws only so many highlights at once, so there are never more than MOST; the tiles cover the others.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Game = require(Shared.Config.Game)
local Rarity = require(Shared.Config.Rarity)
local Kit = require(Shared.Models.Kit)
local Layers = require(Shared.Models.World.Layers)
local BuildingView = require(script.Parent.BuildingView)

export type RarityOutlines = {
	-- `except`: one that wears an outline of another kind
	update: (views: { [string]: BuildingView.View }, near: Vector3, except: string?) -> (),
	destroy: () -> (),
}

local MOST = 28
local TINT = 0.62 -- how clear the fill is
local RIM = 0.4 -- studs of rim round the colour
local THICK = 0.1

type Tile = { rim: BasePart, face: BasePart, at: CFrame }

-- Laid under a building; the whole footprint, so that a row of them reads like a chart.
local function lay(parent: Instance, v: BuildingView.View): Tile
	local color = Rarity.color[v.def.rarity]
	local w, d = v.def.size[1] * Game.TILE - 0.1, v.def.size[2] * Game.TILE - 0.1
	local look =
		{ material = Enum.Material.Neon, shadow = false, color = Kit.shade(color, 0.7), name = "Rim" }
	local rim = Kit.block(parent, v.cframe, Vector3.new(w, THICK, d), look)
	-- plain plastic keeps the colour true; glowing it would wash out to white
	look.color, look.name, look.material = color, v.def.rarity, Enum.Material.SmoothPlastic
	local face = Kit.block(parent, v.cframe, Vector3.new(w - 2 * RIM, THICK, d - 2 * RIM), look)
	return { rim = rim, face = face, at = CFrame.identity }
end

return function(parent: Instance, most: number?): RarityOutlines
	local folder = Instance.new("Folder")
	folder.Name = "RarityOutlines"
	folder.Parent = parent
	local pool: { Highlight } = {}
	local ground = Instance.new("Folder")
	ground.Name = "RarityTiles"
	ground.Parent = parent
	local tiles: { [BuildingView.View]: Tile } = {}

	return {
		-- Call as the ghost moves and as models are rebuilt.
		update = function(views, near, except)
			local list: { { view: BuildingView.View, far: number } } = {}
			for v, tile in tiles do
				if views[v.uid] ~= v or v.hidden or not v.model then
					tile.rim:Destroy()
					tile.face:Destroy()
					tiles[v] = nil
				end
			end
			for _, v in views do
				if v.model and not v.hidden then
					local tile = tiles[v]
					if not tile then
						tile = lay(ground, v)
						tiles[v] = tile
					end
					if tile.at ~= v.cframe then
						tile.at = v.cframe
						tile.rim.CFrame = v.cframe * CFrame.new(0, Layers.MARK - THICK / 2, 0)
						tile.face.CFrame = v.cframe * CFrame.new(0, Layers.MARK + Layers.STEP - THICK / 2, 0)
					end
					if v.uid == except then
						continue
					end
					table.insert(list, { view = v, far = (v.cframe.Position - near).Magnitude })
				end
			end
			table.sort(list, function(a, b)
				return a.far < b.far
			end)
			-- a highlight stays on its building while that is still near, or they would all flicker as the order changes
			local wanted: { [Instance]: BuildingView.View } = {}
			for i = 1, math.min(most or MOST, #list) do
				wanted[list[i].view.model :: Model] = list[i].view
			end
			local idle: { Highlight } = {}
			for _, h in pool do
				local on = h.Adornee :: Instance?
				if on and wanted[on] then
					wanted[on] = nil
				else
					table.insert(idle, h)
				end
			end
			for model, v in wanted do
				local h = table.remove(idle)
				if not h then
					local fresh = Instance.new("Highlight")
					fresh.FillTransparency = TINT
					fresh.OutlineTransparency = 0
					fresh.DepthMode = Enum.HighlightDepthMode.Occluded
					fresh.Parent = folder
					table.insert(pool, fresh)
					h = fresh
				end
				local used = h :: Highlight
				local color = Rarity.color[v.def.rarity]
				used.OutlineColor, used.FillColor = color, color
				used.Adornee = model
				used.Enabled = true
			end
			for _, h in idle do
				h.Adornee = nil :: any
				h.Enabled = false
			end
		end,
		destroy = function()
			folder:Destroy()
			ground:Destroy()
		end,
	}
end
