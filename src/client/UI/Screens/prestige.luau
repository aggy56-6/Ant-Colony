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
local Earth = require(UI.Earth)
local KeepPicker = require(UI.KeepPicker)
local Lesson = require(UI.Lesson)
local Marks = require(UI.Marks)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP = 12
local HEAD = 52 -- the title of a column
local LAST = #Config.ROADMAP
local MAIN = 3 -- so many of what a level gives stand on the first page; all of it under Changes
local SUN = 0.86 -- where the window's light comes from, across
local BLEED = 14 -- how far the tunnel reaches past the body at the sides
local MARKS: { [string]: string } = { sugar = "sugar", shop = "shop", queens = "crown" }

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
	for i = 0, 1 do
		Earth.ant(crew, i * 72, 0, 21, nil, 4)
	end
	local big =
		Ui.fit("", 68, { Name = "Earned", Size = UDim2.fromOffset(330, 72), ZIndex = 7, Parent = page }, 5)
	local small =
		Ui.fit("", 30, { Name = "Need", Size = UDim2.fromOffset(330, 34), ZIndex = 7, Parent = page }, 4)
	big.TextColor3, small.TextColor3 = Theme.light, Theme.light
	return function()
		local me = State.me
		local earned, need = Prestige.earned(me), Prestige.need(me.prestige.level)
		local share = math.clamp(earned / need, 0, 1)
		local x = start + (goal - start) * share
		team.Position = UDim2.fromOffset(x, ground)
		local late = share > 0.45 -- the words stand where she is not
		local words = if late then math.min(width * 0.13, x - size * 1.7 - 330) else x + size * 1.9
		words = math.max(words, 8)
		big.Position = UDim2.fromOffset(words, ground * 0.28)
		small.Position = UDim2.fromOffset(words + 2, ground * 0.28 + 74)
		big.Text = Format.short(math.min(earned, need))
		small.Text = `of {Format.short(need)} Sugar`
		crew.Visible = late
		crew.Position = UDim2.fromOffset(34, ground)
	end
end

local function facts(page: Frame, y: number, width: number)
	local level = State.me.prestige.level
	local now, next = Prestige.perks(level), Prestige.perks(level + 1)
	local step = math.floor(width / MAIN)
	for i = 1, MAIN do
		local perk = next[i]
		local cell = Ui.frame({
			Name = "Perk" .. i,
			Position = UDim2.fromOffset((i - 1) * step, y),
			Size = UDim2.fromOffset(step - GAP, 104),
			ZIndex = 5,
			Parent = page,
		})
		Marks.at(MARKS[perk.icon], 58, { Position = UDim2.fromOffset(2, 8), Parent = cell })
		Ui.fit(perk.value, 44, {
			Position = UDim2.fromOffset(74, 0),
			Size = UDim2.new(1, -74, 0, 46),
			TextColor3 = Theme.amber,
			Parent = cell,
		})
		Ui.fit(perk.name, 25, {
			Position = UDim2.fromOffset(74, 48),
			Size = UDim2.new(1, -74, 0, 28),
			Parent = cell,
		})
		if level > 0 then
			Ui.fit(`now {now[i].value}`, 21, {
				Position = UDim2.fromOffset(74, 78),
				Size = UDim2.new(1, -74, 0, 24),
				TextColor3 = Theme.textDim,
				Parent = cell,
			})
		end
	end
end

---------------------------------------------------------------- the roadmap

local CARD = 236
local function roadmap(page: Frame, width: number, height: number)
	local level = State.me.prestige.level
	local long = (CARD + GAP) * LAST + 250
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
		local card = Ui.card({
			Name = "Station" .. i,
			Position = UDim2.fromOffset(5 + (i - 1) * (CARD + GAP), 6),
			Size = UDim2.fromOffset(CARD, tall),
			BackgroundColor3 = Theme.ink,
			Parent = list,
		}, {
			Ui.fit(`Prestige {i}`, 27, {
				Position = UDim2.fromOffset(12, 8),
				Size = UDim2.new(1, -24, 0, 32),
				TextColor3 = if next then Theme.amber elseif done then Theme.light else Theme.textDim,
			}) :: GuiObject,
		})
		Art.den(if done or next then Theme.bands[4] else Theme.soilLight, CARD - 20, room, 16, {
			Position = UDim2.fromOffset(10, 46),
			Parent = card,
		})
		local names, text = {}, ""
		for k, prize in prizes do
			local wide = math.min((CARD - 20) / #prizes, room * 1.2)
			Ascend.picture(prize, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromOffset(10 + (CARD - 20) * (k - 0.5) / #prizes, 46 + room - 4),
				Size = UDim2.fromOffset(wide, math.min(wide, room - 4)),
				ZIndex = 4,
				Parent = card,
			})
			table.insert(names, prize.name)
			text = if text == "" then prize.text else text
		end
		local y = 46 + room + 8
		Ui.fit(table.concat(names, " and "), 25, {
			Position = UDim2.fromOffset(12, y),
			Size = UDim2.new(1, -24, 0, 54),
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Parent = card,
		})
		Ui.body(text, 21, {
			Position = UDim2.fromOffset(12, y + 58),
			Size = UDim2.new(1, -24, 0, tall - y - 58 - 44),
			TextColor3 = Theme.textDim,
			Parent = card,
		})
		Ui.fit(if done then "Yours" else `{Format.short(Prestige.need(i - 1))} Sugar`, 24, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, -8),
			Size = UDim2.new(1, -24, 0, 30),
			TextColor3 = if done then Theme.good elseif next then Theme.light else Theme.textDim,
			Parent = card,
		})
	end
	Ui.fit("Keep going! Every prestige after 10 makes your boosts better.", 26, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(24 + LAST * (CARD + GAP), tall / 2),
		Size = UDim2.fromOffset(200, 170),
		TextWrapped = true,
		Parent = list,
	}, 3)
	-- a canvas moves in real pixels
	local at = math.clamp((math.min(level + 1, LAST) - 1.6) * (CARD + GAP), 0, math.max(0, long - width))
	list.CanvasPosition = Vector2.new(at * View.scale * View.windowZoom, 0)
end

---------------------------------------------------------------- what stays, what goes, what gets better

local function kept(pick: string?): { string }
	local gifts = 0
	for _, count in Prestige.stays(State.me) do
		gifts += count
	end
	local list = {
		"All your skills",
		"Queens, eggs, crowns",
		"Amber and boosts",
		"Passes, badges, clan",
		`Paid and gift buildings: {gifts}`,
	}
	if pick and pick ~= Permanent.NOTHING then
		table.insert(list, 1, `{Buildings.get(pick).name}, your pick`)
	end
	return list
end
local LOST = {
	"Sugar and goods",
	"All other buildings",
	"Land you bought",
	"Soldiers and forts",
	"Workshop and its levels",
}

local function changes(page: Frame, y: number, width: number, height: number, pick: string?)
	local wide = math.floor((width - GAP * 2) * 0.4)
	local side = math.floor((width - GAP * 2 - wide) / 2)
	local function column(name: string, x: number, room: number): Frame
		local card = Art.banner({ width = room, height = height })
		card.Position = UDim2.fromOffset(x, y)
		card.Parent = page
		Ui.fit(name, 31, {
			Position = UDim2.fromOffset(18, 10),
			Size = UDim2.new(1, -36, 0, HEAD - 14),
			TextColor3 = Theme.amber,
			Parent = card,
		})
		return card
	end
	local function lines(card: Frame, list: { string })
		local step = math.min(52, math.floor((height - HEAD - 12) / #list))
		for i, text in list do
			Ui.fit(text, 25, {
				Position = UDim2.fromOffset(18, HEAD + (i - 1) * step),
				Size = UDim2.new(1, -30, 0, step),
				Parent = card,
			})
		end
	end
	lines(column("You keep", 0, side), kept(pick))
	lines(column("Starts over", side + GAP, side), LOST)

	local level = State.me.prestige.level
	local gain = column(`Prestige {level + 1}`, (side + GAP) * 2, wide)
	local now, next = Prestige.perks(level), Prestige.perks(level + 1)
	local step = math.min(52, math.floor((height - HEAD - 12) / #now))
	local room = wide - 36
	for i, perk in now do
		local function cell(text: string, x: number, across: number, color: Color3, right: boolean)
			Ui.fit(text, 25, {
				Position = UDim2.fromOffset(18 + room * x, HEAD + (i - 1) * step),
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
		button("Back", "bark", -270, 200, function()
			menu()
		end)
		local hold = button("Hold to prestige", "leaf", 110, 420, function() end)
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
			changes(page, 4, ctx.width, math.min(ctx.height - 8, HEAD + 6 * 52 + 16))
			return
		end
		local ground = math.floor(ctx.height * 0.6)
		Ui.frame({ -- the earth she walks on, down to the tabs
			Name = "Ground",
			Position = UDim2.fromOffset(-BLEED, ground),
			Size = UDim2.new(1, BLEED * 2, 1, -ground + BLEED * 2),
			BackgroundColor3 = Theme.ink,
			ZIndex = 2,
			Parent = page,
		})
		Earth.edge(page, -BLEED, ground, ctx.width + BLEED * 2, -1, { rough = 4, z = 1 })
		local step = walk(page, ctx.width, ground)
		local wide = if View.compact then 300 else 250
		facts(page, ground + 22, ctx.width - wide - 20)
		Ui.fit("You start over, but stronger. Queens, skills and Amber stay. Buildings and Sugar go.", 23, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 2, 1, -6),
			Size = UDim2.new(1, -wide - 24, 0, 30),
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
				Position = UDim2.new(1, -2, 0, ground + 34),
				Size = UDim2.fromOffset(wide, View.touch + 12),
				TextSize = 36,
				ZIndex = 5,
				Parent = page,
			}, choose);
			(go :: Ui.Button).setEnabled(ready)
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
		{ id = "changes", label = "Changes", icon = "prestige" },
	},
	build = build,
} :: Window.Screen
