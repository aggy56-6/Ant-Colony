--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Game = require(Shared.Config.Game)
local Buildings = require(Shared.Config.Buildings)
local Materials = require(Shared.Config.Materials)
local Rarity = require(Shared.Config.Rarity)
local Economy = require(Shared.Logic.Economy)
local Permanent = require(Shared.Logic.Permanent)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local Facts = require(UI.Facts)
local Guide = require(UI.Guide)
local Icons = require(UI.Icons)
local Market = require(UI.Market)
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
			Bridge.open:Fire("shop", { pass = "auto_sell" })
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

-- Every kind of building the player owns: copies in the Stash go first, then the ones standing on the plot.
local function buildingsTab(ctx: Window.Context)
	local note = Ui.fit("", 24, {
		Size = UDim2.new(1, 0, 0, 36),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = ctx.body,
	}, 2.5)
	if (tonumber(State.me.settings.tutorial) or 0) < Facts.TUTORIAL_DONE then
		note.Text = "Finish the tutorial first. You'll need your buildings!"
		return
	end
	note.Text = `The merchant pays back {Facts.pct(Game.SELL_BACK)} of the price`
	local layout, cell = Cards.layout(ctx.width - 6)
	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, 40),
		Size = UDim2.new(1, 0, 1, -40),
		Parent = ctx.body,
	}, { layout, Ui.pad(8, 4, 14, 4) })

	local function stashed(id: string): number
		return State.me.inventory[id] or 0
	end
	-- Mutated ones are too special for a list: those are sold at the building itself.
	local function standing(id: string): (number, string?)
		local n, last = 0, nil :: string?
		for uid, b in State.me.buildings do
			if b.id == id and not b.mutation then
				n += 1
				if not last or (tonumber(uid) or 0) > (tonumber(last) or 0) then
					last = uid
				end
			end
		end
		return n, last
	end

	type Entry = { card: Cards.Card, paint: () -> () }
	local entries: { [string]: Entry } = {}
	local function newEntry(def: typeof(Buildings.list[1])): Entry
		local rank = table.find(Rarity.order, def.rarity) or 1
		local card = Cards.building(def, rank * 100 + def.order, cell)
		local armed: string? = nil -- which button waits for its second press
		local presses = 0
		local paint: () -> ()
		local function certain(which: string): boolean
			presses += 1
			if armed == which then
				armed = nil
				return true
			end
			armed = which
			paint()
			local mine = presses
			task.delay(3, function()
				if presses == mine then
					armed = nil
					paint()
				end
			end)
			return false
		end
		local function sold(count: number): () -> ()
			return function()
				local what = if count > 1 then `{count} x {def.name}` else def.name
				Bridge.sound:Fire("sell")
				Bridge.toast:Fire("reward", `Sold {what} for {Facts.payback(def, count)}`)
			end
		end
		local one = Ui.button("", "honey", {
			Name = "SellOne",
			LayoutOrder = 1,
			TextSize = 24,
			Parent = card.footer,
		}, function(button)
			local have = stashed(def.id)
			local _, uid = standing(def.id)
			-- a spare cheap one goes at once; a dear one, or one in use, asks for a second press
			if (have == 0 or rank >= 3 or Permanent.loses(State.me, def.id, 1)) and not certain("one") then
				return
			end
			if have > 0 then
				Actions.send(button, sold(1), "SellItem", def.id, 1)
			elseif uid then
				Actions.send(button, sold(1), "SellBuilding", uid)
			end
		end)
		local all = Ui.button("", "bark", {
			Name = "SellAll",
			LayoutOrder = 2,
			Size = UDim2.new(0.36, -6, 1, 0),
			TextSize = 22,
			Parent = card.footer,
		}, function(button)
			if certain("all") then
				local count = math.min(stashed(def.id), 1000)
				Actions.send(button, sold(count), "SellItem", def.id, count)
			end
		end)
		-- A coin beside the words, and gold instead of the shop's green: this pays, it doesn't cost.
		local coin = Icons.at(if select(2, Economy.sellBack(def)) > 0 then "amber" else "sugar", 32, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 5, 0.5, 0),
			ZIndex = 5,
			Parent = one.face,
		})
		coin.Name = "Coin"
		one.label.Position = UDim2.fromOffset(38, 4)
		one.label.Size = UDim2.new(1, -44, 1, -8)
		card.root.Parent = grid
		paint = function()
			local have = stashed(def.id)
			local badge = if have > 0 then `x{have}` else `{standing(def.id)} placed`
			card.setBadge(badge, Theme.tones[if have > 0 then "dew" else "bark"].lip)
			if Permanent.copies(State.me, def.id).count > 0 then
				card.setNote("Permanent", "prestige", "plum")
			else
				card.setNote(nil)
			end
			all.root.Visible = have > 1
			one.root.Size = UDim2.fromScale(if have > 1 then 0.64 else 1, 1)
			local lost = Permanent.loses(State.me, def.id, if armed == "all" then have else 1)
			one.setText(
				if armed == "one" and lost
					then "Permanent! Sell?"
					elseif armed == "one" then "Sure? Sell it"
					else `Sell for {Facts.payback(def, 1, true)}`
			)
			one.setTone(if armed == "one" then "berry" else "honey")
			all.setText(
				if armed == "all" then (if lost then "Permanent!" else "Sure?") else `Sell all {have}`
			)
			all.setTone(if armed == "all" then "berry" else "bark")
		end
		return { card = card, paint = paint }
	end
	local function paintAll()
		for _, def in Buildings.list do
			local owned = not def.keep and (stashed(def.id) > 0 or standing(def.id) > 0)
			local entry = entries[def.id]
			if owned then
				entry = entry or newEntry(def)
				entries[def.id] = entry
				entry.paint()
			elseif entry then
				entry.card.root:Destroy()
				entries[def.id] = nil
			end
		end
	end
	ctx.observe("me.inventory", paintAll)
	ctx.observe("me.buildings", paintAll)
end

local function build(ctx: Window.Context)
	if ctx.tab == "auto" then
		autoTab(ctx)
		return
	elseif ctx.tab == "buildings" then
		buildingsTab(ctx)
		return
	end
	local footer = View.touch + 18
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 1, -44 - footer),
		Parent = ctx.body,
	}, { Ui.list("y", 10), Ui.pad(4, 6, 8, 4) })
	local _, _, timer = Art.section("", Theme.tones.berry.face, { Parent = ctx.body })
	local held = Ui.fit("", 22, {
		Size = UDim2.new(0.5, -150, 0, 36),
		Position = UDim2.fromOffset(6, 0),
		Parent = ctx.body,
	}, 2.5)
	ctx.tick(function()
		timer.Text = `Prices move in {Format.time(State.world.market.nextAt - Clock.now())}`
		local stash = Facts.stash(State.me)
		held.Text = if stash.level == "ok" then `Stash: {stash.text}` else stash.text
		held.TextColor3 = if stash.level == "ok" then Theme.textDim else Theme.level[stash.level]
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
		if Market.here() then
			Actions.send(button, sold, "Sell")
		else
			Market.sell(button)
		end
	end, Icons.at("sugar", 44))
	Guide.mark("sellAll", sellAll.root)

	local here = Market.here() -- away from the merchant there is only the way to them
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
		local one = Ui.button("Sell", "leaf", {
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
				one.setEnabled(here)
				local mult = priceOf(def.id)
				local have = State.me.materials[def.id] or 0
				local carried = Facts.carried(State.me, def.id)
				amount.Text = `{carried.text} x {Format.short(def.price * mult)}`
				amount.TextColor3 = if carried.level == "full" then Theme.level.full else Theme.textDim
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
			if any and not here
				then "Go to the Market Log to sell"
				elseif any then `Sell All for {Format.short(
					Facts.stockValue(State.me, State.world.market.prices)
				)}`
				else "Sell All"
		)
	end
	ctx.observe("me.materials", paint)
	ctx.observe("world.market", paint)
	ctx.observe("me.derived", paint)
	ctx.tick(function()
		if Market.here() ~= here then
			here = not here
			paint()
		end
	end)
end

return {
	title = "Market Log",
	icon = "sell",
	width = 1080,
	tabs = {
		{ id = "sell", label = "Sell", icon = "sell", tone = "honey" },
		{ id = "buildings", label = "Buildings", icon = "stash", tone = "dew" },
		{ id = "auto", label = "Auto Sell", icon = "clock", tone = "berry", sign = "+" },
	},
	build = build,
} :: Window.Screen
