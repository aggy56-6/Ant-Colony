--!strict
-- Supercolonies: groups of players across servers. The shared document (GroupStore) is the truth; this service keeps a
-- copy per group with members here, applies it to them, and carries their donations, trophies and quest progress to it.
--
-- Deliveries: what a member adds goes into a numbered batch in their own profile. A batch is sealed, saved with the
-- profile, and only then added to the document, which remembers the last number it has seen. A crash at any point
-- therefore neither loses a donation nor counts it twice.
-- Founding and joining write down their intent (`op`) and save first, so a crash half way is settled on the next visit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Config = require(Shared.Config.Supercolony)
local Palette = require(Shared.Config.Palette)
local Territories = require(Shared.Config.Territories)
local Protection = require(Shared.Logic.Protection)
local Logic = require(Shared.Logic.Supercolony)
local Patch = require(Shared.Net.Patch)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local GroupStore = require(Server.Data.GroupStore)
local ColonyService = require(script.Parent.ColonyService)
local BuildingService = require(script.Parent.BuildingService)
local SocialService = require(script.Parent.SocialService)
type Colony = ColonyService.Colony
type Doc = Types.Supercolony
type Batch = Types.SupercolonyBatch
type Group = { doc: Doc, nextSync: number, syncing: boolean, stop: () -> () }
type Parcel = { batches: { Batch }, info: Logic.Info }

local BUSY = "Clans can't be reached right now. Try again in a moment"
local WAIT = "One thing at a time"
local NOT_IN = "You are not in a clan"
local TICK = 5
local CLOSE_SECONDS = 27

local SupercolonyService = {}
local groups: { [string]: Group } = {} -- those with members here
local working: { [string]: boolean } = {} -- user id -> founding, joining, leaving or being restored
local cancelling: { [string]: boolean } = {} -- user id -> taking back their own request
local invites: { [string]: { [string]: { by: string, expires: number } } } = {} -- user id -> group id
local waiting: { [string]: { [string]: Parcel } } = {} -- group id -> user id -> not sent yet
local sending: { [string]: boolean } = {}
local perksOf: { [Colony]: string } = {} -- what setSource was last given
local departing = 0 -- colonies between their last save and their last delivery

---------------------------------------------------------------- reading

local function here(colony: Colony): boolean
	return ColonyService.get(colony.player) == colony
end

local function mineOf(colony: Colony): Types.SupercolonyMembership
	return colony.data.supercolony
end

local function members(id: string): { Colony }
	local out: { Colony } = {}
	for _, colony in ColonyService.all() do
		if mineOf(colony).id == id then
			table.insert(out, colony)
		end
	end
	return out
end

local function infoOf(colony: Colony): Logic.Info
	return {
		name = colony.player.DisplayName,
		strength = Logic.strength(colony.data.buildings),
		seq = mineOf(colony).seq,
	}
end

---------------------------------------------------------------- applying the document

local function setPerks(colony: Colony, levels: { [string]: number })
	local key = ""
	for _, perk in Config.perks do
		key ..= `{levels[perk.id] or 0} `
	end
	if perksOf[colony] ~= key then
		perksOf[colony] = key
		colony:setSource("supercolony", Config.modifiers(levels))
	end
end

-- What everybody in the yard sees of it. Name and crest never change.
local function setTag(colony: Colony, doc: Doc?)
	local tag = if doc then doc.tag else nil
	if World.root.plots[colony.slot].tag ~= tag then
		World.set({ "plots", colony.slot, "tag" }, tag)
		World.set(
			{ "plots", colony.slot, "crest" },
			if doc then { name = doc.name, color = doc.color, emblem = doc.emblem } else nil
		)
	end
end

local function dropReceived(colony: Colony, doc: Doc)
	local mine = mineOf(colony)
	local received = Logic.received(doc, colony.id)
	while mine.outbox[1] and mine.outbox[1].seq <= received do
		table.remove(mine.outbox, 1)
	end
	mine.seq = math.max(mine.seq, received)
end

local function show(colony: Colony, doc: Doc)
	local shown = colony.data.derived.supercolony
	if shown and shown.id == doc.id and shown.rev == doc.rev then
		return
	end
	local view = table.clone(doc)
	view.left = {}
	if Logic.rank(doc, colony.id) < 2 then
		view.requests = {}
	end
	colony:set({ "derived", "supercolony" }, view)
end

-- Out of the group, by choice or not. What never reached the shared funds comes back.
local function expel(colony: Colony, doc: Doc?)
	local mine = mineOf(colony)
	if doc then
		dropReceived(colony, doc)
	end
	local refund = 0
	for _, batch in mine.outbox do
		refund += batch.sugar
	end
	local mates = {}
	for _, mate in members(mine.id :: string) do
		if mate ~= colony then
			table.insert(mates, mate)
		end
	end
	mine.id = nil
	mine.outbox = {}
	colony:touch({ "supercolony" })
	colony:give("sugar", refund)
	colony:set({ "derived", "supercolony" }, nil)
	setPerks(colony, {})
	setTag(colony, nil)
	SocialService.endMateship(colony, mates)
	colony:toast("info", if doc then `You are no longer part of {doc.name}` else "Your clan is gone")
end

-- Brings one colony in line with the document.
local function settle(colony: Colony, doc: Doc)
	local mine = mineOf(colony)
	local member = doc.members[colony.id]
	if mine.id == doc.id then
		if not member then
			expel(colony, doc)
			return
		end
		dropReceived(colony, doc)
		colony:touch({ "supercolony" })
		show(colony, doc)
		setTag(colony, doc)
		setPerks(colony, doc.research)
	elseif mine.request == doc.id and mine.id == nil then
		if member then
			mine.id = doc.id
			mine.request = nil
			settle(colony, doc)
			colony:toast("good", `Welcome to {doc.name}!`)
		elseif not doc.requests[colony.id] then
			colony:set({ "supercolony", "request" }, nil)
			if not cancelling[colony.id] then
				colony:toast("info", `{doc.name} turned your request down`)
			end
		end
	end
end

local adopt: (Doc) -> ()
local markParted: () -> ()

local function refresh(id: string)
	local ok, doc = GroupStore.load(id)
	if not ok then
		return
	elseif doc then
		adopt(doc)
	else
		for _, colony in members(id) do
			expel(colony, nil)
		end
		groups[id] = nil
	end
end

local function release(id: string)
	local group = groups[id]
	if group and #members(id) == 0 then
		group.stop()
		groups[id] = nil
	end
end

-- Takes over a copy of the document, or keeps the one here when that is newer, and settles everyone with it.
function adopt(doc: Doc)
	local group = groups[doc.id]
	if group and group.doc.rev > doc.rev then
		doc = group.doc
	elseif group then
		group.doc = doc
	end
	for _, colony in table.clone(ColonyService.all()) do
		settle(colony, doc)
	end
	if not group and #members(doc.id) > 0 then
		groups[doc.id] = {
			doc = doc,
			nextSync = Clock.now() + Config.FLUSH_SECONDS,
			syncing = false,
			stop = GroupStore.watch(doc.id, function(rev)
				local current = groups[doc.id]
				if current and current.doc.rev < rev then
					refresh(doc.id)
				end
			end),
		}
	end
	release(doc.id)
	markParted()
end

---------------------------------------------------------------- transactions

-- Yields. Runs one rule from Logic on the shared document and applies the outcome here and elsewhere.
local function change(id: string, rule: (Doc) -> (boolean, any?)): (boolean, any?)
	local ok: boolean, result: any = false, "That clan is gone"
	local ran, doc = GroupStore.change(id, function(old: Doc?)
		if not old or old.disbanded then
			ok, result = false, "That clan is gone"
			return false
		end
		ok, result = rule(old)
		return ok
	end)
	if not ran then
		return false, BUSY
	elseif doc then
		adopt(doc)
		if ok then
			GroupStore.nudge(id, doc.rev)
		end
		if ok and doc.disbanded then
			task.spawn(function()
				GroupStore.freeTag(doc.tag, id)
				GroupStore.unrank(id)
			end)
		end
	end
	return ok, result
end

-- For handlers that act on the caller's own group.
local function changeMine(colony: Colony, rule: (Doc) -> (boolean, any?)): (boolean, any?)
	local id = mineOf(colony).id
	if not id then
		return false, NOT_IN
	end
	return change(id, rule)
end

---------------------------------------------------------------- deliveries

-- Yields. One transaction per group at a time; whatever arrives meanwhile shares the next one.
local function deliver(id: string, parcels: { [string]: Parcel })
	waiting[id] = waiting[id] or {}
	for uid, parcel in parcels do
		waiting[id][uid] = parcel
	end
	if sending[id] then
		repeat
			task.wait(0.1)
		until not sending[id]
		return
	end
	sending[id] = true
	local ran, problem = pcall(function()
		while waiting[id] do
			local load = waiting[id]
			waiting[id] = nil :: any
			local scored = false
			local _, doc = GroupStore.change(id, function(old: Doc?)
				local any = false
				scored = false
				if old and not old.disbanded then
					local before = old.trophies
					for uid, parcel in load do
						any = Logic.deliver(old, uid, parcel.batches, parcel.info, Clock.now()) or any
					end
					scored = old.trophies > before
				end
				return any
			end)
			if doc then
				adopt(doc)
				if scored then
					GroupStore.rank(id, doc.trophies)
				end
			end
		end
	end)
	sending[id] = nil
	if not ran then
		error(problem, 0)
	end
end

-- The batch new contributions go into. nil until the group's document is known.
local function batchOf(colony: Colony): Batch?
	local mine = mineOf(colony)
	if not mine.id or not groups[mine.id] then
		return nil
	end
	local week = Logic.week(Clock.now())
	local batch = mine.outbox[#mine.outbox]
	if batch and not batch.sealed and batch.week == week then
		return batch
	end
	mine.seq += 1
	local fresh: Batch = { seq = mine.seq, sealed = false, sugar = 0, trophies = 0, week = week, quests = {} }
	table.insert(mine.outbox, fresh)
	return fresh
end

-- Yields. Saves the outbox with the profile; the parcel is safe to deliver. nil when the save failed.
local function pack(colony: Colony): Parcel?
	local mine = mineOf(colony)
	local count = #mine.outbox
	if not mine.outbox[1].sealed then -- while a sealed batch is stuck, keep filling the open one
		for _, batch in mine.outbox do
			batch.sealed = true
		end
	end
	local batches: { Batch } = {}
	for i = 1, count do
		if mine.outbox[i].sealed then
			table.insert(batches, Patch.clone(mine.outbox[i]))
		end
	end
	return if ColonyService.save(colony) then { batches = batches, info = infoOf(colony) } else nil
end

-- Yields. Sends what the members here have gathered, or just looks for news.
local function sync(id: string)
	local group = groups[id]
	if not group then
		return
	elseif group.syncing then
		repeat
			task.wait(0.1)
		until not group.syncing
		return
	end
	group.syncing = true
	group.nextSync = Clock.now() + Config.FLUSH_SECONDS
	local parcels: { [string]: Parcel } = {}
	local open = 0
	for _, colony in members(id) do
		if #mineOf(colony).outbox > 0 then
			open += 1
			task.spawn(function()
				local ok, parcel = pcall(pack, colony)
				if ok and parcel then
					parcels[colony.id] = parcel
				end
				open -= 1
			end)
		end
	end
	while open > 0 do
		task.wait(0.1)
	end
	local ran, problem = pcall(function()
		if next(parcels) then
			deliver(id, parcels)
		else
			refresh(id)
		end
	end)
	group.syncing = false
	if not ran then
		error(problem, 0)
	end
end

---------------------------------------------------------------- founding, joining, leaving

-- One membership change per player at a time, also across a quick rejoin.
local function exclusive(colony: Colony, fn: () -> (boolean, any?)): (boolean, any?)
	local uid = colony.id
	if working[uid] then
		return false, WAIT
	end
	working[uid] = true
	local ran, ok, result = pcall(fn)
	working[uid] = nil
	if not ran then
		error(ok, 0)
	end
	return ok, result
end

-- Yields. Finds out how an unfinished founding or joining ended, and makes sure it can't still succeed if it did not.
-- False when the store didn't answer; the intent stays for the next try.
local function resolve(colony: Colony): boolean
	local mine = mineOf(colony)
	local op = mine.op
	if not op then
		return true
	end
	local ran, doc = GroupStore.change(op.id, function(old: Doc?)
		if not old then
			-- A tombstone: the founding transaction, if it is still on its way, will find it and give up.
			local grave = Logic.found(
				op.id,
				op.tag or "",
				"",
				1,
				"leaf",
				colony.id,
				{ name = "", strength = 0, seq = 0 },
				op.at
			)
			grave.members = {}
			grave.disbanded = true
			return true, grave
		elseif old.disbanded or old.members[colony.id] or old.requests[colony.id] then
			return false
		end
		Logic.leave(old, colony.id, Clock.now())
		return true
	end)
	if not ran then
		return false
	end
	local group = doc :: Doc
	local member = not group.disbanded and group.members[colony.id] ~= nil
	if op.kind == "found" and not member then
		GroupStore.freeTag(op.tag :: string, op.id)
	end
	if not here(colony) then
		return false -- the profile was saved with the intent still in it
	end
	mine.op = nil
	if member then
		mine.id = op.id
		mine.request = nil
	elseif op.kind == "found" then
		colony:give("amber", op.amber or 0)
	elseif group.requests[colony.id] and not group.disbanded then
		mine.request = op.id
	end
	colony:touch({ "supercolony" })
	adopt(group)
	return true
end

-- Yields. After joining the server, and again whenever an answer was missing.
local function restore(colony: Colony)
	while working[colony.id] do
		task.wait(0.25)
	end
	if not here(colony) then
		return
	end
	exclusive(colony, function()
		local mine = mineOf(colony)
		if not resolve(colony) or not here(colony) then
			return false
		end
		if mine.id and #mine.outbox > 0 and not groups[mine.id] then
			-- They came out of a save, so they are safe to deliver.
			for _, batch in mine.outbox do
				batch.sealed = true
			end
			deliver(mine.id, { [colony.id] = { batches = Patch.clone(mine.outbox), info = infoOf(colony) } })
		elseif mine.id or mine.request then
			refresh(mine.id or mine.request :: string)
		end
		markParted() -- also for someone without a group, who may have left one
		return true
	end)
end

local function free(colony: Colony): (boolean, string?)
	local mine = mineOf(colony)
	if mine.id then
		return false, "Leave your clan first"
	elseif mine.request then
		return false, "Take back your request first"
	elseif mine.op then
		return false, "Still waiting for the last answer"
	end
	return true
end

local function found(
	colony: Colony,
	name: string,
	tag: string,
	color: number,
	emblem: string
): (boolean, any?)
	local ok, problem = free(colony)
	name = name:match("^%s*(.-)%s*$") :: string
	tag = tag:upper()
	local length = utf8.len(name) or 0
	if not ok then
		return false, problem
	elseif not BuildingService.hasBuilt(colony, Config.HILL) then
		return false, "Build a Council Hill first"
	elseif length < Config.NAME_MIN or length > Config.NAME_MAX or name:find("%c") then
		return false, `Use {Config.NAME_MIN} to {Config.NAME_MAX} letters for the name`
	elseif not tag:match("^%u%u%u?%u?$") then
		return false, "The tag is 2 to 4 letters, A to Z"
	elseif not Palette.colony[color] or not table.find(Palette.emblems, emblem) then
		return false, "Unknown colour or emblem"
	elseif colony.data.amber < Config.PRICE then
		return false, "Not enough Amber"
	elseif not SocialService.filter(colony, name) then
		return false, "That name isn't allowed"
	elseif not SocialService.filter(colony, tag) then
		return false, "That tag isn't allowed"
	end
	local looked, holder = GroupStore.findTag(tag)
	if not looked then
		return false, BUSY
	elseif holder then
		return false, `[{tag}] is taken`
	elseif not here(colony) or not colony:spend("amber", Config.PRICE) then
		return false, "Not enough Amber"
	end
	local now = Clock.now()
	local id = `{colony.id}-{math.floor(now)}`
	local mine = mineOf(colony)
	mine.op = { kind = "found", id = id, at = now, tag = tag, amber = Config.PRICE }
	colony:touch({ "supercolony" })
	local function undo(reason: string): (boolean, string)
		resolve(colony)
		return false, reason
	end
	if not ColonyService.save(colony) then
		return undo(BUSY)
	end
	local claimed, answered = GroupStore.claimTag(tag, id)
	if not claimed then
		return undo(if answered then `[{tag}] is taken` else BUSY)
	end
	local created = false
	GroupStore.change(id, function(old: Doc?)
		created = old == nil or not old.disbanded
		if old then
			return false
		end
		return true, Logic.found(id, tag, name, color, emblem, colony.id, infoOf(colony), now)
	end)
	resolve(colony)
	if not created or mine.id ~= id then
		return false, BUSY
	end
	task.spawn(GroupStore.rank, id, 0)
	return true, id
end

local function join(colony: Colony, id: string): (boolean, any?)
	local ok, problem = free(colony)
	if not ok then
		return false, problem
	end
	local invite = invites[colony.id] and invites[colony.id][id]
	local by = if invite and invite.expires > Clock.now() then invite.by else nil
	local mine = mineOf(colony)
	-- Asked without writing anything, so a wrong id or a closed door costs no save.
	local answered, doc = GroupStore.load(id)
	if not answered then
		return false, BUSY
	elseif not doc then
		return false, "That clan is gone"
	end
	local now = Clock.now()
	local allowed, reason = Logic.join(doc, colony.id, infoOf(colony), now, now, by)
	if not allowed then
		return false, reason
	elseif not here(colony) then
		return false
	end
	mine.op = { kind = "join", id = id, at = now }
	colony:touch({ "supercolony" })
	if not ColonyService.save(colony) then
		if here(colony) then
			colony:set({ "supercolony", "op" }, nil) -- nothing was asked yet
		end
		return false, BUSY
	end
	local joined, result = change(id, function(current)
		return Logic.join(current, colony.id, infoOf(colony), now, Clock.now(), by)
	end)
	if not joined and result ~= BUSY then
		if here(colony) then
			colony:set({ "supercolony", "op" }, nil)
		end
		return false, result
	end
	resolve(colony)
	if mine.id ~= id and mine.request ~= id then
		return false, BUSY
	end
	if invites[colony.id] then
		invites[colony.id][id] = nil
	end
	return true, if mine.id then "joined" else "asked"
end

local function leave(colony: Colony): (boolean, any?)
	return changeMine(colony, function(doc)
		return Logic.leave(doc, colony.id, Clock.now())
	end)
end

-- Yields. Takes somebody whose save is thrown away off the group's list.
function SupercolonyService.drop(group: string, uid: string)
	change(group, function(doc)
		return Logic.leave(doc, uid, Clock.now())
	end)
end

local function cancelRequest(colony: Colony): (boolean, any?)
	local id = mineOf(colony).request
	if not id then
		return false, "You have no open request"
	end
	cancelling[colony.id] = true
	local ok, result = change(id, function(doc)
		return Logic.leave(doc, colony.id, Clock.now())
	end)
	cancelling[colony.id] = nil
	if result == BUSY or not here(colony) then
		return false, result
	end
	if mineOf(colony).request then -- the group is gone
		colony:set({ "supercolony", "request" }, nil)
	end
	return ok, result
end

local function invite(colony: Colony, targetId: string): (boolean, any?)
	local id = mineOf(colony).id
	local group = if id then groups[id] else nil
	local target = ColonyService.byId(targetId)
	if not group then
		return false, NOT_IN
	elseif Logic.rank(group.doc, colony.id) < 2 then
		return false, "Your role doesn't allow that"
	elseif not target or target == colony then
		return false, "They are not in this yard"
	elseif mineOf(target).id then
		return false, "They already belong to a clan"
	end
	local doc = group.doc
	local theirs = invites[targetId] or {}
	invites[targetId] = theirs
	if theirs[doc.id] and theirs[doc.id].expires > Clock.now() then
		return false, "Already invited"
	end
	theirs[doc.id] = { by = colony.id, expires = Clock.now() + Config.INVITE_TTL }
	target:effect(
		"supercolonyInvite",
		{ id = doc.id, name = doc.name, tag = doc.tag, from = colony.data.identity.name }
	)
	target:toast("info", `{colony.data.identity.name} invites you to [{doc.tag}] {doc.name}`)
	return true
end

---------------------------------------------------------------- contributions

local function donate(colony: Colony, amount: number): (boolean, any?)
	local batch = batchOf(colony)
	if not batch then
		return false, if mineOf(colony).id then BUSY else NOT_IN
	elseif not colony:spend("sugar", amount) then
		return false, "Not enough Sugar"
	end
	batch.sugar += amount
	colony:touch({ "supercolony", "outbox" })
	Bus.metric:Fire(colony, "donate", amount)
	return true
end

local function buyPerk(colony: Colony, perkId: string, level: number): (boolean, any?)
	local id = mineOf(colony).id
	local group = if id then groups[id] else nil
	local perk = Config.perkById[perkId]
	if not id or not group then
		return false, NOT_IN
	elseif not perk or not perk.costs[level] then
		return false, "Unknown research"
	end
	if group.doc.funds < perk.costs[level] and Logic.rank(group.doc, colony.id) >= 2 then
		local onTheWay = 0
		for _, member in members(id) do
			for _, batch in mineOf(member).outbox do
				onTheWay += batch.sugar
			end
		end
		if onTheWay > 0 then
			sync(id)
		end
	end
	return changeMine(colony, function(doc)
		return Logic.buy(doc, colony.id, perkId, level)
	end)
end

local function openChest(colony: Colony): (boolean, any?)
	local mine = mineOf(colony)
	local group = if mine.id then groups[mine.id] else nil
	if not group then
		return false, NOT_IN
	end
	local now = Clock.now()
	local problem = Logic.chestBlocked(group.doc, colony.id, mine.chestWeek, now)
	if problem then
		return false, problem
	end
	-- Remembered by the player, not the group: both sides are in one save, and moving to another group won't open more.
	colony:set({ "supercolony", "chestWeek" }, Logic.week(now))
	colony:give("amber", Config.CHEST_AMBER)
	return true, { amber = Config.CHEST_AMBER }
end

local function countMetric(colony: Colony, metric: string, amount: number)
	local id = mineOf(colony).id
	local group = if id then groups[id] else nil
	if not group or not here(colony) then
		return
	end
	local week = Logic.week(Clock.now())
	local progress = if group.doc.week.id == week then group.doc.week.progress else {}
	for _, quest in Config.quests(week) do
		if quest.metric == metric and (progress[quest.id] or 0) < quest.target then
			local batch = batchOf(colony) :: Batch
			batch.quests[quest.id] = (batch.quests[quest.id] or 0) + amount
			colony:touch({ "supercolony", "outbox" })
		end
	end
end

-- Whether one of the two left the other's group lately.
local function parted(a: Colony, b: Colony): boolean
	local now = Clock.now()
	local ours, theirs = groups[mineOf(a).id or ""], groups[mineOf(b).id or ""]
	return (ours ~= nil and Logic.parted(ours.doc, b.id, now))
		or (theirs ~= nil and Logic.parted(theirs.doc, a.id, now))
end

-- Tells everyone here who is worth nothing to them for that reason; only the server knows former members.
function markParted()
	for _, colony in ColonyService.all() do
		local out: { [string]: boolean } = {}
		local same = true
		local old = colony.data.derived.parted
		for _, other in ColonyService.all() do
			if other ~= colony and parted(colony, other) then
				out[other.id] = true
				same = same and old[other.id] == true
			end
		end
		if not same or Logic.count(out) ~= Logic.count(old) then
			colony:derive("parted", out)
		end
	end
end

local function award(colony: Colony, win: (Types.SupercolonyMembership, number) -> number)
	local batch = batchOf(colony)
	if batch and not Protection.on(colony.data) then
		local won = win(mineOf(colony), Clock.now())
		if won > 0 then
			batch.trophies += won
			colony:touch({ "supercolony" })
		end
	end
end

local function scoreKill(killer: Colony, ownerId: string)
	local victim = ColonyService.byId(ownerId)
	if not victim or killer == victim or Protection.on(victim.data) then
		return
	end
	local theirs = mineOf(victim).id
	if theirs and theirs ~= mineOf(killer).id and not parted(killer, victim) then
		award(killer, function(mine, now)
			return Logic.winSoldier(mine, victim.id, now)
		end)
	end
end

-- Land from a garrison or a wild colony pays in full. From a player it comes out of the same purse as their soldiers.
local function scoreLand(colony: Colony, place: string, from: string?, fallen: number)
	local rival = if from then ColonyService.byId(from) else nil
	if rival then
		local group = mineOf(rival).id
		if
			(group and group == mineOf(colony).id)
			or Protection.on(rival.data)
			or World.areAllies(colony.id, rival.id)
			or parted(colony, rival)
		then
			return
		end
	end
	award(colony, function(mine, now)
		local kind = Territories.byId[place].kind
		return Logic.winLand(mine, place, kind, if rival then rival.id else nil, fallen, now)
	end)
end

-- Beaten soldiers and captures count for the weekly quests only as far as they can't be repeated for ever.
local REPEATABLE = { kill = true, capture = true }

local function onFeat(colony: Colony, metric: string, amount: number, arg: string?)
	if REPEATABLE[metric] then
		countMetric(colony, metric, amount)
	elseif metric == "boss" and arg then
		award(colony, function(mine, now)
			return Logic.winBoss(mine, arg, now)
		end)
	end
end

---------------------------------------------------------------- browsing

local ranking = { at = -math.huge, busy = false, rows = {} :: { Types.SupercolonySummary } }

-- Yields. The global top, at most a few minutes old.
local function best(): { Types.SupercolonySummary }
	if ranking.busy or Clock.now() - ranking.at < Config.RANKING_SECONDS or not GroupStore.idle() then
		return ranking.rows
	end
	ranking.busy = true
	local ok, ids = GroupStore.top(Config.RANKING_ROWS)
	if ok then
		local rows: { Types.SupercolonySummary } = {}
		local open = #ids
		for _, id in ids do
			task.spawn(function()
				local loaded, answered, doc = pcall(GroupStore.load, id)
				if loaded and answered and doc and not doc.disbanded then
					table.insert(rows, Logic.summary(doc))
				elseif loaded and answered then
					GroupStore.unrank(id) -- its last server went down before doing so
				end
				open -= 1
			end)
		end
		while open > 0 do
			task.wait(0.1)
		end
		table.sort(rows, function(a, b)
			return if a.trophies == b.trophies then a.id < b.id else a.trophies > b.trophies
		end)
		ranking.rows = rows
		ranking.at = Clock.now()
	end
	ranking.busy = false
	return ranking.rows
end

local function browse(_: Colony, tag: string?): (boolean, any?)
	if tag then
		if not GroupStore.idle() then
			return false, BUSY
		end
		local ok, doc = GroupStore.findTag(tag:upper())
		if not ok then
			return false, BUSY
		end
		return true, { found = if doc then { Logic.summary(doc) } else {} }
	end
	local top = best()
	local yard: { Types.SupercolonySummary } = {}
	for _, group in groups do
		table.insert(yard, Logic.summary(group.doc))
	end
	return true, { yard = yard, top = top }
end

----------------------------------------------------------------

function SupercolonyService.Init()
	Bus.joined:Connect(restore)
	Bus.leaving:Connect(function(colony: Colony)
		departing += 1
		for _, batch in mineOf(colony).outbox do
			batch.sealed = true
		end
		invites[colony.id] = nil
		perksOf[colony] = nil
	end)
	Bus.left:Connect(function(colony: Colony, saved: boolean)
		local mine = mineOf(colony)
		if mine.id then
			-- Without a durable save the donation never happened: the player still has the Sugar.
			if saved and #mine.outbox > 0 then
				pcall(deliver, mine.id, { [colony.id] = { batches = mine.outbox, info = infoOf(colony) } })
			end
			release(mine.id)
		end
		departing -= 1
	end)
	Bus.metric:Connect(function(colony: Colony, metric: string, amount: number)
		if not REPEATABLE[metric] then
			countMetric(colony, metric, amount)
		end
	end)
	Bus.unitKilled:Connect(scoreKill)
	Bus.conquered:Connect(scoreLand)
	Bus.feat:Connect(onFeat)
end

function SupercolonyService.Start()
	local handle = ColonyService.handle
	handle("FoundSupercolony", function(colony, name, tag, color, emblem)
		return exclusive(colony, function()
			return found(colony, name, tag, color, emblem)
		end)
	end)
	handle("JoinSupercolony", function(colony, id)
		return exclusive(colony, function()
			return join(colony, id)
		end)
	end)
	handle("LeaveSupercolony", function(colony)
		return exclusive(colony, function()
			return leave(colony)
		end)
	end)
	handle("CancelSupercolonyRequest", function(colony)
		return exclusive(colony, function()
			return cancelRequest(colony)
		end)
	end)
	handle("BrowseSupercolonies", browse)
	handle("InviteToSupercolony", invite)
	handle("AnswerSupercolonyRequest", function(colony, uid, accept)
		return changeMine(colony, function(doc)
			return Logic.answer(doc, colony.id, uid, accept, Clock.now())
		end)
	end)
	handle("KickFromSupercolony", function(colony, uid)
		return changeMine(colony, function(doc)
			return Logic.kick(doc, colony.id, uid, Clock.now())
		end)
	end)
	handle("SetSupercolonyRole", function(colony, uid, role)
		return changeMine(colony, function(doc)
			return Logic.setRole(doc, colony.id, uid, role)
		end)
	end)
	handle("SetSupercolonyDoor", function(colony, open, minStrength)
		return changeMine(colony, function(doc)
			return Logic.setDoor(doc, colony.id, open, minStrength)
		end)
	end)
	handle("DonateToSupercolony", donate)
	handle("BuySupercolonyPerk", buyPerk)
	handle("OpenSupercolonyChest", openChest)

	task.spawn(function()
		local lastRetry = Clock.now()
		while true do
			task.wait(TICK)
			local now = Clock.now()
			for id, group in table.clone(groups) do
				if now >= group.nextSync and GroupStore.idle() then
					task.spawn(sync, id)
				end
			end
			-- Unanswered requests, and memberships whose document has not been seen yet
			if now - lastRetry >= Config.FLUSH_SECONDS and GroupStore.idle() then
				lastRetry = now
				for _, colony in table.clone(ColonyService.all()) do
					local mine = mineOf(colony)
					if mine.op or mine.request or (mine.id and not groups[mine.id]) then
						task.spawn(restore, colony)
					end
				end
			end
		end
	end)

	-- ColonyService saves everyone; this waits until what they left behind is delivered too. Whatever does not make it
	-- in time is still in their saved profile and goes out on their next visit.
	game:BindToClose(function()
		local deadline = os.clock() + CLOSE_SECONDS
		GroupStore.deadline = deadline
		repeat
			task.wait(0.1)
		until (departing == 0 and next(ColonyService.all()) == nil and next(sending) == nil)
			or os.clock() > deadline
	end)
end
return SupercolonyService
