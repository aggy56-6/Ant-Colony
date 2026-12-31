--!strict
-- Tells a player that the Ant Games can be played: on arriving, and again when everything they may play has rested. And that
-- the group's gift is ready, each time. And once that there is enough Power for the games. It waits until the way is clear, goes by itself, and never comes during the
-- tutorial, a film or a run.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Gift = require(Shared.Config.GroupGift)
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
local THERE = 60 -- studs from the mound, or the gift: whoever stands there sees for themselves

type Showing = {
	news: GamesNotice.News,
	card: GamesNotice.Notice,
	gui: ScreenGui,
	scale: number,
	since: number,
	stop: () -> (),
}

local NoticeController = {}
local showing: Showing? = nil
local told = -math.huge -- when the games were announced last
local locked, opened = false, false -- the games were locked a moment ago; they have opened, and nobody was told yet
local gift = -1 -- which gift was: the moment it became ready
local film, run, mode = false, false, nil :: string?

local function near(news: GamesNotice.News): boolean
	local player = Players.LocalPlayer :: Player
	local at = Territories.MOUND
	if news == GamesNotice.GIFT then
		local slot = Facts.slotOf(State.world, tostring(player.UserId))
		at = if slot then Territories.plotCFrame(tonumber(slot) :: number) * CFrame.new(Gift.AT) else at
	end
	local character = player.Character
	return if character then (character:GetPivot().Position - at.Position).Magnitude < THERE else false
end
local function giftReady(now: number): boolean
	return State.me.derived.giftGroup ~= nil and State.me.groupGift.readyAt <= now
end

local function put()
	local s = showing
	if s then
		showing = nil
		s.stop()
	end
end

local function show(news: GamesNotice.News, since: number)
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
	local card = GamesNotice.show(layer, news, put)
	showing = {
		news = news,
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

-- Something more urgent has come up in the same place.
local function other(): boolean
	local gui = (Players.LocalPlayer :: Player):FindFirstChild("PlayerGui")
	return if gui and (gui:FindFirstChild("Raid") or gui:FindFirstChild("EventNews")) then true else false
end

local function think()
	local now = Clock.now()
	if not Minigames.unlocked(State.me) then
		-- the Power of an older save is counted when it arrives: that is no news
		locked = Minigames.power(State.me) > 0
	elseif locked then
		locked, opened = false, true
	end
	local s = showing
	if s then
		if other() then -- one card at a time: this one comes again
			if s.news == GamesNotice.GIFT then
				gift = -1
			elseif s.news == GamesNotice.OPENED then
				opened = true
			else
				told = -math.huge
			end
			put()
		elseif film or run or Calm.guided or near(s.news) or now - s.since > SHOW then
			put()
		elseif s.news == GamesNotice.GIFT and not giftReady(now) then
			put()
		elseif View.scale ~= s.scale then -- the phone was turned: the same card, drawn anew
			s.gui:Destroy()
			show(s.news, s.since)
		end
		return
	end
	if film or run or mode ~= nil or Calm.opening() or Calm.land then
		return
	end
	local news: GamesNotice.News? = nil
	if opened then
		news = GamesNotice.OPENED
	elseif giftReady(now) and gift ~= State.me.groupGift.readyAt then
		news = GamesNotice.GIFT
	elseif now - told > EVERY and Facts.met(State.me) >= MET and select(2, GamesNotice.ready()) then
		news = GamesNotice.GAMES
	end
	if news and TipsController.clear() then
		if news == GamesNotice.GIFT then
			gift = State.me.groupGift.readyAt
		else
			told, opened = now, false
		end
		if not near(news) then
			show(news, now)
			Bridge.sound:Fire(if news == GamesNotice.OPENED then "reward" else "invite")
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
