--!strict
-- Gamepasses and developer products. An id of 0 in Config/Shop means "not created yet" and is never looked up.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Shop = require(Shared.Config.Shop)
local Buildings = require(Shared.Config.Buildings)
local Economy = require(Shared.Logic.Economy)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local ColonyService = require(script.Parent.ColonyService)
local BuildingService = require(script.Parent.BuildingService)
local ResearchService = require(script.Parent.ResearchService)
local ShopService = require(script.Parent.ShopService)
type Colony = ColonyService.Colony

local RECEIPTS_KEPT = 100
local CONFIRM_WAITS = { 0, 2, 4, 8, 15, 30 } -- Roblox may answer from a cache for a while after a purchase

local SETTLE_TRIES = 40
local BOOST_DELAY = 1 -- after joining, so the time away is paid at the normal rate

local MonetizationService = {}

local function applyPasses(colony: Colony)
	local list: { Types.Modifier } = {}
	for _, pass in Shop.passes do
		if colony:pass(pass.key) then
			for _, m in pass.modifiers do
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

-- Yields. Where paid random items are forbidden, a building that works by chance can't be sold for Robux either. An
-- answer that never comes counts as no.
local function mayBuyChance(colony: Colony): boolean
	local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, colony.player)
	return ok and (policy :: any).ArePaidRandomItemsRestricted == false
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
local function confirmPass(colony: Colony, pass: Shop.Pass)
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
			Bus.purchased:Fire(colony, pass.key, pass.robux)
			return
		end
	end
	colony:toast("info", `{pass.name} will be ready the next time you join`)
end

---------------------------------------------------------------- boosts

local function applyBoosts(colony: Colony)
	local list: { Types.Modifier } = {}
	for _, boost in Shop.boosts do
		if colony.data.boosts[boost.key] then
			for _, m in boost.modifiers do
				table.insert(list, m)
			end
		end
	end
	colony:setSource("boosts", list)
end

function MonetizationService.addBoost(colony: Colony, key: string, seconds: number)
	local now = Clock.now()
	colony:set({ "boosts", key }, math.max(now, colony.data.boosts[key] or 0) + seconds)
	applyBoosts(colony)
end

local function endBoosts(colony: Colony)
	local ended = false
	for _, boost in Shop.boosts do
		local endsAt = colony.data.boosts[boost.key]
		if endsAt and endsAt <= Clock.now() then
			colony:set({ "boosts", boost.key }, nil)
			colony:toast("info", `{boost.name} has run out`)
			ended = true
		end
	end
	if ended then
		applyBoosts(colony)
	end
end

---------------------------------------------------------------- products

local function productBy(field: string, value: any): Shop.Product?
	for _, product in Shop.products do
		if product.id ~= 0 and (product :: any)[field] == value then
			return product
		end
	end
	return nil
end

-- The building the player picked, or the first one of that rarity they can use.
local function wished(colony: Colony, rarity: string): string?
	local wish = colony.data.wishes[rarity]
	local picked = if wish then Buildings.byId[wish] else nil
	if picked and picked.shop and picked.rarity == rarity then
		return picked.id
	end
	for _, def in Buildings.list do
		if
			def.shop
			and def.rarity == rarity
			and Economy.unlocked(colony.data, def)
			and Economy.room(colony.data, def) > 0
		then
			return def.id
		end
	end
	return nil
end

local function inAmber(colony: Colony, product: Shop.Product): number
	local amber = product.robux * Shop.FALLBACK_AMBER
	colony:give("amber", amber, "robux")
	return amber
end

-- Everything here was paid for, so whatever can no longer be given is made good in Amber.
local function grant(colony: Colony, product: Shop.Product)
	local g = product.grant
	local name, given = product.name, true
	colony:give("sugar", Economy.packSugar(colony.data, g.sugar, g.hours), "robux")
	colony:give("amber", g.amber or 0, "robux")
	for id, count in g.buildings or {} :: { [string]: number } do
		BuildingService.addItem(colony, id, count, true)
	end
	for key, seconds in g.boosts or {} :: { [string]: number } do
		MonetizationService.addBoost(colony, key, seconds)
	end
	if g.finish == "dig" then
		given = BuildingService.finishDigging(colony)
	elseif g.finish == "research" then
		given = ResearchService.finishNow(colony)
	elseif g.stock then
		ShopService.fillShelves(colony)
	elseif g.building then
		local id = wished(colony, g.building)
		given = id ~= nil
		if id then
			BuildingService.addItem(colony, id, 1, true)
			name = Buildings.get(id).name
		end
	end
	if product.once then
		-- Only hides the offer: a second purchase was still paid for, so it is still granted.
		colony:set({ "claims", product.key }, true)
	end
	if given then
		colony:toast("reward", `{name} delivered. Thank you!`)
	else
		colony:toast(
			"reward",
			`Nothing left for {name} to do, so you got {inAmber(colony, product)} Amber instead`
		)
	end
	colony:effect("purchase", product.key)
end

-- Whether the colony is set up as far as anything can be handed to it.
function MonetizationService.isSettled(colony: Colony): boolean
	return colony.data.derived.workerCap > 0
end

-- A purchase left over from the last visit arrives while the colony is still being set up. Yields until that is done.
local function settled(colony: Colony): boolean
	for _ = 1, SETTLE_TRIES do
		if ColonyService.get(colony.player) ~= colony then
			return false
		elseif MonetizationService.isSettled(colony) then
			return true
		end
		task.wait(0.25)
	end
	return false
end

-- Grant and receipt id go into the same save, so a retry after any failure can neither lose nor double a purchase.
local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local later = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local colony = player and ColonyService.get(player)
	if not colony or not settled(colony) then
		return later
	end
	local id = tostring(receipt.PurchaseId)
	local receipts = colony.data.receipts
	if not table.find(receipts, id) then
		local product = productBy("id", receipt.ProductId)
		if not product then
			warn(`[Monetization] no product with id {receipt.ProductId}`)
			return later
		end
		table.insert(receipts, id)
		if #receipts > RECEIPTS_KEPT then
			table.remove(receipts, 1)
		end
		colony:touch({ "receipts" })
		local ran, problem = pcall(grant :: any, colony, product)
		if not ran then -- the receipt is spent, so a retry would give nothing
			warn(`[Monetization] {product.key} failed: {problem}`)
			colony:toast(
				"reward",
				`{product.name} got stuck, so you got {inAmber(colony, product)} Amber instead`
			)
		end
		Bus.purchased:Fire(colony, product.key, receipt.CurrencySpent or product.robux)
	end
	return if ColonyService.save(colony) then Enum.ProductPurchaseDecision.PurchaseGranted else later
end

function MonetizationService.Init()
	MarketplaceService.ProcessReceipt = processReceipt
end

function MonetizationService.Start()
	Bus.joined:Connect(function(colony: Colony)
		local away = math.max(0, Clock.now() - colony.data.lastSeen)
		for key, endsAt in colony.data.boosts do
			colony.data.boosts[key] = endsAt + away
		end
		task.delay(BOOST_DELAY, function()
			if ColonyService.get(colony.player) == colony then
				applyBoosts(colony)
			end
		end)
		applyPasses(colony) -- cached from the last visit, so nothing waits on the web call
		refreshPasses(colony)
	end)
	Every(1, endBoosts)
	-- Roblox only says which product was paid for, so the choice is saved before the player is asked to pay.
	ColonyService.handle("ClaimWelcome", function(colony)
		if colony.data.claims.welcome then
			return false, "Already claimed"
		end
		local gift = Shop.welcomeGift
		colony:set({ "claims", "welcome" }, true)
		colony:give("amber", gift.amber, "welcome")
		for id, count in gift.buildings :: { [string]: number } do
			BuildingService.addItem(colony, id, count, true)
		end
		for key, seconds in gift.boosts :: { [string]: number } do
			MonetizationService.addBoost(colony, key, seconds)
		end
		Bus.giftOpened:Fire(colony)
		return true, gift
	end)
	ColonyService.handle("WishBuilding", function(colony, id)
		local def = Buildings.byId[id]
		local product = if def and def.shop then productBy("key", "building_" .. def.rarity:lower()) else nil
		if not def or not product then
			return false, "Not for sale"
		elseif not Economy.unlocked(colony.data, def) then
			return false, "Needs more research first"
		elseif Economy.room(colony.data, def) < 1 then
			return false, `Only {def.limit} allowed`
		elseif def.tag == "mutate" and not mayBuyChance(colony) then
			return false, "Robux can't buy that one in your region"
		end
		colony:set({ "wishes", def.rarity }, id)
		return true, product.id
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
