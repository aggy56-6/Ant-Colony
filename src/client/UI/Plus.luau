--!strict
-- The green + beside a Sugar or Amber counter: opens the Honey Pot at the packs of that currency. The part to press is
-- larger than what one sees, and lies over its neighbours instead of pushing them away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Facts = require(script.Parent.Facts)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local Bridge = require(script.Parent.Parent.Bridge)
local Types = require(ReplicatedStorage.Shared.Types)

local Plus = {}

-- Beginners are not asked for money.
function Plus.wanted(me: Types.PlayerState): boolean
	return (tonumber(me.settings.tutorial) or 0) >= Facts.TUTORIAL_DONE
end

-- `hit` is the area to press, `size` what one sees in its middle.
function Plus.button(currency: "sugar" | "amber", size: number, hit: Vector2, props: Ui.Props?): TextButton
	local button, body = Ui.pressable({
		Name = "Plus",
		Size = UDim2.fromOffset(hit.X, hit.Y),
		ZIndex = 5,
	}, function()
		Bridge.open:Fire("premium", currency)
	end)
	Ui.apply(body, {
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Theme.tones.leaf.face,
		BackgroundTransparency = 0,
		Parent = button,
	}, {
		Ui.corner(size * 0.3),
		Ui.stroke(3),
		Ui.label("+", size * 0.88, {
			Size = UDim2.fromScale(1, 0.94),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 2.5),
	})
	Ui.apply(button, props)
	return button
end
return Plus
