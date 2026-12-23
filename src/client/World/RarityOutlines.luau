--!strict
-- While building: a thin outline in its rarity's colour around each of the player's buildings nearest the ghost.
-- Roblox draws only so many highlights at once, so there are never more than MOST.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rarity = require(ReplicatedStorage.Shared.Config.Rarity)
local BuildingView = require(script.Parent.BuildingView)

export type RarityOutlines = {
	update: (views: { [string]: BuildingView.View }, near: Vector3) -> (),
	destroy: () -> (),
}

local MOST = 28
local FAINT = 0.35

return function(parent: Instance): RarityOutlines
	local folder = Instance.new("Folder")
	folder.Name = "RarityOutlines"
	folder.Parent = parent
	local pool: { Highlight } = {}

	return {
		-- Call as the ghost moves and as models are rebuilt.
		update = function(views, near)
			local list: { { view: BuildingView.View, far: number } } = {}
			for _, v in views do
				if v.model and not v.hidden then
					table.insert(list, { view = v, far = (v.cframe.Position - near).Magnitude })
				end
			end
			table.sort(list, function(a, b)
				return a.far < b.far
			end)
			-- a highlight stays on its building while that is still near, or they would all flicker as the order changes
			local wanted: { [Instance]: BuildingView.View } = {}
			for i = 1, math.min(MOST, #list) do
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
					fresh.FillTransparency = 1
					fresh.OutlineTransparency = FAINT
					fresh.DepthMode = Enum.HighlightDepthMode.Occluded
					fresh.Parent = folder
					table.insert(pool, fresh)
					h = fresh
				end
				local used = h :: Highlight
				used.OutlineColor = Rarity.color[v.def.rarity]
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
		end,
	}
end
