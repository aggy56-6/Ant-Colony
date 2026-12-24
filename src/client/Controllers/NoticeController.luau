--!strict
-- Tells everyone that "Last Ant Standing" has opened, once each time, also those who join while it is open. It waits
-- until they have a queen and the way is clear, goes by itself, and never comes during the tutorial, a film or a run.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Territories = require(Shared.Config.Territories)
local Clock = require(Shared.Util.Clock)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local TrialNotice = require(Client.UI.TrialNotice)
local Ui = require(Client.UI.Ui)
local View = require(Client.UI.View)
local TipsController = require(script.Parent.TipsController)

local THINK = 0.25 -- seconds between two looks
local SHOW = 25 -- seconds it stays
local LATE = 30 -- seconds before closing from which it is not worth going any more
local THERE = 60 -- studs from the mound: whoever stands there sees for themselves

type Showing = { card: TrialNotice.Notice, gui: ScreenGui, scale: number, since: number, stop: () -> () }

local NoticeController = {}
local showing: Showing? = nil
local told = 0 -- the opening everything has been said about, by when it closes
local film, run, mode = false, false, nil :: string?

local function near(): boolean
	local character = (Players.LocalPlayer :: Player).Character
	return if character
		then (character:GetPivot().Position - Territories.MOUND.Position).Magnitude < THERE
		else false
end

local function put()
	local s = showing
	if s then
		showing = nil
		s.stop()
	end
end

local function show(closes: number, since: number)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Notice"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3 -- over the counters, under every window
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local zoom = Instance.new("UIScale")
	zoom.Scale = View.scale
	local layer = Ui.frame(
		{ Name = "Root", Size = UDim2.fromScale(1 / View.scale, 1 / View.scale), Parent = gui },
		{ zoom }
	)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local card = TrialNotice.show(layer, closes - Clock.now(), next(State.me.queens.owned) ~= nil, put)
	showing = {
		card = card,
		gui = gui,
		scale = View.scale,
		since = since,
		stop = function()
			card.leave()
			task.delay(0.5, function()
				gui:Destroy()
			end)
		end,
	}
end

local function think()
	local trial = State.world.trial
	local open = trial.open and State.me.trial.opening ~= trial.opening -- one run each time
	local closes = trial.changesAt
	local now = Clock.now()
	local s = showing
	if s then
		if not open or film or run or near() or now - s.since > SHOW then
			put()
		elseif View.scale ~= s.scale then -- the phone was turned: the same card, drawn anew
			s.gui:Destroy()
			show(closes, s.since)
		else
			s.card.time(closes - now)
		end
		return
	end
	if not open or told == closes or next(State.me.queens.owned) == nil then -- nobody gets in without a queen
		return
	end
	if closes - now < LATE then
		told = closes
	elseif not film and not run and mode == nil and TipsController.clear() then
		told = closes
		if not near() then
			show(closes, now)
			Bridge.sound:Fire("horn")
		end
	end
end

function NoticeController.Init()
	Bridge.cinema:Connect(function(on)
		film = on
	end)
	Bridge.play:Connect(function(on)
		run = on
	end)
	Bridge.mode:Connect(function(value)
		mode = value
	end)
end

function NoticeController.Start()
	while true do
		task.wait(THINK)
		think()
	end
end
return NoticeController
