--!strict
-- A new player's first two minutes: the opening film, then the tutorial. Facts.tutorial decides what comes next; this
-- shows the way there with arrows, puts the next building in the player's hands, and cheers.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Palette = require(Shared.Config.Palette)
local Territories = require(Shared.Config.Territories)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Shake = require(Client.Effects.Shake)
local Facts = require(Client.UI.Facts)
local Guide = require(Client.UI.Guide)
local Motion = require(Client.UI.Motion)
local Ui = require(Client.UI.Ui)
local View = require(Client.UI.View)
local Beacon = require(Client.World.Beacon)
local Cutscene = require(Client.World.Cutscene)
local Pointer = require(Client.World.Pointer)
local BuildingRenderer = require(script.Parent.BuildingRenderer)

local THINK = 0.1 -- seconds between looks at the state
local HOME_REACH = Game.PLOT_TILES * Game.TILE / 2 + 40 -- studs from the plot's centre that still count as home
local SETTLE = 0.35 -- a breath before the next building jumps into the player's hands

-- What is called out when a step is finished.
local CHEERS: { [string]: string } = {
	place = "Nice!",
	dig = "Nice!",
	collect = "Yum!",
	sell = "Cha-ching!",
	barracks = "To arms!",
	place2 = "More goods!",
	camp = "Charge!",
	march = "Camp captured!",
	placeChamber = "More workers!",
}
local BIG = { sell = true, march = true, placeChamber = true }

local TutorialController = {}

local function gui(name: string): Instance?
	local screen = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui"):FindFirstChild(name)
	return if screen then screen:FindFirstChild("Root") else nil
end

-- A window or a dialog is up, so nothing new should start.
local function busy(): boolean
	local windows, overlay = gui("Windows"), gui("Overlay")
	if windows and windows:FindFirstChild("Shade") then
		return true
	elseif overlay and overlay:FindFirstChild("Dialog", true) then
		return true
	end
	return false
end

local function firstForager(): Beacon.Target?
	for uid, b in State.me.buildings do
		local v = if Buildings.byId[b.id].material then BuildingRenderer.view(uid) else nil
		if v then
			return { at = v.cframe.Position, height = v.height + 5.5, radius = v.half + 1.5 }
		end
	end
	return nil
end

local function guide(slot: string)
	local plot = Territories.plotCFrame(tonumber(slot) :: number)
	local camp = Territories.byId["twig_" .. slot]
	local screen = Instance.new("ScreenGui")
	screen.Name = "Guide"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 15 -- over the windows, under dialogs and toasts
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local scale = Instance.new("UIScale")
	local layer = Ui.frame({ Name = "Root", Parent = screen }, { scale })
	screen.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local arrow, note = Guide.pointer(layer), Guide.note(layer)
	local beacon = Beacon(Workspace)

	local mode: string? = nil
	local step: Facts.Step? = nil
	local tried: { [string]: boolean } = {}
	local since = 0
	local connections = {
		Bridge.mode:Connect(function(value: string?)
			mode = value
		end),
		-- The first tap on a pile should only gather it, not open a card full of numbers.
		Bridge.selected:Connect(function(uid: string?)
			if uid and step and step.part <= 2 then
				task.defer(function()
					Bridge.selected:Fire(nil)
				end)
			end
		end),
	}

	local function atHome(): boolean
		local character = (Players.LocalPlayer :: Player).Character
		return if character
			then (character:GetPivot().Position - plot.Position).Magnitude < HOME_REACH
			else false
	end

	local function change(old: Facts.Step?, new: Facts.Step?)
		since = 0
		if not old then
			return
		end
		if old.open or old.key == "sell" then
			Bridge.open:Fire(nil) -- done in that window
		end
		local word = CHEERS[old.key]
		if word and new and new.part >= old.part and not (old.key == "place" and new.key == "dig") then
			Guide.cheer(layer, word, BIG[old.key])
			Shake.add(if BIG[old.key] then 0.5 else 0.25)
			Bridge.sound:Fire(if BIG[old.key] then "purchase" else "reward")
		end
	end

	-- What the arrow in the interface and the one in the yard show for this step.
	local function targets(s: Facts.Step): (string?, Beacon.Target?)
		if s.place then
			if mode == "place" then
				return if Pointer.kind() == "mouse" then nil else "confirm", nil
			elseif not atHome() then
				return "home", nil
			end
			return "item:" .. s.place, nil
		elseif s.key == "collect" then
			if atHome() then
				return nil, firstForager()
			end
			return "home", nil
		elseif s.key == "sell" then
			-- to the market first, and there the merchant's own button
			return if Guide.find("sellAll") then "sellAll" else "sell", nil
		elseif s.action then
			return "action", nil
		elseif s.buy then
			local button = "buy:" .. s.buy
			return if Guide.find(button) then button else "buy", nil
		elseif s.key == "march" then
			return nil, { at = camp.position, height = 16, radius = camp.radius }
		end
		return nil, nil
	end

	local waited = THINK
	while true do
		local dt = RunService.RenderStepped:Wait()
		local t = os.clock()
		waited += dt
		since += dt
		if waited >= THINK then
			waited = 0
			local now = Facts.tutorial(State.me, State.world, slot)
			if (now and now.key) ~= (step and step.key) then
				change(step, now)
				step = now
			end
			if not now then
				break
			end
			if scale.Scale ~= View.scale or layer.Size.X.Scale == 0 then
				scale.Scale = View.scale
				layer.Size = UDim2.fromScale(1 / View.scale, 1 / View.scale)
			end
			local blocked = busy()
			if
				now.place
				and not tried[now.key]
				and since > SETTLE
				and not mode
				and not blocked
				and atHome()
			then
				tried[now.key] = true
				Bridge.place:Fire(now.place)
			end
			local button, place = targets(now)
			if blocked and button and not ((now.open or button == "sellAll") and Guide.find(button)) then
				button = nil -- something else has the floor
			end
			arrow.aim(button)
			note.aim(if blocked then nil else now.point)
			beacon.aim(place)
		end
		arrow.step(t)
		note.step(t)
		beacon.step(t)
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	beacon.destroy()
	arrow.aim(nil)
	note.aim(nil)
	note.step(0)
	task.wait(3) -- the last cheer
	screen:Destroy()
end

function TutorialController.Start()
	local id = tostring((Players.LocalPlayer :: Player).UserId)
	local slot = Facts.slotOf(State.world, id)
	if not slot or not Facts.tutorial(State.me, State.world, slot) then
		return
	end
	local first = Facts.tutorial(State.me, State.world, slot) :: Facts.Step
	if first.part == 1 and (State.me.stats.play or 0) == 0 and not Motion.still() then
		Cutscene.play(
			Territories.plotCFrame(tonumber(slot) :: number),
			Palette.colony[State.me.identity.color]
		)
	end
	guide(slot)
end
return TutorialController
