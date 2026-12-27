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
local Walkthroughs = require(Shared.Config.Walkthroughs)
local Economy = require(Shared.Logic.Economy)
local Production = require(Shared.Logic.Production)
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
local AT_MARKET, AT_PICNIC = 100, 130
local TUTORIAL_DONE = 100
local DEVICE_WAIT = 10 -- seconds
-- In `data.track`, beside the funnels
local FIRST_LOAD = 300 -- seconds from the making of a save to the end of its first loading, at most
local FIRST_REACHED, FIRST_MINUTES, SECOND = "firstReached", "firstMinutes", "secondVisit"

type Run = { id: string, step: number, offer: string? }
type Visit = {
	doing: string,
	device: string,
	shop: Run?, -- the current or last visit to the Robux shop
	card: Run?, -- the last card that suggested a pass; `offer` is the pass
	deed: string, -- the last request that was accepted
	trouble: string?, -- the last thing that went wrong, and when
	troubleAt: number,
	rained: boolean, -- the Amber Rain that falls now was counted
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
local isPass: { [string]: boolean } = {}
for _, item in Shop.passes do
	offers[item.key] = item.robux
	isPass[item.key] = true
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

local function trouble(colony: Colony?, what: string)
	local visit = if colony then visits[colony] else nil
	if visit then
		visit.trouble, visit.troubleAt = what, Clock.now()
	end
end

-- What bothers a colony without anybody saying so.
local function bothers(colony: Colony)
	for _, raid in World.root.raids do
		if raid.victim == colony.id then
			trouble(colony, "attacked")
		end
	end
	local data = colony.data
	local waiting = Production.waiting(data.buildings, data.derived.output, Clock.now())
	for material, cap in data.derived.carry do
		if
			(data.materials[material] or 0) + (waiting[material] or 0)
				>= Economy.limit(data.derived.carry, material)
			and cap > 0
		then
			trouble(colony, "stores full")
			return
		end
	end
end

local function milestones(colony: Colony, seen: Tracking.Look)
	for _, mark in Tracking.milestones do
		local key = "at:" .. mark.name
		if not colony.data.track[key] and mark.reached(seen) then
			local minutes = (colony.data.stats.play or 0) // 60
			if
				event(
					colony.player,
					Tracking.events.milestone,
					minutes,
					fields(mark.name, visits[colony].device)
				)
			then
				colony:set({ "track", key }, 1)
			end
		end
	end
end

local function rain(colony: Colony, amber: number?)
	local visit = visits[colony]
	event(
		colony.player,
		Tracking.events.rain,
		amber or 0,
		fields(if amber then "collected" else "saw it", stage(colony), visit.device)
	)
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
	milestones(colony, seen)
	bothers(colony)
	local falls = (World.root :: any).rain ~= nil
	if falls and not visit.rained then
		rain(colony)
	end
	visit.rained = falls
end

---------------------------------------------------------------- the Robux shop

local function newRun(offer: string?): Run
	return { id = HttpService:GenerateGUID(false), step = 0, offer = offer }
end

-- One run through a funnel that starts anew each time.
local function advance(
	colony: Colony,
	visit: Visit,
	funnel: string,
	names: { string },
	run: Run,
	step: number,
	third: string?
)
	for n = run.step + 1, step do
		send(function()
			AnalyticsService:LogFunnelStepEvent(
				colony.player,
				funnel,
				run.id,
				n,
				names[n],
				fields(visit.device, stage(colony), third)
			)
		end)
		run.step = n
	end
end

local function shopStep(colony: Colony, visit: Visit, step: number)
	local mine: Run = visit.shop or newRun()
	visit.shop = mine
	advance(colony, visit, Tracking.SHOP, Tracking.shop, mine, step)
end

-- From `from` on, so that a pass bought without tapping its card is not the card's doing.
local function cardStep(colony: Colony, visit: Visit, key: string, from: number)
	local mine = visit.card
	if mine and mine.offer == key and mine.step == from then
		advance(colony, visit, Tracking.CARD, Tracking.card, mine, from + 1, key)
	end
end

-- `how`: "card" when it was only suggested.
local function offer(colony: Colony, name: string, key: string, robux: number?, how: string?)
	event(
		colony.player,
		name,
		robux or offers[key],
		fields(if how then `{how}: {key}` else key, stage(colony), visits[colony] and visits[colony].device)
	)
end

local function busyWith(colony: Colony, visit: Visit, doing: string)
	local before = visit.doing
	visit.doing = doing
	local step = stepOf[doing:match("^tutorial_(.+)$") or ""]
	if step then
		tutorial(colony, step)
	elseif Tracking.SHOPS[doing] and not Tracking.SHOPS[before] then
		visit.shop = nil
		shopStep(colony, visit, 1)
		local run = visit.shop
		task.delay(Tracking.LOOKED, function()
			if visits[colony] == visit and visit.shop == run and Tracking.SHOPS[visit.doing] then
				shopStep(colony, visit, 2)
			end
		end)
	end
end

-- "<pass> shown", "tapped" or "closed"
local function onCard(colony: Colony, visit: Visit, value: string): boolean
	local key, what = value:match("^(%S+) (%a+)$")
	if not key or not isPass[key] then
		return false
	elseif what == "shown" then
		visit.card = newRun(key)
		cardStep(colony, visit, key, 0)
		offer(colony, Tracking.events.offered, key, nil, "card")
	elseif what == "tapped" then
		cardStep(colony, visit, key, 1)
	elseif what == "closed" then
		offer(colony, Tracking.events.refused, key, nil, "card")
	else
		return false
	end
	return true
end

-- "<walkthrough> <what happened> <steps done>"
local function onWalk(colony: Colony, visit: Visit, value: string): boolean
	local id, what, steps = value:match("^(%S+) ([%a_]+) ?(%d*)$")
	if not id or not Walkthroughs.byId[id] or not what or not table.find(Tracking.walks, what) then
		return false
	end
	event(
		colony.player,
		Tracking.events.walk,
		math.min(tonumber(steps) or 0, 99),
		fields(id, what, visit.device)
	)
	return true
end

-- What the player plays on; "unknown" until the client has said so.
function TrackService.device(colony: Colony): string
	local visit = visits[colony]
	return if visit then visit.device else "unknown"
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
		cardStep(colony, visit, value, 2)
	elseif
		kind == "card" and onCard(colony, visit, value) or kind == "walk" and onWalk(colony, visit, value)
	then
		return true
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
	if why == "RainService" and not out then
		rain(colony, amount)
	end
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

local function hourStep(n: number): string
	local step = Tracking.funnels.FirstHour[n]
	return if step then step.name else "in the tutorial"
end

-- Remembers how far the very first visit got, to tell later whether those who got further come back more often.
local function firstVisitOver(colony: Colony, visit: Visit, value: number, length: string)
	local track = colony.data.track
	if track[FIRST_REACHED] or colony.joinedAt - colony.data.createdAt > FIRST_LOAD then
		return
	end
	local reached = track.FirstHour or 0
	colony:set({ "track", FIRST_REACHED }, reached)
	colony:set({ "track", FIRST_MINUTES }, value)
	event(colony.player, Tracking.events.firstEnd, value, fields(hourStep(reached), length, visit.device))
end

-- The first visit on another day (UTC, like Roblox's own retention).
local function cameBack(colony: Colony, visit: Visit)
	local track = colony.data.track
	local days = Clock.now() // 86400 - colony.data.createdAt // 86400
	if not track[FIRST_REACHED] or track[SECOND] or days < 1 then
		return
	end
	colony:set({ "track", SECOND }, days)
	event(
		colony.player,
		Tracking.events.second,
		days,
		fields(
			hourStep(track[FIRST_REACHED]),
			Tracking.band(Tracking.lengths, track[FIRST_MINUTES] or 0),
			visit.device
		)
	)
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
	local value = math.floor(minutes * 10 + 0.5) / 10
	local length = Tracking.band(Tracking.lengths, minutes)
	event(
		colony.player,
		Tracking.events.quit,
		value,
		fields(
			if not colony.ready
				then "loading"
				elseif visit.doing == "walking" then whereabouts(colony)
				else visit.doing,
			stage(colony),
			length
		)
	)
	event(
		colony.player,
		Tracking.events.moments,
		value,
		fields(
			if visit.trouble and Clock.now() - visit.troubleAt < Tracking.TROUBLE_SECONDS
				then visit.trouble or "nothing"
				else "nothing",
			visit.deed,
			length
		)
	)
	firstVisitOver(colony, visit, value, length)
	visits[colony] = nil
end

----------------------------------------------------------------

function TrackService.Init()
	Bus.joined:Connect(function(colony: Colony)
		loading[colony.player] = nil
		visits[colony] = {
			doing = "walking",
			device = "unknown",
			deed = "nothing",
			troubleAt = 0,
			rained = false,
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
	Bus.asked:Connect(function(colony: Colony, name: string, ok: boolean, answer: any)
		local visit = visits[colony]
		if not visit or Tracking.silent[name] then
			return
		elseif ok then
			visit.deed = name
		elseif type(answer) == "string" then
			local missing = answer:match("^Not enough (%a+)")
			if missing then
				trouble(
					colony,
					"not enough " .. (if missing == "Sugar" or missing == "Amber" then missing else "goods")
				)
			elseif Clock.now() - visit.troubleAt >= Tracking.TROUBLE_SECONDS then
				trouble(colony, "was refused") -- says little, so it takes nothing's place
			end
		end
	end)
	Bus.territoryChanged:Connect(function(_: string, new: string?, old: string?)
		if new and old and new ~= old then
			trouble(ColonyService.byId(old), "lost land")
		end
	end)
	Bus.purchased:Connect(function(colony: Colony, key: string, robux: number)
		offer(colony, Tracking.events.bought, key, robux)
		local visit = visits[colony]
		if visit and visit.shop and visit.shop.offer == key then
			shopStep(colony, visit, 4)
		end
		if visit then
			cardStep(colony, visit, key, 3)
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
		cameBack(colony, visit)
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
