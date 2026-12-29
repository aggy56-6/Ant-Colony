--!strict
-- Loading screen: an ant carries a leaf to the light, and the name of the game fills with light from left to right; both
-- are as far as the loading is. The first visit is always to the tunnel; who comes back in the yard's night sees the moon.
-- All of it is flat shapes. Runs first, so it may use nothing that still has to load, and it goes after a while whatever
-- happens to the rest.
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
local SLIM = 1.3 -- a screen this much taller than wide gets the upright layout
local PATIENCE = 1.5 -- seconds it waits, in the dark, for the server to say which visit this is
local rgb = Color3.fromRGB
local INK = rgb(20, 14, 18)
local LIGHT = rgb(255, 233, 178)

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
	z: number,
	plain: boolean? -- too thin for anyone to see its ends
): Frame
	local f = block(parent, 0, 0, math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2) + thick, thick, color, z)
	if not plain then
		round(f, UDim.new(0.5, 0))
	end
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
local cover = Instance.new("Frame") -- the dark before the picture
cover.Name = "Cover"
cover.Size = UDim2.fromScale(1, 1)
cover.BackgroundColor3 = INK
cover.BorderSizePixel = 0
cover.ZIndex = 5
cover.Parent = back

-- The name of the game, cut out of blocks. Each letter is a list of strokes in a box 130 high: from, to, thickness,
-- and how much of its outline goes past its ends and its sides.
local function octagon(x: number, y: number, r: number): { Point }
	local t, d = r * 0.83, r * 0.71
	return {
		{ x - r, y, x + r, y, t, 1, 0.4 },
		{ x, y - r, x, y + r, t, 1, 0.4 },
		{ x - d, y - d, x + d, y + d, t, 1, 0.4 },
		{ x + d, y - d, x - d, y + d, t, 1, 0.4 },
	}
end
local LETTERS: { [string]: { Point } } = {
	A = { { 20, 130, 50, 0, 42 }, { 108, 130, 78, 0, 42 }, { 36, 9, 92, 9, 28 }, { 64, 10, 64, 88, 50 } },
	N = { { 21, 0, 21, 130, 42 }, { 93, 0, 93, 130, 42 }, { 18, 14, 96, 116, 40 } },
	T = { { 0, 21, 112, 21, 42 }, { 56, 10, 56, 130, 44 } },
	C = {
		{ 38, 21, 106, 21, 42 },
		{ 52.85, 14.85, 14.85, 52.85, 42, 0.4 },
		{ 21, 38, 21, 92, 42, 0.4 },
		{ 14.85, 77.15, 52.85, 115.15, 42, 0.4 },
		{ 38, 109, 106, 109, 42 },
	},
	O = octagon(65, 65, 65),
	L = { { 21, 0, 21, 130, 42 }, { 10, 109, 92, 109, 42 } },
	Y = { { 17, 4, 58, 72, 40 }, { 99, 4, 58, 72, 40 }, { 58, 62, 58, 130, 42 } },
	B = {
		{ 17, 0, 17, 130, 34 },
		{ 10, 15, 80, 15, 30 },
		{ 10, 65, 88, 65, 30 },
		{ 10, 115, 88, 115, 30 },
		{ 76, 6, 76, 62, 30 },
		{ 85, 58, 85, 124, 30 },
	},
	U = { { 17, 0, 17, 122, 34 }, { 83, 0, 83, 122, 34 }, { 8, 113, 92, 113, 34 } },
	I = { { 17, 0, 17, 130, 34 } },
	D = {
		{ 17, 0, 17, 130, 34 },
		{ 10, 15, 70, 15, 30 },
		{ 10, 115, 70, 115, 30 },
		{ 59.4, 10.6, 89.4, 40.6, 30, 0.4 },
		{ 59.4, 119.4, 89.4, 89.4, 30, 0.4 },
		{ 85, 30, 85, 100, 30, 0.4 },
	},
}
local WIDE =
	{ A = 128, N = 114, T = 112, C = 108, O = 130, L = 92, Y = 116, B = 100, U = 100, I = 34, D = 100 }
-- Beside the picture and not in it: a CanvasGroup inside another one is asking for trouble. Its gradient has one hard
-- step, light before it and dim after it, and only its Offset moves.
local title = Instance.new("CanvasGroup")
title.Name = "Title"
title.BackgroundTransparency = 1
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Size = UDim2.fromOffset(700, 416)
title.ZIndex = 2
title.Parent = gui
local titleScale = Instance.new("UIScale")
titleScale.Parent = title
local fill = Instance.new("UIGradient")
fill.Parent = title
local function unlit(dim: Color3) -- what the letters are multiplied with before the light gets to them
	fill.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.499, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.501, dim),
		ColorSequenceKeypoint.new(1, dim),
	})
end
unlit(rgb(112, 94, 98))

local sides: { Frame } = {} -- the lower edge of every letter, in the colour of the scene
local function stroke(
	f: Instance,
	s: Point,
	k: number,
	grow: number,
	down: number,
	color: Color3,
	z: number
): Frame
	local dx, dy = s[3] - s[1], s[4] - s[2]
	local long = math.sqrt(dx * dx + dy * dy)
	local x, y = (s[1] + s[3]) / 2 * k, (s[2] + s[4]) / 2 * k + down
	local b = block(f, x, y, long * k + grow * (s[6] or 1), s[5] * k + grow * (s[7] or 1), color, z)
	b.Rotation = math.deg(math.atan2(dy, dx))
	return b
end
-- Returns the letter's own turned frame, for what grows out of it; 0, 0 in it is the top left of the letter.
local function letter(name: string, x: number, y: number, k: number, tilt: number, big: boolean): Frame
	local f = block(title, x - 338, y - 190, 100, 100, INK, 1)
	f.Name = name
	f.BackgroundTransparency = 1
	f.Rotation = tilt
	for _, s in LETTERS[name] do
		if big then
			stroke(f, s, k, 16, 6, INK, 1)
			table.insert(sides, stroke(f, s, k, 0, 12, INK, 2))
		else
			stroke(f, s, k, 9, 1, INK, 1)
		end
		stroke(f, s, k, 0, 0, LIGHT, 3)
	end
	return f
end
local function row(word: string, x: number, y: number, k: number, gap: number, tilts: { number }): { Frame }
	local out = {}
	for i = 1, #word do
		local name = word:sub(i, i)
		table.insert(out, letter(name, x, y + tilts[i] * 1.2, k, tilts[i], k > 0.5))
		x += (WIDE[name] + gap) * k
	end
	return out
end
local function feeler(f: Frame, x: number, y: number, dir: number, k: number, color: Color3, z: number)
	bar(f, x, y, x + dir * 14 * k, y - 32 * k, 9 * k, color, z)
	bar(f, x + dir * 14 * k, y - 32 * k, x + dir * 48 * k, y - 40 * k, 9 * k, color, z)
end
-- The A is a mound with a door and feelers, and somebody looks out of the first O.
local mound = letter("A", 40, 58, 1.42, -4, true)
feeler(mound, 72, 2, -1, 1.15, LIGHT, 3)
feeler(mound, 108, 2, 1, 1.15, LIGHT, 3)
row("BUILD", 262, 20, 0.36, 22, { 2, -3, 2, -2, 3 })
row("AN", 494, 20, 0.36, 22, { -3, 2 })
row("NT", 240, 86, 1.12, 14, { 3, -3 })
local nest = row("COLONY", 28, 256, 0.84, 13, { -2, 3, -2, 2, -3, 4 })
local mouths: { Frame } = {}
for i, r in { [2] = 34, [4] = 25 } do
	for _, s in octagon(54.6, 54.6, r) do
		table.insert(mouths, stroke(nest[i], s, 1, 0, 0, INK, 4))
	end
end
local face = nest[2]
cut(
	face,
	{ { 28, 60 }, { 38, 47 }, { 71, 47 }, { 81, 60 }, { 74, 76 }, { 62, 83 }, { 47, 83 }, { 35, 76 } },
	1,
	INK,
	5
)
feeler(face, 42, 52, -0.7, 0.95, INK, 5)
feeler(face, 67, 52, 0.7, 0.95, INK, 5)
for side = -1, 1, 2 do
	bar(face, 54.6 + side * 10, 80, 54.6 + side * 5, 94, 8, INK, 5)
	block(face, 54.6 + side * 14, 63, 11, 14, LIGHT, 6).Rotation = side * -14
end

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
		return bar(frame, ax * k, ay * k, bx * k, by * k, thick * k, color, 2, k < 0.5)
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
-- The earth under such a line, or over it. Boxes along the line leave a wedge open wherever it bends outwards: a level
-- box fills most of that, and a round one the corner.
local function earth(line: { Point }, down: boolean, color: Color3, z: number)
	local side, deep = if down then 1 else -1, 1500
	for i = 2, #line do
		local a, b = line[i - 1], line[i]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local long = math.sqrt(dx * dx + dy * dy)
		local x, y = (a[1] + b[1] - dy / long * deep * side) / 2, (a[2] + b[2] + dx / long * deep * side) / 2
		block(layer, x, y, long + 4, deep, color, z).Rotation = math.deg(math.atan2(dy, dx))
	end
	for i = 2, #line - 1 do
		local a, at, b = line[i - 1], line[i], line[i + 1]
		local before, after = math.atan2(at[2] - a[2], at[1] - a[1]), math.atan2(b[2] - at[2], b[1] - at[1])
		if (after - before) * side < 0 then
			local slope, off = (before + after) / 2, side * 32.5 / math.cos((after - before) / 2)
			local corner =
				block(layer, at[1] - math.sin(slope) * off, at[2] + math.cos(slope) * off, 64, 64, color, z)
			round(corner, UDim.new(0.5, 0))
			for _, part in { 0.35, 1 } do
				local x0, y0 = at[1] + (a[1] - at[1]) * part, at[2] + (a[2] - at[2]) * part
				local x1, y1 = at[1] + (b[1] - at[1]) * part, at[2] + (b[2] - at[2]) * part
				local y = side * math.max(side * y0, side * at[2], side * y1)
				block(layer, (x0 + x1) / 2, y + side * 1201, x1 - x0, 2400, color, z)
			end
		end
	end
end

local function words(text: string, x: number, y: number, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position = UDim2.new(0.5, x, 0.5, y)
	label.Size = UDim2.fromOffset(1000, size * 1.2)
	label.Font = Enum.Font.DenkOne
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = text
	label.ZIndex = 9
	label.Parent = layer
	return label
end

-- Something that grows: roots out of the roof, grass out of the ground.
local function strand(
	x: number,
	y: number,
	a: number,
	lean: number,
	tall: number,
	thick: number,
	color: Color3,
	z: number,
	parts: number
)
	for i = 1, parts do
		a += lean
		local nx, ny = x + math.cos(a) * tall / parts, y + math.sin(a) * tall / parts
		local wide = thick * (1.1 - i / parts)
		local f = block(layer, (x + nx) / 2, (y + ny) / 2, tall / parts + wide * 0.15 + 1, wide, color, z)
		f.Rotation = math.deg(a)
		x, y = nx, ny
	end
end

-- The light: rings around x, y, from far to near.
local function glow(x: number, y: number, radii: { number }, shades: { Color3 })
	for i, r in radii do
		local at = (i - 1) / math.max(1, #radii - 1) * (#shades - 1)
		local n = math.min(#shades - 1, math.floor(at) + 1)
		round(
			block(layer, x, y, r * 2, r * 2, shades[n]:Lerp(shades[n + 1], at - n + 1), 1),
			UDim.new(0.5, 0)
		)
	end
end
-- A scene is drawn once, counting from the middle of the screen, and returns what moves it and says where the ant is.
type March = (progress: number, clock: number) -> number
local scenes: { [string]: () -> March } = {}

-- Daylight comes in at the right, the earth lets a tunnel through.
function scenes.Tunnel(): March
	local wall, rust = rgb(118, 50, 32), rgb(164, 58, 30)
	for _, f in sides do
		f.BackgroundColor3 = rgb(196, 92, 42)
	end
	for _, f in mouths do
		f.BackgroundColor3 = rgb(240, 152, 70)
	end
	block(layer, 0, 0, 7000, 5000, rgb(150, 62, 34), 1)
	glow(
		700,
		-110,
		{ 1500, 1200, 960, 760, 590, 450, 330, 230 },
		{ rgb(172, 84, 42), rgb(240, 152, 70), LIGHT }
	)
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

	earth(BACK, true, wall, 2)
	earth(OVER, false, wall, 2)
	earth(FLOOR, true, INK, 6)
	earth(ROOF, false, INK, 6)
	block(layer, -60, -1500, 340, 2000, INK, 6) -- a wedge the roof leaves open, high enough that only upright screens see it
	strand(-560, -60, 1.4, 0.12, 110, 12, INK, 6, 6)
	strand(-520, -60, 1.5, -0.14, 70, 8, INK, 6, 6)
	strand(-60, -90, 1.2, 0.2, 80, 12, INK, 6, 6)
	strand(300, -290, 1.2, 0.14, 150, 14, INK, 6, 6)
	strand(330, -290, 1.5, -0.1, 90, 8, INK, 6, 6)
	local near, distant = along(FLOOR), along(BACK)
	local big = makeAnt(1.05, INK, 5, rust, LEAF)
	local file = {}
	for i = 1, 3 do
		table.insert(file, makeAnt(0.34, wall, 3, wall))
	end
	return function(progress: number, clock: number)
		local x = -500 + 1060 * progress
		put(big, x, near, clock)
		for i, a in file do
			put(a, 380 + 330 * progress + i * 130, distant, clock)
		end
		return x
	end
end

-- Over a ridge, into the moon.
function scenes.Moonlight(): March
	local ink, mist, sky = rgb(12, 19, 19), rgb(38, 60, 56), rgb(56, 86, 78)
	unlit(rgb(98, 124, 140))
	for _, f in sides do
		f.BackgroundColor3 = rgb(104, 146, 110)
	end
	for _, f in mouths do
		f.BackgroundColor3 = rgb(150, 190, 140)
	end
	block(layer, 0, 0, 7000, 5000, sky, 1)
	glow(260, 10, { 620, 500, 400 }, { rgb(66, 98, 87), rgb(104, 134, 110) })
	round(block(layer, 260, 10, 620, 620, rgb(246, 236, 190), 1), UDim.new(0.5, 0))
	local FAR = {
		{ -3000, 260 },
		{ -700, 150 },
		{ -300, 170 },
		{ 120, 110 },
		{ 520, 60 },
		{ 900, 100 },
		{ 3000, 200 },
	}
	local NEAR = { { -3000, 420 }, { -700, 300 }, { -100, 262 }, { 330, 222 }, { 640, 226 }, { 3000, 420 } }
	earth(FAR, true, mist, 2)
	earth(NEAR, true, ink, 6)
	strand(-850, 420, -1.45, 0.035, 460, 44, ink, 7, 12)
	strand(-790, 420, -1.4, 0.075, 270, 30, ink, 7, 9)
	strand(850, 420, -1.5, -0.03, 980, 56, ink, 7, 16)
	strand(790, 420, -1.6, -0.06, 520, 40, ink, 7, 12)
	strand(745, 420, -1.5, 0.06, 330, 28, ink, 7, 9)
	local near, distant = along(NEAR), along(FAR)
	local big = makeAnt(1.12, ink, 5, rgb(52, 98, 66), LEAF)
	local file = {}
	for i = 1, 3 do
		table.insert(file, makeAnt(0.32, mist, 3, mist, if i == 2 then LEAF else nil))
	end
	return function(progress: number, clock: number)
		local x = -540 + 800 * progress
		put(big, x, near, clock)
		for i, a in file do
			put(a, 210 + 330 * progress + i * 120, distant, clock)
		end
		return x
	end
end

local status = words("", -700, 385, 44, LIGHT)
status.ZIndex = 9
local started = os.clock()
local leaving: number? = nil
local progress = 0
local returning = false
local march: March? = nil
local uncovered = 0
local ant = 0 -- where it is in the scene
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
	local middle = UDim2.new(0.5, aside.X, 0.5, aside.Y)
	local swell = if leaving and not still
		then 1 + 0.12 * math.min(1, (os.clock() - leaving) / FADE) ^ 2
		else 1
	local upright = safe.Y > safe.X * SLIM
	if upright then -- the name over the picture, and the picture goes along with the ant
		local size = safe.X / 720
		scale.Scale, titleScale.Scale = size * swell, safe.X / 780 * swell
		local low = safe.Y * 0.08
		layer.Position = middle + UDim2.fromOffset(-ant * size * swell, low)
		title.Position = middle - UDim2.fromOffset(0, safe.Y * 0.2 * swell)
		status.Position = UDim2.new(0.5, ant - 310, 0.5, (safe.Y / 2 - low) / size - 90)
	else
		local size = math.min(safe.X / 1560, safe.Y / 860)
		scale.Scale, titleScale.Scale = size * swell, size * swell * 0.88
		layer.Position = middle
		title.Position = middle + UDim2.fromOffset(-436 * size * swell, -250 * size * swell)
		status.Position = UDim2.new(0.5, -700, 0.5, 385)
	end

	-- as far as the time says, but never full before the game is there
	local far = math.min(1, t / SHORTEST)
	local open = if ready then far else math.min(far * 0.6, 0.6) + 0.12 * (1 - math.exp(-t / 14))
	progress = math.max(progress, math.min(1, open))
	-- "first", "day" or "night", from the server as soon as it has read the save. Not knowing never means the moon.
	local visit = player:GetAttribute("Visit")
	if not march and (visit or t >= PATIENCE) then
		march = scenes[if visit == "night" then "Moonlight" else "Tunnel"]()
		layer:SetAttribute("Scene", if visit == "night" then "Moonlight" else "Tunnel")
		uncovered = t
	end
	if march then
		ant = march(progress, if still then 0 else t)
		cover.BackgroundTransparency = math.min(1, (t - uncovered) / 0.3)
	end
	-- who leaves early still sees the name full
	local lit = if leaving then math.min(1, progress + (os.clock() - leaving) / 0.2) else progress
	fill.Offset = Vector2.new(lit * 1.02 - 0.51, 0)
	status.Text = if returning
		then (if UserInputService.TouchEnabled then "Tap to play!" else "Press anything to play!")
		elseif not ready and t > SLOW then "Almost there..."
		else ""
end
step()
local loop = RunService.RenderStepped:Connect(step)
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
-- Phones may be held either way. StarterGui says so too, but this also reaches a place that was published without it.
playerGui.ScreenOrientation = Enum.ScreenOrientation.Sensor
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
for _, group in { back, title } do
	TweenService:Create(group, TweenInfo.new(FADE, Enum.EasingStyle.Sine), { GroupTransparency = 1 }):Play()
end
task.wait(FADE + 0.05)
loop:Disconnect()
gui:Destroy()
room:Destroy()
