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
local Raids = require(Shared.Config.Raids)
local Territories = require(Shared.Config.Territories)
local Units = require(Shared.Config.Units)
local Economy = require(Shared.Logic.Economy)
local Protection = require(Shared.Logic.Protection)
local Format = require(Shared.Util.Format)
local Clock = require(Shared.Util.Clock)
local Builder = require(Server.Bots.Builder)
local Keepers = require(Server.Bots.Keepers)
local Warlord = require(Server.Bots.Warlord)
local Bus = require(Server.Bus)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
local TerritoryService = require(script.Parent.TerritoryService)
local UnitService = require(script.Parent.UnitService)
type Colony = ColonyService.Colony
type Bot = {
	colony: Colony,
	name: string, -- "Amberjaw"
	temper: Bots.Temper,
	builder: Builder.State,
	war: Warlord.State,
	keepers: Keepers.State,
	target: number, -- the strength its soldiers should have
	soft: number?, -- never more than this, for the sake of a player whose rival it is
	homeLostAt: number?,
	wiped: boolean?, -- its mound fell at the top level: this was its last stand
}
type Known = { level: number, points: number }

local HOUR = 3600

local BotService = {}
local rng = Random.new()
local sim = UnitService.sim
local bots: { Bot } = {} -- oldest first
local arrivals = 0
local nextArrival: number? = nil -- nil while nobody is here to see it
local manual: number? = nil -- set by /bots
local lastName = ""
local known: { [string]: Known } = {} -- what each has learned in this yard, by name
local gone: { [string]: boolean } = {} -- names of those wiped out
local closed: { [string]: number } = {} -- their plots -> until when no wild colony moves in
local returning: string? = nil -- driven out, and next to move in again
local mounds: { [string]: number } = {} -- wild colony id -> when beating its mound last taught it something
local beat = 0
local fliers = false -- whether every player here has something that can shoot them
local lostBy: { [string]: { owner: string, at: number } } = {} -- territory id -> the wild colony whose flag just fell
local paid: { [string]: { number } } = {} -- player id -> when they earned their last bonuses
local yard: Warlord.Yard =
	{ present = {}, wanted = {}, calm = sim.calm, front = {}, strength = {}, raids = {} }

local function between(range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

local function levelOf(name: string): number
	local row = known[name]
	return if row then row.level else 1
end

local function find(id: string): Bot?
	for _, bot in bots do
		if bot.colony.id == id then
			return bot
		end
	end
	return nil
end

---------------------------------------------------------------- people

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
	return Protection.on(colony.data) or Protection.learning(colony.data)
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
		bot.target = math.max(
			Bots.LEAST,
			(if i == 1 then weakest else average)
				* bot.temper.strength
				* Raids.rank(levelOf(bot.name)).strength
		)
		bot.target = math.min(bot.target, bot.soft or math.huge)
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

local function freshName(): string?
	if returning then
		lastName, returning = returning, nil
		return lastName
	end
	local free = {}
	for _, name in Bots.names do
		local used = name == lastName or gone[name] == true
		for _, bot in bots do
			used = used or bot.name == name
		end
		if not used then
			table.insert(free, name)
		end
	end
	if #free == 0 then
		return nil
	end
	lastName = free[rng:NextInteger(1, #free)]
	return lastName
end

local function tell(kind: "info" | "good", text: string)
	for _, colony in ColonyService.all() do
		if not Protection.learning(colony.data) then
			colony:toast(kind, text)
		end
	end
end

---------------------------------------------------------------- learning

-- Its level shows in its name and on its plot.
local function wear(bot: Bot)
	local level, colony = levelOf(bot.name), bot.colony
	local name = Bots.colonyName(bot.name, level)
	colony.displayName, colony.data.identity.name = name, name
	ColonyService.publishIdentity(colony)
	World.set({ "plots", colony.slot, "level" }, level)
end

-- Beaten, it gets points and in the end a level; winning takes both away again. See Config/Raids.
function BotService.learn(id: string, points: number)
	local bot = find(id)
	if not bot then
		return
	end
	local row: Known = known[bot.name] or { level = 1, points = 0 }
	known[bot.name] = row
	row.points += points
	local before = row.level
	if row.points >= Raids.level.POINTS then
		row.points = 0
		row.level = math.min(Raids.level.MOST, row.level + 1)
	elseif row.points < 0 then
		row.points = if row.level > 1 then Raids.level.POINTS // 2 else 0
		row.level = math.max(1, row.level - 1)
	end
	if row.level ~= before then
		wear(bot)
		if row.level > before then
			tell(
				"info",
				`{bot.name} evolved to level {Raids.numerals[row.level]}: {Raids.rank(row.level).word}! It is stronger and pays more`
			)
		end
	end
end

-- The free plot nearest to a player, where there is something to see and to fight over.
local function choosePlot(): string?
	local best: string?, bestScore = nil, math.huge
	for slot = 1, Game.MAX_PLAYERS do
		if not ColonyService.bySlot(tostring(slot)) and not closed[tostring(slot)] then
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

local function arrive(): boolean
	local slot = choosePlot()
	local name = if slot then freshName() else nil
	if not slot or not name then
		return false
	end
	arrivals += 1
	local now = Clock.now()
	local id = "wild_" .. arrivals
	local temper = chooseTemper()
	local level = levelOf(name)
	local identity = {
		name = Bots.colonyName(name, level),
		color = freeColor(),
		emblem = freeOf("emblem", Palette.emblems),
	}
	sim.wild[id] = true
	local colony = ColonyService.addWild(id, slot, identity)
	local bot: Bot = {
		colony = colony,
		name = name,
		temper = temper,
		builder = Builder.new(now),
		war = Warlord.new(now),
		keepers = Keepers.new(),
		target = Bots.LEAST,
	}
	Builder.start(colony, bot.builder)
	table.insert(bots, bot)
	wear(bot)
	tell(
		"info",
		if level > 1
			then `{Bots.shortName(name, level)} is back! {Raids.rank(level).word} this time`
			else `{identity.name} moved in. No player runs it. Beat it and it evolves!`
	)
	return true
end

local function forget(colony: Colony)
	for i, bot in bots do
		if bot.colony == colony then
			table.remove(bots, i)
			sim.wild[colony.id] = nil
			yard.raids[colony.id] = nil
			mounds[colony.id] = nil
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
	local fewer = 0
	for slot, untilAt in closed do
		if untilAt <= now then
			closed[slot] = nil
		else
			fewer += 1
		end
	end
	local room = math.min(BotService.room(#Players:GetPlayers()), (manual or Bots.MAX) - fewer)
	local seen = false
	for _, colony in ColonyService.all() do
		seen = seen or colony.ready
	end
	if not seen then
		nextArrival = nil
	elseif not nextArrival then
		nextArrival = now + between(Bots.FIRST_ARRIVAL)
	elseif now >= nextArrival and #bots < room then
		nextArrival = now + between(Bots.ARRIVAL_GAP)
		arrive()
	end
end

---------------------------------------------------------------- bonuses

local function reward(colony: Colony, bonus: Bots.Bonus, from: Colony)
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
	local bot = find(from.id)
	local richer = Raids.richer(if bot then levelOf(bot.name) else 1)
	local sugar = math.floor(Economy.packSugar(colony.data, bonus.floor, bonus.minutes / 60) * richer)
	colony:give("sugar", sugar)
	colony:toast("reward", `Spoils from {from.displayName}: +{Format.short(sugar)} Sugar`)
end

-- The end of a colony that had learned everything. The whole yard hears who did it.
local function wipeOut(bot: Bot, winner: Colony)
	local colony = bot.colony
	if ColonyService.resident(colony.id) ~= colony then
		return -- made room for somebody who joined
	end
	local name = Bots.shortName(bot.name, levelOf(bot.name))
	gone[bot.name], known[bot.name] = true, nil
	closed[colony.slot] = Clock.now() + Bots.wiped.EMPTY
	ColonyService.removeWild(colony)
	local bonus = Bots.wiped.bonus
	local sugar = math.floor(Economy.packSugar(winner.data, bonus.floor, bonus.minutes / 60))
	winner:give("sugar", sugar)
	winner:toast("reward", `You wiped out {name} for good! +{Format.short(sugar)} Sugar`)
	for _, other in ColonyService.all() do
		if other ~= winner and not Protection.learning(other.data) then
			other:toast("good", `{winner.displayName} wiped out {name}! It is gone for good`)
		end
	end
end

-- A flag comes down before the next one goes up, so the loser is remembered in between.
local function onTerritoryChanged(id: string, owner: string?, old: string?, back: boolean?)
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
	if back then
		return
	end
	local host = if def.kind == "Home" then ColonyService.bySlot(tostring(def.homeSlot)) else nil
	if host then
		if host.wild then
			reward(winner, Bots.MOUND_BONUS, host)
			local now = Clock.now()
			local bot = find(host.id)
			if bot and not bot.wiped and levelOf(bot.name) >= Raids.level.MOST then
				bot.wiped = true
				task.defer(wipeOut, bot, winner) -- the capture itself has to end first
			elseif now - (mounds[host.id] or -math.huge) >= Bots.BONUS_GAP then
				mounds[host.id] = now
				BotService.learn(host.id, Raids.level.mound)
			end
		end
	elseif lost and Clock.now() - lost.at < Bots.BONUS_GAP then
		local loser = ColonyService.resident(lost.owner) -- none when it packed up and left the land behind
		if loser then
			reward(winner, Bots.LAND_BONUS, loser)
			BotService.learn(loser.id, Raids.level.land)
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

-- Somebody always stays at the mound.
local function guard(bot: Bot, now: number)
	local enemies = false
	for who in yard.present["home_" .. bot.colony.slot] or {} :: { [string]: number } do
		enemies = enemies or who ~= bot.colony.id
	end
	local count = Bots.keepers.count[levelOf(bot.name)]
	local strength = bot.target * Bots.keepers.share
	local soft = bot.soft
	if soft then
		count, strength = math.max(count, Bots.rival.KEEPERS), soft * Bots.rival.HORDE
	end
	Keepers.step(bot.colony, bot.keepers, count, strength, enemies, now)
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
				tell("good", `{bot.colony.displayName} has given up. It will be back!`)
				returning = bot.name
				ColonyService.removeWild(bot.colony)
				nextArrival = now + between(Bots.ARRIVAL_GAP)
			else
				task.spawn(Builder.step, bot.colony, bot.temper, bot.builder, bot.target, fliers, now)
				task.spawn(guard, bot, now)
				task.spawn(Warlord.step, bot.colony, bot.temper, bot.war, yard, now)
			end
		end
	end
end

---------------------------------------------------------------- for RaidService and /bots

-- Wild colonies that could send a war party right now: not one whose own mound is under someone's flag.
export type Sender = { colony: Colony, name: string, level: number }
function BotService.senders(): { Sender }
	local out: { Sender } = {}
	for _, bot in bots do
		local colony = bot.colony
		if
			colony.data.derived.soldiers > 0
			and not bot.wiped
			and not World.root.territories["home_" .. colony.slot].owner
		then
			local level = levelOf(bot.name)
			table.insert(out, { colony = colony, name = Bots.shortName(bot.name, level), level = level })
		end
	end
	return out
end

-- Those a player could be sent against right now, for RivalService: nobody's flag flies over their mound.
export type Host = { id: string, slot: string, name: string, level: number }
function BotService.hosts(): { Host }
	local out: { Host } = {}
	for _, bot in bots do
		local slot = bot.colony.slot
		if not bot.wiped and not World.root.territories["home_" .. slot].owner then
			table.insert(out, { id = bot.colony.id, slot = slot, name = bot.name, level = levelOf(bot.name) })
		end
	end
	return out
end

-- Keeps every wild colony listed at that strength at most, and the others as strong as ever.
function BotService.soften(most: { [string]: number })
	for _, bot in bots do
		bot.soft = most[bot.colony.id]
	end
end

-- Whether wild ones have to leave this player alone, and whether the player could shoot at fliers.
BotService.isCalm, BotService.reachesAir = isCalm, reachesAir

function BotService.count(): number
	return #bots
end

-- Fixes the number of wild colonies, as far as plots allow; nil goes back to Config/Bots.
function BotService.set(count: number?)
	manual = count
	table.clear(closed)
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
