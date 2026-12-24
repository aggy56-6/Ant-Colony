--!strict
-- Every change to a supercolony's shared document, as plain functions that edit the document they are given. They run
-- inside DataStore transactions, which may call them several times, so they touch nothing else. A change that has
-- already been made counts as accepted: a retry after an unclear error must not fail or apply twice.
local Types = require(script.Parent.Parent.Types)
local Config = require(script.Parent.Parent.Config.Supercolony)
local Buildings = require(script.Parent.Parent.Config.Buildings)
local Units = require(script.Parent.Parent.Config.Units)
type Doc = Types.Supercolony
type Role = Types.SupercolonyRole
-- `seq` is the last batch number the player has used; older ones were settled before joining
export type Info = { name: string, strength: number, seq: number }

local WEEK = 7 * 86400
local MONDAY = 3 * 86400 -- unix time began on a Thursday
local MAX_LEFT = 100 -- former members remembered

local RANK: { [string]: number } = { member = 1, council = 2, matriarch = 3 }
local GONE = "That supercolony is gone"
local NOT_ALLOWED = "Your role doesn't allow that"

local Logic = {}

---------------------------------------------------------------- reading

function Logic.rank(doc: Doc, uid: string): number
	local member = doc.members[uid]
	return if member then RANK[member.role] or 1 else 0
end

function Logic.count(map: { [string]: any }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

function Logic.week(now: number): number
	return (now + MONDAY) // WEEK
end
function Logic.weekEnds(now: number): number
	return (Logic.week(now) + 1) * WEEK - MONDAY
end

-- Shared XP earned this week
function Logic.xp(doc: Doc, now: number): number
	local week = Logic.week(now)
	if doc.week.id ~= week then
		return 0
	end
	local xp = 0
	for _, quest in Config.quests(week) do
		if (doc.week.progress[quest.id] or 0) >= quest.target then
			xp += quest.xp
		end
	end
	return xp
end

-- nil when the chest can be opened, otherwise why not
function Logic.chestBlocked(doc: Doc, uid: string, opened: number, now: number): string?
	local week = Logic.week(now)
	local member = doc.members[uid]
	if opened >= week then
		return "You opened this week's chest"
	elseif Logic.xp(doc, now) < Config.CHEST_XP then
		return "The chest is still locked"
	elseif not member or member.helped ~= week then
		return "Help with a quest this week first"
	end
	return nil
end

-- What a colony's barracks can field, used as a joining requirement
function Logic.strength(buildings: { [string]: Types.Building }): number
	local total = 0
	for _, b in buildings do
		local def = Buildings.byId[b.id]
		local unit = if def and def.unit and b.built then Units.byId[def.unit] else nil
		if unit then
			local punch = math.max(unit.damage, unit.heal or 0) / unit.cooldown
			total += math.sqrt(unit.hp * punch) * (def.squad or 1)
		end
	end
	return math.floor(total)
end

-- Newest delivery from this player that is part of the document
function Logic.received(doc: Doc, uid: string): number
	local member, gone = doc.members[uid], doc.left[uid]
	return if member then member.seq elseif gone then gone.seq else 0
end

---------------------------------------------------------------- membership

function Logic.found(
	id: string,
	tag: string,
	name: string,
	color: number,
	emblem: string,
	uid: string,
	info: Info,
	now: number
): Doc
	return {
		id = id,
		rev = 0,
		tag = tag,
		name = name,
		color = color,
		emblem = emblem,
		open = true,
		minStrength = 0,
		createdAt = now,
		funds = 0,
		trophies = 0,
		members = {
			[uid] = {
				name = info.name,
				strength = info.strength,
				role = "matriarch",
				joinedAt = now,
				trophies = 0,
				donated = 0,
				seq = info.seq,
				helped = 0,
			} :: Types.SupercolonyMember,
		},
		requests = {},
		left = {},
		research = {},
		week = { id = Logic.week(now), progress = {} },
	}
end

local function add(doc: Doc, uid: string, info: Info, now: number)
	local gone = doc.left[uid]
	doc.requests[uid] = nil
	doc.left[uid] = nil
	doc.members[uid] = {
		name = info.name,
		strength = info.strength,
		role = "member",
		joinedAt = now,
		trophies = 0,
		donated = 0,
		seq = math.max(info.seq, if gone then gone.seq else 0),
		helped = 0,
	}
end

local function remember(doc: Doc, uid: string, now: number, banned: number?)
	local old = doc.left[uid]
	doc.left[uid] = {
		seq = Logic.received(doc, uid),
		at = now,
		banned = banned,
		mate = if doc.members[uid] or (old and old.mate) then true else nil,
	}
	while Logic.count(doc.left) > MAX_LEFT do
		local oldest: string? = nil
		for id, row in doc.left do
			if not oldest or row.at < doc.left[oldest].at then
				oldest = id
			end
		end
		doc.left[oldest :: string] = nil
	end
end

-- `at` is when the player asked. Answers "joined" or "asked".
function Logic.join(
	doc: Doc,
	uid: string,
	info: Info,
	at: number,
	now: number,
	invitedBy: string?
): (boolean, string)
	local gone = doc.left[uid]
	if doc.disbanded then
		return false, GONE
	elseif doc.members[uid] then
		return true, "joined"
	elseif gone and gone.at >= at then
		return false, "That took too long. Please try again" -- given up on in the meantime
	end
	local invited = invitedBy ~= nil and Logic.rank(doc, invitedBy) >= RANK.council
	if not invited and gone and (gone.banned or 0) > now then
		return false, "They sent you away. Ask them for an invitation"
	elseif not invited and info.strength < doc.minStrength then
		return false, "Your swarm isn't strong enough yet"
	elseif Logic.count(doc.members) >= Config.size(doc.trophies) then
		return false, "That supercolony is full"
	elseif doc.open or invited then
		add(doc, uid, info, now)
		return true, "joined"
	elseif not doc.requests[uid] and Logic.count(doc.requests) >= Config.MAX_REQUESTS then
		return false, "They have too many requests to read"
	end
	doc.requests[uid] = { name = info.name, strength = info.strength, seq = info.seq, at = now }
	return true, "asked"
end

-- Heir: the longest-serving council member, or else the longest-serving member.
local function crownHeir(doc: Doc)
	local heir: string? = nil
	for id, member in doc.members do
		local best = if heir then doc.members[heir] else nil
		if
			not best
			or RANK[member.role] > RANK[best.role]
			or (
				member.role == best.role
				and (
					member.joinedAt < best.joinedAt
					or (member.joinedAt == best.joinedAt and id < heir :: string)
				)
			)
		then
			heir = id
		end
	end
	if heir then
		doc.members[heir].role = "matriarch"
	else
		doc.disbanded = true
		doc.requests = {}
	end
end

-- Leaves, takes back a request, or makes sure that a join still under way comes to nothing.
function Logic.leave(doc: Doc, uid: string, now: number): (boolean, string?)
	local member = doc.members[uid]
	local old = doc.left[uid]
	doc.requests[uid] = nil
	remember(doc, uid, now, if old then old.banned else nil)
	doc.members[uid] = nil
	if member and member.role == "matriarch" then
		crownHeir(doc)
	end
	return true
end

function Logic.kick(doc: Doc, by: string, uid: string, now: number): (boolean, string?)
	if Logic.rank(doc, by) < RANK.council then
		return false, NOT_ALLOWED
	elseif not doc.members[uid] then
		return true
	elseif Logic.rank(doc, by) <= Logic.rank(doc, uid) then
		return false, NOT_ALLOWED
	end
	remember(doc, uid, now, now + Config.KICK_BAN)
	doc.members[uid] = nil
	return true
end

function Logic.answer(doc: Doc, by: string, uid: string, accept: boolean, now: number): (boolean, string?)
	local request = doc.requests[uid]
	if Logic.rank(doc, by) < RANK.council then
		return false, NOT_ALLOWED
	elseif not request then
		if accept and not doc.members[uid] then
			return false, "They took the request back"
		end
		return true
	elseif not accept then
		doc.requests[uid] = nil
		return true
	elseif Logic.count(doc.members) >= Config.size(doc.trophies) then
		return false, "Your supercolony is full"
	end
	add(doc, uid, request, now)
	return true
end

-- Naming a new matriarch steps the old one down to the council.
function Logic.setRole(doc: Doc, by: string, uid: string, role: Role): (boolean, string?)
	local member = doc.members[uid]
	if member and uid ~= by and member.role == role then
		return true
	elseif Logic.rank(doc, by) < RANK.matriarch then
		return false, NOT_ALLOWED
	elseif not member or uid == by then
		return false, "Pick another member"
	end
	local council = 0
	for id, other in doc.members do
		if other.role == "council" and id ~= uid then
			council += 1
		end
	end
	if role == "council" and council >= Config.MAX_COUNCIL then
		return false, `The council seats {Config.MAX_COUNCIL}`
	elseif role == "matriarch" then
		doc.members[by].role = if council < Config.MAX_COUNCIL then "council" else "member"
	end
	member.role = role
	return true
end

function Logic.setDoor(doc: Doc, by: string, open: boolean, minStrength: number): (boolean, string?)
	if Logic.rank(doc, by) < RANK.matriarch then
		return false, NOT_ALLOWED
	end
	doc.open = open
	doc.minStrength = minStrength
	return true
end

---------------------------------------------------------------- shared progress

-- `level` is the one being bought, so two clicks, or two leaders at once, buy it only once.
function Logic.buy(doc: Doc, by: string, perkId: string, level: number): (boolean, string?)
	local perk = Config.perkById[perkId]
	local owned = doc.research[perkId] or 0
	if not perk or not perk.costs[level] then
		return false, "Unknown research"
	elseif Logic.rank(doc, by) < RANK.council then
		return false, NOT_ALLOWED
	elseif owned >= level then
		return true
	elseif owned ~= level - 1 then
		return false, "Learn the level before it first"
	elseif doc.funds < perk.costs[level] then
		return false, "Not enough shared Sugar"
	end
	doc.funds -= perk.costs[level]
	doc.research[perkId] = level
	return true
end

-- Adds the batches the document has not seen yet. False when there was nothing to write.
function Logic.deliver(
	doc: Doc,
	uid: string,
	batches: { Types.SupercolonyBatch },
	info: Info,
	now: number
): boolean
	local member = doc.members[uid]
	if not member then
		return false
	end
	local week = Logic.week(now)
	local fresh = false
	for _, batch in batches do
		if batch.seq > member.seq then
			fresh = true
			member.seq = batch.seq
			doc.funds += batch.sugar
			member.donated += batch.sugar
			doc.trophies += batch.trophies
			member.trophies += batch.trophies
			if batch.week == week then
				if doc.week.id ~= week then
					doc.week = { id = week, progress = {} }
				end
				for _, quest in Config.quests(week) do
					local amount = batch.quests[quest.id]
					if amount then
						member.helped = week
						doc.week.progress[quest.id] =
							math.min(quest.target, (doc.week.progress[quest.id] or 0) + amount)
					end
				end
			end
		end
	end
	if fresh then
		member.name = info.name
		member.strength = info.strength
	end
	return fresh
end

---------------------------------------------------------------- winning trophies

type Membership = Types.SupercolonyMembership

-- What was taken from this rival's purse and has not come back yet.
local function taken(mine: Membership, rival: string, now: number): number
	local days = math.max(0, now // 86400 - mine.day)
	return math.max(0, (mine.victims[rival] or 0) - days * Config.VICTIM_REFILL)
end

-- How many trophies a member can still win today, whatever the way.
function Logic.dayLeft(mine: Membership, now: number): number
	return math.max(0, Config.DAY_CAP - (if mine.day == now // 86400 then mine.won else 0))
end

-- From one rival.
function Logic.trophiesLeft(mine: Membership, rival: string, now: number): number
	return math.min(math.max(0, Config.VICTIM_CAP - taken(mine, rival, now)), Logic.dayLeft(mine, now))
end

-- With land and bosses together.
function Logic.extraLeft(mine: Membership, now: number): number
	local extra = if mine.day == now // 86400 then mine.extra else 0
	return math.min(math.max(0, Config.EXTRA_CAP - extra), Logic.dayLeft(mine, now))
end

function Logic.placePaid(mine: Membership, place: string, now: number): boolean
	return mine.day == now // 86400 and mine.places[place] == true
end

-- What capturing a kind of land pays at best.
function Logic.landPay(kind: string): number
	for _, way in Config.ways do
		if way.id == "land" and way.pays then
			return way.pays[kind] or 0
		end
	end
	return 0
end

function Logic.bossPay(unit: string): number
	for _, way in Config.ways do
		if way.id == "bosses" and way.pays then
			return way.pays[unit] or 0
		end
	end
	return 0
end

-- Whether these two were in this group together until lately. Members would otherwise step out to be beaten for trophies.
function Logic.parted(doc: Doc, uid: string, now: number): boolean
	local gone = doc.left[uid]
	return gone ~= nil and gone.mate == true and now - gone.at < Config.PARTED
end

-- The three below add to the member's counts and return how many trophies were won.
local function win(mine: Membership, amount: number, rival: string?, extra: boolean, now: number): number
	local day = now // 86400
	if mine.day ~= day then
		local victims: { [string]: number } = {}
		for id in mine.victims do
			local n = taken(mine, id, now)
			if n > 0 then
				victims[id] = n
			end
		end
		mine.victims, mine.won, mine.extra, mine.places, mine.day = victims, 0, 0, {}, day
	end
	amount = math.min(amount, Logic.dayLeft(mine, now))
	if rival then
		amount = math.min(amount, Logic.trophiesLeft(mine, rival, now))
	end
	if extra then
		amount = math.min(amount, Logic.extraLeft(mine, now))
	end
	if amount <= 0 then
		return 0
	end
	mine.won += amount
	if rival then
		mine.victims[rival] = (mine.victims[rival] or 0) + amount
	end
	if extra then
		mine.extra += amount
	end
	return amount
end

function Logic.winSoldier(mine: Membership, rival: string, now: number): number
	return win(mine, 1, rival, false, now)
end

function Logic.winBoss(mine: Membership, unit: string, now: number): number
	return win(mine, Logic.bossPay(unit), nil, true, now)
end

-- `rival` held the place and lost `fallen` soldiers over it; without one it was the garrison's. Land that nobody fought
-- for was a gift or an oversight, so it pays no more than soldiers fell.
function Logic.winLand(
	mine: Membership,
	place: string,
	kind: string,
	rival: string?,
	fallen: number,
	now: number
): number
	if Logic.placePaid(mine, place, now) then
		return 0
	end
	local pay = Logic.landPay(kind)
	local won = win(mine, if rival then math.min(pay, fallen) else pay, rival, true, now)
	if won > 0 then
		mine.places[place] = true
	end
	return won
end

function Logic.summary(doc: Doc): Types.SupercolonySummary
	return {
		id = doc.id,
		tag = doc.tag,
		name = doc.name,
		color = doc.color,
		emblem = doc.emblem,
		open = doc.open,
		minStrength = doc.minStrength,
		trophies = doc.trophies,
		members = Logic.count(doc.members),
		size = Config.size(doc.trophies),
	}
end
return Logic
