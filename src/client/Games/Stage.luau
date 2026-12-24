--!strict
-- What the minigames share on the player's own device: the clock that runs Logic at thirty ticks a second, one-thumb
-- controls for finger, mouse, keys and gamepad, "3, 2, 1" with a picture of what to do, score and banners, flying
-- numbers, crumbs, light and the camera. A game brings its rules and a `Scene` that draws them. Everything it puts into
-- the world or on the screen is in `stage.trove` and gone after `stop`.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local UI = Client.UI
local Palette = require(Shared.Config.Palette)
local Kit = require(Shared.Models.Kit)
local Fighters = require(Shared.Models.Trial)
local Trove = require(Shared.Util.Trove)
local Bridge = require(Client.Bridge)
local Movers = require(Client.Effects.Movers)
local Pace = require(Client.Pace)
local State = require(Client.State)
local Icons = require(UI.Icons)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Ui = require(UI.Ui)
local View = require(UI.View)
local Pointer = require(Client.World.Pointer)
local Host = require(script.Parent.Host)

export type Control = "tap" | "aim" | "lanes" -- one button; run to the finger; a tap on either half of the screen
export type Marker = { at: (Vector3) -> () }
export type Stage = {
	trove: Trove.Trove,
	folder: Folder,
	mine: Color3, -- the colony's colour
	hud: Frame, -- in virtual pixels, below the score
	time: number, -- seconds of drawing so far
	plain: boolean, -- "Low detail", or a device that cannot keep up
	say: (at: Vector3, text: string, color: Color3) -> (),
	crumbs: (at: Vector3, color: Color3, count: number, size: number, force: number) -> (),
	jolt: (push: number) -> (),
	banner: (title: string, text: string?) -> (),
	mark: (height: number) -> Marker, -- the arrow over the ant that is yours
}
export type Scene<S> = {
	keep: (S) -> (), -- before each tick: where everybody was
	listen: (...any) -> (),
	draw: (S, alpha: number, dt: number) -> (), -- how far into the next tick (0..1)
	camera: (wide: number) -> (CFrame, Vector3), -- `wide` > 1 on a screen that shows less to the sides; what it looks at
	fov: () -> number,
	-- for "aim": how far to the right of her a point of the screen is, in studs
	aim: ((Vector2) -> number)?,
}
export type Hint = {
	touch: string,
	mouse: string,
	gamepad: string,
	good: { string }, -- icons
	bad: { string },
	counts: boolean, -- the score is worth watching during the game
}
export type Rules<S> = {
	new: (number, any?) -> S,
	step: (S, number, any?) -> boolean,
	score: (S) -> number,
	done: (S) -> boolean,
}

local TICKS = 30
local SLOWEST = 1 / 12 -- a hitch slows the game down instead of skipping a piece of it
local PRIORITY = 3200
local LEFT, RIGHT, ACTION = 1, 2, 4
local COUNT = 0.85 -- seconds a number of the countdown
local HINT_AFTER = 2.5 -- seconds the picture stays once the game runs
local SHAKE_FADE, SHAKE_MOST = 6, 1
local NUMBERS, NUMBER_LIFE = 8, 0.8
-- Far from the yard and from the arena of Last Ant Standing, on the yard's own level: the sun shines there.
local ORIGIN = Vector3.new(6000, 0, -6000)
local PARK = CFrame.new(ORIGIN + Vector3.new(0, 2000, 0))

local Stage = { ORIGIN = ORIGIN, PARK = PARK, LEFT = LEFT, RIGHT = RIGHT, ACTION = ACTION }

---------------------------------------------------------------- controls

-- Returns the byte for the next tick. A press shorter than a tick still counts once.
local function controls(trove: Trove.Trove, control: Control, aim: () -> ((Vector2) -> number)?): () -> number
	local held: { [any]: number } = {}
	local fresh = 0
	local finger: InputObject? = nil
	local stick = 0
	local function press(key: any, bit: number)
		held[key] = bit
		fresh = bit32.bor(fresh, bit)
	end

	local function bindKeys(name: string, bit: number, ...: Enum.KeyCode)
		ContextActionService:BindActionAtPriority(
			name,
			function(_, state: Enum.UserInputState, input: InputObject)
				if state == Enum.UserInputState.Begin then
					press(input.KeyCode, bit)
				else
					held[input.KeyCode] = nil
				end
				return Enum.ContextActionResult.Sink
			end,
			false,
			PRIORITY,
			...
		)
		trove:add(function()
			ContextActionService:UnbindAction(name)
		end)
	end
	local K = Enum.KeyCode
	bindKeys("GameLeft", LEFT, K.A, K.Left, K.DPadLeft)
	bindKeys("GameRight", RIGHT, K.D, K.Right, K.DPadRight)
	bindKeys("GameAction", ACTION, K.Space, K.W, K.Up, K.E, K.ButtonA, K.ButtonR2)
	ContextActionService:BindActionAtPriority("GameStick", function(_, _, input: InputObject)
		local x = input.Position.X
		stick = if x < -0.35 then LEFT elseif x > 0.35 then RIGHT else 0
		return Enum.ContextActionResult.Sink
	end, false, PRIORITY, K.Thumbstick1)
	trove:add(function()
		ContextActionService:UnbindAction("GameStick")
	end)

	local function points(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
	end
	local function half(input: InputObject): number
		local camera = Workspace.CurrentCamera :: Camera
		return if input.Position.X < camera.ViewportSize.X / 2 then LEFT else RIGHT
	end
	trove:add(UserInputService.InputBegan:Connect(function(input: InputObject, sunk: boolean)
		if sunk or not points(input) then
			return
		elseif control == "aim" then
			finger = input
		else
			press(input, if control == "tap" then ACTION else half(input))
		end
	end))
	trove:add(UserInputService.InputEnded:Connect(function(input: InputObject)
		held[input] = nil
		if input == finger then
			finger = nil
		end
	end))
	trove:add(UserInputService.WindowFocusReleased:Connect(function()
		table.clear(held)
		finger, stick = nil, 0
	end))

	return function()
		local bits = bit32.bor(fresh, stick)
		fresh = 0
		for _, bit in held do
			bits = bit32.bor(bits, bit)
		end
		local toward = aim()
		if finger and toward then
			local at = if finger.UserInputType == Enum.UserInputType.Touch
				then finger.Position
				else UserInputService:GetMouseLocation()
			local off = toward(Vector2.new(at.X, at.Y))
			-- close enough is there: she must not tremble under the finger
			bits = bit32.bor(bits, if off < -0.9 then LEFT elseif off > 0.9 then RIGHT else 0)
		end
		return if bits % 4 == LEFT + RIGHT then bits - LEFT - RIGHT else bits
	end
end

---------------------------------------------------------------- the picture of what to do

local function key(text: string, wide: number, x: number, parent: Instance): Frame
	return Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, x, 0.5, 0),
		Size = UDim2.fromOffset(wide, 62),
		BackgroundColor3 = Theme.white,
		Parent = parent,
	}, {
		Ui.corner(14),
		Ui.stroke(4),
		Ui.gradient(Theme.white, Color3.fromRGB(196, 190, 204)),
		Ui.label(text, 32, {
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = Theme.ink,
		}),
	})
end

-- A finger on a phone, or the keys, doing what the player is about to do.
local function demonstrate(parent: Frame, control: Control, device: string)
	local WIDE = 230
	local function pressed(inst: GuiObject, down: number)
		inst.BackgroundTransparency = 0.45 * down
		inst.Rotation = 0
		(inst :: any).Position = UDim2.new(inst.Position.X.Scale, inst.Position.X.Offset, 0.5, down * 9)
	end
	if device == "touch" then
		local phone = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(WIDE, 112),
			BackgroundColor3 = Theme.tones.dew.lip,
			Parent = parent,
		}, { Ui.corner(18), Ui.stroke(5, Theme.white) })
		if control == "lanes" then
			Ui.frame({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(0, 4, 1, -24),
				BackgroundColor3 = Theme.white,
				BackgroundTransparency = 0.5,
				Parent = phone,
			})
		end
		local ring = Ui.stroke(5, Theme.spark) :: UIStroke
		local wave = Ui.frame(
			{ AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Parent = phone },
			{ Ui.round(), ring }
		)
		local tip = Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(56, 56),
			BackgroundColor3 = Color3.fromRGB(255, 214, 178),
			ZIndex = 3,
			Parent = phone,
		}, { Ui.round(), Ui.stroke(4) })
		Motion.add(tip, function(t)
			local beat = t / 0.9
			local down = math.clamp(math.sin(beat * 2 * math.pi) * 2, 0, 1)
			local x = 0.5
			if control == "lanes" then
				x = if beat % 2 < 1 then 0.25 else 0.75
			elseif control == "aim" then
				x, down = 0.5 + 0.32 * math.sin(t * 2.2), 1
			end
			local size = 66 - 14 * down
			tip.Size, tip.Position = UDim2.fromOffset(size, size), UDim2.fromScale(x, 0.55)
			local out = (beat % 1) * 80
			wave.Size, wave.Position = UDim2.fromOffset(out, out), UDim2.fromScale(x, 0.55)
			ring.Transparency = beat % 1
		end)
		return
	end
	local pad = device == "gamepad"
	if control == "tap" then
		local cap = key(if pad then "A" else "SPACE", if pad then 66 else 190, 0, parent)
		Motion.add(cap, function(t)
			pressed(cap, math.clamp(math.sin(t * 7) * 2, 0, 1))
		end)
	else
		local a = key(if pad then "<" else "A", 74, -50, parent)
		local d = key(if pad then ">" else "D", 74, 50, parent)
		Motion.add(a, function(t)
			local turn = math.sin(t * 3.5)
			pressed(a, math.clamp(turn * 4, 0, 1))
			pressed(d, math.clamp(-turn * 4, 0, 1))
		end)
	end
end

local function icons(parent: Instance, names: { string }, sign: string, x: number)
	local box = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, x, 0, 186),
		Size = UDim2.fromOffset(210, 70),
		BackgroundColor3 = if sign == "yes" then Theme.tones.leaf.lip else Theme.tones.berry.lip,
		BackgroundTransparency = 0.25,
		Parent = parent,
	}, {
		Ui.corner(16),
		Ui.list("x", 4, {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})
	Icons.at(sign, 44, { LayoutOrder = 0, Parent = box })
	for i, name in names do
		Icons.at(name, 58, { LayoutOrder = i, Parent = box })
	end
end

---------------------------------------------------------------- the screen

type Screen = {
	hud: Frame,
	score: (number) -> (),
	count: (string) -> (),
	banner: (string, string?) -> (),
	forget: () -> (), -- the picture may go
	step: (number) -> (),
}
local function newScreen(trove: Trove.Trove, control: Control, hint: Hint): Screen
	local gui = trove:add(Instance.new("ScreenGui"))
	gui.Name = "MiniGame"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 25
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local scale = Instance.new("UIScale")
	local root = Ui.frame({ Name = "Root", Parent = gui }, { scale })
	local function fit()
		scale.Scale = View.scale
		root.Size = UDim2.fromScale(1 / View.scale, 1 / View.scale)
	end
	fit()
	local hud = Ui.frame({ Name = "Hud", Size = UDim2.fromScale(1, 1), Parent = root })
	local pill, label = Ui.pill("0", if View.compact then 40 else 36, Theme.soilDark, {
		Name = "Score",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(18, View.top + 6),
		BackgroundTransparency = 0.2,
		Parent = hud,
	})
	label.TextColor3 = Theme.spark
	pill.Visible = hint.counts
	local grow = Instance.new("UIScale")
	grow.Parent = pill
	local bump = Motion.spring(pill, 1, 4, 0.4, function(value)
		grow.Scale = math.clamp(value, 0.8, 1.6)
	end)

	local function big(size: number, y: number, flow: string): (TextLabel, Motion.Spring)
		local zoom = Instance.new("UIScale")
		local title = Ui.title("", size, flow, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, y),
			Size = UDim2.new(1, -40, 0, size + 10),
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
			ZIndex = 5,
			Parent = hud,
		}, 6)
		zoom.Parent = title
		return title,
			Motion.spring(title, 0, 2.8, 0.45, function(value)
				zoom.Scale = math.max(0.01, value)
				title.Visible = value > 0.05
			end)
	end
	local number, numberPop = big(150, 0.27, "gold")
	local title, titlePop = big(92, 0.3, "gold")
	local text = Ui.fit("", 36, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.3, 54),
		Size = UDim2.new(0.9, 0, 0, 44),
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Parent = hud,
	}, 4)

	local device = Pointer.kind()
	local card = Ui.frame({
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(620, 266),
		Parent = hud,
	})
	local picture = Ui.frame({ Size = UDim2.new(1, 0, 0, 122), Parent = card })
	demonstrate(picture, control, device)
	Ui.fit(
		if device == "touch" then hint.touch elseif device == "gamepad" then hint.gamepad else hint.mouse,
		46,
		{
			Name = "Words",
			Position = UDim2.fromOffset(0, 126),
			Size = UDim2.new(1, 0, 0, 54),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = card,
		},
		4.5
	)
	icons(card, hint.good, "yes", -112)
	icons(card, hint.bad, "no", 112)

	local shown, left = "", 0
	return {
		hud = hud,
		score = function(value)
			local words = `{value}`
			if words ~= shown then
				shown, label.Text = words, words
				bump.kick(2)
			end
		end,
		count = function(words)
			number.Text = words
			numberPop.set(if Motion.still() then 1 else 0.3)
			numberPop.to(if words == "" then 0 else 1)
		end,
		banner = function(words, more)
			title.Text, text.Text = words, more or ""
			text.Visible = more ~= nil
			titlePop.set(if Motion.still() then 1 else 0.3)
			titlePop.to(1)
			left = 1.8
		end,
		forget = function()
			card:Destroy()
		end,
		step = function(dt)
			if left > 0 then
				left -= dt
				if left <= 0 then
					titlePop.to(0)
					text.Visible = false
				end
			end
			if scale.Scale ~= View.scale then
				fit()
			end
		end,
	}
end

---------------------------------------------------------------- the world

type Number = { host: Part, gui: BillboardGui, label: TextLabel, at: Vector3, t: number }
local function numbers(folder: Folder): ((Vector3, string, Color3) -> (), (number) -> ())
	local list: { Number } = {}
	for i = 1, NUMBERS do
		local host =
			Kit.block(folder, PARK, Vector3.one * 0.2, { transparency = 1, shadow = false, name = "Number" })
		local gui = Instance.new("BillboardGui")
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.Size = UDim2.fromScale(9, 2.8)
		gui.Enabled = false
		local label = Ui.fit("", 90, {
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = gui,
		}, 3)
		gui.Parent = host
		list[i] = { host = host, gui = gui, label = label, at = Vector3.zero, t = 9 }
	end
	local turn = 1
	return function(at, text, color)
		local n = list[turn]
		turn = turn % NUMBERS + 1
		n.at, n.t = at, 0
		n.label.Text, n.label.TextColor3 = text, color
		n.host.CFrame = CFrame.new(at)
		n.gui.Enabled = true
	end, function(dt)
		for _, n in list do
			if n.t < NUMBER_LIFE then
				n.t += dt
				local k = math.min(1, n.t / NUMBER_LIFE)
				n.host.CFrame = CFrame.new(n.at + Vector3.new(0, 4 * (1 - (1 - k) ^ 2), 0))
				n.label.TextTransparency = math.max(0, k - 0.6) / 0.4
				if k >= 1 then
					n.gui.Enabled = false
				end
			end
		end
	end
end

-- A blocky arrow that bobs over the player's own ant, with "YOU" on it: nobody must have to look for themselves.
local function newMark(stage: Stage, height: number): Marker
	local model = Kit.model("You")
	for i, wide in { 0.9, 2, 3.1 } do
		Kit.block(model, CFrame.new(0, i * 0.62, 0), Vector3.new(wide, 0.62, 0.9), {
			color = Kit.rgb(255, 206, 30),
			shadow = false,
		})
	end
	local sign =
		Kit.block(model, CFrame.new(0, 3.6, 0), Vector3.one * 0.2, { transparency = 1, shadow = false })
	local gui = Instance.new("BillboardGui")
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Size = UDim2.fromScale(6, 2)
	Ui.fit("YOU", 60, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.spark,
		Parent = gui,
	}, 3)
	gui.Parent = sign
	model.Parent = stage.folder
	return {
		at = function(spot)
			local bob = if Motion.still() then 0 else math.abs(math.sin(stage.time * 4.5)) * 0.7
			model:PivotTo(CFrame.new(spot + Vector3.new(0, height + bob, 0)))
		end,
	}
end

-- Lamps nobody sees, above what the camera looks at: the yard may be in the middle of its night.
local function lamps(folder: Folder): (Vector3) -> ()
	local list: { [Part]: Vector3 } = {}
	for _, off in { Vector3.new(-26, 24, 12), Vector3.new(26, 24, 12), Vector3.new(0, 30, -14) } do
		local lamp = Kit.block(folder, PARK, Vector3.one, { transparency = 1, shadow = false, name = "Lamp" })
		Kit.light(lamp, Color3.fromRGB(255, 240, 214), 60, 1)
		list[lamp] = off
	end
	return function(focus)
		for lamp, off in list do
			lamp.Position = focus + off
		end
	end
end

---------------------------------------------------------------- a run

function Stage.run<S>(
	run: Host.Run,
	host: Host.Host,
	rules: Rules<S>,
	control: Control,
	hint: Hint,
	build: (Stage, S) -> Scene<S>
): Host.Playing
	local trove = Trove.new()
	local folder = trove:add(Instance.new("Folder"))
	folder.Name = "MiniGame"
	local screen = newScreen(trove, control, hint)
	local say, drift = numbers(folder)
	local light = lamps(folder)
	local shake = 0
	local stage: Stage
	stage = {
		trove = trove,
		folder = folder,
		mine = Palette.colony[State.me.identity.color] or Palette.colony[1],
		hud = screen.hud,
		time = 0,
		plain = false,
		say = say,
		crumbs = function(at, color, count, size, force)
			if stage.plain then
				count = math.ceil(count / 3)
			end
			for i = 1, count do
				local a = i * 2.4 + at.X
				Movers.scatter({
					shape = if i % 2 == 0 then "ball" else "block",
					size = Vector3.one * size,
					color = color,
				}, at, Vector3.new(math.cos(a) * force, force * 0.9, math.sin(a) * force), 0.55)
			end
		end,
		jolt = function(push)
			if State.me.settings.cameraShake ~= false and not Motion.still() then
				shake = math.min(SHAKE_MOST, math.max(shake, push))
			end
		end,
		banner = screen.banner,
		mark = function(height)
			return newMark(stage, height)
		end,
	}
	local s = rules.new(run.seed, run.entry)
	local scene = build(stage, s)
	local read = controls(trove, control, function()
		return scene.aim
	end)

	local waited, counted, ran, ahead = 0, 0, 0, 0
	local hinted, over = true, false
	local function tick()
		local input = read()
		scene.keep(s)
		if rules.step(s, input, scene.listen) then
			host.input(input)
		end
		ran += 1 / TICKS
		if hinted and ran > HINT_AFTER then
			hinted = false
			screen.forget()
		end
	end
	local function frame(dt: number)
		dt = math.min(dt, SLOWEST)
		stage.plain = Pace.level > 1 or State.me.settings.lowDetail == true
		if host.halted() then
			dt = 0
			read() -- what is pressed during a pause must not count after it
		elseif waited < COUNT * 3 then
			waited += dt
			local n = math.floor(waited / COUNT) + 1
			if n ~= counted then
				counted = n
				screen.count(if n > 3 then "GO!" else `{4 - n}`)
				Bridge.sound:Fire(if n > 3 then "horn" else "tick", if n > 3 then 1.3 else 1)
				if n > 3 then
					trove:add(task.delay(0.7, function()
						screen.count("")
					end))
				end
			end
			read()
		elseif not rules.done(s) then
			ahead += dt * TICKS
			while ahead >= 1 and not rules.done(s) do
				ahead -= 1
				tick()
			end
			if rules.done(s) then
				ahead = 1
			end
			screen.score(rules.score(s))
		elseif not over then
			over = true
			host.over(rules.score(s))
		end
		stage.time += dt
		scene.draw(s, math.min(1, ahead), dt)
		drift(dt)
		screen.step(dt)

		local camera = Workspace.CurrentCamera :: Camera
		local size = camera.ViewportSize
		local cf, focus = scene.camera(math.clamp(1.6 / (size.X / math.max(1, size.Y)), 1, 2.4))
		light(focus)
		shake *= math.exp(-SHAKE_FADE * dt)
		if shake > 0.02 then
			local t = stage.time * 26
			cf *= CFrame.new(math.noise(t, 0.5) * shake * 2.4, math.noise(0.5, t) * shake * 2.4, 0)
		end
		camera.CameraType = Enum.CameraType.Scriptable -- a spawning avatar takes it back
		camera.CFrame, camera.FieldOfView = cf, scene.fov()
	end
	folder.Parent = Workspace
	frame(0)
	RunService:BindToRenderStep("MiniGame", Enum.RenderPriority.Camera.Value + 1, frame)
	trove:add(function()
		RunService:UnbindFromRenderStep("MiniGame")
	end)
	return {
		stop = function()
			trove:clean()
		end,
	}
end

-- The whole ant in one colour: "the blue one" is easier to follow than a band round its middle. Eyes and jaws stay.
function Stage.paint(rig: Fighters.Rig, color: Color3)
	for i, part in rig.body.parts do
		local was = rig.colors[i]
		if was == color then
			rig.colors[i] = Kit.shade(color, 0.5)
		elseif was.R > was.B + 0.1 and was.R < 0.86 then
			rig.colors[i] = Kit.shade(color, math.clamp((was.R - 0.62) * 1.1, -0.45, 0.2))
		end
		part.Color = rig.colors[i]
	end
end

-- Four colours for the others, none of them like the player's own.
function Stage.others(mine: Color3): { Color3 }
	local list = {}
	for _, i in { 1, 4, 3, 5, 2, 7 } do
		local color = Palette.colony[i]
		local r, g, b = color.R - mine.R, color.G - mine.G, color.B - mine.B
		if r * r + g * g + b * b > 0.12 then
			table.insert(list, color)
		end
	end
	return list
end
return Stage
