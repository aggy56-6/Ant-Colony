--!strict
-- Things that float above every screen: toasts, yes/no questions and reward pop-ups.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Materials = require(Shared.Config.Materials)
local Trove = require(ReplicatedStorage.Shared.Util.Trove)
local Art = require(script.Parent.Art)
local Chat = require(script.Parent.Chat)
local Earth = require(script.Parent.Earth)
local HudParts = require(script.Parent.HudParts)
local Icons = require(script.Parent.Icons)
local Marks = require(script.Parent.Marks)
local Motion = require(script.Parent.Motion)
local Tap = require(script.Parent.Tap)
local TextFit = require(script.Parent.TextFit)
local Scenery = require(script.Parent.Scenery)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local TOAST_SECONDS = 3.5
local TOAST_MAX = 3
local TOAST_TEXT = 20
local TOAST_WIDE, TOAST_SLIM = 560, 370 -- beside the open chat of a phone
local SLIP = 0.4 -- seconds in which a tap beside a new dialog was meant for what it covers
local Popups = { SLIP = SLIP }

-- The dialogs that are open, the topmost last: `back` is what its X, a tap beside it, B and Escape do.
local stack: { { shade: GuiObject, back: () -> () } } = {}
local function top(): { shade: GuiObject, back: () -> () }?
	for i = #stack, 1, -1 do
		if stack[i].shade.Parent then
			return stack[i]
		end
		table.remove(stack, i) -- its layer went: a turned phone
	end
	return nil
end
function Popups.busy(): boolean
	return top() ~= nil
end
-- Leaves the topmost dialog; false if there is none.
function Popups.back(): boolean
	local open = top()
	if open then
		open.back()
	end
	return open ~= nil
end

local toneOf: { [string]: { color: Color3, mark: string } } = {
	info = { color = Theme.light, mark = "army" },
	good = { color = Theme.good, mark = "yes" },
	bad = { color = Theme.bad, mark = "close" },
	war = { color = Theme.bad, mark = "army" }, -- somebody attacks; not said during a lesson
	reward = { color = Theme.amber, mark = "gift" },
	trophy = { color = Theme.amber, mark = "trophy" },
}

-- The light behind the title of a dialog. All of them are dark enough for bright letters.
local HEAD_LIGHT =
	{ Theme.bands[1], Color3.fromRGB(160, 74, 36), Theme.bands[2], Color3.fromRGB(180, 92, 44) }
-- Worked out beforehand: a frame that sizes itself to its text is drawn far too wide for its first frame. What is too
-- long for one line gets a second one.
local function toastSize(text: string): UDim2
	local letters = math.max(TOAST_TEXT, View.least)
	local most = if View.compact and Chat.bottom() then TOAST_SLIM else TOAST_WIDE
	local wide = TextFit.width(text, letters) / TextFit.WIDE + 56
	if wide <= most then
		return UDim2.fromOffset(math.max(130, wide), 36)
	end
	local lines = TextFit.lines(text, letters, (most - 52) * TextFit.WIDE)
	return UDim2.fromOffset(most, math.ceil(lines * letters / TextFit.TALL) + 10)
end

export type Toasts = { show: (string, string) -> () }
function Popups.toasts(layer: Instance): Toasts
	local measures = HudParts.measure()
	local holder = Ui.frame({
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 0),
		-- under the line that says what is going on
		Position = UDim2.new(
			0.5,
			0,
			0,
			measures.ceiling + measures.goal + (if View.upright then 114 elseif View.compact then 36 else 44)
		),
		Size = UDim2.fromOffset(620, 0),
		ZIndex = 20,
		Parent = layer,
	}, { Ui.list("y", 5, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	local live: { { text: string, frame: Frame, expires: number, label: TextLabel, count: number, pop: Motion.Spring } } =
		{}
	local order = 0
	local function drop(index: number)
		local entry = table.remove(live, index)
		if entry then
			if Motion.still() then
				entry.frame:Destroy()
			else
				entry.pop.to(0)
				task.delay(0.16, function()
					entry.frame:Destroy()
				end)
			end
		end
	end
	-- over an open window they would cover its head, so they stand above it
	local usual = holder.Position
	local moves = Bridge.open:Connect(function(name: string?)
		holder.Position = if name then UDim2.new(0.5, 0, 0, 12) else usual
	end)
	holder.Destroying:Connect(function()
		moves:Disconnect()
	end)
	return {
		show = function(kind: string, text: string)
			if (kind == "info" or kind == "quiet") and State.get("me.settings.notifications") == false then
				return
			end
			for _, entry in live do
				if entry.text == text then -- repeats stack instead of flooding the screen
					entry.count += 1
					entry.pop.kick(3)
					entry.label.Text = `{text}  x{entry.count}`
					entry.frame.Size = toastSize(entry.label.Text)
					entry.expires = os.clock() + TOAST_SECONDS
					return
				end
			end
			if #live >= TOAST_MAX then
				drop(1)
			end
			if kind == "info" then
				Bridge.sound:Fire("notify")
			end
			local style = toneOf[kind] or toneOf.info
			order += 1
			local label = Ui.fit(text, TOAST_TEXT, {
				Position = UDim2.fromOffset(40, 4),
				Size = UDim2.new(1, -52, 1, -8),
				TextColor3 = Theme.light,
				ZIndex = 2,
			})
			local scale = Instance.new("UIScale")
			local frame = Ui.frame({
				Name = "Toast",
				LayoutOrder = order,
				Size = toastSize(text),
				Parent = holder,
			}, {
				Ui.slab(Theme.ink, 5) :: any,
				Marks.at(style.mark, 18, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 12, 0.5, 0),
					ZIndex = 2,
				}, { style.color, Theme.ink, style.color:Lerp(Theme.ink, 0.35) }),
				label,
				scale,
			})
			local pop = Motion.spring(frame, 0.4, 3, 0.45, function(value)
				scale.Scale = math.max(0.02, value)
			end)
			pop.set(0.4)
			pop.to(1)
			local entry = {
				pop = pop,
				text = text,
				frame = frame,
				label = label,
				count = 1,
				expires = os.clock() + TOAST_SECONDS,
			}
			table.insert(live, entry)
			task.spawn(function()
				repeat
					task.wait(0.2)
				until os.clock() >= entry.expires or not frame.Parent
				local index = table.find(live, entry)
				if index then
					drop(index)
				end
			end)
		end,
	}
end

export type Dialog = {
	width: number?,
	print: Art.Inks?, -- the two inks of the sheet, honey-coloured if not given
	at: Vector2?, -- where its rays come from
	spin: number?, -- turns them: for something that was won
	firm: boolean?, -- a tap beside it does nothing: it follows a game in which one taps all the time
	back: (() -> ())?, -- what leaving it does, if closing it alone is not enough; every dialog can be left
}
-- A small dialog over everything: one large printed label under a lit head. Returns its body, a footer for buttons, a
-- close function and the ink. Everything in it is written on paper: letters in the returned ink (or
-- Theme.ink), marks in dark inks, buttons "print", "paper", "berry" or a rarity.
function Popups.dialog(
	layer: Instance,
	title: string,
	icon: string,
	height: number,
	onClosed: (() -> ())?,
	options: Dialog?
): (Frame, Frame, () -> (), Color3)
	local trove = Trove.new()
	local shade = trove:add(Instance.new("TextButton"))
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Selectable = false
	shade.Modal = true
	shade.BackgroundColor3 = Theme.ink
	shade.BackgroundTransparency = 0.35
	shade.Size = UDim2.fromScale(1, 1)
	shade.ZIndex = 30
	shade.Parent = layer

	local body = Ui.frame({
		Position = UDim2.fromOffset(24, 74),
		Size = UDim2.new(1, -48, 1, -74 - View.touch - 42),
		ZIndex = 2,
	})
	local footer = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -26),
		Size = UDim2.new(1, -48, 0, View.touch),
		ZIndex = 2,
	}, { Ui.list("x", 14, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	local pop = Instance.new("UIScale")
	local own: Dialog = options or {}
	local width, tall = own.width or 560, height + 74 + View.touch + 42
	local mark = Marks.of(icon)
	local head = Ui.frame({
		Name = "Head",
		Position = UDim2.fromOffset(26, 12),
		Size = UDim2.new(1, -52, 0, 44),
		ZIndex = 2,
	}, {
		(if mark
			then Marks.at(mark, 34, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) })
			else Icons.view(icon, { Size = UDim2.fromOffset(44, 44) }, 0.08)) :: any,
		Ui.fit(title, 35, {
			Position = UDim2.fromOffset(50, 0),
			Size = UDim2.new(1, -54 - 46, 1, 0),
			TextColor3 = Theme.light,
		}),
	})
	local lit = Earth.light(
		{ Position = UDim2.fromOffset(9, 9), Size = UDim2.new(1, -18, 0, 54), ZIndex = 1 },
		Vector2.new(0.92, 0.2),
		60,
		HEAD_LIGHT
	)
	Motion.motes(lit, { Theme.bands[5] }, 4, 9)
	local wide, deep = width - 24, tall - 72
	local sheet = Art.label(own.print or "Legendary", {
		Name = "Sheet",
		Position = UDim2.fromOffset(12, 58),
		Size = UDim2.fromOffset(wide, deep),
		ZIndex = 1,
	})
	if not Motion.plain then
		Scenery.rays(
			sheet.tint:Lerp(Theme.label, 0.45),
			(wide - 28) / (deep - 28),
			own.at or Vector2.new(0.5, 0.4),
			own.spin,
			{
				Name = "Rays",
				Position = UDim2.fromOffset(14, 14),
				Size = UDim2.new(1, -28, 1, -28),
				Parent = sheet.root,
			}
		)
	end
	local dialog = Ui.frame({
		Name = "Dialog",
		Active = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, tall),
		Parent = shade,
	}, {
		pop :: any,
		Ui.slab(Theme.rim, 12, { -- its lower edge catches the light
			Name = "Edge",
			Position = UDim2.fromOffset(12, 20),
			Size = UDim2.new(1, -24, 1, -25),
		}),
		Ui.slab(Theme.ink, 12),
		lit,
		sheet.root,
		head,
		body,
		footer,
	})
	local leave: () -> ()
	local _, corner = Ui.pressable({
		Name = "Close",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -38, 0, 36),
		Size = UDim2.fromOffset(View.touch, View.touch),
		ZIndex = 5,
		Parent = dialog,
	}, function()
		leave()
	end)
	Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(46, 46),
		Parent = corner,
	}, {
		Ui.slab(Theme.buttons.berry.face, 5) :: GuiObject,
		Ui.label("X", 27, {
			Size = UDim2.fromScale(1, 1),
			TextColor3 = Theme.light,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
	})
	Ui.floor(dialog)
	Motion.bob(head:FindFirstChildWhichIsA("GuiObject") :: GuiObject, 2)
	Motion.arrive(dialog, Vector2.new(0, -70))
	local open = Motion.spring(dialog, 0.7, 2.8, 0.45, function(value)
		pop.Scale = value
	end)
	open.set(0.7)
	open.to(1)
	local closed = false
	local function close()
		if not closed then
			closed = true
			for i, entry in stack do
				if entry.shade == (shade :: GuiObject) then
					table.remove(stack, i)
					break
				end
			end
			trove:clean()
			if onClosed then
				onClosed()
			end
		end
	end
	leave = own.back or close
	table.insert(stack, { shade = shade :: GuiObject, back = leave })
	local born = os.clock()
	shade.Activated:Connect(function()
		if Tap.fresh() and not own.firm and os.clock() - born > SLIP then
			leave()
		end
	end)
	return body, footer, close, sheet.ink
end

function Popups.selectOnGamepad(button: Ui.Button)
	if UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1 then
		GuiService.SelectedObject = button.root
	end
end

export type Question = {
	title: string,
	text: string,
	icon: string,
	yes: string,
	no: string?, -- instead of "Cancel"
	tone: string?, -- of the yes; "berry": it gives something up
	picture: ((Ui.Props) -> ())?, -- draws what it is about beside the words
	check: string?, -- a box to tick; `onYes` is told whether it was
	onYes: (boolean) -> (),
	onNo: (() -> ())?, -- the other button does something too, more than the X
}
local PICTURE = 150
local asking: (() -> ())? = nil -- closes the question that is open; there is one at a time
function Popups.confirm(layer: Instance, q: Question): () -> ()
	local beside = if q.picture then PICTURE + 16 else 0
	local below = if q.check then View.touch + 6 else 0
	local ticked = false
	if asking then
		asking()
	end
	local body, footer, close, ink =
		Popups.dialog(layer, q.title, q.icon, (if q.picture then PICTURE else 110) + below)
	asking = close
	if q.picture then
		q.picture({ Size = UDim2.fromOffset(PICTURE, PICTURE), Parent = body })
	end
	if q.check then
		Ui.checkbox(q.check, false, {
			Name = "Check",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromOffset(420, View.touch),
			Parent = body,
		}, function(on)
			ticked = on
		end, Theme.ink)
	end
	Ui.body(q.text, 25, {
		TextColor3 = ink,
		Position = UDim2.fromOffset(beside, 0),
		Size = UDim2.new(1, -beside, 1, -below),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Parent = body,
	})
	local size = UDim2.fromOffset(220, View.touch)
	-- Where the yes gives something up, the button that stands out, and stands where one presses without reading, is no.
	local loses = q.tone == "berry"
	local no = Ui.button(
		q.no or "Cancel",
		if loses then "print" else "paper",
		{ LayoutOrder = if loses then 3 else 1, Size = size, Parent = footer },
		function()
			close()
			if q.onNo then
				q.onNo()
			end
		end
	)
	local yes = Ui.button(
		q.yes,
		if loses then "paper" elseif q.tone and q.tone ~= "leaf" then q.tone else "print",
		{ LayoutOrder = 2, Size = size, Parent = footer },
		function()
			close()
			q.onYes(ticked)
		end
	)
	Popups.selectOnGamepad(if q.onNo then yes elseif q.no or loses then no else yes)
	return close
end

export type Reward = { icon: string, text: string, picture: GuiObject? } -- `picture` in place of the icon
-- One lit tile for each thing the player got, into a grid with cells of `width` by 92.
function Popups.prizes(items: { Reward }, grid: Instance, width: number)
	for i, item in items do
		local material = if item.icon:sub(1, 2) == "m:" then Materials.byId[item.icon:sub(3)] else nil
		local color = if material
			then material.color
			else Theme.tones[if item.icon == "amber"
				then "honey"
				elseif item.icon == "sugar" then "dew"
				else "plum"].face
		Art.tile(
			item.picture or Icons.view(item.icon, nil, 0.08),
			item.text,
			color,
			width,
			92,
			{ LayoutOrder = i, Parent = grid }
		)
	end
end

-- A list of things the player got, with one button.
function Popups.rewards(
	layer: Instance,
	title: string,
	icon: string,
	intro: string,
	items: { Reward },
	sound: string? -- in place of the usual one
): () -> ()
	local perRow = 4
	local rows = math.clamp(math.ceil(#items / perRow), 1, 2)
	local body, footer, close, ink = Popups.dialog(layer, title, icon, 44 + rows * 100)
	Ui.body(intro, 24, {
		TextColor3 = ink,
		Size = UDim2.new(1, 0, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = body,
	})
	local grid =
		Ui.scroll({ Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 1, -40), Parent = body })
	Ui.apply(Ui.grid(UDim2.fromOffset(116, 92), 10) :: any, {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Parent = grid,
	})
	Ui.pad(3).Parent = grid
	Popups.prizes(items, grid, 116)
	Motion.cascade(grid)
	Popups.selectOnGamepad(
		Ui.button(
			"Great!",
			"print",
			{ Name = "Glint", Size = UDim2.fromOffset(240, View.touch), Parent = footer },
			close
		)
	)
	Bridge.sound:Fire(sound or "reward")
	return close
end
return Popups
