--!strict
-- Loading screen: the sun comes up behind a mound, ants carry their finds home, one digs a tunnel as long as the loading
-- takes, and a few words say what the game is. It stays long enough to be read, then melts into the game. Runs first, so
-- it may use nothing that still has to load, and it goes after a while whatever happens to the rest.
local GuiService = game:GetService("GuiService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local WIDTH, HEIGHT, HORIZON = 1600, 900, 540 -- the layout, in virtual pixels
local COUNT, GAP, SPEED = 11, 190, 95
local SHORTEST = 5.6 -- seconds; a new player reads the words, however fast the game is there
local LONGEST = 40 -- past this the game is shown whatever happened
local SLOW = 12 -- from when on it says that it takes a little longer
local FADE = 0.8
local INK = Color3.fromRGB(16, 8, 10)
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 196, 60)
local WORDS = { -- one after the other: what there is to do
	{ at = 0.9, text = "Forage", color = Color3.fromRGB(66, 206, 48) },
	{ at = 1.6, text = "Sell", color = Color3.fromRGB(255, 158, 24) },
	{ at = 2.3, text = "Grow", color = Color3.fromRGB(30, 140, 250) },
	{ at = 3.0, text = "Conquer", color = Color3.fromRGB(240, 42, 74) },
}

type Leg = { frame: Frame, angle: number, phase: number }
type Ant = { root: Frame, parts: { Frame }, legs: { Leg } }

local function frame(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	angle: number?,
	round: boolean?
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.Rotation = angle or 0
	f.BackgroundColor3 = INK
	f.BorderSizePixel = 0
	if round ~= false then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

-- Side view, walking right. Every third ant carries a sugar cube and the first one a flag.
local function makeAnt(parent: Instance, index: number): Ant
	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 1)
	root.Size = UDim2.fromOffset(170, 120)
	root.Parent = parent
	local parts: { Frame } = {
		frame(root, 34, 62, 66, 44, -14), -- abdomen
		frame(root, 74, 70, 20, 16),
		frame(root, 92, 66, 38, 28, -6), -- thorax
		frame(root, 126, 52, 42, 38, 8), -- head
		frame(root, 144, 24, 5, 30, 24), -- antennae, two joints each
		frame(root, 160, 12, 5, 24, 70),
		frame(root, 132, 22, 5, 30, 10),
		frame(root, 142, 7, 5, 20, 62),
		frame(root, 150, 62, 18, 7, 24), -- jaw
	}
	if index % 3 == 2 then
		local cube = frame(root, 88, 26, 42, 42, -8, false)
		cube.BackgroundColor3 = Color3.fromRGB(244, 240, 232)
		table.insert(parts, cube)
	elseif index == 1 then
		table.insert(parts, frame(root, 96, 10, 5, 96, 6))
		local flag = frame(root, 72, -24, 50, 30, 6, false)
		flag.BackgroundColor3 = Color3.fromRGB(240, 60, 70)
		table.insert(parts, flag)
	end
	local legs: { Leg } = {}
	for i, foot in { 56, 94, 134 } do -- from the thorax down to where each foot lands
		for side = 0, 1 do
			local hip = 84 + i * 5
			local lean = math.deg(math.atan2(hip - foot, 44))
			local leg = frame(root, (hip + foot) / 2, 96, 6, 44 / math.cos(math.rad(lean)) + 4)
			table.insert(legs, { frame = leg, angle = lean, phase = (i + side) % 2 * math.pi })
			table.insert(parts, leg)
		end
	end
	return { root = root, parts = parts, legs = legs }
end

local function words(parent: Instance, text: string, y: number, size: number, outline: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromOffset(WIDTH / 2, y)
	label.Size = UDim2.fromOffset(1300, size * 1.2)
	label.Font = Enum.Font.FredokaOne
	label.TextSize = size
	label.TextColor3 = WHITE
	label.Text = text
	label.ZIndex = 5
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = outline
	stroke.Parent = label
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
back.BackgroundColor3 = WHITE
back.BorderSizePixel = 0
back.Active = true -- a tap on it is not a tap on the game behind
back.Parent = gui
local sky = Instance.new("UIGradient")
sky.Rotation = 90
sky.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(58, 30, 74)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(196, 76, 64)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(255, 178, 70)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 120)),
})
sky.Parent = back

local layer = Instance.new("Frame") -- everything else, in the middle whatever the shape of the screen
layer.Name = "Scene"
layer.BackgroundTransparency = 1
layer.AnchorPoint = Vector2.new(0.5, 0.5)
layer.Position = UDim2.fromScale(0.5, 0.5)
layer.Size = UDim2.fromOffset(WIDTH, HEIGHT)
layer.Parent = back
local scale = Instance.new("UIScale")
scale.Parent = layer

local function disc(x: number, y: number, across: number, color: Color3, clear: number, z: number): Frame
	local f = frame(layer, x, y, across, across)
	f.BackgroundColor3, f.BackgroundTransparency, f.ZIndex = color, clear, z
	return f
end
local sun = {
	disc(0, 0, 560, Color3.fromRGB(255, 230, 150), 0.86, 1),
	disc(0, 0, 420, Color3.fromRGB(255, 232, 150), 0.75, 1),
	disc(0, 0, 300, Color3.fromRGB(255, 240, 170), 0, 1),
}
-- The player's mound, and the ground with grass along it.
for _, p in { { 0, 430 }, { 34, 330 }, { 72, 230 }, { 104, 130 } } do
	local hill = frame(layer, 1180, HORIZON - p[1] + 60, p[2] * 1.4, 150)
	hill.BackgroundColor3, hill.ZIndex = Color3.fromRGB(92, 40, 40), 2
end
frame(layer, WIDTH / 2, HORIZON + 1000, 8000, 2000, 0, false).ZIndex = 3
local blades: { { f: Frame, lean: number, phase: number } } = {}
for i = 1, 46 do
	local tall = 26 + i * 37 % 34
	local lean = i * 53 % 40 - 20
	local x = -500 + i * 57 + i * 29 % 31
	local f = frame(layer, x, HORIZON - tall / 2 + 6, 9, tall, lean)
	f.ZIndex = 2
	table.insert(blades, { f = f, lean = lean, phase = i })
end
local ants: { Ant } = {}
for i = 1, COUNT do
	ants[i] = makeAnt(layer, i)
	ants[i].root.ZIndex = 4
end

local title = words(layer, "Ant Colony", 128, 150, 9)
local shine = Instance.new("UIGradient")
shine.Color = ColorSequence.new(Color3.fromRGB(255, 250, 170), Color3.fromRGB(255, 160, 40))
shine.Rotation = 90
shine.Parent = title
words(layer, "You run your own ant colony!", 238, 50, 5)

local pills: { { f: Frame, scale: UIScale, at: number } } = {}
for i, word in WORDS do
	local pill = frame(layer, WIDTH / 2 + (i - 2.5) * 290, 326, 264, 78)
	pill.BackgroundColor3, pill.ZIndex = word.color, 5
	local rim = Instance.new("UIStroke")
	rim.Color, rim.Thickness = INK, 6
	rim.Parent = pill
	local text = words(pill, word.text, 39, 48, 4)
	text.Position, text.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	local pop = Instance.new("UIScale")
	pop.Parent = pill
	pills[i] = { f = pill, scale = pop, at = word.at }
end

-- The tunnel: as long as the loading is far, with a digger at its end.
local LONG, DEEP = 980, 690
local groove = frame(layer, WIDTH / 2, DEEP, LONG, 62)
groove.BackgroundColor3, groove.ZIndex = Color3.fromRGB(58, 36, 30), 4
local dug = frame(groove, 0, 31, 0, 50)
dug.AnchorPoint = Vector2.new(0, 0.5)
dug.Position = UDim2.new(0, 6, 0.5, 0)
dug.BackgroundColor3 = WHITE
local gold = Instance.new("UIGradient")
gold.Color = ColorSequence.new(Color3.fromRGB(255, 226, 90), Color3.fromRGB(255, 150, 30))
gold.Rotation = 90
gold.Parent = dug
local digger = makeAnt(layer, 3)
digger.root.ZIndex = 5
local small = Instance.new("UIScale")
small.Scale = 0.62
small.Parent = digger.root
for _, part in digger.parts do
	part.BackgroundColor3 = Color3.fromRGB(112, 58, 34)
end
local status = words(layer, "", 778, 38, 4)
status.TextColor3 = GOLD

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
	local open = if ready then far else math.min(far * 0.75, 0.75) + 0.2 * (1 - math.exp(-t / 14))
	progress = math.max(progress, math.min(1, open))
	local length = math.max(50, (LONG - 12) * progress)
	dug.Size = UDim2.new(0, length, 1, -12)
	digger.root.Position = UDim2.fromOffset((WIDTH - LONG) / 2 + length - 8, DEEP + 26)
	local rise = if still then 1 else 1 - (1 - math.min(1, t / SHORTEST)) ^ 2
	for _, d in sun do
		d.Position = UDim2.fromOffset(560, HORIZON + 40 - 150 * rise)
	end
	for _, pill in pills do
		local age = math.max(0, t - pill.at)
		pill.f.Visible = still or age > 0
		pill.scale.Scale = if still then 1 else 1 - math.exp(-age * 7) * math.cos(age * 13) -- jumps out and settles
	end
	status.Text = if returning
		then (if UserInputService.TouchEnabled then "Tap to play!" else "Press anything to play!")
		elseif not ready and t > SLOW then "Still digging. Nearly there..."
		elseif progress >= 1 then "Welcome!"
		else "Digging your mound..."

	local clock = if still then 0 else t
	local width = COUNT * GAP
	for i, ant in ants do
		local x = (clock * SPEED - i * GAP) % width
		local fade = 1 - math.clamp(math.min(x, width - x) / 150, 0, 1)
		ant.root.Position =
			UDim2.fromOffset(x - (width - WIDTH) / 2, HORIZON + 4 - math.abs(math.sin(clock * 9 + i)) * 4)
		for _, part in ant.parts do
			part.BackgroundTransparency = fade
		end
		for _, leg in ant.legs do
			leg.frame.Rotation = leg.angle + math.sin(clock * 9 + leg.phase) * 16
		end
	end
	for _, leg in digger.legs do
		leg.frame.Rotation = leg.angle + math.sin(clock * 13 + leg.phase) * 18
	end
	for _, blade in blades do
		blade.f.Rotation = blade.lean + math.sin(clock * 1.6 + blade.phase * 0.7) * 4
	end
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
