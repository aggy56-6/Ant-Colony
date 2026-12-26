--!strict
-- Starting over by choice: the roadmap of its rewards, how far the next one is, what stays, what goes and what a level
-- gives. When it is earned: one building is picked to stay for ever, then a button wants to be held.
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
local Icons = require(UI.Icons)
local KeepPicker = require(UI.KeepPicker)
local Lesson = require(UI.Lesson)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP = 12
local HEAD = 46 -- the title of a column
local LAST = #Config.ROADMAP
type Line = { icon: string, text: string }

---------------------------------------------------------------- the roadmap

local STEP = 134 -- from one station to the next
local PLATE = 98
local WAVE = 22 -- how far the path swings up and down
local EDGE = 84 -- the first station from the edge of the path

local function spot(level: number, height: number): Vector2
	return Vector2.new(EDGE + (level - 1) * STEP, height / 2 - 12 - math.cos(level * math.pi) * WAVE)
end

local function roadmap(page: Frame, y: number, width: number, height: number)
	local level = State.me.prestige.level
	local side = math.floor(math.min(300, width * 0.32))
	local card = Ui.frame({
		Name = "Details",
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.fromOffset(side, height),
		Parent = page,
	})
	local rings: { Frame } = {}
	local function show(which: number)
		for i, ring in rings do
			ring.Visible = i == which
		end
		Ui.clear(card)
		local prizes = Prestige.prizes(which)
		local tone = if which <= level then "leaf" elseif which == level + 1 then "honey" else "plum"
		local plate = Art.banner({
			width = side,
			height = height,
			tone = tone,
			lightAt = Vector2.new(0.5, 0.42),
		})
		plate.Parent = card
		Ui.fit(`Prestige {which}`, 30, {
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.new(1, -24, 0, 36),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = plate,
		}, 3.5)
		-- on a phone the price only stands under the station
		local words = if not View.compact then 74 elseif #prizes > 1 then 50 else 72
		local foot = if View.compact then 6 else 36
		local names = if #prizes > 1 then 54 else 34 -- two of them share the width
		local tall = height - 40 - names - words - foot + 14 -- names may lie over its foot
		for i, prize in prizes do
			Motion.bob(
				Ascend.picture(prize, {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new((i - 0.5) / #prizes, 0, 0, 38),
					Size = UDim2.fromOffset(math.min(side / #prizes - 8, tall * 1.25), tall),
					ZIndex = 3,
					Parent = plate,
				}),
				3
			)
		end
		local function line(
			text: string,
			size: number,
			at: number,
			room: number,
			color: Color3,
			x: number?,
			share: number?
		)
			Ui.fit(text, size, {
				Position = UDim2.new(x or 0, 10, 0, at),
				Size = UDim2.new(share or 1, -20, 0, room),
				TextColor3 = color,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 4,
				Parent = plate,
			}, 3)
		end
		for i, prize in prizes do
			line(
				prize.name,
				26,
				height - 36 - words - names,
				names,
				Theme.tones.honey.light,
				(i - 1) / #prizes,
				1 / #prizes
			)
		end
		line(if prizes[1] then prizes[1].text else "", 21, height - 36 - words, words, Theme.white)
		if not View.compact then
			line(
				if which <= level
					then "It's yours!"
					else `Sell for {Format.short(Prestige.need(which - 1))} Sugar`,
				22,
				height - 34,
				28,
				if which <= level then Theme.good else Theme.white
			)
		end
	end

	local frame = Art.banner({
		width = width - side - GAP,
		height = height,
		tone = "dew",
		place = "meadow",
		lightAt = Vector2.new(0.5, 1),
	})
	frame.Name = "Roadmap"
	frame.Position = UDim2.fromOffset(side + GAP, y)
	frame.Parent = page
	local long = EDGE * 2 + (LAST - 1) * STEP + 230
	local list = Ui.scroll({
		Name = "Path",
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.new(1, -12, 1, -8),
		CanvasSize = UDim2.fromOffset(long, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		ScrollingDirection = Enum.ScrollingDirection.X,
		HorizontalScrollBarInset = Enum.ScrollBarInset.None,
		VerticalScrollBarInset = Enum.ScrollBarInset.None,
		ZIndex = 3,
		Parent = frame,
	})
	local room = height - 8
	-- stepping stones: golden where the colony has been
	local STONES = 5
	for i = 0, LAST - 1 do
		local from, to = spot(i, room), spot(i + 1, room)
		for k = 1, STONES do
			local u = k / (STONES + 1)
			local at = from:Lerp(to, u)
			local gone = i < level
			if at.X > 8 then
				Ui.frame({
					Name = "Stone",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(at.X, at.Y + math.sin(u * math.pi * 2) * 5),
					Size = UDim2.fromOffset(15, 15),
					BackgroundColor3 = if gone then Theme.tones.honey.light else Theme.tones.dew.lip,
					Parent = list,
				}, { Ui.round(), Ui.stroke(3) })
			end
		end
	end
	local marks: { GuiObject } = {}
	for i = 1, LAST do
		local at = spot(i, room)
		local done, next = i <= level, i == level + 1
		local tone = Theme.tones[if done then "leaf" elseif next then "honey" else "stone"]
		local button, body = Ui.pressable({
			Name = "Station" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(at.X, at.Y),
			Size = UDim2.fromOffset(PLATE, PLATE),
			ZIndex = 2,
			Parent = list,
		}, function()
			show(i)
		end)
		local face = Ui.frame({
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.white,
			Parent = body,
		}, {
			Ui.corner(26),
			(if next then Ui.glow(6, "gold") else Ui.stroke(4)) :: any,
			Ui.gradient(tone.light, if done or next then tone.face else tone.lip),
		})
		Art.rim(26, 4, 0.3).Parent = face
		local ring = Ui.frame({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 14, 1, 14),
			Visible = false,
			Parent = body,
		}, { Ui.corner(32), Ui.stroke(4, Theme.white) })
		rings[i] = ring
		local prizes = Prestige.prizes(i)
		for k, prize in prizes do
			local size = if #prizes > 1 then 0.72 else 0.94
			Ascend.picture(prize, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(
					if #prizes > 1 then 0.3 + (k - 1) * 0.4 else 0.5,
					if #prizes > 1 then 0.62 - (k - 1) * 0.2 else 0.5
				),
				Size = UDim2.fromScale(size, size),
				ZIndex = 5 - k,
				Parent = face,
			})
		end
		local badge = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(12, 12),
			Size = UDim2.fromOffset(42, 42),
			BackgroundColor3 = Theme.white,
			ZIndex = 6,
			Parent = body,
		}, {
			Ui.round(),
			Ui.stroke(3.5),
			Ui.gradient(tone.light, tone.face),
			Ui.fit(tostring(i), 28, {
				Position = UDim2.fromOffset(3, 3),
				Size = UDim2.new(1, -6, 1, -6),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 2,
			}, 3),
		})
		badge.Name = "Number"
		if done or not next then
			Icons.at(if done then "yes" else "lock", 40, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(1, -10, 1, -12),
				ZIndex = 6,
				Parent = body,
			})
		else
			local throb = Instance.new("UIScale")
			throb.Parent = face
			Motion.pulse(throb, 0.04, 1.3)
			local arrow = Icons.at("prestige", 46, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(1, -8, 0, 6),
				ZIndex = 6,
				Parent = body,
			})
			Motion.bob(arrow, 4, 1.2)
		end
		Ui.fit(if done then "Done!" elseif next then "Next!" else Format.short(Prestige.need(i - 1)), 23, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(at.X, at.Y + PLATE / 2 + 8),
			Size = UDim2.fromOffset(STEP - 20, 28),
			TextColor3 = if done then Theme.good elseif next then Theme.tones.honey.light else Theme.white,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
			Parent = list,
		}, 3)
		marks[i] = button
	end
	Ui.fit("Keep going! Every prestige after 10 makes your boosts better.", 22, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(spot(LAST, room).X + PLATE / 2 + 44, room / 2 - 10),
		Size = UDim2.fromOffset(180, 120),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = list,
	}, 3)
	local here = math.min(level + 1, LAST)
	show(here)
	local sight = width - side - GAP - 12
	-- a canvas moves in real pixels
	local at = math.clamp(spot(here, room).X - sight * 0.42, 0, math.max(0, long - sight))
	list.CanvasPosition = Vector2.new(at * View.scale * View.windowZoom, 0)
end

---------------------------------------------------------------- what stays, what goes, what gets better

local function kept(pick: string?): { Line }
	local gifts = 0
	for _, count in Prestige.stays(State.me) do
		gifts += count
	end
	local list: { Line } = {
		{ icon = "research", text = "All your skills" },
		{ icon = "queens", text = "Queens, eggs, crowns" },
		{ icon = "amber", text = "Amber and boosts" },
		{ icon = "robux", text = "Passes, badges, clan" },
		{ icon = "stash", text = `Paid and gift buildings: {gifts}` },
	}
	if pick and pick ~= Permanent.NOTHING then
		table.insert(list, 1, { icon = "home", text = `{Buildings.get(pick).name}, your pick` })
	end
	return list
end
local LOST: { Line } = {
	{ icon = "sugar", text = "Sugar and goods" },
	{ icon = "home", text = "All other buildings" },
	{ icon = "shovel", text = "Land you bought" },
	{ icon = "soldier", text = "Soldiers and forts" },
	{ icon = "craft", text = "Workshop and its levels" },
}

local function changes(page: Frame, y: number, width: number, height: number, pick: string?)
	local wide = math.floor((width - GAP * 2) * 0.4)
	local side = math.floor((width - GAP * 2 - wide) / 2)
	local function column(name: string, tone: string, x: number, room: number): Frame
		local card =
			Art.banner({ width = room, height = height, tone = tone, lightAt = Vector2.new(0.5, 0.4) })
		card.Position = UDim2.fromOffset(x, y)
		card.Parent = page
		Ui.fit(name, 30, {
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.new(1, -24, 0, HEAD - 8),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = card,
		}, 3.5)
		return card
	end
	local function lines(card: Frame, list: { Line }, room: number)
		local step = math.floor((height - HEAD - 8) / #list)
		local size = math.min(step - 4, 52)
		for i, line in list do
			local top = HEAD + (i - 1) * step
			Icons.at(line.icon, size, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(10, top + step / 2),
				ZIndex = 4,
				Parent = card,
			})
			Ui.fit(line.text, 24, {
				Position = UDim2.fromOffset(size + 18, top),
				Size = UDim2.fromOffset(room - size - 28, step),
				TextWrapped = true,
				ZIndex = 4,
				Parent = card,
			}, 3)
		end
	end
	lines(column("You keep", "leaf", 0, side), kept(pick), side)
	lines(column("Starts over", "berry", side + GAP, side), LOST, side)

	local level = State.me.prestige.level
	local gain = column(`Prestige {level + 1}`, "plum", (side + GAP) * 2, wide)
	local now, next = Prestige.perks(level), Prestige.perks(level + 1)
	local step = math.floor((height - HEAD - 8) / #now)
	local pic = math.min(step - 2, 46)
	for i, perk in now do
		local top = HEAD + (i - 1) * step
		Icons.at(perk.icon, pic, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(10, top + step / 2),
			ZIndex = 4,
			Parent = gain,
		})
		local left = pic + 18
		local room = wide - left - 12
		local function cell(text: string, x: number, across: number, color: Color3, right: boolean)
			Ui.fit(text, 23, {
				Position = UDim2.fromOffset(left + x, top),
				Size = UDim2.fromOffset(across, step),
				TextColor3 = color,
				TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
				ZIndex = 4,
				Parent = gain,
			}, 3)
		end
		cell(perk.name, 0, room * 0.46, Theme.white, false)
		cell(perk.value, room * 0.44, room * 0.26, Theme.textDim, true)
		cell("→", room * 0.69, room * 0.06, Theme.textDim, true)
		cell(next[i].value, room * 0.75, room * 0.25, Theme.good, true)
	end
end

---------------------------------------------------------------- the first page: what for, at a glance

local MAIN = 3 -- so many of what a level gives; all of it stands under Changes
local function glance(page: Frame, y: number, width: number, height: number)
	local level = State.me.prestige.level
	local now, next = Prestige.perks(level), Prestige.perks(level + 1)
	local step = math.floor((height + GAP) / MAIN)
	for i = 1, MAIN do
		local card = Art.banner({
			width = width,
			height = step - GAP,
			tone = "plum",
			lightAt = Vector2.new(0.8, 0.5),
		})
		card.Name = "Perk" .. i
		card.Position = UDim2.fromOffset(0, y + (i - 1) * step)
		card.Parent = page
		local size = math.min(step - GAP - 8, 90)
		Icons.at(now[i].icon, size, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 18, 0.5, 0),
			ZIndex = 4,
			Parent = card,
		})
		local function cell(text: string, x: number, across: number, letters: number, color: Color3)
			Ui.fit(text, letters, {
				Position = UDim2.new(x, 0, 0, 0),
				Size = UDim2.fromScale(across, 1),
				TextColor3 = color,
				TextXAlignment = if x < 0.4 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center,
				ZIndex = 4,
				Parent = card,
			}, 4)
		end
		cell(now[i].name, 0.15, 0.3, 36, Theme.white)
		cell(now[i].value, 0.47, 0.18, 40, Theme.white)
		cell("→", 0.65, 0.08, 40, Theme.tones.honey.light)
		cell(next[i].value, 0.73, 0.24, 50, Theme.good)
	end
end

---------------------------------------------------------------- the window

local function build(ctx: Window.Context)
	local foot = View.touch + 10
	local top = if View.compact then 78 else 92
	local height = ctx.height - top - foot - GAP
	local page: Frame
	local function turn(): Frame
		Ui.clear(ctx.body)
		page = Ui.frame({ Name = "Page", Size = UDim2.fromScale(1, 1), Parent = ctx.body })
		return page
	end
	local function heading(text: string): TextLabel
		return Ui.title(text, 34, "gold", {
			Size = UDim2.new(1, 0, 0, 38),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = page,
		}, 4)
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
		heading("Ready? This can't be undone!")
		changes(page, 48, ctx.width, ctx.height - 48 - foot - GAP, pick)
		button("Back", "bark", -270, 200, function()
			menu()
		end)
		local hold = button("Hold to prestige", "honey", 110, 420, function() end)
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
		local title = heading("")
		local bar = Ui.bar(Theme.tones.honey.face, {
			Name = "Way",
			Position = UDim2.fromOffset(6, 40),
			Size = UDim2.new(1, -12, 0, top - 40 - GAP),
			Parent = page,
		}, 24)
		if ctx.tab == "now" then
			glance(page, top, ctx.width, height)
		elseif ctx.tab == "changes" then
			changes(page, top, ctx.width, height)
		else
			roadmap(page, top, ctx.width, height)
		end
		local go: Ui.Button? = nil
		local shown: boolean? = nil
		paint = function()
			if mine ~= page then
				return -- picking or confirming
			end
			local me = State.me
			local earned, need = Prestige.earned(me), Prestige.need(me.prestige.level)
			local ready = Prestige.ready(me)
			title.Text = if ready
				then "Your colony is ready to prestige!"
				elseif ctx.tab == "now" then "You start over, but stronger."
				else `Sell goods for {Format.short(need)} Sugar in all, then start over stronger!`
			bar.set(
				earned / need,
				`{Format.short(math.min(earned, need))} / {Format.short(need)} Sugar ({math.floor(
					math.min(1, earned / need) * 100
				)}%)`
			)
			if ready == shown then
				return
			end
			shown = ready
			if go then
				go.root:Destroy()
			end
			go = button(if ready then "Prestige!" else "Not yet", "honey", 0, 420, choose)
			local made = go :: Ui.Button
			made.root.Name = if ready then "Glint" else "Wait"
			made.setEnabled(ready)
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
		{ id = "now", label = "Prestige", icon = "prestige", tone = "honey", sign = "!" },
		{ id = "roadmap", label = "Roadmap", icon = "gift", tone = "leaf", sign = "*" },
		{ id = "changes", label = "Changes", icon = "prestige", tone = "plum", sign = "+" },
	},
	build = build,
} :: Window.Screen
