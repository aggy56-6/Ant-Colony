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
local Facts = require(UI.Facts)
local Guide = require(UI.Guide)
local Icons = require(UI.Icons)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local THRESHOLD_STEP = 0.1

local function priceOf(id: string): number
	return State.world.market.prices[id] or 1
end
-- Prices above normal read green, below normal red.
local function priceColor(mult: number): Color3
	return if mult > 1.005 then Theme.good elseif mult < 0.995 then Theme.bad else Theme.textDim
end

local function sold(sale: any)
	Bridge.sound:Fire("sell")
	Bridge.toast:Fire("reward", `Sold for {Format.short(sale.total)} Sugar`)
end

local function autoTab(ctx: Window.Context)
	local card = Ui.card({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.fromOffset(640, 350),
		Parent = ctx.body,
	}, {
		Icons.at("sell", 104, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -42) }) :: GuiObject,
		Ui.label(
			"Auto Sell",
			34,
			{ Position = UDim2.fromOffset(0, 66), TextXAlignment = Enum.TextXAlignment.Center }
		),
		Ui.body("Sells each material by itself whenever its price reaches the level you pick.", 22, {
			Position = UDim2.fromOffset(40, 106),
			Size = UDim2.new(1, -80, 0, 52),
			TextColor3 = Theme.textDim,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
	})
	if not State.me.passes.auto_sell then
		Ui.button("Get Auto Sell", "honey", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -30),
			Size = UDim2.fromOffset(300, View.touch + 6),
			TextSize = 30,
			Parent = card,
		}, function()
			Bridge.open:Fire("premium", "passes")
		end)
		return
	end
	local value = Ui.label("", 40, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 178),
		Size = UDim2.fromOffset(240, 44),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = card,
	})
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
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, side * 170, 0, 200),
			Size = UDim2.fromOffset(View.touch + 10, View.touch),
			TextSize = 36,
			Parent = card,
		}, function()
			nudge(side * THRESHOLD_STEP)
		end)
	end
	toggle = Ui.button("", "leaf", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(260, View.touch + 4),
		TextSize = 28,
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
		Position = UDim2.fromOffset(0, 40),
		Size = UDim2.new(1, 0, 1, -40 - footer),
		Parent = ctx.body,
	}, { Ui.list("y", 10), Ui.pad(4, 6, 8, 4) })
	Icons.at("clock", 32, { Parent = ctx.body })
	local timer = Ui.label("", 22, {
		Position = UDim2.fromOffset(42, 4),
		Size = UDim2.new(1, -42, 0, 26),
		TextColor3 = Theme.textDim,
		Parent = ctx.body,
	})
	ctx.tick(function()
		timer.Text = `Prices move in {Format.time(State.world.market.nextAt - Clock.now())}`
	end)
	local empty = Ui.body("Nothing to sell yet. Collect from your foragers first!", 28, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.45, 0),
		Size = UDim2.new(0.7, 0, 0, 80),
		TextColor3 = Theme.textDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = ctx.body,
	})

	local bar = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, View.touch + 6),
		Parent = ctx.body,
	})
	Ui.button("Collect All", "honey", {
		Size = UDim2.fromOffset(220, View.touch + 6),
		TextSize = 28,
		Parent = bar,
	}, function(button)
		Actions.send(button, function()
			Bridge.sound:Fire("collect")
		end, "CollectAll")
	end)
	local sellAll = Ui.button("Sell All", "leaf", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(1, -236, 1, 0),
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
		local amount = Ui.fit("", 23, {
			FontFace = Theme.body,
			Position = UDim2.fromOffset(94, rowHeight / 2),
			Size = UDim2.new(0.34, -94, 0, 26),
			TextColor3 = Theme.textDim,
		})
		local trend = Ui.fit("", 26, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0.36, 0.5),
			Size = UDim2.new(0.17, 0, 0, 28),
		})
		local worth = Ui.fit("", 27, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -196, 0.5, 0),
			Size = UDim2.new(0.24, 0, 0, 30),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		local root = Ui.card(
			{ LayoutOrder = -def.order, Size = UDim2.new(1, -6, 0, rowHeight), Parent = listing },
			{
				Icons.at("m:" .. def.id, rowHeight - 14, { Position = UDim2.fromOffset(12, 7) }) :: GuiObject,
				Ui.fit(def.name, 26, {
					Position = UDim2.fromOffset(94, rowHeight / 2 - 28),
					Size = UDim2.new(0.34, -94, 0, 28),
				}),
				amount,
				trend,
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
				trend.TextColor3 = priceColor(mult)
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
		{ id = "sell", label = "Sell", icon = "sell" },
		{ id = "auto", label = "Auto Sell", icon = "clock" },
	},
	build = build,
} :: Window.Screen
