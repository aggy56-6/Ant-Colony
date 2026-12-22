--!strict
-- Everything in the interface that moves by itself: flowing gradients, sheens, halos, bobbing icons, rolling numbers.
-- One loop runs it all. An effect ends with its instance, so callers never clean up.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

type Effect = { inst: Instance, run: (number) -> () }

local STEP = 1 / 30 -- smooth enough for drifting colour, half the cost of every frame
local FRAMES = 48
local Motion = {}
local effects: { Effect } = {}
local clock, waiting = 0, 0
local running = false

function Motion.still(): boolean
	return GuiService.ReducedMotionEnabled
end

local function step(dt: number)
	waiting += dt
	if waiting < STEP then
		return
	end
	clock += waiting
	waiting = 0
	if Motion.still() then
		return
	end
	for i = #effects, 1, -1 do
		local effect = effects[i]
		if effect.inst.Parent then
			effect.run(clock)
		else -- order does not matter, so fill the gap with the last one
			effects[i] = effects[#effects]
			effects[#effects] = nil
		end
	end
end

-- Calls `run(seconds)` 30 times a second while `inst` has a parent. It also runs once now, for the resting look.
function Motion.add(inst: Instance, run: (number) -> ())
	run(clock)
	local dead = false
	inst.Destroying:Connect(function()
		dead = true
	end)
	task.defer(function() -- the caller is usually still building the tree
		if inst.Parent and not dead then
			table.insert(effects, { inst = inst, run = run })
		end
	end)
	if not running then
		running = true
		RunService.RenderStepped:Connect(step)
	end
end

function Motion.count(): number
	return #effects
end

---------------------------------------------------------------- flowing colour

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local FLOWS: { [string]: { Color3 } } = {
	gold = { rgb(255, 244, 120), rgb(255, 176, 32), rgb(255, 226, 84), rgb(255, 140, 40) },
	silver = { rgb(255, 255, 255), rgb(206, 214, 255), rgb(255, 255, 255), rgb(255, 224, 238) },
	leaf = { rgb(206, 255, 96), rgb(88, 226, 70), rgb(170, 255, 120), rgb(60, 206, 110) },
	berry = { rgb(255, 168, 120), rgb(255, 70, 92), rgb(255, 130, 90), rgb(240, 50, 130) },
	royal = { rgb(255, 170, 255), rgb(168, 96, 255), rgb(120, 170, 255), rgb(214, 110, 255) },
	amber = { rgb(255, 220, 110), rgb(255, 128, 30), rgb(255, 190, 70), rgb(240, 90, 30) },
	rainbow = {
		rgb(255, 92, 110),
		rgb(255, 184, 60),
		rgb(236, 240, 80),
		rgb(90, 232, 110),
		rgb(70, 196, 255),
		rgb(176, 110, 255),
	},
}
local built: { [string]: { ColorSequence } } = {}

-- Every phase of a colour loop, made once and shared, so animating it creates no garbage.
local function phases(name: string): { ColorSequence }
	local cached = built[name]
	if cached then
		return cached
	end
	local colors = FLOWS[name]
	local n = #colors
	local function at(u: number): Color3
		local p = (u % 1) * n
		local i = math.floor(p)
		return colors[i % n + 1]:Lerp(colors[(i + 1) % n + 1], p - i)
	end
	local out = {}
	for f = 0, FRAMES - 1 do
		local shift = f / FRAMES
		local keys = { ColorSequenceKeypoint.new(0, at(shift)) }
		for i = 1, n do
			local t = (math.floor(shift * n) + i) / n - shift
			if t > 0.004 and t < 0.996 then
				table.insert(keys, ColorSequenceKeypoint.new(t, at(shift + t)))
			end
		end
		table.insert(keys, ColorSequenceKeypoint.new(1, at(shift + 1)))
		out[f + 1] = ColorSequence.new(keys)
	end
	built[name] = out
	return out
end

-- A gradient whose colours travel through whatever it is parented to: text, a frame or a UIStroke.
function Motion.flow(target: Instance, name: string, seconds: number?, rotation: number?): UIGradient
	local frames = phases(name)
	local period = seconds or 3
	local g = Instance.new("UIGradient")
	g.Name = "Flow"
	g.Rotation = rotation or 15
	g.Parent = target
	local last = 0
	Motion.add(g, function(t)
		local f = math.floor(-t / period * FRAMES) % FRAMES + 1
		if f ~= last then
			last = f
			g.Color = frames[f]
		end
	end)
	return g
end

---------------------------------------------------------------- light

local function band(strength: number): NumberSequence
	local on, faint = 1 - strength, 1 - strength * 0.6
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.4, 1),
		NumberSequenceKeypoint.new(0.405, on),
		NumberSequenceKeypoint.new(0.51, on),
		NumberSequenceKeypoint.new(0.515, 1),
		NumberSequenceKeypoint.new(0.55, 1),
		NumberSequenceKeypoint.new(0.555, faint),
		NumberSequenceKeypoint.new(0.595, faint),
		NumberSequenceKeypoint.new(0.6, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- A rounded overlay carrying two diagonal stripes of light. Being a gradient, it keeps inside rounded corners.
local function overlay(target: GuiObject, radius: number, strength: number): (Frame, UIGradient)
	local f = Instance.new("Frame")
	f.Name = "Sheen"
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = 2
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = f
	local g = Instance.new("UIGradient")
	g.Rotation = 20
	g.Transparency = band(strength)
	g.Parent = f
	f.Parent = target
	return f, g
end

-- Stripes that drift across forever, for headers and banners.
function Motion.drift(target: GuiObject, radius: number, seconds: number?, strength: number?)
	local f, g = overlay(target, radius, strength or 0.16)
	local period = seconds or 7
	Motion.add(f, function(t)
		g.Offset = Vector2.new((t / period + 0.62) % 1 * 2.2 - 1.1, 0)
	end)
end

-- One quick sweep, now.
function Motion.sweep(target: GuiObject, radius: number)
	if Motion.still() or target:FindFirstChild("Sheen") then
		return
	end
	local f, g = overlay(target, radius, 0.45)
	g.Offset = Vector2.new(-1, 0)
	local tween =
		TweenService:Create(g, TweenInfo.new(0.55, Enum.EasingStyle.Quad), { Offset = Vector2.new(1, 0) })
	tween.Completed:Connect(function()
		f:Destroy()
	end)
	tween:Play()
end

-- A sweep every few seconds, for the button we want pressed.
function Motion.glint(target: GuiObject, radius: number, every: number?)
	local period = every or 3.4
	local f, g = overlay(target, radius, 0.4)
	local late = math.random() * period
	f.Visible = false
	Motion.add(f, function(t)
		local p = ((t + late) % period) / 0.7
		f.Visible = p < 1
		if p < 1 then
			g.Offset = Vector2.new(p * 2 - 1, 0)
		end
	end)
end

local RAY = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0.25),
	NumberSequenceKeypoint.new(1, 1),
})
-- Slowly turning rays behind a prize. The rays fade to nothing at their tips because rotated frames cannot be clipped;
-- for the same reason, never put one inside a scrolling list.
function Motion.halo(parent: GuiObject, size: number, color: Color3, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.Name = "Halo"
	f.BackgroundTransparency = 1
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromOffset(size, size)
	for key, value in props or {} :: { [string]: any } do
		(f :: any)[key] = value
	end
	for i = 0, 5 do
		local ray = Instance.new("Frame")
		ray.BorderSizePixel = 0
		ray.BackgroundColor3 = color
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.fromScale(1, if i % 2 == 0 then 0.13 else 0.07)
		ray.Rotation = i * 30
		local g = Instance.new("UIGradient")
		g.Transparency = RAY
		g.Parent = ray
		ray.Parent = f
	end
	f.Parent = parent
	Motion.add(f, function(t)
		f.Rotation = t * 24 % 360
	end)
	return f
end

---------------------------------------------------------------- movement

-- Gentle floating, out of step with its neighbours.
function Motion.bob(inst: GuiObject, height: number, seconds: number?)
	local home = inst.Position
	local period, phase = seconds or 2.6, math.random() * 6
	Motion.add(inst, function(t)
		local s = math.sin(t / period * 2 * math.pi + phase)
		inst.Position = home + UDim2.fromOffset(0, s * height)
	end)
end

-- Every few seconds a quick shake, like a present that wants opening.
function Motion.rattle(inst: GuiObject, every: number?)
	local period, late = every or 3, math.random() * 2
	Motion.add(inst, function(t)
		local p = (t + late) % period
		inst.Rotation = if p < 0.6 then math.sin(p * 32) * 9 * (1 - p / 0.6) else 0
	end)
end

function Motion.pulse(scale: UIScale, amount: number, seconds: number?)
	local period = seconds or 1
	Motion.add(scale, function(t)
		scale.Scale = 1 + math.abs(math.sin(t / period * math.pi)) * amount
	end)
end

-- A dot pattern sliding down behind its siblings. `target` must clip.
function Motion.dots(target: GuiObject, transparency: number)
	local SIZE = 34
	local l = Instance.new("TextLabel")
	l.Name = "Dots"
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextSize = SIZE
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextTransparency = transparency
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextYAlignment = Enum.TextYAlignment.Top
	local row = string.rep("•  ", 60)
	l.Text = string.rep(row .. "\n " .. row .. "\n", 14)
	l.Size = UDim2.new(1, 0, 1, SIZE * 2)
	l.ZIndex = 0
	l.Parent = target
	Motion.add(l, function(t)
		l.Position = UDim2.fromOffset(0, (t * 9) % (SIZE * 2) - SIZE * 2)
	end)
end

-- Runs a number from one value to another, calling `show` along the way.
function Motion.roll(owner: Instance, from: number, to: number, seconds: number, show: (number) -> ())
	if Motion.still() or from == to then
		show(to)
		return
	end
	task.spawn(function()
		local start = os.clock()
		while owner.Parent do
			local p = math.min(1, (os.clock() - start) / seconds)
			show(from + (to - from) * (1 - (1 - p) ^ 3))
			if p >= 1 then
				break
			end
			task.wait()
		end
	end)
end

-- Items of a grid pop in one after another. Only the first screenful: the rest is out of sight.
function Motion.cascade(root: Instance)
	if Motion.still() then
		return
	end
	for _, layout in root:GetDescendants() do
		if not layout:IsA("UIGridLayout") then
			continue
		end
		local items: { GuiObject } = {}
		for _, child in (layout.Parent :: Instance):GetChildren() do
			if child:IsA("GuiObject") and not child:FindFirstChildWhichIsA("UIScale") then
				table.insert(items, child :: GuiObject)
			end
		end
		table.sort(items, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		for i = 1, math.min(#items, 16) do
			local scale = Instance.new("UIScale")
			scale.Scale = 0.5
			scale.Parent = items[i]
			local tween = TweenService:Create(
				scale,
				TweenInfo.new(
					0.28,
					Enum.EasingStyle.Back,
					Enum.EasingDirection.Out,
					0,
					false,
					(i - 1) * 0.025
				),
				{ Scale = 1 }
			)
			tween.Completed:Connect(function()
				scale:Destroy()
			end)
			tween:Play()
		end
	end
end
return Motion
