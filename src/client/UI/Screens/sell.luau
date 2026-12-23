--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Game = require(Shared.Config.Game)
local Materials = require(Shared.Config.Materials)
local Economy = require(Shared.Logic.Economy)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Facts = require(UI.Facts)
local Guide = require(UI.Guide)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local THRESHOLD_STEP = 0.1

local function priceOf(id: string): number
	return State.world.market.prices[id] or 1
end
-- Prices above normal are green, below normal red.
local function priceTone(mult: number): Theme.Tone
	return Theme.tones[if mult > 1.005 then "leaf" elseif mult < 0.995 then "berry" else "stone"]
end

local function sold(sale: any)
	Bridge.sound:Fire("sell")
	Bridge.toast:Fire("reward", `Sold for {Format.short(sale.total)} Sugar`)
end

local function autoTab(ctx: Window.Context)
	local width, height = math.min(700, ctx.width - 20), math.min(440, ctx.height - 20)
	local card = Art.banner({
		width = width,
		height = height,
		tone = "honey",
		place = "hoard",
		lightAt = Vector2.new(0.5, 0.2),
		flow = "gold",
	})
	Ui.apply(card, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Parent = ctx.body,
	})
	for side = -1, 1, 2 do -- a clock and a purse, so it reads without words
		Motion.bob(
			Icons.view(if side < 0 then "clock" else "sell", {
				Size = UDim2.fromOffset(108, 108),
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, side * (width / 2 - 86), 0, 18),
				ZIndex = 4,
				Parent = card,
			}, 0.06),
			4
		)
	end
	Ui.title("Auto Sell", 46, "gold", {
		Position = UDim2.fromOffset(150, 22),
		Size = UDim2.new(1, -300, 0, 50),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
		Parent = card,
	}, 4.5)
	local words =
		Ui.body("Sells each material by itself whenever its price reaches the level you pick.", 23, {
			Position = UDim2.fromOffset(150, 76),
			Size = UDim2.new(1, -300, 0, 68),
			BackgroundColor3 = Theme.ink,
			BackgroundTransparency = 0.3,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 4,
			Parent = card,
		})
	Ui.corner(14).Parent = words
	Ui.pad(2, 10).Parent = words
	if not State.me.passes.auto_sell then
		Ui.button("Get Auto Sell", "honey", {
			Name = "Glint",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -30),
			Size = UDim2.fromOffset(300, View.touch + 6),
			TextSize = 30,
			ZIndex = 5,
			Parent = card,
		}, function()
			Bridge.open:Fire("premium", "passes")
		end)
		return
	end
	local dial = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 20),
		Size = UDim2.fromOffset(330 + View.touch * 2, View.touch + 26),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.3,
		ZIndex = 4,
		Parent = card,
	}, { Ui.corner(22), Ui.stroke(3), Art.rim(22, 3, 0.6) :: any })
	local value = Ui.fit("", 40, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(280, 46),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
		Parent = dial,
	}, 4)
	local toggle: Ui.Button
	local function threshold(): number
		return tonumber(State.me.settings.autoSellAt) or 0
	end
	local function nudge(by: number)
		local from = threshold()
		local target = math.clamp((if from > 0 then from else 1) + by, Game.MARKET_MIN, Game.MARKET_MAX)
		Actions.setting("autoSellAt", math.round(target * 100) / 100)
	end
	for _, side in { -1, 1 } do
		Ui.button(if side < 0 then "-" else "+", "dew", {
			AnchorPoint = Vector2.new(0.5 + side / 2, 0.5),
			Position = UDim2.new(0.5 + side / 2, side * -14, 0.5, 0),
			Size = UDim2.fromOffset(View.touch + 10, View.touch),
			TextSize = 36,
			ZIndex = 3,
			Parent = dial,
		}, function()
			nudge(side * THRESHOLD_STEP)
		end)
	end
	toggle = Ui.button("", "leaf", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(260, View.touch + 4),
		TextSize = 28,
		ZIndex = 5,
		Parent = card,
	}, function()
		Actions.setting("autoSellAt", if threshold() > 0 then 0 else 1)
	end)
	ctx.observe("me.settings", function()
		local at = threshold()
		value.Text = if at > 0 then `{Facts.pct(at)} or more` else "Off"
		toggle.setText(if at > 0 then "Turn off" else "Turn on")
		toggle.setTone(if at > 0 then "berry" else "leaf")
	end)
end

local function build(ctx: Window.Context)
	if ctx.tab == "auto" then
		autoTab(ctx)
		return
	end
	local footer = View.touch + 18
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 1, -44 - footer),
		Parent = ctx.body,
	}, { Ui.list("y", 10), Ui.pad(4, 6, 8, 4) })
	local _, _, timer = Art.section("", Theme.tones.berry.face, { Parent = ctx.body })
	ctx.tick(function()
		timer.Text = `Prices move in {Format.time(State.world.market.nextAt - Clock.now())}`
	end)
	local empty = Art.empty(
		"honey",
		"hoard",
		"stash",
		"No goods yet. Collect them from your foragers, then sell them for Sugar!",
		{ Position = UDim2.fromScale(0.5, 0.45), Parent = ctx.body }
	)

	local bar = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, View.touch + 6),
		Parent = ctx.body,
	})
	-- Collecting is done by hand at the foragers, except with the pass.
	local everywhere = State.me.passes.auto_collect == true
	if everywhere then
		Ui.button("Collect All", "honey", {
			Size = UDim2.fromOffset(220, View.touch + 6),
			TextSize = 28,
			Parent = bar,
		}, function(button)
			Actions.send(button, function()
				Bridge.sound:Fire("collect")
			end, "CollectAll")
		end)
	end
	local sellAll = Ui.button("Sell All", "leaf", {
		Name = "Glint",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(1, if everywhere then -236 else 0, 1, 0),
		TextSize = 32,
		Parent = bar,
	}, function(button)
		Actions.send(button, sold, "Sell")
	end, Icons.at("sugar", 44))
	Guide.mark("sellAll", sellAll.root)

	type Row = { root: Frame, paint: () -> () }
	local rows: { [string]: Row } = {}
	local rowHeight = View.touch + 18
	local function newRow(def: typeof(Materials.list[1])): Row
		local left = rowHeight + 14
		local amount = Ui.fit("", 22, {
			FontFace = Theme.body,
			Position = UDim2.fromOffset(left, rowHeight / 2 + 2),
			Size = UDim2.new(0.42, -left, 0, 25),
			TextColor3 = Theme.textDim,
		})
		local trend = Ui.fit("", 23, {
			Size = UDim2.new(1, -12, 1, 0),
			Position = UDim2.fromOffset(6, 0),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 2.5)
		local tag = Ui.frame({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0.43, 0.5),
			Size = UDim2.fromOffset(104, 36),
			BackgroundColor3 = Theme.white,
		}, { Ui.corner(12), Ui.stroke(3), Art.rim(12, 2, 0.5) :: any, trend })
		local tint = Ui.gradient(Theme.white, Theme.white)
		tint.Parent = tag
		local worth = Ui.fit("", 30, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(1, -266, 0.5, 0),
			Size = UDim2.fromOffset(98, 34),
			TextColor3 = Theme.sugar,
		}, 3)
		local root = Art.row(
			def.color,
			ctx.width - 16,
			rowHeight,
			Icons.view("m:" .. def.id, { Size = UDim2.fromOffset(rowHeight - 8, rowHeight - 8) }, 0.06),
			{ LayoutOrder = -def.order, Parent = listing },
			{
				Ui.fit(def.name, 26, {
					Position = UDim2.fromOffset(left, rowHeight / 2 - 28),
					Size = UDim2.new(0.42, -left, 0, 29),
				}, 2.5) :: GuiObject,
				amount,
				tag,
				Icons.at("sugar", 38, {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -272, 0.5, 0),
				}),
				worth,
			}
		)
		Ui.button("Sell", "leaf", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(150, View.touch),
			TextSize = 26,
			Parent = root,
		}, function(button)
			Actions.send(button, sold, "Sell", def.id)
		end)
		return {
			root = root,
			paint = function()
				local mult = priceOf(def.id)
				local have = State.me.materials[def.id] or 0
				amount.Text = `{Format.short(have)} x {Format.short(def.price * mult)}`
				trend.Text = `{Format.percent(mult)} {if mult > 1.005
					then "▲"
					elseif mult < 0.995 then "▼"
					else ""}`
				local tone = priceTone(mult)
				tint.Color = ColorSequence.new(tone.light, tone.face)
				worth.Text = Format.short(Economy.saleValue(def.id, have, mult, State.me.derived.incomeMult))
			end,
		}
	end
	local function paint()
		local any = false
		for _, def in Materials.list do
			local have = (State.me.materials[def.id] or 0) > 0
			any = any or have
			if have and not rows[def.id] then
				rows[def.id] = newRow(def)
			elseif not have and rows[def.id] then
				rows[def.id].root:Destroy()
				rows[def.id] = nil
			end
			if rows[def.id] then
				rows[def.id].paint()
			end
		end
		empty.Visible = not any
		sellAll.setEnabled(any)
		sellAll.setText(
			if any
				then `Sell All for {Format.short(Facts.stockValue(State.me, State.world.market.prices))}`
				else "Sell All"
		)
	end
	ctx.observe("me.materials", paint)
	ctx.observe("world.market", paint)
end

return {
	title = "Market Log",
	icon = "sell",
	width = 1080,
	tabs = {
		{ id = "sell", label = "Sell", icon = "sell", tone = "honey" },
		{ id = "auto", label = "Auto Sell", icon = "clock", tone = "berry", sign = "+" },
	},
	build = build,
} :: Window.Screen
