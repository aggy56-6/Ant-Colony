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
local HudParts = require(script.Parent.HudParts)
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
local WIDE, TALL = 372, 150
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
	-- at the left, under what runs out: the middle stays free for the rain itself
	local measures = HudParts.measure()
	local top = measures.ceiling + (if View.upright then 160 elseif View.compact then 92 else 64)
	local card = Ui.frame({
		Name = "Card",
		Position = UDim2.fromOffset(if View.compact then 100 else 14, top), -- a phone has its menus at the edge
		Size = UDim2.fromOffset(WIDE, TALL),
		Parent = layer,
	}, { Ui.slab(Theme.ink, 7) })
	Icons.view("token", { -- not a gem: these are tokens, and become Amber only at the end
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.fromOffset(46, 46),
		ZIndex = 3,
		Parent = card,
	}, 0.08)
	local pop = Instance.new("UIScale")
	local own = Ui.fit("0", 38, {
		Name = "Own",
		Position = UDim2.fromOffset(62, 8),
		Size = UDim2.fromOffset(116, 42),
		TextColor3 = Theme.light,
		Parent = card,
	})
	pop.Parent = own
	local combo = Ui.label("", 24, {
		Name = "Combo",
		Position = UDim2.fromOffset(184, 14),
		Size = UDim2.fromOffset(80, 30),
		TextColor3 = Theme.amber,
		Parent = card,
	})
	local time = Ui.label("", 24, {
		Name = "Time",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 13),
		Size = UDim2.fromOffset(90, 32),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = card,
	})
	local fill = Ui.frame({ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.rust })
	local goal = Ui.label("", 18, {
		Name = "Goal",
		Position = UDim2.fromOffset(4, 0),
		Size = UDim2.new(1, -8, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	Ui.frame({
		Name = "Bar",
		Position = UDim2.fromOffset(12, 56),
		Size = UDim2.new(1, -24, 0, 26),
		BackgroundColor3 = Theme.paperEdge,
		Parent = card,
	}, { fill :: GuiObject, goal })
	local best = Ui.fit("", 18, {
		Name = "Best",
		Position = UDim2.fromOffset(12, 88),
		Size = UDim2.new(1, -24, 0, 26),
		TextColor3 = Theme.textDim,
		Parent = card,
	})
	local worth = Ui.fit("", 19, {
		Name = "Worth",
		Position = UDim2.fromOffset(12, 116),
		Size = UDim2.new(1, -24, 0, 26),
		TextColor3 = Theme.amber,
		Parent = card,
	})
	local shoutPop = Instance.new("UIScale")
	local shout = Ui.fit("", 58, {
		TextColor3 = Theme.light,
		Name = "Shout",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(
			0.5,
			0,
			0,
			measures.ceiling + measures.goal + (if View.upright then 260 else 70)
		),
		Size = UDim2.fromOffset(math.min(760, View.width - 30), 70),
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
	s.time.TextColor3 = if left < 32 then Theme.bad else Theme.light
	local rain = State.world.rain
	if rain then
		local done = rain.total >= rain.goal
		s.fill.Size = UDim2.fromScale(math.clamp(rain.total / rain.goal, 0, 1), 1)
		s.fill.Visible = rain.total > rain.goal * 0.05
		s.fill.BackgroundColor3 = if done then Theme.tones.leaf.face else Theme.rust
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
	local body, footer, close, ink = Popups.dialog(layer, "Amber Rain", "amber", 238)
	local function big(icon: string?, name: string, x: number, color: Color3): TextLabel
		if icon then
			Icons.view(icon, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(x, -44, 0, 44),
				Size = UDim2.fromOffset(72, 72),
				Parent = body,
			}, 0.08)
		end
		Ui.label(name, 21, {
			TextColor3 = ink,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(x, 0, 0, 70),
			Size = UDim2.new(0.5, -20, 0, 28),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = body,
		})
		return Ui.fit("0", 58, {
			TextColor3 = color,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(x, if icon then 20 else 0, 0, 10),
			Size = UDim2.new(0.5, if icon then -120 else -20, 0, 62),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = body,
		})
	end
	local coins = big("token", "Tokens", 0.25, ink)
	coins.Name = "Tokens"
	local gems = big("amber", "Amber", 0.75, Theme.rust)
	gems.Name = "Gems"
	Ui.label("=", 44, {
		TextColor3 = ink,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, -16, 0, 18),
		Size = UDim2.fromOffset(40, 50),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = body,
	})
	Ui.label(
		if reached and over.bonus > 0
			then `The yard reached its goal: +{over.bonus} Amber`
			else `The yard collected {over.total} of {over.goal}`,
		23,
		{
			Name = "Yard",
			Position = UDim2.fromOffset(0, 110),
			Size = UDim2.new(1, 0, 0, 32),
			TextColor3 = if reached then ink else Theme.ink,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = body,
		}
	)
	local me = tostring((Players.LocalPlayer :: Player).UserId)
	for i, row in over.top do
		Ui.label(`{MEDALS[i]}  {row.name}  {Format.commas(row.tokens)}`, 23, {
			Name = "Row" .. i,
			Position = UDim2.fromOffset(0, 116 + i * 30),
			Size = UDim2.new(1, 0, 0, 30),
			TextColor3 = if row.id == me then ink else Theme.ink,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = body,
		})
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
				Motion.burst(gems, Theme.spark)
			end
		end)
	end)
	Popups.selectOnGamepad(Ui.button("Yay!", "print", {
		Name = "Glint",
		Size = UDim2.fromOffset(230, View.touch),
		Parent = footer,
	}, close))
	task.delay(STAY, close)
end
return RainCard
