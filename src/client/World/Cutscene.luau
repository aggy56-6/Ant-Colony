--!strict
-- The opening: seven seconds from the Picnic, over the yard and down to the player's own mound, ending exactly where the
-- game camera takes over. Any button skips it: the bars close like an eye and open again at home, so there is never a cut.
-- It only ever plays for a colony that has done nothing yet.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Palette = require(Shared.Config.Palette)
local Ants = require(Shared.Models.Ants)
local Trove = require(Shared.Util.Trove)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local CameraController = require(Client.Controllers.CameraController)
local Motion = require(Client.UI.Motion)
local Theme = require(Client.UI.Theme)
local Ui = require(Client.UI.Ui)
local View = require(Client.UI.View)
local Pointer = require(script.Parent.Pointer)

type Key = { t: number, at: Vector3, look: Vector3, fov: number }

local Cutscene = {}
Cutscene.LENGTH = 7
local HOLD = 0.3 -- seconds the first picture stands still while the loading screen fades
local BLINK = 0.3 -- seconds the bars take to close, and to open again
local EASE = 0.5 -- seconds in which the game's own camera takes over
local SLOWEST = 1 / 20 -- a hitch slows the film instead of cutting a piece out of it

-- In the plot's own frame: the Picnic is at z = -620, the Twig Camp at -205, the plot's front edge at -96.
-- Two shots with a cut between them. The last key is added at run time: it depends on where the avatar stands.
local FEAST: { Key } = {
	{ t = 0, at = Vector3.new(34, 7, -580), look = Vector3.new(-16, 18, -642), fov = 56 },
	{ t = 1, at = Vector3.new(22, 16, -566), look = Vector3.new(-12, 17, -636), fov = 60 },
	{ t = 2, at = Vector3.new(4, 34, -544), look = Vector3.new(-6, 14, -624), fov = 66 },
}
local FLIGHT: { Key } = {
	{ t = 2, at = Vector3.new(-26, 74, -520), look = Vector3.new(0, 14, -300), fov = 72 },
	{ t = 3.2, at = Vector3.new(-10, 58, -370), look = Vector3.new(0, 8, -200), fov = 82 },
	{ t = 4.3, at = Vector3.new(4, 30, -226), look = Vector3.new(0, 4, -140), fov = 86 },
	{ t = 5.4, at = Vector3.new(17, 7, -146), look = Vector3.new(-2, 5, -88), fov = 72 },
}
local CUT = 2
local LINES = {
	{ from = 0.25, to = 1.9, text = "A yard full of food..." },
	{ from = 2.2, to = 4.4, text = "...and it's up for grabs!" },
}
local TITLE_AT = 5.1

local function spline(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: number): Vector3
	return (b * 2 + (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * u * u + (b * 3 - a - c * 3 + d) * u ^ 3) * 0.5
end

-- Where the camera is `t` seconds in. `home` is the view the film ends on, in world space.
function Cutscene.view(plot: CFrame, home: CFrame, homeFov: number, t: number): (CFrame, number)
	local keys = FEAST
	if t >= CUT then
		local last = plot:ToObjectSpace(home)
		keys = table.clone(FLIGHT)
		table.insert(keys, {
			t = Cutscene.LENGTH,
			at = last.Position,
			look = last.Position + last.LookVector * 28,
			fov = homeFov,
		})
	end
	local i = 1
	while i < #keys - 1 and t >= keys[i + 1].t do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local before, after = keys[math.max(1, i - 1)], keys[math.min(#keys, i + 2)]
	local u = math.clamp((t - a.t) / (b.t - a.t), 0, 1)
	if keys[i + 1].t == Cutscene.LENGTH then
		u = 1 - (1 - u) ^ 2 -- settles into place
	end
	local at = spline(before.at, a.at, b.at, after.at, u)
	local look = spline(before.look, a.look, b.look, after.look, u)
	return plot * CFrame.lookAt(at, look), a.fov + (b.fov - a.fov) * u
end

---------------------------------------------------------------- the marching column

local LOOKS = { "worker_crumb", "worker_leaf", "worker_crumb", "worker" }
local GAP, SPEED, FROM = 9, 11, -196
type Actor = { rig: Ants.Rig, x: number, z: number }

-- Workers carrying their loads home along the lane. Returns how to move them on.
function Cutscene.column(plot: CFrame, color: Color3, count: number, parent: Instance): (number) -> ()
	local actors: { Actor } = {}
	for i = 1, count do
		local rig = Ants.build(LOOKS[i % #LOOKS + 1], color, 1.05)
		rig.model.Parent = parent
		table.insert(
			actors,
			{ rig = rig, x = if i % 2 == 0 then 3.4 else -3.4, z = FROM + (i - 1) // 2 * GAP + i % 2 * 4 }
		)
	end
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	local pose: Ants.State = { moving = 1, attack = 0, fly = false, gait = 0 }
	return function(t: number)
		table.clear(parts)
		table.clear(frames)
		local used = 0
		for i, actor in actors do
			local gone = t * SPEED
			pose.gait = gone / actor.rig.stride + i * 0.37
			local sway = math.sin(t * 2 + i) * 0.4
			local root = plot
				* CFrame.new(actor.x + sway, 0.24, actor.z + gone)
				* CFrame.Angles(0, math.pi, 0)
			Ants.pose(actor.rig, root, t + i, pose, frames, used)
			table.move(actor.rig.parts, 1, #actor.rig.parts, used + 1, parts)
			used += #actor.rig.parts
		end
		Workspace:BulkMoveTo(parts :: { any }, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

---------------------------------------------------------------- bars, words and the skip button

type Curtain = { step: (number) -> (), close: () -> (), leave: () -> () }
local function curtain(trove: Trove.Trove, skip: () -> ()): Curtain
	local player = Players.LocalPlayer :: Player
	local gui = trove:add(Instance.new("ScreenGui"))
	gui.Name = "Cutscene"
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
		Position = UDim2.fromScale(0.5, 0.3),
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
	Ui.title("Build your colony!", if View.compact then 92 else 108, "gold", {
		Size = UDim2.new(1, 0, 0, 116),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = title,
	}, 7)
	Ui.fit(player.DisplayName .. "'s Mound", 44, {
		Position = UDim2.fromOffset(0, 118),
		Size = UDim2.new(1, 0, 0, 50),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = title,
	}, 4)
	local kind = Pointer.kind()
	local button = Ui.button(if kind == "gamepad" then "Skip Intro (B)" else "Skip Intro", "bark", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -30, 1, -(tall - View.touch) / 2),
		Size = UDim2.fromOffset(if kind == "gamepad" then 250 else 200, View.touch),
		TextSize = 30,
		ZIndex = 5,
		Selectable = false,
		Parent = root,
	}, skip)
	return {
		step = function(t: number)
			local text = ""
			for _, l in LINES do
				if t >= l.from and t < l.to then
					text = l.text
					line.TextTransparency = 1 - math.min(1, (t - l.from) * 5, (l.to - t) * 5)
				end
			end
			line.Text = text
			if t >= TITLE_AT and not title.Visible then
				title.Visible = true
				pop.set(0.2)
				pop.to(1)
				Bridge.sound:Fire("queen")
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

-- Yields until it has ended or was skipped. The first picture waits for as long as `covered` says that nobody sees it.
function Cutscene.play(plot: CFrame, colony: Color3?, covered: (() -> boolean)?)
	local trove = Trove.new()
	local camera = Workspace.CurrentCamera :: Camera
	local homeFov = camera.FieldOfView
	local over = false
	local function skip()
		over = true
	end
	Bridge.cinema:Fire(true)
	CameraController.hold(true)
	camera.CameraType = Enum.CameraType.Scriptable

	local folder = trove:add(Instance.new("Folder"))
	folder.Name = "Cutscene"
	folder.Parent = Workspace
	local march = Cutscene.column(
		plot,
		colony or Palette.colony[1],
		if State.me.settings.lowDetail == true then 6 else 12,
		folder
	)
	local show = curtain(trove, skip)
	local t, seen, horn = 0, 0, false
	trove:add(UserInputService.InputBegan:Connect(function(input: InputObject)
		local key = input.KeyCode
		if
			seen > 0
			and (
				key == Enum.KeyCode.Space
				or key == Enum.KeyCode.Return
				or key == Enum.KeyCode.ButtonA
				or key == Enum.KeyCode.ButtonB
			)
		then
			skip()
		end
	end))

	RunService:BindToRenderStep("Cutscene", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if seen > 0 or not covered or not covered() then
			seen += dt
		end
		if seen > HOLD then
			t += math.min(dt, SLOWEST)
		end
		if t > CUT and not horn then
			horn = true
			Bridge.sound:Fire("horn")
		end
		camera.CameraType = Enum.CameraType.Scriptable -- a spawning avatar takes it back
		-- asked every time: the avatar may only arrive while the film is running
		local home = CameraController.arrival(plot)
		camera.CFrame, camera.FieldOfView = Cutscene.view(plot, home, homeFov, math.min(t, Cutscene.LENGTH))
		march(t)
		show.step(t)
	end)
	while not over and t < Cutscene.LENGTH do
		task.wait()
	end
	if t < Cutscene.LENGTH and not Motion.still() then
		show.close()
	end
	RunService:UnbindFromRenderStep("Cutscene")
	local last = CameraController.arrival(plot)
	camera.CFrame, camera.FieldOfView = last, homeFov
	camera.CameraType = Enum.CameraType.Custom
	CameraController.hold(false)
	-- Roblox's camera stands a little differently, so the film's last view melts into it.
	local eased = 0
	RunService:BindToRenderStep("CutsceneEnd", Enum.RenderPriority.Camera.Value + 1, function(dt)
		eased += dt / EASE
		if eased >= 1 then
			RunService:UnbindFromRenderStep("CutsceneEnd")
			return
		end
		local k = eased * eased * (3 - 2 * eased)
		camera.CFrame = last:Lerp(camera.CFrame, k)
	end)
	show.leave()
	Bridge.cinema:Fire(false)
	task.delay(0.9, function()
		trove:clean()
	end)
end
return Cutscene
