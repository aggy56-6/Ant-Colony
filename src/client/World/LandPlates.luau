--!strict
-- Glowing plates with price tags over the land chunks a player could buy next.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Game = require(Shared.Config.Game)
local Grid = require(Shared.Logic.Grid)
local Kit = require(Shared.Models.Kit)
local Format = require(Shared.Util.Format)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)

export type LandPlates = {
	refresh: (land: { [string]: boolean }, price: number, sugar: number) -> (),
	hover: (string?) -> (),
	destroy: () -> (),
}

local CHUNK = Game.CHUNK_TILES * Game.TILE
local YES, NO = Kit.rgb(96, 224, 62), Kit.rgb(236, 170, 70)

return function(plot: CFrame, parent: Instance): LandPlates
	local folder: Folder = Instance.new("Folder")
	folder.Name = "LandPlates"
	folder.Parent = parent
	local playerGui = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local tags: { BillboardGui } = {} -- directly in PlayerGui: a folder there would be emptied on respawn
	local plates: { [string]: BasePart } = {}
	local hovered: string? = nil
	local function clearTags()
		for _, tag in tags do
			tag:Destroy()
		end
		table.clear(tags)
	end

	return {
		refresh = function(land, price, sugar)
			folder:ClearAllChildren()
			clearTags()
			plates = {}
			for cx = 0, Grid.CHUNKS - 1 do
				for cz = 0, Grid.CHUNKS - 1 do
					if Grid.canBuyChunk(land, cx, cz) then
						local plate = Kit.block(
							folder,
							plot
								* CFrame.new(
									(cx + 0.5) * CHUNK - Grid.HALF,
									0.5,
									(cz + 0.5) * CHUNK - Grid.HALF
								),
							Vector3.new(CHUNK - 1.6, 0.5, CHUNK - 1.6),
							{
								color = if sugar >= price then YES else NO,
								transparency = 0.5,
								shadow = false,
							}
						)
						plates[`{cx},{cz}`] = plate
						local tag = Instance.new("BillboardGui")
						tag.Name = "LandTag"
						tag.Adornee = plate
						tag.Size = UDim2.fromScale(17, 3.6)
						tag.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
						tag.AlwaysOnTop = true
						tag.LightInfluence = 0
						tag.MaxDistance = 700
						tag.ResetOnSpawn = false
						Ui.fit("Buy " .. Format.short(price), 80, {
							Size = UDim2.fromScale(1, 1),
							TextXAlignment = Enum.TextXAlignment.Center,
							TextColor3 = if sugar >= price then Theme.sugar else Theme.amber,
							Parent = tag,
						}, 3)
						tag.Parent = playerGui
						table.insert(tags, tag)
					end
				end
			end
			hovered = nil
		end,
		hover = function(key)
			if key ~= hovered then
				if hovered and plates[hovered] then
					plates[hovered].Transparency = 0.5
				end
				hovered = key
				if key and plates[key] then
					plates[key].Transparency = 0.25
				end
			end
		end,
		destroy = function()
			folder:Destroy()
			clearTags()
		end,
	}
end
