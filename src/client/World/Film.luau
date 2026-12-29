--!strict
-- Plays a short film: bars, words, a skip button, and a camera that belongs to the film until it ends exactly where the
-- game's own takes over. Any button skips it: the bars close like an eye and open again at home, so there is never a cut.
-- Whatever happens on the way, an error in the film included, the player gets camera, controls and interface back.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Trove = require(ReplicatedStorage.Shared.Util.Trove)
local Bridge = require(Client.Bridge)
local CameraController = require(Client.Controllers.CameraController)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local View = require(Client.UI.View)
local Pointer = require(script.Parent.Pointer)

export type Script = {
	length: number, -- seconds
	hold: number?, -- seconds the first picture stands still
	title: string,
	under: string,
	titleAt: number,
	titleY: number?, -- share of the screen from the top
	skip: string, -- words on the button
	tap: boolean?, -- a tap or click anywhere skips it too
	lines: { { from: number, to: number, text: string } },
	sounds: { { at: number, name: string } },
	plot: CFrame, -- the film ends at this plot's gate
	stage: (Folder) -> (number) -> (), -- builds what it needs in the folder, and returns what moves it
	view: (home: CFrame, homeFov: number, t: number) -> (CFrame, number),
	dress: ((root: Frame, tall: number) -> (number) -> ())?, -- more to see on the screen; `tall` = height of a bar
	covered: (() -> boolean)?, -- the first picture waits for as long as this says that nobody sees it
}

local Film = { NAME = "Cutscene" }
local BLINK = 0.3 -- seconds the bars take to close, and to open again
local EASE = 0.5 -- seconds in which the game's own camera takes over
local SLOWEST = 1 / 20 -- a hitch slows the film instead of cutting a piece out of it
local PATIENCE = 2.5 -- lengths after which it ends, however slow the device is
local WINCE = 0.4 -- seconds in which a tap is still one meant for what was there before
local WIDER, WIDEST = 1.35, 100 -- on an upright screen: how much more a view takes in, and the most degrees
local LAND = 1.5 -- seconds before the end in which it goes back to the game's own
local PRIORITY = Enum.RenderPriority.Camera.Value + 2 -- over the overhead view
local playing = false

function Film.playing(): boolean
	return playing
end

---------------------------------------------------------------- bars, words and the skip button

type Curtain = { step: (number) -> (), close: () -> (), leave: () -> () }
local function curtain(trove: Trove.Trove, show: Script, skip: () -> ()): Curtain
	local player = Players.LocalPlayer :: Player
	local gui = trove:add(Instance.new("ScreenGui"))
	gui.Name = Film.NAME
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 500 -- under the loading screen, over everything else
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	View.update(gui.AbsoluteSize)
	local scale = Instance.new("UIScale")
	scale.Scale = View.scale
	local root = Ui.frame(
		{ Name = "Root", Size = UDim2.fromScale(1 / View.scale, 1 / View.scale), Parent = gui },
		{ scale }
	)
	local tall = View.height * 0.11
	local bars: { Motion.Spring } = {}
	local lids: { Frame } = {}
	for _, top in { true, false } do
		local bar = Ui.frame({
			AnchorPoint = Vector2.new(0, if top then 0 else 1),
			Position = UDim2.fromScale(0, if top then 0 else 1),
			Size = UDim2.new(1, 0, 0, tall),
			BackgroundColor3 = Theme.ink,
			ZIndex = 4,
			Parent = root,
		})
		table.insert(lids, bar)
		table.insert(
			bars,
			Motion.spring(bar, 1, 2.2, 1, function(k)
				bar.Size = UDim2.new(1, 0, 0, math.max(0, tall * k))
			end)
		)
	end
	local line = Ui.fit("", if View.compact then 40 else 48, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -tall - 22),
		Size = UDim2.new(0.8, 0, 0, 56),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = root,
	}, 4)
	local title = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, show.titleY or 0.3),
		Size = UDim2.new(0.86, 0, 0, 190),
		Visible = false,
		Parent = root,
	})
	local size = Instance.new("UIScale")
	size.Parent = title
	local pop = Motion.spring(title, 1, 2.6, 0.42, function(value)
		size.Scale = math.max(0.01, value)
	end)
	Motion.halo(title, 620, Color3.fromRGB(255, 226, 120), { ZIndex = 0 })
	Ui.title(show.title, if View.compact then 92 else 108, "gold", {
		Size = UDim2.new(1, 0, 0, 116),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = title,
	}, 7)
	Ui.fit(show.under, 44, {
		Position = UDim2.fromOffset(0, 118),
		Size = UDim2.new(1, 0, 0, 50),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = title,
	}, 4)
	local kind = Pointer.kind()
	local button = Ui.button(if kind == "gamepad" then `{show.skip} (B)` else show.skip, "bark", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -30, 1, -(tall - View.touch) / 2),
		Size = UDim2.fromOffset(if kind == "gamepad" then 250 else 200, View.touch),
		TextSize = 30,
		ZIndex = 5,
		Selectable = false,
		Parent = root,
	}, skip)
	local extra = if show.dress then show.dress(root, tall) else nil
	return {
		step = function(t: number)
			if extra then
				extra(t)
			end
			local text = ""
			for _, l in show.lines do
				if t >= l.from and t < l.to then
					text = l.text
					line.TextTransparency = 1 - math.min(1, (t - l.from) * 5, (l.to - t) * 5)
				end
			end
			line.Text = text
			if t >= show.titleAt and not title.Visible then
				title.Visible = true
				pop.set(0.2)
				pop.to(1)
			end
		end,
		-- Both bars meet in the middle. Yields until they have.
		close = function()
			button.root.Visible = false
			for _, lid in lids do
				Ui.tween(lid, BLINK, { Size = UDim2.new(1, 0, 0.5, 2) })
			end
			task.wait(BLINK)
			title.Visible, line.Text = false, ""
			for i, lid in lids do
				lid.Size = UDim2.new(1, 0, 0.5, 2)
				bars[i].set(View.height * 0.5 / tall)
			end
		end,
		leave = function()
			button.root.Visible = false
			line.Text = ""
			for _, bar in bars do
				bar.to(0)
			end
			Ui.tween(size, 0.35, { Scale = 0 })
		end,
	}
end

---------------------------------------------------------------- playing it

-- Returns what opens the bars again.
local function run(show: Script, trove: Trove.Trove, camera: Camera, homeFov: number): () -> ()
	local over = false
	local function skip()
		over = true
	end
	local folder = trove:add(Instance.new("Folder"))
	folder.Name = Film.NAME
	folder.Parent = Workspace
	local move = show.stage(folder)
	local screen = curtain(trove, show, skip)
	local t, seen, heard = 0, 0, 0
	trove:add(UserInputService.InputBegan:Connect(function(input: InputObject)
		local key, kind = input.KeyCode, input.UserInputType
		if
			show.tap
				and seen > WINCE
				and (kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1)
			or seen > 0
				and (key == Enum.KeyCode.Space or key == Enum.KeyCode.Return or key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.ButtonB)
		then
			skip()
		end
	end))

	local function frame(dt: number)
		if seen > 0 or not show.covered or not show.covered() then
			seen += dt
		end
		if seen > (show.hold or 0) then
			t += math.min(dt, SLOWEST)
		end
		while show.sounds[heard + 1] and t > show.sounds[heard + 1].at do
			heard += 1
			Bridge.sound:Fire(show.sounds[heard].name)
		end
		camera.CameraType = Enum.CameraType.Scriptable -- a spawning avatar takes it back
		-- asked every time: the avatar may only arrive while the film is running
		local home = CameraController.arrival(show.plot)
		local at, fov = show.view(home, homeFov, math.min(t, show.length))
		if View.upright then
			local wide = math.min(WIDEST, math.deg(2 * math.atan(math.tan(math.rad(fov) / 2) * WIDER)))
			fov += (wide - fov) * math.clamp((show.length - t) / LAND, 0, 1)
		end
		camera.CFrame, camera.FieldOfView = at, fov
		move(t)
		screen.step(t)
	end
	RunService:BindToRenderStep(Film.NAME, PRIORITY, function(dt)
		local ok, problem = pcall(frame :: any, dt)
		if not ok and not over then
			warn("[Film] " .. tostring(problem))
			over = true
		end
	end)
	while not over and t < show.length and seen < show.length * PATIENCE do
		task.wait()
	end
	if t < show.length and not Motion.still() then
		screen.close()
	end
	return screen.leave
end

-- Yields until it has ended or was skipped.
function Film.play(show: Script)
	if playing then
		return
	end
	playing = true
	local trove = Trove.new()
	local camera = Workspace.CurrentCamera :: Camera
	local homeFov = camera.FieldOfView
	Bridge.cinema:Fire(true)
	CameraController.hold(true)
	camera.CameraType = Enum.CameraType.Scriptable
	local leave: (() -> ())? = nil
	local ok, problem = pcall(function()
		leave = run(show, trove, camera, homeFov) :: any
	end)
	if not ok then
		warn("[Film] " .. tostring(problem))
		trove:clean()
	end
	RunService:UnbindFromRenderStep(Film.NAME)
	local last = CameraController.arrival(show.plot)
	camera.CFrame, camera.FieldOfView = last, homeFov
	camera.CameraType = Enum.CameraType.Custom
	CameraController.hold(false)
	-- Roblox's camera stands a little differently, so the film's last view melts into it.
	local eased = 0
	RunService:BindToRenderStep("CutsceneEnd", PRIORITY, function(dt)
		eased += dt / EASE
		if eased >= 1 then
			RunService:UnbindFromRenderStep("CutsceneEnd")
			return
		end
		local k = eased * eased * (3 - 2 * eased)
		camera.CFrame = last:Lerp(camera.CFrame, k)
	end)
	playing = false
	if leave then
		leave()
	end
	Bridge.cinema:Fire(false)
	task.delay(0.9, function()
		trove:clean()
	end)
end
return Film
