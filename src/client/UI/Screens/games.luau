--!strict
-- The Ant Games: what one can play at the mound, a card for each game. The large one is the challenge for whoever has a
-- queen. The other three lie on one tray, because they share a rest: its head says so and holds their one timer. Until there is enough Power for them, how far one is stands over them all.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent.Parent
local Client = UI.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Minigames = require(Shared.Config.Minigames)
local Trial = require(Shared.Config.Trial)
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
local HEAD = 48 -- of the tray, and the ribbon of the large card
local TRAY = 10 -- its rim round the cards
local LARGE = 1.36 -- times as wide as one of the three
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
			Market.lead("shop", "barracks")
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
	local top = if shut then GOAL + 14 else 0
	local count = #Minigames.games - 1
	local tall = ctx.height - top - 8
	local width = math.floor((ctx.width - 4 - GAP * 2 - TRAY * 2 - GAP * (count - 1)) / (count + LARGE))
	local large = math.floor(width * LARGE)
	local trayX = 2 + large + GAP * 2
	local trayWidth = width * count + GAP * (count - 1) + TRAY * 2
	-- Upright the cards lie under each other: the picture at the left, the words beside it, and the button after them.
	local upright = View.upright
	local bigTall, small = 0, 0
	if upright then
		local room = ctx.height - top - GAP - HEAD - TRAY - 14
		small = math.clamp(math.floor((room - 270) / 3) - GAP, 146, 190)
		bigTall = math.clamp(room - (small + GAP) * 3 - 8, 220, 330)
		trayX, trayWidth, width, large = 2, ctx.width - 4, ctx.width - 4 - TRAY * 2, ctx.width - 4
		tall = HEAD + (small + GAP) * 3 + TRAY
	end
	local trayY = if upright then top + bigTall + GAP + 6 else top
	if shut then
		goal(ctx)
	end
	local tray = Ui.frame({
		Name = "Tray",
		Position = UDim2.fromOffset(trayX, trayY),
		Size = UDim2.fromOffset(trayWidth, tall),
		Parent = ctx.body,
	}, {
		Ui.slab(Theme.ink, 8),
		Ui.slab(Theme.tones.dew.face:Lerp(Theme.ink, 0.25), 8, { Size = UDim2.new(1, -16, 1, -22) }),
	})
	Icons.at("gift", 38, { Position = UDim2.fromOffset(TRAY + 2, 5), ZIndex = 3, Parent = tray })
	local rule = Ui.fit("Pick 1 of 3, then all 3 rest", 27, {
		Name = "Rule3",
		Position = UDim2.fromOffset(TRAY + 48, 5),
		Size = UDim2.new(1, -TRAY * 2 - 52, 0, 38),
		TextColor3 = Theme.light,
		ZIndex = 3,
		Parent = tray,
	})
	if not shut then
		local rest = Ui.bar(Theme.clay, {
			Name = "Rest",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -TRAY, 0, 8),
			Size = UDim2.new(0.5, -TRAY, 0, 32),
			ZIndex = 3,
		}, 23)
		rest.root.Parent = tray
		local shared = Minigames.games[2]
		ctx.tick(function()
			local wait = Minigames.readyAt(State.me.minigames.ready, shared.id) - Clock.now()
			local resting = wait > 0
			rest.root.Visible = resting
			rule.Size = UDim2.new(if resting then 0.5 else 1, -TRAY - 56, 0, 38)
			if resting then
				rest.set(1 - math.clamp(wait / shared.cooldown, 0, 1), `All 3 ready in {Format.time(wait)}`)
			end
		end)
	end
	local first: Ui.Button? = nil
	for i, game in Minigames.games do
		local locked = Minigames.locked(game, State.me.queens.owned)
		local big = i == 1
		local width = if big then large else width
		local height = if big then tall else tall - HEAD - TRAY - 6
		if upright then
			height = if big then bigTall else small
		end
		local label = Art.label(INKS[game.id] or "Common", {
			Name = game.id,
			Position = if big
				then UDim2.fromOffset(2, top)
				elseif upright then UDim2.fromOffset(
					trayX + TRAY,
					trayY + HEAD + (i - 2) * (small + GAP)
				)
				else UDim2.fromOffset(trayX + TRAY + (i - 2) * (width + GAP), top + HEAD),
			Size = UDim2.fromOffset(width, height),
			Parent = ctx.body,
		})
		local card, ink, inner = label.root, label.ink, width - EDGE * 2
		local left, art = EDGE, inner -- where the words begin, and the width of the picture
		local across = inner -- of the button
		local spot = UDim2.new(0.5, 0, 1, -EDGE)
		if upright then
			art = if big then 236 else math.min(height - EDGE * 2, 136)
			left = EDGE + art + 14
			inner = width - left - EDGE
			across = inner
			spot = UDim2.new(0, left + inner / 2, 1, -EDGE)
			if not big and not shut then
				across = 128
				inner -= across + 12
				spot = UDim2.new(1, -EDGE - across / 2, 0.5, View.touch / 2)
			end
		end
		local what = if locked and not shut then "Get a queen to play this game!" else game.what
		local words = math.clamp(Ui.room(what, inner), 50, 72)
		local lines = TextFit.lines(what, 22, inner * TextFit.WIDE)
		if lines == 2 then
			what = halves(what)
		elseif upright and lines == 1 then
			words = 30
		end
		-- name, what one does, the prize, the record, the button; no record before the first run
		local prize = if big then 44 else 32
		local below = 46 + words + 8 + prize + (if shut then 0 else 27 + View.touch + 10)
		local tall = height - EDGE * 2 - (if upright then 0 else below)
		local text = if big then 30 else 22
		local print = Art.print(INKS[game.id] or "Common", art, tall, math.floor(tall * 0.2), {
			Position = UDim2.fromOffset(EDGE, EDGE),
			ZIndex = 2,
			Parent = card,
		})
		local side = math.min(art, tall)
		GamePicture.view(game.id, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromOffset(EDGE + art / 2, EDGE + tall - 2),
			Size = UDim2.fromOffset(side, side),
			ZIndex = 3,
			Parent = card,
		})
		if big then
			local ribbon = Ui.frame({
				Name = "Ribbon",
				Position = UDim2.fromOffset(EDGE - 8, EDGE + 8),
				Size = UDim2.fromOffset(math.min(art, 232), 38),
				ZIndex = 5,
				Parent = card,
			}, { Ui.slab(Theme.labelRed, 5) })
			Icons.at("trophy", 28, { Position = UDim2.fromOffset(8, 5), ZIndex = 6, Parent = ribbon })
			Ui.fit("Big challenge", 26, {
				Position = UDim2.fromOffset(42, 3),
				Size = UDim2.new(1, -50, 1, -6),
				TextColor3 = Theme.light,
				ZIndex = 6,
				Parent = ribbon,
			})
		end
		local y = EDGE + tall + 9
		if upright then -- in the middle of what the button leaves
			local used = if big then below else below - (if shut then 0 else View.touch + 10)
			y = math.max(EDGE - 2, math.floor((height - used) / 2))
		end
		Art.name(game.name, 29, inner, ink, label.tint, {
			Position = UDim2.fromOffset(left, y),
			Parent = card,
		})
		Ui.fit(what, 22, {
			Name = "What",
			Position = UDim2.fromOffset(left, y + 38),
			Size = UDim2.fromOffset(inner, words),
			TextColor3 = if locked and not shut then Theme.labelRed else Theme.ink,
			TextYAlignment = Enum.TextYAlignment.Top,
			ZIndex = 4,
			Parent = card,
		})
		y += 40 + words
		Art.rule(ink, {
			Position = UDim2.fromOffset(left, y),
			Size = UDim2.fromOffset(inner, 2),
			Parent = card,
		})
		local amber = game.reward == "amber"
		Icons.at(if amber then "amber" else "gift", prize - 4, {
			Position = UDim2.fromOffset(left, y + 5),
			ZIndex = 4,
			Parent = card,
		})
		Ui.fit(if amber then `Up to {Trial.amber(1000, 1)} Amber` else "Spin for a prize", text, {
			Name = "Prize",
			Position = UDim2.fromOffset(left + prize + 4, y + 5),
			Size = UDim2.fromOffset(inner - prize - 4, prize - 4),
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
				Position = UDim2.fromOffset(left, y + prize + 2),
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
				Position = spot,
				Size = UDim2.fromOffset(across, View.touch),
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
			Position = spot,
			Size = UDim2.fromOffset(across, View.touch),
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
			-- the three have their timer over them
			button.setText(if now then "Play" elseif big then `Ready in {Format.time(wait)}` else "Resting")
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
