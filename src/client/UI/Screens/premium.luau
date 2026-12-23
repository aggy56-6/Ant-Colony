--!strict
-- Everything sold for Robux. Anything whose id is still 0 has no product on Roblox yet and only says "Coming soon".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Shop = require(Shared.Config.Shop)
local Economy = require(Shared.Logic.Economy)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local Icons = require(UI.Icons)
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
local Store = require(UI.Store)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local PASS_ICON = {
	auto_collect = "m:crumbs",
	auto_sell = "sell",
	double_workers = "worker",
	custom_colony = "flag",
	fast_dig = "shovel",
	fast_mind = "research",
	double_sugar = "sugar",
	double_speed = "m:seeds",
	extra_queen = "queens",
	night_shift = "night",
	swift = "speed",
} :: { [string]: string }
local PACK_ICON = {
	starter_pack = "starter",
	forager_pack = "m:seeds",
	digger_pack = "shovel",
	mega_pack = "robux",
	finish_dig = "shovel",
	finish_research = "research",
	full_shelves = "shop",
} :: { [string]: string }
local PACK_TONE =
	{ starter_pack = "plum", forager_pack = "leaf", digger_pack = "honey", mega_pack = "berry" } :: { [string]: string }
local PACK_PLACE = {
	starter_pack = "court",
	forager_pack = "meadow",
	digger_pack = "tunnel",
	mega_pack = "hoard",
} :: { [string]: string }

local PASS_TONE = { "leaf", "berry", "dew", "plum", "honey" }
local PRIZED = 100 -- Robux from which a pass gets the golden frame
local BOOST_TONE = { sugar = "leaf", speed = "honey", dig = "dew" } :: { [string]: string }
local BOOST_PLACE = { sugar = "hoard", speed = "meadow", dig = "tunnel" } :: { [string]: string }

local function group(name: string): { Shop.Product }
	local out: { Shop.Product } = {}
	for _, product in Shop.products do
		if product.group == name then
			table.insert(out, product)
		end
	end
	return out
end

type Cell = { picture: GuiObject, text: string, color: Color3 }
-- What is inside a bundle, as pictures.
local function contents(product: Shop.Product): { Cell }
	local g = product.grant
	local cells: { Cell } = {}
	if g.sugar then
		table.insert(cells, {
			picture = Icons.view("sugar") :: GuiObject,
			text = "+" .. Format.short(Economy.packSugar(State.me, g.sugar, g.hours)),
			color = Theme.tones.leaf.face,
		})
	end
	if g.amber then
		table.insert(cells, {
			picture = Icons.view("amber") :: GuiObject,
			text = `+{g.amber}`,
			color = Theme.tones.honey.face,
		})
	end
	for _, boost in Shop.boosts do
		local seconds = if g.boosts then g.boosts[boost.key] else nil
		if seconds then
			table.insert(cells, {
				picture = Icons.view(boost.icon) :: GuiObject,
				text = `{boost.name} {seconds // 3600}h`,
				color = Theme.tones[BOOST_TONE[boost.key] or "plum"].face,
			})
		end
	end
	for _, def in Buildings.list do
		local count = if g.buildings then g.buildings[def.id] else nil
		if count then
			table.insert(cells, {
				picture = Model3D.building(def.id, Cards.colonyColor()) :: GuiObject,
				text = `{count}x {def.name}`,
				color = Cards.tint(def.rarity),
			})
		end
	end
	return cells
end

local function hero(icon: string, card: Instance, props: Ui.Props, bob: number)
	props.ZIndex = 4
	props.Parent = card
	Motion.bob(Icons.view(icon, props, 0.08), bob)
end

local function bundle(ctx: Window.Context, list: Instance, order: number, product: Shop.Product)
	local HEIGHT = if View.compact then 262 else 246
	local LEFT, BUTTON = 218, 250
	local width = ctx.width - 26
	local tone = PACK_TONE[product.key] or "dew"
	local card = Art.banner({
		width = width,
		height = HEIGHT,
		tone = tone,
		place = PACK_PLACE[product.key],
		lightAt = Vector2.new(LEFT / 2 / width, 0.52),
		flow = if product.once then "rainbow" else "gold",
		order = order,
	})
	card.Name = product.key
	card.Parent = list
	hero(PACK_ICON[product.key] or "gift", card, {
		Position = UDim2.fromOffset(8, 22),
		Size = UDim2.fromOffset(204, 204),
	}, 6)
	Motion.twinkle(card, 5)
	Ui.title(string.upper(product.name), 54, "gold", {
		Position = UDim2.fromOffset(LEFT, 10),
		Size = UDim2.new(1, -LEFT - 250, 0, 58),
		ZIndex = 4,
		Parent = card,
	}, 5)

	local cells = contents(product)
	local GAP = 22
	local cellWidth = math.floor((width - LEFT - 20 - GAP * (#cells - 1)) / #cells)
	for i, cell in cells do
		local x = LEFT + (i - 1) * (cellWidth + GAP)
		Art.tile(cell.picture, cell.text, cell.color, cellWidth, 96, {
			Position = UDim2.fromOffset(x, 74),
			ZIndex = 4,
			Parent = card,
		})
		if i > 1 then
			Art.plus(UDim2.fromOffset(x - GAP / 2, 116)).Parent = card
		end
	end
	local base = HEIGHT - 12 - View.touch
	Ui.fit(product.desc, 24, {
		TextWrapped = true,
		Position = UDim2.fromOffset(LEFT, base),
		Size = UDim2.new(1, -LEFT - BUTTON - 150, 0, View.touch - 2),
		ZIndex = 4,
		Parent = card,
	}, 2.8)
	-- Shown only when every part of the pack is on sale by itself and together they really cost more.
	local apart, apartText = Art.strike("", 30, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -BUTTON - 34, 0, base + View.touch / 2 - 6),
		Visible = false,
		ZIndex = 5,
		Parent = card,
	})
	local caption = Ui.label("One by one", 19, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -BUTTON - 30, 0, base + View.touch / 2 - 29),
		Size = UDim2.fromOffset(120, 21),
		TextXAlignment = Enum.TextXAlignment.Right,
		Visible = false,
		ZIndex = 5,
		Parent = card,
	}, 2.5)
	if product.id ~= 0 then
		Store.worth(product, function(robux, together)
			if not card.Parent then
				return
			end
			apartText.Text = Store.sign .. Format.commas(robux)
			apart.Visible, caption.Visible = true, true
			local old = card:FindFirstChild("Ribbon")
			if old then
				old:Destroy()
			end
			Art.ribbon(`SAVE {math.floor((1 - together / robux) * 100)}%`, tone, 176, {
				Position = UDim2.new(1, -216, 0, -12),
				Parent = card,
			}, "amber")
		end)
	end
	local button = Store.button(product, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18, 1, -10),
		Size = UDim2.fromOffset(BUTTON, View.touch + 4),
		TextSize = 38,
		ZIndex = 5,
		Parent = card,
	})
	if not product.once then
		return
	end
	local clock, side =
		Ui.pill("", 22, Theme.ink, { Position = UDim2.fromOffset(10, 8), ZIndex = 6, Parent = card })
	clock.BackgroundTransparency = 0.2
	ctx.tick(function()
		local remaining = State.me.createdAt + Shop.STARTER_PACK_WINDOW - Clock.now()
		local claimed = State.me.claims[product.key] == true
		clock.Visible = not claimed
		side.Text = if remaining > 0 then `Gone in {Format.time(remaining)}` else "Offer ended"
		if claimed or remaining <= 0 then
			button.setText(if claimed then "Yours!" else "Gone")
			button.setEnabled(false)
		end
	end)
end

local function deals(ctx: Window.Context, list: Instance)
	for i, product in group("bundle") do
		bundle(ctx, list, i, product)
	end
end

local function boosts(ctx: Window.Context, list: Instance)
	local ROW = View.touch + 62
	local width = ctx.width - 26
	for i, boost in Shop.boosts do
		local card = Art.banner({
			width = width,
			height = ROW,
			tone = BOOST_TONE[boost.key] or "plum",
			place = BOOST_PLACE[boost.key],
			lightAt = Vector2.new(ROW / 2 / width, 0.5),
			order = i,
		})
		card.Parent = list
		hero(boost.icon, card, {
			Position = UDim2.fromOffset(10, -4),
			Size = UDim2.fromOffset(ROW + 4, ROW + 4),
		}, 4)
		Ui.title(string.upper(boost.name), 42, "gold", {
			Position = UDim2.fromOffset(ROW + 24, 14),
			Size = UDim2.new(1, -ROW - 510, 0, 46),
			ZIndex = 4,
			Parent = card,
		}, 4.5)
		local left = Ui.fit("", 24, {
			Position = UDim2.fromOffset(ROW + 24, 64),
			Size = UDim2.new(1, -ROW - 510, 0, 30),
			ZIndex = 4,
			Parent = card,
		}, 3)
		ctx.tick(function()
			local endsAt = State.me.boosts[boost.key]
			left.Text = if endsAt
				then `Running for {Format.time(math.max(0, endsAt - Clock.now()))} more`
				else "Only runs while you play"
			left.TextColor3 = if endsAt then Color3.fromRGB(255, 240, 130) else Theme.white
		end)
		for n, choice in { { "15", "15 min" }, { "60", "1 hour" } } do
			Store.button(Store.product(`boost_{boost.key}_{choice[1]}`), {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -16 - (2 - n) * 232, 0.5, 0),
				Size = UDim2.fromOffset(222, View.touch + 6),
				TextSize = 27,
				ZIndex = 5,
				Parent = card,
			}, choice[2])
		end
	end
	Art.section("Right now", Theme.tones.plum.face, { LayoutOrder = 9, Parent = list })
	local skips = group("skip")
	local HEIGHT = 208 + View.touch - 54
	local row = Ui.frame(
		{ LayoutOrder = 10, Size = UDim2.fromOffset(width, HEIGHT), Parent = list },
		{ Ui.list("x", 14) }
	)
	local each = math.floor((width - 14 * (#skips - 1)) / #skips)
	for i, product in skips do
		local card = Art.banner({
			width = each,
			height = HEIGHT,
			tone = PASS_TONE[(i + 2) % #PASS_TONE + 1],
			lightAt = Vector2.new(0.2, 0.32),
			order = i,
		})
		card.Parent = row
		hero(PACK_ICON[product.key] or "gift", card, {
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.fromOffset(112, 112),
		}, 3)
		Ui.fit(product.name, 31, {
			Position = UDim2.fromOffset(122, 12),
			Size = UDim2.new(1, -132, 0, 34),
			ZIndex = 4,
			Parent = card,
		}, 3.5)
		Ui.fit(product.desc, 20, {
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(122, 50),
			Size = UDim2.new(1, -132, 0, 80),
			ZIndex = 4,
			Parent = card,
		}, 2.5)
		Store.button(product, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 11, 1, -11),
			Size = UDim2.new(1, -22, 0, View.touch),
			ZIndex = 5,
			Parent = card,
		})
	end
end

-- Where each piece of a heap stands, back to front, in shares of the picture's size.
local HEAP = { { 0, 0.02 }, { -0.36, -0.1 }, { 0.34, -0.14 }, { -0.3, 0.24 }, { 0.32, 0.22 } }
-- How much more of the currency each Robux buys than in the smallest pack, in percent.
local function extra(product: Shop.Product, smallest: Shop.Product): number
	local function rate(p: Shop.Product): number
		return math.min(
			if p.grant.hours then p.grant.hours / p.robux else math.huge,
			(p.grant.amber or p.grant.sugar or 0) / p.robux
		)
	end
	return math.floor((rate(product) / rate(smallest) - 1) * 100)
end

-- Points at the quests, for whoever would rather play for Amber.
local function earn(ctx: Window.Context, parent: GuiObject, y: number, height: number)
	local tone = Theme.tones.leaf
	local card = Ui.card({
		Name = "Free",
		Position = UDim2.fromOffset(6, y),
		Size = UDim2.fromOffset(ctx.width - 12, height),
		BackgroundColor3 = Theme.paper:Lerp(tone.lip, 0.8),
		Parent = parent,
	}, {
		Icons.at("quests", height - 8, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0),
			ZIndex = 3,
		}) :: GuiObject,
		Ui.fit("Free Amber: quests, challenges and the ant mound!", 25, {
			Position = UDim2.fromOffset(height + 18, 0),
			Size = UDim2.new(1, -height - 210, 1, 0),
			ZIndex = 3,
		}, 3),
	})
	Art.dress(card, tone.face, ctx.width - 12, height, { sign = "•", rim = 0.5 })
	Ui.button("Quests", "leaf", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(160, height - 12),
		TextSize = 26,
		ZIndex = 4,
		Parent = card,
	}, function()
		Bridge.open:Fire("quests", "hourly")
	end)
end

-- Five sizes of one currency: three above, the two best below.
local function packs(ctx: Window.Context, currency: string)
	local list = group(currency)
	local GAP = 18
	local TOP = 3
	-- Amber can be earned too, and this page says so. Phones have no room to spare, so there it is under the packs.
	local free = currency == "amber"
	local strip = View.touch + 12
	local fits = not free or not View.compact
	local height = math.floor((ctx.height - GAP - 22 - (if free and fits then strip + 6 else 0)) / 2)
	local holder: GuiObject = ctx.body
	if not fits then
		holder = Ui.scroll({
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			CanvasSize = UDim2.fromOffset(0, ctx.height + strip),
			Parent = ctx.body,
		})
	end
	if free then
		earn(ctx, holder, height * 2 + GAP + 26, strip - 4)
	end
	for i, product in list do
		local top = i <= TOP
		local columns = if top then TOP else #list - TOP
		local width = math.floor((ctx.width - 12 - GAP * (columns - 1)) / columns)
		local column = if top then i - 1 else i - TOP - 1
		local best = i == #list
		local tone = if best
			then "plum"
			elseif i == #list - 1 then "berry"
			elseif currency == "sugar" then "leaf"
			else "honey"
		local card = Art.banner({
			width = width,
			height = height,
			tone = tone,
			place = if top then nil else (if best then "court" else "hoard"),
			lightAt = Vector2.new(0.27, 0.4),
			flow = if best then "rainbow" elseif i == #list - 1 then "gold" else nil,
		})
		card.Name = product.key
		card.Position = UDim2.fromOffset(6 + column * (width + GAP), 14 + (if top then 0 else height + GAP))
		card.Parent = holder
		local room = height - View.touch - 20
		local size = math.min(room - 4, 104 + i * 14)
		local lift = if room < 130 then 2 else 0
		local heap = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.27, 0, 0, room // 2 + 6),
			Size = UDim2.fromOffset(size, size),
			ZIndex = 4,
			Parent = card,
		})
		local piece = if i == 1 then 1 else 0.72
		for n = math.min(i, #HEAP), 1, -1 do -- bigger packs are bigger heaps
			local at = HEAP[n]
			Icons.view(currency, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + at[1], 0.5 + at[2]),
				Size = UDim2.fromScale(piece, piece),
				ZIndex = if at[2] > 0.1 then 6 elseif n == 1 then 5 else 4,
				Parent = heap,
			}, 0.08)
		end
		Motion.bob(heap, 4)
		if not top then
			Motion.twinkle(card, if best then 5 else 3)
		end
		local amount =
			Ui.title("", if top then 48 else 62, if currency == "sugar" then "silver" else "gold", {
				Position = UDim2.new(0.5, 0, 0, room // 2 - 24 - lift),
				Size = UDim2.new(0.5, -12, 0, 58),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 7,
				Parent = card,
			}, 4.5)
		Ui.fit(product.name, 23, {
			Position = UDim2.new(0.5, 0, 0, room // 2 + 34 - lift * 2),
			Size = UDim2.new(0.5, -12, 0, 26),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 7,
			Parent = card,
		}, 2.5)
		local more = extra(product, list[1])
		if more > 0 then
			Art.ribbon(
				if best then `BEST VALUE +{more}%` else `+{more}% EXTRA`,
				tone,
				if best then 236 else 168,
				{
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -28, 0, if room < 130 then -18 else -13),
					Parent = card,
				},
				if best then "rainbow" elseif top then nil else "amber"
			)
		end
		Store.button(product, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, -11),
			Size = UDim2.new(1, -24, 0, View.touch),
			TextSize = 34,
			ZIndex = 8,
			Parent = card,
		})
		local function paint()
			local g = product.grant
			amount.Text = "+"
				.. (
					if currency == "sugar"
						then Format.short(Economy.packSugar(State.me, g.sugar, g.hours))
						else Format.commas(g.amber or 0)
				)
		end
		if currency == "sugar" then
			ctx.observe("me.derived", paint) -- it grows with the colony
		end
		paint()
	end
end

local function passes(ctx: Window.Context, list: Instance)
	local PASS = if View.compact then 190 else 180
	local width = math.floor((ctx.width - 26 - 14) / 2)
	Art.section("Yours forever", Theme.tones.honey.face, { LayoutOrder = 1, Parent = list })
	local grid = Ui.frame({
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, math.ceil(#Shop.passes / 2) * (PASS + 14)),
		Parent = list,
	}, { Ui.grid(UDim2.fromOffset(width, PASS), 14) })
	for i, pass in Shop.passes do
		local prized = pass.robux >= PRIZED
		-- Two columns: shifting every other row keeps neighbours in different colours.
		local card = Art.banner({
			width = width,
			height = PASS,
			tone = PASS_TONE[(i - 1 + (i - 1) // 2) % #PASS_TONE + 1],
			lightAt = Vector2.new(0.19, 0.5),
			flow = if prized then "gold" else nil,
			order = i,
		})
		card.Parent = grid
		if prized then
			Motion.twinkle(card, 3)
		end
		hero(PASS_ICON[pass.key] or "gift", card, {
			Position = UDim2.fromOffset(8, 12),
			Size = UDim2.fromOffset(156, 156),
		}, 4)
		Ui.fit(pass.name, 37, {
			Position = UDim2.fromOffset(174, 12),
			Size = UDim2.new(1, -190, 0, 40),
			ZIndex = 4,
			Parent = card,
		}, 4)
		Ui.fit(pass.desc, 22, {
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(174, 54),
			Size = UDim2.new(1, -190, 0, if View.compact then 44 else 52),
			ZIndex = 4,
			Parent = card,
		}, 2.5)
		local button = Store.passButton(pass, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -14, 1, -12),
			Size = UDim2.new(1, -188, 0, View.touch),
			ZIndex = 5,
			Parent = card,
		})
		ctx.observe("me.passes", function(owned: any)
			if owned[pass.key] then
				button.setText("Yours!")
				button.setEnabled(false)
			end
		end)
	end
end

local function build(ctx: Window.Context)
	if ctx.tab == "sugar" or ctx.tab == "amber" then
		packs(ctx, ctx.tab)
		return
	end
	local list = Ui.scroll({ Parent = ctx.body }, { Ui.list("y", 20), Ui.pad(16, 6, 16, 7) })
	if ctx.tab == "boosts" then
		boosts(ctx, list)
	elseif ctx.tab == "passes" then
		passes(ctx, list)
	else
		deals(ctx, list)
	end
end

return {
	title = "Honey Pot",
	icon = "robux",
	width = 1300,
	tabs = {
		{ id = "deals", tone = "plum", sign = "*", label = "Deals", icon = "starter" },
		{ id = "boosts", tone = "leaf", sign = "+", label = "Boosts", icon = "speed" },
		{ id = "sugar", tone = "dew", sign = "•", label = "Sugar", icon = "sugar" },
		{ id = "amber", tone = "honey", sign = "o", label = "Amber", icon = "amber" },
		{ id = "passes", tone = "berry", sign = "x", label = "Passes", icon = "queens" },
	},
	build = build,
} :: Window.Screen
