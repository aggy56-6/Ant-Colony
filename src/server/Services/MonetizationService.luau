--!strict
-- Gamepasses and developer products. An id of 0 in Config/Shop means "not created yet" and is never looked up.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Shop = require(Shared.Config.Shop)
local Bus = require(Server.Bus)
local ColonyService = require(script.Parent.ColonyService)
local BuildingService = require(script.Parent.BuildingService)
type Colony = ColonyService.Colony

local RECEIPTS_KEPT = 100
local CONFIRM_WAITS = { 0, 2, 4, 8, 15, 30 } -- Roblox may answer from a cache for a while after a purchase

local MonetizationService = {}

local function applyPasses(colony: Colony)
	local list: { Types.Modifier } = {}
	for _, pass in Shop.passes do
		if colony:pass(pass.key) then
			for _, m in pass.modifiers :: { any } do
				table.insert(list, m)
			end
		end
	end
	colony:setSource("passes", list)
end

function MonetizationService.setPass(colony: Colony, key: string, owned: boolean)
	if colony:pass(key) ~= owned then
		colony:set({ "passes", key }, if owned then true else nil)
		applyPasses(colony)
	end
end

-- Yields. nil when Roblox can't say.
local function owns(colony: Colony, passId: number): boolean?
	local ok, owned = pcall(
		MarketplaceService.UserOwnsGamePassAsync,
		MarketplaceService,
		colony.player.UserId :: any,
		passId
	)
	return if ok then owned == true else nil
end

-- Yields. A failed lookup keeps the cached answer, so an outage never takes a pass away.
local function refreshPasses(colony: Colony)
	for _, pass in Shop.passes do
		if pass.id ~= 0 then
			local owned = owns(colony, pass.id)
			if ColonyService.get(colony.player) ~= colony then
				return
			elseif owned ~= nil then
				MonetizationService.setPass(colony, pass.key, owned)
			end
		end
	end
end

local confirming: { [string]: boolean } = {} -- "user id:pass key"

-- Yields. An exploiter can make "purchase finished" fire without paying, so it only means "look again".
local function confirmPass(colony: Colony, pass: { key: string, id: number, name: string })
	for _, wait in CONFIRM_WAITS do
		if wait > 0 then
			task.wait(wait)
		end
		local owned = owns(colony, pass.id)
		if ColonyService.get(colony.player) ~= colony or colony:pass(pass.key) then
			return
		elseif owned then
			MonetizationService.setPass(colony, pass.key, true)
			colony:toast("reward", `{pass.name} is yours. Thank you!`)
			return
		end
	end
	colony:toast("info", `{pass.name} will be ready the next time you join`)
end

type Product = {
	key: string,
	id: number,
	name: string,
	once: boolean?,
	grant: { sugar: number?, amber: number?, buildings: { [string]: number }? },
}

local function productById(id: number): Product?
	for _, product in Shop.products :: { any } do
		if id ~= 0 and product.id == id then
			return product
		end
	end
	return nil
end

local function grant(colony: Colony, product: Product)
	colony:give("sugar", product.grant.sugar or 0)
	colony:give("amber", product.grant.amber or 0)
	if product.grant.buildings then
		for id, count in product.grant.buildings do
			BuildingService.addItem(colony, id, count)
		end
	end
	if product.once then
		-- Only hides the offer: a second purchase was still paid for, so it is still granted.
		colony:set({ "claims", product.key }, true)
	end
	colony:toast("reward", `{product.name} delivered. Thank you!`)
	colony:effect("purchase", product.key)
end

-- Grant and receipt id go into the same save, so a retry after any failure can neither lose nor double a purchase.
local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local later = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local colony = player and ColonyService.get(player)
	if not colony then
		return later
	end
	local id = tostring(receipt.PurchaseId)
	local receipts = colony.data.receipts
	if not table.find(receipts, id) then
		local product = productById(receipt.ProductId)
		if not product then
			warn(`[Monetization] no product with id {receipt.ProductId}`)
			return later
		end
		table.insert(receipts, id)
		if #receipts > RECEIPTS_KEPT then
			table.remove(receipts, 1)
		end
		colony:touch({ "receipts" })
		grant(colony, product)
	end
	return if ColonyService.save(colony) then Enum.ProductPurchaseDecision.PurchaseGranted else later
end

function MonetizationService.Init()
	MarketplaceService.ProcessReceipt = processReceipt
end

function MonetizationService.Start()
	Bus.joined:Connect(function(colony: Colony)
		applyPasses(colony) -- cached from the last visit, so nothing waits on the web call
		refreshPasses(colony)
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, bought: boolean)
			local colony = ColonyService.get(player)
			if not colony or not bought then
				return
			end
			for _, pass in Shop.passes do
				if pass.id ~= 0 and pass.id == passId then
					local key = `{colony.id}:{pass.key}`
					if not confirming[key] then
						confirming[key] = true
						confirmPass(colony, pass)
						confirming[key] = nil
					end
				end
			end
		end
	)
end
return MonetizationService
