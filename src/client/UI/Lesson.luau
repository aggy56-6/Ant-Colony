--!strict
-- The card of the tutorial and the walkthroughs: one sentence in the colour of the kind of building it is about, and for a question the three
-- kinds as cards to choose from. Escort says what to show and where; this only draws and reports presses.
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local Art = require(script.Parent.Art)
local Cards = require(script.Parent.Cards)
local Facts = require(script.Parent.Facts)
local Guide = require(script.Parent.Guide)
local HudParts = require(script.Parent.HudParts)
local Icons = require(script.Parent.Icons)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local Clock = require(game:GetService("ReplicatedStorage").Shared.Util.Clock)
local Buildings = require(game:GetService("ReplicatedStorage").Shared.Config.Buildings)

local HEIGHT = 124
local HOLD = 1.1 -- seconds
local TAPS = 3 -- presses that count as a hold, for whoever can't hold
local HELD = "Keep holding!"
local SURE = 3 -- seconds for the second press on Skip
local AWAY = "First go home!"
local MORE = " It is under More." -- for a button that is not there until that is open
local PLACING: { [string]: string } = {
	mouse = "Click on a free green spot!",
	touch = "Drag it to a green spot. Then tap Place!",
	gamepad = "Look at a free spot. Then press A!",
}
local STALL: { [string]: string } = {
	mouse = "Press E to talk to the shopkeeper!",
	touch = "Tap the shopkeeper!",
	gamepad = "Press X to talk to the shopkeeper!",
}

export type Spot = "low" | "top" | "bottom" -- over the hotbar, under the top buttons, at the very bottom
-- What the player is busy with, which changes the words: the window the step is about, putting the building down, or being
-- somewhere else than home, or standing before the stall that has the window.
export type Situation = "inside" | "placing" | "away" | "stall" | "more"
export type Lesson = {
	root: Frame,
	show: (step: Facts.Step, device: string, situation: Situation?) -> (),
	hide: () -> (),
	place: (Spot, Guide.Box?) -> (), -- where the card goes, and what it must not lie on
	box: () -> Guide.Box, -- with all that sticks out of it
	plate: () -> Guide.Box, -- the card alone
	shake: () -> (), -- a press that missed
	destroy: () -> (),
}
export type Doings = {
	act: (button: Ui.Button) -> (), -- the card's own button
	answer: (kind: string, right: boolean) -> (),
	skip: () -> (),
}

-- A button that has to be held for a moment while it fills up. `act` runs once.
local function holding(button: Ui.Button, act: () -> (), seconds: number?): (boolean) -> ()
	local on, done, taps = false, false, 0
	local since: number? = nil
	local text = ""
	local fill = Ui.frame({
		Name = "Held",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.amber,
		ZIndex = 3,
		Parent = button.face,
	})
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
					local share = math.min(1, (os.clock() - mine) / (seconds or HOLD))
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

Lesson.holding = holding -- for other things not to be pressed by accident

-- `leaving`: the words on the way out; with a second one it asks once more. `beside`: the way out hangs on the card, because
-- the corner is taken.
function Lesson.mount(
	layer: Frame,
	doings: Doings,
	leaving: { string },
	parts: number,
	beside: boolean
): Lesson
	local compact = View.compact
	local measures = HudParts.measure()
	local width = math.min(if compact then 730 else 800, View.width - 40)
	local ACT = 220
	local TAG = math.min(400, width - 92 - parts * 30 - 60) -- it ends before the blocks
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
	local edge = Ui.slab(Theme.clay, 9, { -- in the colour of what the card is about
		Name = "Edge",
		Position = UDim2.fromOffset(9, 17),
		Size = UDim2.new(1, -18, 1, -20),
	})
	local plate = Ui.frame({
		Name = "Plate",
		Active = true, -- a tap on the words is not a tap on the yard
		Size = UDim2.fromScale(1, 1),
		Parent = root,
	}, { edge, Ui.slab(Theme.ink, 9) })
	local icon = Ui.frame({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 4),
		Size = UDim2.fromOffset(92, 92),
		ZIndex = 2,
		Parent = plate,
	})
	Motion.bob(icon, 3)
	local words = Ui.fit("", 40, {
		Name = "Words",
		Position = UDim2.fromOffset(116, 14),
		ZIndex = 2,
		Parent = plate,
	})
	local filled =
		Ui.frame({ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.amber, ZIndex = 5 })
	local meter = Ui.frame({ -- how long something still takes
		Name = "Meter",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 116, 1, -14),
		Size = UDim2.new(1, -140, 0, 20),
		BackgroundColor3 = Theme.soilDark,
		Visible = false,
		ZIndex = 4,
		Parent = plate,
	}, { Ui.stroke(3) :: any, filled })
	-- what kind of building this is about: "FORAGER  Make goods"
	local tagText = Ui.fit("", 26, {
		Position = UDim2.fromOffset(12, 3),
		Size = UDim2.new(1, -24, 1, -6),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 5,
	})
	local tag = Ui.frame({
		Name = "Tag",
		Position = UDim2.fromOffset(92, -22),
		Size = UDim2.fromOffset(TAG, 38),
		BackgroundColor3 = Theme.tones.honey.lip,
		ZIndex = 4,
		Parent = root,
	}, { tagText })
	local dots: { Frame } = {}
	local dotRow = Ui.frame({
		Name = "Dots",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -24, if beside then 1 else 0, 0),
		Size = UDim2.fromOffset(parts * 30, 26),
		ZIndex = 4,
		Parent = root,
	}, { Ui.list("x", 10, { HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
	for i = 1, parts do
		-- a light outline within a dark one: that shows on the card, on sand and on the night, whatever is inside
		local fill = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -8, 1, -8),
			BackgroundColor3 = Theme.soilDark,
			ZIndex = 2,
		})
		Ui.frame({
			Name = "Block",
			LayoutOrder = i,
			Size = UDim2.fromOffset(20, 20),
			BackgroundColor3 = Theme.light,
			Parent = dotRow,
		}, { Ui.stroke(4) :: any, fill })
		dots[i] = fill
	end
	-- In the corner, far from everything there is to press; and it asks once more.
	local asked = -math.huge
	local skip = Ui.button(leaving[1], "bark", {
		Name = "Skip",
		AnchorPoint = Vector2.new(if beside then 1 else 0, if beside then 1 else 0),
		Position = if beside then UDim2.new(1, -8, 0, 6) else UDim2.fromOffset(12, measures.ceiling + 14),
		Size = UDim2.fromOffset(
			if #leaving[1] <= 12
				then 150
				elseif beside then 250
				else math.min(250, (View.width - width) / 2 - 20), -- left of the card
			if compact then View.touch else 48
		),
		TextSize = if beside then 26 else 22,
		Visible = false,
		ZIndex = if beside then 0 else 3,
		Parent = if beside then root else layer,
	}, function(button)
		if not leaving[2] or os.clock() - asked < SURE then
			doings.skip()
			return
		end
		asked = os.clock()
		button.setText(leaving[2])
		button.setTone("berry")
		task.delay(SURE, function()
			if button.root.Parent then
				button.setText(leaving[1])
				button.setTone("bark")
			end
		end)
	end)
	HudParts.rim(skip)
	local over = if beside then (if compact then View.touch else 48) - 6 else 24 -- how far things reach up over the card
	local step: Facts.Step? = nil
	local action: Ui.Button
	action = Ui.button("", "leaf", {
		Name = "Action",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 4),
		Size = UDim2.fromOffset(ACT, if compact then 80 else 72),
		TextSize = 38,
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
		Position = UDim2.new(0.5, 0, 1, -3),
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
					Motion.burst(body, Theme.spark)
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
				Parent = body,
			}, {
				Ui.slab(Theme.rim, 7), -- its edge, or it is lost on the dark ground
				Ui.slab(Theme.ink, 5, { Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6) }),
			})
			Art.den(tone.face, WIDE - 22, TALL - 80, 16, {
				Position = UDim2.fromOffset(9, 8),
				ZIndex = 2,
				Parent = face,
			})
			Model3D.building(kind.example, Cards.colonyColor(), {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 0, TALL - 78),
				Size = UDim2.fromOffset(TALL - 70, TALL - 82),
				ZIndex = 3,
				Parent = face,
			})
			Ui.fit(kind.name, 34, {
				Position = UDim2.new(0, 10, 1, -74),
				Size = UDim2.new(1, -20, 0, 36),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 4,
				Parent = face,
			})
			Ui.fit(kind.makes, 26, {
				Position = UDim2.new(0, 10, 1, -39),
				Size = UDim2.new(1, -20, 0, 29),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 4,
				Parent = face,
			})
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
	-- under the cards at the top, and under the goal there once the tutorial is over
	local TOP = measures.ceiling + (if beside then measures.goal + 20 else 14)
	local goal = at
	-- At the very bottom, over a window, nothing sticks up out of the card, where the window has its tabs: what the goal is
	-- and the way out stand at its sides.
	local SIDE = 170
	local leaning = false
	local function lean(on: boolean)
		on = on and (View.width - width) / 2 >= SIDE
		if on == leaning then
			return
		end
		leaning = on
		tag.AnchorPoint = Vector2.new(if on then 1 else 0, 0)
		tag.Position = if on then UDim2.fromOffset(-6, HEIGHT - 72) else UDim2.fromOffset(92, -22)
		tag.Size = if on then UDim2.fromOffset(SIDE - 12, 68) else UDim2.fromOffset(TAG, 38)
		tagText.TextWrapped = on
		if beside then
			skip.root.AnchorPoint = if on then Vector2.new(0, 1) else Vector2.new(1, 1)
			skip.root.Position = if on then UDim2.new(1, 6, 1, 0) else UDim2.new(1, -8, 0, 6)
		end
	end
	local showing, said = "", ""
	local function room(new: Facts.Step) -- what the button and the bar leave to the words
		local right = if new.action and not new.hold then ACT + 14 else 0
		words.Size = UDim2.new(1, -116 - 22 - right, 1, if new.fills then -56 else -24)
	end
	return {
		root = root,
		show = function(new: Facts.Step, device: string, situation: Situation?)
			local first = showing ~= new.key
			step = new
			local text = (new.on and new.on[device]) or new.text
			if situation == "inside" and new.inside then
				text = new.inside
			elseif situation == "placing" and beside then -- the tutorial says it with the step
				text = PLACING[device]
			elseif situation == "away" then
				text = AWAY
			elseif situation == "stall" then
				text = STALL[device]
			elseif situation == "more" then
				text ..= MORE
			end
			if first or said ~= text then -- a wrong answer keeps its explanation
				said = text
				words.Text = text
			end
			root.Visible, skip.root.Visible = true, not new.last
			local fills = new.fills
			if meter.Visible ~= (fills ~= nil) then
				meter.Visible = fills ~= nil
				room(new)
			end
			if fills then
				local share = (Clock.now() - fills.from) / math.max(0.1, fills.ends - fills.from)
				Ui.tween(
					filled,
					0.1,
					{ Size = UDim2.fromScale(math.clamp(share, 0, 1), 1) },
					Enum.EasingStyle.Linear
				)
			end
			if not first then
				if new.action and not new.hold and action.label.Text ~= new.action then
					action.setText(new.action) -- an invitation counts down
				end
				return
			end
			showing = new.key
			local kind = Facts.kind(new.kind)
			local tone = Theme.tones[if kind then kind.tone else "honey"]
			edge.BackgroundColor3 = tone.face
			tag.Visible = kind ~= nil or new.goal ~= nil
			if new.goal then
				tag.BackgroundColor3 = Theme.tones.leaf.lip
				tagText.Text = `GOAL: {new.goal}`
			end
			if kind then
				tag.BackgroundColor3 = tone.lip
				tagText.Text = `{string.upper(kind.name)}: {string.lower(kind.makes)}`
			end
			Ui.clear(icon)
			local own = Buildings.byId[new.place or new.buy or ""]
			if own then -- the very building, in the light of its rarity
				Art.den(
					Cards.tint(own.rarity),
					88,
					88,
					14,
					{ Position = UDim2.fromOffset(2, 0), Parent = icon }
				)
				Model3D.building(own.id, Cards.colonyColor(), {
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -6),
					Size = UDim2.fromOffset(84, 84),
					ZIndex = 3,
					Parent = icon,
				})
			else
				Icons.view(new.icon, { Parent = icon }, 0.08, Cards.colonyColor())
			end
			action.root.Visible = new.action ~= nil
			action.setText(new.action or "")
			hold(new.hold == true)
			Ui.wakes(action, if beside or not new.action then nil else Facts.READ)
			local own = action.root
			own.AnchorPoint = Vector2.new(if new.hold then 0.5 else 1, 0.5)
			own.Position = if new.hold
				then UDim2.new(0.5, 0, 1, 30 + FINISH.Y / 2)
				else UDim2.new(1, -14, 0.5, 4)
			own.Size = if new.hold
				then UDim2.fromOffset(FINISH.X, FINISH.Y)
				else UDim2.fromOffset(ACT, if compact then 80 else 72)
			room(new)
			for i, dot in dots do -- done, now, to come
				dot.BackgroundColor3 = if i < new.part
					then Theme.clay
					elseif i == new.part then Theme.light
					else Theme.soilDark
				local now = i == new.part;
				(dot.Parent :: Frame).Size = UDim2.fromOffset(if now then 26 else 20, if now then 26 else 20)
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
			local low = View.height - measures.ground - HEIGHT - 18
			local x = 0
			-- a question stands at the top, so that what it asks about can be seen between it and the answers
			local y = if row.Visible or spot == "top"
				then TOP + over
				elseif step and step.hold then View.height * 0.46
				elseif spot == "bottom" then View.height - HEIGHT - 18
				else low
			if clear and not row.Visible and spot ~= "bottom" then
				-- beside what it would cover, or over it with room for the arrow; else to the other end
				local left = (View.width - width) / 2
				local mine = { x = left, y = y - over, w = width, h = HEIGHT + over + 10 }
				local beside = left + width + 16 - clear.x
				local under = spot == "low" and clear.y >= y + HEIGHT - 10 -- on the hotbar: the arrow needs the room between
				if not under and Guide.overlaps(mine, clear) and beside > 0 and beside <= left - 6 then
					x = beside
				elseif under or Guide.overlaps(mine, clear) then
					local above = clear.y - HEIGHT - 150
					y = if spot == "low" and above > TOP + over - 10
						then above
						elseif spot == "low" then TOP + over
						else low
				end
			elseif clear and spot == "bottom" then
				local mine = { x = (View.width - width) / 2, y = y - over, w = width, h = HEIGHT + over }
				if Guide.overlaps(mine, clear) then -- the thing to press is down there: over the window's title instead
					y = over + 6
				end
			end
			lean(spot == "bottom" and y > View.height / 2)
			if not beside then -- over a window it leaves the tabs alone
				local corner = if spot == "bottom" then 8 else measures.ceiling + 14
				skip.root.Position = UDim2.fromOffset(12, corner)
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
			local wing, up = if leaning then SIDE else 0, if leaning then 0 else over
			return {
				x = (View.width - width) / 2 - aside - wing,
				y = at - up,
				w = width + wing * 2,
				h = HEIGHT + up + 4,
			}
		end,
		plate = function(): Guide.Box
			return { x = (View.width - width) / 2 - aside, y = at + 6, w = width, h = HEIGHT - 12 }
		end,
		shake = function()
			bump.kick(3)
		end,
		destroy = function()
			root:Destroy()
			row:Destroy()
			if skip.root.Parent then
				skip.root:Destroy()
			end
		end,
	}
end
return Lesson
