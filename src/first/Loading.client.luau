--!strict
-- Loading screen: down in the dark an ant carries a leaf along a tunnel to the daylight, and it is as far as the loading
-- is. All of it is flat shapes in front of one light, and nothing to read but the name. Runs first, so it may use nothing
-- that still has to load, and it goes after a while whatever happens to the rest.
local GuiService = game:GetService("GuiService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local WIDTH, HEIGHT = 1600, 900 -- the layout, in virtual pixels
local SHORTEST = 3 -- seconds: the ant has to reach the light
local LONGEST = 40 -- past this the game is shown whatever happened
local SLOW = 12 -- from when on it says that it takes a little longer
local FADE = 0.6
local INK = Color3.fromRGB(20, 14, 18)
local DUSK = Color3.fromRGB(150, 62, 34)
local AMBER = Color3.fromRGB(240, 152, 70)
local LIGHT = Color3.fromRGB(255, 233, 178)
local WALL = Color3.fromRGB(118, 50, 32)
local RUST = Color3.fromRGB(164, 58, 30)

type Point = { number }

local function block(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	z: number
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.new(0.5, x, 0.5, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function round(f: Frame, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = f
end

-- A bar from one point to another, with round ends so that two of them make a joint.
local function lay(f: Frame, ax: number, ay: number, bx: number, by: number)
	f.Position = UDim2.new(0.5, (ax + bx) / 2, 0.5, (ay + by) / 2)
	f.Rotation = math.deg(math.atan2(by - ay, bx - ax))
end
local function bar(
	parent: Instance,
	ax: number,
	ay: number,
	bx: number,
	by: number,
	thick: number,
	color: Color3,
	z: number
): Frame
	local f = block(parent, 0, 0, math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2) + thick, thick, color, z)
	round(f, UDim.new(0.5, 0))
	lay(f, ax, ay, bx, by)
	return f
end

-- A shape with straight edges, clockwise and without a sharp corner: behind each edge goes the deepest box that stays
-- inside all the others.
local function cut(parent: Instance, points: { Point }, k: number, color: Color3, z: number)
	local edges = {}
	for i, a in points do
		local b = points[i % #points + 1]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local long = math.sqrt(dx * dx + dy * dy)
		table.insert(edges, { a = a, b = b, long = long, dx = dx / long, dy = dy / long })
	end
	for _, e in edges do
		local nx, ny, deep = -e.dy, e.dx, math.huge
		for _, o in edges do
			local mx, my = -o.dy, o.dx
			local toward = nx * mx + ny * my
			if toward < -0.001 then
				for _, p in { e.a, e.b } do
					deep = math.min(deep, ((p[1] - o.a[1]) * mx + (p[2] - o.a[2]) * my) / -toward)
				end
			end
		end
		local x, y = (e.a[1] + e.b[1] + nx * deep) / 2, (e.a[2] + e.b[2] + ny * deep) / 2
		block(parent, x * k, y * k, e.long * k, deep * k, color, z).Rotation =
			math.deg(math.atan2(e.dy, e.dx))
	end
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
back.BackgroundColor3 = INK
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

-- An ant from the side, walking right; its feet are at 0 and up is negative. Six legs of two parts each, and a foot
-- stands still on the ground while the body goes over it.
local STRIDE, STANCE = 46, 0.6 -- a step, and how much of the time a foot is down
local HIPS = { -- where it leaves the body, where the foot belongs, the two lengths
	{ x = 30, y = -62, foot = 92, thigh = 58, shin = 98 },
	{ x = 8, y = -58, foot = -6, thigh = 56, shin = 94 },
	{ x = -14, y = -58, foot = -104, thigh = 66, shin = 112 },
}
local GASTER = {
	{ -66, -62 },
	{ -96, -42 },
	{ -142, -34 },
	{ -186, -42 },
	{ -198, -54 },
	{ -182, -88 },
	{ -146, -116 },
	{ -106, -122 },
	{ -76, -104 },
	{ -64, -78 },
}
local THORAX = {
	{ -34, -74 },
	{ -20, -90 },
	{ 20, -108 },
	{ 42, -106 },
	{ 54, -86 },
	{ 46, -60 },
	{ 2, -50 },
	{ -28, -56 },
}
local HEAD = {
	{ 56, -98 },
	{ 68, -116 },
	{ 92, -118 },
	{ 118, -92 },
	{ 126, -70 },
	{ 114, -58 },
	{ 84, -62 },
	{ 62, -78 },
}
local LEAF = {
	{ 88, -130 },
	{ 40, -124 },
	{ -40, -142 },
	{ -112, -184 },
	{ -176, -240 },
	{ -178, -248 },
	{ -170, -254 },
	{ -100, -268 },
	{ -10, -260 },
	{ 62, -224 },
	{ 102, -172 },
	{ 104, -146 },
}

type Leg = { thigh: Frame, shin: Frame, toe: Frame?, hip: any, side: number, phase: number }
type Ant = { frame: Frame, legs: { Leg }, feelers: { Frame }, k: number }

local function makeAnt(k: number, color: Color3, z: number, glow: Color3, load: { Point }?): Ant
	local frame = block(layer, 0, 0, 100, 100, color, z)
	frame.Name = "Ant"
	frame.BackgroundTransparency = 1
	local ant: Ant = { frame = frame, legs = {}, feelers = {}, k = k }
	local function part(ax: number, ay: number, bx: number, by: number, thick: number): Frame
		return bar(frame, ax * k, ay * k, bx * k, by * k, thick * k, color, 2)
	end
	cut(frame, GASTER, k, color, 2)
	part(-110, -80, -150, -76, 40)
	cut(frame, THORAX, k, color, 2)
	cut(frame, HEAD, k, color, 2)
	part(-72, -66, -30, -64, 8) -- the waist, and the knot in it
	part(-52, -82, -50, -68, 11)
	part(44, -84, 66, -88, 14)
	part(118, -66, 138, -58, 7) -- jaws
	part(112, -62, 128, -46, 7)
	for i = 1, 2 do
		table.insert(ant.feelers, part(0, 0, 44, 0, 5.5))
		table.insert(ant.feelers, part(0, 0, 58, 0, 6.5))
	end
	for i, hip in HIPS do
		for side = 0, 1 do
			table.insert(ant.legs, {
				thigh = part(0, 0, hip.thigh, 0, 10),
				shin = part(0, 0, hip.shin, 0, 7),
				toe = if load then part(0, 0, 14, 0, 5) else nil,
				hip = hip,
				side = side,
				phase = (i + side) % 2 / 2,
			})
		end
	end
	if load then
		cut(frame, load, k, glow, 1)
		bar(frame, 56 * k, -172 * k, -100 * k, -226 * k, 50 * k, glow, 1)
		bar(frame, -100 * k, -222 * k, -138 * k, -238 * k, 24 * k, glow, 1)
		part(134, -60, 96, -146, 6) -- stem and veins
		part(96, -146, -120, -232, 4)
		for i, p in
			{
				{ 62, -160, 52, -214 },
				{ 10, -180, -14, -240 },
				{ -44, -202, -72, -252 },
				{ 40, -168, -8, -150 },
				{ -14, -190, -66, -178 },
			}
		do
			part(p[1], p[2], p[3], p[4], 3)
		end
	end
	return ant
end

-- Puts it where it is: `ground` says how high the ground is, `clock` moves the feelers.
local function put(ant: Ant, x: number, ground: (number) -> number, clock: number)
	local k, x0, x1 = ant.k, x - 90 * ant.k, x + 90 * ant.k
	local y0, y1 = ground(x0), ground(x1)
	local slope = (y1 - y0) / (x1 - x0)
	local y, turn = (y0 + y1) / 2, math.atan(slope)
	local bob = math.sin(x / k / STRIDE * STANCE * 4 * math.pi) * 1.5
	ant.frame.Position = UDim2.new(0.5, x, 0.5, y + bob * k)
	ant.frame.Rotation = math.deg(turn)
	for _, leg in ant.legs do
		local hip = leg.hip
		local at = (x / k / STRIDE * STANCE + leg.phase) % 1
		local reach, lift = 0, 0
		if at < STANCE then
			reach = STRIDE * (0.5 - at / STANCE)
		else
			local swing = (at - STANCE) / (1 - STANCE)
			reach, lift = STRIDE * (swing - 0.5), 20 * math.sin(swing * math.pi)
		end
		local hx, hy = hip.x + leg.side * 6, hip.y
		local fx = hip.foot + leg.side * 20 + reach
		local fy = (ground(x + fx * k) - y - slope * fx * k) / k - lift - bob - 3
		-- the knee, always above
		local dx, dy = fx - hx, fy - hy
		local far = math.min(math.sqrt(dx * dx + dy * dy), hip.thigh + hip.shin - 1)
		local along = (hip.thigh ^ 2 - hip.shin ^ 2 + far * far) / (2 * far)
		local up = math.sqrt(math.max(0, hip.thigh ^ 2 - along * along))
		local ux, uy = dx / far, dy / far
		local flip = if hip.foot < 30 then -1 else 1
		local kx, ky = hx + ux * along + uy * up * flip, hy + uy * along - ux * up * flip
		lay(leg.thigh, hx * k, hy * k, kx * k, ky * k)
		lay(leg.shin, kx * k, ky * k, fx * k, fy * k)
		if leg.toe then
			lay(leg.toe, fx * k, fy * k, (fx + 13) * k, (fy + 1) * k)
		end
	end
	for i = 1, 2 do
		local a = -0.45 - i * 0.35 + 0.10 * math.sin(clock * 3.1 + i * 2)
		local b = 0.45 - i * 0.2 + 0.22 * math.sin(clock * 4.3 + i * 1.7)
		local ex, ey = 108 + 44 * math.cos(a), -100 + 44 * math.sin(a)
		lay(ant.feelers[i * 2 - 1], 108 * k, -100 * k, ex * k, ey * k)
		lay(ant.feelers[i * 2], ex * k, ey * k, (ex + 58 * math.cos(b)) * k, (ey + 58 * math.sin(b)) * k)
	end
end

-- The height of a line of points at x.
local function along(line: { Point }): (number) -> number
	return function(x: number): number
		for i = 2, #line do
			local a, b = line[i - 1], line[i]
			if x <= b[1] or i == #line then
				return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1])
			end
		end
		return 0
	end
end
-- The earth under such a line, or over it. Boxes along the line leave wedges open where it bends: level ones fill them.
local function earth(line: { Point }, down: boolean, color: Color3, z: number)
	local side, deep = if down then 1 else -1, 500
	local height = along(line)
	for i = 2, #line do
		local a, b = line[i - 1], line[i]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local long = math.sqrt(dx * dx + dy * dy)
		local x, y = (a[1] + b[1] - dy / long * deep * side) / 2, (a[2] + b[2] + dx / long * deep * side) / 2
		block(layer, x, y, long, deep, color, z).Rotation = math.deg(math.atan2(dy, dx))
	end
	for i = 2, #line - 1 do
		local a, at, b = line[i - 1], line[i], line[i + 1]
		local slope = (math.atan2(at[2] - a[2], at[1] - a[1]) + math.atan2(b[2] - at[2], b[1] - at[1])) / 2
		local bend = (math.atan2(b[2] - at[2], b[1] - at[1]) - math.atan2(at[2] - a[2], at[1] - a[1])) / 2
		local off = side * 12.5 / math.cos(bend)
		round(
			block(layer, at[1] - math.sin(slope) * off, at[2] + math.cos(slope) * off, 24, 24, color, z),
			UDim.new(0.5, 0)
		) -- the corner
		for _, part in { 1, 0.2 } do
			local x, x0, x1 = line[i][1], line[i - 1][1], line[i + 1][1]
			x0, x1 = x + (x0 - x) * part, x + (x1 - x) * part
			local y = side * math.max(side * height(x0), side * height(x), side * height(x1))
			block(layer, (x0 + x1) / 2, y + side * 1201, x1 - x0, 2400, color, z)
		end
	end
end

local function words(text: string, x: number, y: number, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position = UDim2.new(0.5, x, 0.5, y)
	label.Size = UDim2.fromOffset(1000, size * 1.2)
	label.Font = Enum.Font.FredokaOne
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = text
	label.ZIndex = 9
	label.Parent = layer
	return label
end

-- Coordinates count from the middle of the screen. Daylight comes in at the right, the earth lets a tunnel through.
local SUN = { 700, -110 }
block(layer, 0, 0, 7000, 5000, DUSK, 1)
for i, r in { 1500, 1200, 960, 760, 590, 450, 330, 230 } do
	local shade = if i < 5 then DUSK:Lerp(AMBER, i / 4) else AMBER:Lerp(LIGHT, (i - 4) / 4)
	round(block(layer, SUN[1], SUN[2], r * 2, r * 2, shade, 1), UDim.new(0.5, 0))
end
local FLOOR = {
	{ -3000, 330 },
	{ -900, 300 },
	{ -620, 322 },
	{ -330, 288 },
	{ -60, 306 },
	{ 230, 262 },
	{ 470, 214 },
	{ 700, 222 },
	{ 980, 180 },
	{ 3000, 60 },
}
local ROOF = {
	{ -3000, -10 },
	{ -900, -30 },
	{ -640, -58 },
	{ -420, -34 },
	{ -130, -70 },
	{ 60, -120 },
	{ 230, -260 },
	{ 430, -330 },
	{ 560, -520 },
	{ 1000, -1400 },
}
local BACK = {
	{ -3000, 260 },
	{ -800, 262 },
	{ -520, 272 },
	{ -180, 252 },
	{ 120, 246 },
	{ 330, 190 },
	{ 560, 150 },
	{ 820, 160 },
	{ 1100, 120 },
	{ 3000, -40 },
}
local OVER = {
	{ -3000, 10 },
	{ -860, 4 },
	{ -700, 26 },
	{ -480, -22 },
	{ -300, 4 },
	{ -40, -58 },
	{ 90, -44 },
	{ 250, -178 },
	{ 400, -214 },
	{ 500, -290 },
	{ 760, -520 },
	{ 1200, -1400 },
}
earth(BACK, true, WALL, 2)
earth(OVER, false, WALL, 2)
earth(FLOOR, true, INK, 6)
earth(ROOF, false, INK, 6)
-- Roots, hanging out of the roof.
local function strand(
	x: number,
	y: number,
	a: number,
	lean: number,
	tall: number,
	thick: number,
	color: Color3,
	z: number
)
	for i = 1, 4 do
		a += lean
		local nx, ny = x + math.cos(a) * tall / 4, y + math.sin(a) * tall / 4
		bar(layer, x, y, nx, ny, thick * (1.25 - i / 4.4), color, z)
		x, y = nx, ny
	end
end
strand(-560, -60, 1.4, 0.12, 110, 12, INK, 6)
strand(-520, -60, 1.5, -0.14, 70, 8, INK, 6)
strand(-60, -90, 1.2, 0.2, 80, 14, INK, 6)
strand(300, -290, 1.2, 0.14, 150, 14, INK, 6)
strand(330, -290, 1.5, -0.1, 90, 8, INK, 6)

-- The one the picture is about, and some that are out already.
local near, distant = along(FLOOR), along(BACK)
local big = makeAnt(1.05, INK, 5, RUST, LEAF)
local file = {}
for i = 1, 3 do
	table.insert(file, makeAnt(0.34, WALL, 3, WALL))
end
local function march(progress: number, clock: number)
	put(big, -500 + 1060 * progress, near, clock)
	for i, a in file do
		put(a, 380 + 330 * progress + i * 130, distant, clock)
	end
end
words("Ant Colony", -700, -270, 130, LIGHT)
local status = words("", -700, 385, 44, LIGHT)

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
	march(progress, if still then 0 else t)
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
