--!strict
-- The one big panel. A screen declares its tabs and fills a body; the window owns the frame, tabs, wallet and clean-up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local State = require(Client.State)
local Bridge = require(Client.Bridge)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Plus = require(script.Parent.Plus)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Tab = {
	id: string,
	label: string,
	icon: string,
	tone: string?, -- its own colour, from Theme.tones; otherwise it gets one by position
	sign: string?, -- letter or mark printed over the wall behind the content
	note: { path: string, text: () -> string }?, -- a few characters in its corner, read again when that state changes
	mark: (() -> number)?, -- how much waits there, for a red badge on the tab
}
export type Context = {
	body: Frame, -- empty and padded; rebuilt on every tab change
	width: number, -- of the body, in virtual pixels
	height: number,
	tab: string,
	detail: any?, -- passed to Bridge.open
	trove: Trove.Trove, -- cleaned on tab change and close
	observe: (string, (any) -> ()) -> (),
	tick: (() -> ()) -> (), -- runs now and four times a second
	later: (() -> ()) -> (), -- runs in one of the next frames, a few a frame: for what starts out of sight
	select: (string) -> (), -- switch tab
	close: () -> (),
}
export type Screen = {
	title: string,
	icon: string,
	tabs: { Tab }?,
	width: number?, -- desktop size, when it needs less than View.windowWidth
	height: number?,
	tabOf: ((any) -> string?)?, -- the tab that shows a detail
	bare: boolean?, -- covers the whole wall itself, so there is no point in decorating it
	spends: string?, -- the currency paid with here; its counter is the big one
	build: (Context) -> (),
}
export type Window = {
	root: Frame,
	tab: () -> string,
	select: (string) -> (),
	close: (instant: boolean?) -> (),
}

local HEADER = 72
local RAIL = 158
local LEAST_TAB = 66 -- height of a tab that a thumb still hits
local PAD = 14
local TICK = 0.25
local PER_FRAME = 3 -- jobs of `later` done in one frame
local DIM = 0.75 -- the game stays easy to see around the window
local LEAVE = 0.18 -- seconds to drop out of sight
local TAB_TONES = { "honey", "dew", "berry", "plum", "leaf", "bark" }

local function walletPill(icon: string, color: Color3, big: boolean): (Frame, TextLabel)
	local label = Ui.label("0", if big then 38 else 24, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, if big then 54 else 40),
		TextColor3 = color,
		TextTruncate = Enum.TextTruncate.None,
		LayoutOrder = 2,
	}, if big then 3.5 else 2.5)
	local pill = Ui.frame({
		Name = "Wallet",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, if big then 56 else 42),
		BackgroundColor3 = Theme.soilDark,
	}, {
		Ui.round(),
		if big then Ui.stroke(4, color) else Ui.stroke(3),
		Ui.pad(0, 16, 0, 8),
		Ui.list("x", 6),
		Icons.at(icon, if big then 52 else 36, { LayoutOrder = 1 }),
		label,
	})
	return pill, label
end

-- A red badge that counts what waits behind a tab. Returns its clean-up.
local function mark(plate: Frame, waiting: () -> number): thread
	local label = Ui.fit("", 20, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 5,
	}, 2)
	local throb = Instance.new("UIScale")
	local dot = Ui.frame({
		Name = "Mark",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 5, 0, -5),
		Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = Theme.tones.berry.face,
		Visible = false,
		ZIndex = 4,
		Parent = plate,
	}, { Ui.round(), Ui.stroke(3, Theme.white), label, throb })
	Motion.pulse(throb, 0.09, 1.1)
	return task.spawn(function()
		while true do
			local n = waiting()
			dot.Visible = n > 0
			label.Text = tostring(n)
			task.wait(TICK)
		end
	end)
end

local function usingGamepad(): boolean
	return UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1
end

local Window = {}

function Window.open(layer: Instance, screen: Screen, tab: string?, detail: any?, onClosed: () -> ()): Window
	local frameTrove = Trove.new()
	local tabTrove: Trove.Trove? = nil
	local tabs: { Tab } = screen.tabs or {}
	local suits = if screen.tabOf and detail ~= nil then screen.tabOf(detail) else nil
	local current = tab or suits or (if #tabs > 0 then tabs[1].id else "")
	local closed = false

	local zoom = View.windowZoom
	local width, height = View.windowWidth / zoom, View.windowHeight / zoom
	if not View.compact then
		width, height = math.min(screen.width or width, width), math.min(screen.height or height, height)
	end

	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Selectable = false
	shade.Modal = true -- frees the mouse when the camera has locked it
	shade.BackgroundColor3 = Color3.fromRGB(24, 14, 8)
	shade.BackgroundTransparency = DIM
	shade.Size = UDim2.fromScale(1, 1)
	shade.Parent = layer
	frameTrove:add(shade)

	local pop = Instance.new("UIScale")
	pop.Scale = zoom
	local panel = Ui.frame({
		Name = "Panel",
		Active = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, View.windowY),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = Theme.white,
	}, {
		Ui.corner(26),
		Ui.stroke(5),
		Ui.gradient(Theme.soil, Theme.soilDark),
		Art.rim(26, 4, 0.72) :: any,
		pop,
	})
	Ui.floor(panel) -- or clicks inside would reach the shade

	-- The strip: a rounded top, squared off at the bottom by a flat piece of the same colour.
	local tone = Theme.tones[Theme.headers[screen.icon] or "honey"]
	local strip = Ui.frame({
		Name = "Strip",
		Size = UDim2.new(1, 0, 0, HEADER),
		BackgroundColor3 = Theme.white,
		ClipsDescendants = true,
		Parent = panel,
	}, {
		Ui.corner(26),
		Ui.gloss(tone.light:Lerp(tone.face, 0.25), tone.face, tone.face),
		Ui.frame({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 27),
			BackgroundColor3 = tone.face,
			ZIndex = 0,
		}),
	})
	Art.bricks(strip, 19, width, HEADER - 7)
	Motion.drift(strip, 26, 9, 0.24)
	Ui.frame({ -- the strip's own shadow, so it reads as a thick slab
		Name = "Lip",
		Position = UDim2.fromOffset(0, HEADER - 7),
		Size = UDim2.new(1, 0, 0, 7),
		BackgroundColor3 = tone.lip,
		ZIndex = 2,
		Parent = panel,
	})
	Ui.frame({ -- and the light on its top edge
		Name = "Shine",
		Position = UDim2.fromOffset(24, 4),
		Size = UDim2.new(1, -48, 0, 3),
		BackgroundColor3 = Theme.white,
		BackgroundTransparency = 0.35,
		ZIndex = 2,
		Parent = panel,
	}, { Ui.round() })
	Motion.drips(panel, HEADER, if #tabs > 0 then RAIL else 12, width - 12, tone.lip, Theme.ink)
	Ui.frame({
		Position = UDim2.fromOffset(0, HEADER),
		Size = UDim2.new(1, 0, 0, 5),
		BackgroundColor3 = Theme.ink,
		ZIndex = 3,
		Parent = panel,
	})

	local badge = Ui.frame({
		Name = "Icon",
		Position = UDim2.fromOffset(if View.compact then 8 else -18, if View.compact then 2 else -26),
		Size = UDim2.fromOffset(if View.compact then 68 else 104, if View.compact then 68 else 104),
		ZIndex = 5,
		Parent = panel,
	}, { Icons.view(screen.icon, nil, 0.1) })
	Motion.bob(badge, 4)
	Ui.title(screen.title, 46, "silver", {
		Position = UDim2.fromOffset(if View.compact then 86 else 96, 10),
		Size = UDim2.new(1, -640, 0, HEADER - 18),
		ZIndex = 3,
		Parent = panel,
	}, 3.5)

	local wallet = Ui.frame({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -(View.touch + 26), 0, 0),
		Size = UDim2.fromOffset(460, HEADER),
		ZIndex = 4,
		Parent = panel,
	}, { Ui.list("x", 12, { HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
	for _, currency in { "amber", "sugar" } do
		local pill, label = walletPill(
			currency,
			if currency == "amber" then Theme.amber else Theme.sugar,
			screen.spends == currency
		)
		pill.Parent = wallet
		if Plus.wanted(State.me) then
			local spot = Ui.frame({ LayoutOrder = 3, Size = UDim2.fromOffset(32, 32), Parent = pill })
			Plus.button(currency :: any, 32, Vector2.new(66, HEADER), {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Parent = spot,
			})
		end
		local shown: number? = nil
		frameTrove:add(State.observe("me." .. currency, function(value: number)
			Motion.roll(label, shown or value, value, 0.5, function(n)
				label.Text = Format.short(math.floor(n))
			end)
			shown = value
		end))
	end

	-- Behind the content: a slow glow in the tab's colour, wallpaper, and specks of light rising through it.
	local air = Ui.frame({
		Name = "Air",
		Position = UDim2.fromOffset(if #tabs > 0 then RAIL else 12, HEADER + 14),
		Size = UDim2.new(1, -(if #tabs > 0 then RAIL + 12 else 24), 1, -HEADER - 26),
		Parent = panel,
	})
	local function toneOf(id: string): (string, string)
		for i, t in tabs do
			if t.id == id then
				return t.tone or TAB_TONES[(i - 1) % #TAB_TONES + 1], t.sign or "•"
			end
		end
		return Theme.headers[screen.icon] or "honey", "•"
	end
	local function decorate(id: string)
		local name, sign = toneOf(id)
		local own = Theme.tones[name]
		Ui.clear(air)
		if screen.bare then
			return
		end
		local mood = "mood:" .. name
		local deep = Theme.cream
		Motion.define(mood, { deep, deep:Lerp(own.lip, 0.8), deep, deep:Lerp(own.lip, 0.5) })
		local wall = Ui.frame({
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.white,
			ClipsDescendants = true,
			Parent = air,
		}, { Ui.corner(18), Ui.stroke(4, Theme.ink), Art.rim(18, 3, 0.45, own.face) :: any })
		Motion.flow(wall, mood, 11, 55)
		if not Motion.plain then
			Motion.pattern(wall, sign, 46, 0.93, width, height, true)
		end
		Motion.motes(wall, own.light, if View.compact then 6 else 10)
	end
	Art.studs(panel, tone.light, 13, HEADER)
	local body = Ui.frame({
		Name = "Paper",
		Position = UDim2.fromOffset(if #tabs > 0 then RAIL else 12, HEADER + 14),
		Size = UDim2.new(1, -(if #tabs > 0 then RAIL + 12 else 24), 1, -HEADER - 26),
		ZIndex = 2,
		Parent = panel,
	}, { Ui.pad(PAD) })

	local self = {} :: Window
	local tabButtons: { [string]: (boolean) -> () } = {}
	local reveal: ((number) -> ())? = nil -- scrolls to a tab, where they do not all fit

	local function clearTab()
		if tabTrove then
			tabTrove:clean()
			tabTrove = nil
		end
		Ui.clear(body)
	end

	function self.select(id: string)
		if closed then
			return
		end
		local function place(which: string): number
			for i, t in tabs do
				if t.id == which then
					return i
				end
			end
			return 0
		end
		local down = place(id) - place(current)
		clearTab()
		current = id
		decorate(id)
		for tabId, paint in tabButtons do
			paint(tabId == id)
		end
		if reveal then
			reveal(place(id))
		end
		local trove = Trove.new()
		tabTrove = trove
		local jobs: { () -> () }, done = {}, 0
		local worker: RBXScriptConnection? = nil
		trove:add(function()
			if worker then
				worker:Disconnect()
			end
		end)
		local function work()
			for _ = 1, PER_FRAME do
				done += 1
				jobs[done]()
				if done == #jobs then
					table.clear(jobs)
					done = 0
					(worker :: RBXScriptConnection):Disconnect()
					worker = nil
					break
				end
			end
		end
		local content = Ui.frame({ Name = "Content", Size = UDim2.fromScale(1, 1), Parent = body })
		screen.build({
			body = content,
			width = width - (if #tabs > 0 then RAIL + 12 else 24) - PAD * 2,
			height = height - HEADER - 26 - PAD * 2,
			tab = id,
			detail = detail,
			trove = trove,
			observe = function(path: string, fn: (any) -> ())
				trove:add(State.observe(path, fn))
			end,
			tick = function(fn: () -> ())
				fn()
				trove:add(task.spawn(function()
					while true do
						task.wait(TICK)
						fn()
					end
				end))
			end,
			later = function(job: () -> ())
				table.insert(jobs, job)
				worker = worker or RunService.Heartbeat:Connect(work)
			end,
			select = function(other: string)
				detail = nil
				self.select(other)
			end,
			close = function()
				Bridge.open:Fire(nil)
			end,
		})
		detail = nil -- only meant for the first tab shown
		Motion.cascade(content)
		if down ~= 0 then
			Motion.arrive(content, Vector2.new(0, if down > 0 then 60 else -60))
		end
		if usingGamepad() then
			GuiService.SelectedObject = nil :: any
			GuiService:Select(content)
		end
	end

	function self.close(instant: boolean?)
		if closed then
			return
		end
		closed = true
		GuiService.SelectedObject = nil :: any
		ContextActionService:UnbindAction("WindowTabs")
		if instant or Motion.still() then
			clearTab()
			panel:Destroy()
		else
			-- Everything live stops now; the picture of it drops away.
			if tabTrove then
				tabTrove:clean()
				tabTrove = nil
			end
			Bridge.sound:Fire("close")
			panel.Name = "Leaving"
			panel.Interactable = false
			Ui.tween(pop, LEAVE, { Scale = 0.8 * zoom })
			Ui.tween(panel, LEAVE, { Position = UDim2.new(0.5, 0, 0, View.windowY + View.height) })
			task.delay(LEAVE, function()
				panel:Destroy()
			end)
		end
		frameTrove:clean()
		onClosed()
	end

	Bridge.sound:Fire("open")
	if #tabs > 0 then
		local room = height - HEADER - 26
		local gap = 8
		local tall = math.min(92, (room - gap * (#tabs - 1)) / #tabs)
		local place = {
			Name = "Tabs",
			Position = UDim2.fromOffset(12, HEADER + 14),
			Size = UDim2.new(0, RAIL - 12, 1, -HEADER - 26),
			Parent = panel,
		}
		local crowded = tall < LEAST_TAB -- more tabs than a phone has room for: then they scroll
		tall = math.max(tall, LEAST_TAB)
		local rail: any = if crowded
			then Ui.scroll(place, { Ui.list("y", gap) })
			else Ui.frame(place, { Ui.list("y", gap) })
		if crowded then
			rail.ScrollBarThickness = 0
			reveal = function(at: number)
				local top = (at - 1) * (tall + gap)
				rail.CanvasPosition =
					Vector2.new(0, math.clamp(rail.CanvasPosition.Y, math.max(0, top + tall - room), top))
			end
		end
		for i, t in tabs do
			local button, face = Ui.pressable(
				{ LayoutOrder = i, Size = UDim2.new(1, -8, 0, tall) },
				function()
					self.select(t.id)
				end
			)
			local icon = math.min(56, tall - 30)
			local own = Theme.tones[toneOf(t.id)]
			local shade_ = Ui.gloss(Theme.soil, Theme.soilDark)
			local rim = Ui.stroke(3.5)
			local inner = Art.rim(16, 3, 0.7)
			local plate = Ui.frame({
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.white,
			}, {
				Ui.corner(16),
				rim,
				shade_,
				inner :: any,
				Icons.at(t.icon, icon, {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 5),
				}),
				Ui.fit(t.label, 20, {
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -5),
					Size = UDim2.new(1, -10, 0, 21),
					TextXAlignment = Enum.TextXAlignment.Center,
				}, 2.5),
			})
			plate.Parent = face
			button.Parent = rail
			local note = t.note
			if note then
				local pill, words = Ui.pill("", 18, Theme.ink, {
					Name = "Note",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -4, 0, 4),
					ZIndex = 3,
					Parent = plate,
				})
				pill.BackgroundTransparency = 0.25
				frameTrove:add(State.observe(note.path, function()
					words.Text = note.text()
				end))
			end
			if t.mark then
				frameTrove:add(mark(plate, t.mark))
			end
			local slide = Motion.spring(button, 0, 3, 0.4, function(value)
				plate.Position = UDim2.fromOffset(value, 0)
			end)
			tabButtons[t.id] = function(on: boolean)
				slide.to(if on then 8 else 0)
				shade_.Color = if on
					then Ui.glossy(own.light, own.face)
					else Ui.glossy(
						own.face:Lerp(Theme.soilDark, 0.42),
						own.lip:Lerp(Theme.soilDark, 0.3)
					);
				(rim :: UIStroke).Color = if on then Theme.white else Theme.ink
			end
		end
	end

	local close = Ui.button("X", "berry", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, if View.compact then 0 else 8),
		Size = UDim2.fromOffset(View.touch, View.touch),
		TextSize = 32,
		ZIndex = 6,
		Parent = panel,
	}, function()
		Bridge.open:Fire(nil)
	end)
	-- Only a press that begins and ends beside the window closes it; one that slips off its edge belongs to a drag.
	local beside = true
	local function pointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
	end
	frameTrove:add(UserInputService.InputBegan:Connect(function(input: InputObject)
		if pointer(input) then
			beside = not Ui.over(panel, input.Position)
		end
	end))
	shade.Activated:Connect(function(input: InputObject)
		if not pointer(input) or beside and not Ui.over(panel, input.Position) then
			Bridge.open:Fire(nil)
		end
	end)
	panel.Parent = layer
	self.root = panel
	function self.tab(): string
		return current
	end
	self.select(current)

	if not Motion.still() then
		Motion.arrive(panel, Vector2.new(0, 90))
		local open = Motion.spring(panel, 0.82, 2.6, 0.5, function(value)
			pop.Scale = value * zoom
		end)
		open.set(0.82)
		open.to(1)
		shade.BackgroundTransparency = 1
		Ui.tween(shade, 0.2, { BackgroundTransparency = DIM })
	end
	if usingGamepad() and not GuiService.SelectedObject then
		GuiService.SelectedObject = close.root -- a screen with nothing to select still needs a way out
	end
	-- Above the camera's use of the same buttons while the window is up.
	ContextActionService:BindActionAtPriority("WindowTabs", function(_, state, input)
		if state == Enum.UserInputState.Begin and #tabs > 1 then
			local at = 1
			for i, t in tabs do
				if t.id == current then
					at = i
				end
			end
			local step = if input.KeyCode == Enum.KeyCode.ButtonL1 then -1 else 1
			Bridge.sound:Fire("click")
			Bridge.did:Fire("tabs")
			self.select(tabs[(at - 1 + step) % #tabs + 1].id)
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1)
	return self
end
return Window
