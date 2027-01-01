--!strict
-- The interface of a run: health, wave, score and swarm, the buttons for dash and ability, banners, the choice between waves, the pause and the
-- result. It knows nothing about the rules: the controller tells it what to show and hears what was pressed.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local UI = Client.UI
local Config = require(Shared.Config.Trial)
local Minigames = require(Shared.Config.Minigames)
local Logic = require(Shared.Logic.Trial)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Art = require(UI.Art)
local Curtain = require(UI.Curtain)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Popups = require(UI.Popups)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Pointer = require(Client.World.Pointer)

-- TrialService.Outcome
export type Outcome = {
	score: number,
	wave: number,
	kills: number,
	seconds: number,
	amber: number,
	record: boolean,
	full: boolean,
	unused: boolean,
}
export type Pressed = {
	dash: () -> (),
	cast: () -> (),
	pause: () -> (),
	resume: () -> (),
	leave: () -> (),
	choose: (number) -> (),
}
export type Screen = {
	update: (Logic.State) -> (),
	hurt: (number) -> (), -- share of her health
	banner: (string, string?) -> (),
	cards: ({ string }, { [string]: number }) -> (),
	paused: () -> (),
	result: (Outcome) -> (),
	clear: () -> (), -- takes the cards, the pause or the result away
	news: (string, string) -> (),
	waiting: (boolean) -> (),
	curtain: (boolean) -> (), -- yields until it is closed or open
	destroy: () -> (),
}

local CARD_PAUSE = 0.35 -- a thumb that was still steering must not choose
local NEWS = 3 -- seconds
local Screen = {}

-- What a banner says about a wave. Who starts later meets several kinds at once and hears of one in each wave.
function Screen.about(wave: number, start: number): string?
	if wave % Config.matriarch.every == 0 then
		local foe = Config.foes.matriarch
		return `{foe.name}! {foe.hint}`
	end
	for _, foe in Config.foes do
		if foe.from == wave - start + 1 and foe.from < Config.matriarch.every then
			return `{foe.name}: {foe.hint}`
		end
	end
	return nil
end

-- What the result screen says under the Amber.
function Screen.verdict(o: Outcome): string
	if o.full then
		return "That was all the Amber for today. Come back tomorrow!"
	elseif o.kills <= 0 then
		return "Beat one enemy to earn Amber"
	elseif o.wave >= Config.pay[#Config.pay].wave then
		return "The most a run can pay. Incredible!"
	end
	return "A stronger army gets you further and earns more"
end

function Screen.new(pressed: Pressed, ability: Config.Ability): Screen
	local gui = Instance.new("ScreenGui")
	gui.Name = "Trial"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30 -- over the yard's own interface and Roblox's thumbstick
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local curtain = Curtain.new(Config.NAME)

	local root: Frame
	local hud: Frame
	local health: Ui.Bar
	local waveLabel: TextLabel, scoreLabel: TextLabel, timeLabel: TextLabel
	type Round = { veil: Frame, pop: Motion.Spring, shown: number }
	local dash: Round, power: Round
	local swarmLabel: TextLabel
	local shelf: Frame
	local redness: UIStroke
	local red: Motion.Spring
	local bannerBox: Frame, bannerTitle: TextLabel, bannerText: TextLabel, bannerPop: Motion.Spring
	local newsLabel: TextLabel
	local waitLabel: Frame
	local panel: Instance? = nil
	local closePanel: (() -> ())? = nil
	local again: (() -> ())? = nil -- shows the panel again after the screen was turned
	local shown = { wave = -1, score = -1, second = -1, hp = -1, most = -1, swarm = -1, ups = "" }
	local bannerUntil, newsUntil = 0, 0
	local builtFor = 0

	local function clear()
		again = nil
		if closePanel then
			closePanel()
		end
		if panel then
			panel:Destroy()
		end
		panel, closePanel = nil, nil
		if shelf then
			shelf.Visible = true
		end
		GuiService.SelectedObject = nil :: any
	end

	local function pill(order: number, text: string, color: Color3, parent: Instance): TextLabel
		local frame, label = Ui.pill(text, if View.compact then 27 else 24, color, { LayoutOrder = order })
		frame.BackgroundTransparency = 0.2
		frame.Parent = parent
		return label
	end

	-- A round button that empties when used and fills up again.
	local function round(
		o: {
			name: string,
			icon: string,
			lit: boolean, -- the bright one
			size: number,
			position: UDim2,
			text: string,
			big: boolean,
			press: () -> (),
		}
	): Round
		local button, body = Ui.pressable({
			Name = o.name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = o.position,
			Size = UDim2.fromOffset(o.size, o.size),
			Selectable = false,
			Parent = hud,
		}, function() end, "")
		button.MouseButton1Down:Connect(o.press) -- at the touch, not when the finger is lifted
		local veil = Ui.frame({
			Name = "Veil",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.fromScale(1, 0),
			BackgroundColor3 = Theme.ink,
			BackgroundTransparency = 0.35,
			ZIndex = 4,
		})
		local face = Ui.frame({
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = if o.lit then Theme.amber else Theme.soil,
			ClipsDescendants = true,
			Parent = body,
		}, {
			Ui.stroke(5),
			Icons.view(o.icon, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.42),
				Size = UDim2.fromScale(0.62, 0.62),
				ZIndex = 3,
			}, 0.08),
			veil,
		})
		Ui.fit(o.text, if o.big then 30 else 24, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, if o.big then -8 else 26),
			Size = UDim2.new(1, if o.big then -14 else 60, 0, 32),
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 6,
			Parent = body,
		}, 3.5)
		local grow = Instance.new("UIScale")
		grow.Parent = face
		return {
			veil = veil,
			pop = Motion.spring(face, 1, 3.2, 0.4, function(value)
				grow.Scale = math.max(0.5, value)
			end),
			shown = -1,
		}
	end
	local function drain(button: Round, rest: number)
		local veil = math.ceil(math.clamp(rest, 0, 1) * 24) / 24
		if button.shown ~= veil then
			if veil == 0 and button.shown > 0 then
				button.pop.kick(3)
			end
			button.shown = veil
			button.veil.Size = UDim2.fromScale(1, veil)
			button.veil.Visible = veil > 0
		end
	end

	local function build()
		builtFor = View.scale
		if root then
			root:Destroy()
		end
		for key in shown do
			(shown :: any)[key] = if key == "ups" then "?" else -1
		end
		local scale = Instance.new("UIScale")
		scale.Scale = View.scale
		root = Ui.frame(
			{ Name = "Root", Size = UDim2.fromScale(1 / View.scale, 1 / View.scale), Parent = gui },
			{ scale }
		)
		hud = Ui.frame({ Name = "Hud", Size = UDim2.fromScale(1, 1), Parent = root })

		-- a red rim for a moment after a hit
		redness = Ui.stroke(34, Color3.fromRGB(255, 40, 40), 1) :: any
		Ui.frame({
			Name = "Hurt",
			Position = UDim2.fromOffset(34, 34),
			Size = UDim2.new(1, -68, 1, -68),
			Parent = hud,
		}, { redness :: any })
		red = Motion.spring(redness, 0, 1.5, 1, function(value)
			redness.Transparency = 1 - math.clamp(value, 0, 0.6)
		end)

		-- upright the top bar's height belongs to Roblox's buttons, so everything starts below it
		local top = if View.upright then View.top else 0
		local wide, tall = if View.compact then 430 else 480, if View.compact then 40 else 36
		health = Ui.bar(Theme.level.ok, {
			Name = "Health",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 14, 0, top + 14),
			Size = UDim2.fromOffset(wide, tall),
			Parent = hud,
		}, if View.compact then 25 else 22)
		Icons.at("heart", 58, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, -8, 0.5, 0),
			ZIndex = 5,
			Parent = health.root,
		})
		local row = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, top + tall + 26),
			Size = UDim2.fromOffset(500, 36),
			Parent = hud,
		}, { Ui.list("x", 10, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
		waveLabel = pill(1, "Wave 1", Theme.soilDark, row)
		scoreLabel = pill(2, "0", Theme.soilDark, row)
		scoreLabel.TextColor3 = Theme.spark
		timeLabel = pill(3, "0:00", Theme.soilDark, row)
		swarmLabel = pill(4, "", Theme.soilDark, row)

		Ui.button("II", "bark", {
			Name = "Pause",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -16, 0, 14),
			Size = UDim2.fromOffset(View.touch, View.touch),
			TextSize = 28,
			Selectable = false,
			Parent = hud,
		}, pressed.pause)

		shelf = Ui.frame({
			Name = "Upgrades",
			Position = UDim2.fromOffset(16, if View.upright then top + tall + 116 else View.top + 14),
			Size = UDim2.fromOffset(300, 160),
			Parent = hud,
		}, { Ui.grid(UDim2.fromOffset(50, 50), 6) })

		-- the dash button lies over Roblox's jump button, bigger than it, and the ability beside it under the same thumb
		local touch = View.jumpSize > 0
		local size = if touch then math.max(118, View.jumpSize * 1.5 / View.scale) else 104
		local x = if touch then -View.jumpSize * 1.02 / View.scale - 16 else -92
		local y = if touch then -View.jumpSize * 0.85 / View.scale - 16 else -96
		local pad = Pointer.kind() == "gamepad"
		dash = round({
			name = "Dash",
			icon = "speed",
			lit = true,
			size = size,
			position = UDim2.new(1, x, 1, y),
			text = if touch then "Dash" elseif pad then "Dash (A)" else "Dash [Space]",
			big = touch,
			press = pressed.dash,
		})
		power = round({
			name = "Ability",
			icon = ability.icon,
			lit = false,
			size = size * 1.05,
			position = if touch
				then UDim2.new(1, x - size * 1.02, 1, y - size * 0.32)
				else UDim2.new(1, x - size - 70, 1, y),
			text = if touch then ability.name elseif pad then `{ability.name} (X)` else `{ability.name} [E]`,
			big = touch,
			press = pressed.cast,
		})

		local bannerScale = Instance.new("UIScale")
		bannerTitle = Ui.title("", if View.compact then 78 else 84, "gold", {
			Size = UDim2.new(1, 0, 0, 92),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 6)
		bannerText = Ui.fit("", if View.compact then 34 else 32, {
			Position = UDim2.fromOffset(0, 92),
			Size = UDim2.new(1, 0, 0, 42),
			TextXAlignment = Enum.TextXAlignment.Center,
		}, 3.5)
		bannerBox = Ui.frame({
			Name = "Banner",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.31),
			Size = UDim2.fromOffset(if View.upright then View.width - 40 else 820, 140),
			Visible = false,
			Parent = hud,
		}, { bannerScale :: any, bannerTitle, bannerText })
		bannerPop = Motion.spring(bannerBox, 1, 2.8, 0.45, function(value)
			bannerScale.Scale = math.max(0.01, value)
			bannerBox.Visible = value > 0.05
		end)
		bannerPop.set(0)

		newsLabel = Ui.fit("", 24, {
			Name = "News",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, top + tall + 70),
			Size = UDim2.fromOffset(560, 30),
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
			Parent = hud,
		}, 3)
		local waitText: TextLabel
		waitLabel, waitText = Ui.pill("Waiting for the connection...", 28, Theme.soilDark, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.55),
			Visible = false,
			Parent = hud,
		})
		waitText.TextColor3 = Theme.spark
	end

	local function news(kind: string, text: string)
		newsLabel.Text = text
		newsLabel.TextColor3 = if kind == "bad" then Theme.bad else Theme.text
		newsLabel.Visible = true
		newsUntil = os.clock() + NEWS
	end

	local function update(s: Logic.State)
		local hero, clock = s.hero, os.clock()
		if shown.hp ~= hero.hp or shown.most ~= hero.most then
			shown.hp, shown.most = hero.hp, hero.most
			local share = hero.hp / hero.most
			health.set(share, `{Format.short(math.ceil(hero.hp))} / {Format.short(math.ceil(hero.most))}`)
			health.setColor(
				if share > 0.55
					then Theme.level.ok
					elseif share > 0.28 then Theme.level.near
					else Theme.level.full
			)
		end
		if shown.wave ~= s.wave then
			shown.wave = s.wave
			waveLabel.Text = `Wave {s.wave}`
		end
		local up, all = 0, 0
		for _, ant in s.ants do
			all += if ant.till == 0 then 1 else 0
			up += if ant.down then 0 else 1
		end
		if shown.swarm ~= up * 100 + all then
			shown.swarm = up * 100 + all
			swarmLabel.Text = `Army {up}/{all}`
			swarmLabel.TextColor3 = if up == 0 then Theme.bad else Theme.text;
			(swarmLabel.Parent :: Frame).Visible = all > 0
		end
		if shown.score ~= s.score then
			shown.score = s.score
			scoreLabel.Text = Format.commas(s.score)
		end
		local second = s.tick // Config.TICKS
		if shown.second ~= second then
			shown.second = second
			timeLabel.Text = string.format("%d:%02d", second // 60, second % 60)
		end
		drain(dash, (hero.dashAt - s.tick) / (hero.dashRest + Config.hero.dash))
		drain(power, (hero.castAt - s.tick) / hero.castRest)
		local ups = ""
		for _, upgrade in Config.upgrades do
			ups ..= `{s.ups[upgrade.id] or 0},`
		end
		if shown.ups ~= ups then
			shown.ups = ups
			Ui.clear(shelf)
			for i, upgrade in Config.upgrades do
				local count = s.ups[upgrade.id]
				if count and upgrade.id ~= "meal" then
					local icon = Icons.at(upgrade.icon, 50, { LayoutOrder = i, Parent = shelf })
					if count > 1 then
						Ui.label(tostring(count), 24, {
							AnchorPoint = Vector2.new(1, 1),
							Position = UDim2.fromScale(1, 1),
							Size = UDim2.fromOffset(30, 24),
							TextXAlignment = Enum.TextXAlignment.Right,
							ZIndex = 4,
							Parent = icon,
						}, 3)
					end
				end
			end
		end
		if bannerUntil > 0 and clock > bannerUntil then
			bannerUntil = 0
			bannerPop.to(0)
		end
		if newsLabel.Visible and clock > newsUntil then
			newsLabel.Visible = false
		end
	end

	---------------------------------------------------------------- the choice between waves

	local function cards(offer: { string }, ups: { [string]: number })
		clear()
		again = function()
			cards(offer, ups)
		end
		local from = os.clock()
		local width, height = if View.compact then 270 else 262, if View.compact then 306 else 320
		local across = View.upright -- one under the other, each with its picture at the left
		if across then
			width, height = 580, 190
			shelf.Visible = false -- the cards need its place, and say the levels themselves
		end
		local gap = 24
		local whole = if across then #offer * (height + gap) - gap else height
		local shade = Ui.frame({
			Name = "Cards",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.ink,
			BackgroundTransparency = 0.5,
			Active = true,
			ZIndex = 20,
			Parent = root,
		})
		panel = shade
		Ui.floor(shade) -- the fight's own buttons lie under it
		Ui.fit("Pick an upgrade!", 52, {
			TextColor3 = Theme.light,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 0.53, -whole / 2 - 14),
			Size = UDim2.fromOffset(if across then 600 else 700, 62),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = shade,
		})
		local row = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.53),
			Size = UDim2.fromOffset(if across then width else #offer * (width + gap), whole),
			Parent = shade,
		}, {
			Ui.list(
				if across then "y" else "x",
				gap,
				{ HorizontalAlignment = Enum.HorizontalAlignment.Center }
			),
		})
		local inks = { "Legendary", "Rare", "Epic" }
		local first: TextButton? = nil
		for i, id in offer do
			local upgrade = Config.byUpgrade[id]
			local have = ups[id] or 0
			local button, body = Ui.pressable({
				Name = "Card" .. i,
				LayoutOrder = i,
				Size = UDim2.fromOffset(width, height),
				Parent = row,
			}, function()
				if os.clock() - from >= CARD_PAUSE then
					pressed.choose(i)
				end
			end)
			local EDGE = 17
			local inner = if across then 170 else width - EDGE * 2
			local label = Art.label(inks[i], { Name = "Face", Size = UDim2.fromScale(1, 1), Parent = body })
			local tall = height - EDGE * 2 - (if across then 0 else 134)
			local left, under = EDGE, EDGE + tall
			local room = inner
			if across then
				left, under = EDGE + inner + 16, EDGE + 8
				room = width - left - EDGE
			end
			local print = Art.print(inks[i], inner, tall, 36, {
				Position = UDim2.fromOffset(EDGE, EDGE),
				ZIndex = 2,
				Parent = label.root,
			})
			Icons.view(upgrade.icon, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromOffset(EDGE + inner / 2, EDGE + tall - 8),
				Size = UDim2.fromOffset(tall - 16, tall - 16),
				ZIndex = 3,
				Parent = label.root,
			}, 0.05)
			local function line(text: string, size: number, y: number, h: number, color: Color3)
				Ui.fit(text, size, {
					Position = UDim2.fromOffset(left, under + y),
					Size = UDim2.fromOffset(room, h),
					TextColor3 = color,
					TextXAlignment = Enum.TextXAlignment.Center,
					ZIndex = 3,
					Parent = label.root,
				})
			end
			line(upgrade.name, 34, 6, 40, label.ink)
			line(upgrade.desc, 24, 46, 58, Theme.ink)
			if upgrade.id ~= "meal" then
				line(if have == 0 then "New!" else `Level {have + 1}`, 23, 104, 28, Theme.labelRed)
			end
			if Pointer.kind() == "mouse" then
				Ui.fit(tostring(i), 24, {
					Name = "Key",
					Size = UDim2.fromOffset(32, 32),
					BackgroundColor3 = label.ink,
					BackgroundTransparency = 0,
					TextColor3 = Theme.label,
					TextXAlignment = Enum.TextXAlignment.Center,
					ZIndex = 5,
					Parent = print,
				})
			end
			Motion.arrive(body, Vector2.new(0, 90), i * 0.06)
			first = first or button
		end
		Bridge.sound:Fire("open")
		if UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1 then
			GuiService.SelectedObject = first :: any
		end
	end

	---------------------------------------------------------------- pause and result

	local function paused()
		clear()
		again = paused
		local body, footer, close, ink = Popups.dialog(root, "Taking a breath", "clock", 74, nil, {
			back = pressed.resume,
		})
		closePanel = close
		Ui.body("If you leave now, you still get the Amber for your wave.", 26, {
			Size = UDim2.fromScale(1, 1),
			TextColor3 = ink,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			Parent = body,
		})
		local size = UDim2.fromOffset(220, View.touch)
		Ui.button("Leave", "berry", { LayoutOrder = 1, Size = size, Parent = footer }, pressed.leave)
		Popups.selectOnGamepad(
			Ui.button(
				"Keep going",
				"print",
				{ LayoutOrder = 2, Size = size, Parent = footer },
				pressed.resume
			)
		)
	end

	local function result(o: Outcome)
		clear()
		local counted = false
		local function show()
			local title = if o.record and o.score > 0 then "New record!" else "Well fought!"
			local body, footer, close, ink = Popups.dialog(root, title, "mandibles", 262, nil, {
				width = if View.upright then 600 else 640,
				at = Vector2.new(0.5, 0.35),
				spin = 0.012,
				firm = true,
				back = pressed.leave,
			})
			closePanel = close
			local line = Ui.fit(`Wave {o.wave}   ·   {o.kills} beaten   ·   {Format.time(o.seconds)}`, 26, {
				Position = UDim2.fromOffset(0, 0),
				Size = UDim2.new(1, 0, 0, 32),
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = body,
			})
			line.TextColor3 = ink
			local score = Ui.fit("0", 78, {
				TextColor3 = ink,
				Position = UDim2.fromOffset(0, 32),
				Size = UDim2.new(1, 0, 0, 82),
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = body,
			})
			local label = Art.label("Legendary", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 118),
				Size = UDim2.fromOffset(340, 70),
				Parent = body,
			}, true)
			local prize = label.root
			Icons.at("amber", 58, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, 48, 0.5, 0),
				ZIndex = 4,
				Parent = prize,
			})
			local amber = Ui.fit("+0 Amber", 40, {
				TextColor3 = label.ink,
				Position = UDim2.fromOffset(92, 8),
				Size = UDim2.new(1, -112, 1, -16),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 4,
				Parent = prize,
			})
			Ui.fit(Screen.verdict(o), 24, {
				TextColor3 = Theme.ink,
				Position = UDim2.fromOffset(0, 194),
				Size = UDim2.new(1, 0, 0, 30),
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = body,
			})
			local records = `Your best: {Format.commas(math.max(o.score, State.me.trial.score))}`
			local dim = Ui.fit(records, 22, {
				Name = "Records",
				Position = UDim2.fromOffset(0, 226),
				Size = UDim2.new(1, 0, 0, 28),
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = body,
			})
			dim.TextColor3 = ink
			if counted then
				score.Text, amber.Text = Format.commas(o.score), `+{o.amber} Amber`
			else
				counted = true
				Motion.roll(score, 0, o.score, 1.1, function(value)
					score.Text = Format.commas(value)
				end)
				task.delay(if Motion.still() then 0 else 0.9, function()
					Motion.roll(amber, 0, o.amber, 0.7, function(value)
						amber.Text = `+{math.floor(value + 0.5)} Amber`
					end)
					if o.amber > 0 and amber.Parent then
						Bridge.sound:Fire(if o.record then "queen" else "reward")
						Motion.burst(prize, Theme.spark)
					end
				end)
			end
			local ready = State.me.minigames.ready.last_ant or Clock.now() + Minigames.byId.last_ant.cooldown
			local wait = math.max(0, ready - Clock.now())
			Ui.fit(`Ready again in {Format.time(math.ceil(wait / 60) * 60)}`, 24, {
				Name = "Again",
				TextColor3 = Theme.ink,
				LayoutOrder = 1,
				Size = UDim2.fromOffset(330, View.touch),
				Parent = footer,
			})
			Popups.selectOnGamepad(Ui.button("Leave", "print", {
				Name = "Leave",
				LayoutOrder = 2,
				Size = UDim2.fromOffset(220, View.touch),
				Parent = footer,
			}, pressed.leave))
		end
		again = show
		hud.Visible = false
		show()
	end

	----------------------------------------------------------------

	View.update(gui.AbsoluteSize)
	build()
	local ticket = 0
	local turned = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		ticket += 1
		local mine = ticket
		task.delay(0.25, function()
			if mine ~= ticket or not gui.Parent then
				return
			end
			View.update(gui.AbsoluteSize)
			if builtFor ~= View.scale then
				local show, alone = again, not hud.Visible
				clear()
				build()
				hud.Visible = not alone
				if show then
					again = show
					show()
				end
			end
		end)
	end)

	return {
		update = update,
		hurt = function(amount)
			red.set(math.min(0.6, 0.25 + amount * 1.6))
			red.to(0)
		end,
		banner = function(title, text)
			bannerTitle.Text, bannerText.Text = title, text or ""
			bannerPop.set(0.3)
			bannerPop.to(1)
			bannerUntil = os.clock() + (if text then 2.6 else 1.4)
		end,
		cards = cards,
		paused = paused,
		result = result,
		clear = function()
			clear()
			hud.Visible = true
		end,
		news = news,
		waiting = function(on)
			if waitLabel.Visible ~= on then
				waitLabel.Visible = on
			end
		end,
		curtain = curtain.set,
		destroy = function()
			clear()
			turned:Disconnect()
			gui:Destroy()
			curtain.destroy()
		end,
	}
end
return Screen
