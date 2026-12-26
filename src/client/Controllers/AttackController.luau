--!strict
-- Walking up to a place that can be attacked puts up a prompt like those of the market: E, X or a tap sends the best free
-- army there, and calls it back once it is on its way. So nobody needs the Army window to fight. What is offered, and
-- which army goes, is worked out in UI/March; the server has the last word (SendArmy).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Clock = require(Shared.Util.Clock)
local Walkthroughs = require(Shared.Config.Walkthroughs)
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local State = require(Client.State)
local Actions = require(Client.UI.Actions)
local March = require(Client.UI.March)
local CameraController = require(script.Parent.CameraController)
local PlacementController = require(script.Parent.PlacementController)

local THINK = 0.2 -- seconds between two looks
local GAP = 20 -- studs before the ring; "Go there" puts a visitor 12 before it
local AHEAD, HIGH = 9, 3 -- the prompt hangs so many studs before the player, towards the place
local REACH = 20 -- how far off it can be used
local STRAY = 14 -- it follows when they are so far from it
local REST = 4 -- seconds without it after an order, so that a second press does not take it back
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
	local key, _, why = March.army(State.me, State.world, me(), Clock.now())
	if not key then
		Bridge.sound:Fire("error")
		Bridge.toast:Fire("info", why)
		return
	end
	March.on({ o.place }, function(defy)
		Actions.send(nil, function()
			restUntil = os.clock() + REST
			Bridge.sound:Fire("horn")
			Bridge.toast:Fire("good", `Your army marches to {o.name}!`)
		end, "SendArmy", key, o.place, defy)
	end)
end

local function press()
	local o = offer
	if not o then
		return
	end
	restUntil = os.clock() + 1 -- until the answer is here
	if o.act == "retreat" then
		for _, key in March.armiesAt(State.me, o.place) do
			Actions.send(nil, function()
				restUntil = os.clock() + REST
			end, "SendArmy", key)
		end
		Bridge.sound:Fire("travel")
		Bridge.toast:Fire("info", "Your army comes home")
	elseif o.act == "full" then
		Bridge.toast:Fire(
			"info",
			"You can't hold more land. Give some up first, or learn Conqueror in Skills!"
		)
		Bridge.open:Fire("colony", "land")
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

function AttackController.Start()
	while true do
		think()
		task.wait(THINK)
	end
end
return AttackController
