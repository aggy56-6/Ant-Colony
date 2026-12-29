--!strict
-- Gifts for the minutes played today: one label each, with the picture of what is inside.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Buildings = require(Shared.Config.Buildings)
local Eggs = require(Shared.Config.Eggs)
local PlayGifts = require(Shared.Config.PlayGifts)
local Format = require(Shared.Util.Format)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local GiftClock = require(UI.GiftClock)
local Loot = require(UI.Loot)
local TextFit = require(UI.TextFit)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP, EDGE = 10, 11
local ACROSS = 4

-- What is or was in it
local function inside(index: number): PlayGifts.Haul
	local got = State.me.playGifts.claimed[PlayGifts.key(index)]
	if got and Eggs.byId[got] then
		return { eggs = { [got] = 1 } }
	end
	local haul = PlayGifts.haul(State.me, index, State.world.market.prices)
	if got and Buildings.byId[got] then
		haul.buildings = { [got] = 1 }
	end
	return haul
end

local function build(ctx: Window.Context)
	local top = 42
	-- Upright there are two beside each other, each with its picture beside its words.
	local upright = View.upright
	local ACROSS = if upright then 2 else ACROSS
	local timer = Ui.fit("", 26, { Size = UDim2.new(1, 0, 0, 34), Parent = ctx.body })
	local holder = Ui.frame({
		Position = UDim2.fromOffset(2, top),
		Size = UDim2.new(1, -4, 1, -top),
		Parent = ctx.body,
	})
	local rows = math.ceil(#PlayGifts.list / ACROSS)
	local width = math.floor((ctx.width - 6 - GAP * (ACROSS - 1)) / ACROSS)
	local height = math.floor((ctx.height - top - 12 - GAP * (rows - 1)) / rows)
	local countdown: TextLabel? = nil

	local function card(index: number)
		local haul = inside(index)
		local cells = Loot.cells(haul)
		local first = cells[1]
		if haul.sugar and not first.def then
			first.text ..= " Sugar"
		end
		local def = first.def
		local inks: Art.Inks = if def then def.rarity else first.color
		local taken, ready = PlayGifts.claimed(State.me, index), PlayGifts.ready(State.me, index)
		local coming = PlayGifts.next(State.me) == index and not ready
		local label = Art.label(inks, {
			Name = "Gift" .. index,
			Position = UDim2.fromOffset(
				(index - 1) % ACROSS * (width + GAP),
				(index - 1) // ACROSS * (height + GAP)
			),
			Size = UDim2.fromOffset(width, height),
			Parent = holder,
		}, true)
		local root = label.root
		local pic = if upright then math.floor(width * 0.44) else width - EDGE * 2 -- width of the picture
		local left = if upright then EDGE + pic + 10 else EDGE -- of the words
		local inner = width - left - EDGE
		local function word(
			text: string,
			size: number,
			x: number,
			y: number,
			w: number,
			color: Color3
		): TextLabel
			return Ui.fit(text, size, {
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(w, size + 7),
				TextColor3 = color,
				ZIndex = 4,
				Parent = root,
			})
		end
		word(
			GiftClock.name(index),
			25,
			left + 3,
			EDGE - 2,
			if upright then inner - 3 else inner * 0.5,
			Theme.labelRed
		)
		if def then
			local rarity = if upright
				then word(def.rarity, 21, left + 3, EDGE + 28, inner - 3, label.ink)
				else word(def.rarity, 22, EDGE + inner * 0.45, EDGE, inner * 0.55 - 3, label.ink)
			rarity.Name = "Rarity"
			rarity.TextXAlignment = if upright then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
		end
		local foot = if ready then View.touch + 6 else 0
		local more = if cells[2] and not ready then 27 else 0
		local at = if upright then EDGE else EDGE + 33
		local tall = if upright then height - EDGE * 2 else height - at - EDGE - foot - more - 33
		local print = Art.print(inks, pic, tall, math.floor(tall * 0.22), {
			Position = UDim2.fromOffset(EDGE, at),
			ZIndex = 2,
			Parent = root,
		}, false)
		local size = math.min(pic, math.floor(tall * 0.96))
		local middle = EDGE + pic / 2
		if def then
			Loot.portrait(def, root, UDim2.fromOffset(middle, at + tall / 2 - 2), size + 10, 3)
		else
			Ui.apply(first.picture(), {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromOffset(middle, at + tall - 3),
				Size = UDim2.fromOffset(size, size),
				ZIndex = 3,
				Parent = root,
			})
		end
		local under = if upright then EDGE + (if def then 53 else 30) else at + tall + 3
		local others: { string } = {}
		for i = 2, #cells do
			table.insert(others, cells[i].text)
		end
		local text = if ready and #others > 0
			then `{first.text}, {table.concat(others, ", ")}`
			else first.text
		local what = word(text, 23, left + 2, under, inner - 4, label.ink)
		if upright and ready and #others > 0 then -- all of it on two lines, over the button
			what.TextWrapped = true
			what.Size = UDim2.fromOffset(inner - 4, 54)
			what.TextYAlignment = Enum.TextYAlignment.Top
		end
		if more > 0 then
			word(table.concat(others, ", "), 21, left + 2, under + 28, inner - 4, Theme.ink)
		end
		if taken then
			local wide = math.min(pic - 10, 142)
			Ui.frame({
				Name = "Stamp",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(middle, at + tall / 2),
				Size = UDim2.fromOffset(wide, 40),
				BackgroundColor3 = Theme.label,
				Rotation = -11,
				ZIndex = 6,
				Parent = root,
			}, {
				Ui.stroke(3, Theme.labelRed),
				Ui.fit("Opened", 26, {
					Position = UDim2.fromOffset(5, 3),
					Size = UDim2.new(1, -10, 1, -6),
					TextColor3 = Theme.labelRed,
					TextXAlignment = Enum.TextXAlignment.Center,
				}),
			})
		elseif ready then
			Ui.button("CLAIM", "honey", {
				Name = "Glint",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, left, 1, -EDGE),
				Size = UDim2.fromOffset(inner, View.touch),
				TextSize = 30,
				ZIndex = 6,
				Parent = root,
			}, function(button)
				Actions.send(button, function(got: any)
					Bridge.playGift:Fire(got.index, got.haul)
				end, "ClaimPlayGift", index)
			end)
		elseif coming then
			countdown = Ui.fit("", 24, {
				Name = "Tag",
				Size = UDim2.fromOffset(TextFit.width("00:00", 24) / TextFit.WIDE + 22, 33),
				BackgroundColor3 = label.ink,
				BackgroundTransparency = 0,
				TextColor3 = Theme.label,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 5,
				Parent = print,
			})
		end
	end

	local function told(): string
		local me = State.me
		local waiting = 0
		for index in PlayGifts.list do
			waiting += if PlayGifts.ready(me, index) then 1 else 0
		end
		local index = PlayGifts.next(me)
		return if waiting > 0
			then "Your gift is ready! Take it."
			elseif index then `Keep playing! Next gift in {Format.time(GiftClock.left(index))}.`
			else "You have them all! New gifts come tomorrow."
	end
	local painted = ""
	local function paint()
		-- the seconds move all the time, the labels only when one can be opened
		local parts = { tostring(State.me.shop.tier), tostring(State.me.playGifts.day) }
		for index in PlayGifts.list do
			table.insert(
				parts,
				if PlayGifts.claimed(State.me, index)
					then "o"
					elseif PlayGifts.ready(State.me, index) then "r"
					else "w"
			)
		end
		local now = table.concat(parts, " ")
		if now ~= painted then
			painted, countdown = now, nil
			Ui.clear(holder)
			for index in PlayGifts.list do
				card(index)
			end
		end
	end
	ctx.observe("me.playGifts", paint)
	ctx.observe("me.shop", paint)
	ctx.tick(function()
		timer.Text = told()
		local index = PlayGifts.next(State.me)
		if countdown and index then
			countdown.Text = Format.time(GiftClock.left(index))
		end
	end)
end

return {
	title = "Play Gifts",
	style = "matchbox",
	icon = "gift",
	width = 1060,
	height = 680,
	build = build,
} :: Window.Screen
