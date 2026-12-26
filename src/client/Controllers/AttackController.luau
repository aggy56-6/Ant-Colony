--!strict
-- Walking up to a place that can be attacked puts up a prompt like those of the market: E, X or a tap sends the best free
-- army there, and calls it back once it is on its way. So nobody needs the Army window to fight. What is offered, and
-- which army goes, is worked out in UI/March; the server has the last word (SendArmy).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Clock = require(Shared.Util.Clock)
local Territories = require(Shared.Config.Territories)
local Walkthroughs = require(Shared.Config.Walkthroughs)
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local State = require(Client.State)
local Facts = require(Client.UI.Facts)
local March = require(Client.UI.March)
local Beacon = require(Client.World.Beacon)
local CameraController = require(script.Parent.CameraController)
local PlacementController = require(script.Parent.PlacementController)

local THINK = 0.2 -- seconds between two looks
local GAP = 20 -- studs before the ring; "Go there" puts a visitor 12 before it
local AHEAD, HIGH = 9, 3 -- the prompt hangs so many studs before the player, towards the place
local REACH = 20 -- how far off it can be used
local STRAY = 14 -- it follows when they are so far from it
local REST = 4 -- seconds without it after an order, so that a second press does not take it back
local SHOWN = 45 -- seconds the way to a fight is shown
local HOLD = 0.5 -- seconds to hold for a retreat

local AttackController = {}
local anchor: BasePart? = nil
local prompt: ProximityPrompt? = nil
local offer: March.Offer? = nil
local restUntil = 0

local function me(): string
	return tostring((Players.LocalPlayer :: Player).UserId)
end

local function feet(): Vector3?
	local character = (Players.LocalPlayer :: Player).Character
	local humanoid: any = character and character:FindFirstChildOfClass("Humanoid")
	return if character and humanoid and humanoid.Health > 0 then character:GetPivot().Position else nil
end

local function attack(o: March.Offer)
	local keys, _, why = March.free(State.me, State.world, me(), Clock.now())
	if #keys == 0 then
		Bridge.sound:Fire("error")
		Bridge.toast:Fire("info", why)
		return
	end
	March.order(o.place, o.name, keys, nil, function()
		restUntil = os.clock() + REST
	end)
end

local function press()
	local o = offer
	if not o then
		return
	end
	restUntil = os.clock() + 1 -- until the answer is here
	if o.act == "retreat" then
		March.back(March.armiesAt(State.me, o.place), nil, function()
			restUntil = os.clock() + REST
		end)
	elseif o.act == "full" then
		March.full()
	else
		attack(o)
	end
end

-- Whether something else has the floor: a window, a film, building, the tutorial, or a card about this very fight.
local function busy(): boolean
	return os.clock() < restUntil
		or Calm.away
		or Calm.learning()
		or Calm.beaten
		or Calm.asking
		or PlacementController.mode() ~= nil
		or CameraController.isOverhead()
		or Calm.covered(true)
		or Calm.guided and Walkthroughs.current(State.me) == Walkthroughs.byId.outpost
end

local function hide()
	offer = nil
	if prompt then
		prompt.Enabled = false
	end
end

local function build(): (BasePart, ProximityPrompt)
	local part = Instance.new("Part")
	part.Name = "AttackPrompt"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Parent = Workspace.CurrentCamera -- local, and never streamed
	local p = Instance.new("ProximityPrompt")
	p.Name = "Attack"
	p.MaxActivationDistance = REACH
	p.RequiresLineOfSight = false
	p.Enabled = false
	p.Triggered:Connect(press)
	p.Parent = part
	anchor, prompt = part, p
	return part, p
end

-- Before the player, on their way to the place. Whoever stands in its middle has it where they look.
local function put(part: BasePart, at: Vector3, towards: Vector3)
	local camera = Workspace.CurrentCamera :: Camera
	local want = at + Vector3.new(0, HIGH, 0)
	local _, seen = camera:WorldToViewportPoint(part.Position)
	if (part.Position - want).Magnitude <= STRAY and seen then
		return
	end
	local way = (towards - at) * Vector3.new(1, 0, 1)
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude > 0.01 and (way.Magnitude < AHEAD * 2 or way.Unit:Dot(look.Unit) < 0.3) then
		way = look
	end
	part.Position = want + (if way.Magnitude > 0.01 then way.Unit * AHEAD else Vector3.zero)
end

local WORDS = { attack = "Attack!", retreat = "Retreat", full = "Attack!" }
local function think()
	local at = if busy() then nil else feet()
	local now = Clock.now()
	local place = if at then March.near(State.me, State.world, me(), at, GAP, now) else nil
	local o = if place then March.offer(State.me, State.world, me(), place, now) else nil
	if not at or not o then
		hide()
		return
	end
	offer = o
	local part, p = anchor, prompt
	if not part or not p then
		part, p = build()
	end
	local target = March.position(State.world, o.place)
	put(part :: BasePart, at, target)
	local shown = p :: ProximityPrompt
	shown.ActionText = WORDS[o.act]
	shown.ObjectText = `{o.name}: {o.line}`
	shown.HoldDuration = if o.act == "retreat" then HOLD else 0
	shown.Enabled = true
end

-- After an order from anywhere: the way to the fight, until they are there or have had time to see it.
local trail: any = nil
local function lead()
	local last = March.last
	local at = feet()
	local target = if last then Facts.target(State.world, last.place) else nil
	local def = if last then Territories.byId[last.place] else nil
	local radius = if def then def.radius else 20
	if
		not last
		or not at
		or not target
		or os.clock() - last.at > SHOWN
		or Calm.away
		or Calm.guided -- a lesson has its own
		or #March.armiesAt(State.me, last.place) == 0
		or ((at - target.position) * Vector3.new(1, 0, 1)).Magnitude < radius
	then
		if trail then
			trail.step:Disconnect()
			trail.beacon.destroy()
			trail = nil
			March.last = nil
		end
		return
	end
	if not trail then
		local beacon = Beacon(Workspace)
		trail = {
			beacon = beacon,
			step = RunService.RenderStepped:Connect(function()
				beacon.step(os.clock())
			end),
		}
	end
	trail.beacon.aim({ at = target.position, height = 16, radius = radius })
end

function AttackController.Start()
	while true do
		think()
		lead()
		task.wait(THINK)
	end
end
return AttackController
