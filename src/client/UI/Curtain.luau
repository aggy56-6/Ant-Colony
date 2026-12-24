--!strict
-- The dark sheet with the name of a game that hides how the yard makes way for its stage, and the way back.
local Players = game:GetService("Players")
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

export type Curtain = {
	set: (closed: boolean) -> (), -- yields until it is closed or open
	destroy: () -> (),
}
local FADE = 0.28
local Curtain = {}

function Curtain.new(title: string): Curtain
	local gui = Instance.new("ScreenGui")
	gui.Name = "Curtain"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 40
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local name = Ui.title(title, 64, "gold", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.8, 0.14),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTransparency = 1,
	}, 4)
	local rim = name:FindFirstChildWhichIsA("UIStroke") :: any
	rim.Transparency = 1
	local sheet = Ui.frame({
		Name = "Sheet",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 1,
		Active = true,
		Visible = false,
		Parent = gui,
	}, { name })
	return {
		set = function(closed)
			sheet.Visible = true
			local to = if closed then 0 else 1
			Ui.tween(sheet, FADE, { BackgroundTransparency = to })
			Ui.tween(name, FADE, { TextTransparency = to })
			Ui.tween(rim, FADE, { Transparency = to })
			task.wait(FADE)
			sheet.Visible = closed
		end,
		destroy = function()
			gui:Destroy()
		end,
	}
end
return Curtain
