--!strict
-- Who and what in this yard is worth trophies to the player's supercolony, and the notices about trophies just won. The server
-- counts them (SupercolonyService); this only reads the player's own state and the plots.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local UI = script.Parent
local Bridge = require(UI.Parent.Bridge)
local State = require(UI.Parent.State)
local Config = require(Shared.Config.Supercolony)
local Territories = require(Shared.Config.Territories)
local Logic = require(Shared.Logic.Supercolony)
local Types = require(Shared.Types)
local Clock = require(Shared.Util.Clock)

local GATHER = 2 -- seconds a first trophy waits for more
local GAP = 20 -- between two notices

export type Rival = {
	id: string,
	home: string, -- their mound on the war map
	name: string,
	tag: string,
	color: number,
	emblem: string,
	left: number, -- trophies still to be had from them today
	ally: boolean, -- allies never fight, whatever supercolony they are in
	away: boolean, -- they have no soldiers right now
}

local Hunt = {}

local function uid(): string
	return tostring((Players.LocalPlayer :: Player).UserId)
end

-- Players of other supercolonies in this yard, the most promising first. Empty without a supercolony.
function Hunt.rivals(): { Rival }
	local out: { Rival } = {}
	local doc: Types.Supercolony? = State.me.derived.supercolony
	if not doc then
		return out
	end
	local me, now = uid(), Clock.now()
	local allies = State.world.allies[me] or {} :: { [string]: boolean }
	for slot, plot in State.world.plots do
		local owner, tag = plot.owner, plot.tag
		if owner and owner ~= me and tag and tag ~= doc.tag and not plot.wild then
			local row = State.world.leaders[owner]
			local crest = plot.crest or { name = "", color = plot.color or 1, emblem = plot.emblem or "leaf" }
			table.insert(out, {
				id = owner,
				home = "home_" .. slot,
				name = plot.ownerName or "A rival",
				tag = tag,
				color = crest.color,
				emblem = crest.emblem,
				left = Logic.trophiesLeft(State.me.supercolony, owner, now),
				ally = allies[owner] == true,
				away = row ~= nil and row.soldiers == 0,
			})
		end
	end
	table.sort(out, function(a, b)
		if a.ally ~= b.ally then
			return b.ally
		elseif a.away ~= b.away then
			return b.away
		elseif a.left ~= b.left then
			return a.left > b.left
		end
		return a.id < b.id
	end)
	return out
end

-- Trophies still to be had from each rival who can be fought, by user id.
function Hunt.worth(): { [string]: number }
	local out = {}
	for _, rival in Hunt.rivals() do
		if not rival.ally and rival.left > 0 then
			out[rival.id] = rival.left
		end
	end
	return out
end

-- What capturing this place would bring, 0 for land that pays nothing right now.
function Hunt.land(id: string): number
	local def = Territories.byId[id]
	local group: Types.Supercolony? = State.me.derived.supercolony
	if not def or not group or State.me.hourly.captured[id] then
		return 0
	end
	local me = uid()
	local allies = State.world.allies[me] or {} :: { [string]: boolean }
	local holder = State.world.territories[id].owner
	local resident = if def.kind == "Home" then State.world.plots[tostring(def.homeSlot)].owner else nil
	if def.kind == "Home" and not resident then
		return 0
	end
	-- What a friend lost a moment ago pays nothing either; only the server knows that.
	for _, plot in State.world.plots do
		local owner = plot.owner
		if
			owner
			and (owner == holder or owner == resident)
			and (owner == me or allies[owner] or plot.tag == group.tag)
		then
			return 0
		end
	end
	local pay = 0
	for _, way in Config.ways do
		if way.metric == "capture" and way.pays then
			pay = way.pays[def.kind] or 0
		end
	end
	return math.min(pay, Logic.extraLeft(State.me.supercolony, Clock.now()))
end

-- Says what was won, a handful at a time: a battle wins several a second.
function Hunt.watch()
	local day, seen, extra = -1, {} :: { [string]: number }, 0
	local won, emptied = 0, {} :: { string }
	local waiting, lastAt = false, -math.huge
	local function tell()
		waiting, lastAt = false, os.clock()
		local doc: Types.Supercolony? = State.me.derived.supercolony
		local n, names = won, emptied
		won, emptied = 0, {}
		if not doc or State.me.settings.notifications == false then
			return
		end
		Bridge.sound:Fire("reward", 1.2)
		Bridge.toast:Fire("trophy", `+{n} {if n == 1 then "trophy" else "trophies"} for [{doc.tag}]!`)
		for _, name in names do
			Bridge.toast:Fire("info", `That's all from {name} today`)
		end
	end
	local function count(mine: Types.SupercolonyMembership, quiet: boolean)
		if mine.day ~= day then
			day, seen, extra = mine.day, {}, 0
		end
		local function add(n: number, source: string?)
			won += n
			if source then
				table.insert(emptied, source)
			end
			if not waiting then
				waiting = true
				task.delay(math.max(GATHER, lastAt + GAP - os.clock()), tell)
			end
		end
		local before = extra
		extra = mine.extra
		if not quiet and extra > before then
			add(extra - before, if extra >= Config.EXTRA_CAP then "land and bosses" else nil)
		end
		for id, taken in mine.victims do
			local had = seen[id] or 0
			seen[id] = taken
			if quiet or taken <= had then
				continue
			end
			local name: string? = nil
			if taken >= Config.VICTIM_CAP then
				name = "that rival"
				for _, plot in State.world.plots do
					if plot.owner == id then
						name = plot.ownerName
					end
				end
			end
			add(taken - had, name)
		end
	end
	count(State.me.supercolony, true) -- what was won before joining this yard is no news
	State.observe("me.supercolony", function(mine: Types.SupercolonyMembership)
		count(mine, false)
	end)
end
return Hunt
