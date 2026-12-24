--!strict
-- The green + beside a Sugar or Amber counter: opens the Honey Pot at the packs of that currency. The part to press is
-- larger than what one sees, and lies over its neighbours instead of pushing them away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Facts = require(script.Parent.Facts)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local Bridge = require(script.Parent.Parent.Bridge)
local State = require(script.Parent.Parent.State)
local Types = require(ReplicatedStorage.Shared.Types)

local Plus = {}

-- Beginners are not asked for money.
function Plus.wanted(me: Types.PlayerState): boolean
	return (tonumber(me.settings.tutorial) or 0) >= Facts.TUTORIAL_DONE
end

function Plus.button(currency: "sugar" | "amber", size: number, hit: Vector2, props: Ui.Props?): Frame
	local holder = Ui.frame({ Name = "Plus", Size = UDim2.fromOffset(size, size) })
	local button, body = Ui.pressable({
		Name = `Buy {currency}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(hit.X, hit.Y),
		ZIndex = 5,
		Parent = holder,
	}, function()
		Bridge.open:Fire("premium", currency)
	end)
	Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Theme.tones.leaf.face,
		Parent = body,
	}, {
		Ui.corner(size * 0.3),
		Ui.stroke(3),
		Ui.label("+", size * 0.88, {
			Size = UDim2.fromScale(1, 0.94),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 2.5),
	})
	button.Visible = Plus.wanted(State.me)
	Ui.apply(holder, props)
	return holder
end
return Plus
