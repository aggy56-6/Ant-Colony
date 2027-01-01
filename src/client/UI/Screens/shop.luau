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
local Crew = require(UI.Crew)
local Facts = require(UI.Facts)
local Guide = require(UI.Guide)
local Icons = require(UI.Icons)
local Kinds = require(UI.Kinds)
local Marks = require(UI.Marks)
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
local Passes = require(UI.Passes)
local Store = require(UI.Store)
local TextFit = require(UI.TextFit)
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
local ROBUX, AUTO = 84, 70 -- widths of the smaller buttons
local NEWS = 44 -- the line with the promises
local HOLD = 1.2 -- seconds after a press in which nothing moves under the finger
local LOCKED = "locked" -- the last shelf

local function codes(ctx: Window.Context)
	local WIDTH, HEIGHT = math.min(ctx.width, 760), 250 + View.touch * 2
	local LEFT = 280
	local box = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		Parent = ctx.body,
	}, {
		Art.den(Theme.clay, LEFT - 24, HEIGHT - 8, 46, { Position = UDim2.fromOffset(4, 4) }) :: any,
		Icons.view("gift", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromOffset(LEFT / 2 - 8, HEIGHT - 32),
			Size = UDim2.fromOffset(216, 216),
			ZIndex = 4,
		}, 0.04),
		Ui.fit("Got a code?", 52, {
			Position = UDim2.fromOffset(LEFT, 8),
			Size = UDim2.new(1, -LEFT, 0, 58),
			TextColor3 = Theme.light,
		}),
		Ui.fit("Codes give free Sugar and Amber. New ones come with updates.", 24, {
			Position = UDim2.fromOffset(LEFT, 72),
			Size = UDim2.new(1, -LEFT, 0, 60),
			TextColor3 = Theme.tones.honey.light,
			TextYAlignment = Enum.TextYAlignment.Top,
		}),
	})
	for i, prize in { { "sugar", "Uncommon" }, { "amber", "Legendary" } } do -- what they give
		Ui.frame({
			Position = UDim2.fromOffset(LEFT + (i - 1) * 124, 138),
			Size = UDim2.fromOffset(112, 84),
			Parent = box,
		}, {
			Art.den(Cards.tint(prize[2]), 104, 76, 14, { Position = UDim2.fromOffset(4, 4) }) :: any,
			Icons.view(prize[1], {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -10),
				Size = UDim2.fromOffset(66, 66),
				ZIndex = 3,
			}, 0.04),
		})
	end
	local input = Ui.input("Type it here", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, LEFT + 3, 1, -View.touch - 14),
		Size = UDim2.new(1, -LEFT - 6, 0, View.touch),
		Parent = box,
	})
	Ui.button("Redeem", "leaf", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, LEFT, 1, 0),
		Size = UDim2.new(1, -LEFT, 0, View.touch),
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
	Crew.ask(def, count, "Buy anyway", function()
		Actions.send(button, function()
			Bridge.sound:Fire("place")
			Bridge.toast:Fire(
				"good",
				if count > 1 then `{count}x {def.name} in your Stash` else `{def.name} is in your Stash`
			)
			bought(count)
		end, "BuyItem", def.id, count)
	end)
end

local function cost(def: Types.BuildingDef): number
	return Economy.price(State.me, def)
end
local function price(def: Types.BuildingDef): string
	return if def.cost == 0 then "Free" else Format.short(cost(def))
end

---------------------------------------------------------------- the one on top

-- What is worth the place on top right now. Only ever says what the shelves and the wallet say too.
local function pick(kind: string): Types.BuildingDef?
	local me = State.me
	local step = Facts.tutorial(me, State.world, nil)
	local wanted = if step and step.buy then Buildings.byId[step.buy] else nil
	if wanted and wanted.kind == kind and (stockOf(wanted.id) or 0) > 0 then
		return wanted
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
	return top or goal or later
end

-- Why it does, in a few words; nil when there is no reason left.
local function reason(def: Types.BuildingDef): string?
	local me = State.me
	if not Economy.unlocked(me, def) then
		return "Learn this next"
	elseif (stockOf(def.id) or 0) == 0 or Economy.room(me, def) == 0 then
		return nil
	end
	local step = Facts.tutorial(me, State.world, nil)
	if step and step.buy == def.id then
		return "Start here"
	end
	return if cost(def) <= me.sugar then "Best you can buy" else "Save up for this"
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

-- One line between the shelves: when the next great find is sure to come, the wish, and the luck.
local function promises(ctx: Window.Context, row: Frame)
	local LUCK = if View.compact then 0 else 0.27 -- of the row; phones show it beside the title
	local PART = (1 - LUCK) / 2
	if View.upright then -- or on a line of its own, where the title has no room beside it
		Cards.luck(ctx, "shop", NEWS - 6, {
			Position = UDim2.fromOffset(0, NEWS),
			Size = UDim2.new(1, 0, 0, NEWS - 6),
			Parent = row,
		})
	end
	if LUCK > 0 then
		Cards.luck(ctx, "shop", NEWS - 6, {
			Position = UDim2.fromScale(1 - LUCK, 0),
			Size = UDim2.new(LUCK, 0, 0, NEWS - 6),
			Parent = row,
		})
	end
	local function half(x: number, icon: string, onPress: () -> ()): Cards.Strip
		local _, body = Ui.pressable({
			Position = UDim2.fromScale(x, 0),
			Size = UDim2.new(PART, 0, 0, NEWS),
			Parent = row,
		}, onPress)
		return Cards.strip(icon, Theme.tones.bark.lip, NEWS - 6, {
			Size = UDim2.new(1, if x > 0 and LUCK == 0 then 0 else -Cards.gap, 0, NEWS - 6),
			Parent = body,
		}, 22)
	end

	-- What is there now wears its own colour, with its picture; what is still to come a darker shade of it.
	local function light(
		strip: Cards.Strip,
		rarity: string?,
		def: Types.BuildingDef?,
		there: boolean,
		icon: string
	)
		local tint = if rarity then Cards.tint(rarity) else Theme.tones.leaf.face
		local color = if there then tint else Ui.shade(tint, -0.45)
		strip.color(color)
		strip.label.TextColor3 = Cards.on(color)
		strip.picture(if def then def.id else icon, function()
			return if def
				then Model3D.building(def.id, Cards.colonyColor(), nil, { zoom = 1.16 })
				else Icons.view(icon, nil, 0.04)
		end)
	end
	local here: Types.BuildingDef? = nil
	local rarity: string? = nil
	local coming: string? = nil -- the kind of building of which a better one is told
	local promise = half(0, "gift", function()
		if here then
			ctx.select(tabOf(here))
		elseif coming then
			Bridge.toast:Fire(
				"info",
				if coming == "barracks"
					then "Barracks better than yours are sure to come. Keep your Sugar for them!"
					else `A {coming} better than yours is sure to come. Keep your Sugar for it!`
			)
		elseif rarity then
			Bridge.toast:Fire(
				"info",
				`One {rarity} building or better is sure to come. The time runs while you play.`
			)
		end
	end)
	local wished = half(PART, "queens", function()
		local wish = if State.me.shop.wish then Buildings.byId[State.me.shop.wish] else nil
		if wish then
			ctx.select(tabOf(wish))
		else
			Bridge.toast:Fire(
				"info",
				"Tap Wish on any building. The closer you are to its price, the faster it comes!"
			)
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
		-- the better one that comes first
		local better: number?, kind = nil, "forager"
		for _, one in Stock.kinds do
			local wait = if here then nil else Stock.betterDue(me, one)
			if wait and (not better or wait < better) then
				better, kind = wait, one
			end
		end
		coming = if better and (due == nil or better <= due) then kind else nil
		promise.root.Visible = rarity ~= nil or coming ~= nil
		if coming and better then
			light(promise, nil, nil, false, "gift")
			promise.label.Text = `Better {kind} in {Format.time(Stock.wait(me, better, now))}`
		elseif rarity and due then
			light(promise, if here then here.rarity else rarity, here, here ~= nil, "gift")
			promise.label.Text = if here
				then `{here.rarity} is here: {here.name}!`
				else `{rarity} for sure in {Format.time(Stock.wait(me, due, now))}`
		end
		local wish = if me.shop.wish then Buildings.byId[me.shop.wish] else nil
		local wishDue = Stock.wishDue(me)
		if wish and (stockOf(wish.id) or 0) > 0 then
			wished.label.Text = `{wish.name} is here now!`
		elseif wish and wishDue then
			wished.label.Text = `Wish: {wish.name} in {Format.time(Stock.wait(me, wishDue, now))}`
		else
			wished.label.Text = "Make a wish!"
		end
		light(
			wished,
			if wish then wish.rarity else "Epic",
			wish,
			wish ~= nil and (stockOf(wish.id) or 0) > 0,
			"queens"
		)
	end)
end

---------------------------------------------------------------- the shelves

-- The delivery clock and how many to buy at once stand beside the title, in the sky over the shelves.
local function header(ctx: Window.Context, beginner: boolean)
	local HIGH = if View.compact then 64 else 40
	local row = Ui.frame({
		Name = "Header",
		Position = UDim2.fromOffset(
			Cards.beside(ctx, true, "SHOP"),
			if View.upright then -View.touch - 14 elseif View.compact then -92 else -80
		),
		Size = UDim2.fromOffset(500, HIGH),
		Parent = ctx.body,
	}, { Ui.list("x", 6) })
	local clock = Cards.strip("clock", Theme.tones.dew.lip, 40, {
		LayoutOrder = 1,
		Size = UDim2.fromOffset(if View.compact then 162 else 222, 40),
		Parent = row,
	})
	ctx.tick(function()
		local left = State.me.shop.restockAt - Clock.now()
		clock.label.Text = `{if View.compact then "New" else "New stock"} in {Format.time(left)}`
		clock.fill(1 - left / Game.SHOP_RESTOCK)
	end)
	-- One acorn or a chest full of them; the chosen one is lit.
	local paints: { () -> () } = {}
	local function paint()
		for _, fn in paints do
			fn()
		end
	end
	for i, choice in { { "x1", false, "stash" }, { "Max", true, "chest" } } :: { { any } } do
		local size = if View.compact then 28 else 22
		local _, body = Ui.pressable({
			Name = choice[1],
			LayoutOrder = i + 1,
			Size = UDim2.fromOffset((if View.compact then 60 else 46) + i * 12, HIGH),
			Parent = row,
		}, function()
			bulk = choice[2]
			paint()
		end)
		local slab = Ui.slab(Theme.soil, 5)
		slab.Parent = body
		local label = Ui.fit(choice[1], 23, {
			Position = UDim2.fromOffset(size + 8, 3),
			Size = UDim2.new(1, -size - 11, 1, -6),
			Parent = body,
		})
		local at = { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Parent = body }
		local dark = Marks.at(choice[3], size, at, { Theme.ink, Theme.tones.leaf.light, Theme.clay })
		local light = Marks.at(choice[3], size, at, { Theme.light, Theme.tones.leaf.lip, Theme.amber })
		table.insert(paints, function()
			local on = bulk == choice[2]
			slab.BackgroundColor3 = if on then Theme.tones.leaf.light else Theme.tones.leaf.lip
			label.TextColor3 = if on then Theme.ink else Theme.light
			dark.Visible, light.Visible = on, not on
		end)
	end
	paint()
	if View.compact and not beginner and not View.upright then
		Cards.luck(
			ctx,
			"shop",
			40,
			{ LayoutOrder = 4, Size = UDim2.fromOffset(112, HIGH), Parent = row },
			true
		)
	end
end

type Status = {
	stock: number?,
	locked: boolean,
	full: boolean,
	absent: boolean,
	wished: boolean,
	wishable: boolean,
	others: string?, -- more of the same, some other way
	can: boolean,
	saving: boolean,
}
local function statusOf(def: Types.BuildingDef): Status
	local me = State.me
	local stock = stockOf(def.id)
	local locked = not Economy.unlocked(me, def)
	local full = Economy.room(me, def) == 0
	local absent = (stock or 0) == 0
	local can = not (locked or full or absent) and me.sugar >= cost(def)
	return {
		stock = stock,
		locked = locked,
		full = full,
		absent = absent,
		wished = absent and me.shop.wish == def.id,
		wishable = absent and Stock.wishable(me, def),
		others = if full then Facts.others(me, def) else nil,
		can = can,
		saving = not (locked or full or absent or can),
	}
end
local function left(s: Status): string?
	return if s.absent
			or s.full
			or s.locked
		then nil
		elseif s.stock == 1 then "Last one!"
		else `{Format.short(s.stock :: number)} left`
end

-- How long a wish for it would take from now, short enough for a button.
local function soon(def: Types.BuildingDef): string
	local wait = Stock.wait(State.me, Stock.wishLength(State.me, def), Clock.now())
	return if wait >= 3600 then `{math.ceil(wait / 3600)}h` else `{math.ceil(wait / 60)}m`
end

local pressed = 0 -- when a price was last tapped

-- The price with everything it can say instead, and Robux beside it. `ready` may refuse a press.
local function prices(
	def: Types.BuildingDef,
	footer: Frame,
	size: number,
	cheer: (string) -> (),
	ready: (() -> boolean)?
): (GuiObject, (Status) -> ())
	local product = Store.forBuilding(def)
	local coin, bright = Cards.coin("sugar", size)
	local button = Ui.button(price(def), "leaf", {
		LayoutOrder = 1,
		Size = UDim2.new(1, if product then -ROBUX - 6 else 0, 1, 0),
		TextSize = size,
		Parent = footer,
	}, function(button)
		if ready and not ready() then
			return
		end
		pressed = os.clock()
		local s = statusOf(def)
		if s.locked then
			Bridge.open:Fire("research", def.requires)
		elseif s.full then
			Bridge.toast:Fire("info", s.others or "")
		elseif s.absent then
			Actions.send(button, function()
				Bridge.sound:Fire("place")
				Bridge.toast:Fire(
					"good",
					if s.wished
						then "No wish any more"
						else `{def.name} is on its way! The more Sugar you have, the faster it comes.`
				)
			end, "WishItem", if s.wished then nil else def.id)
		else
			buy(def, button, function(count)
				cheer("+" .. count)
			end)
		end
	end, coin)
	local robux: Ui.Button? = nil
	if product then
		robux = Store.buildingButton(def, product, {
			LayoutOrder = 2,
			Size = UDim2.new(0, ROBUX, 1, 0),
			TextSize = 24,
			Parent = footer,
		})
	end
	local short = Cards.short(button)
	local saved = Ui.frame({ -- how much of the price is there already
		Name = "Saved",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 5, 1, 0),
		BackgroundColor3 = Theme.amber,
		ZIndex = 3,
		Parent = button.face,
	})
	return button.root,
		function(s: Status)
			local me = State.me
			coin.Visible = not s.locked and not s.full and not s.wishable
			button.setText(
				if s.locked
					then "Learn it"
					elseif s.others then "Get more"
					elseif s.full then "Yours"
					elseif s.wished then "Wished"
					elseif s.wishable then "Wish: " .. soon(def)
					else price(def)
			)
			button.setEnabled(s.locked or s.others ~= nil or s.wishable or not s.absent and not s.full)
			button.setTone(if s.can then "leaf" else "dew")
			bright(s.can)
			short(if s.saving then cost(def) - me.sugar else nil)
			saved.Visible = s.saving
			saved.Size = UDim2.new(if s.saving then me.sugar / cost(def) else 0, -10, 0, 5)
			if robux then
				robux.setEnabled(not s.locked and not s.full) -- sold out does not matter to it
			end
		end
end

-- The other facts about the one on top, on one line under what it does: as many as there is room for.
local function more(def: Types.BuildingDef, line: TextLabel, room: number, height: number): Frame
	local size = if View.compact then 22 else 17
	local row = Ui.frame({
		Name = "More",
		AnchorPoint = Vector2.new(0, 1),
		Position = line.Position + UDim2.new(0, 0, line.Size.Y.Scale, line.Size.Y.Offset + 4),
		Size = UDim2.fromOffset(room, size + 4),
		ZIndex = 3,
	}, { Ui.list("x", 5) })
	local rest = line.Size.Y.Scale * height + line.Size.Y.Offset - size - 4
	if Ui.room(Cards.line(def), room) > rest then
		return row -- a whole sentence needs the place
	end
	line.Size -= UDim2.fromOffset(0, size + 4)
	local x = 0
	for i, fact in Cards.more(def) do
		local wide = math.ceil(TextFit.width(fact.text, size) / TextFit.WIDE) + 6
		if x + size + 9 + wide > room then
			break
		end
		x += size + 9 + wide + 15
		Ui.frame({ LayoutOrder = i, Size = UDim2.fromOffset(size + 9 + wide, size + 4), Parent = row }, {
			Art.sign(fact.icon, size + 4) :: any,
			Ui.fit(fact.text, size, {
				Position = UDim2.fromOffset(size + 9, 0),
				Size = UDim2.new(1, -size - 9, 1, 0),
			}),
		})
	end
	return row
end

type Feature = { show: (Types.BuildingDef?) -> (), paint: () -> (), button: () -> GuiObject? }
-- The best one, alone on top: its den at the left, all there is to say and the price at the right.
local function feature(width: number, height: number, parent: Instance): Feature
	local shown: Types.BuildingDef? = nil
	local holder: Frame? = nil
	local paint: (() -> ())?, button: GuiObject? = nil, nil
	local since = 0
	local function make(def: Types.BuildingDef)
		local tint = Cards.tint(def.rarity)
		local PAD = 10
		local wide = math.floor(width * 0.42)
		local x = wide + PAD * 2 + 8
		local TOP, NAME = if View.compact then 40 else 34, if View.compact then 46 else 40
		local inner = height - PAD * 2 - 6
		local grow = Instance.new("UIScale")
		local den = Art.den(tint, wide - 8, inner - 8, if View.compact then 36 else 30, {
			Position = UDim2.fromOffset(PAD + 4, PAD + 4),
		})
		local picture = Model3D.building(def.id, Cards.colonyColor(), nil, {
			zoom = 1.16,
			outline = if View.compact then nil else 0.035,
		})
		Ui.apply(picture, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromOffset(PAD + wide / 2, PAD + inner - 20),
			Size = UDim2.fromOffset(inner - 30, inner - 30),
			ZIndex = 3,
		}, { grow })
		local head = Cards.strip(nil, Theme.amber, TOP, {
			Position = UDim2.fromOffset(x, PAD),
			Size = UDim2.new(1, -x - PAD, 0, TOP),
		}, if View.compact then 27 else 22)
		local stock = Ui.fit("", if View.compact then 24 else 20, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 2),
			Size = UDim2.new(0.34, 0, 1, -6),
			TextColor3 = Theme.ink,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 3,
			Parent = head.root,
		})
		head.label.Size = UDim2.new(0.66, -TOP - 24, 1, -6)
		head.label.TextColor3 = Theme.ink
		local footer = Ui.frame({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, x, 1, -PAD - 6),
			Size = UDim2.new(1, -x - PAD, 0, View.touch),
			ZIndex = 3,
		}, { Ui.list("x", 6) })
		local RARE = if View.compact then 128 else 104
		local line = Ui.fit("", if View.compact then 24 else 19, {
			Position = UDim2.fromOffset(x, PAD + TOP + NAME + 4),
			Size = UDim2.new(1, -x - PAD, 1, -(PAD * 2 + TOP + NAME + View.touch + 18)),
			TextColor3 = Theme.tones.honey.light,
			TextYAlignment = Enum.TextYAlignment.Top,
			ZIndex = 3,
		})
		local floor = Ui.frame({
			Position = UDim2.fromOffset(PAD + 4, PAD + inner - (if View.compact then 34 else 28)),
			Size = UDim2.fromOffset(wide - 8, if View.compact then 27 else 22),
			ZIndex = 5,
		}, { Ui.list("x", 5, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
		local gain, sign = Cards.floor(def)
		if gain and sign then
			local size = if View.compact then 23 else 18
			Art.sign(sign, size + 4, { LayoutOrder = 1, Parent = floor })
			Ui.label(gain, size, {
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.new(0, 0, 1, 0),
				TextTruncate = Enum.TextTruncate.None,
				Parent = floor,
			})
		end
		local root = Ui.frame({
			Name = "Best",
			Size = UDim2.fromOffset(width, height),
			Parent = parent,
		}, {
			Ui.slab(Ui.shade(tint, -0.62), 6) :: any,
			den,
			picture,
			floor,
			head.root,
			Ui.fit(def.name, if View.compact then 42 else 36, {
				Name = "Title",
				Position = UDim2.fromOffset(x, PAD + TOP + 4),
				Size = UDim2.new(1, -x - PAD - RARE - 8, 0, NAME),
				TextColor3 = Theme.light,
				ZIndex = 3,
			}),
			Ui.frame({
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -PAD, 0, PAD + TOP + 4 + NAME / 2),
				Size = UDim2.fromOffset(RARE, if View.compact then 32 else 26),
				ZIndex = 3,
			}, {
				Ui.slab(tint, 4) :: any,
				Ui.fit(def.rarity, if View.compact then 23 else 18, {
					Position = UDim2.fromOffset(5, 1),
					Size = UDim2.new(1, -10, 1, -4),
					TextColor3 = Cards.on(tint),
					TextXAlignment = Enum.TextXAlignment.Center,
				}),
			}),
			line,
			footer,
		})
		if def.kind == "special" then
			Kinds.tag(
				def,
				wide - 20,
				{ Position = UDim2.fromOffset(PAD + 10, PAD + 10), ZIndex = 5, Parent = root }
			)
		end
		more(def, line, width - x - PAD, height).Parent = root
		Cards.explain(def, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromOffset(PAD + 12, PAD + inner - (if View.compact then 44 else 36)),
			ZIndex = 7,
			Parent = root,
		})
		local size = Motion.spring(root, 1, 2.6, 0.4, function(value)
			grow.Scale = value
		end)
		local press, bring = prices(def, footer, 34, function(text)
			size.kick(7)
			Motion.burst(den, Theme.spark)
			Motion.float(root, function()
				return Ui.label(text, 46, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(PAD + wide / 2, inner * 0.55),
					Size = UDim2.fromOffset(160, 50),
					TextColor3 = Theme.light,
					TextXAlignment = Enum.TextXAlignment.Center,
					ZIndex = 8,
				}, 4)
			end)
		end, function() -- it may just have become another one
			return os.clock() - since > 0.5
		end)
		holder, button = root, press
		paint = function()
			local s = statusOf(def)
			local why = reason(def) or ""
			head.label.Text = why
			local color = if s.can or why == "Start here" then Theme.amber else Theme.tones.dew.lip
			head.color(color)
			head.label.TextColor3 = Cards.on(color)
			stock.TextColor3 = Cards.on(color)
			local mark = if s.locked then "book" elseif s.can then "crown" else "sugar"
			head.picture(mark, function()
				return Marks.at(mark, TOP - 8)
			end)
			stock.Text = left(s) or ""
			line.Text = if s.locked and def.requires
				then `Learn {Research.byId[def.requires].name}`
				else Cards.line(def)
			bring(s)
		end
	end
	return {
		show = function(def)
			if def == shown then
				return
			end
			if holder then
				holder:Destroy()
				since = os.clock()
			end
			shown, holder, paint, button = def, nil, nil, nil
			if def then
				make(def)
			end
		end,
		paint = function()
			if paint then
				paint()
			end
		end,
		button = function()
			return button
		end,
	}
end

-- The heading of a shelf in the colour of its rarity: as many blocks as its rank, its word, and how many are there.
type Heading = { root: Frame, count: (number) -> () }
local function heading(key: string, height: number, parent: Instance): Heading
	local locked = key == LOCKED
	local color = if locked then Theme.tones.stone.face else Cards.tint(key)
	local on = Cards.on(color)
	local root = Ui.frame({ Name = "Head_" .. key, Parent = parent }, { Ui.slab(color, 5) })
	local x = 12
	if locked then
		Marks.at("lock", height - 14, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, x, 0.5, -2),
			ZIndex = 3,
			Parent = root,
		})
		x += height - 4
	else
		for i = 1, table.find(Rarity.order, key) :: number do
			Ui.frame({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, x, 0.5, -2),
				Size = UDim2.fromOffset(9, height - 20),
				BackgroundColor3 = on,
				ZIndex = 3,
				Parent = root,
			})
			x += 13
		end
		x += 6
	end
	local size = if View.compact then 28 else 23
	Ui.fit(if locked then "Not learned yet" else key, size, {
		Position = UDim2.fromOffset(x, 1),
		Size = UDim2.new(0.6, -x, 1, -5),
		TextColor3 = on,
		ZIndex = 3,
		Parent = root,
	})
	local count = Ui.fit("", if View.compact then 24 else 19, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 1),
		Size = UDim2.new(0.4, -12, 1, -5),
		TextColor3 = on,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = root,
	})
	return {
		root = root,
		count = function(n)
			count.Text = if locked then "" elseif n > 0 then `{n} in stock` else "Not here today"
		end,
	}
end

type Group = { key: string, defs: { Types.BuildingDef }, stocked: number, y: number }

local function department(ctx: Window.Context)
	local kind = KIND[ctx.tab]
	local compact, upright = View.compact, View.upright
	local tell = if upright then NEWS * 2 else NEWS -- height of the promises
	local about = Facts.kind(kind)
	local beginner = Facts.tutorial(State.me, State.world, nil) ~= nil
	header(ctx, beginner)

	-- What stays in place over the list: the ways to the shelves, or for beginners what this is all about.
	local BAR = if compact then 64 else 42
	local REAL = View.scale * View.windowZoom -- a list scrolls in real pixels
	local WAY = 112 -- the least a rarity needs there; upright they are drawn along when they do not fit
	local bar: any = Ui.frame({ Name = "Jumps", Size = UDim2.new(1, -18, 0, BAR), Parent = ctx.body })
	if upright and not beginner then
		bar:Destroy()
		bar = Ui.scroll({
			Name = "Jumps",
			Size = UDim2.new(1, -2, 0, BAR),
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 0,
			Parent = ctx.body,
		})
	end
	local list = Ui.scroll({
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		Position = UDim2.fromOffset(0, BAR),
		Size = UDim2.new(1, 0, 1, -BAR),
		Parent = ctx.body,
	})
	local room = ctx.height - BAR
	local news: Frame? = nil
	if not beginner then -- one thing at a time for them
		local row = Ui.frame({ Name = "News", Size = UDim2.new(1, -18, 0, tell), Parent = list })
		promises(ctx, row)
		news = row
	elseif about then
		local role =
			Cards.strip(about.icon, Theme.tones[about.tone].lip, BAR - 8, { Name = "Role", Parent = bar }, 23)
		role.label.Text = about.role
	end

	local defs: { Types.BuildingDef } = {}
	local texts: { string } = {}
	for _, def in Buildings.list do
		if def.kind == kind and def.shop then
			table.insert(defs, def)
			table.insert(texts, Cards.line(def))
		end
	end
	local GAP = Cards.gap
	local columns = if upright then 2 elseif compact then 3 else 4
	local width = ctx.width - 18
	local cell = math.floor((width - GAP * (columns - 1)) / columns)
	local lines = Cards.lines(texts, cell)
	local height = View.touch + (if compact then 236 else 206) + lines
	local BIG = if compact then 254 else 218 -- the one on top
	local HEAD = if compact then 42 else 36

	---- where everything stands

	local groups: { Group } = {}
	local spots: { [Types.BuildingDef]: Vector2 } = {}
	-- Every rarity on a shelf of its own: the best that is in stock first, then those with nothing today, at the end what
	-- is not learned. On a shelf the dearest comes first, and what cannot be bought last.
	local function arrange(top: boolean): number
		local byKey: { [string]: Group } = {}
		local order: { [Types.BuildingDef]: number } = {}
		groups = {}
		for _, def in defs do
			local s = statusOf(def)
			local key = if s.locked then LOCKED else def.rarity
			local known = byKey[key]
			local group: Group = known or { key = key, defs = {}, stocked = 0, y = 0 }
			if not known then
				byKey[key] = group
				table.insert(groups, group)
			end
			table.insert(group.defs, def)
			group.stocked += if s.absent or s.locked then 0 else 1
			order[def] = if s.locked
				then def.cost
				else (if s.stock == nil then 3 elseif s.absent then 2 elseif s.full then 1 else 0) * 1e30
					- def.cost
		end
		local function rank(group: Group): number
			return if group.key == LOCKED
				then -100
				else (table.find(Rarity.order, group.key) :: number) - (if group.stocked > 0
					then 0
					else 50)
		end
		table.sort(groups, function(a, b)
			return rank(a) > rank(b)
		end)
		local y = if top then BIG + GAP else 0
		local function inform()
			if news then
				news.Position = UDim2.fromOffset(0, y)
				y += tell + 8
			end
		end
		if not compact then
			inform()
		end
		for i, group in groups do
			table.sort(group.defs, function(a, b)
				return if order[a] == order[b] then a.order < b.order else order[a] < order[b]
			end)
			group.y = y
			y += HEAD + 8
			for n, def in group.defs do
				spots[def] =
					Vector2.new((n - 1) % columns * (cell + GAP), y + (n - 1) // columns * (height + GAP))
			end
			y += math.ceil(#group.defs / columns) * (height + GAP) + 6
			if i == 1 and compact then -- the first view of a phone belongs to the shelves
				inform()
			end
		end
		return y
	end

	---- the ways to them

	local chips: { [string]: (boolean) -> () } = {}
	local jumped: { key: string, at: number }? = nil
	local canvas = 0
	local function current(): string
		local at = list.CanvasPosition.Y / REAL
		if jumped and math.abs(at - jumped.at) < 3 then
			return jumped.key
		end
		local key = "Best"
		if at > 8 then
			for _, group in groups do
				if group.y <= at + room * 0.35 then
					key = group.key
				end
			end
		end
		return key
	end
	local lit = ""
	local begins: { [string]: number } = {} -- where each of them is along the bar
	local function light()
		local key = current()
		if key ~= lit then
			lit = key
			for name, paint in chips do
				paint(name == key)
			end
			if upright and begins[key] then
				Ui.tween(
					bar,
					0.25,
					{ CanvasPosition = Vector2.new(math.max(0, begins[key] - WAY) * REAL, 0) }
				)
			end
		end
	end
	local drawn = ""
	local function drawChips(top: boolean)
		if beginner then
			return
		end
		local key = tostring(top)
		for _, group in groups do
			key ..= `{group.key}{group.stocked > 0}`
		end
		if key == drawn then
			return
		end
		drawn, lit = key, ""
		Ui.clear(bar)
		table.clear(chips)
		local ways: { { key: string, y: number, color: Color3, there: boolean } } = {}
		if top then
			table.insert(ways, { key = "Best", y = 0, color = Theme.amber, there = true })
		end
		for _, group in groups do
			table.insert(ways, {
				key = group.key,
				y = group.y,
				color = if group.key == LOCKED then Theme.tones.stone.face else Cards.tint(group.key),
				there = group.stocked > 0,
			})
		end
		local locked = #groups > 0 and groups[#groups].key == LOCKED
		local LOCK = if compact then 70 else 54
		local n = #ways - (if locked then 1 else 0)
		local each = math.min(
			if compact then 168 else 132,
			math.floor((width - (if locked then LOCK + 10 else 0) - (n - 1) * 10) / math.max(1, n))
		)
		if upright then
			each = math.max(each, WAY)
			bar.CanvasSize = UDim2.fromOffset(n * (each + 10) + (if locked then LOCK else -10), 0)
		end
		local x = 0
		for _, way in ways do
			begins[way.key] = x
			local wide = if way.key == LOCKED then LOCK else each
			local _, body = Ui.pressable({
				Name = "Jump_" .. way.key,
				Position = UDim2.fromOffset(x, 0),
				Size = UDim2.fromOffset(wide, BAR),
				Parent = bar,
			}, function()
				local y = 0
				for _, group in groups do
					y = if group.key == way.key then group.y - 5 else y
				end
				y = math.min(y, math.max(0, canvas - room))
				jumped = { key = way.key, at = y }
				Ui.tween(list, 0.25, { CanvasPosition = Vector2.new(0, y * REAL) })
				light()
			end)
			x += wide + 10
			local slab = Ui.slab(way.color, 5)
			slab.Size = UDim2.new(1, 0, 0, BAR - 8)
			slab.Parent = body
			local under = Ui.frame({ -- marks where one is
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 0, BAR - 10),
				Size = UDim2.new(1, -16, 0, 5),
				BackgroundColor3 = Theme.light,
				ZIndex = 4,
				Parent = body,
			})
			local word: TextLabel? = nil
			if way.key == LOCKED then
				Marks.at("lock", BAR - 22, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0, BAR / 2 - 5),
					ZIndex = 3,
					Parent = body,
				})
			else
				word = Ui.fit(way.key, if compact then 25 else 20, {
					Position = UDim2.fromOffset(5, 1),
					Size = UDim2.new(1, -10, 0, BAR - 14),
					TextXAlignment = Enum.TextXAlignment.Center,
					ZIndex = 3,
					Parent = body,
				})
			end
			chips[way.key] = function(on)
				local color = if on then way.color else Ui.shade(way.color, if way.there then -0.3 else -0.6)
				slab.BackgroundColor3 = color
				under.Visible = on
				under.BackgroundColor3 = Cards.on(color)
				if word then
					word.TextColor3 = if way.there or on then Cards.on(color) else Theme.text
				end
			end
		end
		light()
	end
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(light)

	---- what stands there

	local best = feature(width, BIG, list)
	local star = pick(kind)
	local heads: { [string]: Heading } = {}
	type Shelf = { def: Types.BuildingDef, card: Cards.Card, button: GuiObject, paint: () -> () }
	local shelves: { Shelf } = {}
	local function place(shelf: Shelf)
		local at = spots[shelf.def]
		shelf.card.root.Position = UDim2.fromOffset(at.X, at.Y)
		local first = shelf.def == star
		shelf.card.setAside(if first and statusOf(shelf.def).can then "Best" else nil)
		shelf.card.setWall(if first then Theme.amber else nil)
		-- What a lesson points at is the price on top, where that is the same thing.
		Guide.mark("buy:" .. shelf.def.id, (if first then best.button() else nil) or shelf.button)
	end
	local function stand()
		canvas = arrange(star ~= nil)
		list.CanvasSize = UDim2.fromOffset(0, canvas)
		for _, head in heads do
			head.root.Visible = false
		end
		for _, group in groups do
			local head = heads[group.key] or heading(group.key, HEAD, list)
			heads[group.key] = head
			head.root.Visible = true
			head.root.Position = UDim2.fromOffset(0, group.y)
			head.root.Size = UDim2.fromOffset(width, HEAD)
			head.count(group.stocked)
		end
		drawChips(star ~= nil)
		for _, s in shelves do
			place(s)
		end
	end

	-- Puts one card up and says how to bring it up to date.
	local function shelf(def: Types.BuildingDef): Shelf
		local card =
			Cards.building(def, 0, cell, { height = height, lines = lines, kind = kind == "special" })
		card.root.Name = "Item_" .. def.id
		local button, bring = prices(def, card.footer, 30, card.cheer)
		local auto: Ui.Button? = nil
		if State.me.research.done.auto_buy then -- in the corner of the den: the row below belongs to the prices
			auto = Ui.button("Auto", "dew", {
				Name = "Auto",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -10, 0, card.den.Size.Y.Offset - (if compact then 36 else 26)),
				Size = UDim2.fromOffset(AUTO, if compact then View.touch - 10 else 36),
				TextSize = 20,
				ZIndex = 7,
				Parent = card.root,
			}, function(button)
				Actions.send(
					button,
					nil,
					"SetAutoBuy",
					def.id,
					State.me.settings["autobuy:" .. def.id] ~= true
				)
			end)
		end
		card.root.Parent = list
		local function paint()
			local me = State.me
			local s = statusOf(def)
			-- The button of what is not there says "Wish", so its price moves up here.
			card.setCorner(if s.wishable then price(def) else left(s))
			card.setState(
				if s.locked
					then "Not learned yet"
					elseif s.full then (if def.limit == 1
						then "You have it"
						else `You have all {def.limit}`)
					elseif s.wished then "Your wish is coming"
					elseif s.stock == 0 then "Sold out"
					elseif not s.stock then "Not here today"
					else nil
			)
			card.setLine(
				if s.locked and def.requires
					then `Learn {Research.byId[def.requires].name}`
					else Cards.line(def)
			)
			bring(s)
			if auto then
				auto.root.Visible = not s.locked
				auto.setTone(if me.settings["autobuy:" .. def.id] == true then "honey" else "dew")
			end
		end
		return { def = def, card = card, button = button, paint = paint }
	end
	best.show(star)
	best.paint()
	stand()
	if star then -- there before its card is
		Guide.mark("buy:" .. star.id, best.button() :: GuiObject)
	end
	local function add(def: Types.BuildingDef)
		local new = shelf(def)
		new.paint()
		place(new)
		table.insert(shelves, new)
	end
	for _, group in groups do
		for _, def in group.defs do
			if spots[def].Y < room then
				add(def)
			else -- starts out of sight
				ctx.later(function()
					add(def)
				end)
			end
		end
	end

	-- One pass per change, however many paths it touched.
	local dirty, moved = false, false
	for _, path in { "me.shop", "me.sugar", "me.inventory", "me.buildings", "me.research", "me.settings" } do
		ctx.observe(path, function()
			dirty = true
		end)
	end
	ctx.tick(function()
		if dirty then
			dirty, moved = false, true
			best.paint()
			for _, s in shelves do
				s.paint()
			end
		end
		if moved and os.clock() - pressed > HOLD then
			moved = false
			star = pick(kind)
			best.show(star)
			best.paint()
			stand()
		end
	end)
end

local function build(ctx: Window.Context)
	if ctx.tab == "codes" then
		codes(ctx)
	elseif ctx.tab == "passes" then
		Passes.build(ctx, "SHOP")
	else
		department(ctx)
	end
end

return {
	title = "Shop",
	style = "shop",
	icon = "shop",
	spends = "sugar",
	tabs = {
		{ id = "foragers", label = "Foragers", icon = "m:seeds" },
		{ id = "chambers", label = "Chambers", icon = "home" },
		{ id = "barracks", label = "Barracks", icon = "soldier" },
		{ id = "special", label = "Special", icon = "queens" },
		{ id = "decor", label = "Decor", icon = "m:leaves" },
		{ id = "passes", label = "Passes", icon = "robux" },
		{ id = "codes", label = "Codes", icon = "gift" },
	},
	tabOf = function(detail) -- { pass = key } shows that pass
		return if type(detail) == "table" and detail.pass then "passes" else nil
	end,
	build = build,
} :: Window.Screen
