--!strict
-- Now and then, at a quiet moment, suggests one pass that would have helped with what the player has just been doing. What
-- fits when, and how rarely it may come, is in Config/PassCards. Anything else that wants the screen sends it away.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local PassCards = require(Shared.Config.PassCards)
local Shop = require(Shared.Config.Shop)
local Production = require(Shared.Logic.Production)
local Clock = require(Shared.Util.Clock)
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local State = require(Client.State)
local Actions = require(Client.UI.Actions)
local Facts = require(Client.UI.Facts)
local PassCard = require(Client.UI.PassCard)
local Ui = require(Client.UI.Ui)
local View = require(Client.UI.View)
local CameraController = require(script.Parent.CameraController)
local SoundController = require(script.Parent.SoundController)

local THINK = 0.5 -- seconds between two looks
local MEASURE = 3 -- and between two at the colony
local DIGS = 3 -- buildings waiting for diggers that count as much to do
local LESSON = 600 -- seconds a skill still needs to count as long
local SHORT = 5 -- workers that are missing
local TRIP = 20 -- seconds in which every sale belongs to the same trip

type Showing = { card: PassCards.Card, since: number, scale: number, leave: () -> () }

local PassController = {}
local seen: PassCards.Seen = {}
local full: { [string]: boolean } = {}
local saved = "" -- noted here first; the server hears of it a little later
local byKey: { [string]: Shop.Pass } = {}
for _, pass in Shop.passes do
	byKey[pass.key] = pass
end
local showing: Showing? = nil
local came = os.clock()
local quietAt, nextAt, count = 0, 0, 0

local function add(name: string, amount: number)
	seen[name] = (seen[name] or 0) + amount
end

-- What the colony has been through since the last look.
local function measure()
	local me, now = State.me, Clock.now()
	local waiting = Production.waiting(me.buildings, me.derived.output, now)
	for material in me.derived.carry do
		local is = Facts.colonyHas(me, material, waiting).level == "full"
		if is and full[material] == false then -- what was full on arrival tells nothing about this visit
			add("full", 1)
		end
		full[material] = is
	end
	local digs = 0
	for _, b in me.buildings do
		digs += if b.built then 0 else 1
	end
	if digs >= DIGS then
		add("digging", MEASURE)
	end
	for _, doneAt in me.research.active do
		if doneAt - now > LESSON then
			add("learning", MEASURE)
			break
		end
	end
	if me.derived.jobs - me.derived.employed >= SHORT then
		add("shorthanded", MEASURE)
	end
end

local function put()
	local s = showing
	if s then
		showing = nil
		Calm.offering = false
		s.leave()
		nextAt = os.clock() + PassCards.GAP
	end
end

local function note(card: PassCards.Card)
	if not PassCards.lately(saved, card.code, Clock.now()) then
		count += 1
		saved = PassCards.note(saved, card.code, Clock.now())
		Actions.setting(PassCards.SETTING, saved)
	end
end

local function show(card: PassCards.Card)
	local screen = Instance.new("ScreenGui")
	screen.Name = "Offers"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 3 -- over the counters, under every window
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local zoom = Instance.new("UIScale")
	zoom.Scale = View.scale
	local size = UDim2.fromScale(1 / View.scale, 1 / View.scale)
	local layer = Ui.frame({ Name = "Root", Size = size, Parent = screen }, { zoom })
	screen.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local leave = PassCard.show(layer, byKey[card.pass], card.text, function()
		note(card)
		Bridge.track:Fire("card", `{card.pass} tapped`)
		put()
		Bridge.open:Fire("shop", { pass = card.pass })
	end, function()
		note(card)
		Bridge.track:Fire("card", `{card.pass} closed`)
		put()
	end)
	Calm.offering = true
	showing = {
		card = card,
		since = os.clock(),
		scale = View.scale,
		leave = function()
			leave()
			task.delay(0.5, function()
				screen:Destroy()
			end)
		end,
	}
	Bridge.track:Fire("card", `{card.pass} shown`)
end

local function think()
	local now = os.clock()
	local me = State.me
	local away = me.derived.away
	if away and (away.full or away.limit) then
		seen.away = 1
	end
	local quiet = me.settings[PassCards.SWITCH] ~= false
		and not Calm.guided
		and Calm.quiet()
		and not SoundController.fighting()
		and not CameraController.isOverhead()
	if not quiet then
		quietAt = now
	end
	local s = showing
	if s then
		local up = now - s.since
		if up >= PassCards.READ then
			note(s.card)
		end
		if not quiet or up >= PassCards.SHOW or View.scale ~= s.scale or me.passes[s.card.pass] then
			put()
			if up < PassCards.READ then
				nextAt = now + PassCards.EARLY -- nobody had time to read it
			end
		end
		return
	end
	if
		not quiet
		or now < nextAt
		or now - quietAt < PassCards.CALM
		or count >= PassCards.MOST
		or now - came < PassCards.EARLY
		or (me.stats.play or 0) < PassCards.PLAYED
		or (Players.LocalPlayer :: any).PlayerGui:FindFirstChild("Tips") -- one card at a time
	then
		return
	end
	local card = PassCards.pick(me, seen, saved, Clock.now(), now - came < PassCards.FIRST, function(key)
		return byKey[key].id ~= 0
	end)
	if card then
		show(card)
	end
end

function PassController.Init()
	local soldAt = -math.huge
	Bridge.did:Connect(function(name: string)
		if name == "Sell" then -- one good after the other is one trip to the market
			if os.clock() - soldAt < TRIP then
				return
			end
			soldAt = os.clock()
		end
		add(name, 1)
	end)
end

function PassController.Start()
	came = os.clock()
	local mine = State.me.settings[PassCards.SETTING]
	saved = if type(mine) == "string" then mine else ""
	local measureAt = 0
	while true do
		local dt = task.wait(THINK)
		local character = (Players.LocalPlayer :: Player).Character
		local humanoid: any = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.MoveDirection.Magnitude > 0.1 then
			add("walked", dt)
		end
		if os.clock() >= measureAt then
			measureAt = os.clock() + MEASURE
			measure()
		end
		think()
	end
end
return PassController
