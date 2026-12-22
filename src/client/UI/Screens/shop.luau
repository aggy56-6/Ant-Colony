--!strict
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Research = require(Shared.Config.Research)
local ShopConfig = require(Shared.Config.Shop)
local Economy = require(Shared.Logic.Economy)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Cards = require(UI.Cards)
local Icons = require(UI.Icons)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local KIND: { [string]: string } = {
	foragers = "forager",
	chambers = "chamber",
	barracks = "barracks",
	special = "special",
	decor = "decor",
}

-- Developer product sold as an alternative to sugar; its key is the building id.
local function productFor(id: string): { id: number, robux: number }?
	for _, product in ShopConfig.products :: { any } do
		if product.key == id and product.id ~= 0 then
			return product
		end
	end
	return nil
end

local function codes(ctx: Window.Context)
	local box = Ui.card({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(560, 270),
		Parent = ctx.body,
	}, {
		Icons.at("gift", 92, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -36) }) :: GuiObject,
		Ui.label("Got a code?", 32, {
			Position = UDim2.fromOffset(0, 62),
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
		Ui.body("Codes give free Sugar and Amber. New ones come with updates.", 21, {
			Position = UDim2.fromOffset(24, 100),
			Size = UDim2.new(1, -48, 0, 28),
			TextColor3 = Theme.textDim,
			TextXAlignment = Enum.TextXAlignment.Center,
		}),
	})
	local input = Ui.input("Type it here", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -34),
		Size = UDim2.new(1, -224, 0, View.touch),
		Parent = box,
	})
	Ui.button("Redeem", "leaf", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -34),
		Size = UDim2.fromOffset(164, View.touch),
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

local function build(ctx: Window.Context)
	if ctx.tab == "codes" then
		codes(ctx)
		return
	end
	local kind = KIND[ctx.tab]
	local strip = Ui.frame({ Size = UDim2.new(1, 0, 0, 38), Parent = ctx.body }, { Ui.list("x", 8) })
	Icons.at("clock", 34, { LayoutOrder = 1, Parent = strip })
	local timer = Ui.label("", 24, { LayoutOrder = 2, Size = UDim2.new(1, -50, 1, 0), Parent = strip })
	ctx.tick(function()
		timer.Text = `New stock in {Format.time(State.me.shop.restockAt - Clock.now())}`
	end)

	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 1, -44),
		Parent = ctx.body,
	}, { Cards.layout(ctx.width - 6), Ui.pad(4, 4, 12, 4) })

	local function stockOf(id: string): number?
		for _, item in State.me.shop.items do
			if item.id == id then
				return item.stock
			end
		end
		return nil
	end
	-- In stock first, then what may come back, then what still needs research.
	local function sortKey(def: Types.BuildingDef): number
		local stock = stockOf(def.id)
		local group = if stock then 0 elseif Economy.unlocked(State.me, def) then 1000 else 2000
		return group + def.order
	end

	local paints: { () -> () } = {}
	for _, item in Buildings.list do
		if item.kind ~= kind or not item.shop then
			continue
		end
		local def: Types.BuildingDef = item
		local card = Cards.building(def, sortKey(def))
		local product = productFor(def.id)
		local buy = Ui.button(if def.cost == 0 then "Free" else Format.short(def.cost), "leaf", {
			LayoutOrder = 1,
			Size = UDim2.new(1, if product then -100 else 0, 1, 0),
			TextSize = 28,
			Parent = card.footer,
		}, function(button)
			Actions.send(button, function()
				Bridge.sound:Fire("place")
				Bridge.toast:Fire("good", `{def.name} is in your Stash`)
			end, "BuyItem", def.id, 1)
		end, Icons.at("sugar", 34))
		if product then
			Ui.button(tostring(product.robux), "honey", {
				LayoutOrder = 2,
				Size = UDim2.new(0, 92, 1, 0),
				Parent = card.footer,
			}, function()
				MarketplaceService:PromptProductPurchase(Players.LocalPlayer :: Player, product.id)
			end, Icons.at("robux", 28))
		end
		local auto: Ui.Button? = nil
		if State.me.research.done.auto_buy then
			buy.root.Size = UDim2.new(1, if product then -188 else -88, 1, 0)
			auto = Ui.button("Auto", "bark", {
				LayoutOrder = 3,
				Size = UDim2.new(0, 80, 1, 0),
				TextSize = 21,
				Parent = card.footer,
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
		card.root.Parent = grid
		table.insert(paints, function()
			local me = State.me
			local stock = stockOf(def.id)
			local requires = def.requires
			local locked = requires ~= nil and not Economy.unlocked(me, def)
			card.root.LayoutOrder = sortKey(def)
			if locked then
				card.setNote(Research.byId[requires :: string].name)
			else
				card.setNote(nil)
			end
			local full = Economy.room(me, def) == 0
			if full then
				card.setBadge("Max", Theme.tones.stone.lip)
			elseif stock and stock > 0 then
				card.setBadge("x" .. stock, Theme.tones.leaf.lip)
			elseif stock then
				card.setBadge("Sold out", Theme.tones.berry.lip)
			elseif not locked then
				card.setBadge("Not in stock", Theme.tones.stone.lip)
			else
				card.setBadge(nil)
			end
			local available = stock ~= nil and stock > 0 and not locked and not full
			buy.setEnabled(available)
			buy.setTone(if me.sugar >= def.cost then "leaf" else "berry")
			if auto then
				auto.setTone(if me.settings["autobuy:" .. def.id] == true then "plum" else "bark")
			end
		end)
	end
	-- One pass per change, however many paths it touched.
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
		end
	end)
end

return {
	title = "Shop",
	icon = "shop",
	tabs = {
		{ id = "foragers", label = "Foragers", icon = "m:seeds" },
		{ id = "chambers", label = "Chambers", icon = "home" },
		{ id = "barracks", label = "Barracks", icon = "soldier" },
		{ id = "special", label = "Special", icon = "queens" },
		{ id = "decor", label = "Decor", icon = "m:leaves" },
		{ id = "codes", label = "Codes", icon = "gift" },
	},
	build = build,
} :: Window.Screen
