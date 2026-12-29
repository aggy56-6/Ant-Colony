--!strict
-- A window onto something larger: drag it with a mouse or finger, flick it, pinch it, turn the wheel, or steer it with a
-- controller (right stick moves, triggers zoom). Positions are points of the ground; what is on it is drawn at `zoom`.
-- Not a ScrollingFrame, because that knows no zoom, and its children lose their clicks to every small slip of a finger.
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local Trove = require(game:GetService("ReplicatedStorage").Shared.Util.Trove)
local Bridge = require(script.Parent.Parent.Parent.Bridge)
local Motion = require(script.Parent.Parent.Motion)
local Ui = require(script.Parent.Parent.Ui)

local SLIP_MOUSE, SLIP_TOUCH = 6, 14 -- real pixels a press may wander and still be a tap
local AFTER = 0.12 -- seconds after a drag in which a click is still the end of that drag
local FRICTION = 3.4 -- how fast a flick dies down
local GLIDE = 7 -- how fast the view closes in on where it should be
local EDGE = 130 -- pixels over the edge at which dragging gets twice as heavy
local STICK = 900 -- pixels a second
local WHEEL, BUTTON = 1.16, 1.35 -- zoom steps
local PRIORITY = 3000 -- above walking, the camera and the shortcuts

export type Bounds = { left: number, right: number, top: number, bottom: number }
export type Options = {
	parent: Instance,
	width: number, -- in virtual pixels
	height: number,
	trove: Trove.Trove,
	bounds: Bounds, -- of what is on the ground
	least: number, -- zoom
	most: number,
	name: string?, -- of the view, "Tree" if not given
	lesson: string, -- what Bridge.did hears when the player moves it
	covered: (Vector2) -> boolean, -- is something of ours over this point of the screen?
	tapped: (Vector2) -> (), -- on this point of the ground; a button there hears of it as well, before or after
	moved: () -> (), -- the view has changed
}
export type Canvas = {
	view: Frame, -- clips
	ground: Frame, -- put things here, (0, 0) in the middle of the world
	at: () -> (number, number, number), -- what is in the middle, and the zoom
	place: (number, number, number) -> (), -- be there at once, in the middle of what is not covered
	glide: (number, number, number?) -> (), -- go there
	zoom: (number, Vector2?) -> (), -- times this, around a point of the screen or the middle
	inset: (number, number?) -> (), -- pixels at the right, and at the foot, that something covers
	dragged: () -> boolean, -- a click now belongs to a drag
}

local Canvas = {}
function Canvas.new(o: Options): Canvas
	local view = Ui.frame({
		Name = o.name or "Tree",
		Size = UDim2.fromOffset(o.width, o.height),
		ClipsDescendants = true,
		Parent = o.parent,
	})
	local scale = Instance.new("UIScale")
	local ground = Ui.frame({ Name = "Ground", ZIndex = 2, Parent = view }, { scale })

	local x, y, zoom = 0, 0, 1
	local vx, vy = 0, 0
	local goal: { x: number, y: number, zoom: number }? = nil
	-- A zoom keeps one point of the ground under one point of the view.
	local pin: { ground: Vector2, view: Vector2, zoom: number }? = nil
	local stick = Vector2.zero
	local cover, low = 0, 0
	local running, moved = false, false

	local fingers: { [InputObject]: Vector2 } = {} -- where each was last
	local first: Vector2? = nil -- where the press began
	local meant = Vector2.zero -- the point of the ground that was there
	local slip = SLIP_MOUSE
	local dragging, endedAt = false, -1
	local handX, handY = 0, 0 -- pixels dragged since the last frame

	local function apply()
		ground.Position = UDim2.fromOffset(o.width / 2 - x * zoom, o.height / 2 - y * zoom)
		if scale.Scale ~= zoom then
			scale.Scale = zoom
		end
		o.moved()
	end
	-- How far the middle of the view may go; the covered part does not count as view.
	local function range(low: number, high: number, size: number, extra: number, z: number): (number, number)
		local half = size / 2 / z
		local from, to = low + half, high - half
		if from > to then
			from, to = (low + high) / 2, (low + high) / 2
		end
		return from, to + extra / z
	end
	local function kept(px: number, py: number, z: number): (number, number)
		local left, right = range(o.bounds.left, o.bounds.right, o.width, cover, z)
		local top, bottom = range(o.bounds.top, o.bounds.bottom, o.height, low, z)
		return math.clamp(px, left, right), math.clamp(py, top, bottom)
	end
	local function over(): (number, number)
		local kx, ky = kept(x, y, zoom)
		return x - kx, y - ky
	end

	local function step(dt: number): boolean
		if dt <= 0 then
			return false
		end
		if dragging then
			local ox, oy = over()
			-- the further past the edge, the heavier; going back is always light
			local function heavy(past: number, push: number): number
				return if past * push > 0 then push / (1 + math.abs(past) * zoom / EDGE) else push
			end
			local dx, dy = heavy(ox, -handX / zoom), heavy(oy, -handY / zoom)
			handX, handY = 0, 0
			x += dx
			y += dy
			local keep = math.exp(-dt * 18)
			vx, vy = vx * keep + dx / dt * (1 - keep), vy * keep + dy / dt * (1 - keep)
			moved = moved or dx ~= 0 or dy ~= 0
		elseif stick.Magnitude > 0 then
			goal, pin = nil, nil
			vx, vy = stick.X * STICK / zoom, stick.Y * STICK / zoom
			x += vx * dt
			y += vy * dt
			moved = true
		else
			local close = 1 - math.exp(-GLIDE * dt)
			local to = goal
			if to then
				x += (to.x - x) * close
				y += (to.y - y) * close
				zoom += (to.zoom - zoom) * close
				if math.abs(to.x - x) + math.abs(to.y - y) < 0.3 and math.abs(to.zoom - zoom) < 0.002 then
					x, y, zoom, goal = to.x, to.y, to.zoom, nil
				end
				vx, vy, moved = 0, 0, true
			end
			local hold = pin
			if hold then
				zoom += (hold.zoom - zoom) * (1 - math.exp(-14 * dt))
				if math.abs(hold.zoom - zoom) < 0.002 then
					zoom, pin = hold.zoom, nil
				end
				x, y = hold.ground.X - hold.view.X / zoom, hold.ground.Y - hold.view.Y / zoom
				vx, vy, moved = 0, 0, true
			end
			if vx ~= 0 or vy ~= 0 then
				x += vx * dt
				y += vy * dt
				local keep = math.exp(-FRICTION * dt)
				vx, vy, moved = vx * keep, vy * keep, true
				if math.abs(vx) + math.abs(vy) < 8 / zoom then
					vx, vy = 0, 0
				end
			end
		end
		if not dragging then -- soft edges
			local ox, oy = over()
			if ox ~= 0 or oy ~= 0 then
				local back = math.exp(-11 * dt)
				local nx, ny = ox * back, oy * back
				if math.abs(nx) + math.abs(ny) < 0.5 then
					nx, ny = 0, 0
				end
				x += nx - ox
				y += ny - oy
				vx *= if ox * vx > 0 then back else 1
				vy *= if oy * vy > 0 then back else 1
				moved = true
			end
		end
		if moved then
			moved = false
			apply()
			return false
		end
		return not dragging and stick.Magnitude == 0
	end
	local function wake()
		if not running then
			running = true
			Motion.run(view, step, function()
				running = false
			end)
		end
	end

	local canvas = {} :: Canvas
	canvas.view, canvas.ground = view, ground
	function canvas.at()
		return x, y, zoom
	end
	function canvas.place(px, py, z)
		x, y = kept(px + cover / 2 / z, py + low / 2 / z, z)
		zoom, vx, vy, goal, pin = z, 0, 0, nil, nil
		apply()
	end
	function canvas.glide(px, py, z)
		if Motion.still() then
			canvas.place(px, py, z or zoom)
			return
		end
		local to = z or zoom
		px, py = kept(px + cover / 2 / to, py + low / 2 / to, to)
		goal, pin = { x = px, y = py, zoom = to }, nil
		wake()
	end
	-- From a point of the screen to pixels from the middle of the view, and what one of them is on the screen.
	local function toView(at: Vector2): (Vector2, number)
		local unit = math.max(0.01, view.AbsoluteSize.X / o.width)
		return (at - view.AbsolutePosition - view.AbsoluteSize / 2) / unit, unit
	end
	function canvas.zoom(factor, around)
		Bridge.did:Fire(o.lesson)
		local from = if around then toView(around) else Vector2.new(-cover / 2, -low / 2)
		local old = pin
		local want = math.clamp((if old then old.zoom else zoom) * factor, o.least, o.most)
		local under = Vector2.new(x + from.X / zoom, y + from.Y / zoom)
		pin = { ground = under, view = from, zoom = want }
		goal = nil
		if Motion.still() then
			zoom, pin = want, nil
			x, y = under.X - from.X / zoom, under.Y - from.Y / zoom
			local ox, oy = over()
			x, y = x - ox, y - oy
			apply()
		else
			wake()
		end
	end
	function canvas.inset(pixels, foot)
		cover, low = pixels, foot or 0
	end
	function canvas.dragged()
		return dragging or os.clock() - endedAt < AFTER
	end

	---------------------------------------------------------------- hands
	local function inside(at: Vector2): boolean
		return Ui.over(view, at) and not o.covered(at)
	end
	local function middle(): (Vector2, number, number) -- of all fingers, how far apart, how many
		local sum, n = Vector2.zero, 0
		for _, at in fingers do
			sum += at
			n += 1
		end
		local centre = if n > 0 then sum / n else sum
		local spread = 0
		for _, at in fingers do
			spread += (at - centre).Magnitude
		end
		return centre, spread, n
	end
	local function release(input: InputObject, isTap: boolean)
		local at = fingers[input]
		if not at then
			return
		end
		fingers[input] = nil
		if next(fingers) then
			return
		end
		first = nil
		if dragging then
			dragging, endedAt = false, os.clock()
			if Motion.still() then
				vx, vy = 0, 0
			end
			wake()
		elseif isTap and inside(at) then
			o.tapped(meant)
		end
	end
	local mouse: InputObject? = nil -- the button; its movement arrives as another object
	o.trove:add(UserInputService.InputBegan:Connect(function(input: InputObject)
		local touch = input.UserInputType == Enum.UserInputType.Touch
		local at = Vector2.new(input.Position.X, input.Position.Y)
		if not (touch or input.UserInputType == Enum.UserInputType.MouseButton1) or not inside(at) then
			return
		end
		if not touch then
			mouse = input
			table.clear(fingers)
		end
		fingers[input] = at
		goal, pin, vx, vy = nil, nil, 0, 0 -- a touch stops the view, wherever it was going
		if not first then
			first, slip = at, if touch then SLIP_TOUCH else SLIP_MOUSE
			handX, handY = 0, 0
			local from = toView(at)
			meant = Vector2.new(x + from.X / zoom, y + from.Y / zoom)
		elseif not dragging then -- a second finger never taps
			dragging = true
			wake()
		end
	end))
	o.trove:add(UserInputService.InputChanged:Connect(function(input: InputObject)
		local at = Vector2.new(input.Position.X, input.Position.Y)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			if inside(at) then
				canvas.zoom(WHEEL ^ math.clamp(input.Position.Z, -3, 3), at)
			end
			return
		end
		local finger = if input.UserInputType == Enum.UserInputType.MouseMovement then mouse else input
		if not finger or not fingers[finger] or not first then
			return
		end
		local before, apart, count = middle()
		fingers[finger] = at
		if not dragging then
			if (at - first).Magnitude < slip then
				return
			end
			dragging = true
			Bridge.did:Fire(o.lesson)
			before = first :: Vector2 -- so the ground catches up with the hand
		end
		local after, now = middle()
		local _, unit = toView(after)
		handX += (after.X - before.X) / unit
		handY += (after.Y - before.Y) / unit
		if count > 1 and apart > 8 then
			local from = toView(after)
			local want = math.clamp(zoom * now / apart, o.least, o.most)
			x += from.X / zoom - from.X / want
			y += from.Y / zoom - from.Y / want
			zoom, moved = want, true
		end
		wake()
	end))
	o.trove:add(UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if mouse then
				release(mouse, true)
				mouse = nil
			end
		else
			release(input, input.UserInputState ~= Enum.UserInputState.Cancel)
		end
	end))
	o.trove:add(UserInputService.WindowFocusReleased:Connect(function()
		for input in table.clone(fingers) do
			release(input, false)
		end
		mouse = nil
	end))

	local function bind(name: string, fn: (any, InputObject) -> boolean, ...: any)
		ContextActionService:BindActionAtPriority(
			name,
			function(_, state: Enum.UserInputState, input: InputObject)
				return if fn(state, input)
					then Enum.ContextActionResult.Sink
					else Enum.ContextActionResult.Pass
			end,
			false,
			PRIORITY,
			...
		)
		o.trove:add(function()
			ContextActionService:UnbindAction(name)
		end)
	end
	-- The wheel is read above; this only keeps it from the camera.
	bind("TreeWheel", function(_, input)
		return inside(Vector2.new(input.Position.X, input.Position.Y))
	end, Enum.UserInputType.MouseWheel)
	bind("TreeStick", function(_, input)
		local at = Vector2.new(input.Position.X, -input.Position.Y)
		stick = if at.Magnitude > 0.2 then at else Vector2.zero
		if stick.Magnitude > 0 then
			wake()
		end
		return true
	end, Enum.KeyCode.Thumbstick2)
	bind("TreeZoom", function(state, input)
		if state == Enum.UserInputState.Begin then
			canvas.zoom(if input.KeyCode == Enum.KeyCode.ButtonL2 then 1 / BUTTON else BUTTON)
		end
		return true
	end, Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonR2)
	return canvas
end
Canvas.BUTTON = BUTTON
return Canvas
