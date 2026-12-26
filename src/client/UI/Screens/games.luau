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
local TextFit = require(UI.TextFit)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Window = require(UI.Window)

local GAP = 10
local GOAL = 100 -- height of what is said about Power
local EDGE = 16
local INKS =
	{ last_ant = "Legendary", ant_race = "Titan", leaf_catch = "Uncommon", tunnel_dash = "Divine" } :: {
		[string]: string,
	}

-- How much Power is missing, and the way to more.
local function goal(ctx: Window.Context)
	local have = math.min(Minigames.power(State.me), Minigames.POWER)
	local wide = 250
	local bar = Ui.bar(Theme.labelRed, {
		Name = "Bar",
		Position = UDim2.fromOffset(96, 53),
		Size = UDim2.new(1, -96 - wide - 40, 0, 32),
		ZIndex = 3,
	}, 23)
	bar.set(have / Minigames.POWER, `{have} / {Minigames.POWER} Power`)
	local label = Art.label("Plain", {
		Name = "Goal",
		Position = UDim2.fromOffset(2, 0),
		Size = UDim2.new(1, -4, 0, GOAL),
		Parent = ctx.body,
	}, true)
	Ui.apply(label.root, nil, {
		Icons.at("lock", 70, { Position = UDim2.fromOffset(14, 14), ZIndex = 3 }) :: any,
		Ui.fit(`Reach {Minigames.POWER} Power to play!`, 30, {
			Name = "Title",
			Position = UDim2.fromOffset(96, 11),
			Size = UDim2.new(1, -96 - wide - 40, 0, 36),
			TextColor3 = Theme.ink,
			ZIndex = 3,
		}),
		bar.root,
		Ui.button("More soldiers", "print", {
			Name = "Glint",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -16, 0.5, 0),
			Size = UDim2.fromOffset(wide, View.touch),
			TextSize = 28,
			ZIndex = 3,
		}, function()
			Market.go("shop", "barracks")
		end).root,
	}).Parent =
		ctx.body
end

-- A sentence on two lines of about the same length, so that no word is left alone on the second.
local function halves(text: string): string
	local words = text:split(" ")
	local best, least = text, math.huge
	for cut = 1, #words - 1 do
		local a, b = table.concat(words, " ", 1, cut), table.concat(words, " ", cut + 1)
		local long = math.max(TextFit.width(a, 20), TextFit.width(b, 20))
		if long < least then
			best, least = a .. "\n" .. b, long
		end
	end
	return best
end

local function build(ctx: Window.Context)
	local shut = not Minigames.unlocked(State.me)
	local top = if shut then GOAL + 14 else 40
	local count = #Minigames.games
	local width = math.floor((ctx.width - 4 - GAP * (count - 1)) / count)
	local height = ctx.height - top - 8
	local function heading(text: string, x: number, span: number)
		Ui.fit(text, 25, {
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(span, 32),
			Parent = ctx.body,
		})
	end
	if shut then
		goal(ctx)
	else
		heading("For queens", 4, width)
		heading("Pick one of three! Then they rest.", 4 + width + GAP, ctx.width - width - GAP - 12)
	end
	local first: Ui.Button? = nil
	for i, game in Minigames.games do
		local locked = Minigames.locked(game, State.me.queens.owned)
		local label = Art.label(INKS[game.id] or "Common", {
			Name = game.id,
			Position = UDim2.fromOffset(2 + (i - 1) * (width + GAP), top),
			Size = UDim2.fromOffset(width, height),
			Parent = ctx.body,
		})
		local card, ink, inner = label.root, label.ink, width - EDGE * 2
		local what = if locked and not shut then "Get a queen to play this game!" else game.what
		local words = math.clamp(Ui.room(what, inner), 50, 72)
		if TextFit.lines(what, 22, inner * TextFit.WIDE) == 2 then
			what = halves(what)
		end
		-- name, what one does, the prize, the record, the button; no record before the first run
		local below = 46 + words + 8 + 32 + (if shut then 0 else 27 + View.touch + 10)
		local tall = height - EDGE * 2 - below
		local print = Art.print(INKS[game.id] or "Common", inner, tall, math.floor(tall * 0.2), {
			Position = UDim2.fromOffset(EDGE, EDGE),
			ZIndex = 2,
			Parent = card,
		})
		local side = math.min(inner, tall)
		GamePicture.view(game.id, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 0, EDGE + tall - 2),
			Size = UDim2.fromOffset(side, side),
			ZIndex = 3,
			Parent = card,
		})
		local y = EDGE + tall + 9
		Art.name(game.name, 29, inner, ink, label.tint, {
			Position = UDim2.fromOffset(EDGE, y),
			Parent = card,
		})
		Ui.fit(what, 22, {
			Name = "What",
			Position = UDim2.fromOffset(EDGE, y + 38),
			Size = UDim2.fromOffset(inner, words),
			TextColor3 = if locked and not shut then Theme.labelRed else Theme.ink,
			TextYAlignment = Enum.TextYAlignment.Top,
			ZIndex = 4,
			Parent = card,
		})
		y += 40 + words
		Art.rule(ink, {
			Position = UDim2.fromOffset(EDGE, y),
			Size = UDim2.fromOffset(inner, 2),
			Parent = card,
		})
		local amber = game.reward == "amber"
		Icons.at(if amber then "amber" else "gift", 28, {
			Position = UDim2.fromOffset(EDGE, y + 5),
			ZIndex = 4,
			Parent = card,
		})
		Ui.fit(if amber then "Win Amber" else "Spin for a prize", 22, {
			Name = "Prize",
			Position = UDim2.fromOffset(EDGE + 36, y + 5),
			Size = UDim2.fromOffset(inner - 36, 28),
			TextColor3 = ink,
			ZIndex = 4,
			Parent = card,
		})
		if not shut then
			local best = if game.id == "last_ant"
				then State.me.trial.score
				else State.me.minigames.best[game.id] or 0
			Ui.fit(if best > 0 then `Your best: {Format.commas(best)}` else "New for you!", 20, {
				Name = "Best",
				Position = UDim2.fromOffset(EDGE, y + 34),
				Size = UDim2.fromOffset(inner, 25),
				TextColor3 = Theme.labelRed,
				ZIndex = 4,
				Parent = card,
			})
		end
		if locked or shut then
			Icons.at("lock", math.min(64, math.floor(side * 0.5)), {
				Name = "Lock",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -2, 0, 2),
				ZIndex = 5,
				Parent = print,
			})
			if shut then
				continue -- the button is over the cards
			end
			local none = State.me.derived.noInvites == true
			local way = Ui.button(if none then "Queens only" else "Get a queen", INKS[game.id] or "print", {
				Name = "Glint",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -EDGE),
				Size = UDim2.fromOffset(inner, View.touch),
				TextSize = 28,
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
		button = Ui.button("Play", INKS[game.id] or "print", {
			Name = "Glint",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -EDGE),
			Size = UDim2.fromOffset(inner, View.touch),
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
	style = "matchbox",
	icon = "trial",
	width = 1180,
	height = 620,
	build = build,
} :: Window.Screen
