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
	if p == 0 then
		return "0%"
	end
	local text = string.format(if p >= 1 then "%.1f" elseif p >= 0.1 then "%.2f" else "%.3f", p)
	return (text:gsub("%.?0+$", "")) .. "%"
end

local function hasCourt(): boolean
	for _, b in State.me.buildings do
		if b.id == "queens_court" and b.built then
			return true
		end
	end
	return false
end

local PARADE = 7 -- seconds each guest has on the label
local EDGE = 18 -- of a big label, to what is printed on it
local GAP = 8
-- Who stands for each rarity on its small label
local FACES = {
	Common = "nettle",
	Uncommon = "fern",
	Rare = "marigold",
	Epic = "umbra",
	Legendary = "thorn",
	Mythic = "aurora",
	Secret = "tempest",
	Divine = "solstice",
	Titan = "primordia",
} :: { [string]: string }

-- The chances: a small label for each rarity, and behind each of them its queens. Every chance the server draws from can
-- be read here. Returns what writes them down again.
local function chances(
	ctx: Window.Context,
	width: number,
	top: number,
	height: number,
	choose: (string) -> ()
): () -> ()
	local LUCK = if View.compact then 42 else 38
	Cards.luck(ctx, "queen", LUCK, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -2, 0, top),
		Size = UDim2.fromOffset(width, LUCK),
		Parent = ctx.body,
	})
	height -= LUCK + GAP
	local board = Ui.frame({
		Name = "Ground", -- keeps the labels from tilting: turned pictures would not be cut at their edge
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -2, 0, top + LUCK + GAP),
		Size = UDim2.fromOffset(width, height),
		Parent = ctx.body,
	})
	local paints: { ({ [string]: number }) -> () } = {}
	local function paint()
		local queens = State.me.queens
		local next = Court.chances(queens.rolls, State.me.derived.queenLuck, queens.owned)
		for _, one in paints do
			one(next)
		end
	end
	local function sure(rarity: string): number?
		for _, step in Queens.favour do
			if step.rarity == rarity then
				return Court.left(State.me.queens.rolls, step.every)
			end
		end
		return nil
	end
	local function share(rarity: string, next: { [string]: number }): string
		local total = 0
		for _, queen in Queens.byRarity[rarity] do
			total += next[queen.id]
		end
		return chanceText(total)
	end

	local all: () -> ()
	local function one(rarity: string)
		Ui.clear(board)
		table.clear(paints)
		local head = View.touch + GAP
		Ui.button("Back", "dew", {
			Name = "Back",
			Size = UDim2.fromOffset(120, View.touch),
			Parent = board,
		}, function()
			all()
		end)
		local title = Ui.fit("", 30, {
			Position = UDim2.fromOffset(136, 0),
			Size = UDim2.new(1, -140, 0, View.touch * 0.55),
			Parent = board,
		})
		local when = Ui.fit("", 21, {
			Position = UDim2.fromOffset(136, View.touch * 0.55),
			Size = UDim2.new(1, -140, 0, View.touch * 0.45),
			TextColor3 = Theme.light,
			Parent = board,
		})
		local list = Queens.byRarity[rarity]
		local tall = math.min(150, math.floor((height - head - GAP * (#list - 1)) / #list) - 2)
		local ink = Art.inks(rarity)
		local side = math.min(110, tall)
		local rows: { (number) -> () } = {}
		for i, queen in list do
			local _, body = Ui.pressable({
				Name = queen.id,
				Position = UDim2.fromOffset(0, head + (i - 1) * (tall + GAP)),
				Size = UDim2.fromOffset(width, tall),
				Parent = board,
			}, function()
				choose(queen.id)
			end)
			local label = Art.label(rarity, { Size = UDim2.fromScale(1, 1), Parent = body }, true)
			Icons.queen(queen.id, {
				Position = UDim2.fromOffset(8, 6),
				Size = UDim2.fromOffset(side, tall - 12),
				ZIndex = 3,
				Parent = Art.print(rarity, side, tall - 14, math.floor(tall * 0.22), {
					Position = UDim2.fromOffset(7, 7),
					ZIndex = 2,
					Parent = label.root,
				}),
			}, nil, side / (tall - 12)).Position =
				UDim2.new()
			local x = side + 18
			local name = Ui.fit("", 24, {
				Position = UDim2.fromOffset(x, 9),
				Size = UDim2.new(1, -x - 88, 0, 27),
				TextColor3 = ink,
				ZIndex = 3,
				Parent = label.root,
			})
			local chance = Ui.fit("", 24, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -14, 0, 9),
				Size = UDim2.fromOffset(80, 27),
				TextColor3 = Theme.labelRed,
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 3,
				Parent = label.root,
			})
			local words = Ui.body("", 20, {
				Position = UDim2.fromOffset(x, 38),
				Size = UDim2.new(1, -x - 14, 1, -46),
				TextColor3 = Theme.ink,
				ZIndex = 3,
				Parent = label.root,
			})
			table.insert(rows, function(now)
				local level = State.me.queens.owned[queen.id]
				name.Text = queen.name .. (if level then `, level {level}` else "")
				words.Text = Court.words(queen, level or 1)
				chance.Text = chanceText(now)
			end)
		end
		table.insert(paints, function(next)
			for i, queen in list do
				rows[i](next[queen.id])
			end
			title.Text = `{rarity} {share(rarity, next)}`
			local left = sure(rarity)
			when.Text = if left == nil
				then "of the next guests"
				elseif left == 1 then "or better comes now, for sure!"
				else `or better for sure in {left} invites`
		end)
		paint()
	end
	function all()
		Ui.clear(board)
		table.clear(paints)
		local wide, tall = math.floor((width - GAP * 2) / 3), math.floor((height - GAP * 2) / 3) - 2
		for i, rarity in Rarity.order do
			local _, body = Ui.pressable({
				Name = rarity,
				Position = UDim2.fromOffset((i - 1) % 3 * (wide + GAP), (i - 1) // 3 * (tall + GAP + 2)),
				Size = UDim2.fromOffset(wide, tall),
				Parent = board,
			}, function()
				one(rarity)
			end)
			local label = Art.label(rarity, { Size = UDim2.fromScale(1, 1), Parent = body }, true)
			local STRIP = if View.compact then 36 else 32
			local w, h = wide - 14, tall - 14
			local size = math.floor(w * 0.92)
			if View.upright then -- the label is low there
				size = math.min(size, math.floor((h - STRIP) * 1.3))
			end
			local print = Art.print(rarity, w, h, STRIP, {
				Position = UDim2.fromOffset(7, 7),
				ZIndex = 2,
				Parent = label.root,
			});
			(print:FindFirstChild("Floor") :: Frame).ZIndex = 4
			Icons.queen(FACES[rarity], { -- larger than its window: her face is what one knows her by
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(w / 2, 4),
				Size = UDim2.fromOffset(size, size),
				ZIndex = 3,
				Parent = print,
			})
			local function word(text: string, props: Ui.Props): TextLabel
				props.TextColor3, props.ZIndex, props.Parent = Theme.label, 5, print
				return Ui.fit(text, 20, props)
			end
			word(rarity, {
				Position = UDim2.new(0, 7, 1, -STRIP),
				Size = UDim2.new(1, -72, 0, STRIP),
			})
			local chance = word("", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -7, 1, -STRIP),
				Size = UDim2.fromOffset(58, STRIP),
				TextXAlignment = Enum.TextXAlignment.Right,
			})
			local left = sure(rarity)
			local when: TextLabel? = nil
			if left then
				local plate = Ui.frame({
					Name = "Sure",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromScale(1, 0),
					Size = if View.upright
						then UDim2.fromOffset(104, 26)
						elseif View.compact then UDim2.fromOffset(84, 26)
						else UDim2.fromOffset(76, 23),
					BackgroundColor3 = Theme.label,
					ZIndex = 5,
					Parent = print,
				})
				when = Ui.fit("", 18, {
					Position = UDim2.fromOffset(3, 1),
					Size = UDim2.new(1, -5, 1, -2),
					TextColor3 = label.ink,
					TextXAlignment = Enum.TextXAlignment.Right,
					Parent = plate,
				})
			end
			table.insert(paints, function(next)
				chance.Text = share(rarity, next)
				local now = sure(rarity)
				if when and now then
					when.Text = if now == 1 then "sure now!" else `sure in {now}`
				end
			end)
		end
		paint()
	end
	all()
	return paint
end

local function court(ctx: Window.Context)
	-- Upright the chances are under her label, not beside it.
	local upright = View.upright
	local full = ctx.height - 6
	local tall = if upright then math.max(460, math.floor(full * 0.46)) else full
	local boardWidth = if upright then ctx.width - 4 else math.floor(ctx.width * 0.43)
	local wide = if upright then ctx.width - 4 else ctx.width - boardWidth - GAP - 4
	local pic = math.floor(wide * 0.47)
	local picTall = tall - EDGE * 2
	local floor = math.floor(picTall * 0.2)
	local left = EDGE + pic + 18
	local room = wide - left - EDGE - 6
	local stage = Ui.frame({
		Name = "Stage",
		Size = UDim2.fromOffset(wide, tall),
		Parent = ctx.body,
	})
	-- On the label: whoever wears the crown, or whom the player picks. Until then the guests take turns.
	local act = View.touch + 8
	local note = Ui.fit("", 23, {
		Name = "Note",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, left, 1, -EDGE - act - 12),
		Size = UDim2.fromOffset(room, if View.compact then 76 else 66),
		TextColor3 = Theme.labelRed,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
		Parent = stage,
	})
	local page: Frame? = nil
	local guest: QueenView.View? = nil
	local shown = ""
	local picked = false
	local buttons: { Ui.Button } = {}
	local function present(id: string)
		if shown == id then
			if guest then
				guest.act("own")
			end
			return
		end
		shown = id
		if page then
			page:Destroy()
		end
		local queen = Queens.byId[id]
		local label = Art.label(queen.rarity, { Name = "Page", Size = UDim2.fromScale(1, 1), Parent = stage })
		page = label.root
		Art.print(queen.rarity, pic, picTall, floor, {
			Position = UDim2.fromOffset(EDGE, EDGE),
			ZIndex = 2,
			Parent = label.root,
		})
		local high = math.floor(picTall * 0.84)
		guest = QueenView.new(id, {
			Name = "Guest",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromOffset(EDGE + pic / 2, EDGE + picTall - floor * 0.4),
			Size = UDim2.fromOffset(pic + 8, high),
			ZIndex = 3,
			Parent = label.root,
		}, (pic + 8) / high, "enter")
		Art.name(queen.name, 40, room, label.ink, label.tint, {
			Position = UDim2.fromOffset(left, EDGE + 4),
			Parent = label.root,
		})
		local function line(name: string, text: string, size: number, y: number, h: number, color: Color3)
			Ui.fit(text, size, {
				Name = name,
				Position = UDim2.fromOffset(left, y),
				Size = UDim2.fromOffset(room, h),
				TextColor3 = color,
				TextYAlignment = Enum.TextYAlignment.Top,
				ZIndex = 3,
				Parent = label.root,
			})
		end
		line("Title", queen.title, 26, 74, 30, label.ink)
		line("Rarity", queen.rarity, 22, 104, 26, Theme.labelRed)
		Art.rule(label.ink, {
			Position = UDim2.fromOffset(left, 138),
			Size = UDim2.fromOffset(room, 2),
			Parent = label.root,
		})
		local free = tall - EDGE - act - 24 - note.Size.Y.Offset - 148
		line("Boosts", Court.words(queen, State.me.queens.owned[id] or 1), 25, 148, free - 34, Theme.ink)
		line("Stays", "She stays with you for ever!", 21, 148 + free - 30, 28, label.ink)
		Art.rule(label.ink, {
			Position = UDim2.fromOffset(left, 148 + free + 4),
			Size = UDim2.fromOffset(room, 2),
			Parent = label.root,
		})
		for _, button in buttons do
			button.setTone(queen.rarity)
		end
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
	poke.Position, poke.Size, poke.ZIndex = UDim2.fromOffset(EDGE, EDGE), UDim2.fromOffset(pic, picTall), 4
	poke.Activated:Connect(function()
		if guest then
			guest.act("own")
		end
	end)
	poke.Parent = stage
	local roll = Ui.button("", Queens.byId[shown].rarity, {
		Name = "Glint",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, left, 1, -EDGE),
		Size = UDim2.fromOffset(room, act),
		TextSize = 30,
		ZIndex = 5,
		Parent = stage,
	}, function(button)
		Actions.send(button, nil, "RollQueen") -- the reveal is started by the server's queenRoll effect
	end, Icons.at("amber", 38))
	Guide.mark("invite", roll.root)
	-- Someone who came again waits here until she is answered, also after a lost connection.
	local answers = Ui.frame({
		Name = "Answers",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, left, 1, -EDGE),
		Size = UDim2.fromOffset(room, act),
		Visible = false,
		ZIndex = 5,
		Parent = stage,
	}, { Ui.list("x", 8) })
	local function answer(order: number, tone: string, keep: boolean, icon: GuiObject?): Ui.Button
		return Ui.button("", tone, {
			LayoutOrder = order,
			Size = UDim2.new(0.5, -4, 1, 0),
			TextSize = 23,
			Parent = answers,
		}, function(button)
			Actions.send(button, function()
				Bridge.sound:Fire("reward")
			end, "AnswerQueen", keep)
		end, icon)
	end
	local keep, refund =
		answer(1, Queens.byId[shown].rarity, true), answer(2, "paper", false, Icons.at("amber", 28))
	buttons = { roll, keep }

	local under = if upright then tall + GAP + 4 else 0
	local write = chances(ctx, boardWidth, under, full - under, function(id)
		picked = true
		present(id)
	end)
	local waiting: { id: string, refund: number }? = nil -- the guest to answer, once her reveal is over
	local function paint()
		local me = State.me
		local queens = me.queens
		write()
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

local SELL = 118 -- width of that button
local ASK_FROM = 4 -- rarities from Epic on are never sold without a question
local function collection(ctx: Window.Context)
	local head = Ui.fit("", 25, { Size = UDim2.new(1, 0, 0, 32), Parent = ctx.body })
	local lines = if View.compact then 66 else 62 -- her boosts: up to three lines
	local PICTURE = if View.compact then 132 else 122
	local TALL = PICTURE + 54 + lines + View.touch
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
		status: TextLabel,
		level: (number) -> (),
		show: (boolean) -> (),
		here: (boolean) -> (),
	}
	local cards: { Card } = {}
	for i, queen in Queens.list do
		local label = Art.label(queen.rarity, nil, true)
		local root = label.root
		local inner = cell - 14
		local floor = 30
		local print = Art.print(queen.rarity, inner, PICTURE, floor, {
			Position = UDim2.fromOffset(7, 7),
			ZIndex = 2,
			Parent = root,
		})
		local dots, level = QueenView.dots(13, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -9, 1, -floor / 2),
			ZIndex = 5,
			Parent = print,
		})
		local rarity = Ui.fit(queen.rarity, 20, {
			Name = "Rarity",
			Position = UDim2.new(0, 8, 1, -floor + 2),
			Size = UDim2.new(1, -112, 0, floor - 4),
			TextColor3 = Theme.label,
			ZIndex = 5,
			Parent = print,
		})
		local crown = Ui.frame({
			Name = "Crown",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(46, 42),
			BackgroundColor3 = label.ink,
			Visible = false,
			ZIndex = 5,
			Parent = print,
		}, { Icons.at("queens", 38, { Position = UDim2.fromOffset(4, 2) }) :: any })
		local words = Ui.fit("", 20, {
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = Theme.ink,
			Position = UDim2.fromOffset(14, PICTURE + 39),
			Size = UDim2.new(1, -28, 0, lines),
			ZIndex = 3,
			Parent = root,
		})
		-- a crowned queen is alive, the others are pictures
		local high = PICTURE - 4
		local place = {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 0, 7 + PICTURE - floor + 9),
			Size = UDim2.fromOffset(inner - 10, high - floor + 9),
			ZIndex = 3,
			Parent = root,
		}
		local aspect = (inner - 10) / (high - floor + 9)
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
			crown.Visible = crowned
		end
		Ui.fit(`{queen.name}, {queen.title}`, 23, {
			Position = UDim2.fromOffset(14, PICTURE + 11),
			Size = UDim2.new(1, -28, 0, 27),
			TextColor3 = label.ink,
			ZIndex = 3,
			Parent = root,
		})
		local button = Ui.button("", queen.rarity, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 11, 1, -11),
			Size = UDim2.new(1, -SELL - 28, 0, View.touch - 4),
			TextSize = 25,
			ZIndex = 4,
			Parent = root,
		}, function(self)
			Actions.send(self, function()
				Bridge.sound:Fire("reward")
			end, "EquipQueen", queen.id, table.find(State.me.queens.equipped, queen.id) == nil)
		end)
		Guide.mark("crown:" .. queen.id, button.root)
		local status = Ui.fit("", 22, {
			Name = "Status",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 14, 1, -11),
			Size = UDim2.new(1, -28, 0, 32),
			TextColor3 = Theme.labelRed,
			ZIndex = 3,
			Parent = root,
		})
		local price = Queens.sell[queen.rarity]
		local sell = Ui.button(`Sell {price}`, "paper", {
			Name = "Sell",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -11, 1, -11),
			Size = UDim2.fromOffset(SELL, View.touch - 4),
			TextSize = 20,
			ZIndex = 4,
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
				no = "Keep her",
				tone = "berry",
				onYes = sold,
			})
		end, Icons.at("amber", 22))
		local function here(at: boolean)
			root.LayoutOrder = i - (if crown.Visible then 200 elseif at then 100 else 0)
			-- whoever is not here is only printed in outline: no light, no floor
			for _, d in print:GetChildren() do
				if d.Name == "Rays" or d.Name == "Floor" then
					(d :: Frame).Visible = at
				end
			end
			rarity.TextColor3 = if at then Theme.label else label.ink
			button.root.Visible, sell.root.Visible, dots.Visible = at, at, at
			status.Visible = not at
		end
		root.Parent = grid
		table.insert(cards, {
			queen = queen,
			button = button,
			words = words,
			status = status,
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
			card.status.Text = if me.queens.met[card.queen.id] then "Not here now" else "Not met yet"
			card.button.setText(if crowned then "Uncrown" elseif owned then "Crown" else "")
			card.button.setTone(if crowned then "paper" else card.queen.rarity)
		end
	end)
end

local INKS: { [string]: string } = { silver = "Epic", golden = "Legendary", diamond = "Titan" }
local function waitingEggs(): number
	local n = 0
	for _, count in State.me.eggs do
		n += count
	end
	return n
end

-- Eggs from prestige. Always shown, so that everybody sees what there is to earn.
local function eggs(ctx: Window.Context)
	-- Upright they lie under each other, with the egg and its button on the left and the words on the right.
	local upright = View.upright
	local top = if upright then 82 else 38
	local note = Ui.fit("", 24, {
		Size = UDim2.new(1, if upright then 0 else -300, 0, 32),
		Parent = ctx.body,
	})
	Cards.luck(ctx, "queen", if upright then 38 else 34, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -2, 0, if upright then 38 else -2),
		Size = if upright then UDim2.new(1, -2, 0, 38) else UDim2.fromOffset(280, 34),
		Parent = ctx.body,
	})
	local share = math.floor((ctx.width - 26) / 3.3) -- the best egg has the largest label
	local at = 0
	local tall = if upright then math.floor((ctx.height - top - 32) / 3) else ctx.height - 46
	local paints: { () -> () } = {}
	for i, kind in Eggs.order do
		local egg = Eggs.byId[kind]
		local wide = if upright then ctx.width - 2 elseif i == #Eggs.order then ctx.width - 2 - at else share
		local label = Art.label(INKS[kind], {
			Name = kind,
			Position = if upright
				then UDim2.fromOffset(0, top + (i - 1) * (tall + 12))
				else UDim2.fromOffset(at, 38),
			Size = UDim2.fromOffset(wide, tall),
			Parent = ctx.body,
		})
		at += wide + 12
		local card, ink = label.root, label.ink
		local ROW = if View.compact then 24 else 23
		local odds = ROW * 4
		local foot = View.touch + EDGE + 8
		local picture = if upright then tall - foot - EDGE else tall - foot - odds - 78 - EDGE
		local shown = if upright then 230 else wide - EDGE * 2 -- width of the picture
		local beside = if upright then shown + 16 else 0 -- where the words begin
		local inner = wide - EDGE * 2 - beside
		local print = Art.print(INKS[kind], shown, picture, math.floor(picture * 0.22), {
			Position = UDim2.fromOffset(EDGE, EDGE),
			ZIndex = 2,
			Parent = card,
		})
		local place = {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromOffset(EDGE + shown / 2, EDGE + picture - 5),
			Size = UDim2.fromOffset(math.min(shown, picture), picture - 4),
			ZIndex = 3,
			Parent = card,
		}
		local alive: Frame? = nil
		local count = Ui.fit("", 32, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -10, 1, -1),
			Size = UDim2.fromOffset(58, math.floor(picture * 0.22) - 2),
			TextColor3 = Theme.label,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 5,
			Parent = print,
		})
		local top = if upright then math.floor((tall - odds - 69) / 2) else EDGE + picture + 6
		local function line(text: string, size: number, y: number, h: number, color: Color3)
			Ui.fit(text, size, {
				Position = UDim2.fromOffset(EDGE + beside + 2, top + y),
				Size = UDim2.fromOffset(inner - 4, h),
				TextColor3 = color,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 4,
				Parent = card,
			})
		end
		line(egg.name, 28, 0, 32, ink)
		line(`{egg.least} or better!`, 22, 32, 26, Theme.labelRed)
		Art.rule(ink, {
			Position = UDim2.fromOffset(EDGE + beside, top + 63),
			Size = UDim2.fromOffset(inner, 2),
			Parent = card,
		})
		-- the chance of each rarity, down two columns
		local coming: { string } = {}
		for _, rarity in Rarity.order do
			if
				table.find(Rarity.order, rarity) :: number >= table.find(Rarity.order, egg.least) :: number
			then
				table.insert(coming, rarity)
			end
		end
		local half = math.ceil(#coming / 2)
		local shares: { [string]: TextLabel } = {}
		for n, rarity in coming do
			local column = (n - 1) // half
			local w = math.floor(inner / 2) - 8
			local x, y = EDGE + beside + 2 + column * (inner / 2 + 4), top + 69 + (n - 1) % half * ROW
			Ui.fit(rarity, 19, {
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(w - 62, ROW),
				TextColor3 = Art.inks(rarity),
				ZIndex = 4,
				Parent = card,
			})
			shares[rarity] = Ui.fit("", 19, {
				Position = UDim2.fromOffset(x + w - 62, y),
				Size = UDim2.fromOffset(62, ROW),
				TextColor3 = Theme.ink,
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 4,
				Parent = card,
			})
		end
		local hatch = Ui.button("", INKS[kind], {
			Name = "Hatch",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, EDGE, 1, -EDGE),
			Size = UDim2.fromOffset(shown, View.touch),
			TextSize = 28,
			ZIndex = 5,
			Parent = card,
		}, function(button)
			Actions.send(button, nil, "HatchEgg", kind) -- the server's queenRoll effect shows her
		end)
		Guide.mark("hatch:" .. kind, hatch.root)
		local from: { string } = {}
		for level, reward in Prestige.ROADMAP do
			if reward.eggs and reward.eggs[kind] then
				table.insert(from, tostring(level))
			end
		end
		local shown: boolean? = nil
		table.insert(paints, function()
			local have = State.me.eggs[kind] or 0
			count.Text = `x{have}`
			count.Visible = have > 0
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
			for rarity, share in shares do
				share.Text = chanceText(each[rarity] or 0)
			end
			hatch.setEnabled(have > 0 and hasCourt())
			hatch.setText(if have > 0 then "Hatch!" else `From Prestige {table.concat(from, " and ")}`)
		end)
	end
	local function paint()
		local waiting = waitingEggs()
		note.Text = if waiting > 0 and not hasCourt()
			then "Your egg needs a home. Build your Queen's Court to hatch it!"
			elseif waiting > 0 then "Tap Hatch and see who is inside!"
			else "Every egg has a queen inside. Prestige brings more eggs!"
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
	style = "matchbox",
	icon = "queens",
	width = 1240,
	tabs = {
		{ id = "court", label = "Invite", icon = "gift" },
		{ id = "queens", label = "My Queens", icon = "queens" },
		{ id = "eggs", label = "Eggs", icon = "egg", mark = waitingEggs },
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
