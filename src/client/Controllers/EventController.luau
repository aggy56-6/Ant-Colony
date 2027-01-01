--!strict
-- Tells everybody, big and in the middle of the screen, that something has begun in the yard: weather and good times, a
-- boss, the Night Market; and to one player who their rival is. It follows the world's state, so whoever joins later is not told what is on already. One at a
-- time, each for a few seconds; what can't be shown now waits its turn, and is dropped once it is stale.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Events = require(Shared.Config.Events)
local Palette = require(Shared.Config.Palette)
local Territories = require(Shared.Config.Territories)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local State = require(Client.State)
local BossFight = require(Client.UI.BossFight)
local EventPopup = require(Client.UI.EventPopup)
local Facts = require(Client.UI.Facts)
local March = require(Client.UI.March)
local Market = require(Client.UI.Market)
local Travel = require(Client.UI.Travel)
local Ui = require(Client.UI.Ui)
local View = require(Client.UI.View)

local THINK = 0.25 -- seconds between two looks
local SHOW, LONGER = 6, 8 -- seconds it stays; longer with something to press
local STALE = 180 -- seconds after which it is no news any more
local ENDING = 20 -- seconds left that are not worth calling anybody for
local BETWEEN = 0.6 -- seconds between two of them
local NIGHT = 11 -- how much of the interface a player has met when the moon shows, see Facts.met

type News = {
	info: EventPopup.Info,
	sound: string,
	foot: string?, -- in place of the time left
	left: () -> number, -- seconds until it is over; 0 = it is
	came: number,
}
type Showing = { news: News, card: EventPopup.Popup, gui: ScreenGui, scale: number, ends: number }

local LOOKS: { [string]: { icon: string, tone: string } } = {
	rain = { icon = "event", tone = "dew" },
	bloom = { icon = "flower", tone = "leaf" },
	drought = { icon = "sell", tone = "honey" },
	digging = { icon = "shovel", tone = "honey" },
	lucky = { icon = "shop", tone = "leaf" },
	helpers = { icon = "worker", tone = "dew" },
	sugar = { icon = "sugar", tone = "berry" },
	shower = { icon = "amber", tone = "honey" },
}
local EventController = {}
local waiting: { News } = {}
local showing: Showing? = nil
local freeAt = 0

local function eventLeft(id: string): () -> number
	return function()
		local event = State.world.event
		return if event.id == id then event.endsAt - Clock.now() else 0
	end
end

-- The way to a place in the yard; the card has done its work then.
local put: () -> ()
local function way(id: () -> string?, name: string, icon: string): { text: string, press: (Ui.Button) -> () }
	return {
		text = "Go there!",
		press = function(button)
			local place = id()
			if place then
				Travel.to(button, place, name, icon)
			end
			put()
		end,
	}
end
local function nearestOutpost(): string?
	local character = (Players.LocalPlayer :: Player).Character
	local at = if character then character:GetPivot().Position else Vector3.zero
	local best: string?, least = nil, math.huge
	for id, outpost in (State.world.event.outposts or {}) :: { [string]: any } do
		local off = (Vector3.new(outpost.x, 0, outpost.z) - at).Magnitude
		if off < least then
			best, least = id, off
		end
	end
	return best
end

local function ofEvent(id: string): News
	local def = Events.byId[id]
	local look = LOOKS[id] or { icon = "event", tone = "plum" }
	return {
		info = {
			title = def.name,
			text = if def.desc:find("%w$") then def.desc .. "!" else def.desc,
			band = if def.outposts then "INVASION!" else "EVENT!",
			icon = if def.outposts then "swarm" else look.icon,
			tone = if def.outposts then "berry" else look.tone,
			act = if def.outposts then way(nearestOutpost, Events.outpost.name, "swarm") else nil,
		},
		sound = if def.outposts then "warn" else "announce",
		left = eventLeft(id),
		came = os.clock(),
	}
end
local function ofBoss(boss: { unit: string, name: string }): News
	return {
		info = {
			title = `{boss.name}!`,
			text = `It took {Territories.byId[March.BOSS_PLACE].name}! Send your soldiers. Everybody who helps wins Amber!`,
			band = "BOSS FIGHT!",
			icon = "swarm",
			unit = boss.unit,
			tone = "berry",
			act = {
				text = "Join the fight!",
				press = function()
					put()
					BossFight.join()
				end,
			},
		},
		sound = "warn",
		left = function()
			local now = State.world.boss
			return if now and now.unit == boss.unit then State.world.event.endsAt - Clock.now() else 0
		end,
		came = os.clock(),
	}
end
local function ofNight(): News
	return {
		info = {
			title = "The Night Market is open!",
			text = "Soldiers with magic powers are for sale. Come before it closes!",
			band = "NIGHT!",
			icon = "night",
			tone = "plum",
			act = {
				text = "Look!",
				press = function()
					put()
					Market.go("nightMarket")
				end,
			},
		},
		sound = "announce",
		left = function()
			local night = State.world.nightMarket
			return if night.open then night.changesAt - Clock.now() else 0
		end,
		came = os.clock(),
	}
end

local function ofRival(rival: Types.Rival): News
	local plot = State.world.plots[rival.slot]
	return {
		info = {
			title = `{rival.name} wants your land!`,
			text = "Beat its mound for a big prize!",
			band = "YOUR RIVAL!",
			icon = "swarm",
			unit = "soldier",
			color = Palette.colony[(plot and plot.color) or 1],
			tone = "berry",
			act = {
				text = "Show me!",
				press = function()
					put()
					Bridge.open:Fire("colony", "home_" .. rival.slot)
				end,
			},
		},
		sound = "warn",
		foot = "New goal",
		left = function()
			local now = State.me.derived.rival
			return if now and now.slot == rival.slot and now.name == rival.name then math.huge else 0
		end,
		came = os.clock(),
	}
end

---------------------------------------------------------------- what is new

local seenRival: string? = nil
local seenEvent: string?, seenBoss: string?, seenNight = nil, nil, false
local function note(tell: boolean)
	local event, boss, night = State.world.event, State.world.boss, State.world.nightMarket.open
	local eventKey = if event.id then `{event.id}{event.endsAt}` else nil
	local bossKey = if boss then `{boss.unit}{event.endsAt}` else nil
	if tell and boss and bossKey ~= seenBoss then -- with the event that brought it, this is one piece of news
		table.insert(waiting, ofBoss(boss))
	elseif tell and event.id and eventKey ~= seenEvent and not boss then
		local def = Events.byId[event.id]
		if def.outposts or not def.boss then -- else the boss is on its way
			table.insert(waiting, ofEvent(event.id))
		end
	end
	if tell and night and not seenNight and Facts.met(State.me) >= NIGHT then
		table.insert(waiting, ofNight())
	end
	local rival = State.me.derived.rival
	if rival and rival.fresh and rival.name ~= seenRival then
		seenRival = rival.name
		if tell then
			table.insert(waiting, ofRival(rival))
		end
	end
	if seenBoss and not boss then
		BossFight.over()
	end
	seenEvent, seenBoss, seenNight = eventKey, bossKey, night
end

---------------------------------------------------------------- showing it

function put()
	local s = showing
	if s then
		showing = nil
		freeAt = os.clock() + BETWEEN
		s.card.leave()
		task.delay(0.4, function()
			s.gui:Destroy()
		end)
	end
end

local function line(news: News): string
	return news.foot or `{Format.time(math.max(0, math.ceil(news.left())))} left`
end

local function show(news: News, ends: number)
	local gui = Instance.new("ScreenGui")
	gui.Name = "EventNews" -- Calm knows it by this name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5 -- over the counters and small notices, under every window
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local zoom = Instance.new("UIScale")
	zoom.Scale = View.scale
	local layer = Ui.frame(
		{ Name = "Root", Size = UDim2.fromScale(1 / View.scale, 1 / View.scale), Parent = gui },
		{ zoom }
	)
	gui.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
	local card = EventPopup.show(layer, news.info, put)
	card.line(line(news))
	showing = { news = news, card = card, gui = gui, scale = View.scale, ends = ends }
end

local function windowOpen(): boolean
	local gui = (Players.LocalPlayer :: Player):FindFirstChild("PlayerGui")
	local windows = gui and gui:FindFirstChild("Windows")
	return if windows and windows:FindFirstChild("Shade", true) then true else false
end

local function think()
	note(true)
	local s, now = showing, os.clock()
	if s then
		if now >= s.ends or s.news.left() <= 0 or Calm.away or Calm.guided or windowOpen() then
			put()
		elseif View.scale ~= s.scale then -- the phone was turned: the same card, drawn anew
			s.gui:Destroy()
			show(s.news, s.ends)
		else
			s.card.line(line(s.news))
		end
		return
	end
	for i = #waiting, 1, -1 do
		if waiting[i].left() < ENDING or now - waiting[i].came > STALE then
			table.remove(waiting, i)
		end
	end
	if #waiting > 0 and now >= freeAt and not Calm.guided and Calm.quiet(true, true) then
		local news = table.remove(waiting, 1) :: News
		if State.me.settings.notifications ~= false then
			show(news, now + if news.info.act then LONGER else SHOW)
			Bridge.sound:Fire(news.sound)
		end
	end
end

function EventController.Start()
	note(false) -- what is on when somebody arrives is no news
	while true do
		task.wait(THINK)
		think()
	end
end
return EventController
