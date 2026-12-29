--!strict
-- The interface kit: typed constructors plus the game's buttons, cards, bars and inputs. No framework, no state.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Bridge = require(script.Parent.Parent.Bridge)
local Motion = require(script.Parent.Motion)
local Tap = require(script.Parent.Tap)
local TextFit = require(script.Parent.TextFit)
local Theme = require(script.Parent.Theme)
local View = require(script.Parent.View)
local Kit = require(ReplicatedStorage.Shared.Models.Kit)

export type Props = { [string]: any }
export type Children = { any } -- Instances; `any` because Luau infers a literal's element type from its first entry

local COMFORT = 17 -- pixels of letters on a computer, in the interface's own

local Ui = { shade = Kit.shade }

local function apply<T>(inst: T, props: Props?, children: Children?): T
	local parent: Instance? = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				(inst :: any)[key] = value
			end
		end
	end
	if children then
		local round = false
		for _, child in children do
			child.Parent = inst :: any
			round = round or child:IsA("UICorner")
		end
		if round then -- Roblox draws an outline with any other joint as a square round the rounded frame
			for _, child in children do
				if child:IsA("UIStroke") then
					child.LineJoinMode = Enum.LineJoinMode.Round
				end
			end
		end
	end
	(inst :: any).Parent = parent -- last, so the tree is built before it is measured
	return inst
end
Ui.apply = apply

function Ui.tween(inst: Instance, seconds: number, goal: Props, style: Enum.EasingStyle?): Tween?
	if GuiService.ReducedMotionEnabled then
		for key, value in goal do -- not `apply`: without a Parent among its props it takes the thing off the screen
			(inst :: any)[key] = value
		end
		return nil
	end
	local tween = TweenService:Create(
		inst,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		goal
	)
	tween:Play()
	return tween
end

---------------------------------------------------------------- primitives

-- Invisible container unless a colour is given.
function Ui.frame(props: Props?, children: Children?): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = if props and props.BackgroundColor3 then 0 else 1
	return apply(f, props, children)
end
-- Round is for light alone. Everything else has straight sides, and its outline cuts the corners off.
function Ui.round(): Instance
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	return c
end
function Ui.stroke(thickness: number, color: Color3?, transparency: number?): Instance
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color or Theme.ink
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Bevel
	return s
end
function Ui.gradient(from: Color3, to: Color3, rotation: number?): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(from, to)
	g.Rotation = rotation or 90
	return g
end
-- How far two colours stand apart, 1 to 21. Small letters need 4.5; tests/support/contrast holds every screen to it.
local function light(color: Color3): number
	local sum = 0
	for share, value in { [0.2126] = color.R, [0.7152] = color.G, [0.0722] = color.B } do
		sum += share * (if value <= 0.04045 then value / 12.92 else ((value + 0.055) / 1.055) ^ 2.4)
	end
	return sum
end
function Ui.contrast(a: Color3, b: Color3): number
	local m, n = light(a), light(b)
	return (math.max(m, n) + 0.05) / (math.min(m, n) + 0.05)
end
-- A colour as the ground for bright letters: as it is, or just dark enough.
function Ui.under(color: Color3): Color3
	local dark = color
	for _ = 1, 20 do
		if Ui.contrast(dark, Theme.light) >= 4.7 then
			break
		end
		dark = dark:Lerp(Theme.ink, 0.06)
	end
	return dark
end
-- One flat piece with its corners cut off by `cut` pixels: the middle, and an outline of the same colour round it.
-- Fills its parent and is meant to lie behind what the parent holds.
function Ui.slab(color: Color3, cut: number, props: Props?): Frame
	local edge = Ui.stroke(cut, color)
	local f = Ui.frame({
		Name = "Slab",
		Position = UDim2.fromOffset(cut, cut),
		Size = UDim2.new(1, -cut * 2, 1, -cut * 2),
		BackgroundColor3 = color,
		ZIndex = 0,
	}, { edge })
	-- Between a frame and its outline a hair of what is behind can shine through. This lies over that seam and just
	-- touches the cut corners.
	local seam = Ui.frame({
		Name = "Seam",
		Position = UDim2.fromOffset(-cut / 2, -cut / 2),
		Size = UDim2.new(1, cut, 1, cut),
		BackgroundColor3 = color,
		Parent = f,
	})
	f:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		(edge :: UIStroke).Color = f.BackgroundColor3
		seam.BackgroundColor3 = f.BackgroundColor3
	end)
	return apply(f, props)
end
-- CSS order: top, right, bottom, left. One value pads every side.
function Ui.pad(top: number, right: number?, bottom: number?, left: number?): Instance
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, top)
	p.PaddingRight = UDim.new(0, right or top)
	p.PaddingBottom = UDim.new(0, bottom or top)
	p.PaddingLeft = UDim.new(0, left or right or top)
	return p
end
function Ui.list(direction: "x" | "y", gap: number, props: Props?): Instance
	local l = Instance.new("UIListLayout")
	l.FillDirection = if direction == "x" then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	l.Padding = UDim.new(0, gap)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	if direction == "x" then
		l.VerticalAlignment = Enum.VerticalAlignment.Center
	end
	return apply(l, props)
end
function Ui.grid(cell: UDim2, gap: number): Instance
	local g = Instance.new("UIGridLayout")
	g.CellSize = cell
	g.CellPadding = UDim2.fromOffset(gap, gap)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	return g
end

-- One line of text, cut with "..." when it does not fit. `outline` adds a dark rim for text over the world or colour.
function Ui.label(text: string, wanted: number, props: Props?, outline: number?): TextLabel
	local size = math.max(wanted, View.least)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.FontFace = Theme.display
	l.Text = text
	l.TextSize = size
	l.TextColor3 = Theme.text
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Size = UDim2.new(1, 0, 0, size)
	if outline then
		local s = Instance.new("UIStroke")
		s.Color = Theme.ink
		s.Thickness = outline
		s.LineJoinMode = Enum.LineJoinMode.Bevel
		s.Parent = l
	end
	return apply(l, props)
end
-- Text that shrinks to fit its box, for labels whose length varies a lot.
function Ui.fit(text: string, wanted: number, props: Props?, outline: number?): TextLabel
	local max = math.max(wanted, View.least)
	local l = Ui.label(text, max, nil, outline)
	l.TextScaled = true -- also wraps; never switch TextWrapped off, Roblox would end the scaling with it
	l.TextTruncate = Enum.TextTruncate.None
	apply(l, props)
	TextFit.watch(l, max)
	return l
end
-- Body copy on as many lines as its box holds; like `fit` it shrinks rather than losing a line.
function Ui.body(text: string, wanted: number, props: Props?): TextLabel
	local size = math.max(wanted, View.least)
	local l = Ui.label(text, size, nil)
	l.FontFace = Theme.body
	l.TextWrapped = true
	l.TextTruncate = Enum.TextTruncate.None
	l.TextYAlignment = Enum.TextYAlignment.Top
	apply(l, props)
	if l.AutomaticSize == Enum.AutomaticSize.None then
		l.TextScaled = true
		TextFit.watch(l, size)
	end
	return l
end

-- How high a box this wide has to be for the text at the smallest size that can be read without leaning in: a sentence
-- gets another line before its letters get small. Use it as `math.max(usual height, Ui.room(...))`.
function Ui.room(text: string, width: number): number
	local size = if View.compact then View.least else COMFORT
	return math.ceil(TextFit.lines(text, size, width * TextFit.WIDE) * size / TextFit.TALL)
end

-- Large words for titles and prizes, in the brightest colour of `flow`, one of Motion's colour loops.
function Ui.title(text: string, max: number, flow: string, props: Props?, outline: number?): TextLabel
	local l = Ui.fit(text, max, props, outline or 3)
	l.TextColor3 = Motion.brightest(flow)
	return l
end
-- A rim whose light travels, in one of the colour loops.
function Ui.glow(thickness: number, flow: string?): Instance
	local s = Ui.stroke(thickness, Theme.white)
	Motion.flow(s, flow or "gold", 2.4, 30)
	return s
end

---------------------------------------------------------------- pointers

-- Is this point of the screen, as input reports it, on that?
function Ui.over(gui: GuiObject, at: Vector2 | Vector3): boolean
	local from, size = gui.AbsolutePosition, gui.AbsoluteSize
	return at.X >= from.X and at.Y >= from.Y and at.X <= from.X + size.X and at.Y <= from.Y + size.Y
end
-- Keeps clicks on the empty parts of a panel from whatever lies under it. `Active` does that for the world only: a
-- button beneath an active Frame still hears the click, and only another button takes it away.
function Ui.floor(panel: GuiObject)
	local floor = Instance.new("TextButton")
	floor.Name = "Floor"
	floor.Text = ""
	floor.AutoButtonColor = false
	floor.Selectable = false
	floor.BackgroundTransparency = 1
	floor.Size = UDim2.fromScale(1, 1)
	floor.ZIndex = 0
	floor.Parent = panel
end

---------------------------------------------------------------- buttons

export type Button = {
	root: TextButton,
	label: TextLabel,
	face: Frame,
	setText: (string) -> (),
	setTone: (string) -> (),
	setTint: (string, boolean?) -> (), -- a dark one in the colour (Theme.tones) of what it is about; or a vivid one
	setEnabled: (boolean) -> (), -- greyed and inert
	setBusy: (boolean) -> (), -- inert while a request is in flight
	shake: () -> (), -- "no"
}

-- Any clickable area: gamepad selectable, with sound and a springy press. Put content in the returned body, which is the
-- part that scales; scaling the button itself would push its neighbours around in a list.
function Ui.pressable(props: Props?, onPress: () -> (), sound: string?): (TextButton, Frame)
	local b = Instance.new("TextButton")
	b.BorderSizePixel = 0
	b.BackgroundTransparency = 1
	b.AutoButtonColor = false
	b.Text = ""
	b.Selectable = true
	apply(b, props)
	local scale = Instance.new("UIScale")
	local body = Ui.frame({
		Name = "Body",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		Parent = b,
	}, { scale })
	-- Everything here is a spring, so hovering, leaving and pressing in any order always blends.
	local size = Motion.spring(b, 1, 3.4, 0.42, function(value)
		scale.Scale = math.max(0.5, value)
	end)
	local tilt = Motion.spring(b, 0, 2.8, 0.26, function(value)
		body.Rotation = value
	end)
	local leanX, leanY = 0, 0
	local function lean()
		body.Position = UDim2.new(0.5, leanX, 0.5, leanY)
	end
	local alongX = Motion.spring(b, 0, 3, 0.5, function(value)
		leanX = value
		lean()
	end)
	local alongY = Motion.spring(b, 0, 3, 0.5, function(value)
		leanY = value
		lean()
	end)
	local picture: ((number) -> ())? = nil
	local turn = Motion.spring(b, 0, 1.8, 0.35, function(value)
		if picture then
			picture(value)
		end
	end)
	local over = false
	local light: ((number) -> ())? = nil
	local lightsOut: (() -> ())? = nil
	local loose: boolean? = nil -- what clips can't cut turned children, so only free-standing buttons tilt
	-- What the light falls on: the slab one sees. A flat mark has none.
	local function plate(): GuiObject?
		local face = body:FindFirstChild("Face", true) or body:FindFirstChild("Plate", true)
		if face and face:FindFirstChildWhichIsA("UILayout") then
			return body -- a layout would line the light up with the contents and push them aside
		end
		return (face or body:FindFirstChild("Slab")) :: any
	end
	local function focus()
		over = true
		if loose == nil then
			loose = not (b:FindFirstAncestorWhichIsA("ScrollingFrame") or b:FindFirstAncestor("Ground")) -- of a Tree/Canvas
		end
		size.to(1.07)
		if sound ~= "" then
			Bridge.sound:Fire("hover")
		end
		if Motion.still() then
			return
		end
		local face = plate()
		if face and not Motion.plain then
			Motion.sweep(face)
			if not lightsOut then
				light, lightsOut = Motion.spotlight(face)
			end
		end
		if not picture then
			for _, d in body:GetDescendants() do
				if Motion.turners[d] then
					picture = Motion.turners[d]
					break
				end
			end
		end
		turn.kick(260)
		if loose then
			tilt.kick(-70)
		end
	end
	local function blur()
		over = false
		size.to(1)
		alongX.to(0)
		alongY.to(0)
		turn.to(0)
		if lightsOut then
			lightsOut()
			light, lightsOut = nil, nil
		end
	end
	b.MouseEnter:Connect(focus)
	b.MouseLeave:Connect(blur)
	b.SelectionGained:Connect(focus)
	b.SelectionLost:Connect(blur)
	-- Leans towards the pointer, and a 3D picture inside turns to face it.
	b.MouseMoved:Connect(function(x: number, y: number)
		local corner, room = b.AbsolutePosition, b.AbsoluteSize
		if room.X < 1 or room.Y < 1 then
			return
		end
		local across = math.clamp((x - corner.X) / room.X, 0, 1)
		local down = math.clamp((y - corner.Y) / room.Y, 0, 1)
		if light then
			light(across)
		end
		alongX.to((across - 0.5) * 9)
		alongY.to((down - 0.5) * 6)
		turn.to((across - 0.5) * 70)
	end)
	b.MouseButton1Down:Connect(function()
		size.to(0.9)
	end)
	b.MouseButton1Up:Connect(function()
		if UserInputService:GetLastInputType() == Enum.UserInputType.Touch then
			blur() -- a lifted finger is nowhere, but Roblox may only say so at the next touch
		end
		size.to(if over then 1.07 else 1)
		size.kick(2.2)
	end)
	b.Activated:Connect(function()
		if not Tap.fresh() then
			return
		end
		if sound ~= "" then
			Bridge.sound:Fire(sound or "click")
			Motion.burst(b, Theme.spark)
		end
		onPress()
	end)
	b:GetAttributeChangedSignal("Shake"):Connect(function()
		tilt.kick(150)
	end)
	return b, body
end

-- A slab on a darker lower edge that sinks when pressed. `icon` sits left of the text.
function Ui.button(
	text: string,
	toneName: string,
	props: Props?,
	onPress: (Button) -> (),
	icon: GuiObject?
): Button
	local size = if props and props.TextSize then props.TextSize else 24
	local own = table.clone(props or {})
	own.TextSize = nil
	if not own.Size then
		own.Size = UDim2.new(1, 0, 0, View.touch)
	end
	local button = {} :: Button
	local enabled, busy, currentTone = true, false, toneName
	local tint: { face: Color3, lip: Color3, text: Color3 }? = nil
	local LIP, CUT = 6, 5

	local lip = Ui.slab(Theme.ink, CUT, { Name = "Lip" })
	local skin = Ui.slab(Theme.ink, CUT)
	local face = Ui.frame({
		Name = "Face",
		Size = UDim2.new(1, 0, 1, -LIP),
		ZIndex = 2,
	}, { skin })
	if own.Name == "Glint" then
		Motion.glint(face)
	end
	local label: TextLabel
	if icon then
		-- icon and text centred together
		label = Ui.label(text, math.min(size, 30), {
			LayoutOrder = 2,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, size + 6),
			TextTruncate = Enum.TextTruncate.None,
		})
		icon.LayoutOrder = 1
		Ui.frame(
			{ Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = face },
			{ Ui.list("x", 5, { HorizontalAlignment = Enum.HorizontalAlignment.Center }), icon :: any, label }
		)
	else
		label = Ui.fit(text, size, {
			Position = UDim2.fromOffset(if View.compact then 5 else 10, 4),
			Size = UDim2.new(1, if View.compact then -10 else -20, 1, -8),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = face,
		})
	end

	local function paint()
		local printed = currentTone == "print" or currentTone == "paper" or Theme.prints[currentTone] ~= nil
		local t = Theme.buttons[if enabled then currentTone elseif printed then "faded" else "stone"]
		if enabled and tint and (currentTone == "dew" or currentTone == "bark") then
			t = tint
		end
		lip.BackgroundColor3 = t.lip
		skin.BackgroundColor3 = t.face
		label.TextColor3 = t.text
		label.TextTransparency = if busy then 0.45 else 0
		label:SetAttribute("Dim", if enabled then nil else true) -- may be fainter, see tests/support/contrast
	end
	local root, body = Ui.pressable(own, function()
		if enabled and not busy then
			onPress(button)
		elseif not enabled then
			if not face:FindFirstChild("Waking") then
				Bridge.sound:Fire("error")
			end
			button.shake()
		end
	end)
	function button.shake()
		root:SetAttribute("Shake", os.clock())
	end
	lip.Parent = body
	face.Parent = body
	root.MouseButton1Down:Connect(function()
		face.Position = UDim2.fromOffset(0, LIP - 1)
	end)
	local function lift()
		face.Position = UDim2.new()
	end
	root.MouseButton1Up:Connect(lift)
	root.MouseLeave:Connect(lift)

	button.root, button.label, button.face = root, label, face
	function button.setText(value: string)
		label.Text = value
	end
	function button.setTone(value: string)
		currentTone = value
		paint()
	end
	function button.setTint(value: string, vivid: boolean?)
		local tone = Theme.tones[value]
		tint = {
			face = if vivid then Ui.under(tone.face) else Ui.under(tone.lip),
			lip = if vivid then tone.lip else tone.lip:Lerp(Theme.ink, 0.5),
			text = Theme.light,
		}
		paint()
	end
	function button.setEnabled(value: boolean)
		enabled = value
		paint()
	end
	function button.setBusy(value: boolean)
		busy = value
		paint()
	end
	paint()
	return button
end

-- Grey for so many seconds while it fills up, then ready to be pressed.
function Ui.wakes(button: Button, seconds: number?)
	local mine = os.clock()
	button.root:SetAttribute("Wakes", mine)
	local old = button.face:FindFirstChild("Waking")
	if old then
		old:Destroy()
	end
	button.setEnabled(not seconds)
	if not seconds then
		return
	end
	local fill = Ui.frame({
		Name = "Waking",
		Size = UDim2.new(0, 0, 0, 8),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.amber,
		ZIndex = 3,
		Parent = button.face,
	})
	Ui.tween(fill, seconds, { Size = UDim2.new(1, 0, 0, 8) })
	task.delay(seconds, function()
		if button.root.Parent and button.root:GetAttribute("Wakes") == mine then
			fill:Destroy()
			button.setEnabled(true)
			Motion.burst(button.root, Theme.spark)
		end
	end)
end

---------------------------------------------------------------- surfaces and widgets

-- Plain dark card with cut corners.
function Ui.card(props: Props?, children: Children?): Frame
	local edge = Ui.stroke(4, Theme.paper) :: UIStroke
	local f = Ui.frame({ BackgroundColor3 = Theme.paper }, { edge })
	f:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		edge.Color = f.BackgroundColor3
	end)
	return apply(f, props, children)
end
-- Small dark pill for a value over any background.
function Ui.pill(text: string, size: number, color: Color3, props: Props?): (Frame, TextLabel)
	local label = Ui.label(text, size, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 2)
	local pill = Ui.frame({
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size + 10),
		BackgroundColor3 = color,
	}, { Ui.stroke(2.5), Ui.pad(0, 11), label })
	return apply(pill, props), label
end

export type Bar = { root: Frame, set: (number, string?) -> (), setColor: (Color3) -> () }
function Ui.bar(color: Color3, props: Props?, textSize: number?): Bar
	local fill = Ui.frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = color })
	local label = Ui.label("", textSize or 18, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	}, 2)
	local root = Ui.frame({
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundColor3 = Theme.soilDark,
	}, {
		Ui.stroke(3),
		Ui.frame({ Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4) }, { fill }),
		label,
	})
	apply(root, props)
	local flow = Motion.spring(fill, 0, 1.6, 0.7, function(value)
		fill.Size = UDim2.fromScale(math.clamp(value, 0, 1), 1)
		fill.Visible = value > 0.005
	end)
	local first = true
	return {
		root = root,
		set = function(fraction: number, text: string?)
			if first then
				first = false
				flow.set(fraction)
			else
				flow.to(fraction)
			end
			label.Text = text or ""
		end,
		setColor = function(value: Color3)
			fill.BackgroundColor3 = value
		end,
	}
end

-- Roblox measures an automatic canvas while the window is still springing open, and may stay with what it saw then: a
-- list that does not scroll until it is opened again. So its length is also written down here, by its layout.
local function measured(list: ScrollingFrame, layout: any)
	local pad = list:FindFirstChildWhichIsA("UIPadding") :: any
	local around = if pad then pad.PaddingTop.Offset + pad.PaddingBottom.Offset else 0
	local function write()
		local scale = 1
		local at: Instance? = list
		while at and at:IsA("GuiObject") do
			local zoom = at:FindFirstChildWhichIsA("UIScale") :: any
			scale *= if zoom then zoom.Scale else 1
			at = at.Parent
		end
		if scale > 0.05 then
			local tall = math.ceil(layout.AbsoluteContentSize.Y / scale) + around
			if math.abs(list.CanvasSize.Y.Offset - tall) >= 1 then
				list.CanvasSize = UDim2.fromOffset(0, tall)
			end
		end
	end
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(write)
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(write)
end

-- Vertical scroll area whose canvas grows with its layout.
function Ui.scroll(props: Props?, children: Children?): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Size = UDim2.fromScale(1, 1)
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.ScrollBarThickness = 10
	s.ScrollBarImageColor3 = Theme.soilLight
	s.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	s.Selectable = false
	apply(s, props, children)
	local layout = s:FindFirstChildWhichIsA("UIListLayout") or s:FindFirstChildWhichIsA("UIGridLayout")
	if layout and s.AutomaticCanvasSize == Enum.AutomaticSize.Y then
		measured(s, layout)
	end
	return s
end

export type Toggle = { root: TextButton, set: (boolean) -> () }
function Ui.toggle(initial: boolean, props: Props?, onChange: (boolean) -> ()): Toggle
	local on = initial
	local height = if View.compact then 48 else 38
	local knob = Ui.frame({
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(height - 8, height - 8),
		BackgroundColor3 = Theme.light,
	}, { Ui.stroke(2.5) })
	local track = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(height * 2, height),
	}, { Ui.stroke(3), knob })
	track.BackgroundTransparency = 0
	local function paint(animate: boolean)
		local goal = UDim2.new(if on then 0.5 else 0, 4, 0.5, 0)
		track.BackgroundColor3 = if on then Theme.tones.honey.face else Theme.tones.stone.face
		if animate then
			Ui.tween(knob, 0.15, { Position = goal })
		else
			knob.Position = goal
		end
	end
	local own = table.clone(props or {})
	own.Size = own.Size or UDim2.fromOffset(height * 2 + 8, View.touch)
	local root, body = Ui.pressable(own, function()
		on = not on
		paint(true)
		onChange(on)
	end)
	track.Parent = body
	paint(false)
	return {
		root = root,
		set = function(value: boolean)
			if value ~= on then
				on = value
				paint(false)
			end
		end,
	}
end

-- A box to tick with its words beside it, in `ink` on paper; pressing either changes it.
function Ui.checkbox(
	text: string,
	initial: boolean,
	props: Props?,
	onChange: (boolean) -> (),
	ink: Color3?
): TextButton
	local on = initial
	local side = if View.compact then 42 else 34
	local function stroke(x: number, y: number, length: number, turn: number): Frame
		return Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, y),
			Size = UDim2.fromScale(length, 0.17),
			Rotation = turn,
			BackgroundColor3 = Theme.white,
		})
	end
	local tick = Ui.frame({ Name = "Tick", Size = UDim2.fromScale(1, 1) }, {
		stroke(0.32, 0.58, 0.38, 45),
		stroke(0.59, 0.48, 0.64, -50),
	})
	local box = Ui.frame({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 4, 0.5, 0),
		Size = UDim2.fromOffset(side, side),
		BackgroundColor3 = Theme.white,
	}, { Ui.stroke(3), tick })
	local function paint()
		tick.Visible = on
		box.BackgroundColor3 = if on then Theme.tones.honey.face else Theme.soilDark
	end
	local root, body = Ui.pressable(props, function()
		on = not on
		paint()
		onChange(on)
	end)
	box.Parent = body
	Ui.fit(text, 24, {
		Position = UDim2.new(0, side + 14, 0.5, -15),
		Size = UDim2.new(1, -side - 16, 0, 30),
		TextColor3 = ink or Theme.text,
		Parent = body,
	})
	paint()
	return root
end

function Ui.input(placeholder: string, props: Props?, onSubmit: ((string) -> ())?): TextBox
	local box = Instance.new("TextBox")
	box.BackgroundColor3 = Theme.soilDark
	box.BorderSizePixel = 0
	box.ClearTextOnFocus = false
	box.FontFace = Theme.display
	box.PlaceholderText = placeholder
	box.PlaceholderColor3 = Theme.soilLight
	box.Text = ""
	box.TextColor3 = Theme.text
	box.TextSize = 22
	box.TextTruncate = Enum.TextTruncate.AtEnd
	box.Size = UDim2.new(1, 0, 0, View.touch)
	Ui.stroke(3, Theme.soilLight).Parent = box
	Ui.pad(0, 14).Parent = box
	apply(box, props)
	if onSubmit then
		box.FocusLost:Connect(function(entered: boolean)
			if entered then
				onSubmit(box.Text)
			end
		end)
	end
	return box
end

-- Removes every element but layout helpers.
function Ui.clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end
return Ui
