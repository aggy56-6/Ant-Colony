--!strict
-- Inventory, placement, land and the dig queue. Other services add and remove buildings only through here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)
local Materials = require(Shared.Config.Materials)
local PrestigeConfig = require(Shared.Config.Prestige)
local Walkthroughs = require(Shared.Config.Walkthroughs)
local Grid = require(Shared.Logic.Grid)
local Digging = require(Shared.Logic.Digging)
local Economy = require(Shared.Logic.Economy)
local Permanent = require(Shared.Logic.Permanent)
local Prestige = require(Shared.Logic.Prestige)
local Production = require(Shared.Logic.Production)
local Protection = require(Shared.Logic.Protection)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local Every = require(Server.Every)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local TICK = 0.2
local EPSILON = 1e-4

local BuildingService = {}

-- `at` is the time every queued job's `work` was measured; `speeds` is what each job gets until the next change.
type Site = { at: number, speeds: { [string]: number }, diggers: number, buildSpeed: number, busy: boolean }
local sites: { [Colony]: Site } = {}

---------------------------------------------------------------- inventory and lookups

local KEEP = "There is only one of these. Stash it instead!"

-- `gift` = paid for with Robux or given as a reward, so that a prestige leaves it to the player.
function BuildingService.addItem(colony: Colony, id: string, count: number, gift: boolean?)
	local def = Buildings.get(id)
	local left = (colony.data.inventory[id] or 0) + count
	assert(left >= 0, "inventory would go negative")
	colony:set({ "inventory", id }, if left > 0 then left else nil)
	if gift and not Prestige.always(def) then
		colony:set({ "kept", id }, (colony.data.kept[id] or 0) + count)
	end
	if count > 0 then
		Bus.itemGained:Fire(colony, id)
	end
end

-- After copies were sold or used up: no more can be permanent or finished than there are. Those bought with Sugar go
-- first, and those never dug.
function BuildingService.countKept(colony: Colony, id: string)
	for _, uid in Permanent.settle(colony.data, id) do
		colony:touch({ "buildings", uid })
	end
	colony:touch({ "kept", id })
	colony:touch({ "dug", id })
end

function BuildingService.hasBuilt(colony: Colony, id: string): boolean
	for _, b in colony.data.buildings do
		if b.id == id and b.built then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- goods

-- Materials the player was told about, so that it is said once and again only after some were sold.
local told: { [Colony]: { [string]: boolean } } = {}
local checking: { [Colony]: boolean } = {}

local function limit(colony: Colony, material: string): number
	return Economy.limit(colony.data.derived.carry, material)
end

-- How many more of this may come in from outside. What waits in foragers and granaries has its place already.
function BuildingService.room(colony: Colony, material: string): number
	local data = colony.data
	local waiting = Production.waiting(data.buildings, data.derived.output, Clock.now())
	return math.max(0, limit(colony, material) - (data.materials[material] or 0) - (waiting[material] or 0))
end

function BuildingService.fullText(materials: { string }): string
	return if #materials == 1
		then `No room for more {Materials.byId[materials[1]].name}. Sell them at the market!`
		else "No room for any more goods. Sell them at the market!"
end

-- One notice for the first goods that reach their limit and one when all have, not one for each.
local function noticeFull(colony: Colony)
	local mine = told[colony] or {}
	told[colony] = mine
	local fresh, known, all = {} :: { string }, false, true
	local function open(material: string): boolean
		return (colony.data.materials[material] or 0) < limit(colony, material)
	end
	for material in colony.data.derived.carry do
		if open(material) then
			all = false
		end
	end
	for _, material in Economy.dearest(colony.data.materials) do
		if open(material) then
			continue
		elseif mine[material] then
			known = true
		else
			mine[material] = true
			table.insert(fresh, material)
		end
	end
	if #fresh > 0 and all then
		local kinds: { string } = {}
		for material in colony.data.derived.carry do
			table.insert(kinds, material)
		end
		colony:toast("bad", BuildingService.fullText(if #kinds > 0 then kinds else fresh))
	elseif #fresh > 0 and not known then
		colony:toast("bad", BuildingService.fullText({ fresh[1] }))
	end
end

-- Adds to what is carried, or takes away (a negative amount). Goods that come out of the colony's own buildings always
-- fit; `outside` is for the others, of which only as many come as there is room for. Returns how much it was, so the
-- caller keeps the rest.
function BuildingService.addMaterial(
	colony: Colony,
	material: string,
	amount: number,
	outside: boolean?
): number
	local moved = if outside then math.min(amount, BuildingService.room(colony, material)) else amount
	local had = colony.data.materials[material] or 0
	local left = had + moved
	assert(left >= 0, "materials would go negative")
	colony:set({ "materials", material }, if left > 0 then left else nil)
	local most = limit(colony, material)
	if told[colony] and had < most * 0.9 then
		told[colony][material] = nil
	end
	if amount > 0 and left >= most and not checking[colony] then
		checking[colony] = true
		task.defer(function() -- after everything collected in the same moment
			checking[colony] = nil
			if ColonyService.get(colony.player) == colony then
				noticeFull(colony)
			end
		end)
	end
	if outside or moved < 0 then
		Bus.goodsChanged:Fire(colony)
	end
	return moved
end

-- Uses up goods for crafting: first what is carried, then what granaries hold.
function BuildingService.useMaterial(colony: Colony, material: string, amount: number)
	assert(Economy.owned(colony.data, material) >= amount, "not that many goods")
	local carried = math.min(amount, colony.data.materials[material] or 0)
	if carried > 0 then
		BuildingService.addMaterial(colony, material, -carried)
	end
	local need = amount - carried
	for uid, b in colony.data.buildings do
		local goods = b.goods
		local n = if goods then math.min(need, goods[material] or 0) else 0
		if goods and n > 0 then
			need -= n
			goods[material] = (if goods[material] > n then goods[material] - n else nil) :: any
			if next(goods) == nil then
				b.goods = nil
			end
			colony:touch({ "buildings", uid })
		end
	end
	Bus.goodsChanged:Fire(colony)
end

-- Takes a forager's whole units out of it. Returns how many. They stay in the colony, so the forager may make that many less.
function BuildingService.take(colony: Colony, uid: string): number
	local b = colony.data.buildings[uid]
	if not Buildings.get(b.id).material or not b.built then
		return 0
	end
	local now = Clock.now()
	local output = colony.data.derived.output[uid]
	local stored = Production.stored(b, output, now)
	local amount = math.floor(stored + 1e-6)
	if amount <= 0 then
		return 0
	end
	b.stored, b.lastTick = math.max(0, stored - amount), now
	colony:touch({ "buildings", uid })
	if output then
		output.cap = math.max(0, output.cap - amount)
		colony:touch({ "derived", "output", uid })
	end
	return amount
end

-- Whoever beats a base carries off a share of everything that waits in foragers and granaries. Returns what is gone, by material. What
-- the player carries and the buildings themselves are never touched.
function BuildingService.rob(colony: Colony, share: number): { [string]: number }
	local gone: { [string]: number } = {}
	local now = Clock.now()
	for uid, b in colony.data.buildings do
		local own = Buildings.get(b.id).material
		if own and b.built then
			local stored = Production.stored(b, colony.data.derived.output[uid], now)
			local n = math.floor(stored * share)
			if n > 0 then
				b.stored, b.lastTick = stored - n, now
				gone[own] = (gone[own] or 0) + n
				colony:touch({ "buildings", uid })
			end
		end
		if b.goods then
			for material, amount in table.clone(b.goods) do
				local n = math.floor(amount * share)
				if n > 0 then
					b.goods[material] = amount - n
					gone[material] = (gone[material] or 0) + n
					colony:touch({ "buildings", uid })
				end
			end
		end
	end
	if next(gone) then
		Bus.goodsChanged:Fire(colony)
	end
	return gone
end

-- Empties a forager or a granary into the player's hands. Everything fits: the limit counts what waits here too.
-- Returns what came out, by material.
function BuildingService.harvest(colony: Colony, uid: string): { [string]: number }
	local b = colony.data.buildings[uid]
	local got: { [string]: number } = b.goods or {}
	if b.goods then
		b.goods = nil
		colony:touch({ "buildings", uid })
	end
	local own = Buildings.get(b.id).material
	local n = BuildingService.take(colony, uid)
	if own and n > 0 then
		got[own] = (got[own] or 0) + n
	end
	for material, amount in got do
		BuildingService.addMaterial(colony, material, amount)
		Bus.metric:Fire(colony, "collect", amount, material)
	end
	return got
end

---------------------------------------------------------------- mirrors and modifiers

local function publishCarry(colony: Colony)
	local storage = colony:stat("storage.cap")
	local new, old =
		Production.carry(colony.data.buildings, colony:stat("goods.carry"), storage),
		colony.data.derived.carry
	colony:derive("storageCap", math.floor(storage * colony:stat("goods.carry") + 1e-6))
	for material, n in new do
		if old[material] ~= n then
			colony:set({ "derived", "carry", material }, n)
		end
	end
	for material in table.clone(old) do
		if not new[material] then
			colony:set({ "derived", "carry", material }, nil)
		end
	end
end

local function publish(colony: Colony, uid: string)
	local b = colony.data.buildings[uid]
	local output = colony.data.derived.output[uid]
	World.set(
		{ "plots", colony.slot, "buildings", uid },
		if b
			then {
				id = b.id,
				x = b.x,
				z = b.z,
				rot = b.rot,
				built = b.built,
				mutation = b.mutation,
				crew = if output then output.crew else nil,
			}
			else nil
	)
end

function BuildingService.setMutation(colony: Colony, uid: string, mutation: string)
	colony:set({ "buildings", uid, "mutation" }, mutation)
	publish(colony, uid)
	Bus.buildingsChanged:Fire(colony)
end

local function applyModifiers(colony: Colony)
	local list: { Types.Modifier } = {}
	for _, b in colony.data.buildings do
		local def = Buildings.byId[b.id]
		if b.built and def and def.modifiers then
			for _, m in def.modifiers do
				table.insert(list, m)
			end
		end
	end
	colony:setSource("buildings", list)
end

---------------------------------------------------------------- digging

-- Brings every job's `work` up to `now` at the speeds it had.
local function progress(colony: Colony, site: Site, now: number)
	for uid, speed in site.speeds do
		local b = colony.data.buildings[uid]
		if b and not b.built then
			b.work = math.max(0, (b.work or 0) - speed * (now - site.at))
		end
	end
	site.at = now
end

-- Shares the diggers out again and rewrites the countdowns that changed. Call after progress().
local function allocate(colony: Colony, site: Site)
	local data = colony.data
	site.diggers = math.max(1, math.floor(colony:stat("diggers")))
	site.buildSpeed = colony:stat("build.speed")
	local focus = if data.digFocus then table.find(data.digQueue, data.digFocus) else nil
	if data.digFocus and not focus then
		colony:set({ "digFocus" }, nil) -- finished, sold or stashed
	end
	local counts = Digging.allocate(#data.digQueue, site.diggers, focus)
	local busy = 0
	site.speeds = {}
	for i, uid in data.digQueue do
		local b = data.buildings[uid]
		busy += counts[i]
		local wasQueued, wasDoneAt = b.queued, b.doneAt
		b.lastTick = site.at
		if counts[i] > 0 then
			site.speeds[uid] = Digging.speed(counts[i], site.buildSpeed)
			b.queued = nil
			b.doneAt = site.at + (b.work or 0) / site.speeds[uid]
		else
			b.queued = true
			b.doneAt = nil
		end
		-- Most jobs go on as before, and a long queue is too much to resend on every change.
		if b.queued ~= wasQueued or math.abs((b.doneAt or 0) - (wasDoneAt or 0)) > 0.01 then
			colony:touch({ "buildings", uid })
		end
	end
	colony:derive("diggers", site.diggers)
	colony:derive("diggersBusy", busy)
end

-- The first forager anyone works at has something ready at once. That moment comes with the forager, or with the first
-- chamber when the forager stood there before it.
local function firstHaul(colony: Colony)
	local data = colony.data
	if (data.stats.collect or 0) > 0 then
		return
	end
	local forager: string?, housed = nil, false
	for uid, b in data.buildings do
		if b.built then
			local def = Buildings.get(b.id)
			if Buildings.isForager(def) then
				if forager then
					return
				end
				forager = uid
			end
			housed = housed or def.workers ~= nil
		end
	end
	if forager and housed then
		local b = data.buildings[forager]
		b.stored = math.max(b.stored or 0, Game.FIRST_HAUL)
		colony:touch({ "buildings", forager })
	end
end

-- `before` = it was dug an earlier time, so there is nothing new to write down.
local function finish(colony: Colony, uid: string, at: number, before: boolean?)
	local b = colony.data.buildings[uid]
	if not colony.wild and not colony.data.everBuilt[b.id] then
		colony:set({ "everBuilt", b.id }, true)
	end
	b.built, b.work, b.doneAt, b.queued = true, nil, nil, nil
	if not before and not colony.wild then
		Permanent.count(colony.data, b.id, 1)
		colony:touch({ "dug", b.id })
	end
	b.stored, b.lastTick = 0, at
	local i = table.find(colony.data.digQueue, uid)
	if i then
		table.remove(colony.data.digQueue, i)
		colony:touch({ "digQueue" })
	end
	colony:touch({ "buildings", uid })
	firstHaul(colony)
	publish(colony, uid)
	if Buildings.get(b.id).modifiers then
		applyModifiers(colony)
	end
end

-- `quiet` = nothing was dug: a finished building came back out of the Stash. No quest counts it again.
local function announce(colony: Colony, finished: { string }, quiet: boolean?)
	for _, uid in finished do
		local b = colony.data.buildings[uid]
		if b then
			local def = Buildings.get(b.id)
			if not colony.wild and not quiet then
				Bus.metric:Fire(colony, "build", 1, if Buildings.isForager(def) then "forager" else def.kind)
			end
			Bus.buildingFinished:Fire(colony, uid)
		end
	end
	if #finished > 0 then
		Bus.buildingsChanged:Fire(colony)
	end
end

-- Completes everything due by `now`, in order, so a finished Digger Den speeds up the jobs after it.
local function advance(colony: Colony, site: Site, now: number): { string }
	local finished: { string } = {}
	site.busy = true
	while true do
		local nextAt = math.huge
		for uid, speed in site.speeds do
			nextAt = math.min(nextAt, site.at + (colony.data.buildings[uid].work or 0) / speed)
		end
		if nextAt > now + EPSILON then
			break
		end
		progress(colony, site, math.max(site.at, nextAt))
		for _, uid in table.clone(colony.data.digQueue) do
			local speed = site.speeds[uid]
			-- Compared in seconds: at high speed the clock is too coarse to bring `work` itself down to nothing.
			if speed and (colony.data.buildings[uid].work or 0) / speed <= EPSILON then
				finish(colony, uid, site.at)
				table.insert(finished, uid)
			end
		end
		allocate(colony, site)
	end
	site.busy = false
	return finished
end

-- Runs `change` with the dig queue settled, then shares the diggers out again.
local function withQueue(colony: Colony, change: () -> ())
	local site = sites[colony]
	local now = Clock.now()
	local finished = advance(colony, site, now)
	progress(colony, site, math.max(site.at, now))
	change()
	allocate(colony, site)
	announce(colony, finished)
end

-- Ends every job under way or waiting. False when there is none.
function BuildingService.finishDigging(colony: Colony): boolean
	local site = sites[colony]
	if not site or #colony.data.digQueue == 0 then
		return false
	end
	withQueue(colony, function()
		for _, uid in colony.data.digQueue do
			colony.data.buildings[uid].work = 0
		end
	end)
	announce(colony, advance(colony, site, Clock.now()))
	return true
end

---------------------------------------------------------------- lifecycle

-- What the diggers did while the player was away, for the welcome-back summary: how many of each building they finished,
-- and how many that had been waiting they begin with now.
local awayDigs: { [Colony]: { built: { [string]: number }, starting: number } } = {}
function BuildingService.dugAway(colony: Colony): ({ [string]: number }, number)
	local dug = awayDigs[colony]
	if dug then
		return dug.built, dug.starting
	end
	return {}, 0
end

-- Diggers finish what they were at when the player left, at the time its countdown said, and then rest: whatever was
-- waiting in the queue begins at the return. Works from the saved state alone, so a crash is like leaving at the last
-- autosave. Returns what is finished and what waited.
local function digAway(colony: Colony, now: number): ({ string }, { string })
	local buildings = colony.data.buildings
	local due: { string }, waited: { string } = {}, {}
	for _, uid in colony.data.digQueue do
		local b = buildings[uid]
		if not b.doneAt then
			table.insert(waited, uid)
		elseif b.doneAt <= now + EPSILON then
			table.insert(due, uid)
		else
			b.work = Digging.left(b, now)
		end
	end
	table.sort(due, function(a, b)
		return (buildings[a].doneAt :: number) < (buildings[b].doneAt :: number)
	end)
	for _, uid in due do
		finish(colony, uid, math.min(buildings[uid].doneAt :: number, now))
	end
	return due, waited
end

local function onSettled(colony: Colony)
	local data = colony.data
	for uid, b in data.buildings do
		if not Buildings.byId[b.id] then
			data.buildings[uid] = nil -- retired from the catalogue
		end
	end
	local queue = {}
	for _, uid in data.digQueue do
		if data.buildings[uid] and not data.buildings[uid].built and not table.find(queue, uid) then
			table.insert(queue, uid)
		end
	end
	for uid, b in data.buildings do
		if not b.built and not table.find(queue, uid) then
			table.insert(queue, uid)
		end
	end
	data.digQueue = queue
	for uid in data.buildings do
		publish(colony, uid)
	end
	applyModifiers(colony)

	-- Every modifier source has to be in place before the diggers are shared out again.
	task.defer(function()
		if ColonyService.resident(colony.id) ~= colony then
			return
		end
		local now = Clock.now()
		local finished, waited = digAway(colony, now)
		local site: Site = { at = now, speeds = {}, diggers = 0, buildSpeed = 1, busy = false }
		sites[colony] = site
		allocate(colony, site)
		local built: { [string]: number }, starting = {}, 0
		for _, uid in finished do
			local id = data.buildings[uid].id
			built[id] = (built[id] or 0) + 1
		end
		for _, uid in waited do
			starting += if data.buildings[uid].doneAt then 1 else 0
		end
		awayDigs[colony] = { built = built, starting = starting }
		announce(colony, finished)
	end)
end

---------------------------------------------------------------- requests

local function validSpot(
	colony: Colony,
	def: Types.BuildingDef,
	x: number,
	z: number,
	rot: number,
	uid: string?
)
	return Grid.blocked(Buildings.byId, colony.data.land, colony.data.buildings, def, x, z, rot, uid)
end

-- Opens the site and returns its uid. Without any work to do it is finished at once. `stays` = one of the permanent
-- stash, `before` = it was finished once.
local function dig(
	colony: Colony,
	def: Types.BuildingDef,
	x: number,
	z: number,
	rot: number,
	work: number,
	stays: boolean?,
	before: boolean?
): string
	local data = colony.data
	local uid = tostring(data.nextUid)
	colony:set({ "nextUid" }, data.nextUid + 1)
	local instant = work <= 0
	withQueue(colony, function()
		data.buildings[uid] = {
			id = def.id,
			x = x,
			z = z,
			rot = rot,
			built = false,
			stored = 0,
			lastTick = Clock.now(),
			worker = false,
			work = work,
			stays = if stays then true else nil,
		}
		if not instant then
			table.insert(data.digQueue, if def.keep then 1 else #data.digQueue + 1, uid) -- a gift is dug at once
			colony:touch({ "digQueue" })
			publish(colony, uid)
		end
	end)
	if instant then
		finish(colony, uid, Clock.now(), before)
		announce(colony, { uid }, before)
	else
		Bus.buildingsChanged:Fire(colony)
	end
	return uid
end

local function place(colony: Colony, id: string, x: number, z: number, rot: number): (boolean, any?)
	local data = colony.data
	local def = Buildings.byId[id]
	if not def or (data.inventory[id] or 0) < 1 then
		return false, "You don't have one of those"
	elseif not sites[colony] then
		return false, "Still loading"
	elseif not Economy.unlocked(data, def) then
		return false, "Learn it in Skills first"
	elseif def.limit and Economy.placed(data, id) >= def.limit then
		return false, `Only {def.limit} allowed`
	end
	local problem = validSpot(colony, def, x, z, rot)
	if problem then
		return false, problem
	end
	local copies = Permanent.copies(data, id)
	BuildingService.addItem(colony, id, -1)
	if copies.ready > 0 then
		return true, dig(colony, def, x, z, rot, 0, copies.stashed > 0, true)
	end
	local free = if data.prestige.level > 0 then PrestigeConfig.QUICK_DIGS else Game.QUICK_DIGS
	local quick = (data.stats.build or 0) - data.prestige.built + #data.digQueue < free
	local work = if quick then math.min(def.buildTime, Game.QUICK_DIG_TIME) else def.buildTime
	return true, dig(colony, def, x, z, rot, work, copies.stashed > 0)
end

-- A wild colony's buildings cost nothing, but they stand on the same grid and are dug by the same diggers. Returns the
-- new uid, or nil when it doesn't fit there. `work` is in digger-seconds.
function BuildingService.digWild(
	colony: Colony,
	id: string,
	x: number,
	z: number,
	rot: number,
	work: number
): string?
	local def = Buildings.get(id)
	if not sites[colony] or validSpot(colony, def, x, z, rot) then
		return nil
	end
	return dig(colony, def, x, z, rot, if def.buildTime > 0 then work else 0)
end

local function remove(colony: Colony, uid: string)
	BuildingService.harvest(colony, uid)
	local b = colony.data.buildings[uid]
	withQueue(colony, function()
		local i = table.find(colony.data.digQueue, uid)
		if i then
			table.remove(colony.data.digQueue, i)
			colony:touch({ "digQueue" })
		end
		colony:set({ "buildings", uid }, nil)
	end)
	publish(colony, uid)
	if b.built and Buildings.get(b.id).modifiers then
		applyModifiers(colony)
	end
	Bus.buildingRemoved:Fire(colony, uid)
	Bus.buildingsChanged:Fire(colony)
end

BuildingService.remove = remove

function BuildingService.openLand(colony: Colony, cx: number, cz: number)
	local key = `{cx},{cz}`
	colony:set({ "land", key }, true)
	World.set({ "plots", colony.slot, "land", key }, true)
end

local function handleOwn(name: string, handler: (Colony, string, ...any) -> (boolean, any?))
	ColonyService.handle(name, function(colony, uid, ...)
		if not sites[colony] then
			return false, "Still loading"
		elseif not colony.data.buildings[uid] then
			return false, "That building is gone"
		end
		return handler(colony, uid, ...)
	end)
end

function BuildingService.Start()
	Bus.settled:Connect(onSettled)
	Bus.vacating:Connect(function(colony: Colony)
		local site = sites[colony]
		if site then
			local now = Clock.now()
			advance(colony, site, now)
			progress(colony, site, math.max(site.at, now))
			allocate(colony, site)
		end
		sites[colony] = nil
		awayDigs[colony] = nil
		told[colony], checking[colony] = nil, nil
	end)
	Bus.buildingsChanged:Connect(function(colony: Colony)
		if not colony.wild then
			publishCarry(colony)
		end
	end)
	Bus.modifiers:Connect(function(colony: Colony)
		if not colony.wild then
			publishCarry(colony)
		end
		local site = sites[colony]
		if
			site
			and not site.busy
			and (
				site.diggers ~= math.max(1, math.floor(colony:stat("diggers")))
				or site.buildSpeed ~= colony:stat("build.speed")
			)
		then
			withQueue(colony, function() end)
		end
	end)
	Every(TICK, function(colony)
		local site = sites[colony]
		if site then
			announce(colony, advance(colony, site, Clock.now()))
		end
	end, true)

	ColonyService.handle("Place", place)
	handleOwn("Move", function(colony, uid, x, z, rot)
		local b = colony.data.buildings[uid]
		local problem = validSpot(colony, Buildings.get(b.id), x, z, rot, uid)
		if problem then
			return false, problem
		end
		b.x, b.z, b.rot = x, z, rot
		colony:touch({ "buildings", uid })
		publish(colony, uid)
		Bus.buildingsChanged:Fire(colony)
		return true
	end)
	handleOwn("PickUp", function(colony, uid)
		local b = colony.data.buildings[uid]
		withQueue(colony, function() end) -- one that is due this very moment still counts as dug
		if b.mutation then
			return false, "Mutated buildings can only be moved"
		end
		remove(colony, uid)
		BuildingService.addItem(colony, b.id, 1)
		return true
	end)
	handleOwn("SellBuilding", function(colony, uid)
		local b = colony.data.buildings[uid]
		local def = Buildings.get(b.id)
		if def.keep then
			return false, KEEP
		end
		local sugar, amber = Economy.sellBack(def)
		remove(colony, uid) -- finishes what is due this very moment
		if b.built then
			Permanent.count(colony.data, def.id, -1)
		end
		BuildingService.countKept(colony, def.id)
		colony:give("sugar", sugar)
		colony:give("amber", amber)
		return true, { sugar = sugar, amber = amber }
	end)
	-- The lesson about room comes with a Granary. It was dug already, so what it does is to be seen at once.
	ColonyService.handle("TakeGranary", function(colony)
		local data = colony.data
		if Protection.learning(data) then
			return false, "Finish your first lesson first"
		elseif not Walkthroughs.freeGranary(data) or Economy.placed(data, "granary") > 0 then
			return false, "You already had your free Granary"
		end
		colony:set({ "claims", "granary" }, true)
		BuildingService.addItem(colony, "granary", 1, true)
		colony:set({ "dug", "granary" }, (data.dug.granary or 0) + 1)
		return true
	end)
	ColonyService.handle("SellItem", function(colony, id, count)
		local def = Buildings.byId[id]
		if not def or (colony.data.inventory[id] or 0) < count then
			return false, "Not in your Stash"
		elseif def.keep then
			return false, KEEP
		end
		BuildingService.addItem(colony, id, -count)
		BuildingService.countKept(colony, id)
		local sugar, amber = Economy.sellBack(def)
		colony:give("sugar", sugar * count)
		colony:give("amber", amber * count)
		return true, { sugar = sugar * count, amber = amber * count }
	end)
	handleOwn("PrioritizeDig", function(colony, uid)
		local queue = colony.data.digQueue
		if not table.find(queue, uid) then
			return false, "Already finished"
		end
		withQueue(colony, function()
			local i = table.find(queue, uid)
			if i then
				table.remove(queue, i)
				table.insert(queue, 1, uid)
				colony:touch({ "digQueue" })
			end
		end)
		return true
	end)
	handleOwn("FocusDig", function(colony, uid)
		if not table.find(colony.data.digQueue, uid) then
			return false, "Already finished"
		end
		withQueue(colony, function()
			if table.find(colony.data.digQueue, uid) then
				colony:set({ "digFocus" }, if colony.data.digFocus == uid then nil else uid)
			end
		end)
		return true
	end)
	ColonyService.handle("BuyLand", function(colony, cx, cz)
		local land = colony.data.land
		local price = Grid.chunkPrice(land, colony:stat("land.price"))
		if not Grid.canBuyChunk(land, cx, cz) then
			return false, "Land must touch your mound"
		elseif not colony:spend("sugar", price) then
			return false, "Not enough Sugar"
		end
		Bus.metric:Fire(colony, "spend", price)
		BuildingService.openLand(colony, cx, cz)
		return true
	end)
end
return BuildingService
