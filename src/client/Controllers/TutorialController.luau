--!strict
-- A new player's first minutes: the opening film, then the tutorial. Facts.tutorial decides what comes next, Escort shows it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Palette = require(Shared.Config.Palette)
local Territories = require(Shared.Config.Territories)
local Bridge = require(Client.Bridge)
local Escort = require(Client.Escort)
local State = require(Client.State)
local Actions = require(Client.UI.Actions)
local Facts = require(Client.UI.Facts)
local Motion = require(Client.UI.Motion)
local Ui = require(Client.UI.Ui)
local Cutscene = require(Client.World.Cutscene)

-- What is called out when a step is finished.
local CHEERS: { [string]: string } = {
	place = "Nice!",
	dig = "Nice!",
	digChamber = "They work!",
	collect = "Yum!",
	sell = "Cha-ching!",
	hatch = "To arms!",
	camp = "Charge!",
	march = "Camp captured!",
	placeNext = "Great colony!",
}
local BIG = { sell = true, march = true, placeNext = true }

local TutorialController = {}

local function course(slot: string): Escort.Course
	return {
		parts = Facts.TUTORIAL_PARTS,
		leaving = { "Skip tutorial", "Really skip?" },
		walk = false,
		step = function()
			return Facts.tutorial(State.me, State.world, slot)
		end,
		leave = function()
			Actions.setting("tutorial", Facts.TUTORIAL_DONE)
		end,
		learn = function(s: Facts.Step, button: Ui.Button?)
			if s.lesson then
				Actions.send(button, nil, "SetSetting", "tutorial", s.lesson)
			end
		end,
		act = function(s: Facts.Step, button: Ui.Button)
			if s.key == "gift" then
				Actions.send(button, function(gift: any)
					Bridge.gift:Fire(gift)
				end, "ClaimWelcome")
			elseif s.give then
				Actions.send(button, function()
					Bridge.sound:Fire("reward")
				end, "TutorialGive", s.give)
			elseif s.key == "camp" then
				Actions.send(button, function()
					Bridge.sound:Fire("horn")
					local since = os.clock()
					while not State.me.armies["1"] or not State.me.armies["1"].target do
						if os.clock() - since > 1 then
							return
						end
						task.wait()
					end
					Bridge.watch:Fire("1") -- the first fight is worth seeing, so nobody has to ask for it
				end, "SendArmy", "1", "twig_" .. slot)
			elseif s.key == "march" then
				Bridge.watch:Fire("1")
			else
				return false
			end
			return true
		end,
		cheer = function(old: Facts.Step, new: Facts.Step?)
			if not new or new.part < old.part or old.key == "place" and new.key == "dig" then
				return nil
			end
			return CHEERS[old.key], BIG[old.key]
		end,
	}
end

-- Whether the loading screen still covers everything. It says so itself when it begins to fade.
local function loading(): boolean
	local player = Players.LocalPlayer :: Player
	return player:WaitForChild("PlayerGui"):FindFirstChild("Loading") :: any ~= nil
		and player:GetAttribute("Entering") ~= true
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
			Palette.colony[State.me.identity.color],
			loading
		)
	else
		while loading() do
			task.wait()
		end
	end
	Escort.run(slot, course(slot))
end
return TutorialController
