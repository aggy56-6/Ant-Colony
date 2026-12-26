--!strict
-- The Ant Games: what one can play at the mound, a big card for each game. The first is for whoever has a queen; of the
-- other three one picks one, and then all three rest. Until there is enough Power for them, how far one is stands over them all.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Minigames = require(Shared.Config.Minigames)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Art = require(UI.Art)
local Facts = require(UI.Facts)
local GamePicture = require(UI.GamePicture)
local Icons = require(UI.Icons)
local Market = require(UI.Market)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP = 14
local GOAL = 104 -- height of what is said about Power
local PLACES = { last_ant = "camp", ant_race = "meadow", leaf_catch = "garden", tunnel_dash = "tunnel" } :: {
	[string]: string,
}

-- How much Power is missing, and the way to more.
local function goal(ctx: Window.Context)
	local have = math.min(Minigames.power(State.me), Minigames.POWER)
	local wide = 250
	local bar = Ui.bar(Theme.tones.berry.face, {
		Name = "Bar",
		Position = UDim2.fromOffset(104, 54),
		Size = UDim2.new(1, -104 - wide - 36, 0, 36),
	}, 24)
	bar.set(have / Minigames.POWER, `{have} / {Minigames.POWER} Power`)
	Ui.frame({
		Name = "Goal",
		Position = UDim2.fromOffset(6, 0),
		Size = UDim2.new(1, -12, 0, GOAL),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.35,
		Parent = ctx.body,
	}, {
		Ui.corner(20) :: any,
		Ui.stroke(3, Theme.tones.honey.light),
		Icons.at("lock", 84, { Position = UDim2.fromOffset(10, 10) }),
		Ui.fit(`Reach {Minigames.POWER} Power to play!`, 32, {
			Name = "Title",
			Position = UDim2.fromOffset(104, 9),
			Size = UDim2.new(1, -104 - wide - 36, 0, 40),
			ZIndex = 3,
		}, 3.5),
		bar.root,
		Ui.button("More soldiers", "leaf", {
			Name = "Glint",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
			Size = UDim2.fromOffset(wide, View.touch),
			TextSize = 30,
			ZIndex = 3,
		}, function()
			Market.go("shop", "barracks")
		end).root,
	})
end

local function build(ctx: Window.Context)
	local shut = not Minigames.unlocked(State.me)
	local top = if shut then GOAL + 14 else 44
	local count = #Minigames.games
	local width = math.floor((ctx.width - 12 - GAP * (count - 1)) / count)
	local height = ctx.height - top - 10
	local function heading(text: string, tone: string, x: number, span: number, pill: number)
		Art.section(text, Theme.tones[tone].face, {
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(span, 36),
			Parent = ctx.body,
		}, pill)
	end
	if shut then
		goal(ctx)
	else
		heading("For queens", "berry", 6, width, width - 90)
		heading(
			"Pick one of three! Then they rest.",
			"plum",
			6 + width + GAP,
			ctx.width - width - GAP - 12,
			500
		)
	end
	local first: Ui.Button? = nil
	for i, game in Minigames.games do
		local locked = Minigames.locked(game, State.me.queens.owned)
		local card = Art.banner({
			width = width,
			height = height,
			tone = game.tone,
			place = PLACES[game.id],
			lightAt = Vector2.new(0.5, 0.3),
			flow = if game.reward == "amber" then "gold" else nil,
		})
		card.Name = game.id
		card.Position = UDim2.fromOffset(6 + (i - 1) * (width + GAP), top)
		card.Parent = ctx.body
		local foot = if shut then -22 else View.touch + 14 -- no record before the first run
		local words = 62 -- three lines at most
		local below = 36 + words + 32 + 32 + foot -- name, what one does, the prize, the record, the button
		local side = math.min(width - 6, height - below - 2)
		local picture = GamePicture.view(game.id, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 2),
			Size = UDim2.fromOffset(side, side),
			ZIndex = 3,
			Parent = card,
		})
		Motion.bob(picture, 5, 2.4 + i * 0.3)
		local y = height - below
		Ui.fit(game.name, 32, {
			Name = "Title",
			Position = UDim2.fromOffset(10, y),
			Size = UDim2.new(1, -20, 0, 36),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = card,
		}, 3.5)
		Ui.label(if locked and not shut then "Get a queen to play this game!" else game.what, 22, {
			Name = "What",
			Position = UDim2.fromOffset(12, y + 36),
			Size = UDim2.new(1, -24, 0, words),
			TextColor3 = if locked and not shut then Theme.spark else nil,
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.None,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = card,
		}, 2.5)
		local amber = game.reward == "amber"
		local prize = Ui.frame({
			Name = "Prize",
			Position = UDim2.fromOffset(12, y + 36 + words),
			Size = UDim2.new(1, -24, 0, 30),
			BackgroundColor3 = Theme.ink,
			BackgroundTransparency = 0.45,
			ZIndex = 4,
			Parent = card,
		}, {
			Ui.corner(11),
			Icons.at(if amber then "amber" else "gift", 32, { Position = UDim2.fromOffset(4, -1) }),
			Ui.fit(if amber then "Win Amber" else "Spin for a prize", 21, {
				Position = UDim2.fromOffset(38, 1),
				Size = UDim2.new(1, -44, 1, -2),
				TextColor3 = Theme.spark,
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 5,
			}, 2.5),
		})
		prize.ClipsDescendants = false
		local best = if game.id == "last_ant"
			then State.me.trial.score
			else State.me.minigames.best[game.id] or 0
		local record = Ui.fit(if best > 0 then `Your best: {Format.commas(best)}` else "New for you!", 20, {
			Name = "Best",
			Position = UDim2.fromOffset(12, y + 36 + words + 33),
			Size = UDim2.new(1, -24, 0, 26),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
			Parent = card,
		}, 2.2)
		record.Visible = not shut
		if locked or shut then
			Icons.at("lock", math.min(84, math.floor(side * 0.6)), {
				Name = "Lock",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(0.5, side / 2, 0, side),
				ZIndex = 5,
				Parent = card,
			})
			if shut then
				continue -- the button is over the cards
			end
			local none = State.me.derived.noInvites == true
			local way = Ui.button(if none then "Queens only" else "Get a queen", "honey", {
				Name = "Glint",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -10),
				Size = UDim2.new(1, -20, 0, View.touch),
				TextSize = 30,
				ZIndex = 5,
				Parent = card,
			}, function()
				ctx.close()
				Bridge.walk:Fire("queen")
			end)
			way.setEnabled(not none)
			continue
		end
		local ready: boolean? = nil
		local button: Ui.Button
		button = Ui.button("Play", "leaf", {
			Name = "Glint",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.new(1, -20, 0, View.touch),
			TextSize = 32,
			ZIndex = 5,
			Parent = card,
		}, function()
			if (tonumber(State.me.settings.tutorial) or 0) < Facts.TUTORIAL_DONE then
				button.shake()
				Bridge.toast:Fire("bad", "Finish your first lessons, then come back and play!")
				return
			end
			ctx.close()
			Bridge.game:Fire(game.id)
		end)
		ctx.tick(function()
			local wait = Minigames.readyAt(State.me.minigames.ready, game.id) - Clock.now()
			local now = wait <= 0
			if now ~= ready then
				ready = now
				button.setEnabled(now)
				picture.BackgroundTransparency = 1
			end
			button.setText(if now then "Play" else `Ready in {Format.time(wait)}`)
		end)
		if ready and not first then
			first = button
		end
	end
	if first and UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1 then
		GuiService.SelectedObject = first.root
	end
end

return {
	title = Minigames.NAME,
	icon = "trial",
	width = 1180,
	height = 620,
	build = build,
} :: Window.Screen
