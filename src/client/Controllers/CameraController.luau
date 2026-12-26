--!strict
-- The War Table's overhead view, which also serves to aim spells, from higher above and straighter down. The normal third-person camera is Roblox's own; it is only turned the way the avatar
-- faces after a spawn or a teleport, which Roblox does not do by itself.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Game = require(Shared.Config.Game)
local Territories = require(Shared.Config.Territories)
local Trove = require(Shared.Util.Trove)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local ContextBar = require(Client.World.ContextBar)
local Pointer = require(Client.World.Pointer)

local PITCH = math.rad(62)
local NEAR, FAR = 110, 950 -- camera distance from the point it looks at
local START = 420
local EAGLE_PITCH, EAGLE_START = math.rad(80), 270 -- to aim a spell
local GLIDE = 7 -- how fast the view follows a tap, per second
local LOOK = 3 -- seconds after the player moved the view until it follows an army again
local PAN = 0.9 -- view distances per second
local EDGE = 14 -- pixels from the screen edge that scroll the view
local BLEND = 0.55 -- seconds
local BOUND = Territories.WORLD_RADIUS * 0.85
local PRIORITY = 3100 -- above walking and the phone thumbstick (3000), below world modes
local ARRIVAL = 60 -- studs in one frame: a spawn or a teleport, never a walk
local ARRIVAL_PITCH = 0.15 -- nearly level, so the name over the base is in view
local FIRST_ZOOM = 28 -- far enough out to see the mound over the avatar
local NEAREST_ZOOM = 0.5 -- Roblox's own default

local CameraController = {}
type Overhead = {
	trove: Trove.Trove,
	saved: CFrame,
	from: CFrame,
	blend: number, -- 0 = saved view, 1 = overhead
	leaving: boolean,
	focus: Vector3,
	yaw: number,
	distance: number,
	wantDistance: number,
	pitch: number,
	wantPitch: number,
	glideTo: Vector3?, -- where a tap wants the middle of the view
	steered: number, -- when the player last moved it themselves
	eagle: boolean, -- something is being aimed, or an army watched
	before: number?, -- how far away the War Table was when that began; nil = it was not in use
}
local overhead: Overhead? = nil
local stick = Vector3.zero -- left thumbstick
local FORWARD, BACK = Vector3.new(0, 0, -1), Vector3.new(0, 0, 1)
local LEFT, RIGHT = Vector3.new(-1, 0, 0), Vector3.new(1, 0, 0)
local keys: { { key: Enum.KeyCode, push: Vector3 } } = {
	{ key = Enum.KeyCode.W, push = FORWARD },
	{ key = Enum.KeyCode.Up, push = FORWARD },
	{ key = Enum.KeyCode.S, push = BACK },
	{ key = Enum.KeyCode.Down, push = BACK },
	{ key = Enum.KeyCode.A, push = LEFT },
	{ key = Enum.KeyCode.Left, push = LEFT },
	{ key = Enum.KeyCode.D, push = RIGHT },
	{ key = Enum.KeyCode.Right, push = RIGHT },
}

-- Roblox's movement scripts. Off while overhead, so phones lose the thumbstick and jump button too.
local function setControls(on: boolean)
	local scripts = (Players.LocalPlayer :: Player):FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if module then
		local controls = (require :: any)(module):GetControls()
		if on then
			controls:Enable()
		else
			controls:Disable()
		end
	end
end

function CameraController.isOverhead(): boolean
	return overhead ~= nil and not (overhead :: Overhead).leaving
end

local function view(o: Overhead): CFrame
	return CFrame.new(o.focus)
		* CFrame.Angles(0, o.yaw, 0)
		* CFrame.Angles(-o.pitch, 0, 0)
		* CFrame.new(0, 0, o.distance)
end

local function clamped(p: Vector3): Vector3
	local flat = Vector3.new(p.X, 0, p.Z)
	return if flat.Magnitude > BOUND then flat.Unit * BOUND else flat
end

local function moveFocus(o: Overhead, offset: Vector3)
	o.glideTo, o.steered = nil, os.clock()
	local p = o.focus + CFrame.Angles(0, o.yaw, 0):VectorToWorldSpace(offset)
	o.focus = clamped(p)
end

local function finish(o: Overhead)
	if overhead == o then
		overhead = nil
		o.trove:clean()
	end
end

local function leave()
	local o = overhead
	if o and not o.leaving then
		o.leaving = true
		o.from = (Workspace.CurrentCamera :: Camera).CFrame
		o.blend = 0
		ContextBar.hide("overhead")
	end
end

local function step(o: Overhead, dt: number)
	local camera = Workspace.CurrentCamera :: Camera
	o.blend = math.min(1, o.blend + dt / BLEND)
	local ease = 1 - (1 - o.blend) ^ 3
	if o.leaving then
		camera.CFrame = o.from:Lerp(o.saved, ease)
		if o.blend >= 1 then
			finish(o)
		end
		return
	end
	local push = Vector3.zero
	if not UserInputService:GetFocusedTextBox() then
		for _, k in keys do
			if UserInputService:IsKeyDown(k.key) then
				push += k.push
			end
		end
	end
	if Pointer.kind() == "mouse" then
		local at, size = UserInputService:GetMouseLocation(), camera.ViewportSize
		push += Vector3.new(
			(if at.X >= size.X - EDGE then 1 else 0) - (if at.X <= EDGE then 1 else 0),
			0,
			(if at.Y >= size.Y - EDGE then 1 else 0) - (if at.Y <= EDGE then 1 else 0)
		)
	end
	push += stick
	if push.Magnitude > 1 then
		push = push.Unit
	end
	if push.Magnitude > 0 then
		moveFocus(o, push * o.distance * PAN * dt)
	end
	local glide = o.glideTo
	if glide then
		o.focus = o.focus:Lerp(glide, 1 - math.exp(-GLIDE * dt))
	end
	o.pitch += (o.wantPitch - o.pitch) * (1 - math.exp(-6 * dt))
	o.distance += (o.wantDistance - o.distance) * (1 - math.exp(-10 * dt))
	camera.CFrame = if o.blend < 1 then o.from:Lerp(view(o), ease) else view(o)
end

local function enter(eagle: boolean)
	if overhead then
		return
	end
	local player = Players.LocalPlayer :: Player
	local camera = Workspace.CurrentCamera :: Camera
	local slot = nil
	for key, plot in State.world.plots do
		if plot.owner == tostring(player.UserId) then
			slot = tonumber(key)
		end
	end
	local character = player.Character
	local home = Territories.plotCFrame(slot or 1)
	local o: Overhead = {
		trove = Trove.new(),
		saved = camera.CFrame,
		from = camera.CFrame,
		blend = 0,
		leaving = false,
		focus = Vector3.zero,
		yaw = math.atan2(-home.LookVector.X, -home.LookVector.Z), -- own plot at the bottom, Picnic ahead
		distance = if eagle then EAGLE_START else START,
		wantDistance = if eagle then EAGLE_START else START,
		pitch = if eagle then EAGLE_PITCH else PITCH,
		wantPitch = if eagle then EAGLE_PITCH else PITCH,
		steered = -math.huge,
		eagle = eagle,
	}
	overhead, stick = o, Vector3.zero
	setControls(false)
	o.trove:add(function()
		setControls(true)
	end)
	local start = if character then character:GetPivot().Position else home.Position
	moveFocus(o, CFrame.Angles(0, -o.yaw, 0):VectorToWorldSpace(Vector3.new(start.X, 0, start.Z)))
	o.steered = -math.huge

	local cameraType, fov = camera.CameraType, camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	o.trove:add(function()
		camera.CameraType = cameraType
		camera.FieldOfView = fov
	end)
	local body = character and character:FindFirstChild("HumanoidRootPart")
	if body and body:IsA("BasePart") then
		local part = body :: BasePart
		local anchored = part.Anchored
		part.Anchored = true
		o.trove:add(function()
			part.Anchored = anchored
		end)
	end
	o.trove:add(player.CharacterRemoving:Connect(function()
		finish(o)
		ContextBar.hide("overhead")
	end))

	-- Bound actions swallow walking keys and touches, so the avatar and the default camera both stay still.
	local function bind(
		name: string,
		fn: (state: Enum.UserInputState, input: InputObject) -> boolean?,
		...: any
	)
		ContextActionService:BindActionAtPriority(name, function(_name, state, input)
			return if fn(state, input) == false
				then Enum.ContextActionResult.Pass
				else Enum.ContextActionResult.Sink
		end, false, PRIORITY, ...)
		o.trove:add(function()
			ContextActionService:UnbindAction(name)
		end)
	end
	local walking: { Enum.KeyCode } = { Enum.KeyCode.Space }
	for _, k in keys do
		table.insert(walking, k.key)
	end
	bind("OverheadWalk", function()
		return nil
	end, table.unpack(walking))
	bind("OverheadLeave", function(state)
		if state == Enum.UserInputState.Begin then
			Bridge.warCamera:Fire(false)
		end
		return nil
	end, Enum.KeyCode.Q, Enum.KeyCode.ButtonB)
	bind("OverheadStick", function(_state, input)
		stick = if input.Position.Magnitude > 0.15
			then Vector3.new(input.Position.X, 0, -input.Position.Y)
			else Vector3.zero
		return nil
	end, Enum.KeyCode.Thumbstick1)
	local function zoom(factor: number)
		o.wantDistance = math.clamp(o.wantDistance * factor, math.min(NEAR, o.wantDistance), FAR)
	end
	bind("OverheadZoom", function(state, input)
		if state == Enum.UserInputState.Begin then
			zoom(if input.KeyCode == Enum.KeyCode.ButtonL1 then 1.35 else 1 / 1.35)
		end
		return nil
	end, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1)

	bind("OverheadWheel", function(_state, input)
		zoom(1.15 ^ -input.Position.Z)
		return nil
	end, Enum.UserInputType.MouseWheel)

	-- One finger or the held mouse drags the ground along; two fingers pinch.
	local fingers: { [InputObject]: Vector3 } = {}
	local function dragBy(delta: Vector3)
		local perPixel = 2
			* o.distance
			* math.tan(math.rad(camera.FieldOfView) / 2)
			/ math.max(1, camera.ViewportSize.Y)
		moveFocus(o, Vector3.new(-delta.X, 0, -delta.Y / math.sin(o.pitch)) * perPixel)
	end
	bind("OverheadTouch", function(state, input)
		if state == Enum.UserInputState.Begin then
			fingers[input] = input.Position
			return false -- the tap itself may still pick something
		end
		local last = fingers[input]
		if last then
			local other: Vector3? = nil
			for finger, position in fingers do
				if finger ~= input then
					other = position
				end
			end
			if state == Enum.UserInputState.Change then
				if other then
					local before, after = (last - other).Magnitude, (input.Position - other).Magnitude
					zoom(math.clamp(before / math.max(after, 1), 0.8, 1.25))
				else
					dragBy(input.Position - last)
				end
				fingers[input] = input.Position
			else
				fingers[input] = nil
			end
		end
		return false
	end, Enum.UserInputType.Touch)
	local held: Vector3? = nil
	o.trove:add(UserInputService.InputBegan:Connect(function(input, processed)
		if
			not processed
			and (
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.MouseButton2
			)
		then
			held = input.Position
		elseif input.KeyCode == Enum.KeyCode.Escape then
			Bridge.warCamera:Fire(false)
		end
	end))
	o.trove:add(UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement and held then
			dragBy(input.Position - held)
			held = input.Position
		end
	end))
	o.trove:add(UserInputService.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.MouseButton2
		then
			held = nil
		end
	end))

	RunService:BindToRenderStep("Overhead", Enum.RenderPriority.Camera.Value + 1, function(dt)
		step(o, dt)
		ContextBar.step()
	end)
	o.trove:add(function()
		RunService:UnbindFromRenderStep("Overhead")
	end)
	if eagle then
		return -- SpellController has a bar of its own
	end
	ContextBar.show("overhead", "Tap a place to give orders", {
		{
			text = "Back down",
			key = "Q",
			pad = "B",
			tone = "berry",
			run = function()
				Bridge.warCamera:Fire(false)
			end,
		},
	})
end

-- The view a spell is aimed from: high above this spot, movable like the War Table's. Nil gives the camera and the avatar
-- back, or the War Table if that was where it began. Asked for again at once, before the view has left, it stays where it is.
function CameraController.eagle(at: Vector3?, distance: number?)
	local o = overhead
	local far = distance or EAGLE_START
	if not at then
		if o and o.eagle then
			local before = o.before
			o.eagle, o.before = false, nil
			if before then
				o.wantPitch, o.wantDistance = PITCH, before
			else
				leave()
			end
		end
		return
	end
	if o and o.leaving then
		o.leaving, o.eagle = false, true
		o.from, o.blend = (Workspace.CurrentCamera :: Camera).CFrame, 0
		o.wantPitch, o.wantDistance = EAGLE_PITCH, far
		o.focus, o.glideTo, o.steered = clamped(at), nil, -math.huge
	elseif o then
		o.before, o.eagle = o.wantDistance, true
		o.wantPitch, o.wantDistance = EAGLE_PITCH, far
		o.glideTo, o.steered = clamped(at), -math.huge
	else
		enter(true)
		local new = overhead :: any
		new.focus = clamped(at)
		new.distance, new.wantDistance = far, far
	end
end

-- Moves the middle of the view there, until the player moves it.
function CameraController.glide(at: Vector3)
	if overhead then
		overhead.glideTo = clamped(at)
	end
end

-- Keeps the middle of the view on something that moves, except for a while after the player looked elsewhere.
function CameraController.follow(at: Vector3)
	local o = overhead
	if o and os.clock() - o.steered > LOOK then
		o.glideTo = clamped(at)
	end
end

-- How far away the player wants the overhead view.
function CameraController.zoom(): number?
	return if overhead then overhead.wantDistance else nil
end

-- The spot on the ground the middle of the overhead view is on.
function CameraController.focus(): Vector3?
	return if overhead and not overhead.leaving then overhead.focus else nil
end

-- What an arriving player sees: over the avatar's shoulder, looking slightly down.
local function arrivalView(root: CFrame): CFrame
	local ahead = Vector3.new(root.LookVector.X, -ARRIVAL_PITCH, root.LookVector.Z)
	local head = root.Position + Vector3.new(0, 2, 0)
	return CFrame.lookAt(head - ahead.Unit * FIRST_ZOOM, head)
end

-- The view after spawning at home, for a film to end on. The avatar may still be on its way.
function CameraController.arrival(plot: CFrame): CFrame
	local character = (Players.LocalPlayer :: Player).Character
	local at = if character then character:GetPivot() else nil
	local gate = plot * CFrame.new(0, 3, -Game.PLOT_TILES * Game.TILE / 2 - 10) * CFrame.Angles(0, math.pi, 0)
	return arrivalView(if at and (at.Position - gate.Position).Magnitude < 20 then at else gate)
end

-- While held, something else moves the camera and the avatar stands still.
local held, first = false, true
local last: Vector3? = nil
local toward: Vector3? = nil -- where to look after the next arrival
function CameraController.hold(on: boolean)
	held = on
	setControls(not on)
	if not on then
		last, first = nil, true -- take over the way a fresh spawn does
	end
end

-- The same for as long as something needs the player's controls but not the camera. The view is the borrower's to put
-- back; only after a spawn or a teleport meanwhile it starts afresh.
function CameraController.lend(on: boolean)
	held = on
end

local function followArrivals()
	local player = Players.LocalPlayer :: Player
	RunService:BindToRenderStep("FaceArrival", Enum.RenderPriority.Camera.Value - 1, function()
		local character = player.Character
		local body = character and character:FindFirstChild("HumanoidRootPart")
		if not body or overhead or held then
			return
		end
		local root = (body :: BasePart).CFrame
		if not last or (root.Position - last).Magnitude > ARRIVAL then
			-- the default camera keeps this direction and its own distance
			local camera = Workspace.CurrentCamera :: Camera
			camera.CFrame =
				arrivalView(if toward then CFrame.lookAt(root.Position, root.Position + toward) else root)
			toward = nil
			if first then
				first = false
				player.CameraMinZoomDistance = FIRST_ZOOM -- pushes the default camera out, then lets go
				task.delay(0.5, function()
					player.CameraMinZoomDistance = NEAREST_ZOOM
				end)
			end
		end
		last = root.Position
	end)
end

function CameraController.Init()
	followArrivals()
	Bridge.warCamera:Connect(function(on)
		if on and State.ready then
			enter(false)
		elseif not on then
			leave()
		end
	end)
	Bridge.arrived:Connect(function(way)
		if overhead then
			ContextBar.hide("overhead")
			finish(overhead) -- no flight back to where the avatar stood
		end
		last, toward = nil, way
	end)
end
return CameraController
