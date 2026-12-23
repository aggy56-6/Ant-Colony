--!strict
-- The seven-day calendar: ordinary days, two wide ones for what is worth coming back for, and the finale.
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
local Cards = require(UI.Cards)
local Icons = require(UI.Icons)
local Loot = require(UI.Loot)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP = 14
local SET, DONE = Color3.fromRGB(52, 40, 92), Color3.fromRGB(40, 132, 52) -- behind how much of a set one has
local STAR = 1.75 -- how much wider the two special days are than an ordinary one
-- Row and place of the first six days: the special ones stand on opposite sides, the seventh fills the right edge.
local ROWS = { { 1, 2, 3 }, { 4, 5, 6 } }

local function build(ctx: Window.Context)
	local top = 50
	local last = #Daily.days
	local lastWidth = math.floor(ctx.width * 0.235)
	local ordinary = math.floor((ctx.width - 12 - lastWidth - GAP * 3) / (2 + STAR))
	local height = math.floor((ctx.height - top - GAP - 10) / 2)
	local _, _, timer = Art.section("", Theme.tones.dew.face, { Parent = ctx.body }, 460)
	local holder = Ui.frame({
		Position = UDim2.fromOffset(6, top),
		Size = UDim2.new(1, -12, 1, -top),
		Parent = ctx.body,
	})

	local function paint()
		Ui.clear(holder)
		local me = State.me
		local ready = Daily.ready(me, Clock.now())
		local next = Daily.next(me)
		-- After the last claim of a round the calendar shows it complete until tomorrow.
		local round = if not ready and next == 1 and me.daily.claimed > 0 then last + 1 else next
		local tomorrow = if ready then round + 1 else round

		local function claim(props: Ui.Props, taken: boolean, now: boolean): Ui.Button
			props.Name = if now then "Glint" else "Wait"
			props.TextSize = 30
			props.ZIndex = 6
			local button = Ui.button(
				if taken then "Claimed" elseif now then "CLAIM" else "Locked",
				"leaf",
				props,
				function(button)
					Actions.send(button, function(got: any)
						Bridge.daily:Fire(got.index, {
							sugar = got.sugar,
							amber = got.amber,
							buildings = if got.building then { [got.building] = 1 } else nil,
						}, got.have)
					end, "ClaimDaily")
				end
			)
			button.setEnabled(now)
			return button
		end
		local function mark(card: Frame, taken: boolean, wide: boolean?)
			local left = wide and taken -- on the picture, clear of the words
			Icons.at(if taken then "yes" else "lock", if taken then 58 else 42, {
				AnchorPoint = Vector2.new(if left then 0 else 1, if wide then 1 else 0),
				Position = UDim2.new(
					if left then 0 else 1,
					if left then 6 else -7,
					if wide then 1 else 0,
					if wide then -6 else 8
				),
				ZIndex = 7,
				Parent = card,
			})
		end

		-- Large picture, what it is, how rare it is and why one wants it.
		local function star(card: Frame, i: number, width: number, taken: boolean, now: boolean)
			local info = Daily.days[i]
			local def = Buildings.get(info.building :: string)
			local have, most = Daily.set(info, me)
			local instead = if taken then nil else Daily.instead(info, me)
			local tint = Cards.tint(def.rarity)
			local wellWidth = math.floor(width * (if View.compact then 0.42 else 0.5))
			local picture = Loot.portrait(
				def,
				card,
				UDim2.fromOffset(wellWidth / 2 + 4, height / 2 + 6),
				math.min(wellWidth + 22, height - 6),
				4,
				instead ~= nil
			)
			if not taken then
				Motion.bob(picture, 5)
				Motion.twinkle(card, 5)
			end
			Ui.title("DAY " .. i, 34, "gold", {
				Position = UDim2.fromOffset(12, 8),
				Size = UDim2.fromOffset(110, 34),
				ZIndex = 5,
				Parent = card,
			}, 4)
			local x = wellWidth + 12
			local pressable = now or not View.compact
			local room = height - 12 - (if pressable then View.touch + 14 else 8)
			local y = if now or i == tomorrow then 26 else 12
			Ui.title(
				if instead then `+{instead} Amber` else def.name,
				33,
				if taken then "silver" else "rainbow",
				{
					Position = UDim2.fromOffset(x, y),
					Size = UDim2.new(1, -x - 12, 0, 36),
					ZIndex = 5,
					Parent = card,
				},
				4
			)
			local pill = room - y > 62
			if pill then
				local pills = Ui.frame({
					Position = UDim2.fromOffset(x, y + 40),
					Size = UDim2.new(1, -x, 0, 26),
					ZIndex = 5,
					Parent = card,
				}, { Ui.list("x", 6) })
				Ui.pill(def.rarity, 16, Ui.shade(tint, -0.35), { Parent = pills })
				Ui.pill(`{have} of {most}`, 16, if have >= most then DONE else SET, {
					Name = "Set",
					LayoutOrder = 2,
					Parent = pills,
				})
			end
			local wordsAt = y + (if pill then 74 else 38)
			if room - wordsAt >= 24 then
				Ui.fit(if instead then `You have all {most}! Enjoy the Amber.` else info.star :: string, 21, {
					TextWrapped = true,
					TextYAlignment = Enum.TextYAlignment.Top,
					Position = UDim2.fromOffset(x, wordsAt),
					Size = UDim2.new(1, -x - 12, 0, math.min(78, room - wordsAt)),
					ZIndex = 5,
					Parent = card,
				}, 2.5)
			end
			if pressable then
				claim({
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, x, 1, -10),
					Size = UDim2.new(1, -x - 12, 0, View.touch),
					Parent = card,
				}, taken, now)
			end
			if taken or not pressable then
				mark(card, taken, true)
			end
		end

		local function plain(card: Frame, i: number, h: number, taken: boolean, now: boolean)
			local big = i == last
			local cells = Loot.cells(Loot.ofDay(i))
			local titleSize = if big then 46 else 34
			local pressable = now or big or not View.compact -- phones have no room for buttons that do nothing
			local foot = if pressable then View.touch + 14 else 8
			local titleAt = if now and View.compact then 14 elseif now or i == tomorrow then 18 else 8 -- under the ribbon
			local titleProps = {
				Position = UDim2.new(if now and View.compact and not big then 0.4 else 0, 8, 0, titleAt),
				Size = UDim2.new(if now and View.compact and not big then 0.6 else 1, -16, 0, titleSize),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 4,
				Parent = card,
			}
			if big then
				Ui.title("DAY " .. i, titleSize, "gold", titleProps, 4)
			else
				Ui.fit("DAY " .. i, titleSize, titleProps, 3.5)
			end
			local extra = if big then 34 else 0 -- a line for the Sugar and Amber that come with the last one
			local room = h - titleSize - 8 - foot - extra - (if big then 24 else 6)
			local beside = room < 60 -- a phone's card with a button: picture and amount share one line
			local art = Ui.frame({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = if beside
					then UDim2.new(0.22, 0, 0, (h - foot) / 2 + 6)
					else UDim2.new(
						0.5,
						0,
						0,
						titleSize + 8 + (h - titleSize - 8 - foot - extra - 24) / 2
					),
				Size = if beside
					then UDim2.fromOffset(84, 84)
					else UDim2.new(1, if big then 0 else -20, 0, room),
				ZIndex = 3,
				Parent = card,
			}, {
				Ui.apply(cells[1].picture(), { Size = UDim2.fromScale(1, 1) }) :: any,
				Instance.new("UIAspectRatioConstraint") :: any,
			})
			if not taken then
				Motion.bob(art, if big then 7 else 3)
			end
			Ui.fit(cells[1].text, if big then 30 else 28, {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(if beside then 0.4 else 0, 8, 1, -foot - extra),
				Size = UDim2.new(if beside then 0.6 else 1, -16, 0, if big then 34 else 30),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 5,
				Parent = card,
			}, 3.5)
			if big then
				local more: { string } = {}
				for n = 2, #cells do
					table.insert(
						more,
						cells[n].text .. (if cells[n].text:find("Amber") then "" else " Sugar")
					)
				end
				Ui.fit(table.concat(more, "   "), 21, {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 8, 1, -foot - 6),
					Size = UDim2.new(1, -16, 0, 26),
					TextColor3 = Color3.fromRGB(255, 240, 130),
					TextXAlignment = Enum.TextXAlignment.Center,
					ZIndex = 5,
					Parent = card,
				}, 2.8)
			end
			if taken or not pressable then
				mark(card, taken)
			end
			if pressable then
				claim({
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -9),
					Size = UDim2.new(1, -22, 0, View.touch),
					Parent = card,
				}, taken, now)
			end
		end

		local function day(i: number, x: number, y: number, width: number, h: number)
			local info = Daily.days[i]
			local big = i == last
			local taken, now = i < round, i == round and ready
			local color = if big or info.star then "plum" elseif info.amber then "honey" else "dew"
			local card = Art.banner({
				width = width,
				height = h,
				tone = if taken then "stone" else color,
				place = if taken then nil elseif big then "court" elseif info.star then "hoard" else nil,
				lightAt = Vector2.new(if info.star then 0.26 else 0.5, 0.45),
				flow = if now or ((big or info.star) and not taken)
					then "rainbow"
					elseif i == round then "gold"
					else nil,
			})
			card.Name = "Day" .. i
			card.Position = UDim2.fromOffset(x, y)
			card.Parent = holder
			if now or i == tomorrow then
				Art.ribbon(if now then "TODAY" else "TOMORROW", color, if now then 120 else 146, {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(if info.star then 0.72 else 0.5, 0, 0, -16),
					Parent = card,
				}, if now then "gold" else nil)
			elseif big and not taken then
				Motion.twinkle(card, 6)
			end
			if info.star then
				star(card, i, width, taken, now)
			else
				plain(card, i, h, taken, now)
			end
		end
		for row, days in ROWS do
			local x = 0
			for _, i in days do
				local width = if Daily.days[i].star then math.floor(ordinary * STAR) else ordinary
				day(i, x, (row - 1) * (height + GAP), width, height)
				x += width + GAP
			end
		end
		day(last, ctx.width - 12 - lastWidth, 0, lastWidth, height * 2 + GAP)
	end
	ctx.observe("me.daily", paint)
	ctx.observe("me.inventory", paint) -- how much of a set one has
	local wasReady = Daily.ready(State.me, Clock.now())
	ctx.tick(function()
		local now = Clock.now()
		local ready = Daily.ready(State.me, now)
		if ready then
			local index, days = Daily.nextStar(State.me, now)
			local name = Loot.dayName(index)
			timer.Text = if days == 0
				then `{name} is ready for you!`
				else `Today's reward is ready!  {name} {if days == 1
					then "tomorrow"
					else `in {days} days`}`
		else
			timer.Text =
				`{Loot.dayName(Daily.next(State.me))} in {Format.time((Daily.today(now) + 1) * 86400 - now)}`
		end
		if ready ~= wasReady then
			wasReady = ready
			paint()
		end
	end)
end

return {
	title = "Daily Rewards",
	icon = "calendar",
	width = 1180,
	height = 700,
	build = build,
} :: Window.Screen
