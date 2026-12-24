--!strict
-- Tells Roblox's analytics where players come from, get to and leave. Names and steps are in Config/Tracking, how to read
-- the charts in docs/ANALYTICS.md. The onboarding funnel is FunnelService's.
-- Nothing here may ever hold up play: every call runs in its own thread, and what is over the rate limit is left for later
-- or dropped. Roblox takes no events from Studio.
local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Game = require(Shared.Config.Game)
local Shop = require(Shared.Config.Shop)
local Territories = require(Shared.Config.Territories)
local Tracking = require(Shared.Config.Tracking)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local LOOK = 5 -- seconds between looks at every colony
-- Roblox allows 120 events a minute and 20 more for each player; this stays under it.
local RATE, RATE_EACH, BURST = 70 / 60, 15 / 60, 45
local AT_HOME = Game.PLOT_TILES * Game.TILE / 2 + 40 -- studs
local AT_MARKET, AT_PICNIC = 90, 130
local TUTORIAL_DONE = 100
local DEVICE_WAIT = 10 -- seconds

type ShopRun = { id: string, step: number, offer: string? }
type Visit = {
	doing: string,
	device: string,
	shop: ShopRun?, -- the current or last visit to the Robux shop
	money: { [string]: { currency: string, out: boolean, flow: Tracking.Flow, amount: number } },
	sendAt: number, -- when `money` is due
}

local TrackService = {}
local visits: { [Colony]: Visit } = {}
local loading: { [Player]: number } = {} -- since when
local stepOf: { [string]: number } = {}
for i, key in Tracking.tutorial do
	stepOf[key] = i
end
for key, real in Tracking.alias do
	stepOf[key] = stepOf[real]
end
local offers: { [string]: number } = {} -- product or pass key -> Robux
local keyOf: { [number]: string } = {} -- id of a live product -> key
for _, item in Shop.products do
	offers[item.key] = item.robux
	keyOf[item.id] = item.key
end
for _, item in Shop.passes do
	offers[item.key] = item.robux
end

---------------------------------------------------------------- sending

local tokens, filledAt = BURST, os.clock()

-- False when there is no room for another event right now.
local function send(call: () -> ()): boolean
	if RunService:IsStudio() then
		return true
	end
	local now = os.clock()
	tokens = math.min(BURST, tokens + (now - filledAt) * (RATE + RATE_EACH * #Players:GetPlayers()))
	filledAt = now
	if tokens < 1 then
		return false
	end
	tokens -= 1
	task.spawn(pcall, call)
	return true
end

local function fields(a: string, b: string?, c: string?): { [string]: string }
	return { CustomField01 = a, CustomField02 = b, CustomField03 = c } :: any
end

local function event(player: Player, name: string, value: number, more: { [string]: string }?): boolean
	return send(function()
		AnalyticsService:LogCustomEvent(player, name, value, more)
	end)
end

local function stage(colony: Colony): string
	return Tracking.band(Tracking.stages, colony.data.stats.earn or 0)
end

---------------------------------------------------------------- funnels walked once

-- Sends every step up to `step` that was not sent before.
local function climb(colony: Colony, funnel: string, step: number, name: (number) -> string)
	local before = colony.data.track[funnel] or 0
	local sent = before
	while sent < step do
		local n = sent + 1
		local ok = send(function()
			AnalyticsService:LogFunnelStepEvent(
				colony.player,
				funnel,
				colony.id, -- the same for ever, so the funnel can't start twice
				n,
				name(n),
				fields(visits[colony].device, stage(colony))
			)
		end)
		if not ok then
			break
		end
		sent = n
	end
	if sent > before then
		colony:set({ "track", funnel }, sent)
	end
end

local function tutorial(colony: Colony, step: number)
	climb(colony, Tracking.TUTORIAL, step, function(n)
		return Tracking.tutorial[n]
	end)
end

-- The tutorial ends when its setting reaches the top, whether it was played to the end or skipped.
local function tutorialOver(colony: Colony)
	local last, sent = #Tracking.tutorial, colony.data.track[Tracking.TUTORIAL] or 0
	if colony.data.settings.tutorial ~= TUTORIAL_DONE or sent >= last then
		return
	elseif sent >= last - 1 then
		tutorial(colony, last)
	elseif
		event(
			colony.player,
			Tracking.events.skipped,
			math.floor(Clock.now() - colony.joinedAt),
			fields(Tracking.tutorial[math.max(1, sent)], visits[colony].device)
		)
	then
		colony:set({ "track", Tracking.TUTORIAL }, last) -- the funnel ends where it was skipped
	end
end

local function look(colony: Colony)
	local visit = visits[colony]
	if not visit or not colony.ready or not colony.data.track[Tracking.TUTORIAL] then
		return -- the first steps, which know the device, go first
	end
	local seen = { me = colony.data, world = World.root, doing = visit.doing }
	for funnel, steps in Tracking.funnels do
		local reached = colony.data.track[funnel] or 0
		for i = reached + 1, #steps do
			reached = if steps[i].reached(seen) then i else reached
		end
		climb(colony, funnel, reached, function(n)
			return steps[n].name
		end)
	end
	tutorialOver(colony)
end

---------------------------------------------------------------- the Robux shop

local function shopStep(colony: Colony, visit: Visit, step: number)
	local mine: ShopRun = visit.shop or { id = HttpService:GenerateGUID(false), step = 0 }
	visit.shop = mine
	for n = mine.step + 1, step do
		send(function()
			AnalyticsService:LogFunnelStepEvent(
				colony.player,
				Tracking.SHOP,
				mine.id,
				n,
				Tracking.shop[n],
				fields(visit.device, stage(colony))
			)
		end)
		mine.step = n
	end
end

local function offer(colony: Colony, name: string, key: string, robux: number?)
	event(
		colony.player,
		name,
		robux or offers[key],
		fields(key, stage(colony), visits[colony] and visits[colony].device)
	)
end

local function busyWith(colony: Colony, visit: Visit, doing: string)
	local before = visit.doing
	visit.doing = doing
	local step = stepOf[doing:match("^tutorial_(.+)$") or ""]
	if step then
		tutorial(colony, step)
	elseif doing == "premium" and before ~= "premium" then
		visit.shop = nil
		shopStep(colony, visit, 1)
		local run = visit.shop
		task.delay(Tracking.LOOKED, function()
			if visits[colony] == visit and visit.shop == run and visit.doing == "premium" then
				shopStep(colony, visit, 2)
			end
		end)
	end
end

-- What a client reports. All of it only colours charts, so a lie harms nobody; the rate limit keeps it small.
local function report(colony: Colony, kind: string, value: string): (boolean, any?)
	local visit = visits[colony]
	if not visit then
		return false
	elseif kind == "device" and table.find(Tracking.devices, value) then
		visit.device = value
	elseif
		kind == "doing"
		and (table.find(Tracking.doing, value) or stepOf[value:match("^tutorial_(.+)$") or ""])
	then
		busyWith(colony, visit, value)
	elseif kind == "offer" and offers[value] then
		if visit.shop and visit.shop.step == #Tracking.shop then
			visit.shop = nil -- one purchase to a run
		end
		shopStep(colony, visit, 3)
		if visit.shop then
			visit.shop.offer = value
		end
		offer(colony, Tracking.events.offered, value)
	else
		return false, "Unknown"
	end
	return true
end

---------------------------------------------------------------- money

local function onWallet(colony: Colony, currency: string, amount: number, why: string)
	local visit = visits[colony]
	if not visit or amount == 0 then
		return
	end
	local out = amount < 0
	local flow = if out then Tracking.sinks[why] else Tracking.sources[why]
	if out and why == "ShopService" and currency == "amber" then
		flow = { sku = "night_market", kind = "Shop" }
	end
	local known = flow or { sku = "other", kind = "Gameplay" }
	local key = `{currency}{out}{known.sku}`
	local row = visit.money[key]
	if row then
		row.amount += math.abs(amount)
	else
		visit.money[key] = { currency = currency, out = out, flow = known, amount = math.abs(amount) }
	end
end

local function sendMoney(colony: Colony, visit: Visit)
	visit.sendAt = Clock.now() + Tracking.MONEY_SECONDS
	for key, row in table.clone(visit.money) do
		local balance = colony.data[row.currency :: "sugar" | "amber"]
		local ok = send(function()
			AnalyticsService:LogEconomyEvent(
				colony.player,
				if row.out then Enum.AnalyticsEconomyFlowType.Sink else Enum.AnalyticsEconomyFlowType.Source,
				if row.currency == "sugar" then "Sugar" else "Amber",
				row.amount,
				balance,
				row.flow.kind,
				row.flow.sku,
				fields(stage(colony))
			)
		end)
		if ok then
			visit.money[key] = nil -- the rest waits for the next time
		end
	end
end

---------------------------------------------------------------- leaving

-- Where the avatar is, for whoever is just walking about.
local function whereabouts(colony: Colony): string
	local character = colony.player.Character
	if not character then
		return "without a body"
	end
	local at = character:GetPivot().Position
	local function near(p: Vector3, reach: number): boolean
		return ((at - p) * Vector3.new(1, 0, 1)).Magnitude < reach
	end
	return if near(Territories.plotCFrame(tonumber(colony.slot) :: number).Position, AT_HOME)
		then "at home"
		elseif near(Territories.MARKET.Position, AT_MARKET) then "at the market"
		elseif near(Vector3.zero, AT_PICNIC) then "at the Picnic"
		else "out in the yard"
end

local function onLeaving(colony: Colony)
	local visit = visits[colony]
	if not visit then
		return
	end
	if colony.ready then
		look(colony)
	else
		tutorial(colony, 1) -- the loading screen was as far as they got
	end
	sendMoney(colony, visit)
	local minutes = math.max(0, Clock.now() - colony.joinedAt) / 60
	event(
		colony.player,
		Tracking.events.quit,
		math.floor(minutes * 10 + 0.5) / 10,
		fields(
			if not colony.ready
				then "loading"
				elseif visit.doing == "walking" then whereabouts(colony)
				else visit.doing,
			stage(colony),
			Tracking.band(Tracking.lengths, minutes)
		)
	)
	visits[colony] = nil
end

----------------------------------------------------------------

function TrackService.Init()
	Bus.joined:Connect(function(colony: Colony)
		loading[colony.player] = nil
		visits[colony] = {
			doing = "walking",
			device = "unknown",
			money = {},
			sendAt = Clock.now() + Tracking.MONEY_SECONDS,
		}
		if colony.data.settings.tutorial == TUTORIAL_DONE and not colony.data.track[Tracking.TUTORIAL] then
			colony:set({ "track", Tracking.TUTORIAL }, #Tracking.tutorial) -- played before this was counted
		end
	end)
	Bus.leaving:Connect(onLeaving)
	Bus.metric:Connect(function(colony: Colony, metric: string)
		local visit = visits[colony]
		if metric == "prestige" and visit then
			local hours = (colony.data.stats.play or 0) // 3600
			event(
				colony.player,
				Tracking.events.prestige,
				colony.data.prestige.level,
				fields(tostring(math.min(500, hours // 5 * 5)), visit.device)
			)
		end
	end)
	Bus.wallet:Connect(onWallet)
	Bus.purchased:Connect(function(colony: Colony, key: string, robux: number)
		offer(colony, Tracking.events.bought, key, robux)
		local visit = visits[colony]
		if visit and visit.shop and visit.shop.offer == key then
			shopStep(colony, visit, 4)
		end
	end)
end

function TrackService.Start()
	Players.PlayerAdded:Connect(function(player)
		loading[player] = loading[player] or os.clock()
	end)
	for _, player in Players:GetPlayers() :: { any } do
		if not ColonyService.get(player) then
			loading[player] = os.clock()
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		local since = loading[player]
		loading[player] = nil
		if since then
			event(player, Tracking.events.lost, math.floor(os.clock() - since))
		end
	end)
	ColonyService.handle("Track", report)
	-- The first report says what the player plays on. A funnel's first step has to carry it, so wait for it a while.
	Bus.ready:Connect(function(colony: Colony)
		for _ = 1, DEVICE_WAIT do
			if visits[colony] and visits[colony].device == "unknown" then
				task.wait(1)
			end
		end
		local visit = visits[colony]
		if not visit then
			return
		end
		tutorial(colony, 2)
		local age = (Clock.now() - colony.data.createdAt) // 86400
		event(
			colony.player,
			Tracking.events.visit,
			age,
			fields(visit.device, stage(colony), Tracking.band(Tracking.ages, age))
		)
	end)
	Every(LOOK, function(colony)
		look(colony)
		local visit = visits[colony]
		if visit and Clock.now() >= visit.sendAt then
			sendMoney(colony, visit)
		end
	end)
	MarketplaceService.PromptProductPurchaseFinished:Connect(
		function(userId: number, id: number, bought: boolean)
			local player = Players:GetPlayerByUserId(userId :: any)
			local colony = player and ColonyService.get(player)
			local key = keyOf[id]
			if colony and key and not bought then
				offer(colony, Tracking.events.refused, key)
			end
		end
	)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, id: number, bought: boolean)
			local colony = ColonyService.get(player)
			for _, pass in Shop.passes do
				if colony and pass.id ~= 0 and pass.id == id and not bought then
					offer(colony, Tracking.events.refused, pass.key)
				end
			end
		end
	)
end
return TrackService
