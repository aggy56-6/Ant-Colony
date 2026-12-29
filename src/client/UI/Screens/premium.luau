--!strict
-- What is sold for Robux again and again; the passes are in the Shop, see UI/Passes. Anything whose id is still 0 has no product on Roblox yet and only says "Coming soon".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Shop = require(Shared.Config.Shop)
local Types = require(Shared.Types)
local Economy = require(Shared.Logic.Economy)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local Icons = require(UI.Icons)
local Kinds = require(UI.Kinds)
local Loot = require(UI.Loot)
local Passes = require(UI.Passes)
local Store = require(UI.Store)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local SKIP_ICON = {
	finish_dig = "shovel",
	finish_research = "research",
} :: { [string]: string }
local BOOST_COLOR = { sugar = "Uncommon", speed = "Legendary", dig = "Rare" } :: { [string]: string }
local SIZES = { "Common", "Uncommon", "Rare", "Epic", "Mythic" } -- packs of one currency wear the rarities

local function group(name: string): { Shop.Product }
	local out: { Shop.Product } = {}
	for _, product in Shop.products do
		if product.group == name then
			table.insert(out, product)
		end
	end
	return out
end

-- The rarest building of the pack stands large at the left, everything else in smaller dens beside it.
local function bundle(ctx: Window.Context, list: Instance, order: number, product: Shop.Product)
	local compact = View.compact
	local HEIGHT = if order == 1 then (if compact then 348 else 320) else (if compact then 312 else 276)
	local width = ctx.width - 18
	local LEFT = math.floor(width * 0.32)
	local BUTTON = if compact then 290 else 230
	local cells = Loot.cells(Loot.ofPack(product))
	local star = table.remove(cells, 1) :: Loot.Cell
	local def = star.def :: Types.BuildingDef
	local LOW = 44
	-- Upright the name has the line over the pieces, and the button stands under all of it.
	local upright = View.upright
	local PIECES = 54 -- where they begin
	local foot = 0
	if upright then
		LEFT, HEIGHT, PIECES = math.floor(width * 0.36), 286, 100
		foot = View.touch + 10
	end
	local card = Ui.frame({
		Name = product.key,
		LayoutOrder = order,
		Size = UDim2.fromOffset(width, HEIGHT + foot),
		Parent = list,
	}, {
		Art.den(Cards.tint(def.rarity), LEFT - 8, HEIGHT - 8, LOW, { Position = UDim2.fromOffset(4, 4) }) :: any,
	})
	local size = math.min(LEFT - 16, HEIGHT - LOW - 20)
	Ui.apply(star.picture(), {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromOffset(LEFT / 2, HEIGHT - LOW + 5),
		Size = UDim2.fromOffset(size, size),
		ZIndex = 4,
		Parent = card,
	})
	Cards.tag(def.rarity, if compact then 21 else 17, Cards.tint(def.rarity), {
		Position = UDim2.fromOffset(10, 9),
		ZIndex = 5,
		Parent = card,
	})
	Kinds.tag(
		def,
		LEFT - 20,
		{ Position = UDim2.fromOffset(10, if compact then 38 else 34), ZIndex = 5, Parent = card }
	)
	Ui.fit(star.text, 26, {
		Position = UDim2.fromOffset(12, HEIGHT - LOW + 2),
		Size = UDim2.fromOffset(LEFT - 24, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 5,
		Parent = card,
	})
	if (star.count or 1) > 1 then
		Cards.tag(`x{star.count}`, 24, Cards.tint(def.rarity), {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromOffset(LEFT - 10, 9),
			ZIndex = 5,
			Parent = card,
		})
	end
	local X = LEFT + 18
	local FLAG = 150
	local title = Ui.fit(product.name, if order == 1 then 46 else 38, {
		Position = UDim2.fromOffset(X, 0),
		Size = UDim2.new(
			1,
			-X
				- (
					if upright
						then (if product.once then 150 else 0)
						else FLAG + (if product.once then 250 else 20)
				),
			0,
			50
		),
		TextColor3 = Theme.light,
		Parent = card,
	})
	local clock = Ui.fit("", 24, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 4),
		Size = UDim2.fromOffset(if upright then 140 else 230, 40),
		TextColor3 = Theme.tones.honey.light,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = card,
	})
	local flagText = Ui.fit("", if order == 1 then 28 else 25, {
		Position = UDim2.fromOffset(8, 3),
		Size = UDim2.new(1, -16, 1, -6),
		TextColor3 = Theme.ink,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local flag = Ui.frame({
		Name = "Saves",
		AnchorPoint = Vector2.new(if upright then 0 else 1, 0),
		Position = if upright then UDim2.fromOffset(X, 54) else UDim2.new(1, 0, 0, 5),
		Size = UDim2.fromOffset(FLAG, 38),
		Visible = false,
		Parent = card,
	}, { Ui.slab(Theme.amber, 5) :: any, flagText })
	title.Name = "Title"

	local base = if upright then HEIGHT + 14 else HEIGHT - View.touch
	local GAP = 8
	local cellWidth = math.min(220, math.floor((width - X - GAP * (#cells - 1)) / #cells))
	for i, cell in cells do
		local tile = Art.tile(
			cell.picture(),
			cell.text,
			cell.color,
			cellWidth,
			base - PIECES - 14,
			{ Position = UDim2.fromOffset(X + (i - 1) * (cellWidth + GAP), PIECES), Parent = card }
		)
		local function corner(text: string, right: boolean)
			Cards.tag(text, 16, cell.color, {
				AnchorPoint = Vector2.new(if right then 1 else 0, 0),
				Position = UDim2.new(if right then 1 else 0, if right then -6 else 6, 0, 6),
				ZIndex = 5,
				Parent = tile,
			})
		end
		if cell.def then
			if not upright or cellWidth >= 96 or (cell.count or 1) == 1 then -- else the count takes its place
				corner(cell.def.rarity, false)
			end
			if cellWidth >= 96 then
				Kinds.tag(
					cell.def,
					cellWidth - 12,
					{ Position = UDim2.fromOffset(6, 28), ZIndex = 5, Parent = tile },
					true
				)
			end
		end
		if (cell.count or 1) > 1 then
			corner(`x{cell.count}`, true)
		end
	end
	-- Shown only when every part of the pack is on sale by itself and together they really cost more.
	local apart, apartText = Art.strike("", if compact then 26 else 22, {
		AnchorPoint = Vector2.new(1, 1),
		Position = if upright then UDim2.new(1, -4, 0, 96) else UDim2.new(1, -BUTTON - 20, 1, -4),
		Visible = false,
		Parent = card,
	})
	local caption = Ui.label("One by one", 19, {
		AnchorPoint = Vector2.new(1, 1),
		Position = if upright
			then UDim2.new(1, 0, 0, 70)
			else UDim2.new(1, -BUTTON - 16, 1, if compact then -36 else -30),
		Size = UDim2.fromOffset(120, 21),
		TextColor3 = Theme.textDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		Visible = false,
		Parent = card,
	})
	Ui.fit(product.desc, if compact then 23 else 20, {
		Position = UDim2.fromOffset(if upright then 6 else X, if upright then HEIGHT + 10 else base),
		Size = UDim2.new(1, if upright then -BUTTON - 22 else -X - BUTTON - 146, 0, View.touch),
		TextColor3 = Theme.tones.honey.light,
		Parent = card,
	})
	if product.id ~= 0 then
		Store.worth(product, function(robux, together)
			if not card.Parent then
				return
			end
			apartText.Text = Store.sign .. Format.commas(robux)
			apart.Visible, caption.Visible = true, true
			flagText.Text = `SAVE {math.floor((1 - together / robux) * 100)}%`
			flag.Visible = true
			if not upright then
				clock.Position = UDim2.new(1, -FLAG - 14, 0, 4)
			end
		end)
	end
	local button = Store.button(product, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(BUTTON, View.touch),
		TextSize = 34,
		Parent = card,
	})
	if not product.once then
		return
	end
	ctx.tick(function()
		local remaining = State.me.createdAt + Shop.STARTER_PACK_WINDOW - Clock.now()
		local claimed = State.me.claims[product.key] == true
		clock.Text = if claimed
			then ""
			elseif remaining > 0 then `Gone in {Format.time(remaining)}`
			else "Offer ended"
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
	local compact = View.compact
	local width = ctx.width - 18
	local function row(count: number): (Frame, number, number)
		local height = if compact and not View.upright
			then ctx.height - 30
			else math.floor((ctx.height - 32) / 2)
		return Ui.frame(
			{ Size = UDim2.fromOffset(width, height), Parent = list },
			{ Ui.list("x", Cards.gap) }
		),
			math.floor((width - Cards.gap * (count - 1)) / count),
			height
	end
	local top, cell, height = row(#Shop.boosts)
	local size = if compact then 1 else 0.96
	for i, boost in Shop.boosts do
		local card = Cards.new({
			picture = Icons.view(boost.icon, nil, 0.04),
			color = Cards.tint(BOOST_COLOR[boost.key] or "Epic"),
			name = boost.name,
			line = "Only runs while you play",
			width = cell,
			height = height,
			order = i,
			size = size,
		})
		card.root.Parent = top
		ctx.tick(function()
			local endsAt = State.me.boosts[boost.key]
			local left = if endsAt then math.max(0, endsAt - Clock.now()) else 0
			card.setFloor(
				if endsAt then `Running, {Format.time(left)} left` else nil,
				if endsAt then "clock" else nil
			)
			card.setProgress(if endsAt then left / 3600 else nil)
		end)
		for n, choice in { { "15", "15 min" }, { "60", "1 hour" } } do
			Store.button(Store.product(`boost_{boost.key}_{choice[1]}`), {
				LayoutOrder = n,
				Size = UDim2.new(0.5, -3, 1, 0),
				TextSize = 24,
				Parent = card.footer,
			}, choice[2], if n == 1 then "plum" else nil)
		end
	end
	local skips = group("skip")
	local below, wide = row(math.max(#skips, if compact then 2 else 1))
	below.LayoutOrder = 1
	for i, product in skips do
		local card = Cards.new({
			picture = Icons.view(SKIP_ICON[product.key] or "gift", nil, 0.04),
			color = Cards.tint(if i % 2 == 1 then "Titan" else "Epic"),
			name = product.name,
			line = product.desc,
			lines = Cards.lines({ product.desc }, wide),
			width = wide,
			height = height,
			order = i,
			size = size,
		})
		card.root.Parent = below
		Store.button(product, { Size = UDim2.fromScale(1, 1), Parent = card.footer })
	end
end

-- Where each piece of a heap stands, front to back: across from the middle and up, in shares of the picture's size.
local HEAP = { { 0, 0 }, { -0.3, 0.05 }, { 0.3, 0.05 }, { -0.15, 0.55 }, { 0.16, 0.6 } }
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
local function earn(ctx: Window.Context, height: number)
	local row = Cards.strip("quests", Theme.tones.leaf.lip, height, {
		Name = "Free",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 2, 1, 0),
		Size = UDim2.new(1, -4, 0, height),
		Parent = ctx.body,
	}, 25)
	row.label.Text = "Free Amber: quests, challenges and the ant mound!"
	row.label.Size = UDim2.new(1, -height - 210, 1, -6)
	Ui.button("Quests", "dew", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(170, height - 8),
		TextSize = 26,
		Parent = row.root,
	}, function()
		Bridge.open:Fire("quests", "hourly")
	end)
end

-- Five sizes of one currency side by side, the best one wider.
local function packs(ctx: Window.Context, currency: string)
	local list = group(currency)
	local GAP = if View.compact then 14 else 12
	local strip = if currency == "amber" then View.touch + 14 else 0 -- Amber can be earned too, and this page says so
	if strip > 0 then
		earn(ctx, View.touch)
	end
	local height = math.min(ctx.height - strip, 480)
	local cell = math.floor((ctx.width - GAP * (#list - 1)) / (#list + 0.4))
	-- Upright they stand two by two, and the best one across the foot.
	local upright = View.upright
	if upright then
		cell = math.floor((ctx.width - GAP - 4) / 2)
		height = math.min(math.floor((ctx.height - strip - GAP * 2) / 3), 400)
	end
	for i, product in list do
		local best = i == #list
		local heap = Ui.frame()
		local piece = if i == 1 then 0.8 else 0.66
		for n = math.min(i, #HEAP), 1, -1 do -- bigger packs are bigger heaps
			local at = HEAP[n]
			Icons.view(currency, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5 + at[1], 1.04 - 0.6 * at[2]),
				Size = UDim2.fromScale(piece, piece),
				ZIndex = #HEAP - n + 1,
				Parent = heap,
			}, 0.04)
		end
		local more = extra(product, list[1])
		local card = Cards.new({
			picture = heap,
			color = Cards.tint(SIZES[i] or "Titan"),
			name = "",
			line = if more > 0 then `+{more}% extra` else "",
			width = if best then ctx.width - (if upright then 4 else (cell + GAP) * (#list - 1)) else cell,
			height = height,
			size = if best then 0.9 else 0.8 + i * 0.03,
		})
		card.setFloor(product.name)
		if best then
			card.setAside("Best value")
			card.setWall(Theme.amber)
		end
		card.root.Name = product.key
		card.root.Position = if upright
			then UDim2.fromOffset((i - 1) % 2 * (cell + GAP), (i - 1) // 2 * (height + GAP))
			else UDim2.fromOffset((i - 1) * (cell + GAP), math.floor((ctx.height - strip - height) / 2))
		card.root.Parent = ctx.body
		Store.button(product, { Size = UDim2.fromScale(1, 1), TextSize = 32, Parent = card.footer })
		local function paint()
			local g = product.grant
			card.title.Text = "+"
				.. (
					if currency == "sugar"
						then Format.short(Economy.paidSugar(State.me, g, Clock.now()))
						else Format.commas(g.amber or 0)
				)
		end
		if currency == "sugar" then
			ctx.observe("me.derived", paint) -- it grows with the colony
		end
		paint()
	end
end

local function build(ctx: Window.Context)
	if ctx.tab == "passes" then
		Passes.build(ctx, "HONEY POT")
		return
	elseif ctx.tab == "sugar" or ctx.tab == "amber" then
		packs(ctx, ctx.tab)
		return
	end
	local list = Ui.scroll(
		{ Parent = ctx.body },
		{ Ui.list("y", if View.compact then 24 else 18), Ui.pad(0, 0, 6, 0) }
	)
	if ctx.tab == "boosts" then
		boosts(ctx, list)
	else
		deals(ctx, list)
	end
end

return {
	title = "Honey Pot",
	style = "shop",
	icon = "robux",
	width = 1300,
	tabs = {
		{ id = "deals", label = "Deals", icon = "starter" },
		{ id = "passes", label = "Passes", icon = "flag" },
		{ id = "boosts", label = "Boosts", icon = "speed" },
		{ id = "sugar", label = "Sugar", icon = "sugar" },
		{ id = "amber", label = "Amber", icon = "amber" },
	},
	build = build,
} :: Window.Screen
