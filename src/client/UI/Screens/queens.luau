--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Game = require(Shared.Config.Game)
local Eggs = require(Shared.Config.Eggs)
local Prestige = require(Shared.Config.Prestige)
local Queens = require(Shared.Config.Queens)
local Research = require(Shared.Config.Research)
local Rarity = require(Shared.Config.Rarity)
local Court = require(Shared.Logic.Court)
local Types = require(Shared.Types)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local EggView = require(UI.EggView)
local Guide = require(UI.Guide)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local QueenView = require(UI.QueenView)
local Reveal = require(UI.Reveal)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

-- Small chances need more digits: 0.02% must not read as 0%.
local function chanceText(chance: number): string
	local p = chance * 100
	return if p == 0
		then "0%"
		else string.format(if p >= 1 then "%.1f%%" elseif p >= 0.1 then "%.2f%%" else "%.3f%%", p)
end

local function hasCourt(): boolean
	for _, b in State.me.buildings do
		if b.id == "queens_court" and b.built then
			return true
		end
	end
	return false
end

local PARADE = 7 -- seconds each guest has on the stand
local FAVOUR = 137 -- height of the card that shows it
local PORTRAIT = 86 -- where the name begins beside a queen in the list
local function court(ctx: Window.Context)
	local oddsWidth = math.min(470, ctx.width * 0.42)
	local art = math.min(430, ctx.height - View.touch - 150)
	local stageWidth = ctx.width - oddsWidth - 14
	local stage = Art.banner({
		width = stageWidth,
		height = ctx.height - 4,
		tone = "plum",
		place = "court",
		lightAt = Vector2.new(0.5, 0.48),
		flow = "gold",
	})
	stage.Position = UDim2.fromOffset(2, 2)
	stage.Parent = ctx.body
	Motion.twinkle(stage, 6)
	Ui.fit("Invite a queen. She stays with you for ever!", 25, {
		Position = UDim2.fromOffset(16, 16),
		Size = UDim2.new(1, -32, 0, 30),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
		Parent = stage,
	}, 3)
	Art.stand(Theme.tones.honey.face, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, 72 + art),
		Size = UDim2.fromOffset(art * 0.8, 54),
		ZIndex = 2,
		Parent = stage,
	})
	-- On the stand: whoever wears the crown, or whom the player picks from the list. Until then the guests take turns.
	local plate = Ui.fit("", 24, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, 72 + art - 14),
		Size = UDim2.fromOffset(math.max(art * 0.72, 290), 30),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
		Parent = stage,
	}, 3)
	local wide, tall = math.min(stageWidth - 12, art * 1.7), art * 1.02
	local guest: QueenView.View? = nil
	local shown = ""
	local picked = false
	local function present(id: string)
		if shown == id then
			if guest then
				guest.act("own")
			end
			return
		end
		shown = id
		if guest then
			guest.root:Destroy()
		end
		local queen = Queens.byId[id]
		plate.Text = `{queen.name}, {queen.title}`
		plate.TextColor3 = Ui.shade(Cards.tint(queen.rarity), 0.55)
		guest = QueenView.new(id, {
			Name = "Guest",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 0, 72 + art - 34),
			Size = UDim2.fromOffset(wide, tall),
			ZIndex = 3,
			Parent = stage,
		}, wide / tall, "enter")
	end
	local crowned = State.me.queens.equipped[1]
	local turn = #Queens.list
	present(crowned or Queens.list[turn].id)
	picked = crowned ~= nil
	local since = 0
	ctx.tick(function()
		since += 1
		if since >= PARADE * 4 and not picked and not Motion.still() then
			since = 0
			turn = (turn - 2) % #Queens.list + 1 -- from the rarest down
			present(Queens.list[turn].id)
		end
	end)
	local poke = Instance.new("TextButton")
	poke.Name = "Poke"
	poke.Text = ""
	poke.BackgroundTransparency = 1
	poke.Selectable = false
	poke.Position, poke.Size, poke.ZIndex = UDim2.fromOffset(0, 50), UDim2.new(1, 0, 0, art - 30), 4
	poke.Activated:Connect(function()
		if guest then
			guest.act("own")
		end
	end)
	poke.Parent = stage
	local footer = View.touch + 14
	local note = Ui.fit("", 21, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -footer - 14),
		Size = UDim2.new(1, -32, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
		Parent = stage,
	}, 3)
	local roll = Ui.button("", "honey", {
		Name = "Glint",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(320, View.touch + 8),
		TextSize = 32,
		ZIndex = 5,
		Parent = stage,
	}, function(button)
		Actions.send(button, nil, "RollQueen") -- the reveal is started by the server's queenRoll effect
	end, Icons.at("amber", 42))
	Guide.mark("invite", roll.root)
	-- Someone who came again waits here until she is answered, also after a lost connection.
	local answers = Ui.frame({
		Name = "Answers",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.new(1, -24, 0, View.touch + 8),
		Visible = false,
		ZIndex = 5,
		Parent = stage,
	}, { Ui.list("x", 12, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	local function answer(order: number, tone: string, keep: boolean, icon: GuiObject?): Ui.Button
		return Ui.button("", tone, {
			LayoutOrder = order,
			Size = UDim2.new(0.5, -6, 1, 0),
			TextSize = 26,
			Parent = answers,
		}, function(button)
			Actions.send(button, function()
				Bridge.sound:Fire("reward")
			end, "AnswerQueen", keep)
		end, icon)
	end
	local keep, refund = answer(1, "leaf", true), answer(2, "honey", false, Icons.at("amber", 32))

	-- How long until each rarity is certain
	local BAR, GAP = 26, 6
	local favour = Ui.card({
		Name = "Favour",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(oddsWidth, FAVOUR),
		Parent = ctx.body,
	}, {
		Ui.fit("Lucky visits: she comes for sure!", 22, {
			Position = UDim2.fromOffset(16, 7),
			Size = UDim2.new(1, -32, 0, 27),
		}) :: any,
	})
	local bars: { Ui.Bar } = {}
	local barWidth = (oddsWidth - 28 - GAP) / 2
	for i, step in Queens.favour do
		bars[i] = Ui.bar(Cards.tint(step.rarity), {
			Position = UDim2.fromOffset(14 + (i - 1) % 2 * (barWidth + GAP), 37 + (i - 1) // 2 * (BAR + GAP)),
			Size = UDim2.fromOffset(barWidth, BAR),
			Parent = favour,
		}, 20)
	end

	local odds = Ui.card({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, FAVOUR + 10),
		Size = UDim2.new(0, oddsWidth, 1, -FAVOUR - 10),
		Parent = ctx.body,
	}, {
		Ui.fit("Chances for the next guest", 24, {
			Position = UDim2.fromOffset(16, 8),
			Size = UDim2.new(1, -32, 0, 30),
		}) :: any,
	})
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(10, 42),
		Size = UDim2.new(1, -16, 1, -52),
		Parent = odds,
	}, { Ui.list("y", 6), Ui.pad(2, 4, 6, 2) })
	local tall = if View.compact then 66 else 46 -- her boosts: up to three lines on a phone
	local row = 34 + tall
	local chances: { [string]: TextLabel } = {}
	local names: { [string]: TextLabel } = {}
	local words: { [string]: TextLabel } = {}
	for i, queen in Queens.list do
		local color = Cards.tint(queen.rarity)
		local chance = Ui.fit("", 21, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 6),
			Size = UDim2.fromOffset(92, 24),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		local name = Ui.fit(
			"",
			21,
			{ Position = UDim2.fromOffset(PORTRAIT, 6), Size = UDim2.new(1, -PORTRAIT - 108, 0, 23) }
		)
		local boosts = Ui.fit("", 20, {
			FontFace = Theme.body,
			TextColor3 = Theme.text,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(PORTRAIT, 31),
			Size = UDim2.new(1, -PORTRAIT - 12, 0, tall),
		})
		local _, body = Ui.pressable({
			Name = queen.id,
			LayoutOrder = i,
			Size = UDim2.new(1, -4, 0, row),
			Parent = listing,
		}, function()
			picked = true
			present(queen.id)
		end)
		Ui.frame({
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.white,
			Parent = body,
		}, {
			Ui.corner(10),
			Ui.stroke(2.5),
			Ui.gradient(color:Lerp(Theme.paper, 0.35), color:Lerp(Theme.paperDim, 0.72)),
			Ui.frame({
				Position = UDim2.fromOffset(3, 3),
				Size = UDim2.new(0, 8, 1, -6),
				BackgroundColor3 = Ui.shade(color, 0.2),
			}, { Ui.corner(4) }),
			Icons.queen(queen.id, {
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(0, PORTRAIT - 14, 1, 0),
				ZIndex = 2,
			}, nil, (PORTRAIT - 14) / row),
			name,
			boosts,
			chance,
		})
		chances[queen.id] = chance
		names[queen.id] = name
		words[queen.id] = boosts
	end
	local waiting: { id: string, refund: number }? = nil -- the guest to answer, once her reveal is over
	local function paint()
		local me = State.me
		local queens = me.queens
		local next = Court.chances(queens.rolls, me.derived.queenLuck, queens.owned)
		for _, queen in Queens.list do
			local level = queens.owned[queen.id]
			chances[queen.id].Text = chanceText(next[queen.id])
			names[queen.id].Text = queen.name .. (if level then `, level {level}` else "")
			words[queen.id].Text = Court.words(queen, level or 1)
		end
		for i, step in Queens.favour do
			local left = Court.left(queens.rolls, step.every)
			bars[i].set(
				(step.every - left + 1) / step.every,
				if left == 1 then `{step.rarity} now!` else `{step.rarity} in {left}`
			)
		end
		local ready = hasCourt()
		waiting = if queens.pending then waiting else nil
		local guest = waiting
		roll.root.Visible, answers.Visible = guest == nil, guest ~= nil
		roll.setEnabled(ready and queens.pending == nil)
		roll.setText(if not queens.freeRollUsed then "First one free!" else `Invite: {Game.QUEEN_ROLL_COST}`)
		if guest then
			keep.setText(`Keep: level {(queens.owned[guest.id] or 0) + 1}`)
			refund.setText(`Refund {guest.refund}`)
			note.Text = `{Queens.byId[guest.id].name} came again! Keep her or take Amber?`
			picked = true
			if shown ~= guest.id then
				present(guest.id)
			end
			return
		end
		local sure = Court.sure(queens.rolls)
		local first = Queens.favour[1]
		note.Text = if not ready
			then if me.research.done.royal_court
				then "Build your Queen's Court to invite queens"
				else `Learn {Research.byId.royal_court.name} in Skills. You get a home for queens, free!`
			elseif sure == "Titan" then "The next guest is a Titan for sure!"
			elseif sure then `The next guest is {sure} or better for sure!`
			else `{first.rarity} or better within {Court.left(queens.rolls, first.every)} invites`
	end
	ctx.tick(function()
		if waiting ~= State.me.queens.pending and not Reveal.busy() then
			waiting = State.me.queens.pending
			paint()
		end
	end)
	ctx.observe("me.queens", paint)
	ctx.observe("me.buildings", paint)
	ctx.observe("me.derived.queenLuck", paint)
end

local SELL = 128 -- width of that button
local ASK_FROM = 4 -- rarities from Epic on are never sold without a question
local function collection(ctx: Window.Context)
	local head = Ui.fit("", 25, { Size = UDim2.new(1, 0, 0, 32), Parent = ctx.body })
	local lines = if View.compact then 66 else 44 -- her boosts: up to three lines on a phone
	local TALL = 224 + lines + View.touch - 54
	local columns = math.max(2, math.floor((ctx.width + 12) / 262))
	local cell = math.floor((ctx.width - 26 - 12 * (columns - 1)) / columns)
	local grid = Ui.scroll({
		Position = UDim2.fromOffset(0, 40),
		Size = UDim2.new(1, 0, 1, -40),
		Parent = ctx.body,
	}, { Ui.grid(UDim2.fromOffset(cell, TALL), 12), Ui.pad(4, 4, 10, 4) })
	type Card = {
		queen: Types.QueenDef,
		button: Ui.Button,
		words: TextLabel,
		level: (number) -> (),
		show: (boolean) -> (),
		here: (boolean) -> (),
	}
	local cards: { Card } = {}
	for i, queen in Queens.list do
		local owned = State.me.queens.owned[queen.id]
		local color = Cards.tint(queen.rarity)
		local dots, level = QueenView.dots(13, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -16, 0, 14),
			ZIndex = 3,
		})
		local well = Ui.frame({
			Position = UDim2.fromOffset(8, 8),
			Size = UDim2.new(1, -16, 0, 114),
			BackgroundColor3 = Theme.white,
		}, {
			Ui.corner(13),
			Ui.stroke(3, Ui.shade(color, -0.7)),
			Ui.gradient(Ui.shade(color, 0.1), Ui.shade(color, -0.45)),
		})
		Art.dress(well, Ui.shade(color, 0.3), cell - 16, 114, {
			corner = 13,
			light = if owned then Vector2.new(0.5, 0.55) else nil,
		})
		local back = Ui.gradient(color, color)
		local words = Ui.fit("", 20, {
			FontFace = Theme.body,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = Theme.text,
			Position = UDim2.fromOffset(10, 153),
			Size = UDim2.new(1, -20, 0, lines),
		})
		local pane = Ui.frame({ Size = UDim2.new(1, 0, 0, 122) })
		-- a crowned queen is alive, the others are pictures
		local place = {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.54),
			Size = UDim2.new(1, -24, 0, 112),
			ZIndex = 2,
			Parent = pane,
		}
		local aspect = (cell - 24) / 112
		local still: Frame?, alive: QueenView.View? = nil, nil
		local ready = false
		local function show(crowned: boolean)
			if crowned and not alive then
				if still then
					still:Destroy()
					still = nil
				end
				alive = QueenView.new(queen.id, place, aspect, if ready then "crowned" else nil)
			elseif not crowned and not still then
				if alive then
					alive.root:Destroy()
					alive = nil
				end
				still = Icons.queen(queen.id, place, not State.me.queens.met[queen.id], aspect)
			end
			ready = true
		end
		local root = Ui.frame({
			BackgroundColor3 = Theme.white,
			Parent = grid,
		}, {
			Ui.corner(18),
			Ui.stroke(4),
			back,
			well,
			pane,
			Ui.fit(`{queen.name}, {queen.title}`, 22, {
				Position = UDim2.fromOffset(10, 127),
				Size = UDim2.new(1, -20, 0, 25),
			}, 2.5),
			words,
		})
		Ui.pill(queen.rarity, 20, Ui.shade(color, -0.35), {
			Position = UDim2.fromOffset(7, 7),
			ZIndex = 3,
			Parent = pane,
		})
		dots.Parent = pane
		Art.dress(root, color, cell, TALL, { corner = 18, sign = "•", rim = if owned then 0.4 else 0.8 })
		if owned and queen.rarity ~= "Common" then
			Motion.drift(root, 18, 6, 0.18)
		end
		local button = Ui.button("", "leaf", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 9, 1, -9),
			Size = UDim2.new(1, -18, 0, View.touch),
			TextSize = 25,
			Parent = root,
		}, function(self)
			Actions.send(self, function()
				Bridge.sound:Fire("reward")
			end, "EquipQueen", queen.id, table.find(State.me.queens.equipped, queen.id) == nil)
		end)
		Guide.mark("crown:" .. queen.id, button.root)
		local price = Queens.sell[queen.rarity]
		local sell = Ui.button(`Sell {price}`, "bark", {
			Name = "Sell",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -9, 1, -9),
			Size = UDim2.fromOffset(SELL, View.touch),
			TextSize = 20,
			Parent = root,
		}, function(self)
			local queens = State.me.queens
			local copies = queens.owned[queen.id] or 0
			local function sold()
				Actions.send(self, function()
					Bridge.sound:Fire("reward")
				end, "SellQueen", queen.id)
			end
			if copies > 1 and (table.find(Rarity.order, queen.rarity) or 1) < ASK_FROM then
				sold()
				return
			end
			Bridge.ask:Fire({
				title = `Sell {queen.name}?`,
				icon = "queens",
				text = if copies > 1
					then `One copy goes for {price} Amber. She drops to level {copies - 1}.`
					elseif
						table.find(queens.equipped, queen.id)
					then `She gives up her crown and leaves for {price} Amber.`
					else `She leaves your court for {price} Amber.`,
				yes = "Sell",
				tone = "berry",
				onYes = sold,
			})
		end, Icons.at("amber", 24))
		local function here(at: boolean)
			root.LayoutOrder = if at then i - 100 else i
			back.Color = ColorSequence.new(
				if at then Ui.shade(color, 0.05) else color:Lerp(Theme.paper, 0.6),
				if at then Ui.shade(color, -0.6) else Theme.paperDim
			)
			button.root.Size = UDim2.new(1, if at then -SELL - 24 else -18, 0, View.touch)
			sell.root.Visible, dots.Visible = at, at
		end
		table.insert(cards, {
			queen = queen,
			button = button,
			words = words,
			level = level,
			show = show,
			here = here,
		})
	end
	ctx.observe("me.queens", function()
		local me = State.me
		head.Text =
			`{#me.queens.equipped} of {me.derived.queenSlots} crowns given. A queen with a crown helps your colony!`
		for _, card in cards do
			local owned = me.queens.owned[card.queen.id]
			local crowned = table.find(me.queens.equipped, card.queen.id) ~= nil
			card.show(crowned)
			card.here(owned ~= nil)
			card.level(owned or 0)
			card.words.Text = Court.words(card.queen, owned or 1)
			card.button.setEnabled(owned ~= nil)
			card.button.setText(
				if crowned
					then "Uncrown"
					elseif owned then "Crown"
					elseif me.queens.met[card.queen.id] then "Not here now"
					else "Not met yet"
			)
			card.button.setTone(if crowned then "berry" else "honey")
		end
	end)
end

local TONES: { [string]: string } = { silver = "plum", golden = "honey", diamond = "dew" }
local function waitingEggs(): number
	local n = 0
	for _, count in State.me.eggs do
		n += count
	end
	return n
end

-- Eggs from prestige. Always shown, so that everybody sees what there is to earn.
local function eggs(ctx: Window.Context)
	local note = Ui.fit("", 24, {
		Size = UDim2.new(1, 0, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = ctx.body,
	}, 3)
	local wide = math.floor((ctx.width - 24) / #Eggs.order)
	local tall = ctx.height - 42
	local paints: { () -> () } = {}
	for i, kind in Eggs.order do
		local egg = Eggs.byId[kind]
		local card = Art.banner({
			width = wide,
			height = tall,
			tone = TONES[kind],
			lightAt = Vector2.new(0.5, 0.3),
			flow = if kind == "diamond" then "rainbow" else nil,
		})
		card.Name = kind
		card.Position = UDim2.fromOffset((i - 1) * (wide + 12), 40)
		card.Parent = ctx.body
		local odds = if View.compact then 84 else 78
		local foot = View.touch + 14
		local picture = tall - foot - odds - 72
		local place = {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 8),
			Size = UDim2.fromOffset(math.min(wide - 20, picture), picture),
			ZIndex = 3,
			Parent = card,
		}
		local alive: Frame? = nil
		local count = Ui.fit("", 34, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 8),
			Size = UDim2.fromOffset(70, 40),
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 5,
			Parent = card,
		}, 4)
		local function line(text: string, size: number, y: number, room: number, color: Color3): TextLabel
			return Ui.fit(text, size, {
				Position = UDim2.fromOffset(10, y),
				Size = UDim2.new(1, -20, 0, room),
				TextColor3 = color,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 4,
				Parent = card,
			}, 3)
		end
		line(egg.name, 27, picture + 8, 32, Theme.white)
		line(`{egg.least} or better!`, 24, picture + 40, 28, Theme.tones.honey.light)
		local chances = line("", 19, picture + 70, odds, Theme.white)
		local hatch = Ui.button("", "leaf", {
			Name = "Hatch",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.new(1, -24, 0, View.touch),
			TextSize = 28,
			ZIndex = 5,
			Parent = card,
		}, function(button)
			Actions.send(button, nil, "HatchEgg", kind) -- the server's queenRoll effect shows her
		end)
		local from: { string } = {}
		for level, reward in Prestige.ROADMAP do
			if reward.eggs and reward.eggs[kind] then
				table.insert(from, tostring(level))
			end
		end
		local shown: boolean? = nil
		table.insert(paints, function()
			local have = State.me.eggs[kind] or 0
			count.Text = if have > 0 then `x{have}` else ""
			if shown ~= (have > 0) then
				shown = have > 0
				if alive then
					alive:Destroy()
				end
				alive = if have > 0 then EggView.new(kind, place).root else EggView.picture(kind, place)
			end
			local each: { [string]: number } = {}
			for id, chance in Court.eggChances(egg.least, State.me.derived.queenLuck) do
				local rarity = Queens.byId[id].rarity
				each[rarity] = (each[rarity] or 0) + chance
			end
			local words: { string } = {}
			for _, rarity in Rarity.order do
				if (each[rarity] or 0) > 0 then
					table.insert(words, `{rarity} {chanceText(each[rarity])}`)
				end
			end
			chances.Text = table.concat(words, ", ")
			hatch.setEnabled(have > 0 and hasCourt())
			hatch.setText(if have > 0 then "Hatch!" else `From Prestige {table.concat(from, " and ")}`)
		end)
	end
	local function paint()
		local waiting = waitingEggs()
		note.Text = if waiting > 0 and not hasCourt()
			then "Your egg needs a home. Build your Queen's Court to hatch it!"
			elseif waiting > 0 then "Tap Hatch and see who is inside!"
			else "Every egg has a queen inside. Prestige to earn them!"
		for _, one in paints do
			one()
		end
	end
	ctx.observe("me.eggs", paint)
	ctx.observe("me.buildings", paint)
	ctx.observe("me.derived.queenLuck", paint)
end

return {
	title = "Queen's Court",
	icon = "queens",
	width = 1240,
	tabs = {
		{ id = "court", label = "Invite", icon = "gift", tone = "honey", sign = "*" },
		{ id = "queens", label = "My Queens", icon = "queens", tone = "plum", sign = "+" },
		{ id = "eggs", label = "Eggs", icon = "egg", tone = "dew", sign = "0", mark = waitingEggs },
	},
	build = function(ctx: Window.Context)
		if ctx.tab == "queens" then
			collection(ctx)
		elseif ctx.tab == "eggs" then
			eggs(ctx)
		else
			court(ctx)
		end
	end,
} :: Window.Screen
