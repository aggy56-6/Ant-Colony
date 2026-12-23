--!strict
-- A tip: a small see-through card over the hotbar with a picture that shows what to press. It takes no space from
-- anything, a tap puts it away, and it cheers when the player does what it says.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Tips = require(ReplicatedStorage.Shared.Config.Tips)
local Bridge = require(script.Parent.Parent.Bridge)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local PRESS = 1.8 -- seconds from one press in the picture to the next
local DOWN = 0.28 -- of them held down
local LIP = 5
local LEAVE = 0.18

local TipCard = {}

-- What to press, as a square picture: a key cap where there is a key, otherwise what it is about. `lively` pushes the
-- key down now and then, or taps the picture with a fingertip.
function TipCard.picture(
	tip: Tips.Tip,
	kind: Tips.Kind,
	size: number,
	lively: boolean,
	props: Ui.Props?
): Frame
	local holder = Ui.frame({ Name = "Picture", Size = UDim2.fromOffset(size, size) })
	Ui.apply(holder, props)
	local name = if tip.keys then (tip.keys :: any)[kind] else nil
	local move: (number) -> () -- 0 = up, 1 = pressed
	if name then
		local tall = size - 12
		local cap = Ui.frame({
			Name = "Cap",
			Size = UDim2.new(1, 0, 0, tall),
			BackgroundColor3 = Theme.white,
			ZIndex = 2,
		}, {
			Ui.corner(12),
			Ui.gradient(Theme.white, Color3.fromRGB(214, 206, 222)),
			Ui.fit(name, size * 0.5, {
				Position = UDim2.fromOffset(4, 3),
				Size = UDim2.new(1, -8, 1, -6),
				TextColor3 = Theme.ink,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 3,
			}),
		})
		Ui.frame({
			Name = "Key",
			Position = UDim2.fromOffset(0, 4),
			Size = UDim2.new(1, 0, 0, tall + LIP),
			BackgroundColor3 = Color3.fromRGB(138, 126, 150),
			Parent = holder,
		}, { Ui.corner(12), Ui.stroke(3), cap })
		move = function(down)
			cap.Position = UDim2.fromOffset(0, down * LIP)
		end
	else
		local icon = Icons.view(tip.icon, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Parent = holder,
		}, 0.08)
		if not lively then
			return holder
		end
		local fingertip = Ui.frame({
			Name = "Fingertip",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Theme.white,
			BackgroundTransparency = 0.15,
			ZIndex = 5,
			Parent = holder,
		}, { Ui.round(), Ui.stroke(2.5) })
		move = function(down)
			local far = 1 - down
			local wide = size * (0.3 + 0.1 * far)
			fingertip.Position = UDim2.fromScale(0.66 + 0.22 * far, 0.7 + 0.24 * far)
			fingertip.Size = UDim2.fromOffset(wide, wide)
			local squeeze = 1 - 0.12 * down
			icon.Size = UDim2.fromScale(squeeze, squeeze)
		end
	end
	if not lively or Motion.still() then
		move(0)
	else
		Motion.add(holder, function(t)
			local at = t % PRESS
			-- quickly down, a moment there, quickly up
			move(math.clamp(math.min(at, DOWN + 0.2 - at) / 0.1, 0, 1))
		end)
	end
	return holder
end

export type Card = {
	root: TextButton,
	cheer: () -> (), -- the player did it
	leave: () -> (),
}
function TipCard.show(layer: Frame, tip: Tips.Tip, kind: Tips.Kind, dismissed: () -> ()): Card
	local compact = View.compact
	local tall = if compact then View.touch + 4 else 68
	local wide = if compact then 500 else 470
	local tone = Theme.tones.honey
	local pop = Instance.new("UIScale")
	local root, body = Ui.pressable({
		Name = "Tip",
		AnchorPoint = Vector2.new(0.5, 1),
		-- where the tutorial's card used to be
		Position = UDim2.new(0.5, 0, 1, if compact then -114 else -122),
		Size = UDim2.fromOffset(wide, tall),
		Selectable = false,
	}, dismissed)
	pop.Parent = root
	local size = tall - 16
	local rim = Ui.stroke(3, tone.light, 0.15) :: UIStroke
	local text = Ui.fit((tip.text :: any)[kind], 24, {
		Name = "Words",
		Position = UDim2.fromOffset(size + 26, 7),
		Size = UDim2.new(1, -size - 72, 1, -14),
		TextWrapped = true,
		ZIndex = 3,
	}, 2.5)
	local cross = Ui.label("x", 24, {
		Name = "Cross",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, -2),
		Size = UDim2.fromOffset(24, 30),
		TextColor3 = Theme.textDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	}, 2)
	local picture = TipCard.picture(tip, kind, size, true, { Position = UDim2.fromOffset(12, 8), ZIndex = 3 })
	local plate = Ui.frame({
		Name = "Plate",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.32,
		Parent = body,
	}, { Ui.corner(20), rim, picture, text, cross })
	local badge = Ui.pill("Tip", 18, tone.lip, {
		Name = "Badge",
		Position = UDim2.fromOffset(size + 24, -16),
		ZIndex = 4,
		Parent = body,
	})
	badge.Size = UDim2.fromOffset(0, 25)
	root.Parent = layer
	Motion.arrive(root, Vector2.new(0, 120))
	local spring = Motion.spring(root, 1, 2.8, 0.5, function(value)
		pop.Scale = math.max(0.02, value)
	end)
	spring.set(0.6)
	spring.to(1)
	Bridge.sound:Fire("notify")

	local gone = false
	local function leave()
		if gone then
			return
		end
		gone = true
		root.Interactable = false
		if Motion.still() then
			root:Destroy()
			return
		end
		spring.to(0)
		task.delay(LEAVE, function()
			root:Destroy()
		end)
	end
	return {
		root = root,
		leave = leave,
		cheer = function()
			if gone then
				return
			end
			picture:Destroy()
			cross.Visible = false
			Icons.view("yes", {
				Position = UDim2.fromOffset(12, 8),
				Size = UDim2.fromOffset(size, size),
				ZIndex = 3,
				Parent = plate,
			}, 0.08)
			text.Text = "You got it!"
			text.TextColor3 = Theme.good
			rim.Color = Theme.good
			spring.kick(3)
			Motion.burst(plate, Theme.spark, 20)
			Bridge.sound:Fire("reward")
		end,
	}
end
return TipCard
