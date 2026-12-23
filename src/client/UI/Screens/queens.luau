--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Game = require(Shared.Config.Game)
local Queens = require(Shared.Config.Queens)
local Research = require(Shared.Config.Research)
local Economy = require(Shared.Logic.Economy)
local Types = require(Shared.Types)
local Actions = require(UI.Actions)
local Art = require(UI.Art)
local Cards = require(UI.Cards)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local QueenView = require(UI.QueenView)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

-- Small chances need more digits: 0.005% must not read as 0%.
local function chanceText(chance: number): string
	local p = chance * 100
	return string.format(if p >= 1 then "%.1f%%" elseif p >= 0.1 then "%.2f%%" else "%.4f%%", p)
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
	Ui.fit("A visiting queen joins your court for good", 25, {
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

	local odds = Ui.card({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, oddsWidth, 1, 0),
		Parent = ctx.body,
	}, {
		Ui.label("Chances", 26, { Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 30) }) :: any,
	})
	local listing = Ui.scroll({
		Position = UDim2.fromOffset(10, 46),
		Size = UDim2.new(1, -16, 1, -56),
		Parent = odds,
	}, { Ui.list("y", 6), Ui.pad(2, 4, 6, 2) })
	local row = math.max(56, View.touch)
	local chances: { [string]: TextLabel } = {}
	local names: { [string]: TextLabel } = {}
	for i, queen in Queens.list do
		local color = Cards.tint(queen.rarity)
		local chance = Ui.fit("", 21, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 13),
			Size = UDim2.fromOffset(92, 24),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		local name = Ui.fit(
			"",
			21,
			{ Position = UDim2.fromOffset(PORTRAIT, 6), Size = UDim2.new(1, -PORTRAIT - 108, 0, 23) }
		)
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
			Ui.fit(queen.desc, 18, {
				FontFace = Theme.body,
				TextColor3 = Theme.text,
				Position = UDim2.fromOffset(PORTRAIT, 29),
				Size = UDim2.new(1, -PORTRAIT - 108, 0, 20),
			}),
			chance,
		})
		chances[queen.id] = chance
		names[queen.id] = name
	end
	local function paint()
		local me = State.me
		for _, queen in Queens.list do
			chances[queen.id].Text = chanceText(Economy.queenChance(queen, me.derived.queenLuck))
			names[queen.id].Text = queen.name .. (if me.queens.owned[queen.id] then "  (yours)" else "")
		end
		local ready = hasCourt()
		roll.setEnabled(ready)
		roll.setText(
			if not me.queens.freeRollUsed then "First one free!" else `Invite: {Game.QUEEN_ROLL_COST}`
		)
		note.Text = if ready
			then "Duplicates turn into Amber"
			elseif me.research.done.royal_court then "Build a Queen's Court to invite queens"
			else `Learn {Research.byId.royal_court.name} to unlock the Queen's Court`
	end
	ctx.observe("me.queens", paint)
	ctx.observe("me.buildings", paint)
	ctx.observe("me.derived.queenLuck", paint)
end

local function collection(ctx: Window.Context)
	local head = Ui.fit("", 25, { Size = UDim2.new(1, 0, 0, 32), Parent = ctx.body })
	local TALL = 268 + View.touch - 54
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
		root: Frame,
		count: TextLabel,
		show: (boolean) -> (),
	}
	local cards: { Card } = {}
	for i, queen in Queens.list do
		local owned = State.me.queens.owned[queen.id]
		local color = Cards.tint(queen.rarity)
		local pill, count = Ui.pill("", 18, Theme.soil, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -7, 0, 7),
			ZIndex = 3,
		})
		pill.Visible = (owned or 0) > 1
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
				still = Icons.queen(queen.id, place, not State.me.queens.owned[queen.id], aspect)
			end
			ready = true
		end
		local root = Ui.frame({
			LayoutOrder = if owned then i - 100 else i,
			BackgroundColor3 = Theme.white,
			Parent = grid,
		}, {
			Ui.corner(18),
			Ui.stroke(4),
			Ui.gradient(
				if owned then Ui.shade(color, 0.05) else color:Lerp(Theme.paper, 0.6),
				if owned then Ui.shade(color, -0.6) else Theme.paperDim
			),
			well,
			pane,
			Ui.fit(`{queen.name}, {queen.title}`, 22, {
				Position = UDim2.fromOffset(10, 127),
				Size = UDim2.new(1, -20, 0, 25),
			}, 2.5),
			Ui.fit(queen.desc, 20, {
				FontFace = Theme.body,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				TextColor3 = Theme.text,
				Position = UDim2.fromOffset(10, 153),
				Size = UDim2.new(1, -20, 0, 44),
			}),
		})
		Ui.pill(queen.rarity, 16, Ui.shade(color, -0.35), {
			Position = UDim2.fromOffset(7, 7),
			ZIndex = 3,
			Parent = pane,
		})
		pill.Parent = pane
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
		table.insert(cards, { queen = queen, button = button, root = root, count = count, show = show })
	end
	ctx.observe("me.queens", function()
		local me = State.me
		head.Text = `{#me.queens.equipped} of {me.derived.queenSlots} thrones filled`
		for _, card in cards do
			local owned = me.queens.owned[card.queen.id]
			local crowned = table.find(me.queens.equipped, card.queen.id) ~= nil
			card.show(crowned)
			card.count.Text = "x" .. (owned or 0)
			card.button.setEnabled(owned ~= nil)
			card.button.setText(if crowned then "Uncrown" elseif owned then "Crown" else "Not met yet")
			card.button.setTone(if crowned then "berry" else "honey")
		end
	end)
end

return {
	title = "Queen's Court",
	icon = "queens",
	width = 1240,
	tabs = {
		{ id = "court", label = "Invite", icon = "gift", tone = "honey", sign = "*" },
		{ id = "queens", label = "My Queens", icon = "queens", tone = "plum", sign = "+" },
	},
	build = function(ctx: Window.Context)
		if ctx.tab == "queens" then
			collection(ctx)
		else
			court(ctx)
		end
	end,
} :: Window.Screen
