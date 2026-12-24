--!strict
-- A friendly suggestion: the pass as a picture, what it would have done for the player just now, a button that leads to
-- it in the shop and a plain X. It lies where the tips do and takes no space from anything.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local Bridge = require(script.Parent.Parent.Bridge)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Passes = require(script.Parent.Passes)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local LEAVE = 0.18
local BUTTON = 150

local PassCard = {}

-- Returns what takes it away again.
function PassCard.show(layer: Frame, pass: Shop.Pass, text: string, see: () -> (), refuse: () -> ()): () -> ()
	local compact = View.compact
	local tall = if compact then View.touch + 34 else 104
	local wide = if compact then 680 else 640
	local side = if compact then View.touch else 44
	local tone = Theme.tones.leaf
	local pop: any = Instance.new("UIScale")
	local rim = Ui.stroke(3.5, tone.light) :: UIStroke
	local words = tall + 6
	local root = Ui.frame({
		Name = "Offer",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if compact then -114 else -122), -- over the hotbar
		Size = UDim2.fromOffset(wide, tall),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.12,
		Parent = layer,
	}, {
		pop,
		Ui.corner(20),
		rim,
		Icons.view(Passes.icon[pass.key] or "gift", {
			Position = UDim2.fromOffset(10, 4),
			Size = UDim2.fromOffset(tall - 14, tall - 8),
			ZIndex = 3,
		}, 0.08) :: GuiObject,
		Ui.fit(pass.name, 32, {
			Name = "Title",
			Position = UDim2.fromOffset(words, 8),
			Size = UDim2.new(1, -words - BUTTON - side - 26, 0, 34),
			TextColor3 = Theme.sugar,
			ZIndex = 3,
		}, 3),
		Ui.fit(text, 22, {
			Name = "Words",
			Position = UDim2.fromOffset(words, 42),
			Size = UDim2.new(1, -words - BUTTON - side - 26, 1, -50),
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			ZIndex = 3,
		}, 2.5),
	})
	Ui.floor(root)
	Ui.button("Have a look", "leaf", {
		Name = "See",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -side - 14, 0.5, 0),
		Size = UDim2.fromOffset(BUTTON, View.touch),
		TextSize = 24,
		ZIndex = 4,
		Parent = root,
	}, see)
	Ui.button("X", "stone", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(side, side),
		TextSize = 26,
		ZIndex = 4,
		Parent = root,
	}, refuse)
	Motion.arrive(root, Vector2.new(0, 120))
	local spring = Motion.spring(root, 1, 2.8, 0.5, function(value)
		pop.Scale = math.max(0.02, value)
	end)
	spring.set(0.6)
	spring.to(1)
	Bridge.sound:Fire("notify")
	local gone = false
	return function()
		if gone then
			return
		end
		gone = true
		spring.to(0)
		task.delay(if Motion.still() then 0 else LEAVE, function()
			root:Destroy()
		end)
	end
end
return PassCard
