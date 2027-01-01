--!strict
-- Runs the small Ant Games on the player's own device: the way in and out, the pause, and the talk with
-- MinigameService, which plays every run again. The games themselves are in client/Games and know nothing of this.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local UI = Client.UI
local Minigames = require(Shared.Config.Minigames)
local Net = require(Shared.Net)
local Trove = require(Shared.Util.Trove)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Host = require(Client.Games.Host)
local Result = require(Client.Games.Result)
local Curtain = require(UI.Curtain)
local Popups = require(UI.Popups)
local Ui = require(UI.Ui)
local View = require(UI.View)
local CameraController = require(script.Parent.CameraController)
local InputController = require(script.Parent.InputController)

local PRIORITY = 3100 -- above walking and the yard's own shortcuts
local STALL = Minigames.BACKLOG * 0.8 -- unanswered ticks after which the game waits for the connection
local GIVE_UP = Minigames.SILENCE + 5 -- seconds without an answer that end it
-- The yard's shortcuts that games steer with
local STEERING = {
	[Enum.KeyCode.E] = true,
	[Enum.KeyCode.DPadUp] = true,
	[Enum.KeyCode.DPadDown] = true,
	[Enum.KeyCode.DPadLeft] = true,
	[Enum.KeyCode.DPadRight] = true,
} :: { [any]: boolean }

type Game = { start: (run: Host.Run, host: Host.Host) -> Host.Playing }
type Session = {
	id: string, -- of the run
	trove: Trove.Trove,
	curtain: Curtain.Curtain,
	gui: ScreenGui,
	layer: Frame,
	pauseButton: TextButton?,
	playing: Host.Playing?,
	inputs: { number }, -- not confirmed yet
	confirmed: number,
	over: boolean, -- the game has shown its end, or the player leaves
	paused: boolean,
	panel: (() -> ())?,
	again: (() -> ())?, -- draws what is over the game anew after the phone was turned
	outcome: Result.Outcome?,
}

local GameController = {}
local session: Session? = nil
local entering = false

local TUNES = { ant_race = "race", leaf_catch = "catch", tunnel_dash = "dash" } :: { [string]: string }

local function controls(): any
	local scripts = (Players.LocalPlayer :: Player):FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	return if module then (require :: any)(module):GetControls() else nil
end

function GameController.playing(): boolean
	return session ~= nil or entering
end

---------------------------------------------------------------- what lies over the game

local function closePanel(s: Session)
	if s.panel then
		s.panel()
	end
	s.panel, s.again = nil, nil
	GuiService.SelectedObject = nil :: any
end

local function resume(s: Session)
	closePanel(s)
	s.paused = false
end

local function pause(s: Session)
	if s.paused or s.over then
		return
	end
	s.paused = true
	local function show()
		local body, footer, close, ink = Popups.dialog(s.layer, "Taking a breath", "clock", 74, nil, {
			back = function()
				resume(s)
			end,
		})
		s.panel = close
		Ui.body("If you leave now, your score so far still counts.", 26, {
			TextColor3 = ink,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			Parent = body,
		})
		local size = UDim2.fromOffset(220, View.touch)
		Ui.button("Leave", "berry", { LayoutOrder = 1, Size = size, Parent = footer }, function()
			closePanel(s)
			s.over = true
		end)
		Popups.selectOnGamepad(
			Ui.button("Keep going", "print", { LayoutOrder = 2, Size = size, Parent = footer }, function()
				resume(s)
			end)
		)
	end
	show()
	s.again = show
end

local function draw(s: Session)
	local old = s.gui:FindFirstChild("Root")
	if old then
		old:Destroy()
	end
	View.update(s.gui.AbsoluteSize)
	local scale = Instance.new("UIScale")
	scale.Scale = View.scale
	s.layer = Ui.frame({
		Name = "Root",
		Size = UDim2.fromScale(1 / View.scale, 1 / View.scale),
		Parent = s.gui,
	}, { scale })
	local button = Ui.button("II", "bark", {
		Name = "Pause",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 14),
		Size = UDim2.fromOffset(View.touch, View.touch),
		TextSize = 28,
		Parent = s.layer,
	}, function()
		pause(s)
	end)
	button.root.Selectable = false
	button.root.Visible = s.outcome == nil
	s.pauseButton = button.root
	local again = s.again
	if again then
		again()
	end
end

---------------------------------------------------------------- the server

local function send(s: Session): boolean
	local count = math.min(#s.inputs, Minigames.BATCH)
	local bytes = buffer.create(count)
	for i = 1, count do
		buffer.writeu8(bytes, i - 1, s.inputs[i])
	end
	local ok, answer = Net.request("GameMoves", s.id, s.confirmed, bytes)
	if not ok then
		return false
	elseif answer.outcome then
		s.outcome = answer.outcome
		return true
	end
	local new = math.clamp(answer.played - s.confirmed, 0, #s.inputs)
	if new > 0 then
		table.move(s.inputs, new + 1, #s.inputs + new, 1)
		s.confirmed += new
	end
	return true
end

-- Keeps sending until the run has an outcome. False when the connection is gone.
local function converse(s: Session): boolean
	local answered = os.clock()
	while session == s and not s.outcome do
		if send(s) then
			answered = os.clock()
		elseif os.clock() - answered > GIVE_UP then
			return false
		end
		if s.over and not s.outcome and #s.inputs == 0 then
			local ok, outcome = Net.request("GameStop", s.id)
			if ok then
				s.outcome = outcome
			end
		end
		if not s.outcome then
			task.wait(if s.over then 0.2 else Minigames.SEND)
		end
	end
	return s.outcome ~= nil
end

---------------------------------------------------------------- coming and going

local function leave(s: Session, place: string?)
	if session ~= s then
		return
	end
	closePanel(s)
	s.curtain.set(true)
	session = nil
	s.trove:clean()
	s.curtain.set(false)
	s.curtain.destroy()
	if place then
		Bridge.place:Fire(place)
	end
end

local function finished(s: Session, heard: boolean)
	local outcome = s.outcome
	if session ~= s then
		return
	elseif not heard or not outcome then
		leave(s)
		Bridge.toast:Fire("bad", "The connection was lost. If you earned a prize, it will still come!")
		return
	elseif outcome.unused then
		leave(s)
		return
	end
	-- the game shows its own end first; a run the server ended by itself has none
	local from = os.clock()
	while not s.over and os.clock() - from < 3 do
		task.wait(0.05)
	end
	if session ~= s then
		return
	end
	closePanel(s)
	s.paused = true
	if s.pauseButton then
		s.pauseButton.Visible = false
	end
	local function show()
		s.panel = Result.show(s.layer, outcome, function(place)
			task.spawn(leave, s, place)
		end)
	end
	Bridge.sound:Fire("finish")
	show()
	s.again = show
end

-- Silence for the yard's own keys, except those that steer.
local function bind(s: Session)
	local quiet: { Enum.KeyCode } = {}
	for _, b in InputController.BINDINGS do
		for _, key in { b.key, b.pad :: any } do
			if key and not STEERING[key] and not table.find(quiet, key) then
				table.insert(quiet, key)
			end
		end
	end
	local function bound(name: string, run: () -> (), ...: any)
		ContextActionService:BindActionAtPriority(name, function(_, state: Enum.UserInputState)
			if GuiService.SelectedObject then
				return Enum.ContextActionResult.Pass -- a gamepad on its way through buttons
			elseif state == Enum.UserInputState.Begin then
				run()
			end
			return Enum.ContextActionResult.Sink
		end, false, PRIORITY, ...)
		s.trove:add(function()
			ContextActionService:UnbindAction(name)
		end)
	end
	bound("GameQuiet", function() end, table.unpack(quiet))
	bound("GamePause", function()
		pause(s)
	end, Enum.KeyCode.P, Enum.KeyCode.ButtonB)
	s.trove:add(UserInputService.WindowFocusReleased:Connect(function()
		pause(s)
	end))
	s.trove:add(GuiService.MenuOpened:Connect(function()
		pause(s)
	end))
end

local function go(id: string)
	if session or entering or not State.ready then
		return
	end
	local module = Client.Games:FindFirstChild(id)
	if not module then
		return
	end
	entering = true
	local ok, answer = Net.request("GameStart", id)
	if not ok then
		entering = false
		Bridge.sound:Fire("error")
		Bridge.toast:Fire("bad", tostring(answer))
		return
	end
	local run = answer :: Host.Run
	local row = Minigames.byId[id]
	Bridge.sound:Fire("horn")
	local curtain = Curtain.new(row.name)
	curtain.set(true)

	-- everything below is undone by `trove`, in reverse, whatever ended the visit
	local trove = Trove.new()
	Bridge.cancel:Fire()
	Bridge.play:Fire(true)
	Bridge.tune:Fire(TUNES[id])
	trove:add(function()
		Bridge.tune:Fire(nil)
		Bridge.play:Fire(false)
	end)
	local camera = Workspace.CurrentCamera :: Camera
	local seen, fov = camera.CFrame, camera.FieldOfView
	CameraController.lend(true)
	camera.CameraType = Enum.CameraType.Scriptable
	local own = controls()
	if own then
		own:Disable() -- also hides the thumbstick and the jump button
	end
	trove:add(function()
		camera.CameraType = Enum.CameraType.Custom
		camera.CFrame, camera.FieldOfView = seen, fov
		CameraController.lend(false)
		if own then
			own:Enable()
		end
	end)
	local gui = Instance.new("ScreenGui")
	gui.Name = "GameHost"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 35 -- over the game's own
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	trove:add(gui)
	local s = {
		id = run.id,
		trove = trove,
		curtain = curtain,
		gui = gui,
		inputs = {},
		confirmed = 0,
		over = false,
		paused = false,
	} :: Session
	draw(s)
	local size = gui.AbsoluteSize
	trove:add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		task.delay(0.25, function()
			if session == s and gui.AbsoluteSize ~= size then
				size = gui.AbsoluteSize
				draw(s)
			end
		end)
	end))
	session, entering = s, false
	bind(s)
	local started, playing = pcall(((require :: any)(module) :: Game).start, run, {
		input = function(byte: number)
			if not s.over then
				table.insert(s.inputs, byte)
			end
		end,
		halted = function(): boolean
			return s.paused or #s.inputs > STALL
		end,
		over = function(_score: number)
			s.over = true
		end,
	})
	if started then
		trove:add(playing.stop)
	else
		warn(`[Games] {id}: {playing}`)
		s.over = true -- and nobody is left standing behind a curtain
	end
	task.spawn(function()
		finished(s, converse(s))
	end)
	curtain.set(false)
end

function GameController.Init()
	Bridge.game:Connect(function(id)
		if Minigames.byId[id].reward == "wheel" then
			task.spawn(go, id)
		end
	end)
end
return GameController
