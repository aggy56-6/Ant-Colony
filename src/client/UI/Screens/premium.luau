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
local Icons = require(UI.Icons)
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

local function buyButton(parent: Instance, id: number, robux: number, prompt: () -> ()): Ui.Button
	local button = Ui.button(if id == 0 then "Coming soon" else tostring(robux), "honey", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -10),
		Size = UDim2.new(1, -20, 0, View.touch),
		TextSize = if id == 0 then 23 else 28,
		Parent = parent,
	}, prompt, if id == 0 then nil else Icons.at("robux", 34))
	button.setEnabled(id ~= 0)
	return button
end

local function build(ctx: Window.Context)
	local player = Players.LocalPlayer :: Player
	local passes = ctx.tab == "passes"
	local columns = if passes then math.max(3, math.floor(ctx.width / 270)) else 4
	local cell = math.floor((ctx.width - 26 - 12 * (columns - 1)) / columns)
	local banner = if passes then 0 else 176
	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, banner),
		Size = UDim2.new(1, 0, 1, -banner),
		Parent = ctx.body,
	}, { Ui.grid(UDim2.fromOffset(cell, 242 + View.touch - 54), 12), Ui.pad(6, 4, 10, 4) })

	if passes then
		for i, pass in Shop.passes do
			local card = Ui.card({ LayoutOrder = i, Parent = grid }, {
				Ui.frame({ Size = UDim2.new(1, 0, 0, 96), BackgroundColor3 = Theme.white }, {
					Ui.corner(16),
					Ui.gradient(Theme.tones.honey.light, Theme.tones.honey.face),
					Icons.at(PASS_ICON[pass.key] or "gift", 90, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
					}),
				}) :: GuiObject,
				Ui.fit(pass.name, 25, {
					Position = UDim2.fromOffset(10, 100),
					Size = UDim2.new(1, -20, 0, 27),
					TextXAlignment = Enum.TextXAlignment.Center,
				}),
				Ui.fit(pass.desc, 20, {
					FontFace = Theme.body,
					TextWrapped = true,
					TextColor3 = Theme.textDim,
					TextXAlignment = Enum.TextXAlignment.Center,
					Position = UDim2.fromOffset(10, 128),
					Size = UDim2.new(1, -20, 0, 46),
				}),
			})
			local button = buyButton(card, pass.id, pass.robux, function()
				MarketplaceService:PromptGamePassPurchase(player, pass.id)
			end)
			ctx.observe("me.passes", function(owned: any)
				if owned[pass.key] then
					button.setText("Yours!")
					button.setEnabled(false)
				end
			end)
		end
		return
	end

	for i, product in Shop.products :: { any } do
		local id: number = product.id
		local function prompt()
			MarketplaceService:PromptProductPurchase(player, id)
		end
		if product.once then
			local items: { string } = {}
			table.insert(items, `{Format.commas(product.grant.sugar)} Sugar`)
			table.insert(items, `{product.grant.amber} Amber`)
			for building, count in product.grant.buildings do
				table.insert(items, `{count}x {Buildings.get(building).name}`)
			end
			local holder = Ui.frame({
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -8, 0, 0),
				Size = UDim2.new(0, 260, 1, 0),
			})
			local left = Ui.fit("", 22, {
				Position = UDim2.fromOffset(10, 18),
				Size = UDim2.new(1, -20, 0, 26),
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = holder,
			}, 2.5)
			local card = Ui.frame({
				Size = UDim2.new(1, -8, 0, banner - 16),
				Position = UDim2.fromOffset(4, 4),
				BackgroundColor3 = Theme.white,
				Parent = ctx.body,
			}, {
				Ui.corner(18),
				Ui.stroke(3, Theme.tones.leaf.lip),
				Ui.gradient(Theme.tones.leaf.light, Theme.tones.leaf.face),
				Icons.view(
					"starter",
					{ Position = UDim2.fromOffset(14, 6), Size = UDim2.fromOffset(150, 148) },
					0.08
				),
				Ui.fit(product.name, 36, {
					Position = UDim2.fromOffset(180, 16),
					Size = UDim2.new(1, -460, 0, 40),
				}, 3.5),
				Ui.fit(table.concat(items, "   "), 23, {
					FontFace = Theme.body,
					TextColor3 = Theme.white,
					TextWrapped = true,
					TextYAlignment = Enum.TextYAlignment.Top,
					Position = UDim2.fromOffset(180, 64),
					Size = UDim2.new(1, -460, 0, 80),
				}, 2),
				holder,
			})
			local button = buyButton(holder, id, product.robux, prompt)
			ctx.tick(function()
				local remaining = State.me.createdAt + Shop.STARTER_PACK_WINDOW - Clock.now()
				local claimed = State.me.claims[product.key] == true
				left.Text = if claimed
					then ""
					elseif remaining > 0 then `Leaves in {Format.time(remaining)}`
					else "Offer ended"
				if claimed or remaining <= 0 then
					button.setText(if claimed then "Yours!" else "Gone")
					button.setEnabled(false)
				end
			end)
			card.Name = "Starter"
		else
			local size = 74 + i * 12
			local card = Ui.card({ LayoutOrder = i, Parent = grid }, {
				Ui.frame({ Size = UDim2.new(1, 0, 0, 124), BackgroundColor3 = Theme.white }, {
					Ui.corner(16),
					Ui.gradient(Color3.fromRGB(255, 238, 180), Color3.fromRGB(255, 196, 92)),
					Icons.at("amber", size, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
					}),
				}) :: GuiObject,
				Ui.fit(`{Format.commas(product.grant.amber)} Amber`, 27, {
					Position = UDim2.fromOffset(10, 130),
					Size = UDim2.new(1, -20, 0, 32),
					TextXAlignment = Enum.TextXAlignment.Center,
				}),
			})
			buyButton(card, id, product.robux, prompt)
		end
	end
end

return {
	title = "Honey Pot",
	icon = "robux",
	width = 1220,
	tabs = {
		{ id = "passes", label = "Passes", icon = "queens" },
		{ id = "amber", label = "Amber", icon = "amber" },
	},
	build = build,
} :: Window.Screen
