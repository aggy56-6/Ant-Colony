--!strict
-- The first fights for wild land (Config/WarLessons): one card when the first wave of defenders comes, and a question when
-- the whole army has fallen at a place that is too strong for it: keep attacking, or retreat? The server says when, with the effects "reinforcements" and
-- "beaten"; Escort shows the cards of the tutorial.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Territories = require(Shared.Config.Territories)
local WarLessons = require(Shared.Config.WarLessons)
local Net = require(Shared.Net)
local Format = require(Shared.Util.Format)
local Bridge = require(Client.Bridge)
local Calm = require(Client.Calm)
local Escort = require(Client.Escort)
local State = require(Client.State)
local Actions = require(Client.UI.Actions)
local Facts = require(Client.UI.Facts)

local THINK = 0.25 -- seconds between two looks
type News = { place: string, at: number }

local WarController = {}
local wave: News?, beaten: News? = nil, nil
local shown = "" -- noted here at once, so that nothing comes twice while it travels

local function times(code: string): number
	return select(2, shown:gsub(code, ""))
end
local function note(code: string)
	shown ..= code
	Actions.setting(WarLessons.SHOWN, shown)
end

local function armiesAt(place: string): { string }
	local keys = {}
	for key, army in State.me.armies do
		if army.target == place then
			table.insert(keys, key)
		end
	end
	return keys
end
-- Whether the attack still goes on.
local function fighting(place: string): boolean
	local land = State.world.territories[place]
	return land ~= nil and land.owner == nil and #armiesAt(place) > 0
end

-- One card, until it is answered, `holds` says no, or its time is up. Returns "act" for its button, "leave" for the other.
local function show(step: Facts.Step, other: string, seconds: number, holds: (() -> boolean)?): string?
	local slot = Facts.slotOf(State.world, tostring((Players.LocalPlayer :: Player).UserId))
	if not slot then
		return nil
	end
	local since = os.clock()
	local answer: string? = nil
	Escort.run(slot, {
		parts = 0,
		leaving = { other },
		walk = true,
		paused = function()
			return Calm.away
		end,
		step = function()
			local over = answer ~= nil or os.clock() - since > seconds or holds and not holds()
			return if over then nil else step
		end,
		leave = function()
			answer = "leave"
		end,
		learn = function()
			answer = "act"
		end,
		cheer = function()
			return nil
		end,
	})
	return answer
end

local function ask(place: string)
	note(WarLessons.BEATEN)
	local answer = show(
		{
			key = "beaten",
			part = 0,
			icon = "swarm",
			text = "You may not be strong enough for this place yet. Keep attacking or retreat?",
			action = "Retreat",
		},
		"Keep attacking",
		WarLessons.ASK,
		function()
			return fighting(place)
		end
	)
	if answer == "leave" then
		Bridge.toast:Fire("good", "New soldiers hatch at home and run back to fight!")
	elseif answer == "act" then
		for _, key in armiesAt(place) do
			Actions.send(nil, nil, "SendArmy", key)
		end
		Bridge.sound:Fire("travel")
		local kind = Territories.kinds[Territories.byId[place].kind]
		local need = Facts.odds(State.me, kind, State.world.territories[place].guards).need
		local power = State.me.derived.power
		show({
			key = "stronger",
			part = 0,
			icon = "soldier",
			text = WarLessons.advice(Format.short(power), Format.short(math.ceil(need)), power >= need),
			soft = true,
		}, "Got it!", WarLessons.READ)
	end
end

local function think()
	local now = os.clock()
	if Calm.learning() or State.me.settings.tips == false or not WarLessons.early(State.me) then
		wave, beaten = nil, nil
	end
	if
		wave and (now - wave.at > WarLessons.FRESH or times(WarLessons.WAVE) > 0 or not fighting(wave.place))
	then
		wave = nil
	end
	if
		beaten
		and (
			now - beaten.at > WarLessons.WAIT
			or times(WarLessons.BEATEN) >= WarLessons.MOST
			or not fighting(beaten.place)
		)
	then
		beaten = nil
	end
	Calm.beaten = beaten ~= nil
	local news = beaten or wave
	if not news or Calm.guided or not Calm.quiet(true) then
		return
	end
	Calm.guided = true
	if beaten then
		wave, beaten, Calm.beaten = nil, nil, false
		Calm.asking = true
		ask(news.place)
		Calm.asking = false
	else
		wave = nil
		note(WarLessons.WAVE)
		show(
			{
				key = "wave",
				part = 0,
				icon = "swarm",
				text = "More bugs are coming! Beat them, then your flag goes up again.",
				soft = true,
			},
			"Got it!",
			WarLessons.READ,
			function()
				return beaten == nil and fighting(news.place)
			end
		)
	end
	Calm.guided = false
end

function WarController.Init()
	Net.on("Effect", function(name: string, data: any)
		if name == "reinforcements" then
			wave = { place = data.territory, at = os.clock() }
		elseif name == "beaten" then
			-- With a fair chance it is worth going on, and new soldiers are on their way: no doubts then.
			local def, land = Territories.byId[data.territory], State.world.territories[data.territory]
			if
				def
				and land
				and Facts.odds(State.me, Territories.kinds[def.kind], land.guards).level == "bad"
			then
				beaten = { place = data.territory, at = os.clock() }
			elseif WarLessons.early(State.me) and not Calm.learning() then
				Bridge.toast:Fire("good", "New soldiers hatch at home and run back to fight!")
			end
		end
	end)
end

function WarController.Start()
	local saved = State.me.settings[WarLessons.SHOWN]
	shown = if type(saved) == "string" then saved else ""
	while true do
		task.wait(THINK)
		think()
	end
end
return WarController
