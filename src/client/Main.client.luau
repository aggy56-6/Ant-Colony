--!strict
-- Client boot: controllers Init, state loads, then controllers Start.
local Players = game:GetService("Players")
local Client = script.Parent
local State = require(Client.State)
local ORDER = {
	"CameraController",
	"InputController",
	"SprintController",
	"BuildingRenderer",
	"UnitRenderer",
	"TerritoryRenderer",
	"AmbientController",
	"DetailController",
	"EffectsController",
	"PlacementController",
	"SoundController",
	"UIController",
	"SpellController",
	"WatchController",
	"TutorialController",
	"TrackController",
	"WarController",
	"AttackController",
	"WalkController",
	"TipsController",
	"EventController",
	"PassController",
	"NoticeController",
	"RaidController",
	"TrialController",
	"GameController",
	"OfflineController",
}

local loaded: { any } = {}
for _, name in ORDER do
	local module = Client.Controllers:FindFirstChild(name)
	if module then
		table.insert(loaded, (require :: any)(module))
	else
		warn("[Main] missing controller " .. name)
	end
end
for _, c in loaded do
	if c.Init then
		c.Init()
	end
end
State.Init()
State.wait()
for _, c in loaded do
	if c.Start then
		task.spawn(c.Start)
	end
end
local Trailer = require(Client.World.Trailer)
Trailer.Start() -- does nothing outside the place the trailer is filmed in
local player = Players.LocalPlayer :: Player
player:SetAttribute("Returning", (tonumber(State.me.settings.tutorial) or 0) >= 100) -- may leave the loading screen early
player:SetAttribute("ClientReady", true) -- ends the loading screen
