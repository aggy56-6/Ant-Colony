--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Palette = require(Shared.Config.Palette)
local Settings = require(Shared.Config.Settings)
local Tips = require(Shared.Config.Tips)
local Walkthroughs = require(Shared.Config.Walkthroughs)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Icons = require(UI.Icons)
local Marks = require(UI.Marks)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local TipCard = require(UI.TipCard)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)
local Pointer = require(Client.World.Pointer)

local VOLUME_STEP = 0.1

local function current(key: string): any
	local value = State.me.settings[key]
	return if value == nil then Settings[key].default else value
end

local function general(ctx: Window.Context)
	local upright = View.upright
	local rowHeight = if upright
		then View.touch + 24
		else math.max(View.touch + 20, math.floor((ctx.height - 8) / 5) - 12)
	local listing = Ui.scroll({ Parent = ctx.body }, { Ui.list("y", 14), Ui.pad(4, 6, 6, 4) })
	local left = rowHeight + 14
	local order = 0
	local function row(icon: string, title: string, hint: string, room: number): Frame
		order += 1
		return Ui.card({
			LayoutOrder = order,
			Size = UDim2.new(1, -10, 0, rowHeight),
			BackgroundColor3 = Art.earth,
			Parent = listing,
		}, {
			Art.hole(icon, rowHeight, rowHeight) :: GuiObject,
			Ui.fit(title, 28, {
				Position = UDim2.new(0, left, 0.5, if hint == "" then -16 else -31),
				Size = UDim2.new(1, -left - room, 0, 32),
			}),
			Ui.fit(hint, 22, {
				TextColor3 = Theme.textDim,
				Position = UDim2.new(0, left, 0.5, 3),
				Size = UDim2.new(1, -left - room, 0, 25),
			}),
		})
	end
	local function volume(key: string, icon: string, title: string, hint: string)
		local room = View.touch * 2 + 270
		local meter = 200
		if upright then -- the words move aside for as long as it takes
			meter = 120
			room = View.touch * 2 + meter + 38
		end
		local card = row(icon, title, if upright then "" else hint, room)
		local level = Art.meter(Theme.light, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -room / 2, 0.5, -4),
			Size = UDim2.fromOffset(meter, 44),
			Parent = card,
		}, 24)
		for _, side in { -1, 1 } do
			local button = Ui.button("", "dew", {
				Name = if side < 0 then "Less" else "More",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(1, -room / 2 + side * (View.touch / 2 + meter / 2 + 16), 0.5, 0),
				Size = UDim2.fromOffset(View.touch, View.touch),
				Parent = card,
			}, function()
				Actions.setting(
					key,
					math.clamp(math.round((current(key) + side * VOLUME_STEP) * 10) / 10, 0, 1)
				)
			end)
			Marks.at(if side < 0 then "minus" else "plus", 30, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				ZIndex = 5,
				Parent = button.face,
			})
		end
		ctx.observe("me.settings", function()
			local value = current(key)
			level.set(value, if value > 0 then string.format("%d%%", math.round(value * 100)) else "Off")
		end)
	end
	local function switch(key: string, icon: string, title: string, hint: string)
		local card = row(icon, title, hint, 160)
		local toggle = Ui.toggle(current(key), {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -20, 0.5, 0),
			Parent = card,
		}, function(on)
			Actions.setting(key, on)
		end)
		ctx.observe("me.settings", function()
			toggle.set(current(key))
		end)
	end
	if State.me.derived.admin then
		order += 1
		local console = Ui.button("Owner console", "bark", {
			Name = "Owner",
			LayoutOrder = order,
			Size = UDim2.new(1, -8, 0, View.touch + 6),
			TextSize = 28,
			Parent = listing,
		}, function()
			Bridge.open:Fire("admin")
		end)
		Art.face(console, "queens", nil, View.touch - 12)
	end
	volume("music", "music", "Music", "Cheerful little tunes")
	volume("sfx", "sound", "Sounds", "Bites, clicks and birdsong")
	switch("lowDetail", "speed", "Low detail", "Smoother on older phones")
	switch("showHealth", "heart", "Health bars", "Over soldiers and bosses")
	switch("notifications", "calendar", "News", "Small messages on top")
	switch("tips", "book", "Show tips", "Handy tricks, one now and then")
	switch("offers", "gift", "Suggest passes", "A small card, now and then")
end

local function identity(ctx: Window.Context)
	local me = State.me
	local name, color, emblem = me.identity.name, me.identity.color, me.identity.emblem
	local canRename = me.passes.custom_colony == true
	-- Upright the flag flies over the choices, with its button beside it.
	local upright = View.upright
	local flagWidth = if upright then ctx.width - 10 else 310
	local clothHeight = math.min(180, ctx.height - View.touch - 110)
	local flagHeight = if upright then clothHeight + 86 else ctx.height - 10
	local preview = Art.banner({ width = flagWidth, height = flagHeight })
	preview.Position = UDim2.fromOffset(5, 5)
	preview.Parent = ctx.body
	Ui.frame({
		Name = "Pole",
		Position = UDim2.fromOffset(32, 14),
		Size = UDim2.new(0, 14, 1, if upright then -28 else -View.touch - 40),
		BackgroundColor3 = Theme.tones.bark.face,
		ZIndex = 3,
		Parent = preview,
	})
	local cloth = Ui.frame({
		Position = UDim2.fromOffset(44, 26),
		Size = UDim2.fromOffset(232, clothHeight),
		BackgroundColor3 = Theme.white,
		ZIndex = 4,
		Parent = preview,
	})
	Motion.sway(cloth, 1.6, 3.6)
	local emblemHolder = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(clothHeight - 34, clothHeight - 34),
		ZIndex = 3,
		Parent = cloth,
	})
	local title = Ui.fit(name, 32, {
		Position = UDim2.fromOffset(56, clothHeight + 32),
		Size = if upright then UDim2.fromOffset(220, 38) else UDim2.new(1, -72, 0, 38),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
		Parent = preview,
	})

	local area = Ui.scroll({
		Position = if upright
			then UDim2.fromOffset(0, flagHeight + 16)
			else UDim2.fromOffset(flagWidth + 14, 0),
		Size = if upright then UDim2.new(1, 0, 1, -flagHeight - 16) else UDim2.new(1, -flagWidth - 14, 1, 0),
		Parent = ctx.body,
	}, { Ui.list("y", 8), Ui.pad(4, 6, 6, 4) })
	Art.section("Colony name", nil, { LayoutOrder = 1, Parent = area })
	local line = Ui.frame({ LayoutOrder = 2, Size = UDim2.new(1, 0, 0, View.touch), Parent = area })
	local input = Ui.input("Colony name", {
		Text = name,
		TextEditable = canRename,
		Size = UDim2.new(1, if canRename then -4 else -190, 1, -4),
		Position = UDim2.fromOffset(2, 2),
		Parent = line,
	})
	if not canRename then
		Ui.button("Unlock", "bark", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(172, View.touch),
			Parent = line,
		}, function()
			Bridge.open:Fire("shop", { pass = "custom_colony" })
		end)
	end
	input:GetPropertyChangedSignal("Text"):Connect(function()
		name = input.Text
		title.Text = name
	end)

	local ACROSS = 5
	local swatchWidth = math.floor((ctx.width - (if upright then 0 else flagWidth) - 50) / ACROSS) - 10
	local swatch = if View.compact
		then View.touch
		else math.clamp(math.floor((ctx.height - View.touch - 180) / 4) - 10, 44, 76)
	local function pickGrid(order: number, count: number): Frame
		local rows = math.ceil(count / ACROSS)
		return Ui.frame({
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, rows * (swatch + 10) + 4),
			Parent = area,
		}, { Ui.grid(UDim2.fromOffset(swatchWidth, swatch), 10), Ui.pad(4) })
	end
	type Choice = { ring: UIStroke, tick: Frame, plate: Frame, color: Color3? }
	local choices: { [any]: Choice } = {}
	local function paint()
		local chosen = Art.muted(Palette.colony[color] or Palette.neutral)
		cloth.BackgroundColor3 = chosen
		Ui.clear(emblemHolder)
		Icons.emblem(emblem, Theme.ink, { Parent = emblemHolder })
		for key, choice in choices do
			local on = key == color or key == emblem
			choice.ring.Color = if on then Theme.light else Theme.ink
			choice.ring.Thickness = if on then 5 else 4
			choice.tick.Visible = on
			local tint = choice.color or (if on then chosen else Theme.soilLight)
			choice.plate.BackgroundColor3 = tint
		end
	end
	local function offer(key: any, order: number, parent: Frame, tint: Color3?, pick: () -> ()): Frame
		local _, body = Ui.pressable({ LayoutOrder = order, Parent = parent }, function()
			pick()
			paint()
		end)
		local ring = Ui.stroke(3) :: UIStroke
		local tick = Icons.at("yes", 34, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 6, 0, -6),
			ZIndex = 5,
		})
		local plate = Ui.frame(
			{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.white, Parent = body },
			{ ring :: any, tick }
		)
		choices[key] = { ring = ring, tick = tick, plate = plate, color = tint }
		return plate
	end
	Art.section("Colour", nil, { LayoutOrder = 3, Parent = area })
	local colors = pickGrid(4, #Palette.colony)
	for i, value in Palette.colony do
		offer(i, i, colors, Art.muted(value), function()
			color = i
		end)
	end
	Art.section("Emblem", nil, { LayoutOrder = 5, Parent = area })
	local emblems = pickGrid(6, #Palette.emblems)
	for i, id in Palette.emblems do
		local plate = offer(id, i, emblems, nil, function()
			emblem = id
		end)
		Icons.emblem(id, Theme.ink, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(swatch - 12, swatch - 12),
			ZIndex = 3,
			Parent = plate,
		})
	end
	Ui.button("Save flag", "leaf", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, if upright then 306 else 12, 1, if upright then -20 else -12),
		Size = UDim2.new(1, if upright then -326 else -24, 0, View.touch + 4),
		TextSize = 28,
		ZIndex = 5,
		Parent = preview,
	}, function(button)
		Actions.send(button, function()
			Bridge.sound:Fire("reward")
			Bridge.toast:Fire("good", "Your new flag is flying")
		end, "SetIdentity", name:sub(1, 60), color, emblem)
	end)
	paint()
end

-- Every convenience there is on this device, to look up; the ones the player has used are ticked.
local function tips(ctx: Window.Context)
	local kind: Tips.Kind = Pointer.kind()
	local list: { Tips.Tip } = {}
	for _, tip in Tips.list do
		if (tip.text :: any)[kind] then
			table.insert(list, tip)
		end
	end
	local _, _, count = Art.section("", nil, { Parent = ctx.body })
	local gap, tall = 14, 82
	local wide = if View.upright then ctx.width - 24 else math.floor((ctx.width - 24 - gap) / 2)
	local grid = Ui.grid(UDim2.fromOffset(wide, tall), gap)
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 1, -44),
		Parent = ctx.body,
	}, { grid, Ui.pad(4, 6, 8, 4) })
	local ticks: { [string]: Frame } = {}
	local function paint()
		local known = 0
		for _, tip in list do
			local on = Tips.known(State.me, tip)
			known += if on then 1 else 0
			if ticks[tip.id] then
				ticks[tip.id].Visible = on
			end
		end
		count.Text = `You use {known} of {#list} tricks`
	end
	local function row(i: number, tip: Tips.Tip)
		local tick = Icons.at("yes", 36, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Visible = false,
		})
		ticks[tip.id] = tick
		Ui.frame(
			{ Name = tip.id, LayoutOrder = i, BackgroundColor3 = Art.earth, Parent = listing },
			{
				Ui.stroke(4),
				Ui.frame({
					Name = "Hole",
					Size = UDim2.new(0, 78, 1, 0),
					BackgroundColor3 = Theme.tones[({ "leaf", "dew", "plum", "honey" })[(i - 1) % 4 + 1]].lip,
				}),
				TipCard.picture(tip, kind, 56, false, { Position = UDim2.fromOffset(12, 13) }),
				Ui.fit((tip.text :: any)[kind], 23, {
					Name = "Words",
					Position = UDim2.fromOffset(90, 8),
					Size = UDim2.new(1, -142, 1, -16),
					TextWrapped = true,
				}),
				tick,
			} :: { any }
		)
	end
	for i, tip in list do
		if i <= 12 then -- what is in sight at once
			row(i, tip)
		else
			ctx.later(function()
				row(i, tip)
				paint()
			end)
		end
	end
	ctx.observe("me.settings", paint)
	paint()
end

-- "How do I ...?": every walkthrough, to start at any time.
local function help(ctx: Window.Context)
	Bridge.did:Fire("help")
	Art.section("What do you want to know?", nil, { Parent = ctx.body })
	local gap, tall = 14, View.touch + 16
	local wide = if View.upright then ctx.width - 24 else math.floor((ctx.width - 24 - gap) / 2)
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 1, -44),
		Parent = ctx.body,
	}, { Ui.grid(UDim2.fromOffset(wide, tall), gap), Ui.pad(4, 6, 8, 4) })
	for i, walk in Walkthroughs.list do
		local _, body = Ui.pressable({ Name = walk.id, LayoutOrder = i, Parent = listing }, function()
			Bridge.walk:Fire(walk.id)
		end)
		Ui.frame(
			{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Art.earth, Parent = body },
			{
				Ui.stroke(4),
				Art.hole(walk.icon, tall, tall),
				Ui.fit(walk.ask, 25, {
					Position = UDim2.fromOffset(tall + 12, 8),
					Size = UDim2.new(1, -tall - 24, 1, -16),
					TextWrapped = true,
				}),
			} :: { any }
		)
	end
end

return {
	title = "Settings",
	icon = "settings",
	width = 1080,
	tabs = {
		{ id = "general", label = "General", icon = "settings" },
		{ id = "help", label = "Help", icon = "help" },
		{ id = "colony", label = "My Flag", icon = "flag" },
		{ id = "tips", label = "Tips", icon = "book" },
	},
	build = function(ctx: Window.Context)
		if ctx.tab == "colony" then
			identity(ctx)
		elseif ctx.tab == "help" then
			help(ctx)
		elseif ctx.tab == "tips" then
			tips(ctx)
		else
			general(ctx)
		end
	end,
} :: Window.Screen
