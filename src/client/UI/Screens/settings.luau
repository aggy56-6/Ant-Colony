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
	local rowHeight = math.max(View.touch + 20, math.floor((ctx.height - 8) / 5) - 12)
	local listing = Ui.scroll({ Parent = ctx.body }, { Ui.list("y", 12), Ui.pad(4, 6, 6, 4) })
	local left = rowHeight + 16
	local order = 0
	local function row(tone: string, icon: string, title: string, hint: string, room: number): Frame
		order += 1
		return Art.row(
			Theme.tones[tone].face,
			ctx.width - 16,
			rowHeight,
			Icons.view(icon, { Size = UDim2.fromOffset(rowHeight - 20, rowHeight - 20) }, 0.06),
			{ LayoutOrder = order, Parent = listing },
			{
				Ui.fit(title, 29, {
					Position = UDim2.new(0, left, 0.5, -31),
					Size = UDim2.new(1, -left - room, 0, 32),
				}, 3) :: GuiObject,
				Ui.fit(hint, 22, {
					FontFace = Theme.body,
					TextColor3 = Theme.textDim,
					Position = UDim2.new(0, left, 0.5, 3),
					Size = UDim2.new(1, -left - room, 0, 25),
				}),
			}
		)
	end
	local function volume(key: string, tone: string, icon: string, title: string, hint: string)
		local room = View.touch * 2 + 270
		local card = row(tone, icon, title, hint, room)
		local level = Ui.bar(Theme.tones[tone].face, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -room / 2, 0.5, 0),
			Size = UDim2.fromOffset(210, 38),
			Parent = card,
		}, 24)
		for _, side in { -1, 1 } do
			Ui.button(if side < 0 then "-" else "+", "dew", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(1, -room / 2 + side * (View.touch / 2 + 116), 0.5, 0),
				Size = UDim2.fromOffset(View.touch, View.touch),
				TextSize = 34,
				Parent = card,
			}, function()
				Actions.setting(
					key,
					math.clamp(math.round((current(key) + side * VOLUME_STEP) * 10) / 10, 0, 1)
				)
			end)
		end
		ctx.observe("me.settings", function()
			local value = current(key)
			level.set(value, if value > 0 then string.format("%d%%", math.round(value * 100)) else "Off")
		end)
	end
	local function switch(key: string, tone: string, icon: string, title: string, hint: string)
		local card = row(tone, icon, title, hint, 160)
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
		Ui.button("Owner console", "berry", {
			Name = "Owner",
			LayoutOrder = order,
			Size = UDim2.new(1, -8, 0, View.touch + 6),
			TextSize = 28,
			Parent = listing,
		}, function()
			Bridge.open:Fire("admin")
		end)
	end
	volume("music", "plum", "music", "Music", "Cheerful little tunes")
	volume("sfx", "dew", "sound", "Sounds", "Bites, clicks and birdsong")
	switch("lowDetail", "honey", "speed", "Low detail", "Smoother on older phones")
	switch("showHealth", "berry", "heart", "Health bars", "Over soldiers and bosses")
	switch("notifications", "leaf", "quests", "News", "Small messages on top")
	switch("tips", "honey", "book", "Show tips", "Handy tricks, one now and then")
	switch("offers", "leaf", "robux", "Suggest passes", "A small card, now and then")
end

local function identity(ctx: Window.Context)
	local me = State.me
	local name, color, emblem = me.identity.name, me.identity.color, me.identity.emblem
	local canRename = me.passes.custom_colony == true
	local flagWidth = 310
	local clothHeight = math.min(180, ctx.height - View.touch - 110)
	local preview = Art.banner({
		width = flagWidth,
		height = ctx.height - 6,
		tone = "leaf",
		place = "meadow",
		lightAt = Vector2.new(0.5, 0.3),
		flow = "gold",
	})
	preview.Position = UDim2.fromOffset(3, 3)
	preview.Parent = ctx.body
	Ui.frame({
		Name = "Pole",
		Position = UDim2.fromOffset(32, 14),
		Size = UDim2.new(0, 14, 1, -View.touch - 40),
		BackgroundColor3 = Theme.white,
		ZIndex = 3,
		Parent = preview,
	}, {
		Ui.round(),
		Ui.stroke(4),
		Ui.gradient(Theme.tones.honey.light, Theme.tones.honey.lip, 0),
	})
	local cloth = Ui.frame({
		Position = UDim2.fromOffset(44, 26),
		Size = UDim2.fromOffset(232, clothHeight),
		BackgroundColor3 = Theme.white,
		ZIndex = 4,
		Parent = preview,
	}, { Ui.corner(16), Ui.stroke(4.5), Art.rim(16, 4, 0.4) :: any })
	local dye = Ui.gradient(Theme.white, Theme.white, 60)
	dye.Parent = cloth
	Motion.sway(cloth, 1.6, 3.6)
	Motion.drift(cloth, 16, 5, 0.25)
	local emblemHolder = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(clothHeight - 34, clothHeight - 34),
		ZIndex = 3,
		Parent = cloth,
	})
	local title = Ui.fit(name, 32, {
		Position = UDim2.fromOffset(56, clothHeight + 32),
		Size = UDim2.new(1, -72, 0, 38),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
		Parent = preview,
	}, 3.5)

	local area = Ui.scroll({
		Position = UDim2.fromOffset(flagWidth + 14, 0),
		Size = UDim2.new(1, -flagWidth - 14, 1, 0),
		Parent = ctx.body,
	}, { Ui.list("y", 8), Ui.pad(4, 6, 6, 4) })
	Art.section("Colony name", Theme.tones.honey.face, { LayoutOrder = 1, Parent = area })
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
			Bridge.open:Fire("shop", { pass = "custom_colony" })
		end)
	end
	input:GetPropertyChangedSignal("Text"):Connect(function()
		name = input.Text
		title.Text = name
	end)

	local ACROSS = 5
	local swatchWidth = math.floor((ctx.width - flagWidth - 50) / ACROSS) - 10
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
	type Choice = { ring: UIStroke, tick: Frame, dye: UIGradient, color: Color3? }
	local choices: { [any]: Choice } = {}
	local function paint()
		local chosen = Palette.colony[color] or Palette.neutral
		dye.Color = ColorSequence.new(Ui.shade(chosen, 0.25), Ui.shade(chosen, -0.25))
		Ui.clear(emblemHolder)
		Icons.emblem(emblem, Theme.cream, { Parent = emblemHolder })
		for key, choice in choices do
			local on = key == color or key == emblem
			choice.ring.Color = if on then Theme.white else Theme.ink
			choice.ring.Thickness = if on then 5 else 3
			choice.tick.Visible = on
			local tint = choice.color or (if on then chosen else Theme.soilLight)
			choice.dye.Color = Ui.glossy(Ui.shade(tint, 0.3), tint)
		end
	end
	local function offer(key: any, order: number, parent: Frame, tint: Color3?, pick: () -> ()): Frame
		local _, body = Ui.pressable({ LayoutOrder = order, Parent = parent }, function()
			pick()
			paint()
		end)
		local ring = Ui.stroke(3) :: UIStroke
		local fill = Ui.gradient(Theme.white, Theme.white)
		local tick = Icons.at("yes", 34, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 6, 0, -6),
			ZIndex = 5,
		})
		choices[key] = { ring = ring, tick = tick, dye = fill, color = tint }
		return Ui.frame(
			{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.white, Parent = body },
			{ Ui.corner(16), ring, fill, Art.rim(16, 3, 0.4) :: any, tick }
		)
	end
	Art.section("Colour", Theme.tones.berry.face, { LayoutOrder = 3, Parent = area })
	local colors = pickGrid(4, #Palette.colony)
	for i, value in Palette.colony do
		offer(i, i, colors, value, function()
			color = i
		end)
	end
	Art.section("Emblem", Theme.tones.plum.face, { LayoutOrder = 5, Parent = area })
	local emblems = pickGrid(6, #Palette.emblems)
	for i, id in Palette.emblems do
		local plate = offer(id, i, emblems, nil, function()
			emblem = id
		end)
		Icons.emblem(id, Theme.cream, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(swatch - 12, swatch - 12),
			ZIndex = 3,
			Parent = plate,
		})
	end
	Ui.button("Save flag", "leaf", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -12),
		Size = UDim2.new(1, -24, 0, View.touch + 4),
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
	local _, _, count = Art.section("", Theme.tones.honey.face, { Parent = ctx.body })
	local gap, tall = 10, 82
	local grid = Ui.grid(UDim2.fromOffset(math.floor((ctx.width - 24 - gap) / 2), tall), gap)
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
			{ Name = tip.id, LayoutOrder = i, BackgroundColor3 = Theme.paper, Parent = listing },
			{
				Ui.corner(16),
				Ui.stroke(3, Theme.paperEdge),
				TipCard.picture(tip, kind, 56, false, { Position = UDim2.fromOffset(12, 13) }),
				Ui.fit((tip.text :: any)[kind], 23, {
					Name = "Words",
					Position = UDim2.fromOffset(80, 8),
					Size = UDim2.new(1, -132, 1, -16),
					TextWrapped = true,
				}, 2.5),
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
	Ui.fit("What do you want to know?", 28, { Size = UDim2.new(1, 0, 0, 36), Parent = ctx.body }, 3)
	local gap, tall = 10, View.touch + 16
	local wide = math.floor((ctx.width - 24 - gap) / 2)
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
			{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.paper, Parent = body },
			{
				Ui.corner(16),
				Ui.stroke(3.5, Theme.tones.honey.face),
				Icons.at(walk.icon, tall - 18, { Position = UDim2.fromOffset(10, 9) }),
				Ui.fit(walk.ask, 25, {
					Position = UDim2.fromOffset(tall + 6, 8),
					Size = UDim2.new(1, -tall - 18, 1, -16),
					TextWrapped = true,
				}, 2.5),
			} :: { any }
		)
	end
end

return {
	title = "Settings",
	icon = "settings",
	width = 1080,
	tabs = {
		{ id = "general", label = "General", icon = "settings", tone = "dew", sign = "+" },
		{ id = "help", label = "Help", icon = "help", tone = "berry", sign = "?" },
		{ id = "colony", label = "My Flag", icon = "flag", tone = "leaf", sign = "•" },
		{ id = "tips", label = "Tips", icon = "book", tone = "honey", sign = "?" },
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
