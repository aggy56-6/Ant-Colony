--!strict
-- Everything always on screen, small and at the edges: the three places to go and the wallet in the row of Roblox's own
-- buttons, one line with the goal under them, the menus at the left edge, goods and what works by itself at the right one,
-- and at the bottom what one builds and fights with. The middle stays free. What a phone has no room for is behind "More".
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Daily = require(Shared.Config.Daily)
local Events = require(Shared.Config.Events)
local Goals = require(Shared.Config.Goals)
local Palette = require(Shared.Config.Palette)
local PlayGifts = require(Shared.Config.PlayGifts)
local Shop = require(Shared.Config.Shop)
local Spells = require(Shared.Config.Spells)
local Territories = require(Shared.Config.Territories)
local Walkthroughs = require(Shared.Config.Walkthroughs)
local Prestige = require(Shared.Logic.Prestige)
local Protection = require(Shared.Logic.Protection)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Actions = require(script.Parent.Actions)
local BossFight = require(script.Parent.BossFight)
local Art = require(script.Parent.Art)
local Cards = require(script.Parent.Cards)
local Chat = require(script.Parent.Chat)
local Earth = require(script.Parent.Earth)
local Facts = require(script.Parent.Facts)
local GamesNotice = require(script.Parent.GamesNotice)
local GiftClock = require(script.Parent.GiftClock)
local Goods = require(script.Parent.Goods)
local Guide = require(script.Parent.Guide)
local HudParts = require(script.Parent.HudParts)
local Kinds = require(script.Parent.Kinds)
local Market = require(script.Parent.Market)
local March = require(script.Parent.March)
local Marks = require(script.Parent.Marks)
local Model3D = require(script.Parent.Model3D)
local More = require(script.Parent.More)
local Motion = require(script.Parent.Motion)
local Plus = require(script.Parent.Plus)
local Ranking = require(script.Parent.Ranking)
local Store = require(script.Parent.Store)
local SupercolonyInvites = require(script.Parent.SupercolonyInvites)
local TextFit = require(script.Parent.TextFit)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local MARGIN = 14
local PEEK = 4 -- seconds a folded goal stays open to show what comes next
local SETTLED = 10 -- seconds after joining in which a late delivery is no news
local STICK, JUMP = 142, 1.5 -- real pixels of a thumbstick from the left edge; Roblox's jump button from the right, in its own sizes

local joined = os.clock()
local seenRestock: number? = nil -- outlives the HUD, which is built anew whenever a phone is turned

export type Hud = { destroy: () -> (), allyAsked: () -> (), collect: () -> () }

-- Whether one of the small cards over the hotbar is up.
local function carded(): boolean
	local gui = (Players.LocalPlayer :: Player):FindFirstChild("PlayerGui")
	for _, name in { "Notice", "EventNews", "Raid", "Tips", "Offers" } do
		if gui and gui:FindFirstChild(name) then
			return true
		end
	end
	return false
end

local Hud = {}

function Hud.mount(layer: Instance): Hud
	local trove = Trove.new()
	local compact = View.compact
	local localId = tostring((Players.LocalPlayer :: Player).UserId)
	local root = trove:add(Ui.frame({ Name = "Hud", Size = UDim2.fromScale(1, 1) }))
	local function observe(path: string, fn: (any) -> ())
		trove:add(State.observe(path, fn))
	end
	local ticks: { () -> () } = {}
	local function tick(fn: () -> ())
		fn()
		table.insert(ticks, fn)
	end
	local function me(): Types.PlayerState
		return State.me
	end
	local function colonyColor(): Color3
		return Palette.colony[State.me.identity.color] or Palette.colony[1]
	end
	local function open(name: string, detail: any?): () -> ()
		return function()
			Bridge.open:Fire(name, detail or Guide.wanted(name))
		end
	end
	local function lead(name: string, detail: any?): () -> ()
		return function()
			Market.lead(name, detail)
		end
	end

	---------------------------------------------------------------- where the cards are
	local measures = HudParts.measure()
	local upright = View.upright
	local drop, start, CEILING, GROUND = measures.drop, measures.start, measures.ceiling, measures.ground
	local BAR, LOW = measures.bar, measures.low
	-- The menus: one column, which ends over the thumbstick of a phone.
	local MENU = if compact then Vector2.new(84, View.touch) else Vector2.new(104, 82)
	local GAP = if compact then 2 else 7
	local EDGE = if compact then 4 else MARGIN - 4 -- how near things come to the sides
	local MENU_TOP = if compact
		then CEILING + 4
		else math.max(CEILING + 74, View.height * 0.47 - (MENU.Y + GAP) * 2.75)
	local BESIDE_MENU = EDGE + MENU.X + GAP
	-- what is under the line with the goal, where that reaches from side to side
	local SHOULDER = CEILING + (if upright then measures.goal + 4 else 4)
	local CHIPS = if compact
		then Vector2.new(BESIDE_MENU + 2, if upright then SHOULDER else CEILING + 2)
		else Vector2.new(MARGIN, CEILING + 12)

	---------------------------------------------------------------- wallet
	local purse = Ui.frame({
		Name = "Wallet",
		Position = UDim2.fromOffset(start, drop),
		Size = UDim2.fromOffset(380, 60), -- as long as what it holds, see below
		ZIndex = 2,
		Parent = root,
	})
	local slim = Instance.new("UIScale") -- smaller while the chat is open, or when the three places leave less room
	slim.Parent = purse
	local function purseRow(currency: string, size: number, picture: number): TextLabel
		local label = Ui.fit("0", size, {
			Position = UDim2.fromOffset(picture + 7, 0),
			Size = UDim2.new(1, -picture - 7 - 24, 1, 0),
			TextColor3 = Theme.light,
		}, 4)
		Ui.frame({
			Name = currency,
			Size = UDim2.new(0, 150, 1, 0),
			Parent = purse,
		}, {
			Ui.slab(Theme.ink, 4, { -- light blocks on a light sky
				Name = "Rim",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 4, 0.5, 0),
				Size = UDim2.fromOffset(picture - 8, picture - 8),
			}),
			Marks.at(
				currency,
				picture - 9,
				{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, picture / 2, 0.5, 0) }
			),
			label :: any,
		})
		return label
	end
	local sugarLabel = purseRow("sugar", if compact then 34 else 40, if compact then 36 else 40)
	local amberLabel = purseRow("amber", if compact then 27 else 30, if compact then 28 else 30)
	observe("me.amber", function(value: number)
		amberLabel.Text = if value < 1e5 then Format.commas(value) else Format.short(value)
	end)
	-- What the two are for, for whoever wonders and presses them.
	for currency, label in { amber = amberLabel, sugar = sugarLabel } :: { [string]: TextLabel } do
		Ui.pressable({
			Name = "About",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.new(1, -12, 0, if compact then View.touch else 48),
			ZIndex = 3,
			Parent = label.Parent,
		}, function()
			Bridge.did:Fire("about:" .. currency)
			Bridge.toast:Fire("info", Facts.ABOUT[currency])
		end)
	end
	Guide.mark("amber", amberLabel.Parent :: GuiObject)
	-- The + right behind each number, built once the tutorial is some minutes back. It moves in steps, so a rolling
	-- counter does not make it tremble.
	local offered = false
	tick(function()
		if offered or Facts.met(me()) < 10 or not Plus.wanted(me()) then
			return
		end
		offered = true
		for currency, label in { amber = amberLabel, sugar = sugarLabel } :: { [string]: TextLabel } do
			local row = label.Parent :: Frame
			local plus =
				Plus.button(currency :: any, 17, Vector2.one * (if compact then View.touch else 48), {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Parent = row,
				})
			Ui.slab(Theme.ink, 3, {
				Name = "Rim",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(16, 16),
				ZIndex = -1,
				Parent = plus:FindFirstChild("Body"),
			})
			local function follow()
				local wide = math.min(
					TextFit.width(label.Text, label.TextSize),
					label.AbsoluteSize.X / View.scale / slim.Scale
				)
				plus.Position = UDim2.new(0, label.Position.X.Offset + math.ceil(wide / 12) * 12 + 14, 0.5, 0)
			end
			local area = Vector2.one * (if compact then View.touch else 48)
			local function grow() -- a finger needs as much room on a smaller wallet
				plus.Size = UDim2.fromOffset(area.X / slim.Scale, area.Y / slim.Scale)
			end
			slim:GetPropertyChangedSignal("Scale"):Connect(grow)
			grow()
			label:GetPropertyChangedSignal("Text"):Connect(follow)
			follow()
		end
	end)
	tick(function() -- as long as what it holds
		local x = 0
		for i, label in { sugarLabel, amberLabel } do
			local row = label.Parent :: Frame
			if row.Visible then
				local size = if i == 1 then (if compact then 34 else 40) else (if compact then 27 else 30)
				local wide = label.Position.X.Offset + TextFit.width(label.Text, size) / TextFit.WIDE + 38
				wide = math.ceil(wide / 12) * 12 -- in steps, so a rolling number does not make the other tremble
				row.Position = UDim2.fromOffset(x, 0)
				row.Size = UDim2.new(0, wide, 1, 0)
				x += wide
			end
		end
		purse.Size = UDim2.fromOffset(x, 60)
	end)
	local function bouncer(label: TextLabel): Motion.Spring
		local scale = Instance.new("UIScale")
		scale.Parent = label
		return Motion.spring(label, 1, 3, 0.35, function(value)
			scale.Scale = math.max(0.6, value)
		end)
	end
	local sugarPop, amberPop = bouncer(sugarLabel), bouncer(amberLabel)
	local amberBefore = me().amber
	observe("me.amber", function(value: number)
		if value ~= amberBefore then
			amberPop.kick(if value > amberBefore then 4 else -2)
		end
		amberBefore = value
	end)
	local shown = me().sugar
	sugarLabel.Text = Format.short(shown)
	local rolling = 0
	observe("me.sugar", function(value: number)
		rolling += 1
		local mine = rolling
		Motion.roll(sugarLabel, shown, value, 0.6, function(n)
			if mine == rolling then -- a newer change has not taken over
				shown = math.floor(n + 0.5)
				sugarLabel.Text = Format.short(shown)
			end
		end)
	end)

	---------------------------------------------------------------- the three places to go
	-- On a phone right after Roblox's buttons with the wallet at the other end, upright on a row of their own; in the
	-- middle where there is room.
	local WALLET = 360 -- what they leave for it there
	local travelWide = if upright
		then 460
		elseif compact then math.clamp(View.width - start - WALLET, 400, 500)
		else 480
	local travelX = if compact and not upright then start + travelWide / 2 else View.width / 2
	local travel = Ui.frame({
		Name = "Travel",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(
			travelX,
			if upright then drop elseif compact then (CEILING - View.touch) / 2 else 6
		),
		Size = UDim2.fromOffset(travelWide, if compact then View.touch else 58),
		ZIndex = 2,
		Parent = root,
	})
	local places = Ui.frame({
		Name = "Places",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = travel,
	}, { Ui.list("x", 6) })
	local function travelButton(
		order: number,
		text: string,
		share: number,
		place: string,
		picture: string,
		mark: string?
	): Ui.Button
		local size = if compact then 28 else 34
		local own = Ui.button(text, "dew", {
			LayoutOrder = order,
			Size = UDim2.new(0, (travelWide - 12) * share, 1, 0),
			TextSize = if compact then 28 else 30,
			Parent = places,
		}, function(button)
			if place ~= "home" then
				Market.go(place, nil, button) -- to the stall; they open it themselves
				return
			end
			Actions.send(button, function()
				Bridge.sound:Fire("travel")
			end, "Teleport", place)
		end, Marks.at(picture, size, nil, Marks.held(picture)))
		own.setTint(Marks.tone(picture))
		if compact then
			HudParts.slim(own, 58)
		end
		Guide.mark(mark or place, own.root, own.face.Parent :: GuiObject)
		return own
	end
	local buy = travelButton(1, "Buy", 0.28, "shop", "shop", "buy")
	travelButton(2, "My Mound", 0.44, "home", "mound")
	travelButton(3, "Sell", 0.28, "sell", "sugar")

	-- What is carried: on a phone under the wallet, on a computer over the numbers, near the hand and the hotbar.
	local goods = Goods.mount(trove)
	goods.root.AnchorPoint = if compact then Vector2.new(1, 0) else Vector2.new(0, 1)
	goods.root.Position = if compact
		then UDim2.new(1, -MARGIN, 0, SHOULDER - (View.touch - Goods.LINE) / 2)
		else UDim2.new(0, MARGIN - 4, 1, -6)
	goods.root.ZIndex = 2
	local BESIDE = SHOULDER + Goods.LINE + 14 -- where the right side of a phone goes on under it
	goods.root.Parent = root

	---------------------------------------------------------------- attack: one tap sends the army to the next place it can beat
	local fightTall = if compact then 62 else 84 -- what one sees of it; the area to press is as high as the hotbar
	local fightRest = 0 -- a second tap must not take the order back
	local plan: March.Plan? = nil
	local home = Vector3.zero
	local fight = Ui.button("", "dew", {
		Name = "Attack",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(300, BAR),
		TextSize = if compact then 26 else 34,
		ZIndex = 2,
		Parent = root,
	}, function(button)
		local p = plan
		if not p or os.clock() < fightRest then
			return
		end
		fightRest = os.clock() + 1.5
		if p.act == "attack" then
			March.order(p.place :: string, p.name, p.keys, button, function()
				fightRest = os.clock() + 4
			end)
		elseif p.act == "retreat" then
			March.back(p.keys, button)
		elseif p.act == "full" then
			March.full()
		elseif p.act == "hatching" then
			Bridge.toast:Fire("info", "Your soldiers are hatching. Try again soon!")
		elseif p.act == "map" then
			Bridge.open:Fire("colony", "map")
		else
			Bridge.toast:Fire("info", "More barracks, more soldiers! Buy one here.")
			Market.lead("shop", "barracks", button)
		end
	end)
	Guide.mark("attack", fight.root)
	local flag = if compact then 30 else 44
	local flagMark = Marks.at("army", flag, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		ZIndex = 4,
		Parent = fight.face,
	}, { Theme.light, Theme.ink, Theme.amber })
	local wordsX = flag + 17
	fight.label.Position = UDim2.new(0, wordsX, 0.5, if compact then -27 else -36)
	fight.label.Size = UDim2.new(1, -wordsX - 6, 0, if compact then 31 else 40)
	fight.label.TextXAlignment = Enum.TextXAlignment.Left
	local fightLine = Ui.fit("", if compact then 18 else 21, {
		Name = "Line",
		Position = UDim2.new(0, wordsX, 0.5, if compact then 2 else 4),
		Size = UDim2.new(1, -wordsX - 6, 0, if compact then 23 else 27),
		TextColor3 = Theme.textDim,
		ZIndex = 4,
		Parent = fight.face,
	})
	-- Between the thumbs of a narrow phone the words need the room of the flag.
	local function unflag(tight: boolean)
		flagMark.Visible = not tight
		local x = if tight then 8 else wordsX
		fight.label.Position = UDim2.new(0, x, 0.5, fight.label.Position.Y.Offset)
		fight.label.Size = UDim2.new(1, -x - 6, 0, fight.label.Size.Y.Offset)
		fightLine.Position = UDim2.new(0, x, 0.5, fightLine.Position.Y.Offset)
		fightLine.Size = UDim2.new(1, -x - 6, 0, fightLine.Size.Y.Offset)
	end
	local watch = Ui.button("", "dew", {
		Name = "Watch",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(if compact then View.touch else 88, BAR),
		ZIndex = 2,
		Parent = root,
	}, function()
		if plan and plan.act == "retreat" then
			Bridge.watch:Fire(plan.keys[1])
		end
	end)
	Marks.at("watch", if compact then 28 else 34, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, if compact then -27 else -36),
		ZIndex = 4,
		Parent = watch.face,
	}, Marks.held("watch"))
	watch.setTint("dew")
	HudParts.slim(watch, fightTall)
	HudParts.slim(fight, fightTall)
	Ui.label("Watch", if compact then 18 else 20, {
		Position = UDim2.new(0, 0, 0.5, if compact then 1 else 4),
		Size = UDim2.new(1, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
		Parent = watch.face,
	})

	---------------------------------------------------------------- message line and boss, where the next goal hangs
	local goalTall = if compact then 42 else 46 -- the line itself; the reason stands under it
	local under = if upright then BESIDE else CEILING + measures.goal + 3
	local messageSize = if compact then 23 else 25
	local messageWide = if upright then 420 elseif compact then 560 else 620
	local message = Ui.fit("", messageSize, {
		Name = "Message",
		BackgroundColor3 = Theme.ink,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(travelX, under),
		Size = UDim2.fromOffset(messageWide, 30),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = root,
	}, 3)
	local bossFill = Ui.frame({
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.tones.berry.face,
	})
	-- as wide as the three places, in the line where the goal is; under the bar, on the same dark ground, the way to it
	local bossTall, wayTall = goalTall - 6, 22
	local LEFT = if compact then 128 else 150 -- for its strength and the time it stays
	local bossName = Ui.fit("", if compact then 28 else 32, {
		Name = "BossName",
		Position = UDim2.fromOffset(18, 3),
		Size = UDim2.new(1, -LEFT - 24, 1, -6),
		TextColor3 = Theme.light,
		ZIndex = 3,
	})
	local bossLeft = Ui.fit("", if compact then 24 else 27, {
		Name = "BossLeft",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 3),
		Size = UDim2.new(0, LEFT, 1, -6),
		TextColor3 = Theme.light,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 3,
	})
	local bossWay = Ui.fit("", 19, {
		Name = "BossWay",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -1),
		Size = UDim2.new(1, -20, 0, wayTall),
		TextColor3 = Theme.light,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	local boss, bossBody = Ui.pressable({
		Name = "Boss",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(travelX, CEILING + 2),
		Size = UDim2.fromOffset(
			travelWide - 12,
			math.max(bossTall + wayTall + 4, if compact then View.touch - 8 else 0)
		),
		Visible = false,
		Parent = root,
	}, BossFight.join)
	Ui.frame({
		Name = "Plate",
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.new(1, 0, 0, bossTall + wayTall),
		BackgroundColor3 = Theme.ink,
		Parent = bossBody,
	}, {
		Ui.stroke(4) :: any,
		Ui.frame(
			{ Name = "Bar", Size = UDim2.new(1, 0, 0, bossTall), BackgroundColor3 = Theme.soil },
			{ bossFill :: any, bossName, bossLeft }
		),
		bossWay,
	})
	tick(function()
		local b = State.world.boss
		boss.Visible = b ~= nil
		if b then
			local share = b.hp / b.maxHp
			bossName.Text = b.name
			bossFill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
			local left = math.max(0, State.world.event.endsAt - Clock.now())
			bossLeft.Text = `{math.ceil(share * 100)}%  {Format.time(left)}`
			bossWay.Text = BossFight.line()
		end
	end)
	local mySlot = Facts.slotOf(State.world, localId)
	observe("world.plots", function()
		mySlot = Facts.slotOf(State.world, localId)
	end)
	---------------------------------------------------------------- a new player meets the interface piece by piece
	local lesson: Facts.Step? = Facts.tutorial(me(), State.world, mySlot)
	local mode: string? = nil -- what the player is busy with, from Bridge.mode
	local later: { { part: number, inst: GuiObject, slide: Vector2?, free: (() -> boolean)? } } = {}
	-- Keeps something out of sight until the tutorial gets to `part`; from 9 on see Facts.met.
	local function from(part: number, inst: GuiObject, slide: Vector2?, free: (() -> boolean)?)
		table.insert(later, { part = part, inst = inst, slide = slide, free = free })
	end
	-- The menus come for the last two cards, which tell of Help.
	local MENUS = 8.5
	local function stage(): number
		return if lesson then (if lesson.last then MENUS else lesson.part) else Facts.met(me())
	end
	local function reveal(first: boolean?)
		local part = stage()
		for _, item in later do
			local show = part >= item.part and (item.free == nil or item.free())
			if show and not item.inst.Visible and not first and item.slide and part >= item.part then
				Motion.arrive(item.inst, item.slide)
			end
			item.inst.Visible = show
		end
	end

	-- and in which colour: red to go for it, another where there is something else to do first
	local WAR: { [string]: string } = { attack = "berry", retreat = "bark", map = "dew" }
	local FIGHTS: { [string]: { string } } = {
		attack = { "Attack!" },
		retreat = { "Retreat" },
		soldiers = { "Get soldiers", "Build barracks" },
		hatching = { "Attack!", "Soldiers are hatching" },
		weak = { "Get more soldiers" },
		full = { "Land is full", "Give some up" },
		map = { "Army", "Open the map" },
	}
	tick(function()
		local slot = tonumber(mySlot or "")
		home = if slot then Territories.plotCFrame(slot).Position else home
		local p = March.plan(me(), State.world, localId, Clock.now(), home)
		plan = p
		local look = FIGHTS[p.act]
		fight.setText(look[1])
		fight.setTone(if p.act == "hatching" then "stone" else "dew")
		fight.setTint(WAR[p.act] or "leaf", p.act == "attack")
		fightLine.TextColor3 = if p.act == "attack" then Theme.light else Theme.textDim
		local kind = if p.act == "retreat" then Territories.byId[p.place :: string] else nil
		local land = if kind and kind.kind ~= "Home" then State.world.territories[kind.id] else nil
		local lost = land ~= nil -- they go on fighting there until they are called back, so it says how that goes
			and land.owner == nil
			and not (State.world.boss and p.place == March.BOSS_PLACE)
			and Facts.odds(me(), Territories.kinds[(kind :: any).kind], land.guards).level == "bad"
		fightLine.Text = look[2]
			or (
				if p.act == "weak" then `to beat {p.name}` elseif lost then `{p.name}: too strong` else p.name
			)
	end)

	tick(function()
		local home = if mySlot then State.world.territories["home_" .. mySlot] else nil
		local event = State.world.event
		local def = if event.id then Events.byId[event.id] else nil
		message.TextColor3 = Theme.white
		if home and home.owner and home.owner ~= localId then
			local slot = Facts.slotOf(State.world, home.owner)
			local who = if slot then State.world.plots[slot].name else "Someone"
			message.Text = `{who} occupies your mound! Send an army home`
			message.TextColor3 = Theme.bad
		elseif home and home.capturer and home.capturer ~= localId then
			if not Calm.guided then
				Bridge.sound:Fire("alarm") -- it holds itself back to one every few seconds
			end
			message.Text = "Your mound is under attack!"
			message.TextColor3 = Theme.bad
		elseif def and not State.world.boss then -- the boss has its bar, which says it all
			message.Text = `{def.name}: {def.desc}`
			message.TextColor3 = Theme.light
		else
			message.Text = "" -- hints are the tips' business, which say them once
		end
		-- on a dark ground of its own, only as long as its words: labels of buildings lie behind it
		local wide = TextFit.width(message.Text, messageSize) / TextFit.WIDE + 24
		message.BackgroundTransparency = if message.Text == "" then 1 else 0.15
		message.Size =
			UDim2.fromOffset(math.min(wide, messageWide), if upright and wide > messageWide then 52 else 30)
	end)

	---------------------------------------------------------------- the menus, at the left edge
	local wall = Ui.frame({
		Name = "Wall",
		Position = UDim2.fromOffset(EDGE, MENU_TOP),
		Size = UDim2.fromOffset(MENU.X + GAP, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = root,
	}, { Ui.grid(UDim2.fromOffset(MENU.X, MENU.Y), GAP) })
	local look = if compact then { picture = 42, letters = 19 } else { picture = 50, letters = 21 }
	local function menu(
		mark: string,
		text: string,
		order: number,
		onPress: () -> ()
	): (TextButton, HudParts.Badge, TextLabel)
		return HudParts.button(
			{ mark = mark, text = text, picture = look.picture, letters = look.letters, bare = true },
			{ LayoutOrder = order, Parent = wall },
			onPress
		)
	end
	local ranking = Ranking.mount(trove, if compact then BESIDE else CEILING)
	ranking.root.ZIndex = 3
	ranking.root.Parent = root
	-- twenty buttons at once would bury the first goal
	local LATER: { [string]: number } = {
		research = 9,
		index = 10,
		prestige = 10, -- what it is all for
		queens = 11,
		craft = 11,
		allies = 12,
		supercolony = 12,
	}
	local badges: { [string]: (string?) -> () } = {}
	local prestigeButton: GuiObject? = nil -- there as soon as it is near, whatever else is
	local questButton: GuiObject? = nil
	for i, m in
		{
			{ mark = "shop", text = "Shop", screen = "shop" },
			{ mark = "quests", text = "Quests", screen = "quests" },
			{ mark = "skills", text = "Skills", screen = "research" },
			{ mark = "prestige", text = "Prestige", screen = "prestige" },
		}
	do
		local button, badge, word = menu(m.mark, m.text, i, open(m.screen))
		badges[m.screen] = badge
		Guide.mark("menu:" .. m.screen, button)
		if LATER[m.screen] then
			from(LATER[m.screen], button)
		end
		if m.screen == "quests" then
			questButton = button
		elseif m.screen == "prestige" then
			Guide.mark("chip:prestige", button)
			prestigeButton = button
			-- how far the next one is, as a bar over its picture
			local face = button:FindFirstChild("Body") :: Frame
			local way = Ui.fit("", 17, {
				Name = "Way",
				Size = UDim2.fromScale(1, 1),
				TextColor3 = Theme.light,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 3,
			}, 2)
			local done = Ui.frame({ Name = "Done", BackgroundColor3 = Theme.good })
			local bar = Ui.frame({
				Name = "Bar",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, if compact then 6 else 9),
				Size = UDim2.fromOffset(look.picture + 14, 20),
				BackgroundColor3 = Theme.ink,
				ZIndex = 5,
				Parent = face,
			}, { done :: GuiObject, way })
			word.Name = "Title"
			local hopper = face:FindFirstChild("Mark") :: Frame
			local low = Ui.frame({ Name = "Low", Size = UDim2.fromScale(1, 1), Parent = hopper }) -- its picture, smaller under the bar
			local picture = hopper:FindFirstChild("Markprestige") :: Frame
			picture.Size, picture.Parent = UDim2.fromScale(1, 1), low
			tick(function()
				local ready = Prestige.ready(me())
				local share = Prestige.share(me())
				way.Text = if ready then "Ready!" else Facts.pct(share)
				bar.Visible = ready or share >= 0.01
				low.Size = if bar.Visible then UDim2.fromScale(0.4, 0.4) else UDim2.fromScale(1, 1)
				low.Position = if bar.Visible then UDim2.fromScale(0.3, 0.48) else UDim2.new()
				done.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
				done.BackgroundColor3 = if ready and os.clock() % 1 < 0.5 then Theme.clay else Theme.good
			end)
		end
	end
	local more: More.More
	local moreButton, moreBadge = menu("more", if compact then "More" else "Help & More", 9, function()
		more.toggle()
	end)
	moreButton.Name = "MoreButton"
	-- A phone has room for so many. Once Prestige is there, Quests moves behind "More", where the leaderboard is as well.
	local fits = 9
	if compact then
		local foot = if upright or View.jump == 0
			then View.height - GROUND - 8
			else View.height - View.thumbs / View.scale - 4
		fits = math.clamp(math.floor((foot - MENU_TOP) / (MENU.Y + GAP)), 4, 5)
	end
	local tucked = false
	tick(function()
		local prestige, quests = prestigeButton :: GuiObject, questButton :: GuiObject
		prestige.Visible = stage() >= 10 or stage() >= 9 and Prestige.near(me())
		local rows = 3 + (if stage() >= LATER.research then 1 else 0) + (if prestige.Visible then 1 else 0)
		tucked = rows > fits
		quests.Visible = not tucked
	end)
	Guide.mark("menu:more", moreButton)
	local starterLive = Store.live("starter_pack") ~= nil
	local function starterLeft(): number
		return if starterLive and not me().claims.starter_pack
			then me().createdAt + Shop.STARTER_PACK_WINDOW - Clock.now()
			else 0
	end
	local boosting = Store.live("boost_sugar_15") ~= nil
	local items: { More.Item } = {}
	if compact then
		table.insert(items, {
			mark = "quests",
			text = "Quests",
			screen = "quests",
			free = function()
				return tucked and stage() >= MENUS
			end,
			press = open("quests"),
		})
		table.insert(items, { -- the player's place among the colonies; it opens the board
			mark = "trophy",
			text = "Rank",
			screen = "rank",
			guide = "ranking",
			free = function()
				return stage() >= 9
			end,
			say = function()
				local rank = Ranking.place(me(), State.world, localId)
				return if rank then `Rank #{rank}` else "Rank"
			end,
			press = ranking.toggle,
		})
	end
	for _, m in
		{
			{ mark = "crown", text = "Queens", screen = "queens" },
			{ mark = "book", text = "Index", screen = "index" },
			{ mark = "craft", text = "Craft", screen = "craft" },
			{ mark = "allies", text = "Allies", screen = "allies" },
			{ mark = "clan", text = "Clan", screen = "supercolony" },
			{ mark = "calendar", text = "Daily", screen = "daily" },
			{ mark = "chest", text = "Offers", screen = "premium" },
			{ mark = "settings", text = "Settings", screen = "settings" },
			{ mark = "help", text = "Help", screen = "help" },
			-- only the owner of the game has this one; the server checks every wish again
			{ mark = "lock", text = "Owner", screen = "admin" },
		}
	do
		table.insert(items, {
			mark = m.mark,
			text = m.text,
			screen = m.screen :: string,
			free = function()
				return if m.screen == "admin"
					then me().derived.admin == true
					elseif m.screen == "premium" then stage() >= 10 and (boosting or starterLeft() > 0)
					else stage() >= (LATER[m.screen] or MENUS)
			end,
			press = if m.screen == "help"
				then open("settings", "help")
				else open(m.screen, if m.screen == "premium" then "deals" else nil),
		})
	end

	---------------------------------------------------------------- the colony in numbers, and what works by itself
	-- the part of the tutorial in which each number first matters
	local COUNTS = { -- each in a colour of its own, wherever it is told
		{ text = "Workers", part = 2, mark = "worker", color = Color3.fromRGB(242, 156, 86) },
		{ text = "Soldiers", part = 6, mark = "soldier", color = Color3.fromRGB(160, 200, 106) },
		{ text = "Diggers", part = 8, mark = "shovel", color = Color3.fromRGB(244, 214, 112) },
		{ text = "Conquered", part = 7, mark = "army", color = Color3.fromRGB(240, 112, 90) },
	}
	local function aboutWorkers()
		local _, short, words = Facts.workforce(me())
		Bridge.did:Fire("workers")
		Bridge.toast:Fire(if short then "bad" else "info", words)
	end
	-- One line for each: on a card at the bottom left, or in the panel behind "More".
	local function counts(parent: Instance, wide: number, high: number): () -> ()
		local labels: { TextLabel } = {}
		local alarm: Frame
		for i, c in COUNTS do
			local value = Ui.fit("", 20, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -4, 0, 0),
				Size = UDim2.new(1, -122, 1, 0),
				TextColor3 = c.color,
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 2,
			})
			local name = Ui.label(c.text, 20, {
				Position = UDim2.fromOffset(26, 0),
				Size = UDim2.new(0, 92, 1, 0),
				TextColor3 = c.color,
			})
			local sign = Marks.at(c.mark, 19, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
			}, { c.color, Theme.ink, Theme.light })
			local props = {
				Name = c.text,
				LayoutOrder = i,
				Size = UDim2.fromOffset(wide, high),
				Parent = parent,
			}
			if i == 1 and not compact then -- a phone has a slab for that, see below
				local button, body = Ui.pressable(props, aboutWorkers)
				button.Name = "WorkersInfo"
				name.Parent, value.Parent, sign.Parent = body, body, body
				alarm = HudParts.alarm(body, 120)
			else
				local row = Ui.frame(props, { name :: GuiObject, value, sign })
				if i == 1 then
					alarm = HudParts.alarm(row, 120)
				end
			end
			labels[i] = value
		end
		return function()
			local derived = me().derived
			local text, short = Facts.workforce(me())
			labels[1].Text = text:gsub("^Workers: ", "")
			labels[1].TextColor3 = if short then Theme.light else COUNTS[1].color
			alarm.Visible = short
			labels[2].Text = `{derived.soldiers}/{derived.soldierCap}`
			labels[3].Text = Facts.diggers(derived):gsub("^Diggers: ", "")
			labels[4].Text = `{derived.conquered}/{derived.conquerCap}`
			for i, c in COUNTS do
				(
					(
						if i == 1 and not compact then (labels[i].Parent :: any).Parent else labels[i].Parent
					) :: GuiObject
				).Visible = stage()
					>= c.part
			end
		end
	end
	local function buyLand()
		Bridge.open:Fire(nil)
		Bridge.buyLand:Fire()
	end
	-- Three, on top of each other at the right edge; a little light on the two that work by themselves.
	local HELPER = if compact then Vector2.new(102, View.touch) else Vector2.new(150, 46)
	local function helpers(parent: Instance): () -> ()
		local function slab(
			order: number,
			text: string,
			mark: string,
			onPress: () -> (),
			lamp: boolean
		): (TextButton, Frame?)
			local light = if lamp
				then Ui.frame({
					Name = "Lamp",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -5, 0, 5),
					Size = UDim2.fromOffset(9, 9),
					BackgroundColor3 = Theme.good,
					ZIndex = 5,
				})
				else nil
			local name = text:gsub(" ", "")
			if compact then
				local button = HudParts.button(
					{ mark = mark, text = text, picture = 42, letters = 19, bare = true },
					{
						Name = name,
						LayoutOrder = order,
						Size = UDim2.fromOffset(HELPER.X, HELPER.Y),
						Parent = parent,
					},
					onPress
				)
				if light then
					light.Position = UDim2.new(0.5, 24, 0, 9)
					light.Parent = button:FindFirstChild("Body")
				end
				return button, light
			end
			local button = Ui.button(text, "dew", {
				Name = name,
				LayoutOrder = order,
				Size = UDim2.fromOffset(HELPER.X, HELPER.Y),
				TextSize = 21,
				Parent = parent,
			}, onPress, Marks.at(mark, 26, nil, Marks.held(mark)))
			button.setTint(Marks.tone(mark))
			if light then
				light.Parent = button.face
			end
			return button.root, light
		end
		local land = slab(1, "More Land", "land", buyLand, false)
		Guide.mark("land", land)
		local sell, sellLamp = slab(2, "Auto Sell", "sugar", open("sell", "auto"), true)
		local collect, collectLamp = slab(3, "Auto Collect", "collect", function()
			if me().passes.auto_collect then
				Bridge.toast:Fire("good", "Auto Collect is emptying your foragers")
			else
				Bridge.open:Fire("shop", { pass = "auto_collect" })
			end
		end, true)
		return function()
			local data = me()
			local selling = data.passes.auto_sell == true and (tonumber(data.settings.autoSellAt) or 0) > 0
			local light = sellLamp :: Frame
			light.Visible = selling
			local other = collectLamp :: Frame
			other.Visible = data.passes.auto_collect == true
			land.Visible = stage() >= 10
			sell.Visible, collect.Visible = stage() >= 11, stage() >= 11
		end
	end
	local function invite()
		local player = Players.LocalPlayer :: Player
		local ok = pcall(function()
			SocialService:PromptGameInvite(player)
		end)
		if not ok then
			Bridge.toast:Fire("bad", "Invites aren't available right now")
		end
	end
	-- The last line under the numbers of a computer: what playing with friends brings, and the way to ask one.
	local function friendRow(parent: Instance, wide: number, high: number)
		local tint = Color3.fromRGB(140, 200, 226)
		local row, body = Ui.pressable({
			Name = "FriendBoost",
			LayoutOrder = 9,
			Size = UDim2.fromOffset(wide, high),
			Parent = parent,
		}, invite)
		row.Name = "FriendBoost"
		Marks.at("allies", 19, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Parent = body,
		}, { tint, Theme.ink, Theme.light })
		Ui.label("Friends", 20, {
			Position = UDim2.fromOffset(26, 0),
			Size = UDim2.new(0, 92, 1, 0),
			TextColor3 = tint,
			Parent = body,
		})
		local value = Ui.fit("", 20, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -28, 0, 0),
			Size = UDim2.new(1, -146, 1, 0),
			TextColor3 = tint,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = body,
		})
		Marks.at("plus", 17, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -4, 0.5, 0),
			Parent = body,
		}, { Theme.amber })
		observe("me.derived.friendBoost", function(share: number?)
			value.Text = `+{math.round((share or 0) * 100)}%`
		end)
		tick(function()
			row.Visible = Facts.met(me()) >= Facts.WHOLE
		end)
	end
	-- The whole line can be tapped, so the plus itself stays small.
	local function friendLine(parent: Instance)
		local row, body = Ui.pressable({
			Name = "FriendBoost",
			Size = UDim2.fromOffset(if compact then 180 else 250, if compact then View.touch else 40),
			LayoutOrder = 9,
			Parent = parent,
		}, invite)
		row.Name = "FriendBoost"
		Ui.list("x", 9).Parent = body
		Marks.at("allies", 24, { LayoutOrder = 0, Parent = body }, Marks.lit("allies"))
		Ui.label(
			`{if compact then "Friends" else "Friend Boost"}: +{math.round(
				(me().derived.friendBoost or 0) * 100
			)}%`,
			21,
			{
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromScale(0, 1),
				TextColor3 = Theme.light,
				TextTruncate = Enum.TextTruncate.None,
				LayoutOrder = 1,
				Parent = body,
			}
		)
		Marks.at("plus", 18, { LayoutOrder = 2, Parent = body }, { Theme.amber })
	end

	local COLUMNS = if upright then 5 elseif compact then 6 else 4
	local cell =
		Vector2.new(if upright then 96 elseif compact then 98 else 88, if compact then View.touch + 2 else 84)
	local inside: { () -> () } = {} -- keeps what is in the open panel up to date
	more = More.mount(
		trove,
		root,
		moreButton,
		{
			corner = Vector2.new(BESIDE_MENU + (if compact then 10 else 18), MENU_TOP + 8),
			columns = COLUMNS,
			cell = cell,
			look = if compact then { picture = 42, letters = 20 } else { picture = 46, letters = 20 },
		},
		items,
		function()
			moreBadge(more.total())
		end,
		function(panel)
			table.clear(inside)
			local wide = COLUMNS * cell.X
			if compact then
				local numbers = Ui.frame({
					Name = "Counts",
					LayoutOrder = 2,
					Size = UDim2.fromOffset(wide, 34),
					Parent = panel,
				}, { Ui.list("x", 22) })
				local grid = Instance.new("UIGridLayout")
				grid.CellSize = UDim2.fromOffset((wide - 30) / 2, 30)
				grid.CellPadding = UDim2.fromOffset(30, 0)
				grid.SortOrder = Enum.SortOrder.LayoutOrder
				Ui.clear(numbers);
				(numbers:FindFirstChildOfClass("UIListLayout") :: Instance):Destroy()
				numbers.Size = UDim2.fromOffset(wide, 60)
				grid.Parent = numbers
				table.insert(inside, counts(numbers, (wide - 30) / 2, 30))
			end
			local row = Ui.frame({
				LayoutOrder = 3,
				Size = UDim2.fromOffset(wide, if compact then View.touch else 40),
				Parent = panel,
			}, { Ui.list("x", 8) })
			if compact and Facts.met(me()) >= Facts.WHOLE then -- a computer has it under the numbers
				friendLine(row)
			else
				row:Destroy()
			end
			for _, fn in inside do
				fn()
			end
		end
	)
	tick(function()
		moreBadge(more.total())
		if more.panel() then
			for _, fn in inside do
				fn()
			end
		end
	end)
	for _, item in items do
		local own = badges[item.screen] -- of the button it also has in the column
		badges[item.screen] = function(value)
			if own then
				own(value)
			end
			more.badge(item.screen, value)
		end
	end
	local shopBadge, researchBadge, questBadge = badges.shop, badges.research, badges.quests
	trove:add(SupercolonyInvites.badge(badges.supercolony))
	local queenBadge, craftBadge, allyBadge = badges.queens, badges.craft, badges.allies
	allyBadge(nil)

	-- A delivery: the badge stays until the shop is opened, and the Buy button rings once like a little bell.
	local buyBody = buy.face.Parent :: Frame
	local ring = Motion.spring(buy.root, 0, 4, 0.12, function(value)
		buyBody.Rotation = value
	end)
	local opened: string? = nil
	local delivery = me().shop.restockAt
	seenRestock = seenRestock or delivery
	observe("me.shop", function(shop: any)
		local fresh = shop.restockAt > delivery
		delivery = shop.restockAt
		if opened == "shop" and Motion.menu then
			seenRestock = delivery -- they are looking at it
		elseif fresh and not lesson and os.clock() - joined > SETTLED then
			ring.kick(140)
			Bridge.sound:Fire("restock")
		end
		shopBadge(if delivery ~= seenRestock then "!" else nil)
	end)
	trove:add(Bridge.open:Connect(function(name: string?)
		opened = name
		if name == "shop" then
			seenRestock = me().shop.restockAt
			shopBadge(nil)
		elseif name == "allies" then
			allyBadge(nil)
		end
	end))
	tick(function()
		local ready = Facts.researchReady(me())
		researchBadge(if ready > 0 then tostring(ready) else nil)
		local quests = Facts.claims(me())
		questBadge(if quests > 0 then tostring(quests) else nil)
		local done = 0
		for _, job in me().crafting do
			if Clock.now() >= job.doneAt then
				done += 1
			end
		end
		craftBadge(if done > 0 then tostring(done) else nil)
	end)
	observe("me.queens", function(queens: any)
		queenBadge(
			if queens.pending or not queens.freeRollUsed and me().research.done.royal_court then "!" else nil
		)
	end)

	---------------------------------------------------------------- what runs out, under the wallet
	local chipHit = if compact then View.touch else 44 -- the slab stays slim, the area to tap does not
	local CHIP, NOTE = 38, 104
	-- On its side a phone has these between the menus and the line with the goal or the boss: never over that. Where there
	-- is only room for one, on a small computer, they stand one under the other.
	local between = if compact and not upright then travelX - travelWide / 2 + 6 - CHIPS.X else math.huge
	local stacked = between < 2 * 94
	if not stacked then
		NOTE = math.min(NOTE, math.floor(between / 2) - 2)
	elseif View.jump == 0 then
		chipHit = 40 -- a mouse needs no more
	end
	local chipList = Ui.list("x", if compact then 2 else 8) :: UIListLayout
	local chips = Ui.frame({
		Name = "Chips",
		Position = UDim2.fromOffset(CHIPS.X, CHIPS.Y),
		Size = UDim2.fromOffset(420, chipHit),
		Parent = root,
	}, { chipList })
	local function chip(
		order: number,
		mark: string,
		onPress: () -> (),
		color: Color3?
	): (TextButton, TextLabel)
		local button, label
		if compact then
			button, label = HudParts.note(mark, NOTE, chipHit, onPress, color)
		else
			button, label = HudParts.chip(mark, CHIP, chipHit, onPress, color)
		end
		button.LayoutOrder = order
		button.Parent = chips
		return button, label
	end
	-- A phone has the numbers behind "More", so it says here when hands are missing, and while a lesson is about them.
	local handsChip: TextButton? = nil
	if compact then
		local button, label = chip(-1, "worker", aboutWorkers, COUNTS[1].color)
		local alarm = HudParts.alarm(button:FindFirstChild("Plate", true) :: GuiObject, 32)
		button.Name = "WorkersInfo"
		Guide.mark("count:workers", button, button:FindFirstChild("Plate", true) :: GuiObject)
		handsChip = button
		tick(function()
			local _, short = Facts.workforce(me())
			local have, wanted = me().derived.workers, me().derived.jobs
			label.Text = if short
				then `{Format.short(wanted - have)} needed`
				else `{Format.short(have - wanted)} free`
			label.TextColor3 = if short then Theme.light else COUNTS[1].color
			alarm.Visible = short
			local learning = Guide.about == "count:workers" and mode == nil
			button.Visible = learning or short and lesson == nil and stage() >= 9
		end)
	end
	local eventLabel: TextLabel
	local eventChip, eventText = chip(1, "event", function()
		local event = State.world.event
		local def = if event.id then Events.byId[event.id] else nil
		Bridge.toast:Fire(
			"info",
			if def then `{def.name}: {def.desc}` else "The weather may change when this runs out"
		)
	end)
	eventLabel = eventText
	local nightChip, nightLabel = chip(2, "night", lead("nightMarket"))
	Guide.mark("night", nightChip)
	-- New-player protection: only there while it lasts
	local shieldChip: { button: TextButton, label: TextLabel }? = nil
	local gamesChip: { button: TextButton, label: TextLabel }? = nil -- only there while one of the Ant Games is ready
	local spellChip: { button: TextButton, label: TextLabel }? = nil -- only when a queen's spell is ready, or nearly
	local boostChips: { [string]: { button: TextButton, label: TextLabel } } = {}
	local function aboutProtection()
		Bridge.ask:Fire({
			title = "You're protected",
			icon = "shield",
			text = "Players can't attack you, your base or the camp and garrison in front of it. It only counts down while you play.",
			yes = "Give it up",
			tone = "bark",
			onYes = function()
				Bridge.ask:Fire({
					title = "Are you sure?",
					icon = "shield",
					text = "Other players can attack you at once, and you can't get it back.",
					yes = "Give it up",
					tone = "berry",
					onYes = function()
						Actions.send(nil, nil, "EndProtection")
					end,
				})
			end,
		})
	end
	tick(function()
		local aside = if lesson and lesson.part < 9 and CHIPS.Y > CEILING then 262 else 0 -- the way out of the tutorial is in the corner
		local chat = Chat.bottom()
		if chat and not compact then -- under Roblox's chat, beside the menus there
			local x = if wall.Visible then BESIDE_MENU + MENU.X + GAP + 8 else CHIPS.X + aside
			chips.Position = UDim2.fromOffset(x, math.max(CHIPS.Y, chat + 10))
		else
			chips.Position = UDim2.fromOffset(CHIPS.X + aside, math.max(CHIPS.Y, (chat or 0) + 8))
		end
		local down = stacked or chat and not compact
		chipList.FillDirection = if down then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
		chipList.VerticalAlignment = if down
			then Enum.VerticalAlignment.Top
			else Enum.VerticalAlignment.Center
		if stage() < 9 then
			eventChip.Visible, nightChip.Visible = false, false
			return
		end
		for i, boost in Shop.boosts do
			local endsAt = me().boosts[boost.key]
			local c = boostChips[boost.key]
			if not c then
				if not endsAt then
					continue -- not even built before the first one
				end
				local button, label = chip(3 + i, Marks.of(boost.icon) or "run", open("premium", "boosts"))
				label.TextColor3 = Theme.amber
				c = { button = button, label = label }
				boostChips[boost.key] = c
			end
			c.button.Visible = endsAt ~= nil
			local left = Format.time(math.max(0, (endsAt or 0) - Clock.now()))
			c.label.Text = if compact then `2x {left}` else `{boost.name} {left}`
		end
		local event = State.world.event
		eventLabel.Text = Format.time((if event.id then event.endsAt else event.nextAt) - Clock.now())
		eventLabel.TextColor3 = if event.id then Theme.amber else Theme.light
		local night = State.world.nightMarket
		local known = stage() >= 11 -- weather and night can wait
		nightChip.Visible = night.open and known
		nightLabel.Text = Format.time(night.changesAt - Clock.now())
		local games = if Facts.met(me()) >= 10 then (GamesNotice.ready()) else 0
		if games > 0 and not gamesChip then
			local button, label = chip(3, "games", function()
				GamesNotice.travel()
			end)
			button.Name = "Games"
			gamesChip = { button = button, label = label }
		elseif gamesChip and games == 0 then
			gamesChip.button:Destroy()
			gamesChip = nil
		end
		if gamesChip then
			gamesChip.label.Text = `{games} ready`
		end
		local rest = me().spells.readyAt - Clock.now()
		local spell = Facts.met(me()) >= 10 and me().queens.equipped[1] ~= nil and rest < Spells.SOON
		if spell and not spellChip then
			local button, label = chip(2, "crown", open("colony", "spells"))
			button.Name = "Spell"
			spellChip = { button = button, label = label }
		elseif spellChip and not spell then
			spellChip.button:Destroy()
			spellChip = nil
		end
		if spellChip then
			spellChip.label.Text = if rest > 0 then Format.time(math.ceil(rest)) else "Spell!"
		end
		local safe = me().derived.protectedUntil
		if safe and not shieldChip then
			local button, label = chip(0, "shield", aboutProtection)
			button.Name = "Protection"
			shieldChip = { button = button, label = label }
		elseif shieldChip and not safe then
			shieldChip.button:Destroy()
			shieldChip = nil
		end
		if shieldChip then
			shieldChip.label.Text = Protection.left(safe or 0, Clock.now())
		end
		-- Only so many at once, what matters most first: the rest stands in the window it belongs to.
		-- the time a boss stays is on its bar
		eventChip.Visible = known and (event.id ~= nil or not compact) and State.world.boss == nil
		local room = if not compact then 3 elseif carded() then 1 else 2
		if handsChip and handsChip.Visible then
			room -= 1
		end
		local function claim(button: TextButton?)
			if button and button.Visible then
				button.Visible = room > 0
				room -= 1
			end
		end
		for _, c in { gamesChip, spellChip, shieldChip } :: { any } do
			c.button.Visible = true
		end
		if compact and spellChip and rest > 0 then
			spellChip.button.Visible = false -- once it is ready
		end
		if Walkthroughs.current(me()) == Walkthroughs.byId.night then
			claim(nightChip) -- the lesson points at it
		else
			claim(if shieldChip then shieldChip.button else nil)
			claim(if event.id then eventChip else nil)
			for _, boost in Shop.boosts do
				local c = boostChips[boost.key]
				claim(if c then c.button else nil)
			end
			claim(if spellChip then spellChip.button else nil)
			claim(if gamesChip then gamesChip.button else nil)
			claim(nightChip)
			claim(if event.id then nil else eventChip)
		end
	end)

	-- Roblox's chat opens over the corner at the top left. While it does, the wallet stands in the bar over it, right of
	-- Roblox's buttons, and the menus under it in two columns, down to the goods.
	local wallFit = Instance.new("UIScale")
	wallFit.Parent = wall
	local dodged: number? = nil
	tick(function()
		Chat.look(Motion.menu or more.panel() ~= nil)
		local chat = Chat.bottom()
		local wide, tall = purse.Size.X.Offset, purse.Size.Y.Offset
		if compact then
			-- At the other end of the row, or upright of the row over the three places, so the chat does not reach it. There
			-- is no room for the menus under the chat, so they leave (makeRoom).
			local END = 22 -- so much a thumb needs right of the last +
			local from = if upright then start else travelX + travelWide / 2 + 10
			local size = math.min(1, (View.width - END - from) / wide)
			slim.Scale = size
			purse.Position = UDim2.fromOffset(View.width - END - wide * size, (View.top - tall * size) / 2)
			return
		end
		local floor = View.height + goods.root.Position.Y.Offset - Goods.TALL - 16 -- ants walk on the goods
		local high = if chat then View.top else CEILING
		local size = math.min(1, (travelX - travelWide / 2 - 10 - start) / wide, high / tall)
		slim.Scale = size
		purse.Position = UDim2.fromOffset(start, (high - tall * size) / 2)
		local now = if chat then chat * 4096 + floor else nil
		if now == dodged then
			return
		end
		dodged = now
		local columns, count = if chat then 2 else 1, 0
		for _, button in wall:GetChildren() do
			count += if button:IsA("GuiObject") then 1 else 0
		end
		local need = math.ceil(count / columns) * (MENU.Y + GAP)
		wallFit.Scale = if chat then math.clamp((floor - chat - 10) / need, 0.6, 1) else 1
		wall.Size = UDim2.fromOffset((MENU.X + GAP) * columns, 0)
		wall.Position = UDim2.fromOffset(MARGIN - 4, if chat then chat + 10 else MENU_TOP)
	end)

	---------------------------------------------------------------- gifts, at the right under the goods
	local GIFT = Vector2.new(if compact then HELPER.X else 84, if compact then View.touch else 80)
	local giftLook = if compact then { picture = 42, letters = 19 } else { picture = 46, letters = 20 }
	local gifts = Ui.frame({
		Name = "Gifts",
		AnchorPoint = Vector2.new(1, 0),
		Position = if compact then UDim2.new(1, -EDGE, 0, BESIDE) else UDim2.new(1, -Ranking.WIDE - 16, 0, 6),
		Size = if compact then UDim2.fromOffset(GIFT.X, GIFT.Y) else UDim2.fromOffset(GIFT.X, GIFT.Y * 2 + 8),
		Parent = root,
	}, {
		Ui.list(if compact then "x" else "y", 8, { HorizontalAlignment = Enum.HorizontalAlignment.Right }),
	})
	local function gift(
		order: number,
		mark: string,
		text: string,
		onPress: () -> (),
		bright: boolean?
	): TextButton
		local button = HudParts.button({
			mark = mark,
			text = text,
			picture = giftLook.picture,
			letters = giftLook.letters,
			rattles = true,
			bare = true,
			bright = bright,
		}, {
			LayoutOrder = order,
			Size = UDim2.fromOffset(GIFT.X, GIFT.Y),
			Parent = gifts,
		}, onPress)
		Motion.glint((button:FindFirstChild("Body") :: Frame):FindFirstChild("Plate") :: Frame, 4, 0.16)
		return button
	end
	local welcome = gift(4, "gift", "Claim!", function()
		Actions.send(nil, function(got: any)
			Bridge.gift:Fire(got)
		end, "ClaimWelcome")
	end)
	local daily = gift(3, "calendar", "Daily", open("daily"))
	-- One for the minutes played today: counts down, then turns bright, and a press opens it on the spot.
	local asked: number? = nil -- until the state says it is open, a second press asks for nothing
	local wrapped = gift(5, "gift", "Claim!", function()
		local index = PlayGifts.next(me())
		if index and index ~= asked and PlayGifts.ready(me(), index) then
			asked = index
			task.delay(2, function()
				asked = nil
			end)
			Actions.send(nil, function(got: any)
				Bridge.playGift:Fire(got.index, got.haul)
			end, "ClaimPlayGift", index)
		end
	end, true)
	wrapped.Name = "PlayGift"
	local bounce = Instance.new("UIScale")
	bounce.Parent = wrapped:FindFirstChild("Mark", true)
	Motion.pulse(bounce, 0.16)
	local ticking, _, timeLeft = HudParts.button({
		mark = "gift",
		text = "",
		picture = giftLook.picture,
		letters = giftLook.letters,
		bare = true,
	}, {
		Name = "NextGift",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(GIFT.X, GIFT.Y),
		Parent = gifts,
	}, open("gifts"))
	local unwrapped: number? = nil -- how many could be opened at the last look
	tick(function() -- a sound and a word when one is ready
		local n = 0
		for index in PlayGifts.list do
			n += if PlayGifts.ready(me(), index) then 1 else 0
		end
		if unwrapped and n > unwrapped then
			Bridge.sound:Fire("giftready")
			Bridge.toast:Fire("reward", "Your play gift is ready! Take it.")
		end
		unwrapped = n
	end)
	local starter = gift(1, "chest", "Starter", open("premium", "deals"))
	starter.Name = "Starter Pack!"
	local boosts = if boosting then gift(0, "run", "Boosts", open("premium", "boosts")) else nil
	-- What is free first, and only so many at once: the rest waits behind "More". None beside a card or the boss.
	tick(function()
		local ready = Daily.ready(me(), Clock.now()) and Facts.met(me()) >= 10
		badges.daily(if ready then "!" else nil)
		local room = if not compact then 2 elseif boss.Visible or carded() then 0 else 1
		local function show(button: GuiObject?, wanted: boolean)
			if button then
				button.Visible = wanted and room > 0
				room -= if wanted then 1 else 0
			end
		end
		show(welcome, not me().claims.welcome)
		local following = PlayGifts.next(me())
		local waits = following ~= nil and PlayGifts.ready(me(), following)
		show(wrapped, waits)
		show(daily, ready)
		show(ticking, following ~= nil and not waits)
		if following and not waits then
			timeLeft.Text = Format.time(GiftClock.left(following))
		end
		show(starter, starterLeft() > 0)
		show(boosts, true)
	end)

	---------------------------------------------------------------- the cards at the bottom and at the right edge
	local lastItems = 0 -- the buildings there is room for
	local numbers: Frame? = nil
	local fitCounts: (() -> ())? = nil
	if not compact then
		local board = Ui.frame({
			Name = "Counts",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, MARGIN - 4, 1, -6),
			Size = UDim2.fromOffset(262, 0),
			ZIndex = 2,
			Parent = root,
		})
		HudParts.panel(board, Theme.soil)
		local column = Ui.frame({
			Position = UDim2.fromOffset(14, 12),
			Size = UDim2.new(1, -26, 1, -24),
			ZIndex = 2,
			Parent = board,
		}, { Ui.list("y", 0) })
		numbers = board
		local count = counts(column, 236, 25)
		friendRow(column, 236, 27)
		local trail: Frame? = nil
		local function fit() -- as high as what it holds
			count()
			local rows = 0
			for _, child in column:GetChildren() do
				rows += if child:IsA("GuiObject") and (child :: GuiObject).Visible then 1 else 0
			end
			local high = if rows > 0 then rows * 25 + 30 else 0
			board.Size = UDim2.fromOffset(262, high)
			goods.root.Position = UDim2.new(0, MARGIN - 4, 1, -6 - high)
			if trail then -- the ants walk on whichever is on top
				trail.Position = UDim2.fromOffset(0, if goods.root.Visible then -Goods.TALL else 0)
			end
			for _, child in board:GetChildren() do
				(child :: GuiObject).Visible = rows > 0
			end
		end
		tick(fit)
		fitCounts = fit
		Guide.mark("count:workers", column:FindFirstChild("WorkersInfo") :: GuiObject)
		-- ants on their way over it, one with a leaf
		local ants = Ui.frame({ Name = "Ants", Size = UDim2.fromScale(1, 1), ZIndex = -1, Parent = board })
		trail = ants
		Earth.march(ants, 16, 246, 0, { 11, 11, 15 })
	end
	local works = Ui.frame({
		Name = "Helpers",
		AnchorPoint = Vector2.new(1, if compact then 0 else 1),
		Position = if compact then UDim2.new(1, -EDGE, 0, BESIDE) else UDim2.new(1, -MARGIN, 1, -GROUND - 14),
		Size = UDim2.fromOffset(HELPER.X, HELPER.Y * 3 + 20),
		Parent = root,
	}, {
		Ui.list("y", if compact then GAP else 10, {
			VerticalAlignment = if compact then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Bottom,
		}),
	})
	tick(helpers(works))
	if compact then
		local most = math.floor((View.height - View.jump - BESIDE) / (HELPER.Y + GAP))
		tick(function() -- the gift is the last of that column, or beside it where the jump button begins
			local rows = 0
			for _, child in works:GetChildren() do
				rows += if works.Visible
						and child:IsA("GuiObject")
						and (child :: GuiObject).Visible
					then 1
					else 0
			end
			gifts.Position = if rows < most
				then UDim2.new(1, -EDGE, 0, BESIDE + rows * (HELPER.Y + GAP))
				else UDim2.new(1, -EDGE - HELPER.X, 0, BESIDE)
		end)
	end

	local TOOL = if compact then 76 else 90
	local ITEM = if compact then 80 else 100
	local hotbar = Ui.frame({
		Name = "Hotbar",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -LOW),
		Size = UDim2.fromOffset(400, BAR),
		ZIndex = 2,
		Parent = root,
	}, { Ui.list("x", 5, { VerticalAlignment = Enum.VerticalAlignment.Center }) })
	local function key(index: number, parent: Instance)
		if UserInputService.KeyboardEnabled then
			-- like the key itself: light, with a dark foot, on the corner of the card
			Ui.frame({
				Name = "Key",
				Position = UDim2.fromOffset(-1, -3),
				Size = UDim2.fromOffset(28, 30),
				BackgroundColor3 = Theme.ink,
				ZIndex = 7,
				Parent = parent,
			}, {
				Ui.frame({
					Position = UDim2.fromOffset(3, 3),
					Size = UDim2.fromOffset(22, 21),
					BackgroundColor3 = Theme.light,
				}, {
					Ui.label(tostring(index), 22, {
						Size = UDim2.fromScale(1, 1),
						TextColor3 = Theme.ink,
						TextXAlignment = Enum.TextXAlignment.Center,
						TextTruncate = Enum.TextTruncate.None,
					}),
				}),
			})
		end
	end
	local function tool(index: number, mark: string, text: string, onPress: () -> ()): TextButton
		local button = HudParts.button({
			mark = mark,
			text = text,
			picture = if compact then 46 else 48,
			letters = if compact then 19 else 21,
			card = not compact,
			bare = compact,
		}, { LayoutOrder = index, Size = UDim2.new(0, TOOL, 1, 0), Parent = hotbar }, onPress)
		key(index, button:FindFirstChild("Body") :: Frame)
		return button
	end
	local stash = tool(1, "stash", "Stash", open("inventory"))
	local mandibles = tool(2, "move", "Move", function()
		Bridge.open:Fire(nil)
		Bridge.hammer:Fire(true)
	end)
	local swarm = tool(3, "army", "Army", function()
		Bridge.open:Fire("colony", Guide.wanted("colony") or "map") -- a lesson has a place in mind
	end)
	Guide.mark("menu:stash", stash)
	Guide.mark("menu:swarm", swarm)

	-- A building in the light of its rarity over a line in the same colour, how many there are, its name and its kind.
	local function itemSlot(
		index: number,
		def: Types.BuildingDef,
		count: number,
		onPress: () -> ()
	): TextButton
		local button, body = Ui.pressable({
			Name = def.name,
			LayoutOrder = index,
			Size = UDim2.new(0, ITEM, 1, 0),
			Parent = hotbar,
		}, onPress)
		if compact then -- the model in the light of its rarity and the name under it, as light as the tools beside it
			local DEEP = 44
			Ui.slab(Theme.ink, 4, {
				Name = "Rim",
				Position = UDim2.fromOffset(6, 4),
				Size = UDim2.new(1, -12, 0, DEEP),
				Parent = body,
			})
			Art.den(Cards.tint(def.rarity), ITEM - 18, DEEP - 6, 9, {
				Position = UDim2.fromOffset(9, 7),
				ZIndex = 2,
				Parent = body,
			})
			Model3D.building(def.id, colonyColor(), {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, -6, 0, DEEP),
				Size = UDim2.fromOffset(DEEP, DEEP - 2),
				ZIndex = 4,
				Parent = body,
			})
			Ui.label(`x{count}`, 19, {
				Name = "Count",
				Position = UDim2.fromOffset(0, DEEP - 21),
				Size = UDim2.new(1, -9, 0, 22),
				TextColor3 = Theme.amber,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextTruncate = Enum.TextTruncate.None,
				ZIndex = 5,
				Parent = body,
			}, 3)
			local name = def.name
			if TextFit.width(name, math.max(18, View.least)) / TextFit.WIDE > ITEM then
				name = name:match("^%S+") or name
			end
			Ui.fit(name, 19, {
				Name = "Title",
				Position = UDim2.fromOffset(0, DEEP + 7),
				Size = UDim2.new(1, 0, 0, 23),
				TextColor3 = Theme.light,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 5,
				Parent = body,
			}, 3)
			key(index, body)
			return button
		end
		local high = BAR
		local kind = Kinds.tag(def, ITEM - 10, { ZIndex = 5 }, true)
		local band = kind.Size.Y.Offset
		local room = high - band - 22 - 16
		HudParts.card(body, Theme.paperEdge)
		Art.den(Cards.tint(def.rarity), ITEM - 10, room, 9, {
			Position = UDim2.fromOffset(5, 5),
			ZIndex = 2,
			Parent = body,
		})
		Model3D.building(def.id, colonyColor(), {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 0, room + 3),
			Size = UDim2.fromOffset(room + 8, room + 4),
			ZIndex = 4,
			Parent = body,
		})
		local words = `x{count}`
		local wide = 14 + #words * 9
		Ui.frame({
			Name = "Count",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -3, 0, room + 6),
			Size = UDim2.fromOffset(wide, 22),
			BackgroundColor3 = Theme.ink,
			ZIndex = 5,
			Parent = body,
		}, {
			Ui.label(words, 18, {
				Size = UDim2.fromScale(1, 1),
				TextColor3 = Theme.amber,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.None,
			}),
		})
		local name = def.name
		if TextFit.width(name, math.max(17, View.least)) / TextFit.WIDE > ITEM - 8 then
			name = name:match("^%S+") or name -- its first word says enough beside the picture
		end
		Ui.fit(name, 18, {
			Name = "Title",
			Position = UDim2.fromOffset(4, room + 8),
			Size = UDim2.new(1, -8, 0, 21),
			TextColor3 = Theme.light,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 5,
			Parent = body,
		})
		Ui.frame({
			Name = "Rarity",
			Position = UDim2.fromOffset(5, room + 4),
			Size = UDim2.new(1, -10, 0, 4),
			BackgroundColor3 = Cards.tint(def.rarity),
			ZIndex = 5,
			Parent = body,
		})
		kind.Size = UDim2.new(1, -10, 0, band)
		kind.Position = UDim2.new(0, 5, 1, -band - 6)
		kind.Parent = body
		key(index, body)
		return button
	end
	local itemButtons: { TextButton } = {}
	local itemKey = ""
	local function paintItems()
		local data = me()
		local tools = Facts.tools(data) -- until Move and Army are there, buildings take their places
		local ids = Facts.hotbar(data, lastItems, Guide.item)
		local now = `{tools} `
		for _, id in ids do
			now ..= `{id}:{data.inventory[id]} `
		end
		if now == itemKey then
			return
		end
		itemKey = now
		for _, button in itemButtons do
			button:Destroy()
		end
		table.clear(itemButtons)
		for i, id in ids do
			local button = itemSlot(1 + tools + i, Buildings.byId[id], data.inventory[id], function()
				Bridge.open:Fire(nil)
				Bridge.place:Fire(id)
			end)
			table.insert(itemButtons, button)
			Guide.mark("item:" .. id, button)
		end
	end

	---------------------------------------------------------------- run, beside Roblox's jump button
	local run: TextButton? = nil
	local RUN = View.touch
	if View.jump > 0 then
		local RUNNER = if compact then 46 else 50
		local button, _, word = HudParts.button(
			{ mark = "run", text = "Run", picture = RUNNER, letters = 19, bare = true },
			{
				AnchorPoint = Vector2.new(0, 1),
				Size = UDim2.fromOffset(RUN, BAR),
				ZIndex = 2,
				Parent = root,
			},
			function()
				Bridge.sprint:Fire()
			end
		)
		run = button
		local still = button:FindFirstChild("Markrun", true) :: Frame
		local lit = Marks.at("run", RUNNER - 10, {
			Name = "On",
			AnchorPoint = still.AnchorPoint,
			Position = still.Position,
			ZIndex = 2,
			Visible = false,
			Parent = still.Parent,
		}, { Theme.amber })
		Guide.mark("run", button)
		trove:add(Bridge.sprinting:Connect(function(on)
			lit.Visible, still.Visible = on, not on
			word.TextColor3 = if on then Theme.amber else Theme.light
		end))
	end

	-- Who stands where at the bottom: the tools and buildings, Attack, and Run beside the jump button. As many buildings
	-- as fit. Upright, Attack is between the two thumbs, Run over the jump button and the rest in a row with it.
	local right = View.width
		- (if View.jump > 0 then math.ceil(View.jumpSize * JUMP / View.scale) + 14 else MARGIN + 6)
	local leftMost = if compact then (if View.jump > 0 then STICK / View.scale else MARGIN) else 280
	local arranged = ""
	-- All of it rises from below once, so where things stand is written down and the rise added.
	local rise = 0
	local stands: { [GuiObject]: UDim2 } = {}
	local function stand(inst: GuiObject, at: UDim2)
		stands[inst] = at
		inst.Position = at + UDim2.fromOffset(0, rise)
	end
	local rising = Motion.spring(hotbar, 0, 2.6, 0.62, function(value)
		rise = value
		for inst, at in stands do
			inst.Position = at + UDim2.fromOffset(0, value)
		end
	end)
	local function arrange()
		local fighting = fight.root.Visible
		local two = watch.root.Visible
		local tools = 0
		for _, button in { stash, mandibles, swarm } do
			tools += if button.Visible then 1 else 0
		end
		local running = if run then RUN + 8 else 0
		local watchWide = if two then watch.root.Size.X.Offset + 6 else 0
		-- as wide as its words
		local fightWide = 0
		if fighting then
			local says = math.max(
				TextFit.width(fight.label.Text, if compact then 26 else 34),
				TextFit.width(fightLine.Text, math.max(View.least, if compact then 18 else 21))
			) / TextFit.WIDE
			fightWide = math.ceil(
				math.clamp(wordsX + says + 16, if compact then 136 else 190, if compact then 210 else 300) / 6
			) * 6 + watchWide
		end
		local runX = if upright and run
			then math.floor(View.width - View.jumpSize / View.scale - RUN / 2)
			else right - RUN
		local free = if upright
			then runX - 14 - tools * (TOOL + 5)
			else right - leftMost - running - (if fighting then fightWide + 14 else 0) - tools * (TOOL + 5)
		local most = if compact then (if tools == 0 then 3 else 2) else 9 - math.max(tools, 1)
		local fits = math.clamp(math.floor(free / (ITEM + 5)), if compact then 1 else 2, most)
		if fits ~= lastItems then
			lastItems = fits
			paintItems()
		end
		local shown = `{fits} {#itemButtons} {tools} {fighting} {fightWide} {two} {run ~= nil}`
		if shown == arranged then
			return
		end
		arranged = shown
		local bar = tools * (TOOL + 5) + #itemButtons * (ITEM + 5) - 5
		if run then
			stand(run, UDim2.new(0, runX, 1, -LOW))
		end
		hotbar.Size = UDim2.fromOffset(math.max(10, bar), BAR)
		local fx, foot = 0, -LOW
		if upright then
			local between = right - leftMost
			unflag(fightWide > between)
			fightWide = math.min(fightWide, between)
			fx, foot = leftMost + (between - fightWide) / 2, -4
			stand(hotbar, UDim2.new(0, math.max(6, (runX - 8 - bar) / 2), 1, -LOW))
		else
			local whole = bar + (if fighting then fightWide + 14 else 0)
			-- a phone's stands together in the middle between the thumbs, or as near to it as there is room
			local x = if compact
				then math.clamp(
					(View.width - whole) / 2,
					leftMost,
					math.max(leftMost, right - running - whole)
				)
				elseif tools == 0 then (View.width - bar) / 2 -- a beginner's few stand in the middle
				else leftMost
			stand(hotbar, UDim2.new(0, x, 1, -LOW))
			fx = if compact then x + bar + 14 else right - running - fightWide
		end
		stand(fight.root, UDim2.new(0, fx, 1, foot))
		fight.root.Size = UDim2.fromOffset(fightWide - watchWide, BAR)
		stand(watch.root, UDim2.new(0, fx + fightWide - watchWide + 6, 1, foot))
	end
	observe("me.inventory", paintItems)
	observe("me.settings", paintItems)
	local wanted: string?, known_ = nil, Facts.tools(me())
	table.insert(ticks, function()
		if Guide.item ~= wanted or Facts.tools(me()) ~= known_ then
			wanted, known_ = Guide.item, Facts.tools(me())
			paintItems()
		end
		arrange()
	end)

	---------------------------------------------------------------- the next goal
	-- One line under the three places to go that fills with light. The mark at its right end folds it away to the count
	-- alone. It never goes away: what is left stirs when there is progress, and unfolds by itself once there is something
	-- to claim. Under it stands what it is good for, or what comes next.
	local WIDE, CLAIM, PILL = travelWide, 300, 140 -- the first as long as its words, see `length`
	local HIT = math.max(View.touch, goalTall)
	local FOLD = 40
	local small = me().settings.goalSmall == true
	local peekUntil = 0
	local reached = false
	local form = ""
	-- The words are there twice: light ones, and over them dark ones that the light uncovers as it grows.
	type Words = { text: TextLabel, prize: TextLabel, count: TextLabel }
	local BIG = if compact then 21 else 24
	local function words(color: Color3): Words
		return {
			text = Ui.fit("", BIG, { TextColor3 = color, ZIndex = 3 }),
			count = Ui.fit("", BIG, {
				TextColor3 = color,
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 3,
			}),
			prize = Ui.fit("", BIG, { Name = "Prize", TextColor3 = color, ZIndex = 3 }),
		}
	end
	local PRIZE = 74 -- what it pays: a gem and a number
	local dim, bright = words(Theme.light), words(Theme.ink)
	local both = { dim, bright }
	local sheet = Ui.frame({ Name = "Sheet" }, { bright.text :: GuiObject, bright.prize, bright.count })
	local goalFill = Ui.frame({
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.light,
		ClipsDescendants = true,
		ZIndex = 4,
	}, {
		Ui.frame({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 4),
			BackgroundColor3 = Theme.clay,
		}) :: GuiObject,
		sheet,
	})
	local shape: () -> ()
	local function fold(on: boolean)
		peekUntil = 0
		if on ~= small then
			small = on
			Actions.setting("goalSmall", on)
		end
		shape()
	end
	local claimedAt, claiming = -math.huge, ""
	local function claimGoal(goal: Goals.Goal)
		if claiming == goal.id and os.clock() - claimedAt < 5 then
			return
		end
		claiming, claimedAt = goal.id, os.clock()
		Actions.send(nil, function(reward: any)
			peekUntil = os.clock() + PEEK
			Bridge.sound:Fire("reward")
			Bridge.toast:Fire("reward", `Goal reached! +{reward.amber} Amber`)
		end, "ClaimGoal", goal.id)
	end
	-- The one next thing. When all goals are done, or a prestige is there for the taking, it is the way to that.
	local function nextGoal(): Goals.Goal
		local goal = Goals.current(me())
		local ready = Prestige.ready(me())
		if goal and not ready then
			return goal
		end
		return {
			id = if ready then "prestige_now" else "prestige",
			text = if ready then "Prestige now!" else "Sell goods to prestige",
			why = "Start over, but stronger!",
			icon = "prestige",
			open = "prestige",
			need = 100,
			amber = 0, -- nothing to claim
			have = function()
				return math.floor(Prestige.share(me()) * 100)
			end,
		}
	end
	-- The area to tap is as tall as any button, the slab itself is not.
	local goalButton, goalBody = Ui.pressable({
		Name = "Goal",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(travelX, CEILING),
		Visible = false,
		ZIndex = 1,
		Parent = root,
	}, function()
		local goal = nextGoal()
		if reached and goal.amber > 0 then
			claimGoal(goal)
		elseif form == "pill" then
			fold(false)
		elseif goal.walk and not Walkthroughs.known(me(), Walkthroughs.byId[goal.walk]) then
			Bridge.walk:Fire(goal.walk) -- "how do I do that?" is what everybody asks here
		elseif goal.open == "land" then
			Bridge.buyLand:Fire()
		else
			Market.lead(goal.open, goal.tab)
		end
	end)
	local goalScale = Instance.new("UIScale")
	local goalPlate = Ui.frame({
		Name = "Plate",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, -12, 0, goalTall - 6),
		BackgroundColor3 = Theme.soil,
		Parent = goalBody,
	}, { Ui.stroke(4) :: any, goalScale, goalFill, dim.text, dim.prize, dim.count })
	local whyLabel = Ui.fit("", 18, {
		Name = "Why",
		Position = UDim2.fromOffset(6, goalTall - (if compact then 1 else -1)),
		Size = UDim2.new(1, -12, 0, 21),
		TextColor3 = Theme.light,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = goalBody,
	}, 3)
	local gem = Marks.at("amber", 20, { AnchorPoint = Vector2.new(0, 0.5), ZIndex = 5, Parent = goalPlate })
	goalBody:GetPropertyChangedSignal("Rotation"):Connect(function()
		goalBody.Rotation = 0 -- what is turned does not clip
	end)
	local foldButton, foldBody = Ui.pressable({
		Name = "GoalSize",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(View.touch, HIT),
		ZIndex = 5,
		Parent = goalBody,
	}, function()
		fold(form == "open")
	end)
	local function foldMark(name: string): Frame
		return Marks.at(name, 14, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -18, 0, (goalTall - 6) / 2),
			Parent = foldBody,
		}, { Theme.textDim })
	end
	local minus, plus = foldMark("minus"), foldMark("plus")
	local goalPop = Motion.spring(goalPlate, 1, 2.6, 0.3, function(value)
		goalScale.Scale = math.max(0.6, value)
	end)
	local goalSize = Motion.spring(goalButton, WIDE, 3, 0.7, function(width)
		goalButton.Size = UDim2.fromOffset(width, HIT)
		sheet.Size = UDim2.fromOffset(width - 12, goalTall - 6)
	end)
	local wider = 0 -- room for a count like 150/500
	local function length(): number
		local pays = if dim.prize.Text ~= "" then PRIZE else 0
		local words = TextFit.width(dim.text.Text, BIG) / TextFit.WIDE
		return math.clamp(math.ceil(words) + 14 + 24 + 22 + pays + 56 + wider + FOLD + 12, 260, travelWide)
	end
	function shape()
		WIDE = length()
		local now = if not small or os.clock() < peekUntil then "open" elseif reached then "claim" else "pill"
		local countWide = 56 + wider
		local pays = not reached and now == "open" and dim.prize.Text ~= ""
		local prizeAt = -FOLD - countWide - PRIZE
		gem.Visible = pays
		gem.Position = UDim2.new(1, prizeAt, 0.5, 0)
		whyLabel.Visible = not reached and now == "open"
		for _, w in both do
			-- The room the words have in the longest line: a box that changed with every goal would be fitted late.
			local room = travelWide - 36 - countWide - FOLD - (if pays then PRIZE else 0)
			w.text.Position = UDim2.fromOffset(14, 2)
			w.text.Size = if reached then UDim2.new(1, -36, 1, -6) else UDim2.new(0, room, 1, -6)
			w.text.TextXAlignment = if reached then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
			w.text.Visible = reached or now == "open"
			w.prize.Visible = pays
			w.prize.Position = UDim2.new(1, prizeAt + 24, 0, 2)
			w.prize.Size = UDim2.new(0, PRIZE - 28, 1, -6)
			w.count.Visible = not reached
			w.count.Position = UDim2.new(1, -FOLD - countWide, 0, 2)
			w.count.Size = UDim2.new(0, countWide, 1, -6)
		end
		-- which of the two is under the light, or not yet
		local long = (if now == "open" then WIDE elseif now == "claim" then CLAIM else PILL + wider) - 12
		local light = goalFill.Size.X.Scale * long
		local function wide(label: TextLabel): number
			return TextFit.width(label.Text, BIG) / TextFit.WIDE
		end
		if not reached then
			local countEnd = long - FOLD
			dim.text.Visible = dim.text.Visible and light < 14 + wide(dim.text)
			local prizeFrom = long + prizeAt + 24
			dim.prize.Visible = pays and light < prizeFrom + wide(dim.prize)
			bright.prize.Visible = pays and light > prizeFrom
			dim.count.Visible = light < countEnd
			bright.count.Visible = light > countEnd - math.min(countWide, wide(dim.count))
		else
			dim.text.Visible = false
		end
		if reached and GuiService.SelectedObject == (foldButton :: GuiObject) then
			GuiService.SelectedObject = goalButton
		end
		foldButton.Visible = not reached
		local mark = if light > long - 28 then Theme.ink else Theme.textDim
		for _, sign in { minus, plus } do
			for _, block in sign:GetChildren() do
				(block :: Frame).BackgroundColor3 = mark
			end
		end
		if now ~= form then
			local width = if now == "open" then WIDE elseif now == "claim" then CLAIM else PILL + wider
			if form == "" then
				goalSize.set(width)
			else
				goalSize.to(width)
			end
			form = now
			minus.Visible, plus.Visible = now ~= "pill", now == "pill"
		end
	end
	Motion.stripes(goalFill, Theme.amber)
	local flame = Motion.flame(goalPlate, goalTall - 6, Theme.light)
	flame.ZIndex = 4
	local glowing: Frame? = nil -- light that runs over it, only while something waits to be claimed
	local function glow(on: boolean)
		if glowing then
			glowing:Destroy()
			glowing = nil
		end
		if on then
			local new =
				Ui.frame({ Name = "Glow", Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = goalPlate })
			Motion.glint(new, 1.2)
			glowing = new
		end
	end
	local goalId, most = "", 0
	local CHEER, doneAt = 1.5, 0 -- so long it says that it is done, then the Amber comes by itself
	local windowed = false -- a window covers the goal's place, and on a phone the whole screen
	local TURN = 14 -- seconds for the reason and what comes next together
	local roomy = true -- nothing opened over the goal's place
	tick(function()
		local goal = if lesson then nil else nextGoal()
		goalButton.Visible = goal ~= nil and not boss.Visible and roomy
		if not goal then
			return
		end
		local have = math.clamp(goal.have(me()), 0, goal.need)
		if goal.id ~= goalId then
			goalId = goal.id
			most = have
			reached = false
			glow(false)
			wider = if goal.need >= 100 then 40 else 0
			form = "" -- shaped anew
		end
		local done = have >= goal.need and goal.amber > 0
		if done and not reached then
			doneAt = os.clock()
			Motion.burst(goalPlate, Theme.spark)
			Bridge.sound:Fire("notify")
		end
		if have > most then -- only a new best stirs it, not every soldier lost and raised again
			most = have
			goalPop.kick(2)
			Motion.sweep(goalPlate, 6)
		end
		if done ~= reached then
			glow(done)
		end
		reached = done
		if done and os.clock() - doneAt > CHEER and not Motion.menu then
			claimGoal(goal) -- half of the players never found out that they had to press it
		end
		-- what it is for and what comes after it take turns
		local after = if os.clock() % TURN < TURN / 2 then nil else Goals.following(me(), goal)
		local why = if after then `Next: {after.text}` else goal.why
		whyLabel.Text = why
		for _, w in both do
			w.text.Text = if done then `Done! +{goal.amber} Amber` else goal.text
			w.prize.Text = if goal.amber > 0 then `+{goal.amber}` else ""
			w.count.Text = if goal.amber == 0 then `{have}%` else `{Format.short(have)}/{goal.need}`
		end
		local share = have / goal.need
		if share ~= goalFill.Size.X.Scale then
			goalFill.Size = UDim2.fromScale(share, 1)
			flame.Position = UDim2.fromScale(share, 0)
		end
		flame.Visible = share > 0 and share < 1
		goalFill.Visible = have > 0
		shape()
	end)

	from(4, travel, Vector2.new(0, -160))
	from(10, message)
	from(MENUS, wall, Vector2.new(-240, 0))
	from(5, amberLabel.Parent :: Frame)
	from(9, stash)
	from(9, mandibles) -- both at once, so that no key ever changes its meaning
	from(9, swarm)

	-- The building card opens on the right, so what lives there steps aside. So it does for the leaderboard of a phone.
	local selected, crowded = false, false
	table.insert(ticks, function()
		local shown = stage() >= 9 and mode == nil and not (compact and selected)
		fight.root.Visible = shown
		watch.root.Visible = shown and plan ~= nil and plan.act == "retreat"
		arrange()
	end)
	watch.root.Visible, fight.root.Visible = false, false
	from(9, gifts, Vector2.new(0, -200), function()
		return not crowded
	end)
	local function makeRoom()
		root.Visible = not (compact and windowed)
		ranking.fold(selected or Motion.menu)
		crowded = selected or (compact and ranking.open())
		wall.Visible = stage() >= MENUS and not (compact and (selected or Chat.bottom() ~= nil))
		-- on the smallest phones it stands under Roblox's buttons, where the building card reaches
		travel.Visible = stage() >= 4 and not (drop > 0 and selected)
		local browsing = compact and more.panel() ~= nil -- the panel lies over some of it
		works.Visible = not crowded and lesson == nil and not (upright and browsing)
		-- with a building of the tutorial in the hand there is one button, down there
		local bottom = not (compact and selected) and not (lesson and mode == "place")
		hotbar.Visible = bottom
		if run then
			run.Visible = bottom
		end
		if numbers then
			numbers.Visible = mode == nil
		end
		chips.Visible = bottom and not browsing and not (compact and Chat.bottom() ~= nil)
		-- the chat of a phone reaches under the three places
		roomy = not windowed and not (compact and (crowded or more.panel() ~= nil or Chat.bottom() ~= nil))
		message.Visible = roomy and stage() >= 10
		-- the last steps of the tutorial show the player's Power there, and it stays
		local told = if lesson then lesson.key == "power" or stage() == MENUS else stage() >= 9
		ranking.force(lesson ~= nil and lesson.key == "power")
		local ranked = told and (not selected or not compact)
		if ranked and lesson and not ranking.root.Visible then
			Motion.arrive(ranking.root, Vector2.new(0, -160))
		end
		ranking.root.Visible = ranked
		gifts.Visible = not crowded and not windowed and lesson == nil and more.panel() == nil
	end
	trove:add(Bridge.selected:Connect(function(uid: string?)
		selected = uid ~= nil
		makeRoom()
	end))
	trove:add(Bridge.open:Connect(function(name: string?)
		windowed = name ~= nil
		makeRoom()
	end))
	table.insert(ticks, function()
		windowed = Motion.menu
		ranking.paint()
		makeRoom()
	end)
	makeRoom()

	local stepPart = 0
	local function follow(first: boolean?)
		lesson = Facts.tutorial(me(), State.world, mySlot)
		local part = stage()
		if part ~= stepPart then
			stepPart = part
			if fitCounts then
				fitCounts() -- it grows now, not after the light has found its place on it
			end
			reveal(first)
		end
	end
	follow(true)
	table.insert(ticks, follow)
	arrange()
	trove:add(Bridge.mode:Connect(function(value: string?)
		mode = value
	end))
	table.insert(ticks, function()
		local early = lesson ~= nil and lesson.part < 4
		goods.show(
			mode == nil and not early and not (compact and selected) and not (upright and more.panel() ~= nil)
		)
	end)
	trove:add(task.spawn(function()
		while true do
			task.wait(0.25)
			for _, fn in ticks do
				fn()
			end
		end
	end))
	root.Parent = layer
	-- The HUD swings in from the edges.
	Motion.arrive(travel, Vector2.new(0, -160))
	Motion.arrive(wall, Vector2.new(-240, 0), 0.06)
	Motion.arrive(works, Vector2.new(240, 0), 0.12)
	Motion.arrive(ranking.root, Vector2.new(0, -160), 0.1)
	Motion.arrive(gifts, Vector2.new(0, -200), 0.16)
	Motion.arrive(purse, if compact then Vector2.new(0, -160) else Vector2.new(-420, 0), 0.12)
	Motion.arrive(goods.root, if compact then Vector2.new(0, -160) else Vector2.new(-420, 0), 0.12)
	if numbers then
		Motion.arrive(numbers, Vector2.new(-300, 0), 0.18)
	end
	if not Motion.still() then
		rising.set(GROUND + 40)
		rising.to(0)
	end
	return {
		-- Sugar cubes pour from the middle of the screen into the wallet.
		collect = function()
			local landed = 0
			Motion.fly(
				root,
				Vector2.new(View.width * 0.5, View.height * 0.45),
				Vector2.new(purse.Position.X.Offset + 18, View.top / 2),
				12,
				function()
					return Ui.frame({
						Size = UDim2.fromOffset(26, 26),
						BackgroundColor3 = Theme.light,
						ZIndex = 30,
					}, { Ui.stroke(3) })
				end,
				function()
					sugarPop.kick(2)
					landed += 1
					Bridge.sound:Fire("coin", 1 + landed * 0.05) -- each one a little higher
				end
			)
		end,
		destroy = function()
			trove:clean()
		end,
		allyAsked = function()
			allyBadge("!")
		end,
	}
end
return Hud
