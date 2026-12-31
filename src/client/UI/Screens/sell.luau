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
local Marks = require(UI.Marks)
local Selling = require(UI.Selling)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)
local Fetch = require(Client.World.Fetch)

local THRESHOLD_STEP = 0.1

local function priceOf(id: string): number
	return State.world.market.prices[id] or 1
end
local function sold(sale: any)
	Bridge.sound:Fire("sell")
	Bridge.toast:Fire("reward", `Sold for {Format.short(sale.total)} Sugar`)
end

local function autoTab(ctx: Window.Context)
	local WIDTH, HEIGHT = math.min(ctx.width, 800), if View.compact then 400 else 340
	local LEFT = math.floor(WIDTH * 0.36)
	local card = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		Parent = ctx.body,
	}, {
		Art.den(Cards.tint("Rare"), LEFT - 24, HEIGHT - 8, 50, { Position = UDim2.fromOffset(4, 4) }) :: any,
		Icons.view("sell", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromOffset(LEFT / 2 - 8, HEIGHT - 44),
			Size = UDim2.fromOffset(LEFT - 50, LEFT - 50),
			ZIndex = 4,
		}, 0.04),
		Ui.fit("Auto Sell", 46, {
			Position = UDim2.fromOffset(LEFT, 0),
			Size = UDim2.new(1, -LEFT, 0, 52),
			TextColor3 = Theme.light,
		}),
		Ui.fit("Sells your goods for you when their price reaches the level you pick.", 24, {
			Position = UDim2.fromOffset(LEFT, 58),
			Size = UDim2.new(1, -LEFT, 0, 62),
			TextColor3 = Theme.tones.honey.light,
			TextYAlignment = Enum.TextYAlignment.Top,
		}),
	})
	if not State.me.passes.auto_sell then
		Ui.button("Get Auto Sell", "leaf", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, LEFT, 1, 0),
			Size = UDim2.new(1, -LEFT, 0, View.touch),
			TextSize = 30,
			Parent = card,
		}, function()
			Bridge.open:Fire("shop", { pass = "auto_sell" })
		end)
		return
	end
	local dial = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, LEFT, 1, -View.touch - 24),
		Size = UDim2.new(1, -LEFT, 0, View.touch + 26),
		Parent = card,
	}, {
		Ui.slab(Theme.tones.dew.lip, 6) :: any,
		Marks.at("sugar", 36, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, View.touch + 34, 0.5, -4),
		}),
	})
	local reach = Ui.frame({ -- the level between the lowest and the highest price there is
		Position = UDim2.new(0, View.touch + 30, 1, -13),
		BackgroundColor3 = Theme.amber,
		ZIndex = 2,
		Parent = dial,
	})
	local value = Ui.fit("", 40, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 22, 0.5, -4),
		Size = UDim2.new(1, -View.touch * 2 - 116, 0, 46),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
		Parent = dial,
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
		Ui.button(if side < 0 then "-" else "+", "honey", {
			AnchorPoint = Vector2.new(0.5 + side / 2, 0.5),
			Position = UDim2.new(0.5 + side / 2, side * -10, 0.5, 0),
			Size = UDim2.fromOffset(View.touch + 10, View.touch),
			TextSize = 36,
			ZIndex = 3,
			Parent = dial,
		}, function()
			nudge(side * THRESHOLD_STEP)
		end)
	end
	toggle = Ui.button("", "leaf", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, LEFT, 1, 0),
		Size = UDim2.new(1, -LEFT, 0, View.touch),
		TextSize = 28,
		Parent = card,
	}, function()
		Actions.setting("autoSellAt", if threshold() > 0 then 0 else 1)
	end)
	ctx.observe("me.settings", function()
		local at = threshold()
		value.Text = if at > 0 then `{Facts.pct(at)} or more` else "Off"
		local share = if at > 0 then (at - Game.MARKET_MIN) / (Game.MARKET_MAX - Game.MARKET_MIN) else 0
		reach.Size = UDim2.new(share, -(View.touch * 2 + 60) * share, 0, 6)
		toggle.setText(if at > 0 then "Turn off" else "Turn on")
		toggle.setTone(if at > 0 then "berry" else "leaf")
	end)
end

-- Every kind of building the player owns: copies in the Stash go first, then the ones standing on the plot.
local function buildingsTab(ctx: Window.Context)
	local note = Cards.strip("sell", Theme.tones.honey.lip, 34, {
		Position = UDim2.fromOffset(2, 0),
		Size = UDim2.new(1, -14, 0, 34),
		Parent = ctx.body,
	}).label
	if (tonumber(State.me.settings.tutorial) or 0) < Facts.TUTORIAL_DONE then
		note.Text = "Finish the tutorial first. You'll need your buildings!"
		return
	end
	note.Text = `A building you remove is gone. You get {Facts.pct(Game.SELL_BACK)} of its price`
	local layout, cell = Cards.layout(ctx.width - 6)
	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, 40),
		Size = UDim2.new(1, 0, 1, -40),
		Parent = ctx.body,
	}, { layout, Ui.pad(0, 0, 8, 0) })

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
		local card = Cards.building(def, rank * 100 + def.order, cell, { brief = true })
		local function sold(count: number): () -> ()
			return function()
				local what = if count > 1 then `{count} x {def.name}` else def.name
				Bridge.sound:Fire("sell")
				Bridge.toast:Fire("reward", Facts.removed(what, def, count))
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
			-- a spare cheap one goes at once; a dear one, or one in use, asks first
			Selling.ask(def, 1, have == 0, function()
				if have > 0 then
					Actions.send(button, sold(1), "SellItem", def.id, 1)
				elseif uid then
					Actions.send(button, sold(1), "SellBuilding", uid)
				end
			end)
		end)
		local all = Ui.button("", "bark", {
			Name = "SellAll",
			LayoutOrder = 2,
			Size = UDim2.new(0.36, -6, 1, 0),
			TextSize = 22,
			Parent = card.footer,
		}, function(button)
			local count = math.min(stashed(def.id), 1000)
			Selling.ask(def, count, true, function()
				Actions.send(button, sold(count), "SellItem", def.id, count)
			end)
		end)
		-- A coin beside the words, and gold instead of the shop's green: this pays, it doesn't cost.
		Cards.coin(if select(2, Economy.sellBack(def)) > 0 then "amber" else "sugar", 26, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 9, 0.5, 0),
			ZIndex = 5,
			Parent = one.face,
		})
		one.label.Position = UDim2.fromOffset(36, 4)
		one.label.Size = UDim2.new(1, -42, 1, -8)
		card.root.Parent = grid
		local function paint()
			local have = stashed(def.id)
			card.setCorner(if have > 0 then `x{have}` else `{standing(def.id)} placed`)
			if Permanent.copies(State.me, def.id).count > 0 then
				card.setFloor("Permanent")
			end
			all.root.Visible = have > 1
			one.root.Size = UDim2.fromScale(if have > 1 then 0.64 else 1, 1)
			one.setText(Facts.removes(def, 1))
			all.setText(`Remove all {have}`)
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
	local upright = View.upright
	local clock = Cards.clock(ctx, true, "MARKET LOG", function()
		local left = State.world.market.nextAt - Clock.now()
		return `Prices move in {Format.time(left)}`, 1 - left / Game.MARKET_INTERVAL
	end)
	if upright then -- beside what the stores hold
		clock.root.Position, clock.root.Size = UDim2.new(0.5, 4, 0, 0), UDim2.new(0.5, -6, 0, 36)
	end
	local footer = View.touch + 14
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 1, -42 - footer),
		Parent = ctx.body,
	}, { Ui.list("y", 8), Ui.pad(4, 0, 8, 4) })
	local held = Cards.strip("stash", Theme.tones.bark.lip, 36, {
		Position = UDim2.fromOffset(2, 0),
		Size = if upright then UDim2.new(0.5, -6, 0, 36) else UDim2.new(1, -4, 0, 36),
		Parent = ctx.body,
	}, 22)
	ctx.tick(function()
		local stash = Facts.stash(State.me)
		local boost = Facts.boostLine(State.me, "sugar", Clock.now())
		held.label.Text = (if stash.level == "ok" then `Stash: {stash.text}` else stash.text)
			.. (if boost then "  " .. boost else "")
		held.color(if stash.level == "full" then Theme.tones.berry.lip else Theme.tones.bark.lip)
		held.fill(stash.share, Theme.level[stash.level])
	end)
	-- What is collected by hand is easily forgotten: one card for goods that wait at home, one for none at all.
	local EMPTY = { Position = UDim2.fromScale(0.5, 0.45), Parent = ctx.body }
	local waits = Art.empty(
		"honey",
		"collect",
		"Your goods are still in your foragers! Go home, tap a forager to collect them, then sell them here.",
		EMPTY
	)
	local empty = Art.empty(
		"honey",
		"stash",
		"No goods yet. Your foragers are still making them. Collect them at home, then sell them here for Sugar!",
		EMPTY
	)

	local bar = Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, View.touch),
		Parent = ctx.body,
	})
	-- Collecting is done by hand at the foragers, except with the pass.
	local everywhere = State.me.passes.auto_collect == true
	if everywhere then
		Ui.button("Collect All", "dew", {
			Size = UDim2.fromOffset(220, View.touch),
			TextSize = 28,
			Parent = bar,
		}, function(button)
			Actions.send(button, function()
				Bridge.sound:Fire("collect")
			end, "CollectAll")
		end)
	end
	local coin, bright = Cards.coin("sugar", 34)
	local sellAll = Ui.button("Sell All", "leaf", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(1, if everywhere then -236 else 0, 1, 0),
		TextSize = 32,
		Parent = bar,
	}, function(button)
		if next(State.me.materials) == nil then
			Fetch.go(button)
		elseif Market.here() then
			Actions.send(button, sold, "Sell")
		else
			Market.go("sell", "sell", button)
		end
	end, coin)
	Guide.mark("sellAll", sellAll.root)

	local here = Market.here() -- away from the merchant there is only the way to them
	type Row = { root: Frame, paint: () -> () }
	local rows: { [string]: Row } = {}
	local rowHeight = View.touch + 14
	local SMALL = if View.compact then 24 else 20
	local function newRow(def: typeof(Materials.list[1])): Row
		local left = rowHeight + 34
		local size = rowHeight - 10
		-- Upright the price stands over the worth, between the name and the button.
		local middle = if upright then ctx.width - 16 - left - 166 else 0
		local split = left + math.floor(middle * 0.6)
		local names = if upright then UDim2.fromOffset(split - left - 8, 0) else UDim2.new(0.42, -left, 0, 0)
		local function words(size: number, color: Color3, props: Ui.Props): TextLabel
			return Ui.apply(Ui.fit("", size, { TextColor3 = color }), props)
		end
		local amount = words(SMALL, Theme.textDim, {
			Position = UDim2.fromOffset(left, rowHeight / 2 - 4),
			Size = names + UDim2.fromOffset(0, SMALL + 4),
		})
		local trend = words(26, Theme.textDim, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = if upright then UDim2.new(0, split, 0.5, -20) else UDim2.fromScale(0.43, 0.5),
			Size = if upright then UDim2.fromOffset(left + middle - split, 32) else UDim2.new(0.17, 0, 0, 34),
		})
		local worth = words(32, Theme.light, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = if upright then UDim2.new(0, split + 32, 0.5, 13) else UDim2.new(0.6, 38, 0.5, 0),
			Size = if upright
				then UDim2.fromOffset(left + middle - split - 32, 32)
				else UDim2.new(0.4, -212, 0, 38),
		})
		local color = Art.muted(def.color)
		local fill = Ui.frame({ BackgroundColor3 = Ui.shade(color, 0.25), ZIndex = 2 })
		local root = Ui.frame({
			LayoutOrder = -def.order,
			Size = UDim2.fromOffset(ctx.width - 16, rowHeight),
			Parent = listing,
		}, {
			Ui.slab(Ui.shade(color, -0.58), 6) :: any,
			Ui.frame({ -- how full of it the stores are
				Position = UDim2.new(0, left, 1, -11),
				Size = names + UDim2.fromOffset(if upright then 0 else -10, 5),
				BackgroundColor3 = Ui.shade(color, -0.75),
			}, { fill }),
			Art.den(color, rowHeight + 12, rowHeight - 8, 16, { Position = UDim2.fromOffset(4, 4) }) :: GuiObject,
			Icons.view("m:" .. def.id, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(rowHeight / 2 + 10, rowHeight / 2),
				Size = UDim2.fromOffset(size, size),
				ZIndex = 3,
			}),
			Ui.fit(def.name, 29, {
				Position = UDim2.fromOffset(left, rowHeight / 2 - 38),
				Size = names + UDim2.fromOffset(0, 33),
				TextColor3 = Theme.light,
			}),
			amount,
			trend,
			Marks.at("sugar", 28, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = if upright then UDim2.new(0, split, 0.5, 13) else UDim2.fromScale(0.6, 0.5),
			}),
			worth,
		})
		local one = Ui.button("Sell", "dew", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(150, View.touch),
			TextSize = 26,
			Parent = root,
		}, function(button)
			Actions.send(button, sold, "Sell", def.id)
		end, Marks.at("sugar", 26))
		return {
			root = root,
			paint = function()
				one.setEnabled(here)
				local mult = priceOf(def.id)
				local have = State.me.materials[def.id] or 0
				local carried = Facts.carried(State.me, def.id)
				fill.Size = UDim2.fromScale(carried.share, 1)
				-- the sum as it is paid: what the colony earns on top is in the price, a boost that runs out stands alone
				local times = Facts.boosted(State.me, "sugar", Clock.now())
				local each = Economy.saleValue(def.id, 1000, mult, State.me.derived.incomeMult) / 1000 / times
				local unit = if each < 10
					then (string.format("%.2f", each):gsub("%.?0+$", ""))
					else Format.short(each)
				amount.Text = `{carried.text} x {unit}{if times > 1 then ` x{times} boost` else ""}`
				amount.TextColor3 = if carried.level == "full" then Theme.bad else Theme.textDim
				trend.Text = `{Format.percent(mult)} {if mult > 1.005
					then "▲"
					elseif mult < 0.995 then "▼"
					else ""}`
				trend.TextColor3 = if mult > 1.005
					then Theme.good
					elseif mult < 0.995 then Theme.bad
					else Theme.textDim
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
		local fetch = not any and Fetch.fullest() ~= nil
		waits.Visible, empty.Visible = fetch, not any and not fetch
		sellAll.setEnabled(any or fetch)
		bright(any)
		sellAll.setText(
			if any and not here
				then "Go to the Market Log to sell"
				elseif any then `Sell All for {Format.short(
					Facts.stockValue(State.me, State.world.market.prices)
				)}`
				elseif fetch then "Show me my goods"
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
		elseif empty.Visible and Fetch.fullest() then
			paint()
		end
	end)
end

return {
	title = "Market Log",
	style = "shop",
	icon = "sell",
	width = 1080,
	tabs = {
		{ id = "sell", label = "Sell", icon = "sell" },
		{ id = "buildings", label = "Buildings", icon = "stash" },
		{ id = "auto", label = "Auto Sell", icon = "clock" },
	},
	build = build,
} :: Window.Screen
