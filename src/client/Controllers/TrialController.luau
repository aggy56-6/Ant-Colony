--!strict
-- "Last Ant Standing" on the player's own device. The fight (Logic/Trial) runs here at once, so that steering feels
-- immediate; what was steered goes to TrialService in small batches, and whatever that says is what counts. The avatar
-- waits at the mound meanwhile, and the yard's interface steps aside.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Config = require(Shared.Config.Trial)
local Palette = require(Shared.Config.Palette)
local Logic = require(Shared.Logic.Trial)
local Net = require(Shared.Net)
local Trove = require(Shared.Util.Trove)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Door = require(Client.Trial.Door)
local Screen = require(Client.Trial.Screen)
local View = require(Client.Trial.View)
local Pointer = require(Client.World.Pointer)
local CameraController = require(script.Parent.CameraController)
local InputController = require(script.Parent.InputController)

local TICKS = Config.TICKS
local SLOWEST = 1 / 12 -- a hitch slows the fight down instead of skipping a piece of it
local PRIORITY = 3100 -- above walking, the thumbstick and the yard's own shortcuts
local STALL = Config.BACKLOG * 0.8 -- unanswered ticks after which the fight waits for the connection
local GIVE_UP = Config.SILENCE + 5 -- seconds without an answer that end it
local LAST = 1.7 -- seconds to watch the champion fall

type Fight = {
	id: string,
	state: Logic.State,
	inputs: { number }, -- not confirmed yet
	marks: { number }, -- Logic.mark after each of them
	confirmed: number,
	ahead: number, -- part of a tick that has passed
	endedAt: number?,
	leaving: boolean,
	outcome: Screen.Outcome?,
}
type Session = {
	trove: Trove.Trove,
	view: View.View,
	screen: Screen.Screen,
	fight: Fight?,
	paused: boolean,
	choosing: boolean,
	stalled: boolean,
	dash: boolean, -- wanted at the next tick
	cast: boolean,
	busy: boolean, -- until the run has its result
}

local TrialController = {}
local session: Session? = nil
local entering = false

local function controls(): any
	local scripts = (Players.LocalPlayer :: Player):FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	return if module then (require :: any)(module):GetControls() else nil
end

-- Which way the player pushes, seen from above: right and down. Roblox's own controls know every device.
function TrialController.push(): (number, number)
	local own = controls()
	if own then
		local v: Vector3 = own:GetMoveVector()
		return v.X, v.Z
	end
	return 0, 0
end

function TrialController.playing(): boolean
	return session ~= nil or entering
end

---------------------------------------------------------------- the fight

local function moving(f: Fight): boolean
	return f.state.phase == "fight" or f.state.phase == "cheer"
end
local function ended(f: Fight): boolean
	return f.state.phase == "over"
end

local function choose(s: Session)
	local f = s.fight
	if not f or f.state.phase ~= "choose" or f.leaving then
		return
	end
	if not s.choosing then
		s.choosing = true
		s.screen.cards(table.clone(f.state.offer), table.clone(f.state.ups))
	end
end

local function play(s: Session, f: Fight, input: number): boolean
	if
		not Logic.step(f.state, input, function(what, x, z, id, kind, amount)
			s.view.listen(what, x, z, id, kind, amount)
			if what == "wave" then
				s.screen.banner(`Wave {amount}`, Screen.about(amount, f.state.entry.start))
			elseif what == "clear" then
				s.screen.banner("Wave cleared!")
			elseif what == "hurt" then
				s.screen.hurt(amount / f.state.hero.most)
			end
		end)
	then
		return false
	end
	table.insert(f.inputs, input)
	table.insert(f.marks, Logic.mark(f.state))
	return true
end

local function pick(i: number)
	local s = session
	local f = s and s.fight
	if s and f and s.choosing and not s.paused and f.state.offer[i] then
		s.choosing = false
		s.screen.clear()
		Bridge.sound:Fire("learn")
		f.ahead = 0
		play(s, f, Logic.PICK + i)
	end
end

local function frame(s: Session, dt: number)
	local f = s.fight
	if not f then
		return
	end
	s.stalled = #f.inputs > STALL
	s.screen.waiting(s.stalled)
	if s.paused then
		s.view.draw(f.state, f.ahead, 0)
		return
	end
	dt = math.min(dt, SLOWEST)
	if not s.stalled and moving(f) then
		f.ahead += dt * TICKS
		while f.ahead >= 1 and moving(f) do
			f.ahead -= 1
			local x, z = TrialController.push()
			s.view.keep(f.state)
			play(s, f, Logic.input(x, z, s.dash, s.cast))
			s.dash, s.cast = false, false
		end
		if not moving(f) then
			f.ahead = 1 -- everybody stands where the last tick put them
			choose(s)
			if ended(f) then
				f.endedAt = os.clock()
			end
		end
	end
	s.view.draw(f.state, math.min(1, f.ahead), dt)
	s.screen.update(f.state)
end

---------------------------------------------------------------- the server

-- The server's fight is the true one: go on from there with what it has not heard yet.
local function correct(s: Session, f: Fight, state: Logic.State)
	f.state = state
	f.endedAt = nil
	table.clear(f.marks)
	for i, input in f.inputs do
		if not Logic.step(state, input) then
			for n = #f.inputs, i, -1 do
				table.remove(f.inputs, n)
			end
			break
		end
		table.insert(f.marks, Logic.mark(state))
	end
	if s.choosing then
		s.choosing = false
		s.screen.clear()
	end
	choose(s)
end

local function heard(s: Session, f: Fight, answer: any)
	if answer.outcome then
		f.outcome = answer.outcome
		return
	end
	local new = math.clamp(answer.played - f.confirmed, 0, #f.inputs)
	if new > 0 then
		table.move(f.inputs, new + 1, #f.inputs + new, 1)
		table.move(f.marks, new + 1, #f.marks + new, 1)
		f.confirmed += new
	end
	if answer.state then
		correct(s, f, answer.state)
	end
end

local function send(s: Session, f: Fight): boolean
	local count = math.min(#f.inputs, Config.BATCH)
	local bytes = buffer.create(count)
	for i = 1, count do
		buffer.writeu8(bytes, i - 1, f.inputs[i])
	end
	local ok, answer = Net.request(
		"TrialMoves",
		f.id,
		f.confirmed,
		bytes,
		if count > 0 then f.marks[count] else Logic.mark(f.state)
	)
	if ok then
		heard(s, f, answer)
	end
	return ok
end

local function live(s: Session, f: Fight): boolean
	return session == s and s.fight == f
end

-- Keeps sending until the run has an outcome. Nil when the connection is gone.
local function converse(s: Session, f: Fight): Screen.Outcome?
	local answered = os.clock()
	while live(s, f) and not f.outcome do
		if send(s, f) then
			answered = os.clock()
		elseif os.clock() - answered > GIVE_UP then
			return nil
		end
		if f.leaving and not f.outcome and #f.inputs == 0 then
			local ok, outcome = Net.request("TrialStop", f.id)
			if ok then
				f.outcome = outcome
			end
		end
		if not f.outcome then
			task.wait(if f.leaving or f.state.phase == "over" then 0.25 else Config.SEND)
		end
	end
	return f.outcome
end

---------------------------------------------------------------- coming and going

local leave: () -> ()

local function finished(s: Session, f: Fight, outcome: Screen.Outcome?)
	if f.endedAt then
		task.wait(math.max(0, LAST - (os.clock() - f.endedAt)))
	end
	if not live(s, f) then
		return
	elseif not outcome then
		Bridge.toast:Fire("bad", "The connection to the fight was lost")
		task.spawn(leave)
		return
	end
	s.busy, s.paused, s.choosing = false, true, false
	if outcome.unused then
		Bridge.toast:Fire("info", "You left before the first enemy came, so you can still play")
		task.spawn(leave)
		return
	end
	local own = controls()
	if own then
		own:Disable() -- the avatar is free again, and must not walk off behind the result
	end
	s.screen.result(outcome)
end

type Run = { id: string, seed: number, entry: Logic.Entry }
local function begin(s: Session, run: Run)
	local f: Fight = {
		id = run.id,
		state = Logic.new(run.seed, run.entry),
		inputs = {},
		marks = {},
		confirmed = 0,
		ahead = 0,
		leaving = false,
	}
	local own = controls()
	if own then
		own:Enable()
	end
	s.fight, s.busy = f, true
	local first = run.entry.start
	s.screen.banner(`Wave {first}`, Screen.about(first, first))
	task.spawn(function()
		finished(s, f, converse(s, f))
	end)
end

local function pause(on: boolean)
	local s = session
	local f = s and s.fight
	if
		not s
		or not f
		or not s.busy
		or f.leaving
		or f.outcome
		or f.state.phase == "over"
		or s.paused == on
	then
		return
	end
	s.paused = on
	if on then
		s.choosing = false
		s.screen.paused()
	else
		s.screen.clear()
		choose(s)
	end
end

function leave()
	local s = session
	if not s then
		return
	end
	local f = s.fight
	if s.busy and f and not f.outcome and live(s, f) and not f.leaving then
		-- first settle what was reached; the result screen follows
		s.screen.clear()
		f.leaving = true
		s.paused = true
		return
	end
	session = nil
	s.screen.curtain(true)
	s.trove:clean()
	s.screen.curtain(false)
	s.screen.destroy()
end

local function dash()
	local s = session
	if s and s.busy and not s.paused and not s.choosing then
		s.dash = true
	end
end
local function cast()
	local s = session
	if s and s.busy and not s.paused and not s.choosing then
		s.cast = true
	end
end

-- Buttons of the fight, and silence for the yard's own.
local function bind(trove: Trove.Trove)
	local function action(name: string, run: (InputObject) -> boolean?, ...: any)
		ContextActionService:BindActionAtPriority(
			name,
			function(_, state: Enum.UserInputState, input: InputObject)
				if state == Enum.UserInputState.Begin and run(input) == false then
					return Enum.ContextActionResult.Pass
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
	-- a gamepad that moves through cards or buttons keeps its keys
	local function selecting(input: InputObject): boolean
		return (GuiService.SelectedObject :: GuiObject?) ~= nil
			and input.UserInputType ~= Enum.UserInputType.Keyboard
	end
	local taken: { [any]: boolean } = {}
	local quiet: { Enum.KeyCode } = {}
	local cards = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }
	local dashes = { Enum.KeyCode.Space, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonR2 }
	local casts = { Enum.KeyCode.E, Enum.KeyCode.Q, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonL2 }
	local stops = { Enum.KeyCode.P, Enum.KeyCode.ButtonB }
	for _, list in { cards, dashes, casts, stops } do
		for _, key in list do
			taken[key] = true
		end
	end
	for _, b in InputController.BINDINGS do
		for _, key in { b.key, b.pad :: any } do
			if key and not taken[key] then
				taken[key] = true
				table.insert(quiet, key)
			end
		end
	end
	action("TrialQuiet", function(input)
		return not selecting(input)
	end, table.unpack(quiet))
	action("TrialDash", function(input)
		if selecting(input) then
			return false
		end
		dash()
		return true
	end, table.unpack(dashes))
	action("TrialCast", function(input)
		if selecting(input) then
			return false
		end
		cast()
		return true
	end, table.unpack(casts))
	action("TrialPick", function(input)
		for i, key in cards do
			if input.KeyCode == key then
				pick(i)
			end
		end
		return true
	end, table.unpack(cards))
	action("TrialPause", function()
		local s = session
		if s then
			pause(not s.paused)
		end
		return true
	end, table.unpack(stops))
	trove:add(UserInputService.InputBegan:Connect(function(input: InputObject, sunk: boolean)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			and not sunk
			and Pointer.kind() == "mouse"
		then
			dash()
		end
	end))
	trove:add(UserInputService.WindowFocusReleased:Connect(function()
		pause(true)
	end))
	trove:add(GuiService.MenuOpened:Connect(function()
		pause(true)
	end))
end

local function go(queen: string)
	if session or entering then
		return
	end
	entering = true
	local ok, answer = Net.request("TrialStart", queen)
	if not ok then
		entering = false
		Bridge.sound:Fire("error")
		Bridge.toast:Fire("bad", tostring(answer))
		return
	end
	local run = (answer :: any) :: Run
	Bridge.sound:Fire("horn")
	local trove = Trove.new()
	local screen = Screen.new({
		dash = dash,
		pause = function()
			pause(true)
		end,
		resume = function()
			pause(false)
		end,
		leave = function()
			task.spawn(leave)
		end,
		cast = cast,
		choose = pick,
	}, Config.abilities[queen])
	screen.curtain(true)

	-- everything below is undone by `trove`, in reverse, whatever ended the visit
	Bridge.cancel:Fire()
	Bridge.play:Fire(true)
	Bridge.tune:Fire("trial")
	trove:add(function()
		Bridge.tune:Fire(nil)
		Bridge.play:Fire(false)
	end)
	local camera = Workspace.CurrentCamera :: Camera
	local seen, fov = camera.CFrame, camera.FieldOfView
	CameraController.lend(true)
	trove:add(function()
		camera.CameraType = Enum.CameraType.Custom
		camera.CFrame, camera.FieldOfView = seen, fov
		CameraController.lend(false)
		local own = controls()
		if own then
			own:Enable()
		end
	end)
	-- no jumping meanwhile; on a phone this also hides the button that the dash takes the place of
	local character = (Players.LocalPlayer :: Player).Character
	local humanoid = character and (character:FindFirstChildOfClass("Humanoid") :: any) :: Humanoid?
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		trove:add(function()
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end)
	end

	local view = View.new(Palette.colony[State.me.identity.color] or Palette.colony[1], run.entry)
	trove:add(view.destroy)
	local s: Session = {
		trove = trove,
		view = view,
		screen = screen,
		paused = false,
		choosing = false,
		stalled = false,
		dash = false,
		cast = false,
		busy = false,
	}
	session, entering = s, false
	bind(trove)
	trove:add(Bridge.aside:Connect(function(kind: string, text: string)
		if kind == "bad" or kind == "war" or kind == "reward" then
			screen.news(kind, text)
		end
	end))
	RunService:BindToRenderStep("Trial", Enum.RenderPriority.Camera.Value + 1, function(dt)
		frame(s, dt)
	end)
	trove:add(function()
		RunService:UnbindFromRenderStep("Trial")
	end)
	begin(s, run)
	screen.curtain(false)
end

function TrialController.Init()
	Bridge.game:Connect(function(id)
		if id == "last_ant" and not session and not entering and State.ready then
			Door.open(function(queen) -- whom to send in, and from there into the fight
				task.spawn(go, queen)
			end)
		end
	end)
end

return TrialController
