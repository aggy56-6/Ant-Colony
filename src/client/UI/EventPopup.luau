--!strict
-- "The Old Mantis is here!": the big card in the middle of the screen when something begins for the whole yard. A picture,
-- a name, one line on what it does for the player, the time left, and a button when there is somewhere to go. Only the
-- card itself takes presses, so everything beside it goes on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Units = require(Shared.Config.Units)
local Ants = require(Shared.Models.Ants)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Info = {
	title: string,
	text: string,
	band: string, -- the word on the ribbon
	icon: string,
	unit: string?, -- a boss: its own figure instead of the icon
	tone: string,
	act: { text: string, press: (Ui.Button) -> () }?,
}
export type Popup = { line: (string) -> (), leave: () -> () }

local LEAVE = 0.18
local BOSS = Color3.fromRGB(196, 66, 52)
local EventPopup = {}

local function picture(info: Info, props: Ui.Props): Frame
	local unit = info.unit
	if not unit then
		return Icons.view(info.icon, props, 0.08)
	end
	return Model3D.lazy(`unit:{unit}:{BOSS:ToHex()}`, function()
		return Ants.build(Ants.keyFor(Units.byId[unit]), BOSS, 1, 3).model
	end, { outline = 0.05, flat = View.compact }, props)
end

function EventPopup.show(layer: Frame, info: Info, done: () -> ()): Popup
	local compact = View.compact
	local wide, tall = math.min(700, View.width - 40), if compact then 262 else 250
	local side = 212 -- the picture's share
	local tone = Theme.tones[info.tone]
	local pop = Instance.new("UIScale")
	local root = Ui.frame({
		Name = "EventPopup",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.47),
		Size = UDim2.fromOffset(wide, tall),
	}, { pop })
	local act = info.act
	local foot = View.touch + 14 -- room for the button and the time
	local line = Ui.fit("", 26, {
		Name = "Line",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, side + 10, 1, -14),
		Size = UDim2.new(1, -side - 24 - (if act then 224 else 0), 0, View.touch - 8),
		TextColor3 = Theme.amber,
		ZIndex = 4,
	}, 3)
	local plate = Ui.frame({
		Name = "Plate",
		Active = true, -- a tap on the card is not a tap on the yard
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.white,
		Parent = root,
	}, {
		Ui.corner(26),
		Ui.stroke(5.5),
		Ui.gloss(tone.light, tone.face, tone.lip),
		Ui.title(info.title, 46, "silver", {
			Name = "Title",
			Position = UDim2.fromOffset(side + 10, 22),
			Size = UDim2.new(1, -side - 10 - View.touch, 0, 58),
			ZIndex = 4,
		}, 4),
		Ui.fit(info.text, 30, {
			Name = "Text",
			Position = UDim2.fromOffset(side + 10, 82),
			Size = UDim2.new(1, -side - 28, 1, -86 - foot),
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 4,
		}, 3),
		line,
	})
	Art.dress(
		plate,
		tone.face,
		wide,
		tall,
		{ corner = 26, sign = "•", rim = 0.4, light = Vector2.new(0.17, 0.5) }
	)
	Motion.halo(plate, side * 1.1, tone.light, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, side / 2 + 4, 0.5, 0),
		ZIndex = 2,
	})
	local figure = picture(info, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, side / 2 + 4, 0.5, -4),
		Size = UDim2.fromOffset(side + 14, side + 14), -- looks out over the edge
		ZIndex = 3,
		Parent = plate,
	})
	Motion.bob(figure, 5)
	Art.ribbon(info.band, info.tone, 230, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Parent = plate,
	})
	if act then
		local go = act
		Ui.button(go.text, "leaf", {
			Name = "Go",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -16, 1, -16),
			Size = UDim2.fromOffset(210, View.touch),
			TextSize = 31,
			ZIndex = 5,
			Parent = plate,
		}, function(button)
			go.press(button)
		end)
	end
	local _, mark = Ui.pressable({
		Name = "Close",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.fromOffset(View.touch, View.touch),
		ZIndex = 6,
		Parent = plate,
	}, done)
	Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(52, 52),
		BackgroundColor3 = Theme.tones.berry.face,
		Parent = mark,
	}, {
		Ui.round(),
		Ui.stroke(4),
		Ui.label("X", 30, {
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 3),
	})
	root.Parent = layer
	local spring = Motion.spring(root, 1, 2.6, 0.42, function(value)
		pop.Scale = math.max(0.02, value)
	end)
	Motion.arrive(root, Vector2.new(0, -90))
	spring.set(0.4)
	spring.to(1)
	Motion.burst(plate, tone.light, 24)
	local gone = false
	return {
		line = function(text: string)
			if line.Text ~= text then
				line.Text = text
			end
		end,
		leave = function()
			if gone then
				return
			end
			gone = true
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
return EventPopup
