--!strict
-- Everything in the interface that moves by itself: flowing gradients, sheens, halos, bobbing icons, rolling numbers.
-- One loop runs it all. An effect ends with its instance, so callers never clean up, and rests while nobody can see it:
-- every write makes Roblox draw that whole ScreenGui again.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

type Effect = { inst: Instance, run: (number) -> (), seen: boolean }

local STEP = 1 / 30 -- smooth enough for drifting colour, half the cost of every frame
local FRAMES = 48
local LOOK = 4 -- steps between two checks of whether an effect can be seen
local AHEAD = 120 -- pixels outside a list within which things already move
local Motion = {}
local effects: { Effect } = {}
local clock, waiting, round = 0, 0, 0
local running = false

type Moving = { owner: Instance, step: (number) -> boolean, snap: () -> () }
local springs: { Moving } = {} -- only those on the move

Motion.plain = false -- "Low detail": leaves out what is only decoration
Motion.menu = false -- a window is open: decoration steps 20 times a second, because each step redraws all of it
Motion.slower = 1 -- steps are this many times longer on a device that cannot keep up

function Motion.still(): boolean
	return GuiService.ReducedMotionEnabled
end

local function moveSprings(dt: number)
	for i = #springs, 1, -1 do
		local s = springs[i]
		if not s.owner.Parent or s.step(dt) then
			s.snap()
			springs[i] = springs[#springs]
			springs[#springs] = nil
		end
	end
end

-- Hidden, switched off, or scrolled out of its list? Only what is above `inst` counts: effects hide things themselves.
local function canBeSeen(inst: Instance): boolean
	local at = inst.Parent
	local box: GuiObject? = if inst:IsA("GuiObject") then inst :: GuiObject else nil
	while at do
		if at:IsA("GuiObject") then
			local object = at :: GuiObject
			if not object.Visible then
				return false
			elseif box and at:IsA("ScrollingFrame") then
				local from, size = object.AbsolutePosition.Y, object.AbsoluteSize.Y
				local top, tall = box.AbsolutePosition.Y, box.AbsoluteSize.Y
				if top > from + size + AHEAD or top + tall < from - AHEAD then
					return false
				end
			end
			box = box or object
		elseif at:IsA("LayerCollector") then
			return (at :: LayerCollector).Enabled
		end
		at = at.Parent
	end
	return if GuiService.SelectedObject then true else false -- the ring around what a gamepad has selected belongs to no gui
end

local function step(dt: number)
	moveSprings(math.min(dt, 0.05))
	waiting += dt
	if waiting < STEP * math.max(Motion.slower, if Motion.menu then 1.5 else 1) then
		return
	end
	clock += waiting
	waiting = 0
	if Motion.still() then
		return
	end
	round += 1
	for i = #effects, 1, -1 do
		local effect = effects[i]
		if effect.inst.Parent then
			if (round + i) % LOOK == 0 then
				effect.seen = canBeSeen(effect.inst)
			end
			if effect.seen then
				effect.run(clock)
			end
		else -- order does not matter, so fill the gap with the last one
			effects[i] = effects[#effects]
			effects[#effects] = nil
		end
	end
end

local function ensureRunning()
	if not running then
		running = true
		RunService.RenderStepped:Connect(step)
	end
end

export type Spring = {
	to: (number) -> (), -- move there; a new target mid-way bends the movement instead of restarting it
	kick: (number) -> (), -- push it, in units a second
	set: (number) -> (), -- be there at once
}
-- A number on a spring. `frequency` is swings a second; damping 1 just arrives, lower overshoots.
function Motion.spring(
	owner: Instance,
	start: number,
	frequency: number,
	damping: number,
	apply: (number) -> ()
): Spring
	local x, goal, speed = start, start, 0
	local w = frequency * 2 * math.pi
	local moving = false
	local entry: Moving = {
		owner = owner,
		step = function(dt: number): boolean
			local parts = math.ceil(dt * 120)
			local h = dt / parts
			for _ = 1, parts do
				speed += (w * w * (goal - x) - 2 * damping * w * speed) * h
				x += speed * h
			end
			apply(x)
			local small = 0.0015 * math.max(1, math.abs(goal))
			return math.abs(goal - x) < small and math.abs(speed) < small * w
		end,
		snap = function()
			x, speed, moving = goal, 0, false
			apply(goal)
		end,
	}
	local function wake()
		if Motion.still() then
			entry.snap()
		elseif not moving then
			moving = true
			table.insert(springs, entry)
			ensureRunning()
		end
	end
	return {
		to = function(value: number)
			if value ~= goal then
				goal = value
				wake()
			end
		end,
		kick = function(push: number)
			if not Motion.still() then
				speed += push
				wake()
			end
		end,
		set = function(value: number)
			x, goal, speed = value, value, 0
			apply(value)
		end,
	}
end

-- Pictures that can turn: the frame holding a 3D model -> a function taking degrees.
Motion.turners = (setmetatable({}, { __mode = "k" }) :: any) :: { [Instance]: (number) -> () }

-- Calls `run(seconds)` 30 times a second while `inst` has a parent and can be seen. It also runs once now, for the resting look.
function Motion.add(inst: Instance, run: (number) -> ())
	run(clock)
	local dead = false
	inst.Destroying:Connect(function()
		dead = true
	end)
	task.defer(function() -- the caller is usually still building the tree
		if inst.Parent and not dead then
			table.insert(effects, { inst = inst, run = run, seen = true })
		end
	end)
	ensureRunning()
end

function Motion.count(): number
	return #effects
end

---------------------------------------------------------------- flowing colour

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local FLOWS: { [string]: { Color3 } } = {
	gold = { rgb(255, 233, 178), rgb(231, 143, 66), rgb(251, 209, 147), rgb(194, 90, 42) },
	silver = { rgb(255, 240, 207), rgb(204, 180, 146) },
	leaf = { rgb(204, 222, 150), rgb(96, 132, 62) },
	berry = { rgb(255, 178, 140), rgb(184, 62, 36) },
	royal = { rgb(236, 200, 232), rgb(134, 80, 134) },
	amber = { rgb(251, 209, 147), rgb(231, 143, 66) },
	rainbow = { -- for what hardly anybody has
		rgb(255, 233, 178),
		rgb(231, 143, 66),
		rgb(184, 62, 36),
		rgb(134, 80, 134),
		rgb(70, 128, 146),
		rgb(150, 178, 92),
	},
}
-- The first colour of a loop, for words that stand still.
function Motion.brightest(name: string): Color3
	return FLOWS[name][1]
end
local built: { [string]: { ColorSequence } } = {}
function Motion.define(name: string, colors: { Color3 })
	FLOWS[name] = FLOWS[name] or colors
end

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

-- An overlay carrying two diagonal stripes of light. It keeps clear of cut corners.
local INSET = 5
local function overlay(target: GuiObject, strength: number): (Frame, UIGradient)
	local free = if target.Name == "Slab" then 0 else INSET -- a slab is smaller than what one sees of it
	local f = Instance.new("Frame")
	f.Name = "Sheen"
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.Position = UDim2.fromOffset(free, free)
	f.Size = UDim2.new(1, -free * 2, 1, -free * 2)
	f.ZIndex = 2
	local g = Instance.new("UIGradient")
	g.Rotation = 20
	g.Transparency = band(strength)
	g.Parent = f
	f.Parent = target
	return f, g
end

-- One quick sweep, now. `z`: over what of the target it goes.
function Motion.sweep(target: GuiObject, z: number?)
	if Motion.still() or Motion.plain or target:FindFirstChild("Sheen") then
		return
	end
	local f, g = overlay(target, 0.4)
	f.ZIndex = z or 2
	g.Offset = Vector2.new(-1, 0)
	local tween =
		TweenService:Create(g, TweenInfo.new(0.55, Enum.EasingStyle.Quad), { Offset = Vector2.new(1, 0) })
	tween.Completed:Connect(function()
		f:Destroy()
	end)
	tween:Play()
end

-- Two wide stripes of light that go across for ever, for banners.
function Motion.drift(target: GuiObject, seconds: number?, strength: number?)
	local f, g = overlay(target, strength or 0.14)
	local period = seconds or 7
	Motion.add(f, function(t)
		g.Offset = Vector2.new((t / period + 0.62) % 1 * 2.2 - 1.1, 0)
	end)
end

-- Blocks that march along a bar for ever. Every phase is made once and shared.
local STRIPES, STRIPE_FRAMES = 4, 16
local marching: { NumberSequence } = {}
for f = 0, STRIPE_FRAMES - 1 do
	local shift = f / STRIPE_FRAMES
	local function at(u: number): number
		return if (u * STRIPES - shift) % 1 < 0.5 then 0.72 else 1
	end
	local keys = { NumberSequenceKeypoint.new(0, at(0.0001)) }
	for i = 0, STRIPES * 2 do
		local edge = (i / 2 + shift % 0.5) / STRIPES
		if edge > 0.006 and edge < 0.994 then
			table.insert(keys, NumberSequenceKeypoint.new(edge - 0.003, at(edge - 0.004)))
			table.insert(keys, NumberSequenceKeypoint.new(edge + 0.003, at(edge + 0.004)))
		end
	end
	table.insert(keys, NumberSequenceKeypoint.new(1, at(0.9999)))
	marching[f + 1] = NumberSequence.new(keys)
end
function Motion.stripes(target: GuiObject, color: Color3)
	local f, g = overlay(target, 0)
	f.Name = "Stripes"
	f.BackgroundColor3 = color
	f.Position, f.Size = UDim2.new(), UDim2.fromScale(1, 1)
	f.ZIndex = 0 -- behind the words on the bar
	Motion.add(f, function(t)
		g.Transparency = marching[math.floor(t * 10) % STRIPE_FRAMES + 1]
	end)
end

-- A block of light under the pointer. Returns how to move it (0..1 across) and how to put it out.
local LAMP = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.22, 1),
	NumberSequenceKeypoint.new(0.225, 0.88),
	NumberSequenceKeypoint.new(0.775, 0.88),
	NumberSequenceKeypoint.new(0.78, 1),
	NumberSequenceKeypoint.new(1, 1),
})
function Motion.spotlight(target: GuiObject): ((number) -> (), () -> ())
	local f, g = overlay(target, 0)
	f.Name = "Spotlight"
	f.ZIndex = 0 -- behind the words
	g.Transparency = LAMP
	return function(across: number)
		g.Offset = Vector2.new(across - 0.5, 0)
	end, function()
		f:Destroy()
	end
end

-- The end of a bar of light, burning: blocks of uneven length that jump. Put it where the light ends; `tall` is its height.
function Motion.flame(target: GuiObject, tall: number, color: Color3): Frame
	local ROWS = 5
	local root = Instance.new("Frame")
	root.Name = "Flame"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(0, tall)
	local rows: { Frame } = {}
	for i = 1, ROWS do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = color
		f.Position = UDim2.fromOffset(-1, math.floor((i - 1) * tall / ROWS))
		f.Parent = root
		rows[i] = f
	end
	root.Parent = target
	local last = -1
	Motion.add(root, function(t)
		local beat = math.floor(t * 7)
		if beat ~= last then
			last = beat
			for i, f in rows do
				local long = 2 + math.floor(math.abs(math.sin(beat * 1.7 + i * 2.3)) * 4) * 3
				f.Size = UDim2.fromOffset(long, math.ceil(tall / ROWS))
			end
		end
	end)
	return root
end

-- A sweep every few seconds, for the button we want pressed.
function Motion.glint(target: GuiObject, every: number?, strength: number?)
	local period = every or 3.4
	local f, g = overlay(target, strength or 0.4)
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

-- Specks of light drifting up through a panel, `seconds` from the bottom to the top. `target` must clip.
function Motion.motes(target: GuiObject, colors: { Color3 }, count: number, seconds: number)
	for i = 1, if Motion.plain then 0 else count do
		local size = 5 + (i * 5) % 4 * 3
		local f = Instance.new("Frame")
		f.Name = "Mote"
		f.BorderSizePixel = 0
		f.BackgroundColor3 = colors[i % #colors + 1]
		f.Size = UDim2.fromOffset(size, size)
		f.ZIndex = 1
		f.Parent = target
		local x, late, period = (i * 0.618) % 1, (i * 0.37) % 1, seconds * (0.8 + (i * 3) % 7 * 0.1)
		Motion.add(f, function(t)
			local p = (t / period + late) % 1
			f.Position = UDim2.fromScale(x + math.sin(p * 9 + i) * 0.012, 1.02 - p * 1.06)
			f.BackgroundTransparency = 1 - 0.75 * math.sin(p * math.pi)
		end)
	end
end

local GLEAM = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(1, 1),
})
-- Four-pointed sparkles that blink here and there over a card.
function Motion.twinkle(target: GuiObject, count: number)
	if Motion.plain then
		return
	end
	local arms: { { across: Frame, up: Frame } } = {}
	local function arm(name: string, rotation: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromOffset(0, 0)
		f.ZIndex = 3
		local g = Instance.new("UIGradient")
		g.Transparency = GLEAM
		g.Rotation = rotation
		g.Parent = f
		f.Parent = target
		return f
	end
	for i = 1, count do
		arms[i] = { across = arm("Twinkle", 0), up = arm("Twinkle", 90) }
	end
	local seed = math.random() * 100
	Motion.add(arms[1].across, function(t)
		for i, star in arms do
			local beat = t / 1.7 + seed + i / count
			local turn = math.floor(beat)
			local size = math.max(0, math.sin((beat - turn) * math.pi)) * (18 + i * 5)
			-- a new spot every time it goes out
			local at = UDim2.fromScale(
				0.1 + (turn * 0.618 + i * 0.29) % 1 * 0.8,
				0.08 + (turn * 0.381 + i * 0.47) % 1 * 0.42
			)
			star.across.Position, star.up.Position = at, at
			star.across.Size = UDim2.fromOffset(size, 3)
			star.up.Size = UDim2.fromOffset(3, size)
		end
	end)
end

-- Calls `step(seconds since the last frame)` every frame until it answers true or `owner` is gone. For movement that
-- follows the player's hand; everything else belongs in a spring or in `add`.
function Motion.run(owner: Instance, step: (number) -> boolean, finished: (() -> ())?)
	table.insert(springs, { owner = owner, step = step, snap = finished or function() end })
	ensureRunning()
end

-- Runs `draw(0..1)` every frame for `seconds`, then removes the instance.
local function play(inst: Instance, seconds: number, draw: (number) -> ())
	local age = 0
	draw(0)
	table.insert(springs, {
		owner = inst,
		step = function(dt: number): boolean
			age += dt / seconds
			draw(math.min(1, age))
			return age >= 1
		end,
		snap = function()
			inst:Destroy()
		end,
	})
	ensureRunning()
end

-- A ring and sparks jumping off something that was just pressed.
function Motion.burst(target: GuiObject, color: Color3)
	if Motion.still() or Motion.plain or target:FindFirstChild("Burst") then
		return
	end
	local holder = Instance.new("Frame")
	holder.Name = "Burst"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = 9
	local ring = Instance.new("UIStroke")
	ring.Color = color
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.LineJoinMode = Enum.LineJoinMode.Bevel
	ring.Parent = holder
	if target:GetAttribute("Round") then
		ring.LineJoinMode = Enum.LineJoinMode.Round
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = holder
	end
	local sparks: { Frame } = {}
	for i = 1, 8 do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = if i % 2 == 0 then color else Color3.new(1, 1, 1)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Parent = holder
		sparks[i] = f
	end
	holder.Parent = target
	local turn = math.random() * math.pi
	play(holder, 0.45, function(p)
		local out = 1 - (1 - p) ^ 3
		holder.Size = UDim2.new(1, out * 26, 1, out * 26)
		ring.Thickness = 6 * (1 - p)
		ring.Transparency = p
		for i, f in sparks do
			local a = turn + i * math.pi / 4
			local size = 13 * (1 - p)
			f.Size = UDim2.fromOffset(size, size)
			f.Position = UDim2.new(
				0.5 + math.cos(a) * 0.4,
				math.cos(a) * out * 34,
				0.5 + math.sin(a) * 0.4,
				math.sin(a) * out * 34 + p * p * 16
			)
		end
	end)
end

-- Things flying from one place to another along bent paths, e.g. sugar cubes into the wallet. `landed` runs for each.
function Motion.fly(
	layer: GuiObject,
	from: Vector2,
	to: Vector2,
	count: number,
	make: () -> GuiObject,
	landed: () -> ()
)
	if Motion.still() then
		landed()
		return
	end
	for i = 1, count do
		task.delay(i * 0.045, function()
			if not layer.Parent then
				return
			end
			local f = make()
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Parent = layer
			local size = f.Size
			local a = i * 2.4
			local side = from + Vector2.new(math.cos(a), math.sin(a)) * (60 + i % 3 * 40)
			play(f, 0.75, function(p)
				local q = p * p * (3 - 2 * p)
				local at = from:Lerp(side, math.min(1, p * 2.5)):Lerp(to, q * q)
				f.Position = UDim2.fromOffset(at.X, at.Y)
				local s = if p < 0.2 then p * 5 else 1 - 0.4 * q
				f.Size = UDim2.new(0, size.X.Offset * s, 0, size.Y.Offset * s)
				f.Rotation = a * 40 + p * 260
				if p >= 1 then
					landed()
				end
			end)
		end)
	end
end

-- Slides something in from `offset` pixels away, on a spring.
function Motion.arrive(inst: GuiObject, offset: Vector2, late: number?)
	if Motion.still() then
		return
	end
	local home = inst.Position
	local slide = Motion.spring(inst, 1, 2.6, 0.62, function(k)
		inst.Position = home + UDim2.fromOffset(offset.X * k, offset.Y * k)
	end)
	slide.set(1)
	task.delay(late or 0, function()
		if inst.Parent then
			slide.to(0)
		else
			inst.Position = home
		end
	end)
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

-- Hangs and swings a few degrees, like a sign on a rope. Not inside scrolling lists: turned things are not clipped.
function Motion.sway(inst: GuiObject, degrees: number, seconds: number?)
	local period, phase = seconds or 3, math.random() * 6
	Motion.add(inst, function(t)
		inst.Rotation = math.sin(t / period * 2 * math.pi + phase) * degrees
	end)
end

-- Words that rise off something and fade, such as "+1" from a card that was just bought.
function Motion.float(target: GuiObject, make: () -> TextLabel)
	if Motion.still() then
		return
	end
	local label = make()
	label.Parent = target
	local home = label.Position
	local rim = label:FindFirstChildWhichIsA("UIStroke") :: any
	play(label, 0.9, function(p)
		local out = 1 - (1 - p) ^ 3
		label.Position = home + UDim2.fromOffset(0, -70 * out)
		local fade = math.max(0, p * 2 - 1)
		label.TextTransparency = fade
		if rim then
			rim.Transparency = fade
		end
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
