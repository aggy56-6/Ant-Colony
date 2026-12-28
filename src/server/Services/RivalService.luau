--!strict
-- A rival for whoever has never beaten a wild colony: one that lives in this yard right now, with its name in the goal
-- (Config/Goals `rival`). Beating it is taking its mound, once, for a big prize. When there is no such colony, or it makes
-- room for somebody who joined, or its mound falls to another player, the rival ends without a word; another one follows
-- when there is one, and until then the goal is stepped over. Numbers: `rival` in Config/Bots.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Bots = require(Shared.Config.Bots)
local Game = require(Shared.Config.Game)
local Goals = require(Shared.Config.Goals)
local Territories = require(Shared.Config.Territories)
local Economy = require(Shared.Logic.Economy)
local Protection = require(Shared.Logic.Protection)
local Bus = require(Server.Bus)
local BotService = require(script.Parent.BotService)
local BuildingService = require(script.Parent.BuildingService)
local ColonyService = require(script.Parent.ColonyService)
local UnitService = require(script.Parent.UnitService)
type Colony = ColonyService.Colony
type Mine = { id: string, slot: string, name: string, fresh: boolean }

local THINK = 2
local RIVAL = Bots.rival

local RivalService = {}
local rivals: { [Colony]: Mine } = {}
local shown: { [Colony]: number } = {} -- seconds its goal was the next one

local function publish(colony: Colony)
	local mine = rivals[colony]
	local old = colony.data.derived.rival
	local late = (colony.data.stats.rivalLate or 0) > 0
	if not mine then
		if old then
			colony:derive("rival", nil)
		end
	elseif not old or old.name ~= mine.name or old.slot ~= mine.slot or old.late ~= late then
		local new: Types.Rival = { name = mine.name, slot = mine.slot, fresh = mine.fresh, late = late }
		colony:derive("rival", new)
	end
end

local function drop(colony: Colony)
	rivals[colony] = nil
	publish(colony)
end

local function wants(colony: Colony): boolean
	local data = colony.data
	return colony.ready
		and not Protection.learning(data)
		and (data.stats.rival or 0) == 0
		and (data.stats.play or 0) >= RIVAL.AFTER
end

-- The easiest and nearest that is nobody else's rival, if there is a choice.
local function choose(colony: Colony, hosts: { BotService.Host }): BotService.Host?
	local best: BotService.Host?, least = nil, math.huge
	for _, host in hosts do
		local gap = math.abs((tonumber(host.slot) :: number) - (tonumber(colony.slot) :: number))
		local score = host.level * 10 + math.min(gap, Game.MAX_PLAYERS - gap)
		for other, mine in rivals do
			score += if other ~= colony and mine.id == host.id then 100 else 0
		end
		if score < least then
			best, least = host, score
		end
	end
	return best
end

-- How strong the rival of this player may be.
local function most(colony: Colony): number
	local stats = colony.data.stats
	local steps = ((stats.play or 0) - (stats.rivalMet or 0)) / RIVAL.EASIER
	local mine = math.max(Bots.MIN_REFERENCE, (UnitService.strength(colony)))
	local share = if mine < RIVAL.GROWN.strength then RIVAL.SHARE else RIVAL.GROWN.share
	return math.max(RIVAL.LEAST, mine * share * RIVAL.EASING ^ steps)
end

local function think()
	local hosts = BotService.hosts()
	local there: { [string]: boolean } = {}
	for _, host in hosts do
		there[host.id] = true
	end
	local soft: { [string]: number } = {}
	for _, colony in ColonyService.all() do
		local mine = rivals[colony]
		if not wants(colony) then
			drop(colony)
			continue
		elseif not mine or not there[mine.id] then
			local host = choose(colony, hosts)
			if not host then
				drop(colony)
				continue
			end
			local stats = colony.data.stats
			local new: Mine =
				{ id = host.id, slot = host.slot, name = host.name, fresh = stats.rivalMet == nil }
			if not stats.rivalMet then
				colony:set({ "stats", "rivalMet" }, stats.play)
			end
			rivals[colony], mine = new, new
		end
		local goal = Goals.current(colony.data)
		if goal and goal.id == "rival" and (colony.data.stats.rivalLate or 0) == 0 then
			shown[colony] = (shown[colony] or 0) + THINK
			if shown[colony] >= RIVAL.PATIENCE then
				colony:set({ "stats", "rivalLate" }, 1)
			end
		end
		publish(colony)
		soft[mine.id] = math.min(soft[mine.id] or math.huge, most(colony))
	end
	BotService.soften(soft)
end

local function win(colony: Colony, name: string)
	colony:set({ "stats", "rival" }, 1)
	drop(colony)
	local sugar = Economy.packSugar(colony.data, RIVAL.sugar.floor, RIVAL.sugar.minutes / 60)
	colony:give("sugar", sugar)
	colony:give("amber", RIVAL.amber)
	BuildingService.addItem(colony, RIVAL.building, 1, true)
	colony:effect(
		"rivalBeaten",
		{ name = name, sugar = sugar, amber = RIVAL.amber, building = RIVAL.building }
	)
end

-- Everyone whose rival it was and who has soldiers on the mound when it falls has beaten it, not only whose flag flies.
local function onTerritoryChanged(id: string, owner: string?)
	local def = Territories.byId[id]
	if def.kind ~= "Home" or not owner or not ColonyService.byId(owner) then
		return
	end
	local there: { [string]: boolean } = { [owner] = true }
	for _, u in UnitService.sim.units do
		if u.alive and u.zone and u.zone.id == id then
			there[u.owner] = true
		end
	end
	for colony, mine in table.clone(rivals) do
		if mine.slot == tostring(def.homeSlot) and there[colony.id] then
			win(colony, mine.name)
		end
	end
end

function RivalService.Init()
	Bus.territoryChanged:Connect(onTerritoryChanged)
	Bus.vacating:Connect(function(gone: Colony)
		for colony, mine in table.clone(rivals) do
			if mine.id == gone.id then
				drop(colony)
			end
		end
	end)
	Bus.leaving:Connect(function(colony: Colony)
		rivals[colony], shown[colony] = nil, nil
	end)
end

function RivalService.Start()
	while true do
		task.wait(THINK)
		task.spawn(think) -- one failure must not end it for the rest of the server's life
	end
end
return RivalService
