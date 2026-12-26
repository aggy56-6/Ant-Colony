--!strict
-- The permanent stash: which copies of a building stay through every prestige. And of all copies, how many were dug
-- before and so stand at once when they are placed again. Read by both sides.
--
-- `data.kept` and Prestige.always say how many copies of an id are permanent, `stays` on a placed building that it is one
-- of them, and `data.dug` how many copies, permanent or not, were ever finished. Of those in the Stash the finished ones
-- are placed first, as permanent ones while there are any; sold or used up are the unfinished and the ordinary first.
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Rarity = require(Shared.Config.Rarity)
local Prestige = require(Shared.Logic.Prestige)

local Permanent = {}

Permanent.NOTHING = "none" -- what `Prestige` is sent by a player who wants to keep nothing

export type Copies = {
	count: number, -- permanent copies, wherever they are
	stashed: number,
	placed: number, -- being dug included
	ready: number, -- of all copies in the Stash, ordinary ones too: stand at once
}
export type Choice = {
	id: string,
	count: number, -- ordinary copies
	dug: boolean, -- one was finished before, so it will be placed at once from then on
}

function Permanent.is(b: Types.Building): boolean
	local def = Buildings.byId[b.id]
	return def ~= nil and (b.stays == true or Prestige.always(def))
end

function Permanent.copies(data: Types.Profile, id: string): Copies
	local waiting = data.inventory[id] or 0
	local owned, placed, finished = waiting, 0, 0
	for _, b in data.buildings do
		if b.id == id then
			owned += 1
			placed += if Permanent.is(b) then 1 else 0
			finished += if b.built then 1 else 0
		end
	end
	local def = Buildings.byId[id]
	local count = if not def
		then 0
		elseif Prestige.always(def) then owned
		else math.min(owned, data.kept[id] or 0)
	return {
		count = count,
		stashed = math.clamp(count - placed, 0, waiting),
		placed = placed,
		ready = math.clamp((data.dug[id] or 0) - finished, 0, waiting),
	}
end

-- Never more finished copies than there are: those that stand, and all in the Stash.
local function setDug(data: Types.Profile, id: string, count: number)
	local most: number = data.inventory[id] or 0
	for _, b in data.buildings do
		most += if b.id == id and b.built then 1 else 0
	end
	local dug = math.min(count, most)
	data.dug[id] = (if dug > 0 then dug else nil) :: any
end

-- Whether giving up `count` copies costs a permanent one. Ordinary ones always go first.
function Permanent.loses(data: Types.Profile, id: string, count: number): boolean
	local owned = data.inventory[id] or 0
	for _, b in data.buildings do
		owned += if b.id == id then 1 else 0
	end
	return owned - count < Permanent.copies(data, id).count
end

---------------------------------------------------------------- the pick at a prestige

-- Everything that could be made permanent, the most valuable first.
function Permanent.choices(data: Types.Profile): { Choice }
	local byId: { [string]: Choice } = {}
	local out: { Choice } = {}
	local function add(id: string, count: number)
		local def = Buildings.byId[id]
		if not def or count < 1 or Prestige.always(def) then
			return
		end
		local choice: Choice = byId[id] or { id = id, count = 0, dug = data.everBuilt[id] == true }
		if not byId[id] then
			byId[id] = choice
			table.insert(out, choice)
		end
		choice.count += count
	end
	for id, count in data.inventory do
		if Buildings.byId[id] then
			add(id, count - Permanent.copies(data, id).stashed)
		end
	end
	for _, b in data.buildings do
		if not Permanent.is(b) then
			add(b.id, 1)
		end
	end
	table.sort(out, function(a, b)
		local x, y = Buildings.byId[a.id], Buildings.byId[b.id]
		local rx, ry = table.find(Rarity.order, x.rarity) or 0, table.find(Rarity.order, y.rarity) or 0
		if rx ~= ry then
			return rx > ry
		elseif x.cost ~= y.cost then
			return x.cost > y.cost
		end
		return x.id < y.id
	end)
	return out
end

---------------------------------------------------------------- bookkeeping, server only

-- Brings the numbers of one id in line after copies were sold or used up. Returns the uids whose mark changed.
function Permanent.settle(data: Types.Profile, id: string): { string }
	local changed: { string } = {}
	local def = Buildings.byId[id]
	if not def then
		return changed
	end
	local copies = Permanent.copies(data, id)
	if not Prestige.always(def) then
		data.kept[id] = (if copies.count > 0 then copies.count else nil) :: any
		local uids: { string } = {}
		for uid, b in data.buildings do
			if b.id == id then
				table.insert(uids, uid)
			end
		end
		-- the finished ones are worth more to the player, then the oldest
		table.sort(uids, function(a, b)
			local x, y = data.buildings[a], data.buildings[b]
			if x.built ~= y.built then
				return x.built
			end
			return (tonumber(a) or 0) < (tonumber(b) or 0)
		end)
		local marked: number = copies.placed
		for i = #uids, 1, -1 do
			local b = data.buildings[uids[i]]
			if marked > copies.count and b.stays then
				b.stays = nil
				marked -= 1
				table.insert(changed, uids[i])
			end
		end
		for _, uid in uids do
			local b = data.buildings[uid]
			if marked < copies.count - (data.inventory[id] or 0) and not b.stays then
				b.stays = true
				marked += 1
				table.insert(changed, uid)
			end
		end
	end
	setDug(data, id, data.dug[id] or 0)
	return changed
end

-- After one more copy was finished (1), or one that stood finished was given up (-1).
function Permanent.count(data: Types.Profile, id: string, by: number)
	setDug(data, id, (data.dug[id] or 0) + by)
end

-- For saves in which `dug` counted permanent copies only: ordinary ones that stand finished have been dug too.
function Permanent.countOrdinary(saved: Types.Profile)
	for _, b in saved.buildings do
		if b.built and Buildings.byId[b.id] and not Permanent.is(b) then
			Permanent.count(saved, b.id, 1)
		end
	end
end

-- For saves from before `dug`: what stands finished has been dug.
function Permanent.fromOldSave(saved: Types.Profile)
	saved.dug, saved.everBuilt = {}, {}
	local built: { [string]: number } = {}
	for _, b in saved.buildings do
		if b.built and Buildings.byId[b.id] then
			built[b.id] = (built[b.id] or 0) + 1
		end
	end
	for id, count in built do
		saved.everBuilt[id] = true
		local free: number = Permanent.copies(saved, id).count
		for _, b in saved.buildings do
			if b.id == id and b.built and free > 0 and not Prestige.always(Buildings.byId[id]) then
				b.stays = true
				free -= 1
			end
		end
		saved.dug[id] = count
		Permanent.settle(saved, id)
	end
end

return Permanent
