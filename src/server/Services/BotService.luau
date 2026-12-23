--!strict
-- Wild colonies: how many live here, who they are, whom they leave alone, and what beating them pays. What they dig is
-- in Bots/Builder, where they march in Bots/Warlord. They are Colonies without a player (see ColonyService), so every
-- rule of building, hatching, fighting and capturing is the one people play by.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Bots = require(Shared.Config.Bots)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Palette = require(Shared.Config.Palette)
local Territories = require(Shared.Config.Territories)
local Units = require(Shared.Config.Units)
local Economy = require(Shared.Logic.Economy)
local Format = require(Shared.Util.Format)
local Clock = require(Shared.Util.Clock)
local Builder = require(Server.Bots.Builder)
local Warlord = require(Server.Bots.Warlord)
local Bus = require(Server.Bus)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
local TerritoryService = require(script.Parent.TerritoryService)
local UnitService = require(script.Parent.UnitService)
type Colony = ColonyService.Colony
type Bot = {
	colony: Colony,
	temper: Bots.Temper,
	builder: Builder.State,
	war: Warlord.State,
	target: number, -- the strength its soldiers should have
	homeLostAt: number?,
}

local HOUR = 3600
local TUTORIAL_DONE = 100 -- see Facts.TUTORIAL_DONE on the client

local BotService = {}
local rng = Random.new()
local sim = UnitService.sim
local bots: { Bot } = {} -- oldest first
local arrivals = 0
local nextArrival: number? = nil -- nil while nobody is here to see it
local manual: number? = nil -- set by /bots
local lastName = ""
local beat = 0
local fliers = false -- whether every player here has something that can shoot them
local lostBy: { [string]: { owner: string, at: number } } = {} -- territory id -> the wild colony whose flag just fell
local paid: { [string]: { number } } = {} -- player id -> when they earned their last bonuses
local yard: Warlord.Yard =
	{ present = {}, wanted = {}, calm = sim.calm, front = {}, strength = {}, raids = {} }

local function between(range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

---------------------------------------------------------------- people

local function learning(colony: Colony): boolean
	local data = colony.data
	return (tonumber(data.settings.tutorial) or 0) < TUTORIAL_DONE
		and (data.stats.play or 0) < Bots.TUTORIAL_MAX_PLAY
end

local function reachesAir(colony: Colony): boolean
	for _, b in colony.data.buildings do
		local def = Buildings.byId[b.id]
		if b.built and def and def.unit and Units.byId[def.unit].hitsAir then
			return true
		end
	end
	return false
end

-- True for colonies that wild ones may not touch.
local function isCalm(colony: Colony): boolean
	return colony.data.protectedUntil > Clock.now() or learning(colony)
end

-- Looks at every player: who is to be left alone, how strong they are and where they are going.
local function survey()
	local now = Clock.now()
	yard.wanted, yard.front, yard.strength, yard.present = {}, {}, {}, {}
	for _, colony in ColonyService.all() do
		local calm = isCalm(colony)
		sim.calm[colony.id] = (if calm then true else nil) :: any
		yard.strength[colony.id] = UnitService.strength(colony)
		if calm then
			for _, kind in { "twig_", "pebble_", "stump_" } do
				yard.front[kind .. colony.slot] = true
			end
		end
		for _, army in colony.data.armies do
			if army.target then
				yard.wanted[army.target] = true
			end
		end
	end
	for _, u in sim.units do
		local zone = u.zone
		if u.alive and u.player and zone then
			local crowd = yard.present[zone.id]
			if not crowd then
				crowd = {}
				yard.present[zone.id] = crowd
			end
			crowd[u.owner] = (crowd[u.owner] or 0)
				+ math.sqrt(u.damage / u.def.cooldown * u.maxHp) * Units.worth(u.def.id)
		end
	end
	for id, at in yard.raids do
		if at == math.huge then
			local going = false
			for _, bot in bots do
				going = going or bot.war.victim == id
			end
			yard.raids[id] = if going then at else now + Bots.RAID_GAP
		elseif at <= now then
			yard.raids[id] = nil
		end
	end
end

-- The first wild colony is measured against the weakest player here, so there is always one a newcomer can beat; the
-- others against the average. It is a geometric mean: one veteran must not make the whole yard impossible.
local function measure()
	local weakest, logs, count = math.huge, 0, 0
	for _, strength in yard.strength do
		local s = math.max(Bots.MIN_REFERENCE, strength)
		weakest = math.min(weakest, s)
		logs += math.log(s)
		count += 1
	end
	if count == 0 then
		return
	end
	fliers = true
	for _, colony in ColonyService.all() do
		fliers = fliers and reachesAir(colony)
	end
	local average = math.exp(logs / count)
	for i, bot in bots do
		bot.target = (if i == 1 then weakest else average) * bot.temper.strength
	end
end

---------------------------------------------------------------- moving in and out

local function taken(key: "color" | "emblem", value: any, except: Colony?): boolean
	for _, colony in ColonyService.everyone() do
		if colony ~= except and (colony.data.identity :: any)[key] == value then
			return true
		end
	end
	return false
end

local function freeOf(key: "color" | "emblem", list: { any }): any
	local free = {}
	for _, value in list do
		if not taken(key, value) then
			table.insert(free, value)
		end
	end
	return free[rng:NextInteger(1, #free)] -- ten of each for six plots
end

local function freeColor(): number
	local all = {}
	for i in Palette.colony do
		all[i] = i
	end
	return freeOf("color", all)
end

-- People choose their colours; wild colonies wear what is left.
local function repaint()
	for _, bot in bots do
		local colony = bot.colony
		local identity = colony.data.identity
		local color, emblem = taken("color", identity.color, colony), taken("emblem", identity.emblem, colony)
		if color or emblem then
			identity.color = if color then freeColor() else identity.color
			identity.emblem = if emblem then freeOf("emblem", Palette.emblems) else identity.emblem
			ColonyService.publishIdentity(colony)
		end
	end
end

local function freshName(): string
	local free = {}
	for _, name in Bots.names do
		local used = name == lastName
		for _, bot in bots do
			used = used or bot.colony.displayName == Bots.colonyName(name)
		end
		if not used then
			table.insert(free, name)
		end
	end
	lastName = free[rng:NextInteger(1, #free)]
	return Bots.colonyName(lastName)
end

-- The free plot nearest to a player, where there is something to see and to fight over.
local function choosePlot(): string?
	local best: string?, bestScore = nil, math.huge
	for slot = 1, Game.MAX_PLAYERS do
		if not ColonyService.bySlot(tostring(slot)) then
			local score = math.huge
			for _, colony in ColonyService.all() do
				local gap = math.abs(slot - (tonumber(colony.slot) :: number))
				score = math.min(score, math.min(gap, Game.MAX_PLAYERS - gap) + rng:NextNumber() * 0.5)
			end
			if score < bestScore then
				best, bestScore = tostring(slot), score
			end
		end
	end
	return best
end

local function chooseTemper(): Bots.Temper
	for _, temper in Bots.tempers do
		local used = false
		for _, bot in bots do
			used = used or bot.temper == temper
		end
		if not used then
			return temper
		end
	end
	return Bots.tempers[rng:NextInteger(1, #Bots.tempers)]
end

local function tell(kind: "info" | "good", text: string)
	for _, colony in ColonyService.all() do
		if not learning(colony) then
			colony:toast(kind, text)
		end
	end
end

local function arrive(): boolean
	local slot = choosePlot()
	if not slot then
		return false
	end
	arrivals += 1
	local now = Clock.now()
	local id = "wild_" .. arrivals
	local temper = chooseTemper()
	local identity = { name = freshName(), color = freeColor(), emblem = freeOf("emblem", Palette.emblems) }
	sim.wild[id] = true
	local colony = ColonyService.addWild(id, slot, identity)
	local bot: Bot = {
		colony = colony,
		temper = temper,
		builder = Builder.new(now),
		war = Warlord.new(now),
		target = Bots.MIN_REFERENCE * temper.strength,
	}
	Builder.start(colony, bot.builder)
	table.insert(bots, bot)
	tell("info", `{identity.name} moved into an empty plot. No player runs it: its land is yours to take`)
	return true
end

local function forget(colony: Colony)
	for i, bot in bots do
		if bot.colony == colony then
			table.remove(bots, i)
			sim.wild[colony.id] = nil
			yard.raids[colony.id] = nil
			return
		end
	end
end

-- How many wild colonies this many players leave room for.
function BotService.room(people: number): number
	return math.clamp(Game.MAX_PLAYERS - Bots.FREE_PLOTS - people, 0, manual or Bots.MAX)
end

-- Plots come first: called the moment somebody joins, before their save has even loaded.
local function makeRoom()
	local people = #Players:GetPlayers()
	local room = if people > 0 then BotService.room(people) else 0
	while #bots > room do
		ColonyService.removeWild(bots[#bots].colony)
		nextArrival = Clock.now() + between(Bots.ARRIVAL_GAP)
	end
end

local function populate()
	makeRoom()
	local now = Clock.now()
	local seen = false
	for _, colony in ColonyService.all() do
		seen = seen or colony.ready
	end
	if not seen then
		nextArrival = nil
	elseif not nextArrival then
		nextArrival = now + between(Bots.FIRST_ARRIVAL)
	elseif now >= nextArrival and #bots < BotService.room(#Players:GetPlayers()) then
		nextArrival = now + between(Bots.ARRIVAL_GAP)
		arrive()
	end
end

---------------------------------------------------------------- bonuses

local function reward(colony: Colony, bonus: Bots.Bonus, from: string)
	local now = Clock.now()
	local times = paid[colony.id] or {}
	while times[1] and now - times[1] >= HOUR do
		table.remove(times, 1)
	end
	if #times >= Bots.BONUS_PER_HOUR or (#times > 0 and now - times[#times] < Bots.BONUS_GAP) then
		return
	end
	table.insert(times, now)
	paid[colony.id] = times
	local sugar = Economy.packSugar(colony.data, bonus.floor, bonus.minutes / 60)
	colony:give("sugar", sugar)
	colony:toast("reward", `Spoils from {from}: +{Format.short(sugar)} Sugar`)
end

-- A flag comes down before the next one goes up, so the loser is remembered in between.
local function onTerritoryChanged(id: string, owner: string?, old: string?)
	if old then
		local loser = ColonyService.resident(old)
		if loser and loser.wild and not owner then
			lostBy[id] = { owner = old, at = Clock.now() }
		end
	end
	local winner = owner and ColonyService.byId(owner)
	if not winner then
		return
	end
	local def = Territories.byId[id]
	local lost = lostBy[id]
	lostBy[id] = nil
	local host = if def.kind == "Home" then ColonyService.bySlot(tostring(def.homeSlot)) else nil
	if host then
		if host.wild then
			reward(winner, Bots.MOUND_BONUS, host.displayName)
		end
	elseif lost and Clock.now() - lost.at < Bots.BONUS_GAP then
		local loser = ColonyService.resident(lost.owner) -- none when it packed up and left the land behind
		if loser then
			reward(winner, Bots.LAND_BONUS, loser.displayName)
		end
	end
end

---------------------------------------------------------------- thinking

-- True when it has lost its mound for good and moves on.
local function beaten(bot: Bot, now: number): boolean
	if not World.root.territories["home_" .. bot.colony.slot].owner then
		bot.homeLostAt = nil
		return false
	end
	bot.homeLostAt = bot.homeLostAt or now
	return now - (bot.homeLostAt :: number) >= Bots.MOVED_ON
end

local function think()
	beat += 1
	populate()
	if #bots == 0 then
		return
	end
	survey()
	if beat % 10 == 1 then
		measure()
	end
	repaint()
	local now = Clock.now()
	for i, bot in table.clone(bots) do
		if (beat + i) % 2 == 0 then
			if beaten(bot, now) then
				tell("good", `{bot.colony.displayName} has given up and left the yard`)
				ColonyService.removeWild(bot.colony)
				nextArrival = now + between(Bots.ARRIVAL_GAP)
			else
				task.spawn(Builder.step, bot.colony, bot.temper, bot.builder, bot.target, fliers, now)
				task.spawn(Warlord.step, bot.colony, bot.temper, bot.war, yard, now)
			end
		end
	end
end

---------------------------------------------------------------- for /bots

function BotService.count(): number
	return #bots
end

-- Fixes the number of wild colonies, as far as plots allow; nil goes back to Config/Bots.
function BotService.set(count: number?)
	manual = count
	makeRoom()
	while count and #bots < BotService.room(#Players:GetPlayers()) and arrive() do
	end
end

function BotService.Init()
	Bus.vacating:Connect(function(colony: Colony)
		if colony.wild then
			forget(colony)
		end
	end)
	Bus.joined:Connect(function(colony: Colony)
		if isCalm(colony) then
			sim.calm[colony.id] = true
			-- the first lesson happens there
			local camp = "twig_" .. colony.slot
			local holder = ColonyService.resident(World.root.territories[camp].owner or "")
			if holder and holder.wild then
				TerritoryService.release(camp)
			end
		end
	end)
	Bus.leaving:Connect(function(colony: Colony)
		sim.calm[colony.id] = nil
		yard.raids[colony.id] = nil
		yard.strength[colony.id] = nil
		local now = Clock.now()
		for id, times in paid do
			if now - times[#times] >= HOUR then
				paid[id] = nil
			end
		end
	end)
	Bus.territoryChanged:Connect(onTerritoryChanged)
end

function BotService.Start()
	Players.PlayerAdded:Connect(makeRoom)
	while true do
		task.wait(Bots.THINK)
		task.spawn(think) -- one failure must not end it for the rest of the server's life
	end
end
return BotService
