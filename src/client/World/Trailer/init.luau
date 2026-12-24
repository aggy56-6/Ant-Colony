--!strict
-- Films the trailer. Only in Studio, and only in a place whose Workspace has the attribute Trailer = true.
-- To film, set the attribute TrailerScene on Workspace to "all" or to a scene in `Shots`; it is cleared at the end.
-- TrailerTall lays the camera on its side and hides the menus: turned upright, the recording is a sharp 9:16 picture.
-- TrailerRate (1 = real time) slows the film down, for a computer that cannot draw it at full speed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Palette = require(Shared.Config.Palette)
local Territories = require(Shared.Config.Territories)
local Ants = require(Shared.Models.Ants)
local Trove = require(Shared.Util.Trove)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local CameraController = require(Client.Controllers.CameraController)
local Calm = require(Client.Calm)
local Facts = require(Client.UI.Facts)
local View = require(Client.UI.View)
local Sides = require(Client.World.Sides)
local Acts = require(script.Acts)
local Shots = require(script.Shots)
local Veil = require(script.Veil)

local SLATE = 0.5 -- seconds of plain colour before and after a take, for finding it in the recording
local SLATE_COLOR = Color3.fromRGB(255, 0, 255)
local SLOWEST = 1 / 15 -- a hitch slows the film instead of cutting a piece out of it
local STEP = "Trailer"
local VEILED = 0.32 -- seconds something takes to cover the lens, or to leave it
local PATIENCE = 40 -- seconds a scene may take to get ready
-- What stays off the screen even in the player's own view
local NEVER =
	{ Windows = true, Overlay = true, Notice = true, Cutscene = true, Chat = true } :: { [string]: boolean }
local WIDE = 16 / 9
local TALL = 0.82 -- of the lens: a tall picture is narrow, and shows more above and below

local Trailer = {}

function Trailer.enabled(): boolean
	return RunService:IsStudio() and Workspace:GetAttribute("Trailer") == true
end

-- A column that walks along -Z of `from`, two abreast. Returns how to move it on.
local function column(walk: Shots.Walk, frame: CFrame, color: Color3, parent: Instance): (number) -> ()
	local rigs: { Ants.Rig } = {}
	for i = 1, walk.count do
		local rig = Ants.build(walk.looks[(i - 1) % #walk.looks + 1], color, 1.05)
		rig.model.Parent = parent
		table.insert(rigs, rig)
	end
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	local pose: Ants.State = { moving = 1, attack = 0, fly = false, gait = 0 }
	return function(t: number)
		table.clear(parts)
		table.clear(frames)
		local used = 0
		for i, rig in rigs do
			local side = if walk.count == 1 then 0 elseif i % 2 == 0 then 3.4 else -3.4
			local gone = t * walk.speed
			pose.gait = gone / rig.stride + i * 0.37
			local root = frame * walk.from * CFrame.new(side, 0.24, (i - 1) // 2 * 9 + i % 2 * 3 - gone)
			Ants.pose(rig, root, t + i, pose, frames, used)
			table.move(rig.parts, 1, #rig.parts, used + 1, parts)
			used += #rig.parts
		end
		Workspace:BulkMoveTo(parts :: { any }, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Lays an interface layer out for the 16:9 picture that is cut from the middle of a wider window.
local function frameLayer(layer: Instance, zoom: number)
	local root = (layer:FindFirstChildWhichIsA("Frame") :: any) :: Frame?
	local scale = root and (root:FindFirstChildWhichIsA("UIScale") :: any) :: UIScale?
	if root and scale then
		local size = (Workspace.CurrentCamera :: Camera).ViewportSize
		scale.Scale = View.scale * zoom
		root.AnchorPoint = Vector2.new(0.5, 0.5)
		root.Position = UDim2.fromScale(0.5, 0.5)
		root.Size = UDim2.fromScale(math.min(1, size.Y * WIDE / size.X) / View.scale, 1 / View.scale)
	end
end

-- Takes everything off the screen that is not the yard: menus, labels, Roblox's own buttons and the avatar.
local function clearStage(trove: Trove.Trove): ({ [string]: number }?, boolean, boolean) -> ()
	local player = Players.LocalPlayer :: Player
	local gui = player:WaitForChild("PlayerGui")
	local hidden: { [LayerCollector]: boolean } = {}
	local function top(on: boolean)
		pcall(function()
			StarterGui:SetCore("TopbarEnabled", on)
		end)
	end
	local chat, emotes = Enum.CoreGuiType.Chat, Enum.CoreGuiType.EmotesMenu
	for _, kind in { chat, emotes } do
		local was = StarterGui:GetCoreGuiEnabled(kind)
		StarterGui:SetCoreGuiEnabled(kind, false)
		trove:add(function()
			StarterGui:SetCoreGuiEnabled(kind, was)
		end)
	end
	top(false)
	trove:add(function()
		top(true)
		for layer, was in hidden do
			if layer.Parent then
				layer.Enabled = was
			end
		end
	end)
	-- every frame: labels come and go with the distance, and the avatar resets itself. `keep` are layers the take shows
	-- `play` is the player's own view: everything but what is in NEVER; `body` shows the avatar
	return function(keep: { [string]: number }?, play: boolean, body: boolean)
		for _, child in gui:GetChildren() :: { any } do
			if child:IsA("LayerCollector") and child.Name ~= STEP then
				local on = if play
					then not NEVER[child.Name] and not hidden[child]
					else keep ~= nil and keep[child.Name] ~= nil
				if not play then
					if child.Enabled and not on then
						hidden[child] = true
					end
					child.Enabled = on
				elseif not on and child.Enabled then
					hidden[child], child.Enabled = true, false
				end
				if keep and on and keep[child.Name] then
					frameLayer(child, keep[child.Name])
				end
			end
		end
		-- farms that glow when they are full tell a player something, and a film nothing
		local glow = Workspace:FindFirstChild("FullGlow")
		local pillars: { Instance } = if glow and not play then glow:GetChildren() else {}
		for _, pillar in pillars do
			(pillar :: BasePart).LocalTransparencyModifier = 1
			local lamp = pillar:FindFirstChildOfClass("PointLight")
			if lamp then
				(lamp :: PointLight).Enabled = false
			end
		end
		local character = player.Character
		if character then
			for _, part in character:GetDescendants() do
				if part:IsA("BasePart") then
					(part :: BasePart).LocalTransparencyModifier = if body then 0 else 1
				end
			end
		end
	end
end

local filming = false
-- Yields until the scene, or the whole film, has been played.
function Trailer.play(scene: string)
	local slot = tonumber(Facts.slotOf(State.world, tostring((Players.LocalPlayer :: Player).UserId)) or "")
	local only = Shots.first(scene)
	if filming or not Trailer.enabled() or not slot or not (only or scene == "all") then
		return
	end
	filming = true
	local to = if only then only.keys[#only.keys].t else Shots.LENGTH
	-- with tools/trailer's FilmClock the whole game is slowed already, this included
	-- (asked every frame: the clock may be set while a scene gets ready)
	local function pace(): number
		return if Workspace:GetAttribute("FilmClock")
			then 1
			else math.clamp(tonumber(Workspace:GetAttribute("TrailerRate")) or 1, 0.05, 1)
	end
	local tall = Workspace:GetAttribute("TrailerTall") == true
	local trove = Trove.new()
	local camera = Workspace.CurrentCamera :: Camera
	local wasFov = camera.FieldOfView
	local playing = only ~= nil and Acts[only.scene] ~= nil and Acts[only.scene].play == true
	if playing then
		Calm.away = true -- no tips and no lessons; everything else is as a player sees it
	else
		Bridge.cinema:Fire(true)
	end
	trove:add(function()
		if playing then
			Calm.away = false
		else
			Bridge.cinema:Fire(false)
		end
	end)
	CameraController.hold(true)
	local clear = clearStage(trove)
	-- whose soldiers are whose shows in their colours; the discs and gems would lie over the picture
	local marks = Sides :: any
	local place = marks.place
	marks.place = function(mark: Sides.Mark, _, _, _, _, parts: { BasePart }, frames: { CFrame })
		for _, part in { mark.disc, mark.gem } :: { any } do
			table.insert(parts, part)
			table.insert(frames, CFrame.new(0, 9000, 0))
		end
	end
	trove:add(function()
		marks.place = place
	end)

	local screen = trove:add(Instance.new("ScreenGui"))
	screen.Name = STEP
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 1000
	local slate = Instance.new("Frame")
	slate.Size = UDim2.fromScale(1, 1)
	slate.BorderSizePixel = 0
	slate.BackgroundColor3 = SLATE_COLOR
	slate.ZIndex = 10
	slate.Parent = screen
	screen.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")

	local color = Palette.colony[State.me.identity.color] or Palette.colony[1]
	local folder = trove:add(Instance.new("Folder"))
	folder.Name = STEP
	folder.Parent = Workspace
	local takes: { Shots.Take } = if only then { only } else Shots.takes
	-- built before the first frame, so that no cut has to wait for them
	local walks: { [Shots.Take]: (number) -> () } = {}
	local crowds: { [Shots.Take]: Folder } = {}
	for _, take in takes do
		if take.walk then
			local crowd = Instance.new("Folder")
			walks[take] = column(take.walk, Shots.frame(take, slot), color, crowd)
			crowds[take] = crowd
			trove:add(crowd)
		end
	end

	local t, waited, after = 0, 0, 0
	local shown: Shots.Take? = nil
	local plot = Territories.plotCFrame(slot)
	local act: Acts.Act? = nil
	local props, played = Trove.new(), 0
	local moveOn: ((number) -> ())? = nil
	local ready: (() -> boolean)? = nil
	-- built now as well; an opening one and a closing one
	local veils: { [string]: (number, boolean) -> () } = {}
	for _, take in takes do
		for _, kind in { take.enter or "", take.leave or "" } do
			if kind ~= "" and not veils[kind] then
				veils[kind] = Veil.new(trove, kind :: Veil.Kind, color)
			end
		end
	end
	local laid, theirs, lens = CFrame.identity, camera.CFrame, camera.FieldOfView -- for takes with a camera of their own
	local lead = SLATE + (if only and Acts[only.scene] then Acts[only.scene].lead or 0 else 0)
	local patience = PATIENCE
	-- a take that needs long to get ready does so at full speed; then the server slows the clock
	local roll = ReplicatedStorage:FindFirstChild("TrailerRoll") :: RemoteEvent?
	local rolling, asked = not (only and Acts[only.scene] and Acts[only.scene].rush) or not roll, false
	local function waiting(): boolean
		return patience > 0 and (not rolling or (ready ~= nil and not ready()))
	end
	trove:add(function()
		props:clean()
	end)
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value, function(dt: number)
		if waited < lead then
			waited += math.min(dt, SLOWEST) -- a scene may take a moment to build
		elseif waiting() then
			patience -= math.min(dt, SLOWEST)
			if not rolling and (not ready or ready()) then
				if roll and not asked then
					asked = true
					roll:FireServer()
				end
				rolling = Workspace:GetAttribute("TrailerRolling") == true
			end
		elseif t < to then
			t = math.min(to, t + math.min(dt, SLOWEST) * pace())
		else
			after += dt
		end
		slate.Visible = waited < lead or waiting() or t >= to
		local take = if only then only else Shots.at(t)
		local since = if only then t else t - take.start :: number
		if take ~= shown then
			shown = take
			for owner, crowd in crowds do
				crowd.Parent = if owner == take then folder else nil :: any
			end
			props:clean()
			act, played, moveOn, ready = Acts[take.scene], 0, nil, nil
			if act and act.start then
				moveOn, ready = act.start(props, plot, screen, color)
			end
		end
		clear(
			if act
					and (not tall or act.tall)
					and since >= (act.show or 0)
					and since < (act.hide or math.huge)
				then act.layers
				else nil,
			act ~= nil and act.play == true and not tall,
			act ~= nil and act.play == true
		)
		local view, fov = Shots.view(take, slot, since)
		local function aim()
			local view = if tall and act and act.aside then view * CFrame.new(act.aside, 0, 0) else view
			camera.CameraType = Enum.CameraType.Scriptable -- a spawning avatar takes it back
			camera.CFrame = if tall then view * CFrame.Angles(0, 0, math.pi / 2) else view
			camera.FieldOfView = if tall then fov * (take.tall or TALL) else fov
			laid = camera.CFrame
		end
		if act and act.camera then
			if camera.CFrame ~= laid then -- the game has moved it since
				theirs, lens = camera.CFrame, camera.FieldOfView
			end
			view, fov = theirs, lens
		end
		aim()
		if walks[take] then
			walks[take](since)
		end
		if moveOn then
			moveOn(since)
			if act and act.camera and camera.CFrame ~= laid then
				view, fov = camera.CFrame, camera.FieldOfView
				theirs, lens = view, fov
			end
			aim() -- the fight brings a camera of its own
		end
		local long = take.keys[#take.keys].t
		for kind, lay in veils do
			local share, rising = 0, false
			if take.enter == kind and since < VEILED then
				share = 1 - since / VEILED
			elseif take.leave == kind and long - since < VEILED then
				share, rising = 1 - (long - since) / VEILED, true
			end
			lay(share, rising)
		end
		while act and waited >= lead and act.cues[played + 1] and since >= act.cues[played + 1].at do
			played += 1
			act.cues[played].run()
		end
	end)
	while after < SLATE do
		task.wait()
	end
	RunService:UnbindFromRenderStep(STEP)
	trove:clean()
	camera.FieldOfView = wasFov
	camera.CameraType = Enum.CameraType.Custom
	CameraController.hold(false)
	filming = false
end

function Trailer.Start()
	if not Trailer.enabled() then
		return
	end
	Workspace:GetAttributeChangedSignal("TrailerScene"):Connect(function()
		local scene = Workspace:GetAttribute("TrailerScene")
		if type(scene) == "string" and not filming then
			Trailer.play(scene)
			Workspace:SetAttribute("TrailerScene", nil)
		end
	end)
end

return Trailer
