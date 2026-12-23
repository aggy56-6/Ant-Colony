--!strict
-- The sign over the moth's pad: how long the Night Market stays, or when it is back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Client = script.Parent.Parent.Parent
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Icons = require(Client.UI.Icons)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)

export type NightSign = {
	-- `distance`: studs from the camera; `seconds`: until the market opens or closes
	update: (distance: number, open: boolean, seconds: number) -> (),
}
local REACH = 220
local LAST_CALL = 60 -- seconds
local WARNING = Color3.fromRGB(255, 176, 60)
local AWAY = Color3.fromRGB(214, 202, 232)

local NightSign = {}

-- Everything is in shares of the parent, so the sign shrinks with distance like the stall under it.
function NightSign.draw(parent: Instance): (open: boolean, seconds: number) -> ()
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.24, 0)
	local tone = Theme.tones.plum
	local night = Ui.gradient(tone.light, tone.face)
	local plate = Ui.frame({
		Name = "Plate",
		Position = UDim2.fromScale(0.02, 0.04),
		Size = UDim2.fromScale(0.96, 0.92),
		BackgroundColor3 = Theme.white,
		Parent = parent,
	}, {
		corner :: any,
		Ui.stroke(4),
		night,
		Icons.view("night", {
			Position = UDim2.fromScale(0.03, 0.12),
			Size = UDim2.fromScale(0.24, 0.76),
		}, 0.1),
		Ui.fit("Night Market", 80, {
			Name = "Title",
			Position = UDim2.fromScale(0.28, 0.07),
			Size = UDim2.fromScale(0.68, 0.42),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 3),
	})
	local well = Instance.new("UICorner")
	well.CornerRadius = UDim.new(0.4, 0)
	local time = Ui.fit("", 70, {
		Name = "Time",
		Position = UDim2.fromScale(0.05, 0.06),
		Size = UDim2.fromScale(0.9, 0.88),
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 2.5)
	Ui.frame({
		Position = UDim2.fromScale(0.3, 0.52),
		Size = UDim2.fromScale(0.64, 0.38),
		BackgroundColor3 = Theme.soilDark,
		BackgroundTransparency = 0.25,
		Parent = plate,
	}, { well :: any, time })
	return function(open, seconds)
		local text = `{if open then "Leaves in" else "Back in"} {Format.time(seconds)}`
		if time.Text == text then
			return
		end
		time.Text = text
		time.TextColor3 = if not open then AWAY elseif seconds <= LAST_CALL then WARNING else Theme.white
		plate.BackgroundColor3 = if open then Theme.white else Color3.fromRGB(150, 142, 164) -- dims the gradient
	end
end

function NightSign.new(at: Vector3): NightSign
	local anchor = Instance.new("Part")
	anchor.Name = "NightMarketAnchor"
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Position = at
	anchor.Parent = Workspace.CurrentCamera -- local, and never streamed
	local gui = Instance.new("BillboardGui")
	gui.Name = "NightMarketSign"
	gui.Adornee = anchor
	gui.Size = UDim2.fromScale(24, 8)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = REACH
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local write = NightSign.draw(gui)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui") -- not in a folder, which a respawn would empty
	return {
		update = function(distance, open, seconds)
			local near = distance < REACH
			if gui.Enabled ~= near then
				gui.Enabled = near
			end
			if near then
				write(open, seconds)
			end
		end,
	}
end
return NightSign
