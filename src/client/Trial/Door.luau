--!strict
-- The card at the mound: whom to send in, or why nobody can go in now.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local UI = Client.UI
local Config = require(Shared.Config.Trial)
local Queens = require(Shared.Config.Queens)
local Logic = require(Shared.Logic.Trial)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Cards = require(UI.Cards)
local Icons = require(UI.Icons)
local Popups = require(UI.Popups)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)

type Mode = "closed" | "used" | "queenless" | "ready"
local Door = {}
local close: (() -> ())? = nil

local function mode(): Mode
	local trial = State.world.trial
	if trial.opening == State.me.trial.opening then
		return "used"
	elseif not trial.open then
		return "closed"
	elseif next(State.me.queens.owned) == nil then
		return "queenless"
	end
	return "ready"
end

-- The queens a player has, the best first: crowned before uncrowned, then the rarest.
function Door.court(me: { queens: any }): { string }
	local ids: { string } = {}
	local worth: { [string]: number } = {}
	for i, queen in Queens.list do
		if me.queens.owned[queen.id] then
			table.insert(ids, queen.id)
			worth[queen.id] = i + (if table.find(me.queens.equipped, queen.id) then 100 else 0)
		end
	end
	table.sort(ids, function(a, b)
		return worth[a] > worth[b]
	end)
	return ids
end

local function message(body: Frame, icon: string, title: string, text: string): TextLabel
	Icons.view(icon, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(130, 130),
		Parent = body,
	}, 0.07)
	Ui.fit(title, 36, {
		Name = "Headline",
		Position = UDim2.fromOffset(0, 136),
		Size = UDim2.new(1, 0, 0, 42),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = body,
	}, 3.5)
	return Ui.label(text, 26, {
		Position = UDim2.fromOffset(20, 182),
		Size = UDim2.new(1, -40, 0, 64),
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = body,
	}, 2.5)
end

local function picker(body: Frame, chosen: string, choose: (string) -> ())
	local queen, ability = Queens.byId[chosen], Config.abilities[chosen]
	local tint = Cards.tint(queen.rarity)
	local side = 170
	Ui.frame({
		Name = "Portrait",
		Size = UDim2.fromOffset(side, side),
		BackgroundColor3 = Theme.white,
		Parent = body,
	}, {
		Ui.corner(20),
		Ui.stroke(4),
		Ui.gradient(Ui.shade(tint, 0.2), Ui.shade(tint, -0.45)),
		Icons.queen(chosen, {
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.new(1, -12, 1, -12),
			ZIndex = 2,
		}),
	})
	local left = side + 20
	Ui.fit(`{queen.name}, {queen.title}`, 34, {
		Position = UDim2.fromOffset(left, 0),
		Size = UDim2.new(1, -left, 0, 40),
		TextColor3 = Ui.shade(tint, 0.55),
		Parent = body,
	}, 3.5)
	Icons.at(ability.icon, 58, { Position = UDim2.fromOffset(left, 48), Parent = body })
	Ui.fit(ability.name, 30, {
		Name = "Ability",
		Position = UDim2.fromOffset(left + 68, 58),
		Size = UDim2.new(1, -left - 68, 0, 36),
		TextColor3 = Theme.spark,
		Parent = body,
	}, 3)
	Ui.label(ability.text, 24, {
		Position = UDim2.fromOffset(left, 108),
		Size = UDim2.new(1, -left, 0, 62),
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = body,
	}, 2.5)
	local row = Ui.scroll({
		Name = "Court",
		Position = UDim2.fromOffset(0, side + 10),
		Size = UDim2.new(1, 0, 0, 94),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 6,
		Parent = body,
	}, { Ui.list("x", 10), Ui.pad(5, 6, 9, 6) })
	for i, id in Door.court(State.me) do
		local color = Cards.tint(Queens.byId[id].rarity)
		local _, tile = Ui.pressable({
			Name = id,
			LayoutOrder = i,
			Size = UDim2.fromOffset(80, 78),
			Parent = row,
		}, function()
			choose(id)
		end)
		Ui.frame({
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.white,
			Parent = tile,
		}, {
			Ui.corner(14),
			if id == chosen then Ui.stroke(5, Theme.spark) else Ui.stroke(3),
			Ui.gradient(Ui.shade(color, 0.1), Ui.shade(color, -0.45)),
			Icons.queen(id, { Size = UDim2.fromScale(1, 1), ZIndex = 2 }),
		})
	end
	local start = Logic.standing(State.me.derived.power)
	Ui.fit(
		if State.me.derived.power <= 0
			then "You have no soldiers yet. An army beside her gets you much further!"
			elseif start > 1 then `Your army is strong: it starts in wave {start}. The stronger, the further!`
			else "Copies of your soldiers fight beside her. A stronger army gets further!",
		22,
		{
			Name = "Army",
			Position = UDim2.fromOffset(0, side + 108),
			Size = UDim2.new(1, 0, 0, 28),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = body,
		},
		2
	)
end

-- `enter` gets the queen to go in with.
function Door.open(enter: (string) -> ())
	if close then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "TrialDoor"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	View.update(gui.AbsoluteSize)
	local scale = Instance.new("UIScale")
	scale.Scale = View.scale
	local root = Ui.frame(
		{ Name = "Root", Size = UDim2.fromScale(1 / View.scale, 1 / View.scale), Parent = gui },
		{ scale }
	)
	local chosen: string = Door.court(State.me)[1]
	local shown: Mode? = nil
	local drop: (() -> ())? = nil
	local countdown: TextLabel? = nil
	local function shut()
		if drop then
			drop()
		end
		close, drop = nil, nil
		gui:Destroy()
	end
	close = shut
	local show: (Mode) -> ()
	function show(now: Mode)
		if drop then
			drop()
		end
		shown, countdown = now, nil
		local body, footer, fold = Popups.dialog(
			root,
			Config.NAME,
			"trial",
			if now == "ready" then 316 else 250,
			nil,
			{ width = 680 }
		)
		drop = fold
		local size = UDim2.fromOffset(220, View.touch)
		local back = Ui.button(
			if now == "ready" or now == "queenless" then "Not now" else "Okay",
			"bark",
			{ Name = "Back", LayoutOrder = 1, Size = size, Parent = footer },
			shut
		)
		if now == "ready" then
			local function refresh()
				local row = body:FindFirstChild("Court") :: any
				local at = if row then row.CanvasPosition else nil
				Ui.clear(body)
				picker(body, chosen, function(id)
					chosen = id
					refresh()
				end)
				if at then
					(body:FindFirstChild("Court") :: any).CanvasPosition = at
				end
			end
			refresh()
			Popups.selectOnGamepad(
				Ui.button(
					"Enter",
					"leaf",
					{ Name = "Glint", LayoutOrder = 2, Size = size, Parent = footer },
					function()
						local queen = chosen
						shut()
						enter(queen)
					end
				)
			)
		elseif now == "queenless" then
			message(
				body,
				"lock",
				"You need a queen to enter",
				"Build a Queen's Court and invite one. The first visit is free!"
			)
			Popups.selectOnGamepad(
				Ui.button("Queens", "plum", { LayoutOrder = 2, Size = size, Parent = footer }, function()
					shut()
					Bridge.open:Fire("queens")
				end)
			)
		else
			local mine = State.me.trial
			countdown = message(
				body,
				if now == "used" then "amber" else "clock",
				if now == "used"
					then `You reached wave {mine.lastWave} and earned {mine.lastAmber} Amber`
					else "The mound is closed",
				""
			)
			Popups.selectOnGamepad(back)
		end
	end
	show(mode())
	task.spawn(function()
		while close == shut do
			local now = mode()
			if now ~= shown then
				chosen = chosen or Door.court(State.me)[1]
				show(now :: Mode)
			end
			if countdown then
				local wait = math.max(0, Config.again(Clock.now()) - Clock.now())
				countdown.Text = `The mound opens again in {Format.time(wait)}`
			end
			task.wait(0.5)
		end
	end)
end
return Door
