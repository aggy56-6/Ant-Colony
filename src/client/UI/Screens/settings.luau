--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Palette = require(Shared.Config.Palette)
local Settings = require(Shared.Config.Settings)
local Actions = require(UI.Actions)
local Icons = require(UI.Icons)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local VOLUME_STEP = 0.1

local function current(key: string): any
	local value = State.me.settings[key]
	return if value == nil then Settings[key].default else value
end

local function general(ctx: Window.Context)
	local columns = if ctx.width > 820 then 2 else 1
	local rowHeight = View.touch + 24
	local grid = Ui.scroll({ Parent = ctx.body }, {
		Ui.grid(UDim2.fromOffset((ctx.width - 26 - 12 * (columns - 1)) / columns, rowHeight), 12),
		Ui.pad(4),
	})
	local order = 0
	local function row(icon: string, title: string, hint: string, room: number): Frame
		order += 1
		return Ui.card({ LayoutOrder = order, Parent = grid }, {
			Icons.at(icon, 54, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0) }) :: GuiObject,
			Ui.fit(title, 25, {
				Position = UDim2.new(0, 74, 0.5, -28),
				Size = UDim2.new(1, -84 - room, 0, 28),
			}),
			Ui.fit(hint, 21, {
				FontFace = Theme.body,
				TextColor3 = Theme.textDim,
				Position = UDim2.new(0, 74, 0.5, 2),
				Size = UDim2.new(1, -84 - room, 0, 24),
			}),
		})
	end
	local function volume(key: string, icon: string, title: string, hint: string)
		local room = View.touch * 2 + 90
		local card = row(icon, title, hint, room)
		local value = Ui.fit("", 25, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -room / 2 - 4, 0.5, 0),
			Size = UDim2.fromOffset(70, 28),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = card,
		})
		for _, side in { -1, 1 } do
			Ui.button(if side < 0 then "-" else "+", "dew", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, if side > 0 then -8 else -room + View.touch, 0.5, 0),
				Size = UDim2.fromOffset(View.touch, View.touch),
				TextSize = 32,
				Parent = card,
			}, function()
				Actions.setting(
					key,
					math.clamp(math.round((current(key) + side * VOLUME_STEP) * 10) / 10, 0, 1)
				)
			end)
		end
		ctx.observe("me.settings", function()
			value.Text = string.format("%d%%", math.round(current(key) * 100))
		end)
	end
	local function switch(key: string, icon: string, title: string, hint: string)
		local card = row(icon, title, hint, 120)
		local toggle = Ui.toggle(current(key), {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Parent = card,
		}, function(on)
			Actions.setting(key, on)
		end)
		ctx.observe("me.settings", function()
			toggle.set(current(key))
		end)
	end
	volume("music", "night", "Music", "Garden ambience")
	volume("sfx", "event", "Sounds", "Bites, clicks and coins")
	switch("lowDetail", "speed", "Low detail", "Smoother on older phones")
	switch("showHealth", "heart", "Health bars", "Over soldiers and bosses")
	switch("cameraShake", "mandibles", "Camera shake", "When big things hit")
	switch("notifications", "quests", "Tips and news", "Small messages on top")
end

local function identity(ctx: Window.Context)
	local me = State.me
	local name, color, emblem = me.identity.name, me.identity.color, me.identity.emblem
	local canRename = me.passes.custom_colony == true
	local flagWidth = 270
	local preview = Ui.card({ Size = UDim2.new(0, flagWidth, 1, 0), Parent = ctx.body })
	local cloth = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 18),
		Size = UDim2.fromOffset(200, 150),
		BackgroundColor3 = Palette.colony[color] or Palette.neutral,
		Parent = preview,
	}, { Ui.corner(16), Ui.stroke(4) })
	local emblemHolder = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(120, 120),
		Parent = cloth,
	})
	local title = Ui.fit(name, 26, {
		Position = UDim2.fromOffset(12, 178),
		Size = UDim2.new(1, -24, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = preview,
	})

	local area = Ui.scroll({
		Position = UDim2.fromOffset(flagWidth + 14, 0),
		Size = UDim2.new(1, -flagWidth - 14, 1, 0),
		Parent = ctx.body,
	}, { Ui.list("y", 8), Ui.pad(4, 6, 6, 4) })
	Ui.label("Colony name", 23, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 28), Parent = area })
	local line = Ui.frame({ LayoutOrder = 2, Size = UDim2.new(1, 0, 0, View.touch), Parent = area })
	local input = Ui.input("Colony name", {
		Text = name,
		TextEditable = canRename,
		Size = UDim2.new(1, if canRename then -4 else -190, 1, -4),
		Position = UDim2.fromOffset(2, 2),
		Parent = line,
	})
	if not canRename then
		Ui.button("Unlock", "honey", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(172, View.touch),
			Parent = line,
		}, function()
			Bridge.open:Fire("premium")
		end)
	end
	input:GetPropertyChangedSignal("Text"):Connect(function()
		name = input.Text
		title.Text = name
	end)

	-- all ten fit on one row
	local across = #Palette.colony
	local swatch = math.min(View.touch + 2, math.floor((ctx.width - flagWidth - 44) / across) - 10)
	local function pickGrid(order: number, count: number): Frame
		local rows = math.ceil(count / across)
		return Ui.frame({
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, rows * (swatch + 10) + 4),
			Parent = area,
		}, { Ui.grid(UDim2.fromOffset(swatch, swatch), 10), Ui.pad(4) })
	end
	local strokes: { [any]: UIStroke } = {}
	local function paint()
		cloth.BackgroundColor3 = Palette.colony[color] or Palette.neutral
		Ui.clear(emblemHolder)
		Icons.emblem(emblem, Theme.cream, { Parent = emblemHolder })
		for key, stroke in strokes do
			local on = key == color or key == emblem
			stroke.Color = if on then Theme.tones.honey.face else Theme.ink
			stroke.Thickness = if on then 6 else 3
		end
	end
	Ui.label("Colour", 23, { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 28), Parent = area })
	local colors = pickGrid(4, #Palette.colony)
	for i, value in Palette.colony do
		local _, body = Ui.pressable({ LayoutOrder = i, Parent = colors }, function()
			color = i
			paint()
		end)
		local stroke = Ui.stroke(3) :: UIStroke
		strokes[i] = stroke
		Ui.frame(
			{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = value, Parent = body },
			{ Ui.corner(14), stroke }
		)
	end
	Ui.label("Emblem", 23, { LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 28), Parent = area })
	local emblems = pickGrid(6, #Palette.emblems)
	for i, id in Palette.emblems do
		local _, body = Ui.pressable({ LayoutOrder = i, Parent = emblems }, function()
			emblem = id
			paint()
		end)
		local stroke = Ui.stroke(3) :: UIStroke
		strokes[id] = stroke
		Ui.frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.soilLight, Parent = body }, {
			Ui.corner(14),
			stroke,
			Icons.emblem(id, Theme.cream, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.8, 0.8),
			}),
		})
	end
	Ui.button("Save flag", "leaf", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -12),
		Size = UDim2.new(1, -24, 0, View.touch + 4),
		TextSize = 28,
		Parent = preview,
	}, function(button)
		Actions.send(button, function()
			Bridge.sound:Fire("reward")
			Bridge.toast:Fire("good", "Your new flag is flying")
		end, "SetIdentity", name:sub(1, 60), color, emblem)
	end)
	paint()
end

return {
	title = "Settings",
	icon = "settings",
	width = 1080,
	tabs = {
		{ id = "general", label = "General", icon = "settings" },
		{ id = "colony", label = "My Flag", icon = "flag" },
	},
	build = function(ctx: Window.Context)
		if ctx.tab == "colony" then
			identity(ctx)
		else
			general(ctx)
		end
	end,
} :: Window.Screen
