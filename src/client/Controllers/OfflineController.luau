--!strict
-- "YOUR COLONY WORKS OFFLINE", all round Roblox's own menu: whoever opens it may be about to leave.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Buildings = require(Shared.Config.Buildings)
local Economy = require(Shared.Logic.Economy)
local Format = require(Shared.Util.Format)
local State = require(Client.State)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)

-- Nothing tells a game how big Roblox's menu is, and nothing of ours can lie over it or over its dark shade. Assumed here:
-- a panel in the middle, at most 820 x 680 pixels and at most 95% of the screen each way, so a phone keeps only its rims.
-- Everything is measured in real pixels, like the menu. The words also stand whole on each side of it, so it does no harm
-- if the menu is somewhat bigger on one of them.
local MENU, SHARE = Vector2.new(820, 680), 0.95
local RIM = 15 -- the least a strip gets, though the menu may cover a part of it
local STACK = 170 -- a side this wide holds the words one below the other; on a narrower one they are turned
local TALL = 120 -- a strip this high has room for the second line
local WORDS = { "YOUR", "COLONY", "WORKS", "OFFLINE" }
local ALL = table.concat(WORDS, " ")

local OfflineController = {}
local gui: ScreenGui
local news: { TextLabel } = {}

-- What the foragers bring in, as Sugar a minute.
local function income(): number
	local total = 0
	for uid, output in State.me.derived.output do
		local b = State.me.buildings[uid]
		local material = b and Buildings.get(b.id).material
		if material then
			total += Economy.saleValue(material, output.rate * 60, 1, State.me.derived.incomeMult)
		end
	end
	return total
end

local function words(text: string, center: UDim2, size: Vector2, color: Color3, turn: number?): TextLabel
	return Ui.fit(text, 100, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = center,
		Size = UDim2.fromOffset(size.X, size.Y),
		Rotation = turn or 0,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = gui,
	}, math.clamp(size.Y / 14, 2, 6))
end

local function build(screen: Vector2)
	gui:ClearAllChildren()
	table.clear(news)
	Ui.frame({ -- puts out our own counters and buttons, so only the words are left to read
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.ink,
		BackgroundTransparency = 0.2,
		ZIndex = 0,
		Parent = gui,
	})
	local menu = Vector2.new(math.min(MENU.X, screen.X * SHARE), math.min(MENU.Y, screen.Y * SHARE))
	local free = (screen - menu) / 2
	local strip, side = math.max(free.Y, RIM), math.max(free.X, RIM)
	local roomy = strip >= TALL
	local high = strip * (if roomy then 0.6 else 0.94)
	words(ALL, UDim2.new(0.5, 0, 0, strip / 2), Vector2.new(screen.X * 0.96, high), Theme.spark)
	words(
		ALL,
		UDim2.new(0.5, 0, 1, -strip * (if roomy then 0.64 else 0.5)),
		Vector2.new(screen.X * 0.96, high),
		Theme.spark
	)
	if roomy then
		table.insert(
			news,
			words(
				"",
				UDim2.new(0.5, 0, 1, -strip * 0.2),
				Vector2.new(screen.X * 0.9, strip * 0.22),
				Theme.sugar
			)
		)
	end
	local between = screen.Y - 2 * strip
	for i, x in { side / 2, screen.X - side / 2 } do
		if side >= STACK then
			local line = math.min(between / 6, side * 0.26)
			for n, word in WORDS do
				local at = UDim2.new(0, x, 0.5, (n - #WORDS / 2 - 0.5) * line * 1.05)
				words(word, at, Vector2.new(side * 0.9, line), if n > 2 then Theme.amber else Theme.white)
			end
			if not roomy then
				local at = UDim2.new(0, x, 0.5, (#WORDS / 2 + 0.8) * line * 1.05)
				table.insert(news, words("", at, Vector2.new(side * 0.86, line * 1.1), Theme.sugar))
			end
		else
			local turn = if i == 1 then -90 else 90
			words(ALL, UDim2.new(0, x, 0.5, 0), Vector2.new(between * 0.96, side * 0.94), Theme.spark, turn)
		end
	end
end

local function show(on: boolean)
	if on then
		local sugar = income()
		local text = if sugar >= 1
			then `Your ants go on making {Format.short(sugar)} Sugar a minute!`
			else "Come back to a full base!"
		for _, label in news do
			label.Text = text
		end
	end
	gui.Enabled = on
end

function OfflineController.Start()
	gui = Instance.new("ScreenGui")
	gui.Name = "Offline"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000 -- over films, games and every window
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.Enabled = false
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local camera = Workspace.CurrentCamera :: Camera
	build(camera.ViewportSize)
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		build(camera.ViewportSize)
		show(gui.Enabled)
	end)
	GuiService.MenuOpened:Connect(function()
		show(true)
	end)
	GuiService.MenuClosed:Connect(function()
		show(false)
	end)
	show(GuiService.MenuIsOpen)
end
return OfflineController
