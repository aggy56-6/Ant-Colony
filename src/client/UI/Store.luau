--!strict
-- Asking for Robux: looks products up, shows the price Roblox will really charge, and opens the purchase prompt.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Shop = require(Shared.Config.Shop)
local Types = require(Shared.Types)
local Format = require(Shared.Util.Format)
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

-- Shows our own price at once, then what Roblox answers: it can differ by region or after a sale.
local function price(item: Item, isPass: boolean, show: (number) -> ())
	local key = `{isPass}{item.id}`
	show(prices[key] or item.robux)
	if prices[key] or item.id == 0 then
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
			show(info.PriceInRobux)
		end
	end)
end

local function prompt(id: number)
	MarketplaceService:PromptProductPurchase(Players.LocalPlayer :: Player, id)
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
		prompt(product.id)
	end)
end
function Store.passButton(pass: Shop.Pass, props: Ui.Props): Ui.Button
	return button(pass, true, "leaf", props, nil, function()
		MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer :: Player, pass.id)
	end)
end
-- Buys one particular building. The server is told which one first, since Roblox only knows its rarity.
function Store.buildingButton(def: Types.BuildingDef, product: Shop.Product, props: Ui.Props): Ui.Button
	return button(product, false, "honey", props, nil, function(self)
		Actions.send(self, prompt, "WishBuilding", def.id)
	end)
end
return Store
