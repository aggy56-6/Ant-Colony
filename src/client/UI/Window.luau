--!strict
-- The one big panel. A screen declares its tabs and fills a body; the window owns the frame, tabs, wallet and clean-up.
-- It comes in three styles, so that not every menu looks the same:
--   tunnel    what runs the colony: dark earth, the content in a tunnel full of light, tabs in the ground below
--   shop      where things are bought: under the surface, tabs are rooms down a shaft on the left
--   matchbox  what is collected and won: no frame, index cards for tabs over a dark tray of printed labels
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
local Earth = require(script.Parent.Earth)
local Icons = require(script.Parent.Icons)
local Letters = require(script.Parent.Letters)
local Marks = require(script.Parent.Marks)
local Motion = require(script.Parent.Motion)
local Plus = require(script.Parent.Plus)
local Scenery = require(script.Parent.Scenery)
local TextFit = require(script.Parent.TextFit)
local Theme = require(script.Parent.Theme)
local Tap = require(script.Parent.Tap)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Tab = {
	id: string,
	label: string,
	icon: string,
	tint: Color3?, -- while it is open, instead of amber
	note: { path: string, text: () -> string }?, -- a few characters in its corner, read again when that state changes
	done: (() -> number)?, -- 0 to 1: how far one is there, as a line along its foot; read together with `note`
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
export type Style = "tunnel" | "shop" | "matchbox"
export type Screen = {
	title: string,
	style: Style?, -- tunnel when nothing is said
	icon: string,
	tabs: { Tab }?,
	width: number?, -- desktop size, when it needs less than View.windowWidth
	height: number?,
	tabOf: ((any) -> string?)?, -- the tab that shows a detail
	bare: boolean?, -- covers the whole wall itself, so no light goes behind it
	spends: string?, -- the currency paid with here; its counter is the big one
	build: (Context) -> (),
}
export type Window = {
	root: Frame,
	tab: () -> string,
	select: (string) -> (),
	close: (instant: boolean?) -> (),
}

type Room = { left: number, top: number, right: number, bottom: number } -- around the content, in the window's own pixels
local HEADER = 72
local RAIL = 172 -- the rooms on the left of a shop
local FOOT = 92 -- the ground below a tunnel, with the tabs in it
local CARDS = 58 -- index cards
-- Upright: Sugar and Amber lie beside Roblox's buttons, the title and the X under them, and tabs are squares with
-- their picture over the word. Those of a shop are in the ground too: a shaft on the left would take a third of it.
local STACK = 90 -- such a tab
local SIDE = 8 -- beside the content
local ROBLOX = 116 -- real pixels that Roblox's own buttons take at the top left of a phone
local PAD = 12
local TICK = 0.25
local PER_FRAME = 3 -- jobs of `later` done in one frame
local DIM = 0.45
local DEEP = 0.22 -- behind a matchbox, whose head has no ground of its own
local LEAVE = 0.18 -- seconds to drop out of sight
local function head(): number
	return if View.upright then View.top + View.touch + 10 else HEADER
end
local function room(style: Style, tabs: boolean): Room
	if View.upright then
		if style == "matchbox" then
			return { left = SIDE, top = head() + (if tabs then STACK else 0) + 8, right = SIDE, bottom = SIDE }
		end
		return { left = SIDE, top = head() + 6, right = SIDE, bottom = if tabs then STACK + 26 else 16 }
	elseif style == "shop" then
		return { left = if tabs then RAIL + 12 else 12, top = HEADER + 12, right = 12, bottom = 12 }
	elseif style == "matchbox" then
		return { left = 10, top = HEADER + (if tabs then CARDS else 0) + 10, right = 10, bottom = 10 }
	end
	return { left = 14, top = HEADER + 6, right = 14, bottom = if tabs then FOOT else 20 }
end

local function purse(icon: string, big: boolean): (Frame, TextLabel)
	local label = Ui.label("0", if big then 36 else 26, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 44),
		TextColor3 = Theme.light,
		TextTruncate = Enum.TextTruncate.None,
		LayoutOrder = 2,
	})
	return Ui.frame({
		Name = "Wallet",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 48),
	}, {
		Ui.list("x", 6),
		Marks.at(icon, if big then 40 else 30, { LayoutOrder = 1 }),
		label,
	}),
		label
end

-- What colour a tab in the ground has, by its picture; the rest take turns.
local TINTS: { [string]: string } = {
	picnic = "leaf",
	flag = "dew",
	soldier = "berry",
	event = "plum",
	shovel = "bark",
	prestige = "honey",
	gift = "plum",
	quests = "leaf",
	clock = "dew",
	queens = "plum",
	supercolony = "plum",
	trophy = "honey",
	worker = "bark",
	research = "leaf",
	settings = "dew",
	help = "honey",
	book = "leaf",
	home = "honey",
	["m:leaves"] = "leaf",
	["m:seeds"] = "leaf",
	sell = "honey",
	stash = "bark",
	robux = "berry",
	speed = "dew",
	sugar = "dew",
	amber = "honey",
	starter = "berry",
	egg = "honey",
}
local TURNS = { "honey", "leaf", "dew", "plum", "berry", "bark" }
local BADGE = 32 -- what a red number takes at the end of a tab
-- A red badge that counts what waits behind a tab. It stands right of the words, which make room for it, or on the
-- picture where there is one. Returns its clean-up.
local function mark(plate: Frame, words: TextLabel, picture: boolean, waiting: () -> number): thread
	local size = words.Size
	local label = Ui.fit("", 20, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 5,
	})
	local dot = Ui.frame({
		Name = "Mark",
		AnchorPoint = if picture then Vector2.zero else Vector2.new(1, 0.5),
		Position = if picture then UDim2.fromOffset(0, 2) else UDim2.new(1, -7, 0.5, 0),
		Size = UDim2.fromOffset(28, 26),
		BackgroundColor3 = Theme.rust,
		Visible = false,
		ZIndex = 4,
		Parent = plate,
	}, { label })
	local throb = Instance.new("UIScale")
	throb.Parent = dot
	Motion.pulse(throb, 0.12)
	return task.spawn(function()
		while true do
			local n = waiting()
			dot.Visible = n > 0
			words.Size = if n > 0 and not picture then size - UDim2.fromOffset(BADGE, 0) else size
			label.Text = tostring(n)
			task.wait(TICK)
		end
	end)
end

-- The ground of a shop, from the grass down: layers of earth with stones in them, so that it is no black hole.
local STRATA = {
	Color3.fromRGB(116, 63, 40),
	Color3.fromRGB(104, 57, 38),
	Color3.fromRGB(92, 50, 35),
	Color3.fromRGB(80, 44, 32),
}
local STONES =
	{ { 0.05, 0.1, 30 }, { 0.44, 0.05, 20 }, { 0.93, 0.17, 34 }, { 0.68, 0.36, 24 }, { 0.3, 0.45, 32 } }
local MORE_STONES =
	{ { 0.985, 0.6, 26 }, { 0.1, 0.72, 24 }, { 0.55, 0.8, 34 }, { 0.8, 0.94, 28 }, { 0.25, 0.95, 22 } }
local function strata(panel: Frame, width: number, height: number, header: number)
	local x, wide, tall = 12, width - 24, height - header - 14
	local each = tall / #STRATA
	local ground = Ui.frame({
		Name = "Ground",
		Position = UDim2.fromOffset(x, header),
		Size = UDim2.fromOffset(wide, tall),
		Parent = panel,
	})
	for i, color in STRATA do
		Ui.frame({
			Position = UDim2.fromOffset(0, (i - 1) * each),
			Size = UDim2.new(1, 0, 0, each + 1),
			BackgroundColor3 = color,
			Parent = ground,
		})
		if i > 1 then
			Earth.edge(
				ground,
				4,
				(i - 1) * each,
				wide - 8,
				-1,
				{ rough = 6, z = 1, color = color, rim = color }
			)
		end
	end
	for _, list in { STONES, MORE_STONES } do
		for _, at in list do
			local size = at[3]
			local layer = math.min(#STRATA, math.floor(at[2] * #STRATA) + 1)
			Ui.slab(Ui.shade(STRATA[layer], 0.05), 5, {
				Name = "Stone",
				Position = UDim2.new(at[1], -size / 2, at[2], 0),
				Size = UDim2.fromOffset(size, size * 0.4),
				ZIndex = 3,
				Parent = ground,
			})
		end
	end
end

local SKY = Color3.fromRGB(84, 98, 110)
local WALLET = 400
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
	shade.BackgroundColor3 = Theme.ink
	local dim = if screen.style == "matchbox" then DEEP else DIM
	shade.BackgroundTransparency = dim
	shade.Size = UDim2.fromScale(1, 1)
	shade.Parent = layer
	frameTrove:add(shade)

	local style: Style = screen.style or "tunnel"
	local upright = View.upright
	local HEADER = head()
	local around = room(style, #tabs > 0)
	local bodyWidth, bodyHeight = width - around.left - around.right, height - around.top - around.bottom

	local pop = Instance.new("UIScale")
	pop.Scale = zoom
	local panel = Ui.frame({
		Name = "Panel",
		Active = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, View.windowY),
		Size = UDim2.fromOffset(width, height),
	}, { pop })
	Ui.floor(panel) -- or clicks inside would reach the shade

	if style == "matchbox" then
		local top = around.top - (if upright then 8 else 10)
		if upright then -- it fills the screen, so its head needs a ground: the yard would shine through the words
			Ui.slab(Theme.ink, 16, { Name = "Earth", Parent = panel })
		end
		Ui.slab(Theme.ink, 8, {
			Name = "Tray",
			Position = UDim2.fromOffset(8, top + 8),
			Size = UDim2.new(1, -16, 1, -top - 16),
			Parent = panel,
		})
		-- its bottom is printed too, or the labels would lie in a dark hole
		local wide, tall = width - 24, height - top - 24
		local floor = Ui.frame({
			Name = "Print",
			Position = UDim2.fromOffset(12, top + 12),
			Size = UDim2.fromOffset(wide, tall),
			BackgroundColor3 = Theme.bands[1],
			Parent = panel,
		})
		if not Motion.plain then
			Scenery.rays(
				Color3.fromRGB(162, 76, 36),
				wide / tall,
				Vector2.new(0.5, 0.5),
				nil,
				{ Parent = floor }
			)
		end
		Ui.frame({ -- the tabs stand on it
			Position = UDim2.fromOffset(4, top - 2),
			Size = UDim2.new(1, -8, 0, 5),
			BackgroundColor3 = Theme.label,
			ZIndex = 3,
			Parent = panel,
		})
	else
		Ui.slab(Theme.rim, 16, { -- its lower edge catches the light
			Name = "Edge",
			Position = UDim2.fromOffset(16, 24),
			Size = UDim2.new(1, -32, 1, -32),
			Parent = panel,
		})
		Ui.slab(Theme.ink, 16, { Name = "Earth", Parent = panel })
	end
	if style == "shop" then
		strata(panel, width, height, HEADER)
		local sky = Ui.frame({
			Name = "Sky",
			Position = UDim2.fromOffset(0, 16),
			Size = UDim2.new(1, 0, 0, HEADER - 14),
			BackgroundColor3 = SKY,
			Parent = panel,
		}, {
			Ui.frame({ -- the cut corners of the slab, in the same blue
				Position = UDim2.fromOffset(16, 0),
				Size = UDim2.new(1, -32, 0, 0),
				BackgroundColor3 = SKY,
			}, { Ui.stroke(16, SKY) }),
		})
		Earth.edge(sky, 0, HEADER - 14, width, -1, { rough = 4 })
		if not View.compact then
			Earth.march(sky, 20, width - 90, HEADER - 18, { 15, 15, 17 })
		end
		if #tabs > 0 and upright then
			Ui.frame({
				Name = "Shaft",
				Position = UDim2.new(0, 12, 1, -around.bottom + 4),
				Size = UDim2.new(1, -24, 0, 6),
				BackgroundColor3 = Theme.clay,
				Parent = panel,
			})
		elseif #tabs > 0 then
			Ui.frame({
				Name = "Shaft",
				Position = UDim2.fromOffset(RAIL - 8, HEADER),
				Size = UDim2.new(0, 12, 1, -HEADER - 34),
				BackgroundColor3 = Theme.clay,
				Parent = panel,
			})
		end
	elseif style == "tunnel" and not screen.bare then
		local side = if upright then SIDE else 14
		local x, y, wide, tall = side, HEADER, width - side * 2, height - HEADER - around.bottom + 6
		Earth.light(
			{ Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(wide, tall), Parent = panel },
			Vector2.new(0.86, 0.42),
			90
		)
		Earth.edge(panel, x, y, wide, 1, { rough = 7, z = 1 })
		Earth.edge(panel, x, y + tall, wide, -1, { rough = 5, z = 1 })
		Earth.edge(panel, x, y, tall, 1, { upright = true, rough = 5, z = 1 })
		Earth.edge(panel, x + wide, y, tall, -1, { upright = true, rough = 5, z = 1 })
	end

	-- On a phone Roblox's own buttons lie over the top left corner.
	local corner = if upright then 20 else 28
	if View.compact and View.jump > 0 and not upright then
		corner = math.max(corner, (ROBLOX / View.scale - (View.width - width * zoom) / 2) / zoom)
	end
	local purses = 0
	local pocket = if upright then width - View.bar - 24 else WALLET
	local wallet = Ui.frame({
		Name = "Purses",
		AnchorPoint = Vector2.new(1, 0),
		Position = if upright then UDim2.new(1, -14, 0, 0) else UDim2.new(1, -(View.touch + 30), 0, 4),
		Size = UDim2.fromOffset(pocket, if upright then View.top else HEADER - 4),
		ZIndex = 4,
		Parent = panel,
	}, { Ui.list("x", if upright then 12 else 18, { HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
	local space = width - corner - (if upright then 0 else WALLET) - View.touch - 44
	local ceiling = if upright then View.top else 0 -- of the title
	if Letters.can(screen.title) then
		Letters.row(screen.title, math.min(42, 42 * space / Letters.width(screen.title, 42)), {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(corner, (ceiling + HEADER) / 2),
			ZIndex = 6,
			Parent = panel,
		})
	else
		Ui.title(screen.title, 46, "gold", {
			Position = UDim2.fromOffset(corner, ceiling + 10),
			Size = UDim2.fromOffset(space, HEADER - ceiling - 18),
			ZIndex = 6,
			Parent = panel,
		})
	end
	for _, currency in { "sugar", "amber" } do
		purses += 1
		local pill, label = purse(currency, screen.spends == currency)
		pill.LayoutOrder = purses
		pill.Parent = wallet
		if Plus.wanted(State.me) then
			local spot = Ui.frame({ LayoutOrder = 3, Size = UDim2.fromOffset(20, 32), Parent = pill })
			local hit = if upright then Vector2.new(View.touch, View.top) else Vector2.new(66, HEADER)
			Plus.button(currency :: any, 18, hit, {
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

	local body = Ui.frame({
		Name = "Paper",
		Position = UDim2.fromOffset(around.left, around.top),
		Size = UDim2.fromOffset(bodyWidth, bodyHeight),
		ZIndex = 4,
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
			width = bodyWidth - PAD * 2,
			height = bodyHeight - PAD * 2,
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
			Motion.arrive(
				content,
				if style == "shop" and not upright
					then Vector2.new(0, if down > 0 then 60 else -60)
					else Vector2.new(if down > 0 then 60 else -60, 0)
			)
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
		local gap = if style == "tunnel" then 6 else 8
		local down = style == "shop" and not upright
		local least = View.touch -- what a thumb still hits
		local picture = if down then 40 elseif style == "tunnel" and not upright then 50 else 38
		local lengths: { number } = {}
		local place, long
		if down then
			long = height - HEADER - 30
			local tall = math.clamp((long - gap * (#tabs - 1)) / #tabs, least, 78)
			for i = 1, #tabs do
				lengths[i] = tall
			end
			place = { Position = UDim2.fromOffset(12, HEADER + 14), Size = UDim2.fromOffset(RAIL - 20, long) }
		elseif upright then
			gap, long = 6, width - 24
			local wide = math.max(least, (long - gap * (#tabs - 1)) / #tabs)
			for i = 1, #tabs do
				lengths[i] = wide
			end
			place = {
				Position = if style == "matchbox"
					then UDim2.fromOffset(12, HEADER)
					else UDim2.new(0, 12, 1, -STACK - 10),
				Size = UDim2.fromOffset(long, STACK),
			}
		else
			long = width - (if style == "tunnel" then 48 else 12)
			local total = gap * (#tabs - 1)
			for i, t in tabs do
				local note = if t.note then TextFit.width("  " .. t.note.text(), 20) else 0
				lengths[i] = math.max(
					least,
					TextFit.width(t.label, 24) / TextFit.WIDE
						+ note
						+ 30
						+ picture
						+ (if t.mark then BADGE else 0)
				)
				total += lengths[i]
			end
			local by = (long - gap * (#tabs - 1)) / (total - gap * (#tabs - 1)) -- they fill the box
			for i, n in lengths do
				lengths[i] = n * by
			end
			place = if style == "tunnel"
				then {
					Position = UDim2.new(0, 24, 1, -FOOT + 14),
					Size = UDim2.fromOffset(long, FOOT - 28),
				}
				else { Position = UDim2.fromOffset(6, HEADER), Size = UDim2.fromOffset(long, CARDS) }
		end
		place = Ui.apply(place :: any, { Name = "Tabs", ZIndex = 5, Parent = panel } :: any)
		local crowded = (down or upright) and (least + gap) * #tabs - gap > long + 1 -- more than a phone has room for: they scroll
		local list = Ui.list(if down then "y" else "x", gap)
		if crowded and upright then
			local canvas = {
				ScrollingDirection = Enum.ScrollingDirection.X,
				AutomaticCanvasSize = Enum.AutomaticSize.None,
				CanvasSize = UDim2.fromOffset((least + gap) * #tabs - gap, 0),
			}
			Ui.apply(place :: any, canvas :: any)
		end
		local rail: any = if crowded then Ui.scroll(place, { list }) else Ui.frame(place, { list })
		if crowded then
			rail.ScrollBarThickness = 0
			reveal = function(at: number)
				local top = (at - 1) * (least + gap)
				if upright then
					local real = View.scale * zoom
					local left =
						math.clamp(rail.CanvasPosition.X / real, math.max(0, top + least - long), top)
					rail.CanvasPosition = Vector2.new(left * real, 0)
					return
				end
				rail.CanvasPosition =
					Vector2.new(0, math.clamp(rail.CanvasPosition.Y, math.max(0, top + least - long), top))
			end
		end
		local before = ""
		for i, t in tabs do
			local size = if down then UDim2.new(1, 0, 0, lengths[i]) else UDim2.new(0, lengths[i], 1, 0)
			local button, face = Ui.pressable({ LayoutOrder = i, Size = size }, function()
				self.select(t.id)
			end)
			local ground = style == "tunnel"
			local named = TINTS[t.icon] or TURNS[(i - 1) % #TURNS + 1]
			if named == before then -- never two alike side by side
				named = TURNS[(table.find(TURNS, named) :: number) % #TURNS + 1]
			end
			before = named
			local tone = Theme.tones[named]
			local bright, dull =
				t.tint or tone.light, if t.tint then t.tint:Lerp(Theme.ink, 0.62) else tone.lip
			local slab = Ui.slab(dull, 7)
			local left = if upright then 4 else picture + (if ground then 18 else 12)
			local words = Ui.fit(t.label, if upright then 20 else 24, {
				Position = if upright then UDim2.new(0, 3, 1, -38) else UDim2.fromOffset(left, 6),
				Size = if upright then UDim2.new(1, -6, 0, 34) else UDim2.new(1, -left - 6, 1, -12),
				TextXAlignment = if upright then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left,
				ZIndex = 2,
			})
			local plate = Ui.frame(
				{ Name = "Plate", Size = UDim2.fromScale(1, 1), Parent = face },
				{ slab :: GuiObject, words }
			)
			local hop = Instance.new("UIScale")
			local den: Frame?
			if ground and not upright then -- its picture stands in a lit hole
				den = Ui.slab(bright:Lerp(Theme.ink, 0.35), 5, {
					Name = "Den",
					Position = UDim2.fromOffset(11, 9),
					Size = UDim2.new(0, picture - 10, 1, -18),
					ZIndex = 1,
					Parent = plate,
				})
			end
			local drawing = Icons.at(t.icon, picture, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = if upright
					then UDim2.new(0.5, 0, 0, 6 + picture / 2)
					else UDim2.new(0, 7 + picture / 2, 0.5, 0),
				ZIndex = 2,
				Parent = plate,
			})
			hop.Parent = drawing
			local line: Frame?
			if t.done then
				line = Ui.frame({
					Name = "Done",
					Position = UDim2.new(0, if upright then 10 else left, 1, if upright then -8 else -11),
					Size = UDim2.new(1, if upright then -20 else -left - 14, 0, 5),
					BackgroundColor3 = Theme.ink,
					ZIndex = 2,
					Parent = plate,
				}, { Ui.frame({ Name = "Fill", BackgroundColor3 = bright, ZIndex = 2 }) })
				words.Size -= UDim2.fromOffset(0, if upright then 5 else 8)
			end
			button.Parent = rail
			local note = t.note
			if note then
				frameTrove:add(State.observe(note.path, function()
					words.Text = if upright then `{t.label} {note.text()}` else `{t.label}  {note.text()}`
					if line and t.done then
						(line :: any).Fill.Size = UDim2.fromScale(math.clamp(t.done(), 0, 1), 1)
					end
				end))
			end
			if t.mark then
				frameTrove:add(mark(plate, words, down or upright, t.mark))
			end
			local rise = Motion.spring(button, 0, 3, 0.4, function(value)
				if down then
					plate.Position = UDim2.fromOffset(value, 0)
				elseif style == "matchbox" then -- an index card that is pulled out
					plate.Position = UDim2.fromOffset(0, 10 - value)
				else -- it comes up out of the ground
					plate.Position = UDim2.fromOffset(0, -value)
				end
				hop.Scale = 1 + value / 9 * 0.14
			end)
			tabButtons[t.id] = function(on: boolean)
				rise.to(if on then 9 else 0)
				slab.BackgroundColor3 = if on then bright else dull
				words.TextColor3 = if on then Theme.ink else Theme.text
				if den then
					den.BackgroundColor3 = bright:Lerp(if on then Theme.white else Theme.ink, 0.35)
				end
				if line then
					(line :: any).Fill.BackgroundColor3 = if on then Theme.clay else bright
				end
			end
		end
	end

	local close = Ui.button("X", if style == "tunnel" then "dew" else "berry", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, if upright then View.top + 4 elseif View.compact then 2 else 10),
		Size = UDim2.fromOffset(View.touch, View.touch),
		TextSize = 32,
		ZIndex = 7,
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
		if not Tap.fresh() then
			return -- the tap that opened it
		elseif not pointer(input) or beside and not Ui.over(panel, input.Position) then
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
		Ui.tween(shade, 0.2, { BackgroundTransparency = dim })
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
