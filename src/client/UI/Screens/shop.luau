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
local Marks = require(UI.Marks)
local Model3D = require(UI.Model3D)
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
local ROBUX, AUTO = 84, 70 -- widths of the smaller buttons
local GOAL_REACH = 4 -- a goal may cost this many times what the player holds
local NEWS = 44 -- the line above the shelves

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

---------------------------------------------------------------- the card that stands out

-- What is worth the biggest card right now. Only ever says what the shelves and the wallet say too.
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
	if goal and (not top or cost(goal) <= me.sugar * GOAL_REACH) then
		return goal
	end
	return top or later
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

-- One line above the shelves: when the next great find is sure to come, the wish, and the luck.
local function promises(ctx: Window.Context, row: Frame)
	local LUCK = 0.27 -- of the row
	local PART = (1 - LUCK) / 2
	Cards.luck(ctx, "shop", NEWS - 6, {
		Position = UDim2.fromScale(1 - LUCK, 0),
		Size = UDim2.new(LUCK, 0, 0, NEWS - 6),
		Parent = row,
	})
	local function half(x: number, icon: string, onPress: () -> ()): Cards.Strip
		local _, body = Ui.pressable({
			Position = UDim2.fromScale(x, 0),
			Size = UDim2.fromScale(PART, 1),
			Parent = row,
		}, onPress)
		return Cards.strip(icon, Theme.tones.bark.lip, NEWS - 6, {
			Size = UDim2.new(1, -Cards.gap, 0, NEWS - 6),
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
	local forager = false -- it tells of the better forager
	local promise = half(0, "gift", function()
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
	local wished = half(PART, "queens", function()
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
		promise.root.Visible = rarity ~= nil or forager
		if forager and better then
			light(promise, nil, nil, false, "gift")
			promise.label.Text = `Better forager in {Format.time(Stock.wait(me, better, now))}`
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

local GREAT = table.find(Rarity.order, "Legendary") :: number -- from here on a find is news
local function great(def: Types.BuildingDef): boolean
	return (table.find(Rarity.order, def.rarity) :: number) >= GREAT
end

-- The delivery clock and how many to buy at once stand beside the title, in the sky over the shelves.
local function header(ctx: Window.Context)
	local HIGH = if View.compact then 64 else 40
	local row = Ui.frame({
		Name = "Header",
		Position = UDim2.fromOffset(Cards.beside(ctx, true, "SHOP"), if View.compact then -92 else -80),
		Size = UDim2.fromOffset(500, HIGH),
		Parent = ctx.body,
	}, { Ui.list("x", 6) })
	local clock = Cards.strip("clock", Theme.tones.dew.lip, 40, {
		LayoutOrder = 1,
		Size = UDim2.fromOffset(if View.compact then 238 else 222, 40),
		Parent = row,
	})
	ctx.tick(function()
		local left = State.me.shop.restockAt - Clock.now()
		clock.label.Text = `New stock in {Format.time(left)}`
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
end

local function department(ctx: Window.Context)
	local kind = KIND[ctx.tab]
	header(ctx)
	local list = Ui.scroll({
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		Parent = ctx.body,
	})
	local news = Ui.frame({ Name = "News", Size = UDim2.new(1, -20, 0, NEWS), Parent = list })
	local about = Facts.kind(kind)
	local beginner = Facts.tutorial(State.me, State.world, nil) ~= nil
	if not beginner then -- one thing at a time for them
		promises(ctx, news)
	elseif about then
		local role = Cards.strip(
			about.icon,
			Theme.tones[about.tone].lip,
			NEWS - 6,
			{ Name = "Role", Parent = news },
			23
		)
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
	-- Phones: three across, the first one wider. Computers: four, and it takes the place of two.
	local GAP = Cards.gap
	local columns = if View.compact then 3 else 4
	local width = ctx.width - 18
	local cell = math.floor((width - GAP * (columns - 1)) / columns)
	local first = if View.compact then math.floor(cell * 1.24) else cell * 2 + GAP
	local beside = if View.compact then math.floor((width - first - GAP * 2) / 2) else cell
	local height = if View.compact then ctx.height - NEWS - 18 else 300
	local lines = Cards.lines(texts, beside)

	-- Great finds on the shelves come first, then all else there, then what may come back, then what still needs research.
	local function sortKey(def: Types.BuildingDef): number
		local stock = stockOf(def.id)
		local group = if not beginner
				and great(def)
				and (stock or 0) > 0
			then -1000
			elseif stock then 0
			elseif Economy.unlocked(State.me, def) then 1000
			else 2000
		return group + def.order
	end
	type Shelf = { def: Types.BuildingDef, card: Cards.Card, paint: () -> () }
	local shelves: { Shelf } = {}
	-- The wide one stays the same until new stock comes, or a card would slip away from under a finger.
	local star, chosenFor = pick(kind), State.me.shop.restockAt
	local function arrange()
		local order: { [Types.BuildingDef]: number } = {}
		for _, def in defs do
			order[def] = if def == star then -math.huge else sortKey(def)
		end
		table.sort(defs, function(a, b)
			return order[a] < order[b]
		end)
	end
	arrange()
	local function spot(def: Types.BuildingDef): (number, number, number)
		local at = table.find(defs, def) :: number
		local wide = if star and columns == 4 then 1 else 0 -- cells that the wide one takes beside its own
		if star and at == 1 then
			return 0, 0, first
		elseif star and at <= columns - wide then
			return first + GAP + (at - 2) * (beside + GAP), 0, beside
		end
		local cellAt = at - 1 + wide
		return cellAt % columns * (cell + GAP), cellAt // columns * (height + GAP), cell
	end
	local function place(shelf: Shelf)
		local x, y, wide = spot(shelf.def)
		shelf.card.root.Position = UDim2.fromOffset(x, NEWS + 4 + y)
		shelf.card.root.Size = UDim2.fromOffset(wide, height)
		local why = if shelf.def == star then reason(shelf.def) else nil
		shelf.card.setAside(why)
		shelf.card.setWall(
			if why
				then Theme.amber
				elseif great(shelf.def) and (stockOf(shelf.def.id) or 0) > 0 then Theme.light
				else nil
		)
	end
	local rows = math.ceil((#defs + (if star and columns == 4 then 1 else 0)) / columns)
	list.CanvasSize = UDim2.fromOffset(0, NEWS + rows * (height + GAP) + 6)

	-- Puts one card up and says how to bring it up to date.
	local function shelf(def: Types.BuildingDef): Shelf
		local _, _, wide = spot(def)
		local card = Cards.building(def, 0, wide, { height = height, lines = lines })
		local product = Store.forBuilding(def)
		local requires = def.requires
		local locked = false
		local coin, bright = Cards.coin("sugar", 30)
		local buyButton = Ui.button(price(def), "leaf", {
			LayoutOrder = 1,
			Size = UDim2.new(1, if product then -ROBUX - 6 else 0, 1, 0),
			TextSize = 30,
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
		Guide.mark("buy:" .. def.id, buyButton.root)
		local robux: Ui.Button? = nil
		if product then
			robux = Store.buildingButton(def, product, {
				LayoutOrder = 2,
				Size = UDim2.new(0, ROBUX, 1, 0),
				TextSize = 24,
				Parent = card.footer,
			})
		end
		local auto: Ui.Button? = nil
		if State.me.research.done.auto_buy then -- in the corner of the den: the row below belongs to the prices
			auto = Ui.button("Auto", "dew", {
				Name = "Auto",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -10, 0, card.den.Size.Y.Offset - (if View.compact then 36 else 26)),
				Size = UDim2.fromOffset(AUTO, if View.compact then View.touch - 10 else 36),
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
		local short = Cards.short(buyButton)
		local saved = Ui.frame({ -- how much of the price is there already
			Name = "Saved",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 5, 1, 0),
			BackgroundColor3 = Theme.amber,
			ZIndex = 3,
			Parent = buyButton.face,
		})
		card.root.Parent = list
		local function paint()
			local me = State.me
			local stock = stockOf(def.id)
			local full = Economy.room(me, def) == 0
			local absent = (stock or 0) == 0
			local wished = absent and me.shop.wish == def.id
			locked = requires ~= nil and not Economy.unlocked(me, def)
			-- The button of what is not there says "Wish", so its price moves up here.
			local wishable = absent and Stock.wishable(me, def)
			card.setCorner(
				if wishable
					then price(def)
					elseif stock == 1 and not full then "Last one!"
					elseif stock and stock > 0 and not full then `{Format.short(stock)} left`
					else nil
			)
			card.setState(
				if locked
					then "Not learned yet"
					elseif full then (if def.limit == 1
						then "You have it"
						else `You have all {def.limit}`)
					elseif wished then "Your wish is coming"
					elseif stock == 0 then "Sold out"
					elseif not stock then "Not here today"
					else nil
			)
			card.setLine(if locked then `Learn {Research.byId[requires :: string].name}` else Cards.line(def))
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
			local can = not (locked or full or absent) and me.sugar >= cost(def)
			buyButton.setTone(if can then "leaf" else "dew")
			bright(can)
			local saving = not (locked or full or absent or can)
			short(if saving then cost(def) - me.sugar else nil)
			saved.Visible = saving
			saved.Size = UDim2.new(if saving then me.sugar / cost(def) else 0, -10, 0, 5)
			if robux then
				robux.setEnabled(not locked and not full) -- sold out does not matter to it
			end
			if auto then
				auto.root.Visible = not locked
				auto.setTone(if me.settings["autobuy:" .. def.id] == true then "honey" else "dew")
			end
		end
		return { def = def, card = card, paint = paint }
	end
	local function add(def: Types.BuildingDef)
		local new = shelf(def)
		new.paint()
		place(new)
		table.insert(shelves, new)
	end
	for _, def in defs do
		local _, y = spot(def)
		if y < ctx.height then
			add(def)
		else -- starts out of sight
			ctx.later(function()
				add(def)
			end)
		end
	end

	-- One pass per change, however many paths it touched.
	local dirty = false
	for _, path in { "me.shop", "me.sugar", "me.inventory", "me.buildings", "me.research", "me.settings" } do
		ctx.observe(path, function()
			dirty = true
		end)
	end
	ctx.tick(function()
		if not dirty then
			return
		end
		dirty = false
		local step = Facts.tutorial(State.me, State.world, nil)
		if
			State.me.shop.restockAt ~= chosenFor
			or step and step.buy and (not star or star.id ~= step.buy)
		then
			star, chosenFor = pick(kind), State.me.shop.restockAt
		end
		arrange()
		for _, s in shelves do
			s.paint()
			place(s)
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
