--!strict
-- Starting over by choice: how far the next prestige is and what it gives, the roadmap of rewards, what stays and goes. When it is earned: one building is picked to stay for ever, then a button wants to be held.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Config = require(Shared.Config.Prestige)
local Permanent = require(Shared.Logic.Permanent)
local Prestige = require(Shared.Logic.Prestige)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Ascend = require(UI.Ascend)
local Cards = require(UI.Cards)
local Earth = require(UI.Earth)
local KeepPicker = require(UI.KeepPicker)
local Lesson = require(UI.Lesson)
local Motion = require(UI.Motion)
local TextFit = require(UI.TextFit)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP = 12
local CREW = 5
local STONES = { -- in the earth: across, down, size
	{ 0.29, 0.1, 110, 22 },
	{ 0.66, 0.46, 120, 24 },
	{ 0.6, 0.14, 70, 18 },
	{ 0.78, 0.72, 170, 26 },
	{ 0.95, 0.56, 90, 20 },
}
local HEAD = 52 -- the title of a column
local LAST = #Config.ROADMAP
local MAIN = 3 -- so many of what a level gives stand on the first page; all of it under Changes
local SUN = 0.86 -- where the window's light comes from, across
local BLEED = 14 -- how far the tunnel reaches past the body at the sides

---------------------------------------------------------------- the first page: how far it is, and what for

local LEAF = { { 0, 126 }, { -17, 112 }, { 17, 116 }, { -33, 84 }, { 33, 92 }, { -47, 44 }, { 47, 54 } } -- off its rib, half as long
-- A leaf held up to the light: slabs side by side along its rib. Around (0, 0), `k` = its size.
local function leaf(parent: Instance, k: number)
	local lean = math.rad(9)
	local along, across =
		Vector2.new(math.cos(lean), math.sin(lean)), Vector2.new(-math.sin(lean), math.cos(lean))
	local function lay(from: Vector2, to: Vector2, thick: number, color: Color3)
		local way, middle = to - from, (from + to) / 2 * k
		Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(middle.X, middle.Y),
			Size = UDim2.fromOffset(way.Magnitude * k, thick * k),
			Rotation = math.deg(math.atan2(way.Y, way.X)),
			BackgroundColor3 = color,
			ZIndex = 4,
			Parent = parent,
		})
	end
	for _, slab in LEAF do
		local middle = across * slab[1] - along * math.abs(slab[1]) * 0.3
		lay(middle - along * slab[2], middle + along * slab[2], 18, Theme.tones.berry.face)
	end
	lay(along * -122, along * 118, 5, Theme.ink)
	for i = -2, 2 do
		local root = along * (i * 38)
		for _, side in { -1, 1 } do
			lay(root, root + along * -26 + across * side * 32, 3, Theme.ink)
		end
	end
	lay(along * 100, Vector2.new(152, 112), 6, Theme.ink)
end

-- An ant carries her leaf to the light; she is as far as the player. Returns what moves her.
local function walk(page: Frame, width: number, ground: number): () -> ()
	local size = if View.compact then 86 else 80
	local start, goal = size * 1.6, width * SUN - size * 1.9
	Earth.root(page, width * 0.1, -8, 84)
	Earth.root(page, width * 0.62, -8, 48, 0.3)
	local team = Ui.frame({ Name = "Ant", Parent = page })
	leaf(Ui.frame({ Position = UDim2.fromOffset(-size * 0.5, -size * 2.02), Parent = team }), size / 100)
	Earth.ant(team, 0, 0, size, nil, 4)
	local crew = Ui.frame({ Name = "Crew", Parent = page })
	for i = 0, CREW - 1 do -- all of them come along when it is time
		Earth.ant(crew, i * 72, 0, 21, nil, 4)
	end
	local big =
		Ui.fit("", 68, { Name = "Earned", Size = UDim2.fromOffset(330, 72), ZIndex = 7, Parent = page }, 5)
	local small =
		Ui.fit("", 30, { Name = "Need", Size = UDim2.fromOffset(330, 34), ZIndex = 7, Parent = page }, 4)
	big.TextColor3, small.TextColor3 = Theme.light, Theme.light
	local upright = View.upright
	if upright then
		big.Size, small.Size = UDim2.fromOffset(width - 20, 72), UDim2.fromOffset(width - 20, 34)
	end
	return function()
		local me = State.me
		local earned, need = Prestige.earned(me), Prestige.need(me.prestige.level)
		local share = math.clamp(earned / need, 0, 1)
		local x = start + (goal - start) * share
		team.Position = UDim2.fromOffset(x, ground)
		local late = share > 0.45 -- the words stand where she is not
		local words = if late then math.min(width * 0.13, x - size * 1.7 - 330) else x + size * 1.9
		words = math.max(words, 8)
		local down = ground * 0.28
		if upright then -- over her and her leaf
			words, down = 14, math.max(8, (ground - size * 3.4 - 110) / 2)
		end
		big.Position = UDim2.fromOffset(words, down)
		small.Position = UDim2.fromOffset(words + 2, down + 74)
		local ready = Prestige.ready(me)
		big.Text = if ready then "It's time!" else Format.short(math.min(earned, need))
		small.Text = if ready
			then `You sold goods for {Format.short(need)} Sugar`
			else `of {Format.short(need)} Sugar from goods sold ({math.floor(share * 100)}%)`
		crew.Visible = late
		for i, one in crew:GetChildren() do
			(one :: GuiObject).Visible = ready or i <= 2
		end
		crew.Position = UDim2.fromOffset(34, ground)
	end
end

-- A prize in a room lit by its rarity; a crowned egg stands in amber.
local function rarityOf(prize: Prestige.Prize): string?
	return if prize.kind == "building" then Buildings.get(prize.id).rarity else nil
end
local function den(prizes: { Prestige.Prize }, wide: number, tall: number, dark: boolean?): Frame
	local rarity = if prizes[1] then rarityOf(prizes[1]) else nil
	local color = if rarity then Cards.tint(rarity) else Theme.bands[4]
	local root = Art.den(if dark then color:Lerp(Theme.ink, 0.55) else color, wide, tall, 16)
	for k, prize in prizes do
		local each = math.min(wide / #prizes, tall * 1.2)
		Ascend.picture(prize, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromOffset(wide * (k - 0.5) / #prizes, tall - 4),
			Size = UDim2.fromOffset(each, math.min(each, tall - 4)),
			ZIndex = 4,
			Parent = root,
		})
	end
	return root
end

-- What the next one brings: the gift as it will stand in the yard, and what is better from then on.
local GIFT = 390
-- Returns where it ends.
local function facts(page: Frame, y: number, width: number): number
	local level = State.me.prestige.level
	local prizes = Prestige.prizes(level + 1)
	local left = 0
	local across = 196 -- for the gift's name
	local below = y
	if #prizes > 0 then
		if View.upright then
			across, below = width - 190, y + 136
		else
			left = GIFT
		end
		local gift = Ui.frame({
			Name = "Gift",
			Position = UDim2.fromOffset(2, y),
			Size = UDim2.fromOffset(GIFT, 124),
			ZIndex = 5,
			Parent = page,
		})
		den(prizes, 164, 120).Parent = gift
		local names = {}
		for _, prize in prizes do
			table.insert(names, prize.name)
		end
		local rarity = rarityOf(prizes[1])
		Ui.fit("Your gift", 23, {
			Position = UDim2.fromOffset(180, 0),
			Size = UDim2.fromOffset(190, 28),
			TextColor3 = Theme.textDim,
			Parent = gift,
		})
		Ui.fit(table.concat(names, " and "), 30, {
			Position = UDim2.fromOffset(180, 28),
			Size = UDim2.fromOffset(across, 64),
			TextColor3 = Theme.light,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Parent = gift,
		})
		if rarity then
			Cards.word(rarity, 25, {
				TextColor3 = Ui.shade(Cards.tint(rarity), 0.55),
				Position = UDim2.fromOffset(
					180,
					if TextFit.width(names[1], 30) / TextFit.WIDE < across - 2 and #names == 1 then 66 else 94
				),
				Size = UDim2.fromOffset(190, 28),
				Parent = gift,
			})
		end
	end
	local now, next = Prestige.perks(level), Prestige.perks(level + 1)
	local room = width - left
	for i = 1, MAIN do
		local perk = next[i]
		local cell = Ui.frame({
			Name = "Perk" .. i,
			Position = UDim2.fromOffset(left + 8, below + (i - 1) * 42),
			Size = UDim2.fromOffset(room - 12, 38),
			ZIndex = 5,
			Parent = page,
		})
		Art.hole(perk.icon, 36, 36, nil, { Position = UDim2.fromOffset(0, 1), Parent = cell })
		Ui.fit(perk.value, 33, {
			Position = UDim2.fromOffset(48, 0),
			Size = UDim2.fromOffset(92, 38),
			TextColor3 = Theme.amber,
			Parent = cell,
		})
		Ui.fit(perk.name, 25, {
			Position = UDim2.fromOffset(144, 3),
			Size = UDim2.fromOffset(130, 34),
			Parent = cell,
		})
		if level > 0 and room > 380 then
			Ui.fit(`now {now[i].value}`, 21, {
				Position = UDim2.fromOffset(278, 5),
				Size = UDim2.new(1, -278, 0, 30),
				TextColor3 = Theme.textDim,
				Parent = cell,
			})
		end
	end
	return below + MAIN * 42
end

---------------------------------------------------------------- the roadmap

-- Upright the stations lie under each other: the picture at the left, the words beside it.
local LYING, LIT = 176, 214 -- height of a station; the next one is taller
local function descent(page: Frame, width: number, height: number)
	local level = State.me.prestige.level
	local list = Ui.scroll({ Name = "Roadmap", Size = UDim2.fromOffset(width, height), Parent = page }, {
		Ui.list("y", GAP),
		Ui.pad(4, 4, 8, 4),
	})
	local across = width - 22
	local PICTURE = 210
	for i = 1, LAST do
		local done, next = i <= level, i == level + 1
		local prizes = Prestige.prizes(i)
		local tall = if next then LIT else LYING
		local strong = if next then Theme.ink else Theme.light
		local x = PICTURE + 14
		local card = Ui.card({
			Name = "Station" .. i,
			LayoutOrder = i,
			Size = UDim2.fromOffset(across, tall),
			BackgroundColor3 = if next then Theme.amber else Art.earth,
			Parent = list,
		}, {
			Ui.fit(if next then `Next: Prestige {i}` else `Prestige {i}`, if next then 30 else 26, {
				Position = UDim2.fromOffset(x, 6),
				Size = UDim2.new(1, -x - (if done then 60 else 12), 0, 34),
				TextColor3 = if next then strong elseif done then Theme.good else Theme.textDim,
			}),
		})
		Ui.apply(den(prizes, PICTURE - 8, tall - 16, not (done or next)), {
			Position = UDim2.fromOffset(8, 8),
			Parent = card,
		})
		if done then
			Art.hole("yes", 40, 40, "leaf", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -8, 0, 8),
				Parent = card,
			})
		end
		local names, text = {}, ""
		for _, prize in prizes do
			table.insert(names, prize.name)
			text = if text == "" then prize.text else text
		end
		Ui.fit(table.concat(names, " and "), if next then 30 else 27, {
			Position = UDim2.fromOffset(x, 42),
			Size = UDim2.new(1, -x - 12, 0, 34),
			TextColor3 = strong,
			Parent = card,
		})
		Ui.body(text, 23, {
			Position = UDim2.fromOffset(x, 78),
			Size = UDim2.new(1, -x - 12, 0, tall - 78 - (if done then 10 elseif next then 58 else 40)),
			TextColor3 = if next then Theme.soil else Theme.textDim,
			Parent = card,
		})
		if done then
			continue
		end
		local need = Prestige.need(i - 1)
		if next then
			local earned = math.min(Prestige.earned(State.me), need)
			Ui.frame({
				Name = "Progress",
				Position = UDim2.fromOffset(x, tall - 48),
				Size = UDim2.new(1, -x - 12, 0, 36),
				BackgroundColor3 = Theme.ink,
				Parent = card,
			}, {
				Ui.frame({ Size = UDim2.fromScale(earned / need, 1), BackgroundColor3 = Theme.rust }) :: any,
				Ui.fit(`{Format.short(earned)} of {Format.short(need)} from goods sold`, 24, {
					Position = UDim2.fromOffset(8, 2),
					Size = UDim2.new(1, -16, 1, -4),
					TextColor3 = Theme.light,
					TextXAlignment = Enum.TextXAlignment.Center,
					ZIndex = 2,
				}),
			})
		else
			Ui.fit(`Sell goods for {Format.short(need)}`, 23, {
				Position = UDim2.fromOffset(x, tall - 38),
				Size = UDim2.new(1, -x - 12, 0, 28),
				TextColor3 = Theme.textDim,
				Parent = card,
			})
		end
	end
	Ui.fit("Keep going! Every prestige after 10 makes your boosts better.", 26, {
		LayoutOrder = LAST + 1,
		Size = UDim2.fromOffset(across, 70),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = list,
	}, 3)
	local at = math.max(0, math.min(level, LAST - 1) - 0.5) * (LYING + GAP)
	list.CanvasPosition = Vector2.new(0, at * View.scale * View.windowZoom) -- a canvas moves in real pixels
end

local CARD, NEXT = 236, 330 -- the next one is wider, and lit
local function roadmap(page: Frame, width: number, height: number)
	if View.upright then
		descent(page, width, height)
		return
	end
	local level = State.me.prestige.level
	local wider = if level < LAST then NEXT - CARD else 0
	local long = (CARD + GAP) * LAST + wider + 250
	local list = Ui.scroll({
		Name = "Roadmap",
		Size = UDim2.fromOffset(width, height),
		CanvasSize = UDim2.fromOffset(long, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		ScrollingDirection = Enum.ScrollingDirection.X,
		HorizontalScrollBarInset = Enum.ScrollBarInset.None,
		VerticalScrollBarInset = Enum.ScrollBarInset.None,
		Parent = page,
	})
	local tall = height - 22
	local room = math.floor(tall * 0.36)
	for i = 1, LAST do
		local done, next = i <= level, i == level + 1
		local prizes = Prestige.prizes(i)
		local wide = if next then NEXT else CARD
		local strong, soft =
			if next then Theme.ink else Theme.light, if next then Theme.soil else Theme.textDim
		local card = Ui.card({
			Name = "Station" .. i,
			Position = UDim2.fromOffset(5 + (i - 1) * (CARD + GAP) + (if i > level + 1 then wider else 0), 6),
			Size = UDim2.fromOffset(wide, tall),
			BackgroundColor3 = if next then Theme.amber else Art.earth,
			Parent = list,
		}, {
			Ui.frame({ -- green once it is reached
				Name = "Head",
				Size = UDim2.new(1, 0, 0, 40),
				BackgroundColor3 = Theme.tones[if done then "leaf" else "plum"].lip,
				Visible = not next,
			}) :: GuiObject,
			Art.hole(
				if done then "yes" else "prestige",
				40,
				40,
				if done then "leaf" elseif next then "honey" else "plum",
				{ ZIndex = 2 }
			),
			Ui.fit(if next then `Next: Prestige {i}` else `Prestige {i}`, if next then 33 else 27, {
				Position = UDim2.fromOffset(50, 2),
				Size = UDim2.new(1, -60, 0, 36),
				TextColor3 = if next then strong else Theme.light,
				ZIndex = 2,
			}),
		})
		Ui.apply(den(prizes, wide - 20, room, not (done or next)), {
			Position = UDim2.fromOffset(10, 46),
			Parent = card,
		})
		local names, text = {}, ""
		for _, prize in prizes do
			table.insert(names, prize.name)
			text = if text == "" then prize.text else text
		end
		local rarity = if prizes[1] then rarityOf(prizes[1]) else nil
		local y = 46 + room + 8
		Ui.fit(table.concat(names, " and "), if next then 30 else 25, {
			Position = UDim2.fromOffset(12, y),
			Size = UDim2.new(1, -24, 0, if rarity then 32 else 54),
			TextColor3 = if next or done then strong else Theme.text,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Parent = card,
		})
		if rarity then
			local word = Cards.word(rarity, 22, {
				TextColor3 = Ui.shade(Cards.tint(rarity), 0.55),
				Position = UDim2.fromOffset(12, y + 32),
				Size = UDim2.new(1, -24, 0, 26),
				Parent = card,
			})
			if next then
				word.TextColor3 = Theme.ink
			end
		end
		Ui.body(text, if next then 24 else 21, {
			Position = UDim2.fromOffset(12, y + 62),
			Size = UDim2.new(1, -24, 0, tall - y - 62 - (if next then 58 else 44)),
			TextColor3 = soft,
			Parent = card,
		})
		local need = Prestige.need(i - 1)
		local foot = {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, -8),
			Size = UDim2.new(1, -24, 0, 30),
			Parent = card,
		} :: Ui.Props
		if next then
			local share = math.clamp(Prestige.earned(State.me) / need, 0, 1)
			local bar = Ui.frame({
				Name = "Progress",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 12, 1, -12),
				Size = UDim2.new(1, -24, 0, 36),
				BackgroundColor3 = Theme.ink,
				Parent = card,
			}, {
				Ui.frame({ Size = UDim2.fromScale(share, 1), BackgroundColor3 = Theme.rust }),
			})
			Ui.fit(
				`{Format.short(math.min(Prestige.earned(State.me), need))} of {Format.short(need)} from goods sold`,
				24,
				{
					Position = UDim2.fromOffset(8, 2),
					Size = UDim2.new(1, -16, 1, -4),
					TextColor3 = Theme.light,
					TextXAlignment = Enum.TextXAlignment.Center,
					ZIndex = 2,
					Parent = bar,
				}
			)
		else
			foot.TextColor3 = if done then Theme.good else Theme.textDim
			Ui.fit(if done then "Yours" else `Sell goods for {Format.short(need)}`, 24, foot)
		end
	end
	Ui.fit("Keep going! Every prestige after 10 makes your boosts better.", 26, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(24 + wider + LAST * (CARD + GAP), tall / 2),
		Size = UDim2.fromOffset(200, 170),
		TextWrapped = true,
		Parent = list,
	}, 3)
	-- a canvas moves in real pixels
	local at = math.clamp((math.min(level + 1, LAST) - 1.6) * (CARD + GAP), 0, math.max(0, long - width))
	list.CanvasPosition = Vector2.new(at * View.scale * View.windowZoom, 0)
end

---------------------------------------------------------------- what stays, what goes, what gets better

type Line = { string } -- picture, words
local function kept(pick: string?): { Line }
	local gifts = 0
	for _, count in Prestige.stays(State.me) do
		gifts += count
	end
	local list = {
		{ "research", "All your skills" },
		{ "queens", "Queens, eggs, crowns" },
		{ "amber", "Amber and boosts" },
		{ "trophy", "Passes, badges, clan" },
		{ "gift", `Paid and gift buildings: {gifts}` },
	}
	if pick and pick ~= Permanent.NOTHING then
		table.insert(list, 1, { "yes", `{Buildings.get(pick).name}, your pick` })
	end
	return list
end
local LOST = {
	{ "sugar", "Sugar and goods" },
	{ "shovel", "All other buildings" },
	{ "home", "Land you bought" },
	{ "soldier", "Soldiers and forts" },
	{ "craft", "Workshop and its levels" },
}

local function changes(page: Frame, y: number, width: number, height: number, pick: string?)
	local wide = math.floor((width - GAP * 2) * 0.4)
	local side = math.floor((width - GAP * 2 - wide) / 2)
	local under = 0
	if View.upright then -- what gets better lies under the other two
		wide, side = width, math.floor((width - GAP) / 2)
		height = math.floor((height - GAP) / 2)
		under = height + GAP
	end
	local function column(name: string, tone: string, x: number, room: number, down: number?): Frame
		local card = Art.banner({ width = room, height = height })
		card.Position = UDim2.fromOffset(x, y + (down or 0))
		card.Parent = page
		Ui.frame({
			Name = "Head",
			Size = UDim2.new(1, 0, 0, HEAD - 8),
			BackgroundColor3 = Theme.tones[tone].lip,
			Parent = card,
		})
		Ui.fit(name, 31, {
			Position = UDim2.fromOffset(12, 4),
			Size = UDim2.new(1, -24, 0, HEAD - 16),
			TextColor3 = Theme.light,
			ZIndex = 2,
			Parent = card,
		})
		return card
	end
	local function picture(card: Frame, icon: string, i: number, step: number)
		local side = math.min(40, step - 6)
		Art.hole(icon, side, side, nil, {
			Position = UDim2.fromOffset(10, HEAD + (i - 1) * step + (step - side) / 2),
			Parent = card,
		})
	end
	local function lines(card: Frame, list: { Line })
		local step = math.min(52, math.floor((height - HEAD - 12) / #list))
		for i, line in list do
			picture(card, line[1], i, step)
			Ui.fit(line[2], 25, {
				Position = UDim2.fromOffset(58, HEAD + (i - 1) * step),
				Size = UDim2.new(1, -66, 0, step),
				Parent = card,
			})
		end
	end
	lines(column("You keep", "leaf", 0, side), kept(pick))
	lines(column("Starts over", "berry", side + GAP, side), LOST)

	local level = State.me.prestige.level
	local gain =
		column(`Prestige {level + 1}`, "honey", if under > 0 then 0 else (side + GAP) * 2, wide, under)
	local now, next = Prestige.perks(level), Prestige.perks(level + 1)
	local step = math.min(52, math.floor((height - HEAD - 12) / #now))
	local room = wide - 72
	for i, perk in now do
		picture(gain, perk.icon, i, step)
		local function cell(text: string, x: number, across: number, color: Color3, right: boolean)
			Ui.fit(text, 25, {
				Position = UDim2.fromOffset(58 + room * x, HEAD + (i - 1) * step),
				Size = UDim2.fromOffset(room * across, step),
				TextColor3 = color,
				TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
				Parent = gain,
			})
		end
		cell(perk.name, 0, 0.44, Theme.text, false)
		cell(perk.value, 0.44, 0.26, Theme.textDim, true)
		cell(next[i].value, 0.74, 0.26, Theme.light, true)
	end
end

---------------------------------------------------------------- the window

local function build(ctx: Window.Context)
	local upright = View.upright
	local foot = View.touch + 10
	local page: Frame
	local function turn(): Frame
		Ui.clear(ctx.body)
		page = Ui.frame({ Name = "Page", Size = UDim2.fromScale(1, 1), Parent = ctx.body })
		return page
	end
	local function button(text: string, tone: string, x: number, width: number, act: () -> ()): Ui.Button
		return Ui.button(text, tone, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, x, 1, 0),
			Size = UDim2.fromOffset(width, View.touch),
			TextSize = 32,
			Parent = page,
		}, act)
	end

	local menu: () -> ()
	local function confirm(pick: string?)
		turn()
		Ui.fit("Ready? This can't be undone!", 34, {
			Position = UDim2.fromOffset(4, 0),
			Size = UDim2.new(1, -8, 0, 40),
			TextColor3 = Theme.light,
			Parent = page,
		}, 4)
		changes(page, 50, ctx.width, ctx.height - 50 - foot - GAP, pick)
		button("Back", "bark", if upright then -215 else -270, if upright then 170 else 200, function()
			menu()
		end)
		local hold = button(
			"Hold to prestige",
			"leaf",
			if upright then 92 else 110,
			if upright then 412 else 420,
			function() end
		)
		hold.root.Name = "Glint"
		local arm: (boolean) -> ()
		arm = Lesson.holding(hold, function()
			Actions.send(nil, nil, "Prestige", pick)
			task.delay(1.5, function()
				if hold.root.Parent then
					arm(true) -- the server said no
				end
			end)
		end, Config.HOLD)
		arm(true)
	end
	local function choose()
		local inside = table.clone(ctx)
		inside.body = turn()
		KeepPicker.build(inside, confirm, function()
			menu()
		end)
	end

	local paint = function() end
	menu = function()
		local mine = turn()
		paint = function() end
		if ctx.tab == "roadmap" then
			roadmap(page, ctx.width, ctx.height)
			return
		elseif ctx.tab == "changes" then
			local tall = HEAD + 6 * 52 + 16
			changes(page, 4, ctx.width, math.min(ctx.height - 8, if upright then tall * 2 + GAP else tall))
			return
		end
		local ground = math.floor(ctx.height * 0.6)
		if upright then -- gift, boosts, button and words are all under each other there
			ground = math.floor(math.max(ctx.height * 0.38, math.min(ctx.height * 0.6, ctx.height - 480)))
		end
		local deep = ctx.height - ground + 18
		local earth = Ui.frame({ -- the earth she walks on, down to the tabs
			Name = "Ground",
			Position = UDim2.fromOffset(-BLEED, ground),
			Size = UDim2.new(1, BLEED * 2, 0, deep),
			BackgroundColor3 = Art.earth,
			ClipsDescendants = true,
			ZIndex = 2,
			Parent = page,
		}, { Ui.frame({ Size = UDim2.new(1, 0, 0, 9), BackgroundColor3 = Theme.ink }) })
		for i, stone in STONES do
			Ui.frame({
				Position = UDim2.new(stone[1], 0, 0, deep * stone[2]),
				Size = UDim2.fromOffset(stone[3], stone[4]),
				BackgroundColor3 = Art.earth:Lerp(if i % 2 == 0 then Theme.clay else Theme.ink, 0.22),
				Parent = earth,
			})
		end
		Earth.edge(page, -BLEED, ground, ctx.width + BLEED * 2, -1, { rough = 4, z = 1 })
		local sky = Ui.frame({ -- where sparks rise once it is time
			Name = "Sky",
			Position = UDim2.fromOffset(-BLEED, 0),
			Size = UDim2.new(1, BLEED * 2, 0, ground),
			ClipsDescendants = true,
			ZIndex = 1,
			Parent = page,
		})
		local step = walk(page, ctx.width, ground)
		local wide = if View.compact then 300 else 250
		local ends = facts(page, ground + 20, if upright then ctx.width else ctx.width - wide - 20)
		Ui.fit("You start over, but stronger. Queens, skills and Amber stay. Buildings and Sugar go.", 23, {
			TextWrapped = upright,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 2, 1, -6),
			Size = if upright then UDim2.new(1, -4, 0, 56) else UDim2.new(1, -wide - 24, 0, 30),
			TextColor3 = Theme.textDim,
			ZIndex = 5,
			Parent = page,
		})
		local go: Ui.Button? = nil
		local shown: boolean? = nil
		paint = function()
			if mine ~= page then
				return -- picking or confirming
			end
			step()
			local ready = Prestige.ready(State.me)
			if ready == shown then
				return
			end
			shown = ready
			if go then
				go.root:Destroy()
			end
			go = Ui.button(if ready then "Prestige!" else "Not yet", "leaf", {
				Name = if ready then "Glint" else "Wait",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -2, 0, if upright then ends + 14 else ground + 34),
				Size = if upright
					then UDim2.new(1, -4, 0, View.touch + 12)
					else UDim2.fromOffset(wide, View.touch + 12),
				TextSize = 36,
				ZIndex = 5,
				Parent = page,
			}, choose);
			(go :: Ui.Button).setEnabled(ready)
			if ready then
				Motion.motes(sky, { Theme.light, Theme.amber }, 12, 7)
				local swell = Instance.new("UIScale")
				swell.Parent = (go :: Ui.Button).face
				Motion.pulse(swell, 0.03, 1.4)
			end
		end
		paint()
	end
	menu()
	ctx.observe("me.stats.earn", function()
		paint()
	end)
end

return {
	title = "Prestige",
	icon = "prestige",
	width = 1100,
	height = 660,
	tabs = {
		{ id = "now", label = "Prestige", icon = "prestige" },
		{ id = "roadmap", label = "Roadmap", icon = "gift" },
		{ id = "changes", label = "Changes", icon = "book" },
	},
	build = build,
} :: Window.Screen
