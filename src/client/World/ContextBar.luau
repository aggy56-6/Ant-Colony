--!strict
-- The small bar shown while the player is in a world mode: what they are doing, and big buttons for touch players.
local Players = game:GetService("Players")
local Client = script.Parent.Parent
local Ui = require(Client.UI.Ui)
local Cards = require(Client.UI.Cards)
local Guide = require(Client.UI.Guide)
local Marks = require(Client.UI.Marks)
local Theme = require(Client.UI.Theme)
local View = require(Client.UI.View)
local Pointer = require(script.Parent.Pointer)

export type Action = {
	text: string,
	key: string?,
	pad: string?,
	tone: string,
	run: () -> (),
	noMouse: boolean?,
	mouseOnly: boolean?,
	mark: string?, -- see Guide.mark
	big: boolean?, -- the one thing to do: larger than usual
	wait: number?, -- seconds until it can be pressed, so that the words are read first
}

local ABOVE_HOTBAR, LOW = 132, 26
local BIG = Vector2.new(300, 84)
local ContextBar = {}
type Entry = {
	owner: string,
	text: string,
	actions: { Action },
	low: boolean?,
	rarity: string?,
	count: string?,
}
local stack: { Entry } = {} -- a mode entered from the overhead view covers its bar, then gives it back
local gui: ScreenGui? = nil
local title: TextLabel?, tally: TextLabel? = nil, nil
local marked: { [string]: { label: TextLabel, hint: string } } = {} -- the buttons with a mark, by it
local kind = ""

function ContextBar.setTitle(owner: string, text: string)
	local top = stack[#stack]
	if top and top.owner == owner and title then
		top.text = text
		title.Text = text
	end
end

-- Another word on the button with this mark: what it does right now.
function ContextBar.setAction(owner: string, mark: string, text: string)
	local top = stack[#stack]
	if not top or top.owner ~= owner then
		return
	end
	for _, action in top.actions do
		if action.mark == mark then
			action.text = text
		end
	end
	local button = marked[mark]
	if button then
		button.label.Text = text .. button.hint
	end
end

-- How many soldiers are left, on a card of its own before the words.
function ContextBar.setCount(owner: string, count: string)
	local top = stack[#stack]
	if top and top.owner == owner and top.count and tally then
		top.count = count
		tally.Text = count
	end
end

local function render()
	if gui then
		gui:Destroy()
	end
	gui, title, tally = nil, nil, nil
	marked = {}
	local top = stack[#stack]
	if not top then
		return
	end
	local text, actions = top.text, top.actions
	local screen = Instance.new("ScreenGui")
	screen.Name = "ContextBar"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 5
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local scale = Instance.new("UIScale")
	scale.Scale = View.scale
	local root = Ui.frame(
		{ Size = UDim2.fromScale(1 / View.scale, 1 / View.scale), Parent = screen },
		{ scale }
	)
	kind = Pointer.kind()

	local width, wide = 168, 0
	local shown: { Action } = {}
	for _, action in actions do
		if not (action.noMouse and kind == "mouse") and (kind == "mouse" or not action.mouseOnly) then
			table.insert(shown, action)
		end
	end
	width = math.min(width, math.floor((View.width - 14) / math.max(1, #shown)) - 10) -- an upright phone is narrow
	for _, action in shown do
		wide += (if action.big then BIG.X else width) + 10
	end
	local low, high = -LOW, -ABOVE_HOTBAR
	if View.upright and View.jump > 0 then -- over the two thumbs
		low, high = -math.ceil(View.thumbs / View.scale) - 6, View.dock
	end
	local row = Ui.frame({
		Size = UDim2.fromOffset(wide, if shown[1] and shown[1].big then BIG.Y else View.touch),
		LayoutOrder = 2,
	}, { Ui.list("x", 10, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	for i, action in shown do
		local hint = if kind == "mouse" then action.key elseif kind == "gamepad" then action.pad else nil
		local button = Ui.button(if hint then `{action.text} [{hint}]` else action.text, action.tone, {
			Size = if action.big then UDim2.fromOffset(BIG.X, BIG.Y) else UDim2.fromOffset(width, View.touch),
			TextSize = if action.big then 38 else 22,
			LayoutOrder = i,
			Selectable = false,
			Parent = row,
		}, function()
			action.run()
		end)
		Ui.wakes(button, action.wait)
		if action.mark then
			Guide.mark(action.mark, button.root)
			marked[action.mark] = { label = button.label, hint = if hint then ` [{hint}]` else "" }
		end
	end
	local pill, label = Ui.pill(text, 22, Theme.soilDark, { LayoutOrder = 1 })
	if top.rarity then
		local word = Ui.pill(top.rarity, 22, Cards.tint(top.rarity), { LayoutOrder = 2 })
		pill = Ui.frame({
			LayoutOrder = 1,
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.new(),
		}, { Ui.list("x", 0), pill :: any, word })
	end
	if top.count then
		local card, number = Ui.pill(top.count, 24, Theme.clay, { LayoutOrder = 1 })
		local pad = card:FindFirstChildWhichIsA("UIPadding") :: UIPadding
		pad.PaddingLeft = UDim.new(0, 40)
		Marks.at("soldier", 24, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, -31, 0.5, 0),
			Parent = card,
		})
		tally = number
		pill.LayoutOrder = 2
		pill = Ui.frame({
			LayoutOrder = 1,
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.new(),
		}, { Ui.list("x", 6, { VerticalAlignment = Enum.VerticalAlignment.Center }), card, pill :: any })
	end
	Ui.frame({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if top.low then low else high),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(),
		Parent = root,
	}, { Ui.list("y", 8, { HorizontalAlignment = Enum.HorizontalAlignment.Center }), pill, row })
	-- gamepads aim with the middle of the screen, so mark it
	Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Theme.light,
		Visible = kind == "gamepad",
		Parent = root,
	}, { Ui.stroke(3) })
	pill.Visible = not (shown[1] and shown[1].big) -- that button says it all
	title = label
	gui = screen
	screen.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
end

-- Call every frame while a bar is up: switching between mouse, touch and gamepad changes the buttons and hints.
function ContextBar.step()
	if gui and Pointer.kind() ~= kind then
		render()
	end
end

function ContextBar.hide(owner: string)
	for i, entry in stack do
		if entry.owner == owner then
			table.remove(stack, i)
			render()
			return
		end
	end
end

-- `low`: the hotbar is hidden meanwhile, so its place is free. `rarity`: of the building it is about.
function ContextBar.show(
	owner: string,
	text: string,
	actions: { Action },
	low: boolean?,
	rarity: string?,
	count: string?
)
	for i, entry in stack do
		if entry.owner == owner then
			table.remove(stack, i)
			break
		end
	end
	table.insert(
		stack,
		{ owner = owner, text = text, actions = actions, low = low, rarity = rarity, count = count }
	)
	render()
end
return ContextBar
