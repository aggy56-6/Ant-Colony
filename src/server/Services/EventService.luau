--!strict
-- Yard-wide events: weather and good times that change everyone's stats, bosses at the Picnic, and termite outposts.
-- The market and the Amber Rain (RainService) read the running event from World themselves. Whatever depends on a stat
-- settles by itself when setSource changes it: a dig keeps the work done so far and its countdown is written anew.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent

local Types = require(Shared.Types)
local Events = require(Shared.Config.Events)
local Game = require(Shared.Config.Game)
local Units = require(Shared.Config.Units)
local Economy = require(Shared.Logic.Economy)
local Pick = require(Shared.Logic.Pick)
local Protection = require(Shared.Logic.Protection)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local Combat = require(Server.Sim.Combat)
local ArmyService = require(script.Parent.ArmyService)
local ColonyService = require(script.Parent.ColonyService)
local TerritoryService = require(script.Parent.TerritoryService)
local UnitService = require(script.Parent.UnitService)
type Colony = ColonyService.Colony
type Unit = Combat.Unit
type Outpost = { zone: Combat.Zone, units: { Unit }, credit: { [string]: number } }

local POLL = 0.5
local ARENA = "picnic"

local EventService = {}
local rng = Random.new()
local sim = UnitService.sim
local boss: Unit? = nil
local bossPaid: { [string]: number } = {} -- damage already reported to the quest metric
local might: { [string]: number } = {} -- damage per second of each army that hit it, at its best during this fight
local tiresAt, tired = 0, false -- when the boss starts to lose strength by itself, and whether they were told
local outposts: { [string]: Outpost } = {}
local last: string? = nil -- never the same event twice in a row

local function each(fn: (Colony) -> ())
	for _, colony in ColonyService.everyone() do
		fn(colony)
	end
end

---------------------------------------------------------------- boss

-- Old enough for a boss, and never saw one.
local function unmet(colony: Colony, play: number): boolean
	local stats = colony.data.stats
	return colony.ready
		and not Protection.learning(colony.data)
		and (stats.play or 0) >= play
		and (stats.bossDamage or 0) == 0
		and not stats.bossMet
end

local function summon(unitId: string)
	local def = Units.byId[unitId]
	local size = Events.boss
	local dps, health = UnitService.yardStrength()
	TerritoryService.suspend(ARENA, true)
	local u = UnitService.spawnNpc({
		owner = "event",
		unit = unitId,
		zone = sim.zones[ARENA],
		seat = 0,
		hpScale = math.max(size.minScale, dps * Events.bossSeconds(dps) / def.hp),
		damageScale = math.max(size.minScale, health * size.hit / def.damage),
	})
	u.credit = {}
	boss = u
	bossPaid, might = {}, {}
	local now = Clock.now()
	tiresAt, tired = now + (World.root.event.endsAt - now) / 2, false
	local hp = math.ceil(u.hp)
	World.set({ "boss" }, { unit = unitId, name = def.name, hp = hp, maxHp = hp })
	for _, colony in ColonyService.all() do
		if unmet(colony, Events.firstBoss.MEETS) then
			colony:set({ "stats", "bossMet" }, 1)
		end
	end
end

-- Whoever never won against a boss is hit no harder than alone against one, however strong the others here are.
local function spare()
	table.clear(sim.spared)
	for _, colony in ColonyService.all() do
		if boss and (colony.data.stats.boss or 0) == 0 then
			sim.spared[colony.id] = Events.boss.hit
		end
	end
end

-- A fight that somebody who never won one takes part in is always won in the end.
local function tire(u: Unit, now: number)
	if now < tiresAt then
		return
	end
	local learner = false
	for id, total in u.credit :: { [string]: number } do
		local colony = ColonyService.byId(id)
		learner = learner or (colony ~= nil and total > 0 and (colony.data.stats.boss or 0) == 0)
	end
	if not learner then
		return
	end
	if not tired then
		tired = true
		each(function(colony)
			colony:toast("good", `{u.def.name} is getting tired. Keep hitting it!`)
		end)
	end
	local left = math.max(POLL, World.root.event.endsAt - Events.firstBoss.EARLY - now)
	u.hp -= u.hp * math.min(1, POLL / left)
	if u.hp < 1 then
		sim:remove(u)
	end
end

local function amberOf(u: Unit, id: string, total: number): number
	local own = might[id] or 0
	return if own > 0 then Events.bossAmber(total / u.maxHp, total / own) else 0
end

-- Everyone who hits it sees what it is worth to them so far.
local function reportBossDamage(u: Unit)
	for id, total in u.credit :: { [string]: number } do
		local fresh = math.floor(total - (bossPaid[id] or 0))
		local colony = ColonyService.byId(id)
		if colony and fresh > 0 then
			might[id] = math.max(might[id] or 0, UnitService.fierceness(colony))
			bossPaid[id] = (bossPaid[id] or 0) + fresh
			Bus.metric:Fire(colony, "bossDamage", fresh, u.def.id)
			local share, amber = math.floor(total / u.maxHp * 1000) / 1000, amberOf(u, id, total)
			local shown = colony.data.derived.bossShare
			if not shown or shown.share ~= share or shown.amber ~= amber then
				colony:derive("bossShare", { share = share, amber = amber })
			end
		end
	end
end

local function rewardBoss(u: Unit)
	for id, total in u.credit :: { [string]: number } do
		local colony = ColonyService.byId(id)
		if not colony then
			continue
		end
		local share, won = total / u.maxHp, amberOf(u, id, total)
		if won == 0 then
			colony:toast("info", `{u.def.name} has fallen! Send your ants for longer next time to win Amber`)
			continue
		end
		local first: number?, sugar: number? = nil, nil
		if (colony.data.stats.boss or 0) == 0 then
			local bonus = Events.firstBoss
			first = bonus.amber
			sugar = Economy.packSugar(colony.data, bonus.floor, bonus.minutes / 60)
			colony:give("sugar", sugar :: number)
		end
		local amber = won + (first or 0)
		colony:give("amber", amber)
		Bus.metric:Fire(colony, "boss", 1, u.def.id)
		colony:toast(
			"reward",
			if share < 0.01
				then `{u.def.name} has fallen! You helped: +{amber} Amber`
				else `{u.def.name} has fallen! You dealt {math.floor(share * 100 + 0.5)}%: +{amber} Amber`
		)
		colony:effect(
			"bossDefeated",
			{ unit = u.def.id, share = share, amber = won, first = first, sugar = sugar }
		)
	end
end

local function clearBoss()
	local u = boss
	boss = nil
	spare()
	if u then
		sim:remove(u)
		for _, colony in ColonyService.all() do
			colony:derive("bossShare", nil)
		end
		World.set({ "boss" }, nil)
		TerritoryService.suspend(ARENA, false)
	end
end

---------------------------------------------------------------- outposts

local function placeOutposts(count: number)
	local spec = Events.outpost
	local public: { [string]: Types.EventOutpost } = {}
	local scale = math.clamp((UnitService.yardStrength()) / spec.full, spec.least, 1)
	local sector = rng:NextInteger(1, Game.MAX_PLAYERS)
	for i = 1, count do
		local id = "outpost_" .. i
		local a = math.rad((sector + spec.angle - 1) * 360 / Game.MAX_PLAYERS)
		sector += Game.MAX_PLAYERS // count
		local x, z = math.sin(a) * spec.distance, -math.cos(a) * spec.distance
		local outpost: Outpost = { zone = sim:addZone(id, x, z, spec.radius), units = {}, credit = {} }
		local seat = 0
		for _, row in spec.defenders do
			for _ = 1, row.count do
				seat += 1
				local u = UnitService.spawnNpc({
					owner = "event",
					unit = row.unit,
					zone = outpost.zone,
					seat = seat,
					hpScale = scale,
					damageScale = scale,
				})
				u.credit = outpost.credit
				table.insert(outpost.units, u)
			end
		end
		outposts[id] = outpost
		public[id] = { name = spec.name, x = x, z = z, radius = spec.radius, defenders = seat }
	end
	World.set({ "event", "outposts" }, public)
end

local function removeOutpost(id: string)
	local outpost = outposts[id]
	outposts[id] = nil
	for _, u in outpost.units do
		sim:remove(u)
	end
	sim:removeZone(outpost.zone)
	World.set({ "event", "outposts", id }, nil)
	ArmyService.dropInvalid()
end

local function pollOutposts(bossId: string?)
	if not next(outposts) then
		return
	end
	for id, outpost in table.clone(outposts) do
		local left = 0
		for _, u in outpost.units do
			if u.alive then
				left += 1
			end
		end
		local public = (World.root.event.outposts :: any)[id]
		if public.defenders ~= left then
			World.set({ "event", "outposts", id, "defenders" }, left)
		end
		if left == 0 then
			for owner in outpost.credit do
				local colony = ColonyService.byId(owner)
				if colony then
					colony:give("amber", Events.outpostAmber)
					colony:toast("reward", `Termite outpost destroyed: +{Events.outpostAmber} Amber`)
				end
			end
			removeOutpost(id)
		end
	end
	if bossId and not next(outposts) then
		summon(bossId)
	end
end

---------------------------------------------------------------- schedule

-- Starts an event now; clients see it in World and announce it (EventController). Nothing happens if one is already running.
function EventService.begin(id: string)
	if World.root.event.id then
		return
	end
	last = id
	local def = Events.byId[id]
	local now = Clock.now()
	World.set(
		{ "event" },
		{ id = id, endsAt = now + def.duration, nextAt = now + def.duration + Game.EVENT_GAP }
	)
	each(function(colony)
		colony:setSource("event", def.modifiers)
	end)
	if def.outposts then
		placeOutposts(def.outposts)
	elseif def.boss then
		summon(def.boss)
	end
	Bus.eventStarted:Fire(id)
end

function EventService.finish()
	local id = World.root.event.id
	if not id then
		return
	end
	World.set({ "event" }, { endsAt = 0, nextAt = Clock.now() + Game.EVENT_GAP })
	clearBoss()
	for outpostId in table.clone(outposts) do
		removeOutpost(outpostId)
	end
	each(function(colony)
		colony:setSource("event", {})
	end)
	Bus.eventEnded:Fire(id)
end

local function poll()
	local event = World.root.event
	local now = Clock.now()
	if event.id then
		local def = Events.byId[event.id]
		local u = boss
		if u then
			reportBossDamage(u)
			if u.alive then
				spare()
				tire(u, now)
			end
			if u.alive then
				local hp = math.ceil(u.hp)
				if (World.root.boss :: any).hp ~= hp then
					World.set({ "boss", "hp" }, hp)
				end
			else
				rewardBoss(u)
				EventService.finish()
				return
			end
		else
			pollOutposts(def.boss)
		end
		if now >= event.endsAt then
			if u then
				each(function(colony)
					colony:toast("info", `{u.def.name} grew bored and left.`)
				end)
			end
			EventService.finish()
		end
	elseif now >= event.nextAt then
		local learner = false
		for _, colony in ColonyService.all() do
			learner = learner or unmet(colony, Events.firstBoss.AFTER)
		end
		if learner then
			local def = Pick.weighted(Events.list, function(e)
				return if e.boss and not e.outposts and e.id ~= last then e.chance else 0
			end, rng:NextNumber())
			EventService.begin((def :: Types.EventDef).id)
		elseif rng:NextNumber() < Game.EVENT_CHANCE then
			local def = Pick.weighted(Events.list, function(e)
				return if e.id == last then 0 else e.chance
			end, rng:NextNumber())
			EventService.begin((def :: Types.EventDef).id)
		else
			World.set({ "event", "nextAt" }, now + Game.EVENT_GAP)
		end
	end
end

function EventService.Init()
	World.set({ "event", "nextAt" }, Clock.now() + Game.EVENT_GAP)
	Bus.settled:Connect(function(colony: Colony)
		local id = World.root.event.id
		if id then
			colony:setSource("event", Events.byId[id].modifiers)
		end
	end)
end

function EventService.Start()
	while true do
		task.wait(POLL)
		task.spawn(poll) -- one failure must not end events for the rest of the server's life
	end
end
return EventService
