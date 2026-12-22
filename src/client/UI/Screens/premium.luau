--!strict
-- Passes and Amber for Robux. Anything whose id is still 0 has no product on Roblox yet and only says "Coming soon".
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Shop = require(Shared.Config.Shop)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Cards = require(UI.Cards)
local Icons = require(UI.Icons)
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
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
	extra_queen = "queens",
} :: { [string]: string }

local PASS_TONE = { "leaf", "berry", "dew", "plum", "honey" }
-- What sits on each Amber pack, by position.
local RIBBON = { [3] = "GOOD VALUE", [4] = "BEST VALUE" } :: { [number]: string }

local function buyButton(props: Ui.Props, id: number, robux: number, prompt: () -> ()): Ui.Button
	props.TextSize = if id == 0 then 25 else 32
	props.Name = if id == 0 then "Soon" else "Glint"
	local button = Ui.button(
		if id == 0 then "Coming soon" else Format.commas(robux),
		"leaf",
		props,
		prompt,
		if id == 0 then nil else Icons.at("robux", 36)
	)
	button.setEnabled(id ~= 0)
	return button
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

local function heading(text: string, flow: string, order: number, parent: Instance)
	Ui.title(text, 40, flow, {
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 46),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = parent,
	}, 4)
end

type Prompt = (number) -> ()
local function starter(ctx: Window.Context, list: Instance, product: any, prompt: Prompt)
	local HEIGHT = if View.compact then 266 else 250
	local card = banner(HEIGHT, 1, "plum", list, Ui.glow(5, "gold"))
	card.Name = "Starter"
	local picture = Icons.view("starter", {
		Position = UDim2.fromOffset(20, 24),
		Size = UDim2.fromOffset(210, 205),
		ZIndex = 3,
		Parent = card,
	}, 0.08)
	Motion.bob(picture, 6)
	Ui.title(string.upper(product.name), 54, "gold", {
		Position = UDim2.fromOffset(250, 14),
		Size = UDim2.new(1, -520, 0, 56),
		ZIndex = 3,
		Parent = card,
	}, 5)
	local timer = Ui.fit("", 24, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 26),
		Size = UDim2.fromOffset(236, 30),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
		Parent = card,
	}, 3)
	local grant = product.grant
	local cells: { { picture: GuiObject, text: string } } = {
		{ picture = Icons.view("sugar") :: GuiObject, text = "+" .. Format.short(grant.sugar) },
		{ picture = Icons.view("amber") :: GuiObject, text = `+{grant.amber}` },
	}
	for id, count in grant.buildings do
		table.insert(cells, {
			picture = Model3D.building(id, Cards.colonyColor()) :: GuiObject,
			text = `{count}x {Buildings.get(id).name}`,
		})
	end
	local row = Ui.frame({
		Position = UDim2.fromOffset(250, 80),
		Size = UDim2.new(1, -268, 0, 92),
		ZIndex = 3,
		Parent = card,
	}, { Ui.list("x", 10) })
	local cellWidth = math.floor((ctx.width - 26 - 8 - 268 - 10 * (#cells - 1)) / #cells)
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
	local button = buyButton(
		{
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -18, 1, -12),
			Size = UDim2.fromOffset(300, View.touch),
			ZIndex = 3,
			Parent = card,
		},
		product.id,
		product.robux,
		function()
			prompt(product.id)
		end
	)
	ctx.tick(function()
		local remaining = State.me.createdAt + Shop.STARTER_PACK_WINDOW - Clock.now()
		local claimed = State.me.claims[product.key] == true
		timer.Text = if claimed
			then ""
			elseif remaining > 0 then `Gone in {Format.time(remaining)}`
			else "Offer ended"
		if claimed or remaining <= 0 then
			button.setText(if claimed then "Yours!" else "Gone")
			button.setEnabled(false)
		end
	end)
end

local function build(ctx: Window.Context)
	local player = Players.LocalPlayer :: Player
	local function promptProduct(id: number)
		MarketplaceService:PromptProductPurchase(player, id)
	end
	local list = Ui.scroll({ Parent = ctx.body }, { Ui.list("y", 16), Ui.pad(7, 4, 14, 7) })
	local inner = ctx.width - 26 - 8

	local packs: { any } = {}
	for _, product in Shop.products :: { any } do
		if product.once then
			starter(ctx, list, product, promptProduct)
		elseif product.grant.amber then
			table.insert(packs, product)
		end
	end

	heading("Amber", "amber", 2, list)
	local PACK = 230 + View.touch - 54
	local packWidth = math.floor((inner - 14 * (#packs - 1)) / #packs)
	local packRow = Ui.frame({ LayoutOrder = 3, Size = UDim2.new(1, -8, 0, PACK), Parent = list }, {
		Ui.list("x", 14),
	})
	for i, product in packs do
		local best = i == #packs
		local color = Theme.tones[if best then "plum" elseif i == #packs - 1 then "berry" else "honey"]
		local card = Ui.frame({
			LayoutOrder = i,
			Size = UDim2.new(0, packWidth, 1, 0),
			BackgroundColor3 = Theme.white,
			Parent = packRow,
		}, {
			Ui.corner(22),
			Ui.gradient(color.light, color.face),
			(if best then Ui.glow(5) else Ui.stroke(4)) :: any,
		})
		Motion.drift(card, 22, 5 + i, 0.2)
		local size = 88 + i * 12
		Motion.bob(
			Icons.view("amber", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(packWidth // 2, 78),
				Size = UDim2.fromOffset(size, size),
				ZIndex = 3,
				Parent = card,
			}, 0.08),
			4
		)
		Ui.fit(Format.commas(product.grant.amber), 44, {
			Position = UDim2.fromOffset(8, 122),
			Size = UDim2.new(1, -16, 0, 44),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = card,
		}, 4)
		if RIBBON[i] then
			local ribbon = Ui.frame({
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, -4),
				Size = UDim2.new(0.8, 0, 0, 32),
				BackgroundColor3 = Theme.white,
				ZIndex = 5,
				Parent = card,
			}, {
				Ui.corner(12),
				Ui.stroke(3.5),
				Ui.fit(RIBBON[i], 21, {
					Position = UDim2.fromOffset(6, 4),
					Size = UDim2.new(1, -12, 1, -8),
					TextXAlignment = Enum.TextXAlignment.Center,
				}, 2.5),
			})
			Motion.flow(ribbon, if best then "rainbow" else "amber", 3)
		end
		buyButton(
			{
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 11, 1, -11),
				Size = UDim2.new(1, -22, 0, View.touch),
				ZIndex = 4,
				Parent = card,
			},
			product.id,
			product.robux,
			function()
				promptProduct(product.id)
			end
		)
	end

	heading("Passes", "gold", 4, list)
	local PASS = if View.compact then 184 else 176
	local passWidth = math.floor((inner - 14) / 2)
	local passes = Ui.frame({
		LayoutOrder = 5,
		Size = UDim2.new(1, -8, 0, math.ceil(#Shop.passes / 2) * (PASS + 14)),
		Parent = list,
	}, { Ui.grid(UDim2.fromOffset(passWidth, PASS), 14) })
	for i, pass in Shop.passes do
		-- Two columns: shifting every other row keeps neighbours in different colours.
		local card = banner(PASS, i, PASS_TONE[(i - 1 + (i - 1) // 2) % #PASS_TONE + 1], passes)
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
		local button = buyButton(
			{
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -14, 1, -12),
				Size = UDim2.new(1, -186, 0, View.touch),
				ZIndex = 3,
				Parent = card,
			},
			pass.id,
			pass.robux,
			function()
				MarketplaceService:PromptGamePassPurchase(player, pass.id)
			end
		)
		ctx.observe("me.passes", function(owned: any)
			if owned[pass.key] then
				button.setText("Yours!")
				button.setEnabled(false)
			end
		end)
	end
end

return {
	title = "Honey Pot",
	icon = "robux",
	width = 1220,
	build = build,
} :: Window.Screen
