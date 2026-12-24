--!strict
-- Tells the server's TrackService what the player plays on and what they are busy with, so analytics can say where people
-- were when they left. It only watches, and sends one word when that changes.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Tracking = require(Shared.Config.Tracking)
local Net = require(Shared.Net)
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Facts = require(Client.UI.Facts)
local Motion = require(Client.UI.Motion)
local Passes = require(Client.UI.Passes)
local View = require(Client.UI.View)

local LOOK = 1 -- seconds
local IDLE = 120 -- seconds without a key, tap or mouse move

local TrackController = {}
local film, trial, overhead = false, false, false
local mode: string? = nil
local screen: string? = nil
local inputAt = os.clock()

local function device(): string
	if GuiService:IsTenFootInterface() then
		return "console"
	elseif UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		return if View.jumpSize == 70 then "phone" else "tablet"
	end
	return "computer"
end

local function doing(): string
	if film then
		return "film"
	elseif trial then
		return "trial"
	end
	local open = if Motion.menu then screen else nil
	local slot = Facts.slotOf(State.world, tostring((Players.LocalPlayer :: Player).UserId))
	if open == "shop" and Passes.open then
		open = "passes"
	end
	local step = if open and Tracking.SHOPS[open] then nil else Facts.tutorial(State.me, State.world, slot)
	if step then
		return "tutorial_" .. step.key
	elseif os.clock() - inputAt > IDLE then
		return "idle"
	end
	return open or mode or if overhead then "overhead" else "walking"
end

function TrackController.Init()
	Bridge.cinema:Connect(function(on: boolean)
		film = on
	end)
	Bridge.play:Connect(function(on: boolean)
		trial = on
	end)
	Bridge.warCamera:Connect(function(on: boolean)
		overhead = on
	end)
	Bridge.mode:Connect(function(name: string?)
		mode = name
	end)
	Bridge.open:Connect(function(name: string?)
		screen = name
	end)
	Bridge.offer:Connect(function(key: string)
		Net.request("Track", "offer", key)
	end)
	Bridge.track:Connect(function(kind: string, value: string)
		Net.request("Track", kind, value)
	end)
	local function active()
		inputAt = os.clock()
	end
	UserInputService.InputBegan:Connect(active)
	UserInputService.InputChanged:Connect(active)
end

function TrackController.Start()
	Net.request("Track", "device", device())
	local told: string? = nil
	while true do
		local now = doing()
		if now ~= told and (table.find(Tracking.doing, now) or now:find("^tutorial_")) then
			told = now
			Net.request("Track", "doing", now)
		end
		task.wait(LOOK)
	end
end
return TrackController
