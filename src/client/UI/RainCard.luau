--!strict
-- The counter of the Amber Rain at the top of the screen: own tokens, the yard's goal, the time and the best collectors.
-- And the card at the end, where the tokens turn into Amber.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Types = require(Shared.Types)
local Rain = require(Shared.Config.Rain)
local Logic = require(Shared.Logic.Rain)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local State = require(Client.State)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Popups = require(script.Parent.Popups)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local View = require(script.Parent.View)

export type Over = {
	tokens: number,
	amber: number,
	bonus: number,
	total: number,
	goal: number,
	top: { Types.RainRow },
}
local WIDE, TALL = 430, 120
local SHOUT = 2.2 -- seconds
local STAY = 14 -- seconds the card at the end waits to be closed
local MEDALS = { "1st", "2nd", "3rd" }

local RainCard = {}
type Showing = {
	gui: ScreenGui,
	scale: number,
	own: TextLabel,
	pop: UIScale,
	combo: TextLabel,
	time: TextLabel,
	fill: Frame,
	goal: TextLabel,
	names: TextLabel,
	worth: TextLabel,
	shout: TextLabel,
	shoutPop: UIScale,
}
local showing: Showing? = nil
local ends, tokens, streak, shoutedAt, shouted = 0, 0, 0, -100, ""

local function names(rows: { Types.RainRow }): string
	local out = {}
	for i, row in rows do
		table.insert(out, `{i}. {string.sub(row.name, 1, 8)} {row.tokens}`)
	end
	return table.concat(out, "   ")
end

local function build(): Showing
	local gui = Instance.new("ScreenGui")
	gui.Name = "RainCard"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2 -- over the counters, under every window
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local zoom = Instance.new("UIScale")
	zoom.Scale = View.scale
	local layer = Ui.frame(
		{ Name = "Root", Size = UDim2.fromScale(1 / View.scale, 1 / View.scale), Parent = gui },
		{ zoom }
	)
	local top = View.top + (if View.compact then 84 else 118) -- under the next goal
	local card = Ui.frame({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, top),
		Size = UDim2.fromOffset(WIDE, TALL),
		BackgroundColor3 = Theme.soilDark,
		BackgroundTransparency = 0.2,
		Parent = layer,
	}, { Ui.corner(18), Ui.stroke(4, Theme.tones.honey.face) })
	Icons.view("token", { -- not a gem: these are tokens, and become Amber only at the end
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(18, 32),
		Size = UDim2.fromOffset(76, 76),
		ZIndex = 3,
		Parent = card,
	}, 0.08)
	local pop = Instance.new("UIScale")
	local own = Ui.title("0", 40, "gold", {
		Name = "Own",
		Position = UDim2.fromOffset(58, 6),
		Size = UDim2.fromOffset(100, 46),
		Parent = card,
	}, 4)
	pop.Parent = own
	local combo = Ui.label("", 24, {
		Name = "Combo",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(-64, 74),
		Size = UDim2.fromOffset(60, 30),
		TextColor3 = Theme.spark,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = card,
	}, 3)
	local time = Ui.label("", 26, {
		Name = "Time",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 13),
		Size = UDim2.fromOffset(66, 32),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = card,
	}, 3)
	local fill = Ui.frame(
		{ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.tones.honey.face },
		{ Ui.round() }
	)
	local goal = Ui.label("", 18, {
		Name = "Goal",
		Position = UDim2.fromOffset(4, 0),
		Size = UDim2.new(1, -8, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	}, 2.5)
	Ui.frame({
		Name = "Bar",
		Position = UDim2.fromOffset(164, 15),
		Size = UDim2.fromOffset(180, 28),
		BackgroundColor3 = Theme.ink,
		Parent = card,
	}, { Ui.round(), Ui.stroke(2), fill, goal })
	local best = Ui.label("", 19, {
		Name = "Best",
		Position = UDim2.fromOffset(14, 57),
		Size = UDim2.new(1, -28, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = card,
	}, 2.5)
	local worth = Ui.fit("", 20, {
		Name = "Worth",
		Position = UDim2.fromOffset(14, 86),
		Size = UDim2.new(1, -28, 0, 28),
		TextColor3 = Theme.spark,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = card,
	}, 2.5)
	local shoutPop = Instance.new("UIScale")
	local shout = Ui.title("", 58, "gold", {
		Name = "Shout",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, top + TALL + 52),
		Size = UDim2.fromOffset(760, 70),
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Parent = layer,
	}, 6)
	shoutPop.Parent = shout
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	return {
		gui = gui,
		scale = View.scale,
		own = own,
		pop = pop,
		combo = combo,
		time = time,
		fill = fill,
		goal = goal,
		names = best,
		worth = worth,
		shout = shout,
		shoutPop = shoutPop,
	}
end

-- What the tokens are worth so far, and how many make the next Amber: running on pays.
function RainCard.worth(count: number): string
	local amber = Logic.amber(count)
	return if count <= 0
		then "More tokens, more Amber!"
		elseif amber >= Rain.pay.most then `{amber} Amber! That is the most!`
		else `{amber} Amber so far. Next at {Format.commas(Logic.tokens(amber + 1))} tokens`
end

local function write(s: Showing)
	s.own.Text = Format.commas(tokens)
	s.worth.Text = RainCard.worth(tokens)
	s.combo.Text = if streak >= 5 then `x{streak}` else ""
	local left = math.max(0, ends - Clock.now())
	s.time.Text = Format.time(left)
	s.time.TextColor3 = if left < 32 then Theme.spark else Theme.white
	local rain = State.world.rain
	if rain then
		local done = rain.total >= rain.goal
		s.fill.Size = UDim2.fromScale(math.clamp(rain.total / rain.goal, 0, 1), 1)
		s.fill.Visible = rain.total > rain.goal * 0.05
		s.fill.BackgroundColor3 = if done then Theme.tones.leaf.face else Theme.tones.honey.face
		s.goal.Text = if done then `Goal! +{Rain.pay.bonus} Amber` else `Yard {rain.total}/{rain.goal}`
		s.names.Text = if #rain.top > 0 then names(rain.top) else "Run over the tokens!"
	end
	local since = os.clock() - shoutedAt
	s.shout.Visible = since < SHOUT
	if since < SHOUT then
		s.shout.Text = shouted
	end
end

function RainCard.show(endsAt: number)
	RainCard.hide()
	ends, tokens, streak = endsAt, 0, 0
	local mark = {}
	RainCard.mark = mark
	task.spawn(function()
		while RainCard.mark == mark do
			-- away in a minigame, still learning, or a window is open: it would only be in the way
			local wanted = not Calm.away and not Calm.learning() and not Calm.covered()
			local s = showing
			if s and s.scale ~= View.scale then -- the phone was turned
				s.gui:Destroy()
				s, showing = nil, nil
			end
			if wanted and not s then
				s = build()
				showing = s
			end
			if s then
				s.gui.Enabled = wanted
				write(s)
			end
			task.wait(0.2)
		end
	end)
end
RainCard.mark = nil :: any

function RainCard.hide()
	RainCard.mark = nil
	if showing then
		showing.gui:Destroy()
		showing = nil
	end
end

function RainCard.count(own: number, combo: number)
	local more = own > tokens
	tokens, streak = own, combo
	local s = showing
	if s then
		s.own.Text = Format.commas(own)
		if more and not Motion.still() then
			s.pop.Scale = 1.25
			Ui.tween(s.pop, 0.18, { Scale = 1 })
		end
	end
end

function RainCard.shout(text: string)
	shouted, shoutedAt = text, os.clock()
	local s = showing
	if s and not Motion.still() then
		s.shoutPop.Scale = 0.4
		Ui.tween(s.shoutPop, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

-- The tokens run down while the Amber runs up.
function RainCard.result(layer: Instance, over: Over)
	local reached = over.total >= over.goal
	local body, footer, close = Popups.dialog(layer, "Amber Rain", "amber", 238)
	local function big(icon: string?, name: string, x: number, flow: string): TextLabel
		if icon then
			Icons.view(icon, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(x, -44, 0, 44),
				Size = UDim2.fromOffset(72, 72),
				Parent = body,
			}, 0.08)
		end
		Ui.label(name, 21, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(x, 0, 0, 70),
			Size = UDim2.new(0.5, -20, 0, 28),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = body,
		}, 2.5)
		return Ui.title("0", 58, flow, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(x, if icon then 20 else 0, 0, 10),
			Size = UDim2.new(0.5, if icon then -120 else -20, 0, 62),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = body,
		}, 5)
	end
	local coins = big("token", "Tokens", 0.25, "silver")
	coins.Name = "Tokens"
	local gems = big("amber", "Amber", 0.75, "gold")
	gems.Name = "Gems"
	Ui.label("=", 44, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, -16, 0, 18),
		Size = UDim2.fromOffset(40, 50),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = body,
	}, 3.5)
	Ui.label(
		if reached and over.bonus > 0
			then `The yard reached its goal: +{over.bonus} Amber`
			else `The yard collected {over.total} of {over.goal}`,
		23,
		{
			Name = "Yard",
			Position = UDim2.fromOffset(0, 110),
			Size = UDim2.new(1, 0, 0, 32),
			TextColor3 = if reached then Theme.spark else Theme.white,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = body,
		},
		2.5
	)
	local me = tostring((Players.LocalPlayer :: Player).UserId)
	for i, row in over.top do
		Ui.label(`{MEDALS[i]}  {row.name}  {Format.commas(row.tokens)}`, 23, {
			Name = "Row" .. i,
			Position = UDim2.fromOffset(0, 116 + i * 30),
			Size = UDim2.new(1, 0, 0, 30),
			TextColor3 = if row.id == me then Theme.spark else Theme.white,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = body,
		}, 2.5)
	end
	coins.Text = Format.commas(over.tokens)
	task.spawn(function()
		task.wait(0.7)
		local said = 0
		Motion.roll(body, 0, 1, 1.8, function(share)
			coins.Text = Format.commas(math.floor(over.tokens * (1 - share) + 0.5))
			local now = math.floor((over.amber + over.bonus) * share + 0.5)
			gems.Text = `+{now}`
			if now > said then
				said = now
				Bridge.sound:Fire(if share >= 1 then "amberget" else "coin", 1 + share * 0.8)
			end
			if share >= 1 then
				coins.Text = Format.commas(over.tokens)
				Motion.burst(gems, Theme.spark, 30)
			end
		end)
	end)
	Popups.selectOnGamepad(Ui.button("Yay!", "leaf", {
		Name = "Glint",
		Size = UDim2.fromOffset(230, View.touch),
		Parent = footer,
	}, close))
	task.delay(STAY, close)
end
return RainCard
