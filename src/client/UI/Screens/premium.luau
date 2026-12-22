--!strict
-- Everything sold for Robux. Anything whose id is still 0 has no product on Roblox yet and only says "Coming soon".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Shop = require(Shared.Config.Shop)
local Economy = require(Shared.Logic.Economy)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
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

local PASS_TONE = { "leaf", "berry", "dew", "plum", "honey" }
-- What sits on each pack of a currency, by position.
local RIBBON = { [3] = "POPULAR", [4] = "GOOD VALUE", [5] = "BEST VALUE" } :: { [number]: string }
local BOOST_TONE = { sugar = "leaf", speed = "honey", dig = "dew" } :: { [string]: string }

local function group(name: string): { Shop.Product }
	local out: { Shop.Product } = {}
	for _, product in Shop.products do
		if product.group == name then
			table.insert(out, product)
		end
	end
	return out
end

local function banner(
	height: number,
	order: number,
	toneName: string,
	parent: Instance,
	rim: Instance?
): Frame
	local tone = Theme.tones[toneName]
	local f = Ui.frame({
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, height),
		BackgroundColor3 = Theme.white,
		Parent = parent,
	}, { Ui.corner(22), Ui.gradient(tone.light, tone.face, 60), rim or Ui.stroke(4) })
	Motion.drift(f, 22, 6 + order, 0.2)
	return f
end

type Cell = { picture: GuiObject, text: string }
-- What is inside a bundle, as pictures.
local function contents(product: Shop.Product): { Cell }
	local g = product.grant
	local cells: { Cell } = {}
	if g.sugar then
		table.insert(cells, {
			picture = Icons.view("sugar") :: GuiObject,
			text = "+" .. Format.short(Economy.packSugar(State.me, g.sugar, g.hours)),
		})
	end
	if g.amber then
		table.insert(cells, { picture = Icons.view("amber") :: GuiObject, text = `+{g.amber}` })
	end
	for _, boost in Shop.boosts do
		local seconds = if g.boosts then g.boosts[boost.key] else nil
		if seconds then
			table.insert(cells, {
				picture = Icons.view(boost.icon) :: GuiObject,
				text = `{boost.name} {seconds // 3600}h`,
			})
		end
	end
	for _, def in Buildings.list do
		local count = if g.buildings then g.buildings[def.id] else nil
		if count then
			table.insert(cells, {
				picture = Model3D.building(def.id, Cards.colonyColor()) :: GuiObject,
				text = `{count}x {def.name}`,
			})
		end
	end
	return cells
end

local function bundle(ctx: Window.Context, list: Instance, order: number, product: Shop.Product)
	local HEIGHT = if View.compact then 262 else 250
	local card = banner(
		HEIGHT,
		order,
		PACK_TONE[product.key] or "dew",
		list,
		if product.once then Ui.glow(5, "gold") else nil
	)
	card.Name = product.key
	local picture = Icons.view(PACK_ICON[product.key] or "gift", {
		Position = UDim2.fromOffset(16, 34),
		Size = UDim2.fromOffset(180, 180),
		ZIndex = 3,
		Parent = card,
	}, 0.08)
	Motion.bob(picture, 6)
	Ui.title(string.upper(product.name), 50, "gold", {
		Position = UDim2.fromOffset(212, 12),
		Size = UDim2.new(1, -470, 0, 54),
		ZIndex = 3,
		Parent = card,
	}, 5)
	local side = Ui.fit("", 24, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 24),
		Size = UDim2.fromOffset(230, 30),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = card,
	}, 3)
	local cells = contents(product)
	local row = Ui.frame({
		Position = UDim2.fromOffset(212, 74),
		Size = UDim2.new(1, -230, 0, 94),
		ZIndex = 3,
		Parent = card,
	}, { Ui.list("x", 10) })
	local cellWidth = math.floor((ctx.width - 26 - 8 - 230 - 10 * (#cells - 1)) / #cells)
	for i, cell in cells do
		cell.picture.AnchorPoint = Vector2.new(0.5, 0)
		cell.picture.Position = UDim2.new(0.5, 0, 0, 2)
		cell.picture.Size = UDim2.fromOffset(66, 66)
		Ui.frame({
			LayoutOrder = i,
			Size = UDim2.new(0, cellWidth, 1, 0),
			BackgroundColor3 = Theme.ink,
			BackgroundTransparency = 0.45,
			Parent = row,
		}, {
			Ui.corner(16),
			cell.picture :: any,
			Ui.fit(cell.text, 21, {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 5, 1, -4),
				Size = UDim2.new(1, -10, 0, 23),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 3,
			}, 2.5),
		})
	end
	Ui.fit(product.desc, 23, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 212, 1, -12 - (View.touch - 30) // 2),
		Size = UDim2.new(1, -520, 0, 30),
		ZIndex = 3,
		Parent = card,
	}, 2.5)
	local button = Store.button(product, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18, 1, -12),
		Size = UDim2.fromOffset(270, View.touch),
		ZIndex = 3,
		Parent = card,
	})
	if not product.once then
		return
	end
	ctx.tick(function()
		local remaining = State.me.createdAt + Shop.STARTER_PACK_WINDOW - Clock.now()
		local claimed = State.me.claims[product.key] == true
		side.Text = if claimed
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
	local ROW = View.touch + 60
	for i, boost in Shop.boosts do
		local card = banner(ROW, i, BOOST_TONE[boost.key] or "plum", list)
		Motion.bob(
			Icons.view(boost.icon, {
				Position = UDim2.fromOffset(18, 12),
				Size = UDim2.fromOffset(ROW - 24, ROW - 24),
				ZIndex = 3,
				Parent = card,
			}, 0.1),
			4
		)
		Ui.title(boost.name, 42, "silver", {
			Position = UDim2.fromOffset(ROW + 14, 14),
			Size = UDim2.new(1, -ROW - 500, 0, 44),
			ZIndex = 3,
			Parent = card,
		}, 4)
		local left = Ui.fit("", 24, {
			Position = UDim2.fromOffset(ROW + 14, 62),
			Size = UDim2.new(1, -ROW - 500, 0, 30),
			ZIndex = 3,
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
				ZIndex = 3,
				Parent = card,
			}, choice[2])
		end
	end
	local skips = group("skip")
	local HEIGHT = 208 + View.touch - 54
	local row = Ui.frame(
		{ LayoutOrder = 10, Size = UDim2.new(1, -8, 0, HEIGHT), Parent = list },
		{ Ui.list("x", 14) }
	)
	for i, product in skips do
		local tone = Theme.tones.plum
		local card = Ui.frame({
			LayoutOrder = i,
			Size = UDim2.new(1 / #skips, -14 * (#skips - 1) / #skips, 1, 0),
			BackgroundColor3 = Theme.white,
			Parent = row,
		}, { Ui.corner(22), Ui.gradient(tone.light, tone.face, 60), Ui.stroke(4) })
		Motion.drift(card, 22, 6 + i, 0.2)
		Motion.bob(
			Icons.view(PACK_ICON[product.key] or "gift", {
				Position = UDim2.fromOffset(12, 14),
				Size = UDim2.fromOffset(96, 96),
				ZIndex = 3,
				Parent = card,
			}, 0.1),
			3
		)
		Ui.fit(product.name, 31, {
			Position = UDim2.fromOffset(116, 12),
			Size = UDim2.new(1, -128, 0, 34),
			ZIndex = 3,
			Parent = card,
		}, 3.5)
		Ui.fit(product.desc, 20, {
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(116, 50),
			Size = UDim2.new(1, -128, 0, 78),
			ZIndex = 3,
			Parent = card,
		}, 2.5)
		Store.button(product, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 11, 1, -11),
			Size = UDim2.new(1, -22, 0, View.touch),
			ZIndex = 4,
			Parent = card,
		})
	end
end

-- Five sizes of one currency: three above, the two best below.
local function packs(ctx: Window.Context, currency: string)
	local list = group(currency)
	local GAP = 16
	local TOP = 3
	local height = math.floor((ctx.height - GAP - 12) / 2)
	for i, product in list do
		local top = i <= TOP
		local columns = if top then TOP else #list - TOP
		local width = math.floor((ctx.width - 12 - GAP * (columns - 1)) / columns)
		local column = if top then i - 1 else i - TOP - 1
		local best = i == #list
		local tone = Theme.tones[if best
			then "plum"
			elseif i == #list - 1 then "berry"
			elseif currency == "sugar" then "leaf"
			else "honey"]
		local card = Ui.frame({
			Name = product.key,
			Position = UDim2.fromOffset(6 + column * (width + GAP), 6 + (if top then 0 else height + GAP)),
			Size = UDim2.fromOffset(width, height),
			BackgroundColor3 = Theme.white,
			Parent = ctx.body,
		}, {
			Ui.corner(22),
			Ui.gradient(tone.light, tone.face),
			(if best then Ui.glow(5) else Ui.stroke(4)) :: any,
		})
		Motion.drift(card, 22, 5 + i, 0.2)
		local room = height - View.touch - 24
		local size = math.min(room - 10, 108 + i * 14)
		local lift = if room < 130 then 8 else 0
		Motion.bob(
			Icons.view(currency, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.27, 0, 0, room // 2 + 10),
				Size = UDim2.fromOffset(size, size),
				ZIndex = 3,
				Parent = card,
			}, 0.08),
			4
		)
		local amount =
			Ui.title("", if top then 48 else 58, if currency == "sugar" then "silver" else "gold", {
				Position = UDim2.new(0.5, 0, 0, room // 2 - 22 - lift),
				Size = UDim2.new(0.5, -12, 0, 56),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 4,
				Parent = card,
			}, 4)
		Ui.fit(product.name, 23, {
			Position = UDim2.new(0.5, 0, 0, room // 2 + 34 - lift - lift // 2),
			Size = UDim2.new(0.5, -12, 0, 26),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = card,
		}, 2.5)
		if RIBBON[i] then
			local ribbon = Ui.frame({
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -10, 0, if room < 130 then -14 else 8), -- on the edge when there is no space inside
				Size = UDim2.fromOffset(170, 34),
				BackgroundColor3 = Theme.white,
				ZIndex = 5,
				Parent = card,
			}, {
				Ui.corner(12),
				Ui.stroke(3.5),
				Ui.fit(RIBBON[i], 21, {
					Position = UDim2.fromOffset(6, 5),
					Size = UDim2.new(1, -12, 1, -10),
					TextXAlignment = Enum.TextXAlignment.Center,
				}, 2.5),
			})
			Motion.flow(ribbon, if best then "rainbow" else "amber", 3)
		end
		Store.button(product, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, -12),
			Size = UDim2.new(1, -24, 0, View.touch),
			ZIndex = 4,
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
	local PASS = if View.compact then 184 else 176
	local width = math.floor((ctx.width - 26 - 8 - 14) / 2)
	local grid = Ui.frame({
		Size = UDim2.new(1, -8, 0, math.ceil(#Shop.passes / 2) * (PASS + 14)),
		Parent = list,
	}, { Ui.grid(UDim2.fromOffset(width, PASS), 14) })
	for i, pass in Shop.passes do
		-- Two columns: shifting every other row keeps neighbours in different colours.
		local card = banner(PASS, i, PASS_TONE[(i - 1 + (i - 1) // 2) % #PASS_TONE + 1], grid)
		Motion.bob(
			Icons.view(PASS_ICON[pass.key] or "gift", {
				Position = UDim2.fromOffset(18, 22),
				Size = UDim2.fromOffset(134, 134),
				ZIndex = 3,
				Parent = card,
			}, 0.1),
			4
		)
		Ui.fit(pass.name, 36, {
			Position = UDim2.fromOffset(172, 12),
			Size = UDim2.new(1, -190, 0, 38),
			ZIndex = 3,
			Parent = card,
		}, 4)
		Ui.fit(pass.desc, 22, {
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(172, 52),
			Size = UDim2.new(1, -190, 0, if View.compact then 40 else 50),
			ZIndex = 3,
			Parent = card,
		}, 2.5)
		local button = Store.passButton(pass, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -14, 1, -12),
			Size = UDim2.new(1, -186, 0, View.touch),
			ZIndex = 3,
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
	local list = Ui.scroll({ Parent = ctx.body }, { Ui.list("y", 16), Ui.pad(7, 4, 14, 7) })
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
		{ id = "deals", label = "Deals", icon = "starter" },
		{ id = "boosts", label = "Boosts", icon = "speed" },
		{ id = "sugar", label = "Sugar", icon = "sugar" },
		{ id = "amber", label = "Amber", icon = "amber" },
		{ id = "passes", label = "Passes", icon = "queens" },
	},
	build = build,
} :: Window.Screen
