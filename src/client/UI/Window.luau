--!strict
-- The one big panel. A screen declares its tabs and fills a body; the window owns the frame, tabs, wallet and clean-up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local State = require(Client.State)
local Bridge = require(Client.Bridge)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Tab = { id: string, label: string, icon: string }
export type Context = {
	body: Frame, -- empty and padded; rebuilt on every tab change
	width: number, -- of the body, in virtual pixels
	height: number,
	tab: string,
	detail: any?, -- passed to Bridge.open
	trove: Trove.Trove, -- cleaned on tab change and close
	observe: (string, (any) -> ()) -> (),
	tick: (() -> ()) -> (), -- runs now and four times a second
	select: (string) -> (), -- switch tab
	close: () -> (),
}
export type Screen = {
	title: string,
	icon: string,
	tabs: { Tab }?,
	width: number?, -- desktop size; phones always use the whole screen
	height: number?,
	build: (Context) -> (),
}
export type Window = { root: Frame, tab: () -> string, select: (string) -> (), close: () -> () }

local HEADER = 72
local RAIL = 158
local PAD = 14
local TICK = 0.25

local function walletPill(icon: string, color: Color3): (Frame, TextLabel)
	local label = Ui.label("0", 24, {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 40),
		TextColor3 = color,
		TextTruncate = Enum.TextTruncate.None,
		LayoutOrder = 2,
	}, 2.5)
	local pill = Ui.frame({
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 42),
		BackgroundColor3 = Theme.soilDark,
	}, {
		Ui.round(),
		Ui.stroke(3),
		Ui.pad(0, 16, 0, 8),
		Ui.list("x", 6),
		Icons.at(icon, 36, { LayoutOrder = 1 }),
		label,
	})
	return pill, label
end

local Window = {}

function Window.open(layer: Instance, screen: Screen, tab: string?, detail: any?, onClosed: () -> ()): Window
	local frameTrove = Trove.new()
	local tabTrove: Trove.Trove? = nil
	local tabs: { Tab } = screen.tabs or {}
	local current = tab or (if #tabs > 0 then tabs[1].id else "")
	local closed = false

	local width = if View.compact then View.width - 20 else math.min(screen.width or 1220, View.width - 60)
	local height = if View.compact then View.height - 20 else math.min(screen.height or 740, View.height - 70)

	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Selectable = false
	shade.Modal = true -- frees the mouse when the camera has locked it
	shade.BackgroundColor3 = Color3.fromRGB(24, 14, 8)
	shade.BackgroundTransparency = 0.45
	shade.Size = UDim2.fromScale(1, 1)
	shade.Parent = layer
	frameTrove:add(shade)

	local pop = Instance.new("UIScale")
	local panel = Ui.frame({
		Name = "Panel",
		Active = true, -- clicks inside must not reach the shade
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = Theme.white,
	}, { Ui.corner(26), Ui.stroke(4), Ui.gradient(Theme.soilLight, Theme.soil), pop })

	Ui.frame({
		Name = "Icon",
		Position = UDim2.fromOffset(if View.compact then 8 else -18, if View.compact then 2 else -26),
		Size = UDim2.fromOffset(if View.compact then 68 else 104, if View.compact then 68 else 104),
		ZIndex = 5,
		Parent = panel,
	}, { Icons.view(screen.icon, nil, 0.1) })
	Ui.fit(screen.title, 42, {
		Position = UDim2.fromOffset(if View.compact then 86 else 96, 10),
		Size = UDim2.new(1, -640, 0, HEADER - 20),
		Parent = panel,
	}, 3.5)

	local wallet = Ui.frame({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -(View.touch + 26), 0, 0),
		Size = UDim2.fromOffset(460, HEADER),
		Parent = panel,
	}, { Ui.list("x", 12, { HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
	for _, currency in { "amber", "sugar" } do
		local pill, label = walletPill(currency, if currency == "amber" then Theme.amber else Theme.sugar)
		pill.Parent = wallet
		frameTrove:add(State.observe("me." .. currency, function(value: number)
			label.Text = Format.short(value)
		end))
	end

	local body = Ui.frame({
		Name = "Paper",
		Position = UDim2.fromOffset(if #tabs > 0 then RAIL else 12, HEADER),
		Size = UDim2.new(1, -(if #tabs > 0 then RAIL + 12 else 24), 1, -HEADER - 12),
		BackgroundColor3 = Theme.cream,
		ZIndex = 2,
		Parent = panel,
	}, { Ui.corner(18), Ui.stroke(3, Theme.soilDark), Ui.pad(PAD) })

	local self = {} :: Window
	local tabButtons: { [string]: (boolean) -> () } = {}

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
		clearTab()
		current = id
		for tabId, paint in tabButtons do
			paint(tabId == id)
		end
		local trove = Trove.new()
		tabTrove = trove
		local content = Ui.frame({ Name = "Content", Size = UDim2.fromScale(1, 1), Parent = body })
		screen.build({
			body = content,
			width = width - (if #tabs > 0 then RAIL + 12 else 24) - PAD * 2,
			height = height - HEADER - 12 - PAD * 2,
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
			select = function(other: string)
				detail = nil
				self.select(other)
			end,
			close = function()
				Bridge.open:Fire(nil)
			end,
		})
		detail = nil -- only meant for the first tab shown
	end

	function self.close()
		if closed then
			return
		end
		closed = true
		GuiService.SelectedObject = nil :: any
		clearTab()
		frameTrove:clean()
		onClosed()
	end

	if #tabs > 0 then
		local room = height - HEADER - 12
		local gap = 8
		local tall = math.min(92, (room - gap * (#tabs - 1)) / #tabs)
		local rail = Ui.frame({
			Name = "Tabs",
			Position = UDim2.fromOffset(12, HEADER),
			Size = UDim2.new(0, RAIL - 12, 1, -HEADER - 12),
			Parent = panel,
		}, { Ui.list("y", gap) })
		for i, t in tabs do
			local button, face = Ui.pressable(
				{ LayoutOrder = i, Size = UDim2.new(1, -8, 0, tall) },
				function()
					self.select(t.id)
				end
			)
			local icon = math.min(56, tall - 30)
			local plate = Ui.frame({
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.soilDark,
			}, {
				Ui.corner(16),
				Ui.stroke(3),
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
			tabButtons[t.id] = function(on: boolean)
				plate.BackgroundColor3 = if on then Theme.tones.honey.face else Theme.soilDark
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
	shade.Activated:Connect(function()
		Bridge.open:Fire(nil)
	end)
	frameTrove:add(panel)
	panel.Parent = layer
	self.root = panel
	function self.tab(): string
		return current
	end
	self.select(current)

	pop.Scale = 0.9
	Ui.tween(pop, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	if UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1 then
		GuiService.SelectedObject = close.root
	end
	return self
end
return Window
