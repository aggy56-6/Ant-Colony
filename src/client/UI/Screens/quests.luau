--!strict
-- Everything that pays Amber for playing: daily quests, hourly quests and lifetime challenges, a tab each.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Bonus = require(Shared.Config.Bonus)
local Buildings = require(Shared.Config.Buildings)
local Challenges = require(Shared.Config.Challenges)
local Game = require(Shared.Config.Game)
local Hourly = require(Shared.Config.Hourly)
local Quests = require(Shared.Config.Quests)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Facts = require(UI.Facts)
local Cards = require(UI.Cards)
local Marks = require(UI.Marks)
local Model3D = require(UI.Model3D)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP = 14 -- between two slabs, where the light shows
-- What each kind of quest is about
local KINDS: { [string]: string } = {
	collect = "stash",
	build = "shovel",
	kill = "mandibles",
	capture = "flag",
	hold = "shield",
	earn = "sugar",
	buy = "shop",
	research = "research",
	play = "clock",
	allied = "allies",
	bossDamage = "event",
	crumbs = "m:crumbs",
	honeydew = "m:honeydew",
	forager = "worker",
	barracks = "soldier",
	decor = "flower",
	TwigCamp = "twig",
	FlowerLab = "flower",
	Picnic = "picnic",
	Home = "home",
}
-- The colour of how hard a quest is
local HARD: { [string]: string } = { Easy = "leaf", Medium = "dew", Hard = "berry", Insane = "plum" }
local GEMS = 6 -- fly to the wallet with every claim

---------------------------------------------------------------- shared pieces

-- Amber jumping from a claimed button to the wallet above.
local function cheer(ctx: Window.Context, button: Ui.Button, amber: number, text: string?)
	Bridge.sound:Fire("reward")
	Bridge.toast:Fire("reward", text or `+{amber} Amber`)
	local body = ctx.body
	local scale = body.AbsoluteSize.X / ctx.width
	if amber <= 0 or scale <= 0 or not button.root.Parent then
		return
	end
	local from = (button.root.AbsolutePosition + button.root.AbsoluteSize / 2 - body.AbsolutePosition) / scale
	Motion.fly(body, from, Vector2.new(ctx.width - 210, -64), math.min(GEMS, amber), function()
		return Marks.at("amber", 40, { ZIndex = 30 })
	end, function()
		Bridge.sound:Fire("coin")
	end)
end

type Track = {
	icon: string, -- where no building waits
	picture: GuiObject?, -- of the building that waits at its end
	rarity: string?,
	title: string,
	done: number,
	size: number,
	unit: string,
	beads: boolean?, -- one block for each step in place of a bar
	ready: boolean,
	claimed: boolean?,
	button: string?,
	press: (Ui.Button) -> (),
}
local ASIDE = 190 -- the button at the right
local ICON = 100 -- the picture at the left of a slab on an upright phone, which is taller than wide there
-- Height of the slab, and of a quest: upright the words have a line for themselves.
local function slab(): number
	return View.touch + (if View.upright then 52 else 30)
end
local function tallOf(): number
	return View.touch + (if View.upright then 54 else 24)
end
-- The slab at the top of a tab: what all of it together pays.
local function track(ctx: Window.Context, parent: Instance, height: number, t: Track)
	local card = Art.banner({ width = ctx.width - 10, height = height })
	card.Position = UDim2.fromOffset(5, 4)
	card.Parent = parent
	local left = 18
	local upright = View.upright
	local wide = if upright then ICON else height
	local picture = t.picture
	if picture then
		left = wide + 26
		Ui.apply(Art.den(if t.rarity then Cards.tint(t.rarity) else Theme.bands[4], wide, height - 16, 12), {
			Position = UDim2.fromOffset(12, 8),
			Parent = card,
		})
		Ui.apply(picture, {
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.fromOffset(wide, height - 18),
			ZIndex = 4,
			Parent = card,
		})
	else
		left = wide + 14
		Art.hole(t.icon, wide, height, nil, { ZIndex = 4, Parent = card })
	end
	Ui.fit(t.title, 32, {
		Position = UDim2.fromOffset(left, 8),
		Size = UDim2.new(1, -left - ASIDE - (if upright then 0 else 230), 0, 38),
		TextColor3 = Theme.amber,
		ZIndex = 4,
		Parent = card,
	})
	local room: Ui.Props = {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, left, 1, -14),
		Size = UDim2.new(1, -left - ASIDE - 18, 0, if t.beads then 18 else 34),
		ZIndex = 4,
		Parent = card,
	}
	if t.beads then
		local row = Ui.frame(room, { Ui.list("x", 8) })
		for step = 1, t.size do
			Ui.frame({
				LayoutOrder = step,
				Size = UDim2.new(1 / t.size, -8, 1, 0),
				BackgroundColor3 = if step <= t.done then Theme.light else Theme.paperEdge,
				Parent = row,
			})
		end
	else
		Art.meter(Theme.light, room, 20)
			.set(t.done / t.size, `{math.min(t.done, t.size)} / {t.size} {t.unit}`)
	end
	Ui.button(t.button or (if t.claimed then "Claimed" else "Claim"), "leaf", {
		Name = if t.ready then "Glint" else "Wait",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(160, View.touch + 4),
		TextSize = 27,
		ZIndex = 5,
		Parent = card,
	}, t.press).setEnabled(t.ready)
end

-- Amber and how much of it, ending at `right` pixels from the right edge.
local function pay(card: Frame, amber: number, right: number, y: UDim?)
	local middle = y or UDim.new(0.5, 0)
	Marks.at("amber", 30, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(UDim.new(1, -right - 52), middle),
		Parent = card,
	})
	Ui.fit(tostring(amber), 28, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(UDim.new(1, -right), middle),
		Size = UDim2.fromOffset(44, 32),
		Parent = card,
	})
end

type Row = {
	order: number,
	height: number,
	icon: string,
	tone: string?,
	text: string,
	amber: number,
	state: "claimed" | "ready" | "open",
	note: string?, -- in place of a button that has nothing to do
	press: ((Ui.Button) -> ())?,
	tier: string?, -- how hard it is
}
-- One quest: its picture, words, a thin bar, Amber and a button. Returns the bar.
local function row(parent: Instance, r: Row): Ui.Bar
	local ready, over = r.state == "ready", r.state == "claimed"
	local upright = View.upright
	local wide = if upright then ICON else r.height
	local left = wide + 14
	local bar = Art.meter(if ready then Theme.amber elseif over then Theme.soilLight else Theme.light, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, left, 1, -14),
		Size = UDim2.new(1, -left - 298, 0, 34),
	})
	local card = Ui.card({
		LayoutOrder = r.order,
		Size = UDim2.new(1, -10, 0, r.height),
		BackgroundColor3 = Art.earth,
		Parent = parent,
	}, {
		Art.hole(r.icon, wide, r.height, if over then "stone" else r.tone) :: GuiObject,
		Ui.fit(r.text, 26, {
			Position = UDim2.new(0, left, 0, if upright then 8 else (r.height - 74) / 2),
			Size = UDim2.new(1, -left - (if upright then 12 else 422), 0, 32),
			TextColor3 = if over then Theme.textDim else Theme.text,
		}) :: GuiObject,
		bar.root,
	})
	if r.tier then -- on the foot of the picture
		local tone = Theme.tones[HARD[r.tier] or "stone"]
		local tall = math.max(17, View.least) + 5
		Ui.fit(r.tier, tall - 5, {
			Name = "Tier",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromOffset(0, r.height),
			Size = UDim2.fromOffset(wide, tall),
			BackgroundColor3 = if over then Theme.tones.stone.lip else tone.lip,
			BackgroundTransparency = 0,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 5,
			Parent = card,
		})
	end
	local middle = if upright then UDim.new(1, -View.touch / 2 - 8) else UDim.new(0.5, 0)
	pay(card, r.amber, 182, middle)
	local place = {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(UDim.new(1, -12), middle),
		Size = UDim2.fromOffset(150, View.touch),
		Parent = card,
	} :: Ui.Props
	local press = r.press
	if press then
		place.TextSize = 25
		Ui.button(if over then "Claimed" elseif ready then "Claim" else "Not yet", "leaf", place, press)
			.setEnabled(ready)
	else
		place.Size = UDim2.fromOffset(150, 56)
		place.TextXAlignment = Enum.TextXAlignment.Center
		place.TextYAlignment = Enum.TextYAlignment.Center
		place.TextColor3 = Theme.textDim
		Ui.body(r.note or "", 20, place)
	end
	return bar
end

-- A line in the corner of the top slab, and the list below it. Returns the line, the list and where the list starts.
local function under(ctx: Window.Context, height: number): (TextLabel, ScrollingFrame, number)
	local upright = View.upright
	local line = Ui.fit("", 21, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -ASIDE - 24, 0, if upright then 50 else 16),
		Size = UDim2.fromOffset(if upright then ctx.width - ASIDE - 24 - ICON - 19 else 220, 26),
		TextColor3 = Theme.textDim,
		TextXAlignment = if upright then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
		ZIndex = 6,
		Parent = ctx.body,
	})
	local top = height + 10
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -top),
		Parent = ctx.body,
	}, { Ui.list("y", GAP), Ui.pad(5, 5, 8, 5) })
	return line, listing, top
end

local function amount(have: number, target: number): string
	return `{Format.short(math.min(have, target))} / {Format.short(target)}`
end

---------------------------------------------------------------- daily

local function daily(ctx: Window.Context)
	local height = slab()
	local head = Ui.frame({ Size = UDim2.new(1, 0, 0, height), Parent = ctx.body })
	local reset, listing = under(ctx, height)
	ctx.tick(function()
		reset.Text = `New quests in {Format.time(86400 - Clock.now() % 86400)}`
	end)

	local function paintTrack()
		Ui.clear(head)
		local quests = State.me.quests
		local size = Game.QUEST_TIER_SIZE
		local tier = Quests.tiers[quests.tierClaimed % #Quests.tiers + 1]
		local progress = quests.completed - quests.tierClaimed * size
		local building = if tier.building then Buildings.get(tier.building) else nil
		track(ctx, head, height, {
			icon = "amber",
			picture = if building then Model3D.building(building.id, Cards.colonyColor()) else nil,
			rarity = if building then building.rarity else nil,
			title = `{size} quests: {if building then building.name else `+{tier.amber} Amber`}`,
			done = progress,
			size = size,
			unit = "quests",
			beads = true,
			ready = progress >= size,
			press = function(button)
				Actions.send(button, function()
					cheer(
						ctx,
						button,
						tier.amber or 0,
						if building then `{building.name} is in your Stash` else nil
					)
				end, "ClaimQuestTier")
			end,
		})
	end

	local rowHeight = tallOf()
	local bars: { [number]: Ui.Bar } = {}
	local function paintBar(i: number)
		local slot = State.me.quests.slots[i]
		local target = Quests.byId[slot.id].target
		bars[i].set(slot.progress / target, amount(slot.progress, target))
	end
	local quests = Ui.frame({
		LayoutOrder = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Parent = listing,
	}, { Ui.list("y", GAP) })
	local function paintRows()
		Ui.clear(quests)
		table.clear(bars)
		for i, slot in State.me.quests.slots do
			local def = Quests.byId[slot.id]
			if not def then
				continue
			end
			local done = slot.progress >= def.target
			local group = if slot.claimed then 200 elseif done then 0 else 100
			bars[i] = row(quests, {
				order = group + i,
				height = rowHeight,
				icon = KINDS[def.filter or ""] or KINDS[def.metric] or "quests",
				text = Facts.questText(def),
				tier = def.difficulty,
				amber = Facts.questAmber(State.me, def.amber),
				state = if slot.claimed then "claimed" elseif done then "ready" else "open",
				press = function(button)
					Actions.send(button, function(result: any)
						cheer(ctx, button, result.amber)
					end, "ClaimQuest", i)
				end,
			})
			paintBar(i)
		end
	end
	-- Progress ticks up several times a second in a fight. Rows are rebuilt only when a button on one changes, so a press
	-- is never lost to a rebuild.
	local trackShown, rowsShown = "", ""
	ctx.observe("me.quests", function()
		local mine = State.me.quests
		local trackNow = `{mine.completed}/{mine.tierClaimed}`
		if trackNow ~= trackShown then
			trackShown = trackNow
			paintTrack()
		end
		local rowsNow = ""
		for _, slot in mine.slots do
			local def = Quests.byId[slot.id]
			rowsNow ..= `{slot.id}/{slot.claimed}/{def ~= nil and slot.progress >= def.target};`
		end
		if rowsNow ~= rowsShown then
			rowsShown = rowsNow
			paintRows()
		else
			for i in bars do
				paintBar(i)
			end
		end
	end)

	-- What pays by itself, so there is nothing to press.
	ctx.later(function()
		Art.section("More every day", nil, { LayoutOrder = 2, Parent = listing })
		local extras = Ui.frame({
			LayoutOrder = 3,
			Size = UDim2.new(1, 0, 0, rowHeight * 2 + GAP),
			Parent = listing,
		}, { Ui.list("y", GAP) })
		local shown = ""
		local function paint()
			local mine = State.me.bonus
			local fresh = mine.day == Clock.now() // 86400
			local land, drops = fresh and mine.land, if fresh then mine.drops else 0
			local now = `{land}/{drops}`
			if now == shown then
				return
			end
			shown = now
			Ui.clear(extras)
			row(extras, {
				order = 1,
				height = rowHeight,
				icon = "flag",
				text = "Capture a place",
				amber = Bonus.FIRST_LAND,
				state = if land then "claimed" else "open",
				note = if land then "Paid today!" else "Paid at once",
			}).set(if land then 1 else 0, if land then "1 / 1" else "0 / 1")
			local most = Bonus.drops.perDay
			row(extras, {
				order = 2,
				height = rowHeight,
				icon = "amber",
				text = "Run to the amber that falls on your land",
				amber = 1,
				state = if drops >= most then "claimed" else "open",
				note = if drops >= most then "All found today!" else "1 to 5 each",
			}).set(drops / most, `{drops} / {most} today`)
		end
		ctx.tick(paint)
	end)
end

---------------------------------------------------------------- hourly

local function hourly(ctx: Window.Context)
	local height = slab()
	local head = Ui.frame({ Size = UDim2.new(1, 0, 0, height), Parent = ctx.body })
	local reset, listing, top = under(ctx, height)
	ctx.tick(function()
		local left = Hourly.SECONDS - Clock.now() % Hourly.SECONDS
		reset.Text = `New quests in {Format.time(left)}`
		reset.TextColor3 = if left < 300 then Theme.tones.honey.light else Theme.textDim
	end)
	local tall = if View.upright
		then tallOf()
		else math.clamp(
			math.floor((ctx.height - top - 20) / Hourly.COUNT) - GAP,
			View.touch + 24,
			View.touch + 40
		)
	local bars: { Ui.Bar } = {}
	local function paint()
		local mine = State.me.hourly
		local done = 0
		for _, slot in mine.slots do
			done += if Hourly.done(slot) then 1 else 0
		end
		Ui.clear(head)
		local all = Hourly.allDone(mine.slots)
		local bonus = Facts.questAmber(State.me, Hourly.BONUS)
		track(ctx, head, height, {
			icon = "clock",
			title = `All of them: +{bonus} Amber`,
			done = done,
			size = math.max(1, #mine.slots),
			unit = "done",
			beads = true,
			ready = all and not mine.bonus,
			claimed = mine.bonus,
			press = function(button)
				Actions.send(button, function(result: any)
					cheer(ctx, button, result.amber)
				end, "ClaimHourlyBonus")
			end,
		})
		Ui.clear(listing)
		table.clear(bars)
		for i, slot in mine.slots do
			local def = Hourly.byId[slot.id]
			if def then
				bars[i] = row(listing, {
					order = i,
					height = tall,
					icon = if slot.arg then "m:" .. slot.arg else def.icon,
					tone = def.tone,
					text = Facts.hourlyText(slot),
					amber = Facts.questAmber(State.me, def.amber),
					state = if slot.claimed then "claimed" elseif Hourly.done(slot) then "ready" else "open",
					press = function(button)
						Actions.send(button, function(result: any)
							cheer(ctx, button, result.amber)
						end, "ClaimHourly", i)
					end,
				})
			end
		end
	end
	local shown = ""
	ctx.observe("me.hourly", function()
		local mine = State.me.hourly
		local now = `{mine.hour}/{mine.bonus}`
		for _, slot in mine.slots do
			now ..= `/{slot.claimed}{Hourly.done(slot)}`
		end
		if now ~= shown then
			shown = now
			paint()
		end
		for i, slot in mine.slots do
			if bars[i] then
				bars[i].set(slot.progress / slot.target, amount(slot.progress, slot.target))
			end
		end
	end)
end

---------------------------------------------------------------- challenges

type Card = { set: () -> (), key: () -> string, paint: () -> () }

local function challenge(
	ctx: Window.Context,
	parent: Instance,
	c: Challenges.Challenge,
	width: number,
	height: number
): Card
	local holder = Ui.frame({ Size = UDim2.fromOffset(width, height), Parent = parent })
	local bar: Ui.Bar? = nil
	local function state(): (number, number, number)
		local waiting, amber = Challenges.waiting(State.me, c)
		return State.me.challenges.claimed[c.id] or 0, waiting, amber
	end
	local self = {} :: Card
	function self.key(): string
		local paid, waiting = state()
		return `{paid}/{waiting}`
	end
	function self.set()
		local paid, waiting = state()
		if bar then
			local goal = c.steps[math.min(#c.steps, paid + math.max(1, waiting))]
			local have = c.have(State.me)
			bar.set(have / goal, if paid >= #c.steps then "All done!" else amount(have, goal))
		end
	end
	function self.paint()
		Ui.clear(holder)
		local paid, waiting, amber = state()
		local over = paid >= #c.steps
		local ready = waiting > 0
		local step = math.min(#c.steps, paid + math.max(1, waiting))
		holder.LayoutOrder = (if ready then 0 elseif over then 2 else 1) * 100
			+ table.find(Challenges.list, c) :: number
		local PIP, foot, left = 12, if ready then 178 else 112, if View.compact then 92 else 104
		local card = Ui.card({
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Art.earth,
			Parent = holder,
		}, {
			Art.hole(c.icon, left - 14, height, if over then "stone" else c.tone) :: GuiObject,
			Ui.fit(c.name, 27, {
				Position = UDim2.fromOffset(left, 8),
				Size = UDim2.new(1, -left - 28 - #c.steps * (PIP + 5), 0, 31),
				TextColor3 = if over then Theme.textDim else Theme.text,
			}) :: GuiObject,
			Ui.body(Facts.challengeText(c, step), 21, {
				Position = UDim2.fromOffset(left, 40),
				Size = UDim2.new(1, -left - (if View.upright and ready then 178 else 12), 0, 26),
				TextColor3 = Theme.textDim,
			}),
		})
		for i = 1, #c.steps do -- a block for each step: paid ones light, the ones to claim amber
			Ui.frame({
				Position = UDim2.new(1, -14 - (#c.steps - i + 1) * (PIP + 5), 0, 18),
				Size = UDim2.fromOffset(PIP, PIP),
				BackgroundColor3 = if i <= paid
					then Theme.light
					elseif i <= paid + waiting then Theme.amber
					else Theme.paperEdge,
				Parent = card,
			})
		end
		local b = Art.meter(if ready then Theme.amber elseif over then Theme.soilLight else Theme.light, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, left, 1, -14),
			Size = UDim2.new(1, -left - foot - (if over then -84 else 0), 0, 34),
			Parent = card,
		})
		bar = b
		if ready then
			Ui.button(`Claim {amber}`, "leaf", {
				Name = "Glint",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -10, 1, -8),
				Size = UDim2.fromOffset(154, View.touch - (if View.compact then 6 else 0)),
				TextSize = 25,
				ZIndex = 4,
				Parent = card,
			}, function(button)
				Actions.send(button, function(result: any)
					cheer(ctx, button, result.amber, `{c.name}: +{result.amber} Amber`)
				end, "ClaimChallenges", c.id)
			end)
		elseif not over then
			local corner = Ui.frame({
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, 0, 1, -8),
				Size = UDim2.fromOffset(110, 34),
				Parent = card,
			})
			pay(corner, Challenges.AMBER[step], 10)
		end
		self.set()
	end
	return self
end

local function lifetime(ctx: Window.Context)
	local height = slab()
	local head = Ui.frame({ Size = UDim2.new(1, 0, 0, height), Parent = ctx.body })
	local top = height + 10
	local upright = View.upright -- one under the other there, and lower
	local width = if upright then ctx.width - 24 else math.floor((ctx.width - 22 - GAP) / 2)
	local tall = View.touch + (if upright then 48 else 70)
	if not View.compact then
		tall = 126
	end
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -top),
		Parent = ctx.body,
	}, { Ui.grid(UDim2.fromOffset(width, tall), GAP), Ui.pad(5, 5, 8, 5) })

	local function paintHead()
		Ui.clear(head)
		local steps, paid, waiting = 0, 0, 0
		for _, c in Challenges.list do
			local _, amber = Challenges.waiting(State.me, c)
			waiting += amber
			steps += #c.steps
			paid += State.me.challenges.claimed[c.id] or 0
		end
		track(ctx, head, height, {
			icon = "trophy",
			title = if waiting > 0 then `{waiting} Amber waits for you!` else "Challenges for a lifetime",
			done = paid,
			size = steps,
			unit = "steps",
			ready = waiting > 0,
			button = "Claim all",
			press = function(button)
				Actions.send(button, function(result: any)
					cheer(ctx, button, result.amber)
				end, "ClaimChallenges")
			end,
		})
	end
	local cards: { Card }, keys: { string } = {}, {}
	local headShown = ""
	local function refresh()
		local all = ""
		for i, card in cards do
			local key = card.key()
			all ..= key .. ";"
			if key ~= keys[i] then
				keys[i] = key
				card.paint()
			else
				card.set()
			end
		end
		if all ~= headShown then
			headShown = all
			paintHead()
		end
	end
	local order = table.clone(Challenges.list)
	table.sort(order, function(a, b) -- what is seen first is built first
		local x, y = Challenges.waiting(State.me, a) > 0, Challenges.waiting(State.me, b) > 0
		if x ~= y then
			return x
		end
		return (table.find(Challenges.list, a) :: number) < (table.find(Challenges.list, b) :: number)
	end)
	paintHead()
	local seen = (if upright then 1 else 2) * math.ceil((ctx.height - top) / (tall + GAP))
	for i, c in order do
		local function add()
			local card = challenge(ctx, listing, c, width, tall)
			card.paint()
			table.insert(cards, card)
			table.insert(keys, card.key())
		end
		if i <= seen then
			add()
		else
			ctx.later(add)
		end
	end
	ctx.tick(refresh)
end

local function build(ctx: Window.Context)
	if ctx.tab == "hourly" then
		hourly(ctx)
	elseif ctx.tab == "challenges" then
		lifetime(ctx)
	else
		daily(ctx)
	end
end

local function waiting(count: (any) -> number): () -> number
	return function()
		return count(State.me)
	end
end

return {
	title = "Quests",
	icon = "quests",
	tabs = {
		{
			id = "daily",
			label = "Daily",
			icon = "quests",
			mark = waiting(Facts.dailyClaims),
		},
		{
			id = "hourly",
			label = "Hourly",
			icon = "clock",
			mark = waiting(Facts.hourlyClaims),
		},
		{
			id = "challenges",
			label = "Challenges",
			icon = "queens",
			mark = waiting(Facts.challengeClaims),
		},
	},
	build = build,
} :: Window.Screen
