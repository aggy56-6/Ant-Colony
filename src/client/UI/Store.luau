--!strict
-- Asking for Robux: looks products up, shows the price Roblox will really charge, and opens the purchase prompt.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Buildings = require(Shared.Config.Buildings)
local Shop = require(Shared.Config.Shop)
local Economy = require(Shared.Logic.Economy)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bridge = require(script.Parent.Parent.Bridge)
local State = require(script.Parent.Parent.State)
local Actions = require(script.Parent.Actions)
local Ui = require(script.Parent.Ui)

export type Item = { id: number, robux: number }

local ROBUX = utf8.char(0xE002) -- the Robux sign, built into every Roblox font

local Store = {}
local prices: { [string]: number } = {}
local byKey: { [string]: Shop.Product } = {}
for _, product in Shop.products do
	byKey[product.key] = product
end

function Store.product(key: string): Shop.Product
	return byKey[key] or error("no product " .. key)
end
-- nil while the owner has not created it on Roblox.
function Store.live(key: string): Shop.Product?
	local product = Store.product(key)
	return if product.id ~= 0 then product else nil
end
function Store.forBuilding(def: Types.BuildingDef): Shop.Product?
	return if def.shop then Store.live("building_" .. def.rarity:lower()) else nil
end

-- Tells `known` what Roblox will really charge. Never calls it when Roblox does not answer.
local function quote(item: Item, isPass: boolean, known: (number) -> ())
	local key = `{isPass}{item.id}`
	if prices[key] then
		known(prices[key])
		return
	elseif item.id == 0 then
		return
	end
	task.spawn(function()
		local ok, info = pcall(function(): any
			return MarketplaceService:GetProductInfoAsync(
				item.id,
				if isPass then Enum.InfoType.GamePass else Enum.InfoType.Product
			)
		end)
		if ok and info and type(info.PriceInRobux) == "number" then
			prices[key] = info.PriceInRobux
			known(info.PriceInRobux)
		end
	end)
end
-- Shows our own price at once, then what Roblox answers: it can differ by region or after a sale.
local function price(item: Item, isPass: boolean, show: (number) -> ())
	show(item.robux)
	quote(item, isPass, show)
end

-- Biggest sizes first, and never more than the pack really holds for this colony today.
local function fill(parts: { Shop.Product }, group: string, left: number, holds: (Shop.Product) -> number)
	for i = #Shop.products, 1, -1 do
		local product = Shop.products[i]
		local amount = if product.group == group then holds(product) else 0
		while amount > 0 and amount <= left do
			table.insert(parts, product)
			left -= amount
		end
	end
end
-- What a pack holds, as things that are also sold alone. Whatever has no product of its own is left out.
function Store.parts(product: Shop.Product): { Shop.Product }
	local g = product.grant
	local parts: { Shop.Product } = {}
	local function sugarIn(p: Shop.Product): number
		return Economy.paidSugar(State.me, p.grant, Clock.now())
	end
	if g.sugar then
		fill(parts, "sugar", sugarIn(product), sugarIn)
	end
	fill(parts, "amber", g.amber or 0, function(p)
		return p.grant.amber or 0
	end)
	for key, seconds in g.boosts or {} :: { [string]: number } do
		for _ = 1, seconds // 3600 do
			table.insert(parts, Store.product(`boost_{key}_60`))
		end
	end
	for id, count in g.buildings or {} :: { [string]: number } do
		for _ = 1, count do
			table.insert(parts, Store.product("building_" .. Buildings.get(id).rarity:lower()))
		end
	end
	return parts
end
-- The price of those parts one by one and of the pack, once Roblox has confirmed every single one.
function Store.worth(product: Shop.Product, show: (apart: number, together: number) -> ())
	local all = Store.parts(product)
	table.insert(all, product)
	local answers: { [string]: number } = {}
	for _, part in all do
		quote(part, false, function(robux)
			answers[part.key] = robux
			local apart = 0
			for i, p in all do
				local known = answers[p.key]
				if not known then
					return
				end
				apart += if i < #all then known else 0
			end
			if apart > answers[product.key] then
				show(apart, answers[product.key])
			end
		end)
	end
end
Store.sign = ROBUX

local function prompt(product: Shop.Product)
	Bridge.offer:Fire(product.key)
	MarketplaceService:PromptProductPurchase(Players.LocalPlayer :: Player, product.id)
end

-- `before` is shown ahead of the price, such as "1 hour".
local function button(
	item: Item,
	isPass: boolean,
	toneName: string,
	props: Ui.Props,
	before: string?,
	onPress: (Ui.Button) -> ()
): Ui.Button
	local live = item.id ~= 0
	props.TextSize = props.TextSize or (if live then 32 else 25)
	props.Name = if live then "Glint" else "Soon"
	local lead = if before then before .. "   " else ""
	local b = Ui.button(if live then "" else "Coming soon", toneName, props, onPress)
	b.setEnabled(live)
	if live then
		price(item, isPass, function(robux: number)
			b.setText(lead .. ROBUX .. Format.commas(robux))
		end)
	end
	return b
end

function Store.button(product: Shop.Product, props: Ui.Props, before: string?, toneName: string?): Ui.Button
	return button(product, false, toneName or "leaf", props, before, function()
		prompt(product)
	end)
end
function Store.passButton(pass: Shop.Pass, props: Ui.Props): Ui.Button
	return button(pass, true, "leaf", props, nil, function()
		Bridge.offer:Fire(pass.key)
		MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer :: Player, pass.id)
	end)
end
-- Buys one particular building. The server is told which one first, since Roblox only knows its rarity.
function Store.buildingButton(def: Types.BuildingDef, product: Shop.Product, props: Ui.Props): Ui.Button
	return button(product, false, "honey", props, nil, function(self)
		Actions.send(self, function()
			prompt(product)
		end, "WishBuilding", def.id)
	end)
end
return Store
