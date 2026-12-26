--!strict
-- Everything always on screen: travel buttons, menu column, wallet, counters, hotbar, boss bar and hints.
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
local Rarity = require(Shared.Config.Rarity)
local Shop = require(Shared.Config.Shop)
local Spells = require(Shared.Config.Spells)
local Territories = require(Shared.Config.Territories)
local Walkthroughs = require(Shared.Config.Walkthroughs)
local Economy = require(Shared.Logic.Economy)
local Prestige = require(Shared.Logic.Prestige)
local Protection = require(Shared.Logic.Protection)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Actions = require(script.Parent.Actions)
local Art = require(script.Parent.Art)
local Chat = require(script.Parent.Chat)
local Facts = require(script.Parent.Facts)
local Guide = require(script.Parent.Guide)
local Goods = require(script.Parent.Goods)
local Icons = require(script.Parent.Icons)
local Kinds = require(script.Parent.Kinds)
local Market = require(script.Parent.Market)
local March = require(script.Parent.March)
local Model3D = require(script.Parent.Model3D)
local Motion = require(script.Parent.Motion)
local More = require(script.Parent.More)
local Plus = require(script.Parent.Plus)
local Ranking = require(script.Parent.Ranking)
local SupercolonyInvites = require(script.Parent.SupercolonyInvites)
local Store = require(script.Parent.Store)
local TextFit = require(script.Parent.TextFit)
local Theme = require(script.Parent.Theme)
local GamesNotice = require(script.Parent.GamesNotice)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

local TIPS = {
	"", -- how to run, on this device
	"Foragers make goods. Sell goods for Sugar!",
	"Prices change every few minutes. Sell high!",
	"More land sends you workers and more Sugar!",
	"Play with friends for +10% Sugar each",
	"Stuck? Press Help & More on the left!",
}
local TIP_SECONDS = 14
local function runTip(): string
	local using = UserInputService:GetLastInputType().Name
	if using:find("Gamepad", 1, true) then
		return "Click the left stick to run!"
	end
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		then "Tap Run to cross the yard faster!"
		else "Hold Shift to run!"
end
local MARGIN = 14
local PEEK = 4 -- seconds a folded goal stays open to show what comes next
local SETTLED = 10 -- seconds after joining in which a late delivery is no news

local joined = os.clock()
local seenRestock: number? = nil -- outlives the HUD, which is built anew whenever a phone is turned

export type Hud = { destroy: () -> (), allyAsked: () -> (), collect: () -> () }

-- Light behind a picture: two soft discs, cheap enough for every tile on the screen.
local function lamp(y: number): Frame
	local f = Ui.frame({
		Name = "Lamp",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, y),
		Size = UDim2.fromScale(0.8, 0.8),
		BackgroundColor3 = Theme.white,
		BackgroundTransparency = 0.84,
	}, { Ui.round() })
	Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.66, 0.66),
		BackgroundColor3 = Theme.white,
		BackgroundTransparency = 0.78,
		Parent = f,
	}, { Ui.round() })
	return f
end
-- Dark strip behind words that stand on the open world; it fades out towards the middle of the screen.
local function strip(toLeft: boolean): Frame
	local fade = Instance.new("UIGradient")
	fade.Transparency = if toLeft then NumberSequence.new(1, 0.45) else NumberSequence.new(0.45, 1)
	return Ui.frame({
		Name = "Strip",
		AnchorPoint = Vector2.new(if toLeft then 1 else 0, 0),
		Position = UDim2.new(if toLeft then 1 else 0, if toLeft then 6 else -6, 0, 0),
		Size = UDim2.new(if toLeft then 0.86 else 0.7, 0, 1, 0),
		BackgroundColor3 = Theme.ink,
		ZIndex = 0,
	}, { Ui.round(), fade })
end
-- A shade along the bottom (or top) of a tile, so its words stand out.
local function shelf(radius: number, top: boolean?): Frame
	local fade = Ui.gradient(Theme.white, Theme.white, if top then 270 else 90)
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.6, 1),
		NumberSequenceKeypoint.new(1, 0.35),
	})
	return Ui.frame({
		Name = "Shelf",
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
		BackgroundColor3 = Theme.ink,
		ZIndex = 2,
	}, { Ui.corner(radius), fade })
end

-- The red badge at a corner; the function sets what it says.
local function badgeOn(body: Instance, size: number): (string?) -> ()
	local mark = Ui.label("", size * 0.24, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 2)
	local badge = Ui.frame({
		Name = "Badge",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 8, 0, -8),
		Size = UDim2.fromOffset(size * 0.36, size * 0.36),
		BackgroundColor3 = Theme.tones.berry.face,
		Visible = false,
		ZIndex = 5,
		Parent = body,
	}, { Ui.round(), Ui.stroke(3), mark })
	local throb = Instance.new("UIScale")
	throb.Parent = badge
	Motion.pulse(throb, 0.16)
	return function(value: string?)
		badge.Visible = value ~= nil
		mark.Text = value or ""
	end
end

-- Square candy tile with an icon that pops out, a label along the bottom and an optional red badge.
-- Without a tone there is no tile: the icon floats on turning rays, for gifts and offers.
local function menuButton(
	name: string,
	text: string,
	size: number,
	toneName: string?,
	props: Ui.Props,
	onPress: () -> ()
): (TextButton, (string?) -> ())
	local own = table.clone(props)
	own.Name = if text == "" then name else text
	own.Size = UDim2.fromOffset(size, size)
	local button, body = Ui.pressable(own, onPress)
	if toneName then
		local tone = Theme.tones[toneName]
		local large = size >= 80 -- on a small tile the fine decoration only costs
		local face = Ui.frame({
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.white,
			Parent = body,
		}, {
			Ui.corner(18),
			Ui.stroke(4),
			Ui.gloss(tone.light, tone.face, tone.face:Lerp(tone.lip, 0.45)),
			Art.rim(18, 3, 0.25) :: any,
		})
		if text ~= "" then
			shelf(17).Parent = face
		end
		if large then
			lamp(0.42).Parent = face
			Art.bricks(face, size / 5, size, size)
		end
		if name ~= "help" then
			Motion.drift(face, 18, 8, 0.2)
		end
	else
		Motion.halo(body, size * 1.5, Color3.fromRGB(255, 236, 130), { ZIndex = 0 })
	end
	local picture: GuiObject
	if name == "help" then -- a letter is as clear as a model, and much lighter
		picture = Ui.label("?", size * 0.68, {
			Size = UDim2.fromScale(1, 0.8),
			TextColor3 = Theme.tones.honey.light,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
			Parent = body,
		}, 4)
	else
		picture = Icons.view(name, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, if text == "" then 0.5 else 0.42),
			Size = if toneName then UDim2.fromScale(0.88, 0.88) else UDim2.fromScale(1, 1),
			ZIndex = 3,
			Parent = body,
		}, 0.09)
	end
	if name == "help" then
		picture.Position = UDim2.fromScale(0, -0.04)
	elseif toneName then
		Motion.bob(picture, 2.5)
	else
		Motion.rattle(picture)
	end
	local textSize = math.max(19, size * 0.23)
	Ui.fit(text, textSize, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if toneName then -2 else 6),
		Size = UDim2.new(if toneName then 0.98 else 1.3, 0, 0, textSize + 2),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
		Parent = body,
	}, 3)
	return button, badgeOn(body, size)
end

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

	---------------------------------------------------------------- travel
	local tall = if compact then 74 else 72
	-- Roblox's own round buttons stand at the left of its bar; on a phone ours are in the same line and stay clear of them.
	local taken = GuiService.TopbarInset.Min.X / View.scale + 8
	local wide = if compact then math.clamp((View.width / 2 - taken - 29) * 2 / 3, 130, 176) else 230
	local travel = Ui.frame({
		Name = "Travel",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(wide * 3 + 60, tall + 6),
		Parent = root,
	}, { Ui.list("x", 14, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	local function travelButton(
		order: number,
		text: string,
		tone: string,
		extra: number,
		place: string,
		mark: string?
	): Ui.Button
		local own = Ui.button(text, tone, {
			LayoutOrder = order,
			Size = UDim2.fromOffset(wide + extra, tall + (if extra > 0 then 6 else 0)),
			TextSize = if extra > 0 then 40 else 37,
			Parent = travel,
		}, function(button)
			if place ~= "home" then
				Market.go(place, nil, button) -- to the stall; they open it themselves
				return
			end
			Actions.send(button, function()
				Bridge.sound:Fire("travel")
			end, "Teleport", place)
		end)
		Guide.mark(mark or place, own.root)
		return own
	end
	local buy = travelButton(1, "Buy", "dew", 0, "shop", "buy")
	travelButton(2, "My Mound", "leaf", 30, "home")
	travelButton(3, "Sell", "berry", 0, "sell")

	---------------------------------------------------------------- attack: one tap sends the army to the next place it can beat
	local FIGHT = if compact then 70 else 76
	local fightWide = if compact then 270 else 320
	local fightTop = tall + (if compact then 16 else 18)
	local fightRest = 0 -- a second tap must not take the order back
	local plan: March.Plan? = nil
	local home = Vector3.zero
	local fight = Ui.button("Attack!", "honey", {
		Name = "Attack",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, fightTop),
		Size = UDim2.fromOffset(fightWide, if compact then View.touch else FIGHT),
		TextSize = if compact then 36 else 38,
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
	fight.label.Position = UDim2.fromOffset(8, 3)
	fight.label.Size = UDim2.new(1, -16, 0.6, 0)
	local fightLine = Ui.fit("", if compact then 21 else 22, {
		Name = "Line",
		Position = UDim2.new(0, 8, 0.6, -1),
		Size = UDim2.new(1, -16, 0.4, -2),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
		Parent = fight.face,
	}, 2.5)
	local watch = Ui.button("Watch", "dew", {
		Name = "Watch",
		Position = UDim2.new(0.5, fightWide / 2 + 10, 0, fightTop),
		Size = UDim2.fromOffset(if compact then 100 else 120, if compact then View.touch else FIGHT),
		TextSize = 26,
		Parent = root,
	}, function()
		if plan and plan.act == "retreat" then
			Bridge.watch:Fire(plan.keys[1])
		end
	end)
	---------------------------------------------------------------- message line and boss
	local below = tall + 20 + FIGHT + 6
	local message = Ui.fit("", if compact then 25 else 28, {
		Name = "Message",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, below),
		Size = UDim2.fromOffset(if compact then 540 else 780, 30),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = root,
	}, 3)
	local bossBar = Ui.bar(Theme.tones.berry.face, {
		Position = UDim2.fromOffset(0, 46),
		Size = UDim2.new(1, 0, 0, 30),
	}, 22)
	local bossName = Ui.title("", 46, "berry", {
		Size = UDim2.new(1, 0, 0, 46),
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 4)
	local boss = Ui.frame({
		Name = "Boss",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, below + 36),
		Size = UDim2.fromOffset(if compact then 400 else 560, 78),
		Visible = false,
		Parent = root,
	}, { bossName :: GuiObject, bossBar.root })
	observe("world.boss", function(b: any)
		boss.Visible = b ~= nil
		if b then
			local share = b.hp / b.maxHp
			bossName.Text = string.upper(b.name)
			bossBar.set(share, string.format("%d%%", math.ceil(share * 100)))
		end
	end)
	local mySlot = Facts.slotOf(State.world, localId)
	observe("world.plots", function()
		mySlot = Facts.slotOf(State.world, localId)
	end)
	---------------------------------------------------------------- a new player meets the interface piece by piece
	local lesson: Facts.Step? = Facts.tutorial(me(), State.world, mySlot)
	local later: { { part: number, inst: GuiObject, slide: Vector2?, free: (() -> boolean)? } } = {}
	-- Keeps something out of sight until the tutorial gets to `part`; from 9 on see Facts.met.
	local function from(part: number, inst: GuiObject, slide: Vector2?, free: (() -> boolean)?)
		table.insert(later, { part = part, inst = inst, slide = slide, free = free })
	end
	-- The menus on the left come for the last two cards, which tell of Help.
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

	local FIGHTS: { [string]: { string } } = {
		attack = { "Attack!", "honey" },
		retreat = { "Retreat", "bark" },
		soldiers = { "Get soldiers", "leaf", "Build barracks" },
		hatching = { "Attack!", "stone", "Soldiers are hatching" },
		weak = { "Get more soldiers", "leaf" },
		full = { "Land is full", "bark", "Give some up" },
		map = { "Army", "leaf", "Open the map" },
	}
	tick(function()
		local slot = tonumber(mySlot or "")
		home = if slot then Territories.plotCFrame(slot).Position else home
		local p = March.plan(me(), State.world, localId, Clock.now(), home)
		plan = p
		local look = FIGHTS[p.act]
		fight.setText(look[1])
		fight.setTone(look[2])
		fightLine.Text = look[3] or (if p.act == "weak" then `to beat {p.name}` else p.name)
	end)

	local shownAt = os.clock()
	tick(function()
		local home = if mySlot then State.world.territories["home_" .. mySlot] else nil
		local event = State.world.event
		local def = if event.id then Events.byId[event.id] else nil
		message.TextColor3 = Theme.white
		if home and home.owner and home.owner ~= localId then
			local slot = Facts.slotOf(State.world, home.owner)
			local who = if slot then State.world.plots[slot].name else "Someone"
			message.Text = `{who} occupies your mound! Send an army home`
			message.TextColor3 = Color3.fromRGB(255, 138, 120)
		elseif home and home.capturer and home.capturer ~= localId then
			if not Calm.guided then
				Bridge.sound:Fire("alarm") -- it holds itself back to one every few seconds
			end
			message.Text = "Your mound is under attack!"
			message.TextColor3 = Color3.fromRGB(255, 138, 120)
		elseif def then
			message.Text = `{def.name}: {def.desc}`
			message.TextColor3 = Color3.fromRGB(255, 230, 150)
		elseif compact then
			message.Text = "" -- a phone has no room for hints; the tips say them once
		else
			local turn = math.floor((os.clock() - shownAt) / TIP_SECONDS) % (#TIPS + 1)
			local hourly = if turn == 0 then Economy.hourly(me(), State.world.market.prices) else 0
			if turn > 0 then
				message.Text = if turn == 1 then runTip() else TIPS[turn]
			elseif hourly >= 1 then
				message.Text =
					`Your foragers make goods worth {Format.short(hourly)} Sugar an hour. Keep selling!`
				message.TextColor3 = Theme.good
			else
				message.Text = "Your foragers work as long as there is room. Keep selling!"
			end
		end
	end)

	---------------------------------------------------------------- left column
	-- The left side stays short, so the view stays free: the four menus everybody uses all the time, and one button for
	-- the rest of them.
	local gap = if compact then 9 else 12
	local tile = if compact then 84 else 104
	local blockWidth = tile * 2 + gap
	local block = Ui.frame(
		{ Size = UDim2.fromOffset(blockWidth, tile * 2 + gap) },
		{ Ui.grid(UDim2.fromOffset(tile, tile), gap) }
	)
	local left = Ui.frame({
		Name = "Left",
		Position = UDim2.fromOffset(MARGIN, View.top + (if compact then 4 else 70)),
		Size = UDim2.fromOffset(blockWidth, (tile + gap) * 2 + View.touch),
		Parent = root,
	}, { block })
	-- While Roblox's chat is open the column waits under it, as large as there is room. A phone has none, so there the
	-- menus are back once the chat is closed.
	local leftScale = Instance.new("UIScale")
	leftScale.Parent = left
	local leftTop = left.Position.Y.Offset
	local leftRoom = View.height - 8 - (if compact then 246 else 390) -- above the wallet, the goods and the goal
	local under = 0 -- how far down the chat reached when the column was last put somewhere
	tick(function()
		Chat.look(Motion.menu)
		local chat = Chat.bottom() or 0
		if math.abs(chat - under) < 1 then
			return
		end
		under = chat
		local top = if chat > 0 then math.max(leftTop, chat + 14) else leftTop
		local share = if chat > 0 then math.min(1, (leftRoom - 14 - top) / left.Size.Y.Offset) else 1
		local fits = share >= 0.45
		leftScale.Scale = if fits then share else 1
		left.Position =
			UDim2.fromOffset(if fits then MARGIN else -blockWidth - 60, if fits then top else leftTop)
	end)
	local ranking = Ranking.mount(trove)
	ranking.root.Parent = root
	-- twenty buttons at once would bury the first goal
	local LATER: { [string]: number } = {
		research = 10,
		index = 10,
		prestige = 10, -- what it is all for
		queens = 11,
		craft = 11,
		allies = 12,
		supercolony = 12,
	}
	local badges: { [string]: (string?) -> () } = {}
	-- How far the next prestige is, on its own tile
	local function prestigeWay(face: Frame, badge: (string?) -> ())
		local fill = Ui.frame({
			Name = "Fill",
			BackgroundColor3 = Theme.white,
		}, { Ui.round(), Ui.gloss(Theme.tones.honey.light, Theme.tones.honey.face, Theme.tones.honey.lip) })
		local label = Ui.label("", if compact then 19 else 20, {
			Name = "Way",
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 2,
		}, 2.5)
		Ui.frame({
			Name = "Bar",
			Position = UDim2.fromOffset(7, 6),
			Size = UDim2.new(1, -14, 0, 20),
			BackgroundColor3 = Theme.ink,
			BackgroundTransparency = 0.25,
			ZIndex = 5,
			Parent = face.Parent,
		}, { Ui.round(), Ui.stroke(2), fill, label })
		tick(function()
			local share, ready = Prestige.share(me()), Prestige.ready(me())
			label.Text = if ready then "Ready!" else Facts.pct(share)
			fill.Visible = share > 0.01
			fill.Size = UDim2.new(share, 20 * (1 - share), 1, 0) -- never narrower than round
			badge(if ready then "!" else nil)
		end)
	end
	local early: GuiObject? = nil -- there as soon as it is near, whatever else is
	for i, menu in
		{
			{ icon = "shop", text = "Shop", tone = "honey", screen = "shop" },
			{ icon = "quests", text = "Quests", tone = "leaf", screen = "quests" },
			{ icon = "research", text = "Skills", tone = "dew", screen = "research" },
			{ icon = "prestige", text = "Prestige", tone = "plum", screen = "prestige" },
		}
	do
		local button, badge = menuButton(
			menu.icon,
			menu.text,
			tile,
			menu.tone,
			{ LayoutOrder = i, Parent = block },
			open(menu.screen)
		)
		badges[menu.screen] = badge
		Guide.mark("menu:" .. menu.screen, button)
		if LATER[menu.screen] then
			from(LATER[menu.screen], button)
		end
		if menu.screen == "prestige" then
			Guide.mark("chip:prestige", button)
			prestigeWay(button:FindFirstChild("Face", true) :: Frame, badge)
			early = button
		end
	end
	local more: More.More
	local moreButton = Ui.button("Help & More", "bark", {
		Name = "MoreButton",
		Size = UDim2.fromOffset(blockWidth, View.touch),
		TextSize = 27,
		Parent = left,
	}, function()
		more.toggle()
	end)
	tick(function() -- under the tiles there are
		local tile_ = early :: GuiObject
		tile_.Visible = stage() >= 10 or stage() >= 9 and Prestige.near(me())
		moreButton.root.Position = UDim2.fromOffset(0, (tile + gap) * (if tile_.Visible then 2 else 1))
	end)
	Guide.mark("menu:more", moreButton.root)
	local moreBadge = badgeOn(moreButton.face.Parent :: Frame, 84)
	local items: { More.Item } = {}
	for _, menu in
		{
			{ icon = "queens", text = "Queens", tone = "berry", screen = "queens" },
			{ icon = "book", text = "Index", tone = "dew", screen = "index" },
			{ icon = "craft", text = "Craft", tone = "honey", screen = "craft" },
			{ icon = "allies", text = "Allies", tone = "leaf", screen = "allies" },
			{ icon = "supercolony", text = "Clan", tone = "plum", screen = "supercolony" },
			{ icon = "settings", text = "Settings", tone = "bark", screen = "settings" },
			{ icon = "help", text = "Help", tone = "berry", screen = "help" },
			-- only the owner of the game has this one; the server checks every wish again
			{ icon = "settings", text = "Owner", tone = "berry", screen = "admin" },
		}
	do
		table.insert(items, {
			icon = menu.icon,
			text = menu.text,
			tone = menu.tone,
			screen = menu.screen,
			free = function()
				return if menu.screen == "admin"
					then me().derived.admin == true
					else stage() >= (LATER[menu.screen] or MENUS)
			end,
			press = if menu.screen == "help" then open("settings", "help") else open(menu.screen),
		})
	end
	local moreRows: { (Frame) -> () } = {} -- what a phone keeps in there as well
	more = More.mount(
		trove,
		root,
		moreButton.root,
		{ at = Vector2.new(MARGIN + blockWidth + 16, left.Position.Y.Offset), tile = 84, gap = gap },
		items,
		menuButton,
		function()
			moreBadge(more.total())
		end,
		function(panel)
			for _, row in moreRows do
				row(panel)
			end
		end
	)
	tick(function()
		moreBadge(more.total())
	end)
	for _, item in items do
		badges[item.screen] = function(value)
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

	---------------------------------------------------------------- wallet
	local purse = Ui.frame({
		Name = "Wallet",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, MARGIN, 1, -8),
		Size = UDim2.fromOffset(420, 210),
		Parent = root,
	}, { Ui.list("y", if compact then 2 else 6, { VerticalAlignment = Enum.VerticalAlignment.Bottom }) })

	local chipHit = if compact then View.touch else 44 -- the pill stays slim, the area to tap does not
	local chips = Ui.frame({
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, chipHit),
		Parent = purse,
	}, { Ui.list("x", 10) })
	local function chip(order: number, icon: string, onPress: () -> ()): (TextButton, TextLabel)
		local button, body = Ui.pressable(
			{ LayoutOrder = order, Size = UDim2.fromOffset(128, chipHit), Parent = chips },
			onPress
		)
		local label =
			Ui.fit("", 24, { Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -50, 1, 0) }, 3)
		Ui.frame(
			{
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.new(1, 0, 0, 44),
				BackgroundColor3 = Theme.ink,
				BackgroundTransparency = 0.45,
				Parent = body,
			},
			{
				Ui.round(),
				Ui.stroke(2.5, Theme.white, 0.65),
				Icons.view(
					icon,
					{ Position = UDim2.fromOffset(-2, -3), Size = UDim2.fromOffset(50, 50) },
					0.09
				),
				label,
			} :: { any }
		)
		return button, label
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
		for i, boost in Shop.boosts do
			local endsAt = me().boosts[boost.key]
			local c = boostChips[boost.key]
			if not c then
				if not endsAt then
					continue -- not even built before the first one
				end
				local button, label = chip(3 + i, boost.icon, open("premium", "boosts"))
				label.TextColor3 = Color3.fromRGB(255, 240, 130)
				c = { button = button, label = label }
				boostChips[boost.key] = c
			end
			c.button.Visible = endsAt ~= nil
			c.label.Text = Format.time(math.max(0, (endsAt or 0) - Clock.now()))
		end
		local event = State.world.event
		eventLabel.Text = Format.time((if event.id then event.endsAt else event.nextAt) - Clock.now())
		eventLabel.TextColor3 = if event.id then Color3.fromRGB(255, 222, 110) else Theme.white
		local night = State.world.nightMarket
		local known = Facts.met(me()) >= 11 -- weather and night can wait
		nightChip.Visible = night.open and known
		nightLabel.Text = Format.time(night.changesAt - Clock.now())
		local games = if Facts.met(me()) >= 10 then (GamesNotice.ready()) else 0
		if games > 0 and not gamesChip then
			local button, label = chip(3, "trial", function()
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
			local button, label = chip(2, "queens", open("colony", "spells"))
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
		eventChip.Visible = known and (event.id ~= nil or not compact)
		local room = if not compact then 3 elseif carded() then 1 else 2 -- the card reaches over the second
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

	local purseRows: { Frame } = {}
	local function purseRow(order: number, icon: string, size: number, color: Color3): TextLabel
		local label = Ui.label("0", size, {
			Position = UDim2.fromOffset(size * 1.35 + 8, 0),
			Size = UDim2.new(1, -size * 1.35 - 8, 1, 0),
			TextColor3 = color,
		}, 3.5)
		purseRows[order] = Ui.frame({
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, if compact then size + 20 else size * 1.25), -- a phone's need room to press the +
			Parent = purse,
		}, {
			Icons.view(icon, { Size = UDim2.fromOffset(size * 1.35, size * 1.3) }, 0.1) :: GuiObject,
			label,
			strip(false),
		})
		return label
	end
	local amberLabel = purseRow(2, "amber", if compact then 30 else 34, Theme.amber)
	local sugarLabel = purseRow(3, "sugar", if compact then 42 else 50, Theme.sugar)
	observe("me.amber", function(value: number)
		amberLabel.Text = Format.commas(value)
	end)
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
			local hit = if compact then Vector2.one * View.touch else Vector2.new(44, row.Size.Y.Offset)
			local plus = Plus.button(currency :: any, if compact then 34 else 32, hit, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Parent = row,
			})
			local function follow()
				local wide = TextFit.width(label.Text, label.TextSize)
				local x = label.Position.X.Offset + math.ceil((wide + 14) / 14) * 14
				plus.Position = UDim2.new(0, x + 17, 0.5, 0)
			end
			label:GetPropertyChangedSignal("Text"):Connect(follow)
			follow()
		end
	end)
	Motion.flow(sugarLabel, "leaf", 4)
	Motion.flow(amberLabel, "amber", 4)
	sugarLabel.TextColor3, amberLabel.TextColor3 = Theme.white, Theme.white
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

	-- The whole line can be tapped, so the plus itself stays small. On a phone the thumb stick is there, so it stands
	-- behind "Help & More".
	local friendLabel: TextLabel? = nil
	local function paintFriends()
		if friendLabel then
			friendLabel.Text = `Friend Boost: +{math.round((me().derived.friendBoost or 0) * 100)}%`
		end
	end
	local function friendLine(parent: Instance): GuiObject
		local row, body = Ui.pressable({
			Name = "FriendBoost",
			LayoutOrder = 4,
			Size = UDim2.fromOffset(if compact then 230 else 236, if compact then View.touch else 36),
			Parent = parent,
		}, function()
			local player = Players.LocalPlayer :: Player
			local ok = pcall(function()
				SocialService:PromptGameInvite(player)
			end)
			if not ok then
				Bridge.toast:Fire("bad", "Invites aren't available right now")
			end
		end)
		Ui.list("x", 8).Parent = body
		friendLabel = Ui.label("", if compact then 24 else 23, {
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			TextTruncate = Enum.TextTruncate.None,
			LayoutOrder = 1,
			Parent = body,
		}, 2.5)
		paintFriends()
		Ui.frame({
			Name = "Plus",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(34, 34),
			BackgroundColor3 = Theme.tones.leaf.face,
			Parent = body,
		}, {
			Ui.corner(10),
			Ui.stroke(3),
			Ui.label("+", 30, {
				Size = UDim2.fromScale(1, 0.94),
				TextXAlignment = Enum.TextXAlignment.Center,
			}, 2.5),
		})
		return row
	end
	if compact then
		table.insert(moreRows, function(panel)
			if Facts.met(me()) >= Facts.WHOLE then
				friendLine(panel)
			end
		end)
	else
		from(12, friendLine(purse))
	end
	observe("me.derived.friendBoost", paintFriends)

	---------------------------------------------------------------- right column
	local right = Ui.frame({
		Name = "Right",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -MARGIN, 1, -8 - View.jump),
		Size = UDim2.fromOffset(326, 330),
		Parent = root,
	}, {
		Ui.list("y", if compact then 5 else 8, {
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
		}),
	})
	---------------------------------------------------------------- run button, left of Roblox's jump button
	if View.jump > 0 then
		local small = View.jumpSize < 100
		local size = math.floor(View.jumpSize * (if small then 0.8 else 0.7) / View.scale)
		local run = menuButton("speed", "Run", size, "dew", {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(
				1,
				-math.ceil((View.jumpSize * 1.5 + 2) / View.scale),
				1,
				-math.ceil((if small then 24 else 108) / View.scale)
			),
			Parent = root,
		}, function()
			Bridge.sprint:Fire()
		end)
		local ring = Ui.frame({
			Name = "On",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 6,
			Parent = run,
		}, { Ui.corner(18), Ui.stroke(5, Theme.white) })
		Guide.mark("run", run)
		trove:add(Bridge.selected:Connect(function(uid: string?)
			run.Visible = uid == nil -- a tall building card reaches down to it
		end))
		trove:add(Bridge.sprinting:Connect(function(on)
			ring.Visible = on
		end))
	end
	-- On a phone the two stand side by side, drawn half as tall as the area to press.
	local AUTO = 46
	local autoWidth = if compact then 156 else 208
	local function buyLand()
		Bridge.open:Fire(nil)
		Bridge.buyLand:Fire()
	end
	local landTile: TextButton? = nil
	if compact then -- the right side is full on a phone
		local shortcut = menuButton("shovel", "", View.touch, "honey", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -MARGIN - View.touch - 12, 0, 10),
			Parent = root,
		}, buyLand)
		shortcut.Name = "MoreLand"
		Guide.mark("land", shortcut)
		landTile = shortcut
	else
		local moreLand = Ui.button("More Land", "honey", {
			Name = "MoreLand",
			LayoutOrder = 0,
			Size = UDim2.fromOffset(autoWidth, View.touch),
			TextSize = 28,
			Parent = right,
		}, buyLand, Icons.at("shovel", 38))
		Guide.mark("land", moreLand.root)
		from(10, moreLand.root)
	end
	local autoRow = if compact
		then Ui.frame({
			Name = "Auto",
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, View.touch),
			Parent = right,
		}, { Ui.list("x", 8, { HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
		else right
	local autoSell = Ui.button("Auto Sell", "berry", {
		LayoutOrder = 1,
		Size = UDim2.fromOffset(autoWidth - 24, View.touch),
		TextSize = if compact then 22 else 28,
		Parent = autoRow,
	}, open("sell", "auto"))
	local autoCollect = Ui.button("Auto Collect", "berry", {
		LayoutOrder = 2,
		Size = UDim2.fromOffset(autoWidth, View.touch),
		TextSize = if compact then 22 else 28,
		Parent = autoRow,
	}, function()
		if me().passes.auto_collect then
			Bridge.toast:Fire("good", "Auto Collect is emptying your foragers")
		else
			Bridge.open:Fire("shop", { pass = "auto_collect" })
		end
	end)
	if compact then
		for _, button in { autoSell, autoCollect } do
			(button.face.Parent :: Frame).Size = UDim2.new(1, 0, 0, AUTO)
		end
	end
	local function paintAuto()
		local data = me()
		local selling = data.passes.auto_sell == true and (tonumber(data.settings.autoSellAt) or 0) > 0
		autoSell.setTone(if selling then "leaf" else "berry")
		autoCollect.setTone(if data.passes.auto_collect then "leaf" else "berry")
	end
	observe("me.passes", paintAuto)
	observe("me.settings", paintAuto)

	-- the part of the tutorial in which each counter first matters
	local COUNTS = { workers = 2, soldiers = 6, conquered = 7, diggers = 8 }
	local counterSize = if compact then 19 else 26
	local function counter(
		order: number,
		icon: string,
		name: string,
		color: Color3,
		value: string,
		cap: string
	): (Frame, TextLabel)
		local label = Ui.label("", counterSize, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -counterSize * 1.4 - 6, 0, 0),
			Size = UDim2.new(1, -counterSize * 1.4 - 6, 1, 0),
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, 3)
		local row = Ui.frame({
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, counterSize * 1.35),
			Parent = right,
		}, {
			Icons.view(icon, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.fromOffset(counterSize * 1.4, counterSize * 1.35),
			}, 0.12, colonyColor()) :: GuiObject,
			label,
			strip(true),
		})
		if value ~= "workers" then
			observe("me.derived", function(derived: any)
				label.Text = if value == "diggers"
					then Facts.diggers(derived)
					else `{name}: {derived[value]}/{derived[cap]}`
			end)
		end
		from(COUNTS[value], row)
		return row, label
	end
	counter(3, "flag", "Conquered", Color3.fromRGB(255, 122, 104), "conquered", "conquerCap")
	counter(4, "shovel", "Diggers", Color3.fromRGB(255, 218, 84), "diggers", "diggers")
	counter(5, "soldier", "Soldiers", Color3.fromRGB(150, 226, 92), "soldiers", "soldierCap")
	local calm = Color3.fromRGB(120, 208, 250)
	local workerRow, workerLabel = counter(6, "worker", "Workers", calm, "workers", "workerCap")
	-- How many there are and what they are free for; orange when foragers are short of hands. A tap says it in words.
	observe("me.derived", function()
		local text, short = Facts.workforce(me())
		workerLabel.Text = text
		workerLabel.TextColor3 = if short then Theme.tones.honey.face else calm
	end)
	local why = Ui.pressable({
		Name = "WorkersInfo",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(0, 230, 0, if compact then View.touch else 44), -- reaches up over its neighbour
		ZIndex = 6,
		Parent = workerRow,
	}, function()
		local _, short, words = Facts.workforce(me())
		Bridge.did:Fire("workers")
		Bridge.toast:Fire(if short then "bad" else "info", words)
	end)
	why.Name = "WorkersInfo"
	Guide.mark(
		"count:workers",
		why,
		Ui.frame({ -- what one sees of it
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, 270, 1, 0),
			Parent = workerRow,
		})
	)

	local gifts = Ui.frame({
		Name = "Gifts",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -MARGIN, 0, if compact then 158 else View.top + 120), -- a phone: under the goods
		Size = UDim2.fromOffset(460, 130),
		Parent = root,
	}, {
		Ui.list("x", 26, {
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Top,
		}),
	})
	local giftSize = if compact then 78 else 118
	local welcome = menuButton(
		"gift",
		"Claim!",
		giftSize,
		nil,
		{ LayoutOrder = 2, Parent = gifts },
		function()
			Actions.send(nil, function(gift: any)
				Bridge.gift:Fire(gift)
			end, "ClaimWelcome")
		end
	)
	local daily, dailyBadge =
		menuButton("calendar", "Daily", giftSize, nil, { LayoutOrder = 3, Parent = gifts }, open("daily"))
	local starterLive = Store.live("starter_pack") ~= nil
	local boosts: TextButton? = nil
	if Store.live("boost_sugar_15") then -- not even built while there is nothing to sell
		local button = menuButton(
			"speed",
			"Boosts!",
			giftSize,
			nil,
			{ LayoutOrder = 0, Parent = gifts },
			open("premium", "boosts")
		)
		button.Name = "Boosts"
		boosts = button
	end
	local starter = menuButton(
		"starter",
		"",
		giftSize,
		nil,
		{ LayoutOrder = 1, Parent = gifts },
		open("premium", "deals")
	)
	local starterTime = Ui.fit("", 22, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 3),
		Size = UDim2.new(1.3, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 6,
		Parent = starter,
	}, 3)
	Ui.title("Starter Pack!", 21, "gold", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -12),
		Size = UDim2.new(1.3, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 6,
		Parent = starter,
	}, 3)
	-- A phone shows one of them, what is free first, and none beside a card or the boss bar.
	tick(function()
		local left_ = me().createdAt + Shop.STARTER_PACK_WINDOW - Clock.now()
		local crowded = compact and (boss.Visible or carded())
		local function show(button: GuiObject, wanted: boolean)
			button.Visible = wanted and not crowded
			crowded = crowded or compact and wanted
		end
		show(welcome, not me().claims.welcome)
		show(daily, Daily.ready(me(), Clock.now()) and Facts.met(me()) >= 10)
		dailyBadge("!")
		show(starter, left_ > 0 and not me().claims.starter_pack and starterLive)
		starterTime.Text = Format.time(left_)
		if boosts then
			show(boosts, true)
		end
	end)

	---------------------------------------------------------------- hotbar
	local slotSize = if compact then 88 else 96
	local itemSlots = if compact then 3 else 6
	local KIND = if compact then 24 else 14 -- a building's tile is this much taller, for the band that says what sort of building it is
	local hotbar = Ui.frame({
		Name = "Hotbar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset((slotSize + 8) * (3 + itemSlots), slotSize + KIND),
		Parent = root,
	}, {
		Ui.list("x", 8, {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
		}),
	})

	local function slot(
		index: number,
		tone: Color3,
		label: string,
		def: Types.BuildingDef?,
		picture: Frame,
		count: string?,
		onPress: () -> ()
	): TextButton
		local labelTop = def ~= nil
		local tall = slotSize + (if def then KIND else 0)
		local button, body = Ui.pressable(
			{ LayoutOrder = index, Size = UDim2.fromOffset(slotSize, tall), Parent = hotbar },
			onPress
		)
		local band = if def then Kinds.tag(def, slotSize - 8, nil, true) else nil
		local foot = if band then band.Size.Y.Offset else 0
		local plate = Ui.frame({
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.white,
			Parent = body,
		}, {
			Ui.corner(18),
			Ui.stroke(4),
			Ui.gloss(Ui.shade(tone, 0.3), tone, Ui.shade(tone, -0.4)),
			Art.rim(18, 3, 0.35, Ui.shade(tone, 0.6)) :: any,
			lamp(if labelTop then 0.56 else 0.44),
			shelf(17, labelTop),
		})
		Ui.apply(picture, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, if labelTop then 0.48 else 0.44),
			Size = UDim2.fromOffset(slotSize * 0.86, slotSize * 0.86),
			ZIndex = 3,
			Parent = plate,
		})
		-- a building's name may take several lines, over the top of its picture
		Ui.fit(label, if labelTop then 17 else 19, {
			AnchorPoint = Vector2.new(0.5, if labelTop then 0 else 1),
			Position = if labelTop then UDim2.new(0.5, 0, 0, 2) else UDim2.new(0.5, 0, 1, -4),
			Size = UDim2.new(1, -6, 0, if labelTop then math.max(46, Ui.room(label, slotSize - 6)) else 21),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = if labelTop then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center,
			ZIndex = 5,
			Parent = plate,
		}, 2.5)
		if UserInputService.KeyboardEnabled then
			Ui.frame({
				Position = if labelTop then UDim2.new(0, 5, 1, -29 - foot) else UDim2.fromOffset(5, 5),
				Size = UDim2.fromOffset(24, 24),
				BackgroundColor3 = Theme.ink,
				BackgroundTransparency = 0.25,
				ZIndex = 5,
				Parent = plate,
			}, {
				Ui.corner(8),
				Ui.label(tostring(index), 18, {
					Size = UDim2.fromScale(1, 1),
					TextColor3 = Theme.white,
					TextXAlignment = Enum.TextXAlignment.Center,
				}),
			})
		end
		if band then
			Ui.apply(band, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -3),
				Size = UDim2.new(1, -8, 0, foot),
				ZIndex = 5,
				Parent = plate,
			})
		end
		if count then
			Ui.label(count, 22, {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -7, 1, -5 - foot),
				Size = UDim2.fromOffset(60, 24),
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 5,
				Parent = plate,
			}, 2.5)
		end
		return button
	end
	local stash = slot(1, Theme.tones.dew.face, "Stash", nil, Icons.view("stash"), nil, open("inventory"))
	local mandibles = slot(2, Theme.tones.honey.face, "Move", nil, Icons.view("mandibles"), nil, function()
		Bridge.open:Fire(nil)
		Bridge.hammer:Fire(true)
	end)
	local swarm = slot(
		3,
		Theme.tones.leaf.face,
		"Army",
		nil,
		Icons.view("swarm", nil, nil, colonyColor()),
		nil,
		function()
			Bridge.open:Fire("colony", Guide.wanted("colony") or "map") -- a lesson has a place in mind
		end
	)

	Guide.mark("menu:stash", stash)
	Guide.mark("menu:swarm", swarm)

	local itemButtons: { TextButton } = {}
	local itemKey = ""
	local function paintItems()
		local data = me()
		local tools = Facts.tools(data) -- until Move and Army are there, buildings take their places
		local ids = Facts.hotbar(data, itemSlots + 2 - tools, Guide.item)
		local key = `{tools} `
		for _, id in ids do
			key ..= `{id}:{data.inventory[id]} `
		end
		if key == itemKey then
			return
		end
		itemKey = key
		for _, button in itemButtons do
			button:Destroy()
		end
		table.clear(itemButtons)
		for i, id in ids do
			local def = Buildings.byId[id]
			local button = slot(
				1 + tools + i,
				Rarity.color[def.rarity],
				def.name,
				def,
				Model3D.building(id, colonyColor()),
				"x" .. data.inventory[id],
				function()
					Bridge.open:Fire(nil)
					Bridge.place:Fire(id)
				end
			)
			table.insert(itemButtons, button)
			Guide.mark("item:" .. id, button)
		end
	end
	observe("me.inventory", paintItems)
	local wanted: string?, known_ = nil, Facts.tools(me())
	tick(function()
		if Guide.item ~= wanted or Facts.tools(me()) ~= known_ then
			wanted, known_ = Guide.item, Facts.tools(me())
			paintItems()
		end
	end)
	observe("me.settings", paintItems)

	-- What the foragers made, at the edge: over the wallet, or on a phone between the top buttons and the right column
	local goods = Goods.mount(trove)
	goods.root.AnchorPoint = if compact then Vector2.new(1, 0) else Vector2.new(0, 1)
	goods.root.Position = if compact
		then UDim2.new(1, -MARGIN, 0, 82)
		else UDim2.new(0, MARGIN, 1, -8 - purse.Size.Y.Offset - 6)
	goods.root.Parent = root

	---------------------------------------------------------------- the next goal
	-- It lies over the goods. A phone has the thumbstick there, so there it is under the buttons at the top.
	-- The round button on its edge folds it into a pill with the picture, the count and the reward. It never goes away:
	-- the pill stirs when there is progress, and unfolds by itself once there is something to claim.
	local WIDE, CLAIM, PILL = if compact then 376 else 400, 300, 184
	local TALL, PILL_TALL = 62, 38
	local HIT = math.max(View.touch, TALL)
	local small = me().settings.goalSmall == true
	local peekUntil = 0
	local reached = false
	local form = ""
	local goalText = Ui.fit("", 25, { ZIndex = 3 }, 3)
	local goalWhy = Ui.fit("", 20, { Name = "Why", TextColor3 = Theme.spark, ZIndex = 3 }, 2.5)
	local goalCount = Ui.fit("", 24, { ZIndex = 3 }, 3)
	local goalIcon = Ui.frame({
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 6, 0.5, 0),
		Size = UDim2.fromOffset(42, 42),
		ZIndex = 3,
	})
	local goalAmber =
		Ui.label("", 24, { Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -28, 1, 0) }, 3)
	local goalPrize = Ui.frame({
		Name = "Prize",
		Position = UDim2.fromOffset(98, 0),
		Size = UDim2.new(1, -98, 1, 0),
		ZIndex = 3,
	}, {
		Ui.frame({ -- drawn flat: the real picture is made of sixty objects
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, 14, 0.5, 0),
			Size = UDim2.fromOffset(17, 17),
			Rotation = 45,
			BackgroundColor3 = Theme.white,
		}, {
			Ui.corner(4),
			Ui.stroke(3),
			Ui.gloss(Theme.tones.honey.light, Theme.amber, Theme.tones.honey.lip),
		}) :: GuiObject,
		goalAmber,
	})
	local goalFill = Ui.frame({
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.white,
		ZIndex = 2,
	}, { Ui.corner(18), Ui.gloss(Theme.tones.leaf.light, Theme.tones.leaf.face, Theme.tones.leaf.lip) })
	Motion.stripes(goalFill, 18)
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
	-- The area to tap is as tall as any button, the panel itself is not.
	local goalButton, goalBody = Ui.pressable({
		Name = "Goal",
		AnchorPoint = if compact then Vector2.new(0.5, 0) else Vector2.new(0, 1),
		Position = if compact
			then UDim2.new(0.5, 0, 0, below - (HIT - TALL) / 2)
			else goods.root.Position - UDim2.fromOffset(
				0,
				goods.root.Size.Y.Offset + 8 - (HIT - TALL) / 2
			),
		Visible = false,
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
	local goalPlate = Ui.frame(
		{
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundColor3 = Theme.soilDark,
			BackgroundTransparency = 0.15,
			Parent = goalBody,
		},
		{
			Ui.corner(18),
			Ui.stroke(4),
			goalScale,
			goalFill,
			goalIcon,
			goalText,
			goalWhy,
			goalCount,
			goalPrize,
		} :: { any }
	)
	local goalRim = Art.rim(18, 3, 0.45, Theme.tones.honey.light)
	goalRim.ZIndex = 3
	goalRim.Parent = goalPlate
	local goalShine: Frame? = nil -- only there while something waits to be claimed
	local function shine(on: boolean)
		if goalShine and not on then
			goalShine:Destroy()
			goalShine = nil
		elseif on and not goalShine then
			local around = Ui.frame({ -- the dark outline stays in sight
				Position = UDim2.fromOffset(-4, -4),
				Size = UDim2.new(1, 8, 1, 8),
			}, { Ui.corner(22), Ui.glow(4, "gold") })
			local new = Ui.frame({
				Name = "Shine",
				Size = UDim2.fromScale(1, 1),
				ZIndex = 4,
				Parent = goalPlate,
			}, { around })
			Motion.glint(new, 18, 2.4)
			goalShine = new
		end
	end
	local foldMark = Ui.label("", 30, {
		Size = UDim2.fromScale(1, 0.92),
		TextXAlignment = Enum.TextXAlignment.Center,
	}, 2.5)
	local foldButton, foldBody = Ui.pressable({
		Name = "GoalSize",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(View.touch, View.touch),
		ZIndex = 5,
		Parent = goalBody,
	}, function()
		fold(form == "open")
	end)
	Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = Theme.tones.dew.face,
		Parent = foldBody,
	}, { Ui.round(), Ui.stroke(3), foldMark })
	local goalPop = Motion.spring(goalPlate, 1, 2.6, 0.3, function(value)
		goalScale.Scale = math.max(0.6, value)
	end)
	local goalSize = Motion.spring(goalButton, WIDE, 3, 0.7, function(width)
		goalButton.Size = UDim2.fromOffset(width, HIT)
		local tall_ = PILL_TALL + (TALL - PILL_TALL) * math.clamp((width - PILL) / (WIDE - PILL), 0, 1)
		goalPlate.Size = UDim2.new(1, 0, 0, tall_)
	end)
	local wider = 0 -- room for a count like 150/500
	function shape()
		local now = if not small or os.clock() < peekUntil then "open" elseif reached then "claim" else "pill"
		goalText.Size = UDim2.new(
			1,
			if reached then -66 else -132 - wider,
			if reached then 1 else 0,
			if reached then -8 else 32
		)
		goalWhy.Position = UDim2.fromOffset(52, 33)
		goalWhy.Size = UDim2.new(1, -132 - wider, 0, 26)
		goalWhy.Visible = now == "open" and not reached
		goalText.TextXAlignment = if reached then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
		goalText.Visible = reached or now == "open"
		goalCount.Visible = not reached
		goalPrize.Visible = now == "pill"
		goalPrize.Position = UDim2.fromOffset(98 + wider, 0)
		goalPrize.Size = UDim2.new(1, -98 - wider, 1, 0)
		shine(reached)
		if reached and GuiService.SelectedObject == (foldButton :: GuiObject) then
			GuiService.SelectedObject = goalButton
		end
		foldButton.Visible = not reached
		if now == form then
			return
		end
		local width = if now == "open" then WIDE elseif now == "claim" then CLAIM else PILL + wider
		if form == "" then
			goalSize.set(width)
		else
			goalSize.to(width)
		end
		form = now
		foldMark.Text = if now == "pill" then "+" else "-"
		goalCount.Position = if now == "pill"
			then UDim2.fromOffset(50, 4)
			else UDim2.new(1, -78 - wider, 0, 4)
		goalCount.Size = UDim2.new(0, (if now == "pill" then 44 else 56) + wider, 1, -8)
		goalCount.TextXAlignment = if now == "pill"
			then Enum.TextXAlignment.Center
			else Enum.TextXAlignment.Right
	end
	goalText.Position = UDim2.fromOffset(52, 4)
	local goalId, most = "", 0
	local CHEER, doneAt = 1.5, 0 -- so long it says that it is done, then the Amber comes by itself
	local roomy = true -- nothing opened over the goal's place
	if compact then -- close under the buttons, or under the line about what goes on
		tick(function()
			local line = if message.Visible and message.Text ~= "" then 34 else 8
			goalButton.Position = UDim2.new(0.5, 0, 0, below + line - (HIT - TALL) / 2)
		end)
	end
	tick(function()
		local goal = if lesson then nil else nextGoal()
		goalButton.Visible = goal ~= nil
			and not (compact and boss.Visible)
			and roomy
			and not (compact and more.panel() ~= nil)
		if not goal then
			return
		end
		local have = math.clamp(goal.have(me()), 0, goal.need)
		if goal.id ~= goalId then
			goalId = goal.id
			most = have
			reached = false
			wider = if goal.need >= 100 then 36 else 0
			form = "" -- shaped anew
			goalAmber.Text = tostring(goal.amber)
			Ui.clear(goalIcon)
			Icons.view(goal.icon, { Parent = goalIcon }, nil, colonyColor())
		end
		local done = have >= goal.need and goal.amber > 0
		if done and not reached then
			doneAt = os.clock()
			Motion.burst(goalPlate, Theme.spark, 18)
			Bridge.sound:Fire("notify")
		end
		if have > most then -- only a new best stirs it, not every soldier lost and raised again
			most = have
			goalPop.kick(2)
			Motion.sweep(goalPlate, 18)
		end
		reached = done
		if done and os.clock() - doneAt > CHEER and not Motion.menu then
			claimGoal(goal) -- half of the players never found out that they had to press it
		end
		goalText.Text = if done then `Done! +{goal.amber} Amber` else goal.text
		goalWhy.Text = goal.why
		goalCount.Text = if goal.amber == 0 then `{have}%` else `{Format.short(have)}/{goal.need}`
		goalFill.Size = UDim2.fromScale(have / goal.need, 1)
		goalFill.Visible = have > 0
		shape()
	end)

	from(4, travel, Vector2.new(0, -160))
	from(10, message)
	from(MENUS, left, Vector2.new(-360, 0))
	if landTile then
		from(10, landTile, Vector2.new(0, -160))
	end
	from(9, chips) -- for new-player protection; the other ones wait, see above
	from(5, purseRows[2])
	from(11, autoSell.root)
	from(11, autoCollect.root)
	from(9, stash)
	from(9, mandibles, Vector2.new(0, 160)) -- both at once, so that no key ever changes its meaning
	from(9, swarm, Vector2.new(0, 160))

	-- The building card opens on the right, so what lives there steps aside.
	-- So does it all for the leaderboard on a phone, which opens over the same place.
	local selected, crowded = false, false
	local mode: string? = nil
	from(9, fight.root, Vector2.new(0, -160))
	table.insert(ticks, function()
		local shown = stage() >= 9 and not crowded and mode == nil and not (compact and more.panel() ~= nil)
		fight.root.Visible = shown
		local two = plan ~= nil and plan.act == "retreat"
		watch.root.Visible = shown and two
		-- the pair stands in the middle as the one does
		local wide_ = if two then fightWide - 60 else fightWide
		local aside = if two then (watch.root.Size.X.Offset + 10) / 2 else 0
		fight.root.Size = UDim2.fromOffset(wide_, fight.root.Size.Y.Offset)
		fight.root.Position = UDim2.new(0.5, -aside, 0, fightTop)
		watch.root.Position = UDim2.new(0.5, wide_ / 2 - aside + 10, 0, fightTop)
	end)
	watch.root.Visible = false
	from(9, gifts, Vector2.new(0, -260), function()
		return not crowded
	end)
	local function makeRoom()
		ranking.fold(selected or Motion.menu) -- a window lies over half of it
		crowded = selected or (compact and ranking.open())
		right.Visible = not crowded
		hotbar.Visible = not selected or not compact
		local part = if lesson then lesson.part else Facts.met(me())
		roomy = not crowded or not compact
		message.Visible = roomy and part >= 10 and not (compact and Chat.bottom()) -- the chat reaches into it
		-- the last steps of the tutorial show the player's Power there, and it stays
		local told = if lesson then lesson.key == "power" or stage() == MENUS else part >= 9
		ranking.force(lesson ~= nil and lesson.key == "power")
		local ranked = told and (not selected or not compact)
		if ranked and lesson and not ranking.root.Visible then
			Motion.arrive(ranking.root, Vector2.new(0, -160))
		end
		ranking.root.Visible = ranked
		gifts.Visible = not crowded and lesson == nil
		if not compact then
			gifts.Position = UDim2.new(1, -MARGIN, 0, 10 + ranking.height() + 28)
		end
	end
	trove:add(Bridge.selected:Connect(function(uid: string?)
		selected = uid ~= nil
		makeRoom()
	end))
	table.insert(ticks, function()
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
			reveal(first)
		end
	end
	follow(true)
	table.insert(ticks, follow)
	trove:add(Bridge.mode:Connect(function(value: string?)
		mode = value
	end))
	-- Building needs the place for its own bar.
	table.insert(ticks, function()
		local early = lesson ~= nil and lesson.part < 4
		goods.show(mode == nil and not early and not (compact and crowded))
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
	Motion.arrive(left, Vector2.new(-360, 0), 0.06)
	Motion.arrive(ranking.root, Vector2.new(0, -160), 0.1)
	Motion.arrive(gifts, Vector2.new(0, -260), 0.16)
	Motion.arrive(purse, Vector2.new(-420, 0), 0.12)
	Motion.arrive(right, Vector2.new(340, 0), 0.12)
	Motion.arrive(hotbar, Vector2.new(0, 160), 0.18)
	return {
		-- Sugar cubes pour from the middle of the screen into the wallet.
		collect = function()
			local corner_ = purse.Position
			local landed = 0
			Motion.fly(
				root,
				Vector2.new(View.width * 0.5, View.height * 0.45),
				Vector2.new(corner_.X.Offset + 34, View.height - 70),
				12,
				function()
					return Ui.frame({
						Size = UDim2.fromOffset(30, 30),
						BackgroundColor3 = Theme.white,
						ZIndex = 30,
					}, {
						Ui.corner(7),
						Ui.stroke(3),
						Ui.gradient(Theme.white, Color3.fromRGB(206, 224, 255)),
					})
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
