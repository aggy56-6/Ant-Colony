--!strict
-- Loading screen: a column of ants marches across until the client is ready. Runs first, so it may use nothing else.
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local COUNT, GAP, SPEED = 7, 190, 95 -- virtual pixels, at a 1600-wide layout
local LONGEST = 40 -- seconds; past this the game is shown whatever happened
local INK = Color3.fromRGB(16, 8, 10)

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

local player = Players.LocalPlayer :: Player
local gui = Instance.new("ScreenGui")
gui.Name = "Loading"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000

local back = Instance.new("CanvasGroup") -- fades as one picture at the end
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = Color3.new(1, 1, 1)
back.BorderSizePixel = 0
back.Parent = gui
local sky = Instance.new("UIGradient")
sky.Rotation = 90
sky.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(58, 30, 44)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(196, 96, 44)),
	ColorSequenceKeypoint.new(0.62, Color3.fromRGB(255, 178, 70)),
	ColorSequenceKeypoint.new(0.625, INK),
	ColorSequenceKeypoint.new(1, INK),
})
sky.Parent = back

local layer = Instance.new("Frame")
layer.BackgroundTransparency = 1
layer.AnchorPoint = Vector2.new(0.5, 0.5)
layer.Position = UDim2.fromScale(0.5, 0.625)
layer.Size = UDim2.fromOffset(COUNT * GAP, 0)
layer.Parent = back
local scale = Instance.new("UIScale")
scale.Parent = layer
local ants: { Ant } = {}
for i = 1, COUNT do
	ants[i] = makeAnt(layer, i)
end

local label = Instance.new("TextLabel")
label.BackgroundTransparency = 1
label.AnchorPoint = Vector2.new(0.5, 0.5)
label.Position = UDim2.fromScale(0.5, 0.78)
label.Size = UDim2.fromScale(0.6, 0.09)
label.Font = Enum.Font.FredokaOne
label.TextScaled = true
label.TextColor3 = Color3.new(1, 1, 1)
label.Text = "Loading"
label.Parent = back
local shine = Instance.new("UIGradient")
shine.Color = ColorSequence.new(Color3.fromRGB(255, 244, 150), Color3.fromRGB(255, 160, 40))
shine.Rotation = 90
shine.Parent = label

local started = os.clock()
local function step()
	local t = os.clock() - started
	local size = gui.AbsoluteSize
	scale.Scale = math.max(0.45, math.min(size.X / 1600, size.Y / 900))
	local width = COUNT * GAP
	for i, ant in ants do
		local x = (t * SPEED - i * GAP) % width
		local edge = math.min(x, width - x) / 150
		local fade = 1 - math.clamp(edge, 0, 1)
		ant.root.Position = UDim2.fromOffset(x, math.abs(math.sin(t * 9 + i)) * -4)
		for _, part in ant.parts do
			part.BackgroundTransparency = fade
		end
		for _, leg in ant.legs do
			leg.frame.Rotation = leg.angle + math.sin(t * 9 + leg.phase) * 16
		end
	end
	label.Text = "Loading" .. string.rep(".", math.floor(t * 2.5) % 4)
end
step()
local loop = RunService.RenderStepped:Connect(step)
gui.Parent = player:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- Main.client sets this once every controller has started.
while not player:GetAttribute("ClientReady") and os.clock() - started < LONGEST do
	task.wait(0.1)
end
local fade = TweenService:Create(back, TweenInfo.new(0.5), { GroupTransparency = 1 })
fade:Play()
task.wait(0.55)
loop:Disconnect()
gui:Destroy()
