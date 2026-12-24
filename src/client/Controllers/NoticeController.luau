--!strict
-- Tells a player that all the Ant Games can be played: on arriving, and again when every one of them has rested. It waits
-- until the way is clear, goes by itself, and never comes during the tutorial, a film or a run.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Minigames = require(Shared.Config.Minigames)
local Territories = require(Shared.Config.Territories)
local Clock = require(Shared.Util.Clock)
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local State = require(Client.State)
local Facts = require(Client.UI.Facts)
local GamesNotice = require(Client.UI.GamesNotice)
local Ui = require(Client.UI.Ui)
local View = require(Client.UI.View)
local TipsController = require(script.Parent.TipsController)

local THINK = 0.25 -- seconds between two looks
local SHOW = 25 -- seconds it stays
local EVERY = 2400 -- seconds from one to the next, at least
local MET = 10 -- how much of the interface a player knows by then, see Facts.met
local THERE = 60 -- studs from the mound: whoever stands there sees for themselves

type Showing = { card: GamesNotice.Notice, gui: ScreenGui, scale: number, since: number, stop: () -> () }

local NoticeController = {}
local showing: Showing? = nil
local told = -math.huge -- when it was said last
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

local function show(since: number)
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
	local card = GamesNotice.show(layer, put)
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
	local now = Clock.now()
	local s = showing
	if s then
		if film or run or Calm.guided or near() or now - s.since > SHOW then
			put()
		elseif View.scale ~= s.scale then -- the phone was turned: the same card, drawn anew
			s.gui:Destroy()
			show(s.since)
		end
		return
	end
	if
		now - told > EVERY
		and not film
		and not run
		and mode == nil
		and Facts.met(State.me) >= MET
		and GamesNotice.ready() == #Minigames.games
		and TipsController.clear()
	then
		told = now
		if not near() then
			show(now)
			Bridge.sound:Fire("invite")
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
