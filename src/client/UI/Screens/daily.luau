--!strict
-- The seven-day calendar: small labels for ordinary days, two wide ones for what is worth coming back for, and the finale.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Daily = require(Shared.Config.Daily)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Icons = require(UI.Icons)
local Loot = require(UI.Loot)
local TextFit = require(UI.TextFit)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP = 10
local STAR = 1.75 -- how much wider the two special days are than an ordinary one
-- Row and place of the first six days: the special ones stand on opposite sides, the seventh fills the right edge.
local ROWS = { { 1, 2, 3 }, { 4, 5, 6 } }
local QUIET = "Plain" -- the inks of an ordinary day
local WIDER = 2.4 -- the same as STAR on an upright phone, where the seventh lies across the foot
local FINALE = 1.15 -- and is that much taller than a row

-- The next day worth coming back for, after `today` when that waits already, and in how many days it can be claimed.
local function special(me: any, ready: boolean): (number, number)
	local first = Daily.next(me)
	for ahead = if ready then 1 else 0, #Daily.days do
		local index = (first - 1 + ahead) % #Daily.days + 1
		if Daily.days[index].building then
			return index, ahead + (if ready then 0 else 1)
		end
	end
	error("the calendar has no special day")
end

-- What a star does, while the button on its label leaves no room for that. The labels say when the next one comes.
local function promise(index: number): string?
	local day = Daily.days[index]
	return if day.star and not Daily.instead(day, State.me) then day.star else nil
end

-- A name on two lines, split where the letters stay largest.
local function split(name: string): { string }
	local words = name:split(" ")
	if #words == 1 then
		return { name }
	end
	local best, least = { name }, math.huge
	for cut = 1, #words - 1 do
		local a, b = table.concat(words, " ", 1, cut), table.concat(words, " ", cut + 1)
		local long = math.max(TextFit.width(a, 20), TextFit.width(b, 20))
		if long < least then
			best, least = { a, b }, long
		end
	end
	return best
end

local function build(ctx: Window.Context)
	local top = 42
	local last = #Daily.days
	local upright = View.upright
	local star = if upright then WIDER else STAR
	local lastWidth = if upright then ctx.width - 6 else math.floor(ctx.width * 0.26)
	local ordinary = if upright
		then math.floor((ctx.width - 6 - GAP * 2) / (2 + star))
		else math.floor((ctx.width - 6 - lastWidth - GAP * 3) / (2 + STAR))
	local height = if upright
		then math.floor((ctx.height - top - GAP * 2 - 12) / (2 + FINALE))
		else math.floor((ctx.height - top - GAP - 12) / 2)
	local timer = Ui.fit("", 26, { Size = UDim2.new(1, 0, 0, 34), Parent = ctx.body })
	local holder = Ui.frame({
		Position = UDim2.fromOffset(2, top),
		Size = UDim2.new(1, -4, 1, -top),
		Parent = ctx.body,
	})

	local function paint()
		Ui.clear(holder)
		local me = State.me
		local ready = Daily.ready(me, Clock.now())
		local next = Daily.next(me)
		-- After the last claim of a round the calendar shows it complete until tomorrow.
		local round = if not ready and next == 1 and me.daily.claimed > 0 then last + 1 else next
		local coming, wait = special(me, ready)
		local tomorrow = if ready then round + 1 else round

		local function claim(card: Frame, inks: string, props: Ui.Props)
			props.Name, props.TextSize, props.ZIndex, props.Parent = "Glint", 30, 6, card
			Ui.button("CLAIM", inks, props, function(button)
				Actions.send(button, function(got: any)
					Bridge.daily:Fire(got.index, {
						sugar = got.sugar,
						amber = got.amber,
						buildings = if got.building then { [got.building] = 1 } else nil,
					}, got.have)
				end, "ClaimDaily")
			end)
		end
		local function stamp(card: Frame, x: number, y: number, wide: number)
			Ui.frame({
				Name = "Stamp",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(wide, 40),
				BackgroundColor3 = Theme.label,
				Rotation = -11,
				ZIndex = 6,
				Parent = card,
			}, {
				Ui.stroke(3, Theme.labelRed),
				Ui.fit("Claimed", 26, {
					Position = UDim2.fromOffset(5, 3),
					Size = UDim2.new(1, -10, 1, -6),
					TextColor3 = Theme.labelRed,
					TextXAlignment = Enum.TextXAlignment.Center,
				}),
			})
		end
		-- A word in the corner of a picture
		local function tag(print: Frame, text: string, ink: Color3)
			Ui.fit(text, 21, {
				Name = "Tag",
				Size = UDim2.fromOffset(TextFit.width(text, 21) / TextFit.WIDE + 20, 30),
				BackgroundColor3 = ink,
				BackgroundTransparency = 0,
				TextColor3 = Theme.label,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 5,
				Parent = print,
			})
		end

		-- Small and quiet: which day, how much, and a picture of it.
		local function plain(i: number, x: number, y: number)
			local EDGE = 11
			local cell = Loot.cells(Loot.ofDay(i))[1]
			local taken, now = i < round, i == round and ready
			local label = Art.label(QUIET, {
				Name = "Day" .. i,
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(ordinary, height),
				Parent = holder,
			}, true)
			local card, inner = label.root, ordinary - EDGE * 2
			local function word(
				text: string,
				size: number,
				from: number,
				to: number,
				right: boolean,
				color: Color3
			)
				Ui.fit(text, size, {
					Position = UDim2.fromOffset(EDGE + 3 + (inner - 6) * from, EDGE),
					Size = UDim2.fromOffset((inner - 6) * (to - from), 32),
					TextColor3 = color,
					TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
					ZIndex = 4,
					Parent = card,
				})
			end
			word("Day " .. i, 22, 0, 0.36, false, label.ink)
			word(cell.text, 25, 0.38, 1, true, label.ink)
			local at = EDGE + 36
			local tall = height - at - EDGE - (if now then View.touch + 7 else 0)
			local floor = math.floor(tall * 0.24)
			local print = Art.print(QUIET, inner, tall, floor, {
				Position = UDim2.fromOffset(EDGE, at),
				ZIndex = 2,
				Parent = card,
			}, false)
			local size = math.min(inner, math.floor(tall * 0.92))
			Ui.apply(cell.picture(), {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromOffset(ordinary / 2, at + tall - 3),
				Size = UDim2.fromOffset(size, size),
				ZIndex = 3,
				Parent = card,
			})
			if taken then
				stamp(card, ordinary / 2, at + tall / 2, math.min(inner - 10, 132))
			elseif i == tomorrow then
				tag(print, "TOMORROW", label.ink)
			elseif now then
				tag(print, "TODAY", label.ink)
				claim(card, "print", {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, EDGE, 1, -EDGE),
					Size = UDim2.fromOffset(inner, View.touch),
				})
			end
		end

		-- What one comes back for: the thing itself, large, on the rays of its rarity.
		local function great(i: number, x: number, y: number, width: number, tall: number)
			local EDGE = 16
			local info = Daily.days[i]
			local def = Buildings.get(info.building :: string)
			local big = i == last
			local taken, now = i < round, i == round and ready
			local instead = if info.star and not taken then Daily.instead(info, me) else nil
			local label = Art.label(def.rarity, {
				Name = "Day" .. i,
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(width, tall),
				Parent = holder,
			})
			local card, ink = label.root, label.ink
			local inner, high = width - EDGE * 2, tall - EDGE * 2
			local foot = if now then View.touch + 8 else 0
			-- the seventh is a poster with the words below, the others have them at the side
			local poster = big and not upright
			local picWide = if poster
				then inner
				else math.floor(inner * (if upright and not big then 0.48 else 0.56))
			local picTall = if poster then high - 164 - foot else high
			local floor = 32
			local print = Art.print(def.rarity, picWide, picTall, floor, {
				Position = UDim2.fromOffset(EDGE, EDGE),
				ZIndex = 2,
				Parent = card,
			})
			Loot.portrait(
				def,
				card,
				UDim2.fromOffset(EDGE + picWide / 2, EDGE + (picTall - floor) / 2 + 3),
				math.min(picWide + 14, picTall - floor + 16),
				3,
				instead ~= nil
			)
			local left = if poster then EDGE else EDGE + picWide + 14
			local room = width - left - EDGE - 2
			local at = if poster then EDGE + picTall + 7 else EDGE
			local step = if upright and tall < 280 then 27 else 33 -- a line of its name
			local function line(text: string, size: number, h: number, color: Color3)
				Ui.fit(text, size, {
					Position = UDim2.fromOffset(left, at),
					Size = UDim2.fromOffset(room, h),
					TextColor3 = color,
					TextYAlignment = Enum.TextYAlignment.Top,
					ZIndex = 4,
					Parent = card,
				})
				at += h
			end
			Ui.fit(def.rarity, 20, {
				Name = "Rarity",
				Position = UDim2.fromOffset(left + room * 0.38, at),
				Size = UDim2.fromOffset(room * 0.62, 27),
				TextColor3 = ink,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextYAlignment = Enum.TextYAlignment.Top,
				ZIndex = 4,
				Parent = card,
			})
			line("Day " .. i, 22, 28, Theme.labelRed)
			if instead then
				line(`+{instead} Amber`, 32, 40, ink)
			else
				for _, part in split(def.name) do
					local letters = Art.name(part, 26, room - 6, ink, label.tint, {
						Position = UDim2.fromOffset(left, at),
						Parent = card,
					})
					letters:SetAttribute("Text", def.name) -- both lines are one name
					at += step
				end
			end
			at += 3
			if big then
				if poster or EDGE + high - at - foot > 62 then
					line(def.desc, 21, 27, Theme.ink)
				end
				at += 2
				local extra = Ui.frame({
					Name = "Extra",
					Position = UDim2.fromOffset(left, at),
					Size = UDim2.fromOffset(room, 32),
					ZIndex = 4,
					Parent = card,
				}, { Ui.list("x", 6) })
				local haul = Loot.ofDay(i)
				for n, more in
					{
						{ icon = "sugar", text = "+" .. Format.short(haul.sugar or 0) },
						{ icon = "amber", text = `+{haul.amber or 0}` },
					}
				do
					Icons.at(more.icon, 32, { LayoutOrder = n * 2, Parent = extra })
					Ui.label(more.text, 25, {
						LayoutOrder = n * 2 + 1,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, 30),
						TextColor3 = ink,
						TextTruncate = Enum.TextTruncate.None,
						Parent = extra,
					})
				end
			else
				local have, most = Daily.set(info, me)
				for n = 1, most do -- a square for each one of the set
					Ui.frame({
						Name = "Pip",
						Position = UDim2.fromOffset(left + 2 + (n - 1) * 27, at + 5),
						Size = UDim2.fromOffset(19, 19),
						BackgroundColor3 = if n <= have then ink else Theme.label,
						ZIndex = 4,
						Parent = card,
					}, { Ui.stroke(2.5, ink) })
				end
				Ui.fit(`{have} of {most}`, 22, {
					Name = "Set",
					Position = UDim2.fromOffset(left + most * 27 + 8, at),
					Size = UDim2.fromOffset(room - most * 27 - 8, 30),
					TextColor3 = ink,
					ZIndex = 4,
					Parent = card,
				})
				at += 36
				local rest = EDGE + high - at - foot
				local words = if instead then `You have all {most}! Enjoy the Amber.` else info.star :: string
				if rest >= Ui.room(words, room) then
					line(words, 22, rest, Theme.ink)
				end
			end
			if taken then
				stamp(card, EDGE + picWide / 2, EDGE + picTall * 0.5, 150)
			elseif now then
				tag(print, "TODAY", ink)
				claim(card, def.rarity, {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, left, 1, -EDGE),
					Size = UDim2.fromOffset(room, View.touch),
				})
			elseif i == coming then
				tag(print, if wait == 1 then "TOMORROW" else `IN {wait} DAYS`, ink)
			end
		end

		for row, days in ROWS do
			local x, y = 0, (row - 1) * (height + GAP)
			for _, i in days do
				if Daily.days[i].star then
					local width = math.floor(ordinary * star)
					great(i, x, y, width, height)
					x += width + GAP
				else
					plain(i, x, y)
					x += ordinary + GAP
				end
			end
		end
		if upright then
			great(last, 0, (height + GAP) * 2, lastWidth, math.floor(height * FINALE))
		else
			great(last, ctx.width - 6 - lastWidth, 0, lastWidth, height * 2 + GAP)
		end
	end
	ctx.observe("me.daily", paint)
	ctx.observe("me.inventory", paint) -- how much of a set one has
	local wasReady = Daily.ready(State.me, Clock.now())
	ctx.tick(function()
		local now = Clock.now()
		local ready = Daily.ready(State.me, now)
		local first = Daily.next(State.me)
		local index, days = special(State.me, ready)
		local name = Loot.dayName(index)
		local when = if days == 1 then "tomorrow" else `in {days} days`
		if ready then
			timer.Text = if Daily.days[first].building
				then `{Loot.dayName(first)} is ready for you!  {promise(first) or `Then {name} {when}`}`
				else `Today's reward is ready!  {name} {when}`
		else
			local left = Format.time((Daily.today(now) + 1) * 86400 - now)
			timer.Text = if days == 1 then `{name} in {left}` else `Next reward in {left}.  {name} {when}`
		end
		if ready ~= wasReady then
			wasReady = ready
			paint()
		end
	end)
end

return {
	title = "Daily Rewards",
	style = "matchbox",
	icon = "calendar",
	width = 1180,
	height = 700,
	build = build,
} :: Window.Screen
