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
local Art = require(UI.Art)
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
	local side = 170
	local label = Art.label(queen.rarity, {
		Name = "Portrait",
		Size = UDim2.new(1, 0, 0, side),
		Parent = body,
	})
	local wide = 156
	Art.print(queen.rarity, wide, side - 32, 34, {
		Position = UDim2.fromOffset(16, 16),
		ZIndex = 2,
		Parent = label.root,
	})
	Icons.queen(chosen, {
		Position = UDim2.fromOffset(16, 18),
		Size = UDim2.fromOffset(wide, side - 46),
		ZIndex = 3,
		Parent = label.root,
	}, nil, wide / (side - 46))
	local left = wide + 32
	local function line(
		name: string,
		text: string,
		size: number,
		x: number,
		y: number,
		h: number,
		color: Color3
	)
		Ui.fit(text, size, {
			Name = name,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.new(1, -x - 18, 0, h),
			TextColor3 = color,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 3,
			Parent = label.root,
		})
	end
	line("Queen", `{queen.name}, {queen.title}`, 32, left, 16, 38, label.ink)
	Art.rule(label.ink, {
		Position = UDim2.fromOffset(left, 58),
		Size = UDim2.new(1, -left - 18, 0, 2),
		Parent = label.root,
	})
	Icons.at(ability.icon, 44, { Position = UDim2.fromOffset(left, 65), ZIndex = 3, Parent = label.root })
	line("Ability", ability.name, 27, left + 54, 70, 34, Theme.labelRed)
	line("Does", ability.text, 22, left, 111, 44, Theme.ink)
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
		local rarity = Queens.byId[id].rarity
		local _, tile = Ui.pressable({
			Name = id,
			LayoutOrder = i,
			Size = UDim2.fromOffset(80, 78),
			Parent = row,
		}, function()
			choose(id)
		end)
		local face = Ui.frame({
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			Parent = tile,
		}, { if id == chosen then Ui.stroke(7, Theme.labelRed) else Ui.stroke(3, Theme.ink) })
		Icons.queen(id, {
			Size = UDim2.fromScale(1, 1),
			ZIndex = 3,
			Parent = Art.print(rarity, 80, 78, 18, { Parent = face }, false),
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
			TextColor3 = Theme.ink,
			Position = UDim2.fromOffset(0, side + 108),
			Size = UDim2.new(1, 0, 0, if View.upright then 56 else 28),
			TextWrapped = View.upright,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = body,
		}
	)
end

-- `enter` gets the queen to go in with. Without a queen there is no way in.
function Door.open(enter: (string) -> ())
	local chosen = Door.court(State.me)[1]
	if close or not chosen then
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
	local drop: (() -> ())? = nil
	local function shut()
		if drop then
			drop()
		end
		close, drop = nil, nil
		gui:Destroy()
	end
	close = shut
	local body, footer, fold =
		Popups.dialog(root, Config.NAME, "trial", if View.upright then 344 else 316, nil, {
			width = if View.upright then 600 else 680,
			at = Vector2.new(0.2, 0.35),
		})
	drop = fold
	local size = UDim2.fromOffset(220, View.touch)
	Ui.button("Not now", "paper", { Name = "Back", LayoutOrder = 1, Size = size, Parent = footer }, shut)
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
			"print",
			{ Name = "Glint", LayoutOrder = 2, Size = size, Parent = footer },
			function()
				shut()
				enter(chosen)
			end
		)
	)
end
return Door
