--!strict
-- The card before a fight: which queen to send in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local UI = Client.UI
local Config = require(Shared.Config.Trial)
local Queens = require(Shared.Config.Queens)
local Logic = require(Shared.Logic.Trial)
local State = require(Client.State)
local Cards = require(UI.Cards)
local Icons = require(UI.Icons)
local Popups = require(UI.Popups)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)

local Door = {}
local close: (() -> ())? = nil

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
	local mine = Door.court(State.me)
	if #mine == 0 then
		Ui.label(
			"You have no queen yet, so she helps you today. Get a queen of your own and she can fight here too!",
			25,
			{
				Name = "Lent",
				Position = UDim2.fromOffset(10, side + 18),
				Size = UDim2.new(1, -20, 0, 80),
				TextWrapped = true,
				TextTruncate = Enum.TextTruncate.None,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Theme.spark,
				Parent = body,
			},
			2.5
		)
	end
	local row = Ui.scroll({
		Name = "Court",
		Position = UDim2.fromOffset(0, side + 10),
		Size = UDim2.new(1, 0, 0, 94),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 6,
		Visible = #mine > 0,
		Parent = body,
	}, { Ui.list("x", 10), Ui.pad(5, 6, 9, 6) })
	for i, id in mine do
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
			then "You have no soldiers yet, so three ants help. Your own army gets much further!"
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
	local chosen = Door.court(State.me)[1] or Config.LENT
	local drop: (() -> ())? = nil
	local function shut()
		if drop then
			drop()
		end
		close, drop = nil, nil
		gui:Destroy()
	end
	close = shut
	local body, footer, fold = Popups.dialog(root, Config.NAME, "trial", 316, nil, { width = 680 })
	drop = fold
	local size = UDim2.fromOffset(220, View.touch)
	Ui.button("Not now", "bark", { Name = "Back", LayoutOrder = 1, Size = size, Parent = footer }, shut)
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
			"Fight!",
			"leaf",
			{ Name = "Glint", LayoutOrder = 2, Size = size, Parent = footer },
			function()
				shut()
				enter(chosen)
			end
		)
	)
end
return Door
