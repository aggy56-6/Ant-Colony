--!strict
-- The tutorial's own card: one sentence in the colour of the kind of building it is about, and for a question the three
-- kinds as cards to choose from. TutorialController says what to show and where; this only draws and reports presses.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local Art = require(script.Parent.Art)
local Cards = require(script.Parent.Cards)
local Facts = require(script.Parent.Facts)
local Guide = require(script.Parent.Guide)
local Icons = require(script.Parent.Icons)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)
local Rarity = require(Shared.Config.Rarity)
local Buildings = require(Shared.Config.Buildings)

local HEIGHT = 108
local HOLD = 1.1 -- seconds
local TAPS = 3 -- presses that count as a hold, for whoever can't hold
local HELD = "Keep holding!"
local SURE = 3 -- seconds for the second press on Skip
local AWAY = "First go back to your mound!"
local PLACING: { [string]: string } = {
	mouse = "Click a free spot on your land to build it!",
	touch = "Drag it where you like, then tap Place!",
	gamepad = "Look at a free spot on your land and press A!",
}

export type Spot = "low" | "top" | "bottom" -- over the hotbar, under the top buttons, at the very bottom
-- What the player is busy with, which changes the words: the window the step is about, putting the building down, or being
-- somewhere else than home.
export type Situation = "inside" | "placing" | "away"
export type Lesson = {
	root: Frame,
	show: (step: Facts.Step, device: string, situation: Situation?) -> (),
	hide: () -> (),
	place: (Spot, Guide.Box?) -> (), -- where the card goes, and what it must not lie on
	box: () -> Guide.Box,
	shake: () -> (), -- a press that missed
	destroy: () -> (),
}
export type Doings = {
	act: (button: Ui.Button) -> (), -- the card's own button
	answer: (kind: string, right: boolean) -> (),
	skip: () -> (),
}

-- A button that has to be held for a moment while it fills up. `act` runs once.
local function holding(button: Ui.Button, act: () -> ()): (boolean) -> ()
	local on, done, taps = false, false, 0
	local since: number? = nil
	local text = ""
	local fill = Ui.frame({
		Name = "Held",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.white,
		BackgroundTransparency = 0.55,
		ZIndex = 3,
		Parent = button.face,
	}, { Ui.corner(12) })
	local function finish()
		if not done then
			done = true
			fill.Size = UDim2.fromScale(1, 1)
			act()
		end
	end
	local function start()
		if on and not done and not since then
			local mine = os.clock()
			since = mine
			text = button.label.Text
			button.setText(HELD)
			task.spawn(function()
				while since == mine and button.root.Parent do
					local share = math.min(1, (os.clock() - mine) / HOLD)
					fill.Size = UDim2.fromScale(share, 1)
					if share >= 1 then
						finish()
						return
					end
					task.wait()
				end
			end)
		end
	end
	local function stop()
		if since and not done then
			since = nil
			fill.Size = UDim2.fromScale(0, 1)
			button.setText(text)
			taps += 1
			if taps >= TAPS then
				finish()
			else
				button.shake()
			end
		end
	end
	button.root.MouseButton1Down:Connect(start)
	button.root.MouseButton1Up:Connect(stop)
	button.root.MouseLeave:Connect(stop)
	local connections = {
		UserInputService.InputBegan:Connect(function(input: InputObject)
			if input.KeyCode == Enum.KeyCode.ButtonA and GuiService.SelectedObject :: any == button.root then
				start()
			end
		end),
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if
				input.KeyCode == Enum.KeyCode.ButtonA
				or input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				stop() -- also when the finger has slid off
			end
		end),
	}
	button.root.Destroying:Connect(function()
		since = nil
		for _, connection in connections do
			connection:Disconnect()
		end
	end)
	return function(value: boolean)
		on, done, since, taps = value, false, nil, 0
		fill.Size = UDim2.fromScale(0, 1)
	end
end

local Lesson = {}

function Lesson.mount(layer: Frame, doings: Doings): Lesson
	local compact = View.compact
	local width = math.min(if compact then 730 else 800, View.width - 40)
	local ACT = 200
	local FINISH = Vector2.new(430, 100) -- the last button, under the card and all by itself
	local root = Ui.frame({
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(width, HEIGHT),
		Visible = false,
		ZIndex = 3,
		Parent = layer,
	})
	local pop = Instance.new("UIScale")
	pop.Parent = root
	local rim = Ui.stroke(5, Theme.tones.honey.light) :: UIStroke
	local plateColor = Ui.gradient(Theme.tones.honey.lip, Theme.paper, 20)
	local plate = Ui.frame({
		Name = "Plate",
		Active = true, -- a tap on the words is not a tap on the yard
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.white,
		Parent = root,
	}, { Ui.corner(22), rim, plateColor })
	Art.dress(plate, Theme.tones.honey.face, width, HEIGHT, { corner = 22, sign = "•", rim = 0.5 })
	local icon = Ui.frame({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 4),
		Size = UDim2.fromOffset(74, 74),
		ZIndex = 2,
		Parent = plate,
	})
	Motion.bob(icon, 3)
	local words = Ui.fit("", 32, {
		Name = "Words",
		Position = UDim2.fromOffset(98, 16),
		ZIndex = 2,
		Parent = plate,
	}, 3)
	-- what kind of building this is about: "FORAGER  Make goods"
	local tagText = Ui.fit("", 21, {
		Position = UDim2.fromOffset(12, 3),
		Size = UDim2.new(1, -24, 1, -6),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 5,
	}, 2.5)
	local tag = Ui.frame({
		Name = "Tag",
		Position = UDim2.fromOffset(92, -19),
		Size = UDim2.fromOffset(330, 33),
		BackgroundColor3 = Theme.tones.honey.face,
		ZIndex = 4,
		Parent = root,
	}, { Ui.round(), Ui.stroke(3.5), tagText })
	local dots: { Frame } = {}
	local dotRow = Ui.frame({
		Name = "Dots",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -24, 0, 0),
		Size = UDim2.fromOffset(Facts.TUTORIAL_PARTS * 26, 20),
		ZIndex = 4,
		Parent = root,
	}, { Ui.list("x", 7, { HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
	for i = 1, Facts.TUTORIAL_PARTS do
		dots[i] = Ui.frame({
			LayoutOrder = i,
			Size = UDim2.fromOffset(18, 18),
			BackgroundColor3 = Theme.soilDark,
			Parent = dotRow,
		}, { Ui.round(), Ui.stroke(3) })
	end
	-- In the corner, far from everything there is to press; and it asks once more.
	local asked = -math.huge
	local skip = Ui.button("Skip tutorial", "bark", {
		Name = "Skip",
		Position = UDim2.fromOffset(12, View.top + 8),
		Size = UDim2.fromOffset(150, if compact then View.touch else 48),
		TextSize = 22,
		Visible = false,
		ZIndex = 3,
		Parent = layer,
	}, function(button)
		if os.clock() - asked < SURE then
			doings.skip()
			return
		end
		asked = os.clock()
		button.setText("Really skip?")
		button.setTone("berry")
		task.delay(SURE, function()
			if button.root.Parent then
				button.setText("Skip tutorial")
				button.setTone("bark")
			end
		end)
	end)
	local step: Facts.Step? = nil
	local action: Ui.Button
	action = Ui.button("", "leaf", {
		Name = "Action",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 4),
		Size = UDim2.fromOffset(ACT, if compact then View.touch else 64),
		TextSize = 34,
		ZIndex = 3,
		Parent = plate,
	}, function(button)
		if step and not step.hold then
			doings.act(button)
		end
	end)
	local hold = holding(action, function()
		doings.act(action)
	end)
	Guide.mark("action", action.root)

	------------------------------------------------------------ the three kinds, to choose from
	local TALL = if compact then 190 else 214
	local WIDE, GAP = math.floor((width - 32) / 3), 16
	local row = Ui.frame({
		Name = "Kinds",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(width, TALL),
		Visible = false,
		ZIndex = 3,
		Parent = layer,
	}, { Ui.list("x", GAP, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	local function kinds(ask: Facts.Step)
		Ui.clear(row)
		local settled = false
		for i, kind in Facts.kinds do
			local tone = Theme.tones[kind.tone]
			local button: TextButton, body: Frame
			local function press()
				if not ask.answer or settled then
					return
				end
				if kind.id == ask.answer then
					settled = true
					Bridge.sound:Fire("reward")
					Motion.burst(body, Theme.spark, 20)
					Icons.view("yes", {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.4),
						Size = UDim2.fromOffset(96, 96),
						ZIndex = 9,
						Parent = body,
					}, 0.08)
					words.Text = `Yes! {kind.role}.`
				else
					Bridge.sound:Fire("error")
					button:SetAttribute("Shake", os.clock())
					words.Text = kind.wrong[ask.key] or `{kind.role}. Try another one!`
				end
				doings.answer(kind.id, kind.id == ask.answer)
			end
			button, body = Ui.pressable({
				Name = kind.name,
				LayoutOrder = i,
				Size = UDim2.fromOffset(WIDE - 4, TALL),
				Selectable = ask.answer ~= nil,
				Parent = row,
			}, press, "")
			local face = Ui.frame({
				Name = "Face",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.white,
				Parent = body,
			}, {
				Ui.corner(20),
				Ui.stroke(4.5),
				Ui.gloss(tone.light, tone.face, tone.lip),
				Art.rim(20, 4, 0.3) :: any,
			})
			local def = Buildings.get(kind.example)
			Art.stand(Rarity.color[def.rarity], {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 0, TALL - 72),
				Size = UDim2.fromOffset(150, 30),
				ZIndex = 2,
				Parent = face,
			})
			Model3D.building(kind.example, Cards.colonyColor(), {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 0, TALL - 72),
				Size = UDim2.fromOffset(TALL - 70, TALL - 74),
				ZIndex = 3,
				Parent = face,
			})
			Ui.fit(kind.name, 34, {
				Position = UDim2.new(0, 10, 1, -74),
				Size = UDim2.new(1, -20, 0, 36),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 4,
				Parent = face,
			}, 3.5)
			Ui.fit(kind.makes, 26, {
				Position = UDim2.new(0, 10, 1, -39),
				Size = UDim2.new(1, -20, 0, 29),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 4,
				Parent = face,
			}, 3)
			Guide.mark("answer:" .. kind.id, button)
			Motion.arrive(button, Vector2.new(0, TALL + 60), i * 0.08)
		end
	end

	------------------------------------------------------------ where the card is
	local at = View.height + HEIGHT * 2 -- comes in from below
	local aside, goalX = 0, 0 -- pixels to the left of the middle
	local function lie()
		root.Position = UDim2.new(0.5, -aside, 0, at)
	end
	lie()
	local slide = Motion.spring(root, at, 2, 0.85, function(value)
		at = value
		lie()
	end)
	local shift = Motion.spring(root, 0, 2, 0.85, function(value)
		aside = value
		lie()
	end)
	local bump = Motion.spring(root, 1, 3, 0.35, function(value)
		pop.Scale = value
	end)
	local HOTBAR = (if compact then 88 else 96) + 8
	local goal = at
	local showing, said = "", ""
	return {
		root = root,
		show = function(new: Facts.Step, device: string, situation: Situation?)
			local first = showing ~= new.key
			step = new
			local text = (new.on and new.on[device]) or new.text
			if situation == "inside" and new.inside then
				text = new.inside
			elseif situation == "placing" then
				text = PLACING[device]
			elseif situation == "away" then
				text = AWAY
			end
			if first or said ~= text then -- a wrong answer keeps its explanation
				said = text
				words.Text = text
			end
			root.Visible, skip.root.Visible = true, true
			if not first then
				return
			end
			showing = new.key
			local kind = Facts.kind(new.kind)
			local tone = Theme.tones[if kind then kind.tone else "honey"]
			rim.Color = tone.light
			plateColor.Color = ColorSequence.new(tone.lip, Theme.paper)
			tag.Visible = kind ~= nil
			if kind then
				tag.BackgroundColor3 = tone.face
				tagText.Text = `{string.upper(kind.name)}: {string.lower(kind.makes)}`
			end
			Ui.clear(icon)
			Icons.view(new.icon, { Parent = icon }, 0.08, Cards.colonyColor())
			action.root.Visible = new.action ~= nil
			action.setText(new.action or "")
			hold(new.hold == true)
			local own = action.root
			own.AnchorPoint = Vector2.new(if new.hold then 0.5 else 1, 0.5)
			own.Position = if new.hold
				then UDim2.new(0.5, 0, 1, 30 + FINISH.Y / 2)
				else UDim2.new(1, -14, 0.5, 4)
			own.Size = if new.hold
				then UDim2.fromOffset(FINISH.X, FINISH.Y)
				else UDim2.fromOffset(ACT, if compact then View.touch else 64)
			words.Size =
				UDim2.new(1, -98 - 22 - (if new.action and not new.hold then ACT + 14 else 0), 1, -24)
			for i, dot in dots do
				dot.BackgroundColor3 = if i < new.part
					then Theme.tones.leaf.face
					elseif i == new.part then Theme.tones.honey.light
					else Theme.soilDark
			end
			local three = new.answer ~= nil
			row.Visible = three
			if three then
				kinds(new)
			end
			bump.kick(2.4)
		end,
		hide = function()
			root.Visible, row.Visible, skip.root.Visible = false, false, false
			showing = ""
		end,
		place = function(spot: Spot, clear: Guide.Box?)
			local low = View.height - HOTBAR - HEIGHT - 26
			local x = 0
			-- a question stands at the top, so that what it asks about can be seen between it and the answers
			local y = if row.Visible or spot == "top"
				then View.top + 40
				elseif step and step.hold then View.height * 0.46
				elseif spot == "bottom" then View.height - HEIGHT - 10
				else low
			if clear and not row.Visible and spot ~= "bottom" then
				-- beside what it would cover, or over it with room for the arrow; else to the other end
				local left = (View.width - width) / 2
				local mine = { x = left, y = y - 24, w = width, h = HEIGHT + 34 }
				local beside = left + width + 16 - clear.x
				if Guide.overlaps(mine, clear) and beside > 0 and beside <= left - 6 then
					x = beside
				elseif Guide.overlaps(mine, clear) then
					local above = clear.y - HEIGHT - 120
					y = if spot == "low" and above > View.top + 20
						then above
						elseif spot == "low" then View.top + 40
						else low
				end
			end
			if math.abs(x - goalX) > 1 then
				goalX = x
				shift.to(x)
			end
			if math.abs(y - goal) > 1 then
				goal = y
				slide.to(y)
			end
		end,
		box = function(): Guide.Box
			return { x = (View.width - width) / 2 - aside, y = at - 22, w = width, h = HEIGHT + 26 }
		end,
		shake = function()
			bump.kick(3)
		end,
		destroy = function()
			root:Destroy()
			row:Destroy()
			skip.root:Destroy()
		end,
	}
end
return Lesson
