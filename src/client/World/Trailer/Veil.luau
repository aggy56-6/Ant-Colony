--!strict
-- Crumbs, dirt, dust or cloth thrown over the lens: a take ends behind it and the next one begins behind it, so the cut
-- between them is never seen. Follows the camera wherever it goes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Kit = require(ReplicatedStorage.Shared.Models.Kit)
local Trove = require(ReplicatedStorage.Shared.Util.Trove)

export type Kind = "crumb" | "dirt" | "dust" | "cloth"

local rgb = Kit.rgb
local COLORS: { [string]: { Color3 } } = {
	crumb = { rgb(236, 178, 92), rgb(246, 200, 120), rgb(222, 158, 74) },
	dirt = { rgb(112, 74, 48), rgb(134, 92, 60), rgb(92, 60, 40) },
	dust = { rgb(196, 170, 134), rgb(214, 190, 154), rgb(180, 152, 116) },
}
local WIDE, TALL = 11, 7 -- clods across and up
local GAP = 2.1 -- studs between them
local FAR = 5 -- studs before the lens
local SIZE = 3.9 -- overlapping, so that nothing shows between them
local THROW = 0.45 -- of the way over: how much later the last one starts

local Veil = {}

-- Returns what lays them out: `share` 0 = out of sight, 1 = the whole picture is covered; `rising` = on their way in.
function Veil.new(trove: Trove.Trove, kind: Kind, colony: Color3): (number, boolean) -> ()
	local folder = trove:add(Instance.new("Folder"))
	folder.Name = "Veil"
	local colors = COLORS[kind] or { colony, Kit.shade(colony, 0.12), Kit.shade(colony, -0.1) }
	local rng = Kit.random("veil_" .. kind)
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	local homes: { { at: Vector3, late: number, turn: number } } = {}
	for x = 1, WIDE do
		for y = 1, TALL do
			local look = { color = colors[rng:NextInteger(1, #colors)], shadow = false }
			local size = SIZE * rng:NextNumber(0.95, 1.15)
			local cf = CFrame.new(0, 9000, 0)
			table.insert(
				parts,
				if kind == "cloth"
					then Kit.block(folder, cf, Vector3.new(size, size, 0.4), look)
					else Kit.ball(folder, cf, size, look)
			)
			table.insert(homes, {
				at = Vector3.new(
					(x - (WIDE + 1) / 2) * GAP,
					(y - (TALL + 1) / 2) * GAP,
					-FAR - rng:NextNumber(0, 0.8)
				),
				-- cloth sweeps across; dirt comes from below
				late = if kind == "cloth" then x / WIDE else y / TALL * 0.7 + rng:NextNumber(0, 0.3),
				turn = rng:NextNumber(-2, 2),
			})
		end
	end
	folder.Parent = Workspace
	return function(share, rising)
		local lens = (Workspace.CurrentCamera :: Camera).CFrame
		for i, home in homes do
			local k = math.clamp((share - (home.late * THROW)) / (1 - THROW), 0, 1)
			local away = (1 - k) * (1 - k)
			local off = if kind == "cloth"
				then Vector3.new(if rising then -30 else 30, 0, 0)
				else Vector3.new(home.at.X * 0.8, if rising then -16 else -14, if rising then -4 else -8)
			frames[i] = if share <= 0
				then CFrame.new(0, 9000, 0)
				else lens * CFrame.new(home.at + off * away) * CFrame.Angles(0, 0, home.turn * away)
		end
		Workspace:BulkMoveTo(parts :: { any }, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end
return Veil
