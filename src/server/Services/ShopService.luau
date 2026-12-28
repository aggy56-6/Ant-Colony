--!strict
-- Each colony's rotating shop, Shop Runners, the Night Market, codes and the welcome gift.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Shop = require(Shared.Config.Shop)
local Buildings = require(Shared.Config.Buildings)
local Economy = require(Shared.Logic.Economy)
local Pick = require(Shared.Logic.Pick)
local Stock = require(Shared.Logic.Stock)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
local BuildingService = require(script.Parent.BuildingService)
local WellService = require(script.Parent.WellService)
type Colony = ColonyService.Colony

local TUTORIAL_DONE = 100
local AUTO_BUY = "autobuy:"

local ShopService = {}
local random = Random.new()

local function roll(): number
	return random:NextNumber()
end

local function buy(colony: Colony, item: Types.ShopItem, count: number): (boolean, string?)
	local def = Buildings.get(item.id)
	local price = Economy.price(colony.data, def, count)
	if item.stock < count then
		return false, if item.stock == 0 then "Sold out until the next restock" else `Only {item.stock} left`
	elseif not Economy.unlocked(colony.data, def) then
		return false, "Learn it in Skills first"
	elseif Economy.room(colony.data, def) < count then
		return false, `Only {def.limit} allowed`
	elseif not colony:spend("sugar", price) then
		return false, "Not enough Sugar"
	end
	item.stock -= count
	colony:touch({ "shop", "items" })
	BuildingService.addItem(colony, item.id, count)
	Bus.metric:Fire(colony, "buy", count, item.id)
	Bus.metric:Fire(colony, "spend", price)
	return true
end

-- Runners buy flagged items, priciest first, as many as the colony can afford.
local function autoBuy(colony: Colony)
	if not BuildingService.hasBuilt(colony, "market_runner") then
		return
	end
	local wanted: { Types.ShopItem } = {}
	for _, item in colony.data.shop.items do
		if item.stock > 0 and colony.data.settings[AUTO_BUY .. item.id] == true then
			table.insert(wanted, item)
		end
	end
	table.sort(wanted, function(a, b)
		return Buildings.get(a.id).cost > Buildings.get(b.id).cost
	end)
	local bought: { [string]: number } = {}
	for _, item in wanted do
		local def = Buildings.get(item.id)
		local price = Economy.price(colony.data, def)
		local most = if def.dearer then 1 else item.stock -- the next one has another price
		local count =
			math.min(item.stock, most, Economy.room(colony.data, def), math.floor(colony.data.sugar / price))
		if count > 0 and buy(colony, item, count) then
			bought[item.id] = count
		end
	end
	if next(bought) then
		colony:effect("autoBuy", bought)
	end
end

-- Deliveries come at fixed times of day, so everybody's shelves fill at the same moment.
local function nextDelivery(): number
	return (Clock.now() // Game.SHOP_RESTOCK + 1) * Game.SHOP_RESTOCK
end

local function findItem(colony: Colony, id: string): Types.ShopItem?
	for _, item in colony.data.shop.items do
		if item.id == id then
			return item
		end
	end
	return nil
end

-- The first delivery after the tutorial always brings the cheapest forager better than Common: something to save for.
local function firstFind(colony: Colony, items: { Types.ShopItem })
	local data = colony.data
	if colony.wild or data.claims.first_find or (tonumber(data.settings.tutorial) or 0) < TUTORIAL_DONE then
		return
	end
	colony:set({ "claims", "first_find" }, true)
	local def: Types.BuildingDef? = nil
	for _, other in Buildings.list do
		if
			other.kind == "forager"
			and other.rarity == "Uncommon"
			and Stock.open(data, other)
			and (not def or other.cost < def.cost)
		then
			def = other
		end
	end
	if not def or (data.stats.play or 0) > 3600 then
		return -- a colony from before this
	end
	local found = false
	for _, item in items do
		found = found or item.id == def.id
	end
	if not found then
		table.insert(items, { id = def.id, stock = 1 })
	end
	colony:toast("good", `Lucky! {def.name} is in the shop. It makes much more!`)
end

-- `boost` = the luck the yard threw into the wishing well
local function restock(colony: Colony, boost: number?)
	local shop = colony.data.shop
	shop.tier = Stock.tier(colony.data)
	local slots, steps = math.floor(colony:stat("shop.slots")), math.floor(colony:stat("shop.steps"))
	local new = Stock.restock(colony.data, colony:stat("shop.luck"), slots, steps, roll, boost)
	firstFind(colony, new.items)
	local there = shop.wish ~= nil and findItem(colony, shop.wish) ~= nil
	colony:set({ "shop" }, {
		restockAt = nextDelivery(),
		items = new.items,
		tier = shop.tier,
		since = new.since,
		wish = shop.wish,
		wishSince = new.wishSince,
	})
	local wish = if shop.wish then findItem(colony, shop.wish) else nil
	if wish and wish.stock > 0 and not there then
		colony:toast("good", `Your wish came true: {Buildings.get(wish.id).name} is in the shop!`)
	end
	autoBuy(colony)
end

---------------------------------------------------------------- night market

local missed: { [string]: number } = {} -- nights in a row a row of the shelves was not drawn

local function setNightMarket(isOpen: boolean)
	local items: { { id: string, amber: number, stock: number } } = {}
	if isOpen then
		for _, shelf in Shop.nightMarket.shelves do
			local rows = table.clone(shelf.rows)
			for _ = 1, shelf.slots do
				local row = Pick.weighted(rows, function(r)
					local nights = missed[r[1]] or 0
					return if nights >= Shop.nightMarket.wait then 1e6 * nights else r[2] * (1 + nights)
				end, roll()) :: { any }
				table.remove(rows, table.find(rows, row) :: number)
				missed[row[1]] = -1 -- none of these nights
				local def = Buildings.get(row[1])
				table.insert(items, {
					id = def.id,
					amber = def.amber :: number,
					stock = random:NextInteger(1, row[3]),
				})
			end
			for _, row in shelf.rows do
				missed[row[1]] = (missed[row[1]] or 0) + 1
			end
		end
	end
	World.set({ "nightMarket" }, {
		open = isOpen,
		changesAt = Clock.now() + (if isOpen then Game.NIGHT_MARKET_OPEN else Game.NIGHT_MARKET_CLOSED),
		items = items,
	})
end

local function buyNightItem(colony: Colony, id: string): (boolean, any?)
	local market = World.root.nightMarket
	if not market.open then
		return false, "The Night Market is closed"
	end
	for i, item in market.items do
		if item.id == id then
			local def = Buildings.get(id)
			if item.stock < 1 then
				return false, "Sold out"
			elseif Economy.room(colony.data, def) < 1 then
				return false, `Only {def.limit} allowed`
			elseif not colony:spend("amber", item.amber) then
				return false, "Not enough Amber"
			end
			World.set({ "nightMarket", "items", i, "stock" }, item.stock - 1)
			BuildingService.addItem(colony, id, 1)
			Bus.metric:Fire(colony, "buy", 1, id)
			return true
		end
	end
	return false, "Not on sale tonight"
end

----------------------------------------------------------------

local function grant(colony: Colony, reward: { amber: number?, sugar: number? })
	colony:give("amber", reward.amber or 0)
	colony:give("sugar", reward.sugar or 0)
end

-- News for the whole yard. Whoever is still learning the basics is left in peace.
local function tell(text: string, kind: ("info" | "quiet")?)
	for _, colony in ColonyService.all() do
		if (tonumber(colony.data.settings.tutorial) or 0) >= TUTORIAL_DONE then
			colony:toast(kind or "info", text)
		end
	end
end

-- For a colony that has just begun again.
function ShopService.newShelves(colony: Colony)
	restock(colony)
end

function ShopService.Start()
	ColonyService.handle("TutorialGive", function(colony: Colony, kind: string)
		local data = colony.data
		local id = Shop.tutorialGive[kind]
		if not id or (tonumber(data.settings.tutorial) or 0) >= TUTORIAL_DONE then
			return false, "Only for beginners"
		elseif Economy.has(data, kind) >= (if kind == "barracks" then 2 else 1) then
			return false, "You have one already"
		elseif Economy.cheapest(data, kind) then
			return false, "You can buy one in the shop"
		end
		BuildingService.addItem(colony, id, 1)
		return true
	end)
	setNightMarket(false)
	task.spawn(function()
		while true do
			task.wait(math.max(0.1, World.root.nightMarket.changesAt - Clock.now()))
			setNightMarket(not World.root.nightMarket.open)
			tell(
				if World.root.nightMarket.open
					then "The night market is here!"
					else "The night market has flown away. See you next time!"
			)
		end
	end)

	Bus.joined:Connect(function(colony: Colony)
		local items = colony.data.shop.items
		for i = #items, 1, -1 do
			if not Buildings.byId[items[i].id] then
				table.remove(items, i) -- retired from the catalogue
			end
		end
		if colony.data.shop.wish and not Buildings.byId[colony.data.shop.wish] then
			colony.data.shop.wish = nil
		end
		task.defer(function() -- after shop.luck and shop.slots are known
			if ColonyService.get(colony.player) ~= colony then
				return
			elseif Clock.now() >= colony.data.shop.restockAt then
				restock(colony)
			elseif colony.data.shop.restockAt > nextDelivery() then
				colony:set({ "shop", "restockAt" }, nextDelivery()) -- saved when everyone had a clock of their own
			end
		end)
	end)
	task.spawn(function()
		while true do
			local due = nextDelivery()
			while Clock.now() < due do
				task.wait(due - Clock.now())
			end
			local luck = WellService.empty()
			for _, colony in ColonyService.all() do
				if Clock.now() >= colony.data.shop.restockAt then
					task.spawn(restock, colony, luck)
				end
			end
			tell( -- the Buy button rings
				if luck > 0
					then `Shop has restocked, {math.max(1, math.floor(luck * 100))}% luckier!`
					else "Shop has restocked!",
				"quiet"
			)
		end
	end)

	ColonyService.handle("BuyItem", function(colony, id, count)
		local item = findItem(colony, id)
		if not item then
			return false, "Not in stock right now"
		end
		return buy(colony, item, count)
	end)
	-- A new wish starts counting from nothing, or an old one could be traded for something far greater at the last moment.
	ColonyService.handle("WishItem", function(colony, id: string?)
		local def = if id then Buildings.byId[id] else nil
		if id and not (def and Stock.wishable(colony.data, def)) then
			return false, "You can't wish for that yet"
		elseif id ~= colony.data.shop.wish then
			colony:set({ "shop", "wishSince" }, 0)
			colony:set({ "shop", "wish" }, id)
		end
		return true
	end)
	ColonyService.handle("BuyNightItem", buyNightItem)
	ColonyService.handle("SetAutoBuy", function(colony, id, on)
		local def = Buildings.byId[id]
		if not def or not def.shop then
			return false, "Runners can't buy that"
		elseif not BuildingService.hasBuilt(colony, "market_runner") then
			return false, "Build a Market Runner Post first"
		end
		colony:set({ "settings", AUTO_BUY .. id }, if on then true else nil)
		if on then
			autoBuy(colony)
		end
		return true
	end)
	ColonyService.handle("RedeemCode", function(colony, text)
		local code = text:upper():gsub("%s", "")
		local reward = Shop.codes[code]
		if not reward then
			return false, "That code doesn't work"
		elseif colony.data.codes[code] then
			return false, "Already used"
		end
		colony:set({ "codes", code }, true)
		grant(colony, reward)
		return true, reward
	end)
end
return ShopService
