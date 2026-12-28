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
	band: string, -- the word over the name
	icon: string,
	unit: string?, -- a boss or a rival: its own figure instead of the icon
	color: Color3?, -- of that figure; red if left out
	tone: string,
	act: { text: string, press: (Ui.Button) -> () }?,
}
export type Popup = { line: (string) -> (), leave: () -> () }

local LEAVE = 0.18
local INKS = {
	leaf = "Uncommon",
	honey = "Legendary",
	berry = "Rebirth",
	dew = "Rare",
	plum = "Epic",
	bark = "Plain",
	stone = "Secret",
} :: { [string]: string }
local BOSS = Color3.fromRGB(196, 66, 52)
local EventPopup = {}

local function picture(info: Info, props: Ui.Props): Frame
	local unit = info.unit
	if not unit then
		return Icons.view(info.icon, props, 0.08)
	end
	local color = info.color or BOSS
	return Model3D.lazy(`unit:{unit}:{color:ToHex()}`, function()
		return Ants.build(Ants.keyFor(Units.byId[unit]), color, 1, 3).model
	end, { outline = 0.05, flat = View.compact }, props)
end

function EventPopup.show(layer: Frame, info: Info, done: () -> ()): Popup
	local compact = View.compact
	local wide, tall = math.min(700, View.width - 40), if compact then 262 else 250
	local EDGE = 18
	local side = 206 -- the picture's share
	local left = EDGE + side + 18
	local pop = Instance.new("UIScale")
	local root = Ui.frame({
		Name = "EventPopup",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.47),
		Size = UDim2.fromOffset(wide, tall),
	}, { pop })
	local act = info.act
	local foot = View.touch + 14 -- room for the button and the time
	local inks = INKS[info.tone] or "Legendary"
	local label = Art.label(inks, { Name = "Plate", Size = UDim2.fromScale(1, 1), Parent = root })
	local plate = label.root
	plate.Active = true -- a tap on the card is not a tap on the yard
	local function word(name: string, text: string, size: number, color: Color3, props: Ui.Props): TextLabel
		props.Name, props.TextColor3, props.ZIndex, props.Parent = name, color, 4, plate
		return Ui.fit(text, size, props)
	end
	local line = word("Line", "", 25, Theme.labelRed, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, left, 1, -EDGE),
		Size = UDim2.new(1, -left - EDGE - (if act then 212 else 0), 0, View.touch - 8),
	})
	word("Band", info.band, 21, Theme.labelRed, {
		Position = UDim2.fromOffset(left, EDGE + 1),
		Size = UDim2.new(1, -left - View.touch, 0, 25),
	})
	word("Title", info.title, 42, label.ink, {
		Position = UDim2.fromOffset(left, EDGE + 26),
		Size = UDim2.new(1, -left - EDGE - 14, 0, 48),
	})
	Art.rule(label.ink, {
		Position = UDim2.fromOffset(left, EDGE + 78),
		Size = UDim2.new(1, -left - EDGE, 0, 2),
		Parent = plate,
	})
	word("Text", info.text, 27, Theme.ink, {
		Position = UDim2.fromOffset(left, EDGE + 82),
		Size = UDim2.new(1, -left - EDGE, 1, -EDGE - 90 - foot),
		TextYAlignment = Enum.TextYAlignment.Center,
	})
	Art.print(inks, side, tall - EDGE * 2, 44, {
		Position = UDim2.fromOffset(EDGE, EDGE),
		ZIndex = 2,
		Parent = plate,
	})
	Motion.bob(
		picture(info, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, EDGE + side / 2, 0.5, -10),
			Size = UDim2.fromOffset(side, side),
			ZIndex = 3,
			Parent = plate,
		}),
		4
	)
	if act then
		local go = act
		Ui.button(go.text, inks, {
			Name = "Go",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -EDGE, 1, -EDGE),
			Size = UDim2.fromOffset(200, View.touch),
			TextSize = 29,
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
		Parent = mark,
	}, {
		Ui.slab(Theme.buttons.berry.face, 5) :: GuiObject,
		Ui.label("X", 30, {
			Size = UDim2.fromScale(1, 1),
			TextColor3 = Theme.light,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
	})
	root.Parent = layer
	local spring = Motion.spring(root, 1, 2.6, 0.42, function(value)
		pop.Scale = math.max(0.02, value)
	end)
	Motion.arrive(root, Vector2.new(0, -90))
	spring.set(0.4)
	spring.to(1)
	Motion.burst(plate, Theme.spark)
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
