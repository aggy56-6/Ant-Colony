--!strict
-- Teaches the conveniences in Config/Tips, each once, at the moment it helps: watches what the player does, waits for a
-- quiet moment, shows one small card and points at the thing. Whatever they find out by themselves is never shown.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Buildings = require(Shared.Config.Buildings)
local Settings = require(Shared.Config.Settings)
local Tips = require(Shared.Config.Tips)
local Net = require(Shared.Net)
local Bridge = require(Client.Bridge)
local Pace = require(Client.Pace)
local State = require(Client.State)
local Facts = require(Client.UI.Facts)
local Guide = require(Client.UI.Guide)
local TipCard = require(Client.UI.TipCard)
local Ui = require(Client.UI.Ui)
local View = require(Client.UI.View)
local Beacon = require(Client.World.Beacon)
local Pointer = require(Client.World.Pointer)
local BuildingRenderer = require(script.Parent.BuildingRenderer)
local CameraController = require(script.Parent.CameraController)
local SoundController = require(script.Parent.SoundController)

local THINK = 0.25 -- seconds between two looks
local CHEER = 1.6 -- seconds the card stays once the player has done it

type Showing = {
	tip: Tips.Tip,
	kind: Tips.Kind,
	scale: number,
	since: number,
	card: TipCard.Card,
	ending: number?, -- when it goes after being done
	stop: () -> (),
}

local TipsController = {}
local seen: Tips.Seen = {}
local marks = { [Tips.DONE] = "", [Tips.SHOWN] = "" } -- noted here first; the server hears of it a little later
local unsaved: { [string]: boolean } = {}
local saveAt = math.huge
local showing: Showing? = nil
local quietAt, nextAt = 0, math.huge
local mode: string?, selected: string? = nil, nil
local running, cinema = false, false

local byDeed: { [string]: { Tips.Tip } } = {}
for _, tip in Tips.list do
	for _, deed in tip.learn do
		local list = byDeed[deed] or {}
		table.insert(list, tip)
		byDeed[deed] = list
	end
end

local function add(name: string, amount: number)
	seen[name] = (seen[name] or 0) + amount
end

local function note(setting: string, tip: Tips.Tip)
	if not marks[setting]:find(tip.code, 1, true) then
		marks[setting] ..= tip.code
		unsaved[setting] = true
		saveAt = math.min(saveAt, os.clock() + Tips.SAVE) -- things learned together go together
	end
end

local function put(s: Showing)
	showing = nil
	s.stop()
	quietAt, nextAt = os.clock(), os.clock() + Tips.GAP
end

local function learned(tip: Tips.Tip)
	note(Tips.DONE, tip)
	local s = showing
	if s and s.tip == tip and not s.ending then
		s.ending = os.clock() + CHEER
		s.card.cheer()
	end
end

local function deed(name: string, detail: any?)
	if not State.ready then
		return
	end
	add(name, 1)
	if type(detail) == "string" then
		add(`{name}:{detail}`, 1)
	end
	for _, tip in byDeed[name] or {} :: { Tips.Tip } do
		learned(tip)
	end
end

---------------------------------------------------------------- when

local function learning(): boolean
	return (tonumber(State.me.settings.tutorial) or 0) < Facts.TUTORIAL_DONE
end

-- A window, a question, a prize or the welcome back: anything over the game but the small notices. The news of the
-- challenge counts, because it takes the place of a tip.
local function covered(): boolean
	local gui = (Players.LocalPlayer :: Player):FindFirstChild("PlayerGui")
	for _, name in { "Windows", "Overlay" } do
		local screen = gui and gui:FindFirstChild(name)
		local root = screen and screen:FindFirstChild("Root")
		if root then
			for _, child in root:GetChildren() do
				if child:IsA("GuiObject") and child.Name ~= "Toasts" then
					return true
				end
			end
		end
	end
	return if gui and (gui:FindFirstChild("Notice") or gui:FindFirstChild("Raid")) then true else false
end

local function atWar(): boolean
	if SoundController.fighting() or State.world.boss ~= nil then
		return true
	end
	local id = tostring((Players.LocalPlayer :: Player).UserId)
	for _, raid in State.world.raids do
		if raid.victim == id then
			return true
		end
	end
	for _, t in State.world.territories do
		if t.capturer and (t.capturer == id or t.owner == id) then
			return true
		end
	end
	return false
end

local function busy(): boolean
	return cinema
		or mode ~= nil
		or selected ~= nil
		or CameraController.isOverhead()
		or GuiService.MenuIsOpen
		or learning()
		or covered()
		or atWar()
end

---------------------------------------------------------------- where

local FITS: { [string]: (def: any, built: boolean) -> boolean } = {
	forager = function(def, built)
		return built and def.material ~= nil
	end,
	dig = function(_, built)
		return not built
	end,
	aura = function(def, built)
		return built and def.aura ~= nil
	end,
	barracks = function(def, built)
		return built and def.unit ~= nil
	end,
}
-- The nearest building of that sort, if there is one in walking distance.
local function nearest(sort: string): Beacon.Target?
	local character = (Players.LocalPlayer :: Player).Character
	if not character then
		return nil
	end
	local feet = character:GetPivot().Position
	local best: Beacon.Target?, gap = nil, Tips.NEAR
	for uid, b in State.me.buildings do
		local v = if FITS[sort](Buildings.get(b.id), b.built) then BuildingRenderer.view(uid) else nil
		local far = if v then (v.cframe.Position - feet).Magnitude else math.huge
		if v and far < gap then
			best, gap = { at = v.cframe.Position, height = v.height + 5.5, radius = v.half + 1.5 }, far
		end
	end
	return best
end

---------------------------------------------------------------- the card

local function show(tip: Tips.Tip, kind: Tips.Kind)
	local screen = Instance.new("ScreenGui")
	screen.Name = "Tips"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 3 -- over the counters, under every window
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local zoom = Instance.new("UIScale")
	zoom.Scale = View.scale
	local layer = Ui.frame(
		{ Name = "Root", Size = UDim2.fromScale(1 / View.scale, 1 / View.scale), Parent = screen },
		{
			zoom,
		}
	)
	screen.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")

	local mine: Showing
	local card = TipCard.show(layer, tip, kind, function()
		note(Tips.SHOWN, tip)
		if showing == mine then
			put(mine)
		end
	end)
	local pointer = Guide.pointer(layer, true)
	local target = if tip.at then nearest(tip.at) else nil
	local beacon = if target then Beacon(Workspace) else nil
	if beacon then
		beacon.aim(target)
	end
	pointer.aim(tip.mark)
	local step = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		pointer.step(t)
		if beacon then
			beacon.step(t)
		end
	end)
	mine = {
		tip = tip,
		kind = kind,
		scale = View.scale,
		since = os.clock(),
		card = card,
		stop = function()
			step:Disconnect()
			pointer.aim(nil)
			if beacon then
				beacon.destroy()
			end
			card.leave()
			task.delay(0.5, function()
				screen:Destroy()
			end)
		end,
	}
	showing = mine
end

local function watch(s: Showing, now: number, kind: Tips.Kind, quiet: boolean)
	local up = now - s.since
	if up >= Tips.READ then
		note(Tips.SHOWN, s.tip)
	end
	if s.ending then
		if now >= s.ending then
			put(s)
		end
	elseif up >= Tips.SHOW or not quiet or kind ~= s.kind or View.scale ~= s.scale then
		put(s)
		if up < Tips.READ then
			nextAt = now -- nobody had time to read it; it comes back once things have calmed down
		end
	end
end

-- Seconds spent on things that a tip would help with.
local function measure(dt: number)
	if learning() then
		return
	end
	add("played", dt)
	if Pace.level > 1 then
		add("slow", dt)
	end
	local character = (Players.LocalPlayer :: Player).Character
	local humanoid: any = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.MoveDirection.Magnitude > 0.1 and not running then
		add("walked", dt)
	end
end

local function save(now: number)
	if now < saveAt then
		return
	end
	saveAt = math.huge
	for setting in unsaved do
		unsaved[setting] = nil
		task.spawn(function()
			if not Net.request("SetSetting", setting, marks[setting]) then
				unsaved[setting] = true
				saveAt = os.clock() + Tips.SAVE
			end
		end)
	end
end

local function think(dt: number)
	local now = os.clock()
	measure(dt)
	for _, tip in Tips.list do
		if tip.done and tip.done(State.me) then
			learned(tip)
		end
	end
	save(now)
	if learning() then
		nextAt = math.huge
	elseif nextAt == math.huge then
		nextAt = now + Tips.FIRST
	end
	local quiet = not busy() and State.me.settings.tips ~= false
	if not quiet then
		quietAt = now
	end
	local kind: Tips.Kind = Pointer.kind()
	if showing then
		watch(showing, now, kind, quiet)
	elseif quiet and now >= nextAt and now - quietAt >= Tips.CALM then
		local tip = Tips.pick(kind, State.me, seen)
		if tip then
			show(tip, kind)
		end
	end
end

-- Free for the news of the challenge, which appears where the tips do.
function TipsController.clear(): boolean
	return showing == nil and not learning() and not covered()
end

function TipsController.Init()
	Bridge.did:Connect(deed)
	Bridge.sprinting:Connect(function(on)
		running = on
		if on then
			deed("run")
		end
	end)
	Bridge.warCamera:Connect(function(on)
		if on then
			deed("overhead")
		end
	end)
	Bridge.territoryTapped:Connect(function()
		if not CameraController.isOverhead() then
			deed("flag")
		end
	end)
	Bridge.open:Connect(function(screen)
		if screen then
			deed("open", screen)
		end
	end)
	Bridge.move:Connect(function()
		deed("move")
	end)
	Bridge.play:Connect(function(on)
		cinema = on
	end)
	Bridge.cinema:Connect(function(on)
		cinema = on
	end)
	Bridge.mode:Connect(function(value)
		mode = value
	end)
	Bridge.selected:Connect(function(uid)
		selected = uid
		local b = if uid and State.ready and not learning() then State.me.buildings[uid] else nil
		if b and b.built and Buildings.get(b.id).material then
			deed("card")
		end
	end)
end

function TipsController.Start()
	for setting in marks do
		local saved = State.me.settings[setting]
		marks[setting] = if type(saved) == "string" then saved else Settings[setting].default :: string
	end
	while true do
		think(task.wait(THINK))
	end
end
return TipsController
