--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Rarity = require(Shared.Config.Rarity)
local Research = require(Shared.Config.Research)
local Economy = require(Shared.Logic.Economy)
local Stock = require(Shared.Logic.Stock)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local Facts = require(UI.Facts)
local Guide = require(UI.Guide)
local Icons = require(UI.Icons)
local Kinds = require(UI.Kinds)
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
local Passes = require(UI.Passes)
local Store = require(UI.Store)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local BULK = 10 -- most the server takes in one go
local bulk = false -- buy as many as possible per tap; kept while the game runs

local KIND: { [string]: string } = {
	foragers = "forager",
	chambers = "chamber",
	barracks = "barracks",
	special = "special",
	decor = "decor",
}
-- Every department is a corner of the yard with its own colour, view and wallpaper.
local TONE: { [string]: string } = {
	foragers = "leaf",
	chambers = "honey",
	barracks = "berry",
	special = "plum",
	decor = "dew",
	passes = "berry",
	codes = "bark",
}
local PLACE: { [string]: string } = {
	foragers = "meadow",
	chambers = "tunnel",
	barracks = "camp",
	special = "court",
	decor = "garden",
	codes = "hoard",
}
local WIDE = 5 -- place in Rarity.order from which a card is a big one
local BANNER = 160
local SECTION = 40 -- at least this much of the list goes to a heading
local ROBUX, AUTO = 78, 62 -- widths of the smaller buttons beside the price; all else in the row is the price's
local GOAL_REACH = 4 -- a goal may cost this many times what the player holds

local function codes(ctx: Window.Context)
	local WIDTH, HEIGHT = 660, 300
	local box = Art.banner({
		width = WIDTH,
		height = HEIGHT,
		tone = TONE.codes,
		place = PLACE.codes,
		lightAt = Vector2.new(0.2, 0.42),
		flow = "gold",
	})
	Ui.apply(box, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Parent = ctx.body,
	})
	Motion.twinkle(box, 4)
	Motion.rattle(
		Icons.view("gift", {
			Position = UDim2.fromOffset(28, 18),
			Size = UDim2.fromOffset(210, 176),
			ZIndex = 4,
			Parent = box,
		}, 0.07),
		3.4
	)
	Ui.title("GOT A CODE?", 60, "gold", {
		Position = UDim2.fromOffset(250, 32),
		Size = UDim2.new(1, -274, 0, 62),
		ZIndex = 4,
		Parent = box,
	}, 5)
	Ui.fit("Codes give free Sugar and Amber. New ones come with updates.", 25, {
		TextWrapped = true,
		Position = UDim2.fromOffset(252, 104),
		Size = UDim2.new(1, -278, 0, 62),
		ZIndex = 4,
		Parent = box,
	}, 2.8)
	Ui.frame({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -12),
		Size = UDim2.new(1, -24, 0, View.touch + 24),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.35,
		ZIndex = 3,
		Parent = box,
	}, { Ui.corner(18) })
	local input = Ui.input("Type it here", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -24),
		Size = UDim2.new(1, -224, 0, View.touch),
		ZIndex = 5,
		Parent = box,
	})
	Ui.button("Redeem", "leaf", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -24),
		Size = UDim2.fromOffset(164, View.touch),
		ZIndex = 5,
		TextSize = 28,
		Parent = box,
	}, function(button)
		if input.Text == "" then
			return
		end
		Actions.send(button, function(reward: any)
			input.Text = ""
			local parts: { string } = {}
			if reward.sugar then
				table.insert(parts, `+{Format.short(reward.sugar)} Sugar`)
			end
			if reward.amber then
				table.insert(parts, `+{reward.amber} Amber`)
			end
			Bridge.sound:Fire("reward")
			Bridge.toast:Fire("reward", table.concat(parts, "  "))
		end, "RedeemCode", input.Text:sub(1, 24))
	end)
end

local function stockOf(id: string): number?
	for _, item in State.me.shop.items do
		if item.id == id then
			return item.stock
		end
	end
	return nil
end

local function buy(def: Types.BuildingDef, button: Ui.Button, bought: (number) -> ())
	local count = 1
	if bulk then
		local money = if def.dearer then 1 elseif def.cost > 0 then State.me.sugar // def.cost else BULK
		count = math.clamp(math.min(money, stockOf(def.id) or 1, Economy.room(State.me, def)), 1, BULK)
	end
	Actions.send(button, function()
		Bridge.sound:Fire("place")
		Bridge.toast:Fire(
			"good",
			if count > 1 then `{count}x {def.name} in your Stash` else `{def.name} is in your Stash`
		)
		bought(count)
	end, "BuyItem", def.id, count)
end

local function cost(def: Types.BuildingDef): number
	return Economy.price(State.me, def)
end
local function price(def: Types.BuildingDef): string
	return if def.cost == 0 then "Free" else Format.short(cost(def))
end

---------------------------------------------------------------- the banner

type Pick = { def: Types.BuildingDef, why: "start" | "best" | "goal" | "learn" }
-- What is worth the biggest card right now. Only ever says what the shelves and the wallet say too.
local function pick(kind: string): Pick?
	local me = State.me
	local step = Facts.tutorial(me, State.world, nil)
	local wanted = if step and step.buy then Buildings.byId[step.buy] else nil
	if wanted and wanted.kind == kind and (stockOf(wanted.id) or 0) > 0 then
		return { def = wanted, why = "start" }
	end
	-- The best that can be paid for, and the cheapest that cannot yet.
	local top: Types.BuildingDef?, goal: Types.BuildingDef?, later: Types.BuildingDef? = nil, nil, nil
	for _, def in Buildings.list do
		if def.kind ~= kind or not def.shop then
			continue
		elseif not Economy.unlocked(me, def) then
			if not later or def.cost < later.cost then
				later = def
			end
		elseif (stockOf(def.id) or 0) > 0 and Economy.room(me, def) > 0 then
			if cost(def) <= me.sugar then
				if not top or cost(def) > cost(top) then
					top = def
				end
			elseif not goal or cost(def) < cost(goal) then
				goal = def
			end
		end
	end
	if goal and (not top or cost(goal) <= me.sugar * GOAL_REACH) then
		return { def = goal, why = "goal" }
	elseif top then
		return { def = top, why = "best" }
	end
	return if later then { def = later, why = "learn" } else nil
end

local WORDS = {
	start = { "START HERE", "gold" },
	best = { "BEST YOU CAN BUY", "gold" },
	goal = { "SAVE UP FOR THIS", "royal" },
	learn = { "LEARN THIS NEXT", "royal" },
}

-- Returns how to refresh the live parts.
local function banner(ctx: Window.Context, choice: Pick, width: number, parent: Instance): () -> ()
	local def = choice.def
	local words = WORDS[choice.why]
	local HERO, SIDE = if View.compact then 210 else 252, if View.compact then 250 else 272
	local BUTTON = if View.compact then View.touch else View.touch + 8
	local card = Art.banner({
		width = width,
		height = BANNER,
		tone = TONE[ctx.tab],
		place = PLACE[ctx.tab],
		lightAt = Vector2.new(HERO / 2 / width, 0.55),
		flow = "gold",
	})
	Art.stand(Cards.tint(def.rarity), {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0, HERO / 2, 1, -7),
		Size = UDim2.fromOffset(176, 38),
		ZIndex = 2,
		Parent = card,
	})
	local hero = Model3D.building(def.id, Cards.colonyColor(), {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0, HERO / 2, 1, -8),
		Size = UDim2.fromOffset(HERO, BANNER + 8),
		ZIndex = 4,
		Parent = card,
	}, { aspect = HERO / (BANNER + 8), zoom = 1.1, outline = 0.045 })
	local turn = Motion.spring(card, 0, 1.4, 0.4, Motion.turners[hero])
	card.MouseEnter:Connect(function()
		turn.kick(420)
	end)
	Motion.twinkle(card, 4)
	Kinds.tag(def, HERO, { Position = UDim2.fromOffset(9, 9), ZIndex = 5, Parent = card })
	Cards.explain(def, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -10),
		ZIndex = 6,
		Parent = card,
	})
	local textWidth = width - HERO - SIDE - 34
	Art.ribbon(words[1], TONE[ctx.tab], 236, {
		Position = UDim2.fromOffset(HERO + 10, -13),
		Parent = card,
	}, words[2])
	Ui.title(string.upper(def.name), 48, "gold", {
		Position = UDim2.fromOffset(HERO, 23),
		Size = UDim2.fromOffset(textWidth, 50),
		ZIndex = 4,
		Parent = card,
	}, 5)
	local facts = Facts.building(def)
	if def.workers then
		facts[1] = { icon = "worker", text = Facts.chamber(State.me, def) }
	end
	if def.jobs then -- who has to work there and what it brings, before what it makes
		table.sort(facts, function(a, b)
			local at: { [string]: number } = { worker = 1, sugar = 2, stash = 4, shovel = 5 }
			return (at[a.icon] or 3) < (at[b.icon] or 3)
		end)
	end
	local row = Ui.frame({
		Position = UDim2.fromOffset(HERO, 76),
		Size = UDim2.fromOffset(textWidth, 84),
		ZIndex = 4,
		Parent = card,
	})
	-- Two by two where each fits on one line, otherwise under each other on as many lines as needed.
	local columns = if #facts > 1 and not View.compact then 2 else 1
	for i = 1, math.min(4, #facts) do
		if columns == 2 and Ui.room(facts[i].text, math.floor((textWidth - 8) / 2) - 38, "body") > 28 then
			columns = 1
		end
	end
	local w, down = math.floor((textWidth - 8 * (columns - 1)) / columns), 0
	for i = 1, math.min(4, #facts) do
		local tall = math.max(34, Ui.room(facts[i].text, w - 38, "body") + 6)
		if down + tall > 84 then
			break
		end
		Art.chip(facts[i].icon, facts[i].text, {
			Position = UDim2.fromOffset((i - 1) % columns * (w + 8), down),
			Size = UDim2.fromOffset(w, tall),
			Parent = row,
		})
		if i % columns == 0 then
			down += tall + 5
		end
	end

	card.Parent = parent
	if #facts <= columns and down <= 41 and Ui.room(facts[1].text, w - 38, "body") <= 30 then
		Ui.fit(def.desc, 23, {
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(0, 41),
			Size = UDim2.new(1, 0, 0, 30),
			Parent = row,
		}, 2.5)
	end

	local side = Ui.frame({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 0),
		Size = UDim2.new(0, SIDE, 1, 0),
		ZIndex = 5,
		Parent = card,
	})
	local note = Ui.fit("", 30, {
		Position = UDim2.fromOffset(0, if View.compact then 9 else 14),
		Size = UDim2.new(1, 0, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = side,
	}, 3.5)
	local bar = Ui.bar(Theme.tones.leaf.face, {
		Position = UDim2.fromOffset(0, if View.compact then 43 else 50),
		Size = UDim2.new(1, 0, 0, 26),
		Visible = choice.why == "goal",
		Parent = side,
	}, 19)
	local place = {
		Name = "Glint",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -12),
		Size = UDim2.new(1, 0, 0, BUTTON),
		TextSize = 34,
		Parent = side,
	}
	if choice.why == "learn" then
		note.Text = Research.byId[def.requires :: string].name
		Ui.button("Go and learn it", "dew", place, function()
			Bridge.open:Fire("research", def.requires)
		end)
		return function() end
	end
	local product = Store.forBuilding(def)
	if product then
		place.Size = UDim2.new(1, -98, 0, BUTTON)
		Store.buildingButton(def, product, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, -12),
			Size = UDim2.fromOffset(92, BUTTON),
			TextSize = 26,
			Parent = side,
		})
	end
	local button = Ui.button(price(def), "leaf", place, function(self)
		buy(def, self, function(count)
			turn.kick(1500)
			Motion.float(card, function()
				return Ui.label("+" .. count, 60, {
					Position = UDim2.fromOffset(HERO / 2 - 40, 50),
					Size = UDim2.fromOffset(160, 60),
					TextColor3 = Theme.good,
					ZIndex = 8,
				}, 5)
			end)
		end)
	end, Icons.at("sugar", 40))
	if choice.why == "start" then
		Guide.mark("buy:" .. def.id, button.root)
	end
	return function()
		local stock = stockOf(def.id) or 0
		note.Text = if stock == 1 then "Only 1 here!" else `{stock} on the shelf`
		button.setText(price(def))
		if choice.why == "goal" then
			bar.set(State.me.sugar / cost(def), `{Format.short(State.me.sugar)} / {price(def)}`)
			button.setTone("berry")
		end
	end
end

---------------------------------------------------------------- promises

local function tabOf(def: Types.BuildingDef): string
	for tab, kind in KIND do
		if kind == def.kind then
			return tab
		end
	end
	return "special"
end

-- The best thing on the shelves of this rarity or a better one.
local function onShelf(rank: number): Types.BuildingDef?
	local best: Types.BuildingDef?, top = nil, rank - 1
	for _, item in State.me.shop.items do
		local def = Buildings.byId[item.id]
		local place = if def then table.find(Rarity.order, def.rarity) :: number else 0
		if item.stock > 0 and place > top then
			best, top = def, place
		end
	end
	return best
end

-- One line under the delivery clock: when the next great find is sure to come, and the wish.
local function promises(ctx: Window.Context, height: number, parent: Instance)
	local row = Ui.frame({ LayoutOrder = -2, Size = UDim2.new(1, 0, 0, height), Parent = parent })
	local GAP = 10
	local function half(x: number, icon: string, onPress: () -> ()): (Frame, TextLabel)
		local _, body = Ui.pressable({
			Position = UDim2.new(x, if x > 0 then GAP / 2 else 0, 0, 0),
			Size = UDim2.new(0.5, -GAP / 2, 1, 0),
			Parent = row,
		}, onPress)
		local label = Ui.fit("", 23, {
			Position = UDim2.fromOffset(46, 3),
			Size = UDim2.new(1, -56, 1, -6),
			ZIndex = 3,
		}, 2.5)
		local pill = Ui.frame({
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.soil,
			Parent = body,
		}, {
			Ui.corner(14),
			Ui.stroke(3),
			Icons.at(icon, 38, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0) }) :: any,
			label,
		})
		return pill, label
	end

	local here: Types.BuildingDef? = nil
	local rarity: string? = nil
	local forager = false -- it tells of the better forager
	local promise, promiseText = half(0, "gift", function()
		if here then
			ctx.select(tabOf(here))
		elseif forager then
			Bridge.toast:Fire("info", "A forager better than yours is sure to come. Keep your Sugar for it!")
		elseif rarity then
			Bridge.toast:Fire(
				"info",
				`One {rarity} building or better is sure to come. The time runs while you play.`
			)
		end
	end)
	local wishPill, wishText = half(0.5, "queens", function()
		local wish = if State.me.shop.wish then Buildings.byId[State.me.shop.wish] else nil
		if wish then
			ctx.select(tabOf(wish))
		else
			Bridge.toast:Fire("info", "Tap Wish on any building. The shop brings it sooner!")
		end
	end)
	ctx.tick(function()
		local me, now = State.me, Clock.now()
		-- The next tier, or the player's own when nothing of that can be had yet.
		local rank, due = me.shop.tier + 1, nil :: number?
		while rank > 1 and not due do
			due = if Rarity.order[rank] then Stock.due(me, Rarity.order[rank]) else nil
			rank -= if due then 0 else 1
		end
		rarity = if due then Rarity.order[rank] else nil
		here = if rarity then onShelf(rank) else nil
		local better = if here then nil else Stock.betterDue(me)
		forager = better ~= nil and (due == nil or better <= due)
		promise.Visible = rarity ~= nil or forager
		if forager and better then
			promise.BackgroundColor3 = Ui.shade(Theme.tones.leaf.face, -0.45)
			promiseText.Text = `Better forager in {Format.time(Stock.wait(me, better, now))}`
		elseif rarity and due then
			promise.BackgroundColor3 = Ui.shade(Cards.tint(if here then here.rarity else rarity), -0.45)
			promiseText.Text = if here
				then `{here.rarity} is here now!`
				else `{rarity} for sure in {Format.time(Stock.wait(me, due, now))}`
		end
		local wish = if me.shop.wish then Buildings.byId[me.shop.wish] else nil
		local wishDue = Stock.wishDue(me)
		if wish and (stockOf(wish.id) or 0) > 0 then
			wishText.Text = `{wish.name} is here now!`
		elseif wish and wishDue then
			wishText.Text = `Wish: {wish.name} in {Format.time(Stock.wait(me, wishDue, now))}`
		else
			wishText.Text = "Make a wish!"
		end
		wishPill.BackgroundColor3 = if wish then Ui.shade(Cards.tint(wish.rarity), -0.45) else Theme.soil
	end)
end

---------------------------------------------------------------- the shelves

local function department(ctx: Window.Context)
	local kind = KIND[ctx.tab]
	-- The delivery clock and how many to buy at once stay in sight while the shelves scroll.
	local STRIP = if View.compact then 66 else 42 -- the buttons are smaller than others, but not too small for a thumb
	local strip = Ui.frame({
		Size = UDim2.new(1, 0, 0, STRIP),
		Parent = ctx.body,
	})
	local delivery = Ui.bar(Theme.tones[TONE[ctx.tab]].face, {
		Position = UDim2.fromOffset(20, STRIP / 2 - 16),
		Size = UDim2.new(1, -300, 0, 32),
		Parent = strip,
	}, 23)
	Motion.rattle(
		Icons.at("clock", 46, { Position = UDim2.fromOffset(0, STRIP / 2 - 23), ZIndex = 3, Parent = strip }),
		6
	)
	local due = State.me.shop.restockAt
	ctx.tick(function()
		local left = State.me.shop.restockAt - Clock.now()
		delivery.set(1 - left / Game.SHOP_RESTOCK, `New stock in {Format.time(left)}`)
		if State.me.shop.restockAt ~= due then
			due = State.me.shop.restockAt
			Motion.burst(delivery.root, Theme.spark, 11)
		end
	end)
	Ui.label("Buy", 22, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -196, 0, 0),
		Size = UDim2.fromOffset(60, STRIP),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = strip,
	}, 2.5)
	local amounts: { [boolean]: Ui.Button } = {}
	local function paintAmounts()
		amounts[false].setTone(if bulk then "stone" else "leaf")
		amounts[true].setTone(if bulk then "leaf" else "stone")
	end
	for i, choice in { { "x1", false }, { "Max", true } } :: { { any } } do
		amounts[choice[2]] = Ui.button(choice[1], "stone", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4 - (2 - i) * 94, 0, -2),
			Size = UDim2.fromOffset(90, STRIP + 2),
			TextSize = 23,
			Parent = strip,
		}, function()
			bulk = choice[2]
			paintAmounts()
		end)
	end
	paintAmounts()

	local list = Ui.scroll({
		Position = UDim2.fromOffset(0, STRIP + 6),
		Size = UDim2.new(1, 0, 1, -STRIP - 6),
		Parent = ctx.body,
	}, { Ui.list("y", 8), Ui.pad(16, 6, 16, 6) })
	local width = ctx.width - 24
	local promised = 0
	if not Facts.tutorial(State.me, State.world, nil) then -- one thing at a time for beginners
		promised = (if View.compact then 60 else 44) + 8
		promises(ctx, promised - 8, list)
	end
	local about = Facts.kind(kind)
	if about then
		Art.chip(about.icon, about.role, {
			Name = "Role",
			LayoutOrder = -1,
			Size = UDim2.new(1, 0, 0, 34),
			BackgroundColor3 = Theme.tones[about.tone].lip,
			Parent = list,
		})
	end
	local top = Ui.frame({ LayoutOrder = 0, Size = UDim2.new(1, 0, 0, BANNER), Parent = list })
	local shown = ""
	local refresh: () -> () = function() end
	local function feature()
		local choice = pick(kind)
		local key = if choice then choice.def.id .. choice.why else ""
		if choice and choice.def.workers then
			key ..= Facts.chamber(State.me, choice.def)
		end
		if key ~= shown then
			shown = key
			Ui.clear(top)
			top.Visible = choice ~= nil
			refresh = if choice then banner(ctx, choice, width, top) else function() end
		end
		refresh()
	end

	-- In stock first, then what may come back, then what still needs research.
	local function sortKey(def: Types.BuildingDef): number
		local stock = stockOf(def.id)
		local group = if stock then 0 elseif Economy.unlocked(State.me, def) then 1000 else 2000
		return group + def.order
	end

	local paints: { () -> () } = {}
	-- Puts one card up and returns how to bring it up to date.
	local function shelf(def: Types.BuildingDef, grid: Instance, cell: number, wide: boolean): () -> ()
		local card = Cards.building(def, sortKey(def), cell, wide)
		local product = Store.forBuilding(def)
		local requires = def.requires
		local locked = false
		local coin = Icons.at("sugar", 34)
		local buyButton = Ui.button(price(def), "leaf", {
			LayoutOrder = 1,
			Size = UDim2.new(1, if product then -ROBUX - 6 else 0, 1, 0),
			TextSize = 28,
			Parent = card.footer,
		}, function(button)
			if locked then
				Bridge.open:Fire("research", requires)
				return
			elseif Economy.room(State.me, def) == 0 then
				Bridge.toast:Fire("info", Facts.others(State.me, def) or "")
				return
			elseif (stockOf(def.id) or 0) == 0 then
				local wished = State.me.shop.wish == def.id
				Actions.send(button, function()
					Bridge.sound:Fire("place")
					Bridge.toast:Fire(
						"good",
						if wished then "No wish any more" else `The shop brings {def.name} sooner!`
					)
				end, "WishItem", if wished then nil else def.id)
				return
			end
			buy(def, button, function(count)
				card.cheer("+" .. count)
			end)
		end, coin)
		if shown ~= def.id .. "start" then -- the banner has the arrow already
			Guide.mark("buy:" .. def.id, buyButton.root)
		end
		local robux: Ui.Button? = nil
		if product then
			robux = Store.buildingButton(def, product, {
				LayoutOrder = 2,
				Size = UDim2.new(0, ROBUX, 1, 0),
				TextSize = 26,
				Parent = card.footer,
			})
		end
		local auto: Ui.Button? = nil
		if State.me.research.done.auto_buy then
			local place: Ui.Props
			if wide then -- the row is only half a card there: it goes on the picture, or the price would be a sliver
				place = {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 15, 1, -15),
					Size = UDim2.fromOffset(84, if View.compact then View.touch else 42),
					ZIndex = 7,
					Parent = card.root,
				}
			else
				buyButton.root.Size = UDim2.new(1, -AUTO - 6 - (if product then ROBUX + 6 else 0), 1, 0)
				place = { LayoutOrder = 3, Size = UDim2.new(0, AUTO, 1, 0), Parent = card.footer }
			end
			place.Name, place.TextSize = "Auto", 21
			auto = Ui.button("Auto", "bark", place, function(button)
				Actions.send(
					button,
					nil,
					"SetAutoBuy",
					def.id,
					State.me.settings["autobuy:" .. def.id] ~= true
				)
			end)
		end
		-- on a phone a Robux price beside it, in half a card or with Auto, leaves only room for the price
		local short: ((number?) -> ())? = if View.compact
				and product
				and (auto or wide)
			then nil
			else Cards.short(buyButton)
		card.root.Parent = grid
		return function()
			local me = State.me
			local stock = stockOf(def.id)
			local full = Economy.room(me, def) == 0
			local absent = (stock or 0) == 0
			local wished = absent and me.shop.wish == def.id
			locked = requires ~= nil and not Economy.unlocked(me, def)
			card.root.LayoutOrder = sortKey(def)
			-- The button of what is not there says "Wish", so its price moves up here.
			local wishable = absent and Stock.wishable(me, def)
			card.setBadge(
				if wishable then price(def) elseif stock and stock > 0 and not full then "x" .. stock else nil,
				if wishable then Theme.soil else Theme.tones.leaf.lip
			)
			if locked then
				card.setStamp("RESEARCH NEEDED", "dew", Research.byId[requires :: string].name)
			elseif full then
				card.setStamp(if def.limit == 1 then "YOU HAVE IT" else `YOU HAVE ALL {def.limit}`, "leaf")
			elseif wished then
				card.setStamp("YOUR WISH IS COMING", "plum")
			elseif stock == 0 then
				card.setStamp("SOLD OUT", "berry")
			elseif not stock then
				card.setStamp("NOT ON THE SHELF", "stone")
			else
				card.setStamp(nil)
			end
			if def.workers then
				card.setPitch(Facts.chamber(me, def))
			end
			local others = if full then Facts.others(me, def) else nil -- more of the same, some other way
			coin.Visible = not locked and not full and not wishable
			buyButton.setText(
				if locked
					then "Learn it"
					elseif others then "Get more"
					elseif full then "Yours"
					elseif wished then "Wished"
					elseif wishable then "Wish"
					else price(def)
			)
			buyButton.setEnabled(locked or others ~= nil or wishable or not absent and not full)
			if locked or others then
				buyButton.setTone("dew")
			elseif wishable then
				buyButton.setTone(if wished then "stone" else "plum")
			else
				buyButton.setTone(if me.sugar >= cost(def) then "leaf" else "berry")
			end
			if short then
				short(
					if not (locked or full or absent) and me.sugar < cost(def)
						then cost(def) - me.sugar
						else nil
				)
			end
			if robux then
				robux.setEnabled(not locked and not full) -- sold out does not matter to it
			end
			if auto then
				auto.root.Visible = not (wide and locked) -- the name of the skill stands there
				auto.setTone(if me.settings["autobuy:" .. def.id] == true then "plum" else "bark")
			end
		end
	end

	local filled = BANNER + promised + (if about then 42 else 0) -- pixels of the list spoken for so far
	for rank, rarity in Rarity.order do
		local defs: { Types.BuildingDef } = {}
		for _, def in Buildings.list do
			if def.kind == kind and def.shop and def.rarity == rarity then
				table.insert(defs, def)
			end
		end
		if #defs == 0 then
			continue
		end
		local _, count = Art.section(rarity, Cards.tint(rarity), { LayoutOrder = rank * 2, Parent = list })
		local wide = rank >= WIDE or #defs <= 2 or #defs == 4 -- no card left alone in a row
		local columns = if wide then math.min(2, #defs) else 3
		local cell = Cards.width(width + 16, columns)
		local rows = math.ceil(#defs / columns)
		local grid = Ui.frame({
			LayoutOrder = rank * 2 + 1,
			Size = UDim2.new(1, 0, 0, rows * (Cards.height() + Cards.gap) - Cards.gap + 6),
			Parent = list,
		}, { Ui.grid(UDim2.fromOffset(cell, Cards.height()), Cards.gap) })
		for i, def in defs do
			local above = filled + (i - 1) // columns * (Cards.height() + Cards.gap)
			if above < ctx.height then
				table.insert(paints, shelf(def, grid, cell, wide))
			else -- starts out of sight
				ctx.later(function()
					local paint = shelf(def, grid, cell, wide)
					paint()
					table.insert(paints, paint)
				end)
			end
		end
		filled += rows * (Cards.height() + Cards.gap) + SECTION
		table.insert(paints, function()
			local n = 0
			for _, def in defs do
				n += stockOf(def.id) or 0
			end
			count.Text = if n > 0 then `{n} in stock` else ""
		end)
	end
	-- One pass per change, however many paths it touched. The banner comes last: its button wins the tutorial's arrow.
	local dirty = true
	local function mark()
		dirty = true
	end
	for _, path in { "me.shop", "me.sugar", "me.inventory", "me.buildings", "me.research", "me.settings" } do
		ctx.observe(path, mark)
	end
	ctx.tick(function()
		if dirty then
			dirty = false
			for _, paint in paints do
				paint()
			end
			feature()
		end
	end)
end

local function build(ctx: Window.Context)
	if ctx.tab == "codes" then
		codes(ctx)
	elseif ctx.tab == "passes" then
		Passes.build(ctx)
	else
		department(ctx)
	end
end

return {
	title = "Shop",
	icon = "shop",
	spends = "sugar",
	tabs = {
		{ id = "foragers", tone = TONE.foragers, sign = "•", label = "Foragers", icon = "m:seeds" },
		{ id = "chambers", tone = TONE.chambers, sign = "o", label = "Chambers", icon = "home" },
		{ id = "barracks", tone = TONE.barracks, sign = "x", label = "Barracks", icon = "soldier" },
		{ id = "special", tone = TONE.special, sign = "*", label = "Special", icon = "queens" },
		{ id = "decor", tone = TONE.decor, sign = "+", label = "Decor", icon = "m:leaves" },
		{ id = "passes", tone = TONE.passes, sign = "x", label = "Passes", icon = "robux" },
		{ id = "codes", tone = TONE.codes, sign = "?", label = "Codes", icon = "gift" },
	},
	tabOf = function(detail) -- { pass = key } shows that pass
		return if type(detail) == "table" and detail.pass then "passes" else nil
	end,
	build = build,
} :: Window.Screen
