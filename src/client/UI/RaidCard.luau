--!strict
-- "Amberjaw is coming for Dew Well! 0:40": a small see-through card over the hotbar, where tips appear too, with a line
-- under the title and up to two buttons. Also tells a player who beat their base.
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)
local WildBadge = require(script.Parent.WildBadge)

export type Act = { name: string, text: string, tone: string, press: (Ui.Button) -> () }
export type Info = { icon: string, level: number?, title: string, tone: string, acts: { Act } }
export type Card = { root: Frame, line: (string) -> (), leave: () -> () }

local LEAVE = 0.18
local WIDE, BUTTON = 580, 168
local RaidCard = {}

function RaidCard.show(layer: Frame, info: Info, done: () -> ()): Card
	local compact = View.compact
	local press = if compact then View.touch else 50
	local tall = press + 56
	local tone = Theme.tones[info.tone]
	local pop = Instance.new("UIScale")
	local root = Ui.frame({
		Name = "RaidCard",
		AnchorPoint = Vector2.new(0.5, 1),
		-- a little to the right, clear of the row of countdowns
		Position = if compact then UDim2.new(0.5, 90, 1, -112) else UDim2.new(0.5, 200, 1, -122),
		Size = UDim2.fromOffset(WIDE, tall),
	}, { pop })
	local left = 92
	local line = Ui.fit("", 26, {
		Name = "Line",
		Position = UDim2.fromOffset(left, 44),
		Size = UDim2.new(1, -left - #info.acts * (BUTTON + 8) - 14, 0, press),
		TextColor3 = Theme.amber,
		ZIndex = 3,
	}, 2.5)
	local plate = Ui.frame({
		Name = "Plate",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.3,
		Parent = root,
	}, {
		Ui.corner(20),
		Ui.stroke(3, tone.light, 0.1),
		Ui.fit(info.title, 25, {
			Name = "Title",
			Position = UDim2.fromOffset(left, 7),
			Size = UDim2.new(1, -left - 54, 0, 32),
			ZIndex = 3,
		}, 3),
		line,
	})
	local place = {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, left / 2, 0.5, 0),
		Size = UDim2.fromOffset(82, 82),
		ZIndex = 3,
		Parent = plate,
	}
	local icon: GuiObject = if info.level
		then WildBadge.build(info.level, place)
		else Icons.view(info.icon, place, 0.08)
	Motion.add(icon, function(t)
		icon.Rotation = 7 * math.sin(t * 5)
	end)
	for i, act in info.acts do
		Ui.button(act.text, act.tone, {
			Name = act.name,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10 - (#info.acts - i) * (BUTTON + 8), 0, 44),
			Size = UDim2.fromOffset(BUTTON, press),
			TextSize = 25,
			ZIndex = 3,
			Parent = plate,
		}, act.press)
	end
	local reach = if compact then View.touch else 48 -- the area to tap; the mark itself is small, and it ends above the buttons
	local cross = Ui.pressable({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, if compact then 14 else 0, 0, 43 - reach),
		Size = UDim2.fromOffset(reach, reach),
		ZIndex = 4,
		Parent = plate,
	}, done)
	Ui.label("x", 25, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 42),
		TextColor3 = Theme.textDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = cross,
	}, 2)
	local spring = Motion.spring(root, 1, 2.8, 0.5, function(value)
		pop.Scale = math.max(0.02, value)
	end)
	root.Parent = layer
	Motion.arrive(root, Vector2.new(0, 140))
	spring.set(0.6)
	spring.to(1)
	return {
		root = root,
		line = function(text: string)
			if line.Text ~= text then
				line.Text = text
			end
		end,
		leave = function()
			if Motion.still() then
				root:Destroy()
				return
			end
			spring.to(0)
			task.delay(LEAVE, function()
				root:Destroy()
			end)
		end,
	}
end
return RaidCard
