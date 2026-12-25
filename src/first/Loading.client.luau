--!strict
-- Loading screen: one ant carries a sugar cube home across an empty page, and it is as far as the loading is. Nothing to
-- read but the name. Runs first, so it may use nothing that still has to load, and it goes after a while whatever
-- happens to the rest.
local GuiService = game:GetService("GuiService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local WIDTH, HEIGHT, GROUND = 1600, 900, 710 -- the layout, in virtual pixels
local SHORTEST = 3 -- seconds: the ant has to get home
local LONGEST = 40 -- past this the game is shown whatever happened
local SLOW = 12 -- from when on it says that it takes a little longer
local FADE = 0.6
local PAGE = Color3.fromRGB(247, 236, 212)
local SOIL = Color3.fromRGB(74, 44, 34)
local BODY = Color3.fromRGB(176, 88, 30)
local DARK = Color3.fromRGB(122, 58, 22)
local WHITE = Color3.new(1, 1, 1)

local function block(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	z: number,
	angle: number?
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.Rotation = angle or 0
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function words(parent: Instance, text: string, y: number, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromOffset(WIDTH / 2, y)
	label.Size = UDim2.fromOffset(1300, size * 1.2)
	label.Font = Enum.Font.FredokaOne
	label.TextSize = size
	label.TextColor3 = SOIL
	label.Text = text
	label.ZIndex = 8
	label.Parent = parent
	return label
end

local player = Players.LocalPlayer :: Player
local still = GuiService.ReducedMotionEnabled
local gui = Instance.new("ScreenGui")
gui.Name = "Loading"
gui.ScreenInsets = Enum.ScreenInsets.None -- to every edge of the glass, beside a notch and under its rounded corners too
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local room = Instance.new("ScreenGui") -- empty: as large as what no notch or home bar covers
room.Name = "LoadingRoom"
room.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
room.ResetOnSpawn = false

local back = Instance.new("CanvasGroup") -- fades as one picture at the end
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = PAGE
back.BorderSizePixel = 0
back.Active = true -- a tap on it is not a tap on the game behind
back.Parent = gui

local layer = Instance.new("Frame") -- everything else, in the middle whatever the shape of the screen
layer.Name = "Scene"
layer.BackgroundTransparency = 1
layer.AnchorPoint = Vector2.new(0.5, 0.5)
layer.Position = UDim2.fromScale(0.5, 0.5)
layer.Size = UDim2.fromOffset(WIDTH, HEIGHT)
layer.Parent = back
local scale = Instance.new("UIScale")
scale.Parent = layer

-- The ground, and home: the ant goes in behind it.
block(layer, WIDTH / 2, GROUND + 1000, 8000, 2000, SOIL, 6)
local HOME = 1390
for i, wide in { 460, 340, 220 } do
	block(layer, HOME, GROUND + 40 - i * 78, wide, 80, SOIL, 6)
end

-- Side view, walking right, out of blocks like every ant in the game.
local ant = Instance.new("Frame")
ant.Name = "Ant"
ant.BackgroundTransparency = 1
ant.AnchorPoint = Vector2.new(0.5, 1)
ant.Size = UDim2.fromOffset(260, 200)
ant.ZIndex = 4
ant.Parent = layer
local large = Instance.new("UIScale")
large.Scale = 1.3
large.Parent = ant
local legs: { { f: Frame, phase: number, x: number } } = {}
for i, x in { 96, 124, 152 } do
	for side = 0, 1 do
		local color = if side == 0 then DARK else BODY
		table.insert(
			legs,
			{ f = block(ant, x, 166, 12, 70, color, 1 + side * 2), phase = (i + side) % 2 * math.pi, x = x }
		)
	end
end
block(ant, 48, 116, 84, 62, BODY, 2, -8)
block(ant, 124, 122, 76, 38, DARK, 2)
block(ant, 200, 108, 76, 70, BODY, 4)
block(ant, 240, 132, 26, 16, DARK, 4) -- jaw
block(ant, 192, 56, 9, 46, DARK, 3, 14)
block(ant, 224, 56, 9, 46, DARK, 3, 34)
block(ant, 212, 100, 38, 42, WHITE, 5)
block(ant, 221, 102, 18, 24, Color3.fromRGB(26, 16, 18), 6)
local brow = block(ant, 212, 76, 46, 10, Color3.fromRGB(46, 28, 24), 6, 12)
brow.Name = "Brow"
local cube = block(ant, 104, 46, 104, 104, WHITE, 5, -4) -- more than it can carry, of course
cube.Name = "Sugar"
local edge = Instance.new("UIStroke")
edge.Color, edge.Thickness = SOIL, 6
edge.LineJoinMode = Enum.LineJoinMode.Miter
edge.Parent = cube

words(layer, "Ant Colony", 220, 160)
local status = words(layer, "", 800, 44)
status.TextColor3 = PAGE

local started = os.clock()
local leaving: number? = nil
local progress = 0
local returning = false
local function step()
	local t = os.clock() - started
	local ready = player:GetAttribute("ClientReady") == true
	returning = ready and player:GetAttribute("Returning") == true
	-- the picture reaches every edge, its words stay clear of the notch
	local safe = room.AbsoluteSize
	if safe.X <= 0 or safe.Y <= 0 then
		safe = gui.AbsoluteSize
	end
	local aside = room.AbsolutePosition + safe / 2 - gui.AbsolutePosition - gui.AbsoluteSize / 2
	layer.Position = UDim2.new(0.5, aside.X, 0.5, aside.Y)
	local swell = if leaving and not still
		then 1 + 0.12 * math.min(1, (os.clock() - leaving) / FADE) ^ 2
		else 1
	scale.Scale = math.min(safe.X / 1560, safe.Y / 860) * swell

	-- as far as the time says, but never full before the game is there
	local far = math.min(1, t / SHORTEST)
	local open = if ready then far else math.min(far * 0.6, 0.6) + 0.12 * (1 - math.exp(-t / 14))
	progress = math.max(progress, math.min(1, open))
	local clock = if still then 0 else t
	local bounce = math.abs(math.sin(clock * 10))
	ant.Position = UDim2.fromOffset(60 + (HOME - 60) * progress, GROUND + 4 - bounce * 5)
	cube.Rotation = -4 + math.sin(clock * 10) * 3
	for _, leg in legs do
		local swing = math.sin(clock * 10 + leg.phase)
		leg.f.Rotation = swing * 24
		leg.f.Position = UDim2.fromOffset(leg.x - swing * 14, 166)
	end
	status.Text = if returning
		then (if UserInputService.TouchEnabled then "Tap to play!" else "Press anything to play!")
		elseif not ready and t > SLOW then "Almost there..."
		else ""
end
step()
local loop = RunService.RenderStepped:Connect(step)
local playerGui = player:WaitForChild("PlayerGui")
room.Parent, gui.Parent = playerGui, playerGui
ReplicatedFirst:RemoveDefaultLoadingScreen()

local pressed = false
local presses = UserInputService.InputBegan:Connect(function(input: InputObject)
	local kind = input.UserInputType
	pressed = pressed
		or returning
			and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.Keyboard or kind == Enum.UserInputType.Gamepad1)
end)
-- Main.client sets ClientReady once every controller has started, and Returning for someone who knows the game: they may
-- go on at once.
local function done(): boolean
	local t = os.clock() - started
	if t >= LONGEST then
		return true
	end
	return player:GetAttribute("ClientReady") == true and (t >= SHORTEST or pressed)
end
while not done() do
	task.wait(0.05)
end
presses:Disconnect()
back.Active = false
leaving = os.clock()
player:SetAttribute("Entering", true) -- the film, or the tutorial, starts under it now
local fade = TweenService:Create(back, TweenInfo.new(FADE, Enum.EasingStyle.Sine), { GroupTransparency = 1 })
fade:Play()
task.wait(FADE + 0.05)
loop:Disconnect()
gui:Destroy()
room:Destroy()
