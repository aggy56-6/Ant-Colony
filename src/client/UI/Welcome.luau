--!strict
-- Greets every returning player: what the colony earned, dug and learned while they were away, what goes on from here,
-- and a way to have more next time.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Daily = require(Shared.Config.Daily)
local Materials = require(Shared.Config.Materials)
local Research = require(Shared.Config.Research)
local Economy = require(Shared.Logic.Economy)
local Net = require(Shared.Net)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Trove = require(Shared.Util.Trove)
local Actions = require(script.Parent.Actions)
local Art = require(script.Parent.Art)
local Chamber = require(script.Parent.Tree.Chamber)
local Facts = require(script.Parent.Facts)
local Icons = require(script.Parent.Icons)
local Loot = require(script.Parent.Loot)
local Market = require(script.Parent.Market)
local Motion = require(script.Parent.Motion)
local Popups = require(script.Parent.Popups)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Summary = Types.Away
export type Note = { icon: string, text: string }

local TILE, TALL = 124, 114
local GAP = 10
local NOTE = 31 -- height of one line of news
local Welcome = {}

---------------------------------------------------------------- what to say

-- What is being dug or learned right now, whatever is ready first.
local function busy(): Note?
	local me, now = State.me, Clock.now()
	local first, note = math.huge, nil :: Note?
	for _, uid in me.digQueue do
		local b = me.buildings[uid]
		if b and b.doneAt and b.doneAt < first then
			first = b.doneAt
			note = {
				icon = "shovel",
				text = `Your diggers are busy with the {Buildings.get(b.id).name}: ready in {Format.time(
					first - now
				)}`,
			}
		end
	end
	for id, doneAt in me.research.active do
		if doneAt < first and Research.byId[id] then
			first = doneAt
			note = {
				icon = "research",
				text = `Your ants are learning {Research.byId[id].name}: {Format.time(first - now)} to go`,
			}
		end
	end
	return note
end

-- Why there wasn't more, and what helps; information, so it names what is free first.
local function advice(summary: Summary): Note?
	local me = State.me
	local foragers, granary = false, false
	for _, b in me.buildings do
		local def = Buildings.byId[b.id]
		foragers = foragers or (def ~= nil and b.built and Buildings.isForager(def))
		granary = granary or (def ~= nil and b.built and def.tag == "storage")
	end
	if not foragers then
		return { icon = "gift", text = "Foragers keep working while you are away. Build one!" }
	elseif summary.limit then
		-- the instinct and the pass share a name
		local longer = if not me.research.done.offline_1
			then " Longer with the Night Shift instinct!"
			elseif not me.research.done.offline_2 then ` Longer with {Research.byId.offline_2.name}!`
			elseif not me.passes.night_shift then " The Night Shift pass doubles it!"
			else ""
		return {
			icon = "night",
			text = `Your Auto passes go on for {summary.limit // 360 / 10} hours.{longer}`,
		}
	elseif summary.full and not granary then
		return { icon = "stash", text = "No room was left. A Granary next to your foragers makes more!" }
	elseif summary.full and not me.passes.night_shift then
		return { icon = "stash", text = "No room was left. The Night Shift pass gives you twice as much!" }
	elseif summary.full then
		return { icon = "stash", text = "No room was left. Sell your goods before you leave!" }
	elseif me.derived.employed < me.derived.jobs then
		return {
			icon = "worker",
			text = `You need {me.derived.jobs - me.derived.employed} more workers. Build a chamber for more goods!`,
		}
	end
	return nil
end

-- What the calendar holds today or, once that is claimed, tomorrow; and the next special day when it is another one.
local function calendar(): Note
	local me, now = State.me, Clock.now()
	local ready, star, days = Daily.ready(me, now), Daily.nextStar(me, now)
	local day = Daily.days[star]
	local have, most = Daily.set(day, me)
	local full = Daily.instead(day, me)
	local when = if days == 0
		then "Today's daily reward"
		elseif days == 1 then "Tomorrow"
		else `In {days} days`
	local what = if full
		then `+{full} Amber! You have all {most} of the {Buildings.get(day.building :: string).name}`
		else `{Loot.dayName(star)}, number {have + 1} of {most}!`
	return {
		icon = "calendar",
		text = `{if ready and days > 0 then "A daily reward is waiting. " else ""}{when}: {what}`,
	}
end

-- The lines under the prizes, most important first.
function Welcome.notes(summary: Summary, nothing: boolean): { Note }
	local notes: { Note } = {}
	local starting = summary.starting or 0
	if starting > 0 then
		table.insert(notes, {
			icon = "shovel",
			text = if starting == 1
				then "1 more building was waiting and starts digging now"
				else `{starting} more buildings were waiting and start digging now`,
		})
	end
	local gift = summary.gift
	if gift then
		table.insert(notes, 1, {
			icon = "gift",
			text = "New: foragers need more workers! Here are homes for them. Build them from your Stash!",
		})
	end
	local tip = advice(summary)
	if tip then
		table.insert(notes, tip)
	end
	local work = busy()
	if work and (nothing or #notes == 0) then
		table.insert(notes, if nothing then 1 else #notes + 1, work)
	end
	while #notes > 2 do
		table.remove(notes)
	end
	table.insert(notes, calendar())
	return notes
end

local function count(n: number, one: string, many: string): string
	return if n == 1 then one else `{n} {many}`
end

---------------------------------------------------------------- the window

function Welcome.open(layer: Instance, summary: Summary, onClosed: (() -> ())?): () -> ()
	local me = State.me
	local tiles: { Frame } = {}
	local function tile(picture: GuiObject, text: string, color: Art.Inks)
		table.insert(tiles, Art.stub(picture, text, color, TILE, TALL, { LayoutOrder = #tiles + 1 }))
	end
	local function found(def: Types.BuildingDef, text: string)
		local cell = Loot.building(def)
		cell.text = text
		table.insert(tiles, Loot.tile(cell, TILE, TALL, { LayoutOrder = #tiles + 1 }))
	end
	local function icon(name: string, text: string, tone: string)
		tile(Icons.view(name, nil, 0.08), text, Theme.tones[tone].face)
	end

	-- the rarest first: on a phone the end of the row is out of sight
	if (summary.amber or 0) > 0 then
		icon("amber", `+{summary.amber}`, "honey")
	end
	if (summary.quests or 0) > 0 then
		icon("quests", `+{summary.quests} Amber`, "honey")
	end
	local sold = summary.sugar or 0
	if sold > 0 then
		icon("sugar", "+" .. Format.short(sold), "dew")
	end
	local worth = 0
	local goods = summary.goods
	for _, id in Economy.dearest(goods) do
		if goods[id] >= 1 and Materials.byId[id] then
			worth += Economy.saleValue(
				id,
				goods[id],
				State.world.market.prices[id] or 1,
				me.derived.incomeMult
			)
			tile(Icons.view("m:" .. id, nil, 0.08), "+" .. Format.short(goods[id]), Materials.byId[id].color)
		end
	end
	local gift = summary.gift
	if gift then
		local def = Buildings.get(gift.id)
		found(def, `Gift: {gift.count}x {def.name}`)
	end
	local built = 0
	for _, def in Buildings.list do
		local n = if summary.built then summary.built[def.id] or 0 else 0
		if n > 0 then
			built += n
			found(def, if n > 1 then `{n}x {def.name}` else def.name)
		end
	end
	local learned: { string } = {}
	for _, id in summary.research or {} :: { string } do
		local def = Research.byId[id]
		if def then
			table.insert(learned, def.name)
			tile(Chamber.picture(def, TALL, {}), def.name, Theme.tones.plum.face)
		end
	end
	-- One big line says the best of it, the rest is in the tiles.
	local amber = (summary.amber or 0) + (summary.quests or 0)
	local big, small = "All is well!", "Nothing new, but your ants are happy to see you"
	local sugar = sold + worth
	if sugar > 0 then
		big = "+" .. Format.short(sugar)
		small = if worth == 0
			then "Sugar, sold for you"
			elseif sold == 0 then "Sugar worth of goods"
			else "Sugar, with the goods still to sell"
	elseif built > 0 then
		big = count(built, "New building!", "new buildings!")
		small = if built == 1 then "Dug while you were away" else "All dug while you were away"
	elseif #learned > 0 then
		big = count(#learned, "New skill!", "new skills!")
		small = "Learned while you were away"
	elseif amber > 0 then
		big, small = `+{amber} Amber`, "Found while you were away"
	end
	local nothing = #tiles == 0
	local notes = Welcome.notes(summary, nothing)

	local width = if View.upright then 600 else 740
	local perRow = (width - 48 + GAP) // (TILE + GAP)
	local rows = if nothing
		then 0
		else math.clamp(
			math.ceil(#tiles / perRow),
			1,
			if View.compact and not View.upright then 1 else 2
		)
	local prizeAt = 34
	local gridAt = prizeAt + 106
	local gridTall = if rows == 0 then 0 else rows * (TALL + GAP) + 2
	local notesAt = gridAt + gridTall + (if rows > 0 then 6 else 0)
	local tall = notesAt + #notes * (NOTE + 6)

	local trove = Trove.new()
	-- Closing it takes the goods as well: left in the foragers they were missing from what the card had promised.
	local claimed = next(goods) == nil
	local function closed()
		if not claimed then
			claimed = true
			task.spawn(function()
				if Net.request("ClaimAway") then
					Bridge.sound:Fire("collect")
				end
			end)
		end
		if onClosed then
			onClosed()
		end
	end
	local body, footer, close, ink = Popups.dialog(layer, "Welcome back!", "gift", tall, closed, {
		width = width,
		at = Vector2.new(0.5, 0.22),
		spin = 0.012,
	})
	local name = (Players.LocalPlayer :: Player).DisplayName
	Ui.fit(
		if summary.seconds < 60
			then `Good to see you again, {name}`
			else `{name}, you were away for {Format.time(summary.seconds)}`,
		23,
		{
			Size = UDim2.new(1, 0, 0, 28),
			TextColor3 = ink,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = body,
		}
	)
	local prize = Ui.frame({
		Position = UDim2.fromOffset(0, prizeAt),
		Size = UDim2.new(1, 0, 0, 104),
		Parent = body,
	})
	local total = Ui.fit(big, if sugar > 0 then 74 else 58, {
		TextColor3 = ink,
		Position = UDim2.fromOffset(20, 0),
		Size = UDim2.new(1, -40, 0, 76),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
		Parent = prize,
	})
	if sugar > 0 then
		Motion.roll(total, 0, sugar, 1.6, function(n)
			total.Text = "+" .. Format.short(math.floor(n))
		end)
	end
	Ui.fit(small, 23, {
		TextColor3 = ink,
		Position = UDim2.fromOffset(0, 76),
		Size = UDim2.new(1, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
		Parent = prize,
	})

	if rows > 0 then
		local grid = Ui.scroll({
			Position = UDim2.fromOffset(0, gridAt),
			Size = UDim2.new(1, 0, 0, gridTall),
			Parent = body,
		})
		Ui.apply(Ui.grid(UDim2.fromOffset(TILE, TALL), GAP) :: any, {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Parent = grid,
		})
		Ui.pad(4).Parent = grid
		for _, item in tiles do
			item.Parent = grid
		end
		Motion.cascade(grid)
	end
	for i, note in notes do
		local y = notesAt + (i - 1) * (NOTE + 6)
		Icons.at(note.icon, 30, { Position = UDim2.fromOffset(4, y), Parent = body })
		Ui.fit(note.text, 21, {
			Name = "Note",
			Position = UDim2.fromOffset(42, y + 2),
			Size = UDim2.new(1, -46, 0, NOTE - 4),
			TextColor3 = Theme.ink,
			Parent = body,
		})
	end

	local main: Ui.Button
	local function button(order: number, text: string, tone: string, long: number, run: (Ui.Button) -> ())
		main = Ui.button(text, tone, {
			Name = if tone == "print" then "Glint" else "Button",
			LayoutOrder = order,
			Size = UDim2.fromOffset(long, View.touch),
			Parent = footer,
		}, run)
	end
	local function leave(after: (() -> ())?): () -> ()
		return function()
			close()
			if after then
				after()
			end
		end
	end
	-- Everything is in the player's hands: where to go with it.
	local function goOn(carries: boolean)
		for _, child in footer:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local present = Daily.ready(me, Clock.now())
		-- three beside each other are too wide for an upright phone's card
		local tight = present and carries and width < 760
		if carries or present then
			button(1, "Later", "paper", if tight then 112 else 160, leave())
		end
		if present then
			local star, days = Daily.nextStar(me, Clock.now())
			button(
				2,
				if days == 0 then `Get {(Loot.dayName(star):gsub("^%+", ""))}!` else "Daily reward",
				"Legendary",
				if tight then 204 else 250,
				leave(function()
					Bridge.open:Fire("daily")
				end)
			)
		end
		if carries then
			button(
				3,
				"Go and sell!",
				"print",
				if tight then 204 else 230,
				leave(function()
					Market.go("sell", "sell")
				end)
			)
		elseif not present then
			button(3, "Great!", "print", 250, leave())
		end
		Popups.selectOnGamepad(main)
	end
	if next(goods) then
		button(1, "Claim!", "print", 300, function(self)
			Actions.send(self, function()
				claimed = true
				Bridge.sound:Fire("collect")
				if (tonumber(me.settings.tutorial) or 0) < Facts.TUTORIAL_DONE then
					close() -- the tutorial says what to do with them
				elseif footer.Parent then
					goOn(true)
				end
			end, "ClaimAway")
		end)
	else
		goOn(next(me.materials) ~= nil)
	end
	-- Someone with a controller may not have touched it yet, so also select when they first do.
	Popups.selectOnGamepad(main)
	trove:add(UserInputService.LastInputTypeChanged:Connect(function()
		Popups.selectOnGamepad(main)
	end))
	trove:add(body.Destroying:Connect(function() -- closed, or its whole layer went: a turned phone
		trove:clean()
	end))
	Bridge.sound:Fire("reward")
	return close
end
return Welcome
