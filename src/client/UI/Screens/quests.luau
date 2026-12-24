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
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local TONE = { Easy = "leaf", Medium = "dew", Hard = "berry", Insane = "plum" } :: { [string]: string }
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
		return Icons.view("amber", { Size = UDim2.fromOffset(44, 44), ZIndex = 30 }, 0.08)
	end, function()
		Bridge.sound:Fire("coin")
	end)
end

type Track = {
	tone: string,
	place: string,
	icon: string,
	title: string,
	done: number,
	size: number,
	unit: string,
	beads: boolean?, -- one for each step of the bar
	ready: boolean,
	claimed: boolean?,
	button: string?,
	press: (Ui.Button) -> (),
}
-- The big card at the top of a tab: what all of it together pays.
local function track(ctx: Window.Context, parent: Instance, height: number, t: Track)
	local card = Art.banner({
		width = ctx.width - 4,
		height = height,
		tone = t.tone,
		place = t.place,
		lightAt = Vector2.new(0.07, 0.5),
		flow = if t.ready then "rainbow" else "gold",
	})
	card.Position = UDim2.fromOffset(2, 2)
	card.Parent = parent
	Motion.rattle(
		Icons.view(t.icon, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			Size = UDim2.fromOffset(104, 104),
			ZIndex = 4,
			Parent = card,
		}, 0.08),
		if t.ready then 1.6 else 5
	)
	Ui.title(t.title, 38, "gold", {
		Position = UDim2.fromOffset(126, 10),
		Size = UDim2.new(1, -330, 0, 42),
		ZIndex = 4,
		Parent = card,
	}, 4)
	local bar = Ui.bar(Theme.tones.leaf.face, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 126, 1, -14),
		Size = UDim2.new(1, -332, 0, 32),
		ZIndex = 4,
		Parent = card,
	}, 21)
	bar.set( -- a phone has no room for words between the beads, which count as well
		t.done / t.size,
		if t.beads and View.compact then "" else `{math.min(t.done, t.size)} / {t.size} {t.unit}`
	)
	for step = 1, if t.beads then t.size else 0 do
		local tone = Theme.tones[if step <= t.done then "leaf" else "stone"]
		Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(step / t.size, 0.5),
			Size = UDim2.fromOffset(38, 38),
			BackgroundColor3 = Theme.white,
			ZIndex = 5,
			Parent = bar.root,
		}, {
			Ui.round(),
			Ui.stroke(3.5),
			Ui.gloss(tone.light, tone.face),
			Ui.fit(tostring(step), 22, {
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
			}, 2.5),
		})
	end
	Ui.button(t.button or (if t.claimed then "Claimed" else "Claim"), "leaf", {
		Name = if t.ready then "Glint" else "Wait",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -16, 0.5, 0),
		Size = UDim2.fromOffset(160, View.touch + 4),
		TextSize = 27,
		ZIndex = 5,
		Parent = card,
	}, t.press).setEnabled(t.ready)
end

type Row = {
	order: number,
	height: number,
	tone: string,
	word: string?, -- on the plate at the left; or a picture
	icon: string?,
	text: string,
	amber: number,
	state: "claimed" | "ready" | "open",
	note: string?, -- in place of a button that has nothing to do
	press: ((Ui.Button) -> ())?,
}
-- One quest: plate, words, bar, Amber and a button. Returns the bar.
local function row(ctx: Window.Context, parent: Instance, r: Row): Ui.Bar
	local tone = Theme.tones[r.tone]
	local ready = r.state == "ready"
	local bar = Ui.bar(tone.face, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 116, 1, -12),
		Size = UDim2.new(1, -396, 0, 25),
	}, 18)
	local card = Ui.card({
		LayoutOrder = r.order,
		Size = UDim2.new(1, -6, 0, r.height),
		BackgroundColor3 = Theme.paper:Lerp(tone.lip, if ready then 0.85 else 0.45),
		Parent = parent,
	}, {
		Ui.frame({
			Size = UDim2.new(0, 100, 1, 0),
			BackgroundColor3 = Theme.white,
		}, {
			Ui.corner(16),
			Ui.stroke(3),
			Ui.gloss(tone.light, tone.face),
			Art.rim(16, 3, 0.35) :: any,
			if r.icon
				then Icons.at(
					r.icon,
					math.min(84, r.height - 12),
					{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3 }
				)
				else Ui.fit(r.word or "", 23, {
					Position = UDim2.fromOffset(6, 0),
					Size = UDim2.new(1, -12, 1, 0),
					TextXAlignment = Enum.TextXAlignment.Center,
				}, 2.5),
		}) :: GuiObject,
		Ui.fit(r.text, 25, {
			Position = UDim2.new(0, 116, 0.5, -r.height / 2 + math.max(11, (r.height - 74) / 2)),
			Size = UDim2.new(1, -396, 0, 28),
		}, 2.5),
		bar.root,
		Icons.at("amber", 40, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -264, 0.5, 0) }),
		Ui.fit(tostring(r.amber), 28, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(1, -220, 0.5, 0),
			Size = UDim2.fromOffset(50, 30),
		}, 3),
	})
	Art.dress(card, tone.face, ctx.width - 14, r.height, {
		light = if ready then Vector2.new(0.76, 0.5) else nil,
		sign = "•",
		rim = if r.state == "open" then 0.75 else 0.35,
	})
	if ready then
		Motion.drift(card, 16, 4, 0.22)
	end
	local place = {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -11, 0.5, 0),
		Size = UDim2.fromOffset(150, View.touch),
		Parent = card,
	} :: Ui.Props
	local press = r.press
	if press then
		place.TextSize = 25
		Ui.button(
			if r.state == "claimed" then "Claimed" elseif ready then "Claim" else "Not yet",
			"leaf",
			place,
			press
		).setEnabled(ready)
	else
		place.Size = UDim2.fromOffset(150, 56)
		place.TextWrapped = true
		place.TextXAlignment = Enum.TextXAlignment.Center
		place.TextYAlignment = Enum.TextYAlignment.Center
		Ui.body(r.note or "", 20, place)
	end
	return bar
end

-- The line under the big card, and the list below it. Returns the line, the list and where the list starts.
local function under(ctx: Window.Context, height: number): (TextLabel, ScrollingFrame, number)
	local line = Ui.label("", 21, {
		Position = UDim2.fromOffset(4, height + 10),
		Size = UDim2.new(1, -8, 0, 24),
		TextColor3 = Theme.textDim,
		Parent = ctx.body,
	})
	local top = height + 40
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -top),
		Parent = ctx.body,
	}, { Ui.list("y", 10), Ui.pad(4, 6, 8, 4) })
	return line, listing, top
end

local function amount(have: number, target: number): string
	return `{Format.short(math.min(have, target))} / {Format.short(target)}`
end

---------------------------------------------------------------- daily

local function daily(ctx: Window.Context)
	local height = View.touch + 52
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
			tone = if building then "plum" else "honey",
			place = if building then "court" else "hoard",
			icon = if building then "gift" else "amber",
			title = if building then building.name else `+{tier.amber} Amber`,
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

	local rowHeight = View.touch + 28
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
	}, { Ui.list("y", 10) })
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
			bars[i] = row(ctx, quests, {
				order = group + i,
				height = rowHeight,
				tone = TONE[def.difficulty],
				word = def.difficulty,
				text = Facts.questText(def),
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
		Art.section("More every day", Theme.tones.honey.face, { LayoutOrder = 2, Parent = listing })
		local extras = Ui.frame({
			LayoutOrder = 3,
			Size = UDim2.new(1, 0, 0, rowHeight * 2 + 10),
			Parent = listing,
		}, { Ui.list("y", 10) })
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
			row(ctx, extras, {
				order = 1,
				height = rowHeight,
				tone = "berry",
				icon = "flag",
				text = "Capture a place",
				amber = Bonus.FIRST_LAND,
				state = if land then "claimed" else "open",
				note = if land then "Paid today!" else "Paid at once",
			}).set(if land then 1 else 0, if land then "1 / 1" else "0 / 1")
			local most = Bonus.drops.perDay
			row(ctx, extras, {
				order = 2,
				height = rowHeight,
				tone = "honey",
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
	local height = View.touch + 52
	local head = Ui.frame({ Size = UDim2.new(1, 0, 0, height), Parent = ctx.body })
	local reset, listing, top = under(ctx, height)
	ctx.tick(function()
		local left = Hourly.SECONDS - Clock.now() % Hourly.SECONDS
		reset.Text = `New quests in {Format.time(left)}`
		reset.TextColor3 = if left < 300 then Theme.tones.honey.light else Theme.textDim
	end)
	local tall =
		math.clamp(math.floor((ctx.height - top - 34) / Hourly.COUNT), View.touch + 28, View.touch + 60)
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
			tone = "dew",
			place = "hoard",
			icon = "gift",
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
				bars[i] = row(ctx, listing, {
					order = i,
					height = tall,
					tone = def.tone,
					icon = if slot.arg then "m:" .. slot.arg else def.icon,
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
	local tone = Theme.tones[c.tone]
	local holder = Ui.frame({ Size = UDim2.fromOffset(width, height), Parent = parent })
	local bar: Ui.Bar? = nil
	local plate = math.min(92, height - 44)
	local wide = width - plate - 34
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
		local card = Ui.card({
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.paper:Lerp(tone.lip, if ready then 0.9 elseif over then 0.2 else 0.5),
			Parent = holder,
		}, {
			Ui.frame({
				Position = UDim2.fromOffset(10, 10),
				Size = UDim2.fromOffset(plate, plate),
				BackgroundColor3 = Theme.white,
			}, {
				Ui.corner(18),
				Ui.stroke(3),
				Ui.gloss(tone.light, tone.face),
				Art.rim(18, 3, 0.35) :: any,
				Icons.at(
					c.icon,
					plate - 12,
					{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3 }
				),
			}) :: GuiObject,
			Ui.fit(c.name, 27, {
				Position = UDim2.fromOffset(plate + 22, 8),
				Size = UDim2.fromOffset(wide, 30),
			}, 3),
			Ui.body(Facts.challengeText(c, step), 20, {
				Position = UDim2.fromOffset(plate + 22, 38),
				Size = UDim2.fromOffset(wide, 24),
			}),
		})
		-- a gem for each step: paid ones shine in the colour of the card, the ones to claim in gold
		for i = 1, #c.steps do
			local look =
				Theme.tones[if i <= paid then c.tone elseif i <= paid + waiting then "honey" else "stone"]
			Ui.frame({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(10 + plate * (i - 0.5) / #c.steps, height - 17),
				Size = UDim2.fromOffset(13, 13),
				Rotation = 45,
				BackgroundColor3 = if i <= paid + waiting then look.light else look.lip,
				ZIndex = 3,
				Parent = card,
			}, { Ui.corner(3), Ui.stroke(2.5) })
		end
		local foot = if ready then 172 else 84
		local b = Ui.bar(if ready then Theme.tones.honey.face else tone.face, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, plate + 22, 1, if ready then -(View.touch - 26) / 2 - 10 else -14),
			Size = UDim2.fromOffset(wide - foot, 26),
			Parent = card,
		}, 18)
		bar = b
		if ready then
			Ui.button(`Claim {amber}`, "leaf", {
				Name = "Glint",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -10, 1, -10),
				Size = UDim2.fromOffset(160, View.touch),
				TextSize = 25,
				ZIndex = 4,
				Parent = card,
			}, function(button)
				Actions.send(button, function(result: any)
					cheer(ctx, button, result.amber, `{c.name}: +{result.amber} Amber`)
				end, "ClaimChallenges", c.id)
			end)
			Motion.drift(card, 16, 4, 0.22)
		elseif over then
			Icons.at("yes", 46, {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -14, 1, -6),
				Parent = card,
			})
		else
			Icons.at("amber", 34, {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -44, 1, -9),
				Parent = card,
			})
			Ui.fit(tostring(Challenges.AMBER[step]), 25, {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -8, 1, -13),
				Size = UDim2.fromOffset(34, 27),
				Parent = card,
			}, 3)
		end
		Art.dress(card, tone.face, width, height, {
			sign = "•",
			rim = if ready then 0.3 else 0.7,
		})
		self.set()
	end
	return self
end

local function lifetime(ctx: Window.Context)
	local height = View.touch + 40
	local head = Ui.frame({ Size = UDim2.new(1, 0, 0, height), Parent = ctx.body })
	local top = height + 10
	local GAP = 10
	local width = math.floor((ctx.width - 20 - GAP) / 2)
	local tall = if View.compact then View.touch + 74 else 124
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -top),
		Parent = ctx.body,
	}, { Ui.grid(UDim2.fromOffset(width, tall), GAP), Ui.pad(4, 4, 8, 4) })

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
			tone = "plum",
			place = "court",
			icon = "queens",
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
	local seen = 2 * math.ceil((ctx.height - top) / (tall + GAP))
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
			tone = "leaf",
			sign = "•",
			label = "Daily",
			icon = "quests",
			mark = waiting(Facts.dailyClaims),
		},
		{
			id = "hourly",
			tone = "dew",
			sign = "+",
			label = "Hourly",
			icon = "clock",
			mark = waiting(Facts.hourlyClaims),
		},
		{
			id = "challenges",
			tone = "plum",
			sign = "*",
			label = "Challenges",
			icon = "queens",
			mark = waiting(Facts.challengeClaims),
		},
	},
	build = build,
} :: Window.Screen
