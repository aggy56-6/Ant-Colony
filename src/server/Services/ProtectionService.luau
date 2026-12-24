--!strict
-- New-player protection. For its first PROTECTION.SECONDS of play after the tutorial a colony and the other players leave
-- each other alone: Combat keeps their soldiers apart (sim.shielded), TerritoryService keeps the land next to the plot for
-- it. The clock stands still in the tutorial and while the player is away. It ends early only when the player says so.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Game = require(Shared.Config.Game)
local Protection = require(Shared.Logic.Protection)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
local UnitService = require(script.Parent.UnitService)
type Colony = ColonyService.Colony

local EXPLAIN_AFTER = 5 -- seconds after the tutorial, whose own last words come first

local ProtectionService = {}
local shielded = UnitService.sim.shielded
local ends: { [Colony]: number } = {} -- running clocks

local function publish(colony: Colony)
	local at = if shielded[colony.id] then ends[colony] or 0 else nil
	colony:derive("protectedUntil", at)
	if World.root.plots[colony.slot].protectedUntil ~= at then
		World.set({ "plots", colony.slot, "protectedUntil" }, at)
	end
	Bus.protection:Fire(colony)
end

local function run(colony: Colony)
	if not Protection.learning(colony.data) then
		ends[colony] = Clock.now() + colony.data.protection
	end
end

local function begin(colony: Colony)
	shielded[colony.id] = true
	run(colony)
	publish(colony)
end

local function finish(colony: Colony)
	colony.data.protection = 0
	ends[colony] = nil
	shielded[colony.id] = nil
	publish(colony)
end

local function explain(colony: Colony)
	task.delay(EXPLAIN_AFTER, function()
		local at = ends[colony]
		if at then
			colony:toast("good", `Nobody can attack you for {Protection.left(at, Clock.now())} of play`)
		end
	end)
end

-- `data.protection` is written without replicating it: clients count down from derived.protectedUntil.
local function tick(colony: Colony)
	local data = colony.data
	if not shielded[colony.id] then
		return
	elseif not Protection.on(data) then
		finish(colony)
		return
	elseif not ends[colony] then
		run(colony)
		if ends[colony] then
			publish(colony)
			explain(colony)
		end
		return
	end
	local before = data.protection
	data.protection = math.max(0, ends[colony] - Clock.now())
	if data.protection == 0 then
		finish(colony)
		colony:toast("bad", "Protection is over. Others can attack you now")
	elseif before > Game.PROTECTION.WARN and data.protection <= Game.PROTECTION.WARN then
		colony:toast(
			"info",
			`{Protection.left(ends[colony], Clock.now())} of protection left. Get your soldiers ready!`
		)
	end
end

-- Ends it for good, because the player chose to.
function ProtectionService.giveUp(colony: Colony): (boolean, string?)
	if not shielded[colony.id] then
		return false, "You aren't protected any more"
	end
	finish(colony)
	colony:toast("info", "You gave up your protection. Others can attack you now")
	return true
end

-- For the Studio commands.
function ProtectionService.set(colony: Colony, seconds: number)
	colony.data.protection = seconds
	if seconds > 0 then
		begin(colony)
	else
		finish(colony)
	end
end

function ProtectionService.Init()
	Bus.settled:Connect(function(colony: Colony)
		if not colony.wild and Protection.on(colony.data) then
			begin(colony)
		end
	end)
	Bus.vacating:Connect(function(colony: Colony)
		local at = ends[colony]
		if at then
			colony.data.protection = math.max(0, at - Clock.now())
			ends[colony] = nil
		end
		shielded[colony.id] = nil
	end)
	ColonyService.handle("EndProtection", ProtectionService.giveUp)
end

function ProtectionService.Start()
	Every(1, tick)
end
return ProtectionService
