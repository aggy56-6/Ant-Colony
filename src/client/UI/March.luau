--!strict
-- Orders to attack from anywhere but the server: the question that comes before giving up one's own protection, and what
-- somebody can do about the place they are standing at (Controllers/AttackController shows it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Buildings = require(Shared.Config.Buildings)
local Territories = require(Shared.Config.Territories)
local Units = require(Shared.Config.Units)
local Lineup = require(Shared.Logic.Lineup)
local Protection = require(Shared.Logic.Protection)
local Types = require(Shared.Types)
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Actions = require(script.Parent.Actions)
local Facts = require(script.Parent.Facts)
local Ui = require(script.Parent.Ui)

local March = {}

local function localId(): string
	return tostring((Players.LocalPlayer :: Player).UserId)
end

-- Marches on, but asks first when that is an attack which ends the player's own protection. `march` gets true if so.
function March.on(targets: { string }, march: (boolean?) -> ())
	local safe = State.me.derived.protectedUntil
	for _, id in targets do
		local land = State.world.territories[id]
		-- a place kept for another new player is refused either way
		if safe and land and not land.protectedUntil and Protection.isAttack(State.world, localId(), id) then
			Bridge.ask:Fire({
				title = "End your protection?",
				icon = "shield",
				text = "This attacks another player, so your protection ends for good. Then everyone can attack you too.",
				yes = "Attack!",
				tone = "berry",
				onYes = function()
					march(true)
				end,
			})
			return
		end
	end
	march()
end

---------------------------------------------------------------- the place somebody stands at

-- Whether this colony may attack it at all, by the rules of TerritoryService.canTarget.
function March.may(
	me: Types.PlayerState,
	world: Types.WorldState,
	id: string,
	place: string,
	now: number
): boolean
	local def = Territories.byId[place]
	if not def then
		return world.event.outposts ~= nil and world.event.outposts[place] ~= nil
	end
	local land = world.territories[place]
	local plot = if def.homeSlot then world.plots[tostring(def.homeSlot)] else nil
	local home = def.kind == "Home"
	if not land or home and (not plot or not plot.owner or plot.owner == id) then
		return false
	end
	local owner = land.owner or (if home and plot then plot.owner else nil)
	local allies = world.allies[id]
	if owner and (owner == id or allies and allies[owner]) or (me.derived.leftLand[place] or 0) > now then
		return false
	end
	return land.protectedUntil == nil or Protection.slotOf(def) == Facts.slotOf(world, id)
end

-- The place whose ring somebody stands in, or at most `gap` studs before.
function March.near(
	me: Types.PlayerState,
	world: Types.WorldState,
	id: string,
	at: Vector3,
	gap: number,
	now: number
): string?
	local best: string?, least = nil, gap
	local function look(place: string, x: number, z: number, radius: number)
		local off = Vector3.new(at.X - x, 0, at.Z - z).Magnitude - radius
		if off <= least and March.may(me, world, id, place, now) then
			best, least = place, off
		end
	end
	for _, def in Territories.list do
		look(def.id, def.position.X, def.position.Z, def.radius)
	end
	for place, outpost in world.event.outposts or {} :: { [string]: Types.EventOutpost } do
		look(place, outpost.x, outpost.z, outpost.radius)
	end
	return best
end

function March.position(world: Types.WorldState, place: string): Vector3
	local target = Facts.target(world, place)
	return if target then target.position else Vector3.zero
end

function March.armiesAt(me: Types.PlayerState, place: string): { string }
	local keys = {}
	for key, army in me.armies do
		if army.target == place then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	return keys
end

-- What each army is worth, by its barracks, and all of them together.
local function strengths(me: Types.PlayerState): ({ [string]: number }, number)
	local power: { [string]: number }, all = {}, 0
	for uid, b in me.buildings do
		local def = Buildings.byId[b.id]
		local unit = if def.unit and b.built then Units.byId[def.unit] else nil
		if unit then
			local key = me.assign[uid] or "1"
			local worth = Lineup.power(unit) * (def.squad or 1)
			power[key] = (power[key] or 0) + worth
			all += worth
		end
	end
	return power, all
end

-- The strongest army that is not in a fight somewhere, and its share of the whole power. Those at home go before those
-- that guard a place. Without one: what to do about it.
function March.army(
	me: Types.PlayerState,
	world: Types.WorldState,
	id: string,
	now: number
): (string?, number, string)
	local power, all = strengths(me)
	if next(power) == nil then
		return nil, 0, "You need soldiers first. Buy barracks in the Shop and build them!"
	elseif me.derived.soldiers <= 0 then
		return nil, 0, "Your soldiers are hatching. Try again soon!"
	end
	local best: string?, most, idle = nil, -1, false
	for key, worth in power do
		local army = me.armies[key]
		if not army or army.target and March.may(me, world, id, army.target, now) then
			continue
		end
		local free = army.target == nil
		if free and not idle or free == idle and worth > most then
			best, most, idle = key, worth, free
		end
	end
	return best,
		if best then most / math.max(all, 1) else 0,
		"All your soldiers are fighting. Call them back in Army first!"
end

-- How an army with this share of the power would do against a wild place.
local function chance(
	me: Types.PlayerState,
	world: Types.WorldState,
	target: Facts.Target,
	share: number
): Facts.Odds
	local sent = table.clone(me)
	sent.derived = table.clone(me.derived)
	sent.derived.power *= share
	return Facts.odds(sent, target.kind :: any, world.territories[target.id].guards)
end

---------------------------------------------------------------- the Attack button: the next place to take

export type Plan = {
	act: "attack" | "retreat" | "soldiers" | "hatching" | "weak" | "full" | "map",
	place: string?,
	name: string,
	keys: { string }, -- the armies it is about
}

local NEW = 6 -- places a colony has to have taken before the button sends it further than to its neighbours
local NEARBY = 480 -- studs from its mound: its own camp, garrison and stump, and the wells and flowers on both sides

-- Where a colony that never took a garrison goes next: its own camp, then its own garrison. Both are kept for it, and
-- anything else beats a fresh army.
local function firstPlace(me: Types.PlayerState, world: Types.WorldState, id: string, now: number): string?
	local slot = Facts.slotOf(world, id)
	if slot and (me.stats["capture:PebbleGarrison"] or 0) == 0 then
		for _, place in { "twig_" .. slot, "pebble_" .. slot } do
			if world.territories[place].owner == nil and March.may(me, world, id, place, now) then
				return place
			end
		end
	end
	return nil
end

-- What the big button does now. Wild places before those of other colonies; never a home, nor a camp somebody lives by.
-- `from`: distance counts from there.
function March.plan(
	me: Types.PlayerState,
	world: Types.WorldState,
	id: string,
	now: number,
	from: Vector3
): Plan
	local out, whither = {} :: { string }, nil :: string?
	for key, army in me.armies do
		if army.target and March.may(me, world, id, army.target, now) then
			table.insert(out, key)
			whither = army.target
		end
	end
	if whither then
		table.sort(out)
		local target = Facts.target(world, whither)
		return { act = "retreat", place = whither, name = if target then target.name else "", keys = out }
	end
	local power, all = strengths(me)
	if next(power) == nil then
		return { act = "soldiers", name = "", keys = {} }
	elseif me.derived.soldiers <= 0 then
		return { act = "hatching", name = "", keys = {} }
	elseif me.derived.conquered >= me.derived.conquerCap then
		return { act = "full", name = "", keys = {} }
	end
	-- those at home; when all of them guard something, the guards
	local idle, guards = {} :: { string }, {} :: { string }
	for key in power do
		local army = me.armies[key]
		if army then
			if army.target then
				table.insert(guards, key)
			else
				table.insert(idle, key)
			end
		end
	end
	local free: { string } = if #idle > 0 then idle else guards
	table.sort(free, function(a, b)
		if power[a] == power[b] then
			return a < b
		end
		return power[a] > power[b]
	end)
	local whole = 0
	for _, key in free do
		whole += power[key] / math.max(all, 1)
	end

	local best: Facts.Target?, score = nil, -math.huge
	local weakest: Facts.Target?, least = nil, math.huge
	local first = firstPlace(me, world, id, now)
	local slot = Facts.slotOf(world, id)
	local mound = if slot then Territories.plotCFrame(tonumber(slot) :: number).Position else from
	local new = (me.stats.capture or 0) < NEW
	for _, def in Territories.list do
		if
			def.kind == "Home"
			or first and def.id ~= first
			or new and ((def.position - mound) * Vector3.new(1, 0, 1)).Magnitude > NEARBY
			or not March.may(me, world, id, def.id, now)
		then
			continue
		end
		local target = Facts.target(world, def.id) :: Facts.Target
		local kind = target.kind :: Types.TerritoryKindDef
		local owner = world.territories[def.id].owner
		local far = ((def.position - from) * Vector3.new(1, 0, 1)).Magnitude
		if owner then
			local leader = world.leaders[owner]
			local theirs = if leader then leader.power or math.huge else math.huge
			if def.kind ~= "TwigCamp" and theirs * 1.3 < me.derived.power * whole then
				local worth = kind.workers / (200 + far) - 1000 -- only when nothing wild is left
				if worth > score then
					best, score = target, worth
				end
			end
			continue
		end
		local odds = chance(me, world, target, whole)
		if odds.level == "good" then
			local worth = kind.workers / (200 + far)
			if worth > score then
				best, score = target, worth
			end
		end
		if odds.need + far / 1000 < least then
			weakest, least = target, odds.need + far / 1000
		end
	end
	local target = best or weakest
	if not target then
		return { act = "map", name = "", keys = {} }
	elseif not best and chance(me, world, target, whole).level == "bad" then
		return { act = "weak", place = target.id, name = target.name, keys = {} }
	end
	-- as many as it takes, the strongest first
	local keys, share = {} :: { string }, 0
	for _, key in free do
		table.insert(keys, key)
		share += power[key] / math.max(all, 1)
		if not world.territories[target.id].owner and chance(me, world, target, share).level == "good" then
			break
		end
	end
	return { act = "attack", place = target.id, name = target.name, keys = keys }
end

-- The last order to attack, so that the way there can be shown
March.last = nil :: { place: string, at: number }?

-- Sends these armies there; one question first where it has to be asked.
function March.order(place: string, name: string, keys: { string }, button: Ui.Button?, done: (() -> ())?)
	March.on({ place }, function(defy)
		for i, key in keys do
			Actions.send(if i == 1 then button else nil, function()
				if i == 1 then
					March.last = { place = place, at = os.clock() }
					Bridge.sound:Fire("horn")
					Bridge.toast:Fire("good", `Your army attacks {name}!`)
					if done then
						done()
					end
				end
			end, "SendArmy", key, place, defy)
		end
	end)
end

function March.back(keys: { string }, button: Ui.Button?, done: (() -> ())?)
	March.last = nil
	for i, key in keys do
		Actions.send(if i == 1 then button else nil, function()
			if done then
				done()
			end
		end, "SendArmy", key)
	end
	Bridge.sound:Fire("travel")
	Bridge.toast:Fire("info", "Your army comes home")
end

function March.full()
	Bridge.toast:Fire("info", "You can't hold more land. Give some up first, or learn Conqueror in Skills!")
	Bridge.open:Fire("colony", "land")
end

export type Offer = {
	place: string,
	name: string,
	act: "attack" | "retreat" | "full",
	line: string, -- under the name: how it would go
}
-- What to offer at this place.
function March.offer(
	me: Types.PlayerState,
	world: Types.WorldState,
	id: string,
	place: string,
	now: number
): Offer?
	local target = Facts.target(world, place)
	if not target then
		return nil
	elseif #March.armiesAt(me, place) > 0 then
		return { place = place, name = target.name, act = "retreat", line = "Your army was sent here" }
	end
	local kind, land = target.kind, world.territories[place]
	if not kind then
		return { place = place, name = target.name, act = "attack", line = `{target.defenders} termites left` }
	elseif land.owner or kind.kind == "Home" then
		local owner = land.owner or world.plots[tostring(target.homeSlot)].owner
		local slot = if owner then Facts.slotOf(world, owner) else nil
		local who = if slot then world.plots[slot].ownerName or world.plots[slot].name else nil
		return {
			place = place,
			name = target.name,
			act = if kind.kind ~= "Home" and me.derived.conquered >= me.derived.conquerCap
				then "full"
				else "attack",
			line = if land.owner then `Held by {who or "a colony"}` else `Home of {who or "a colony"}`,
		}
	elseif me.derived.conquered >= me.derived.conquerCap then
		return { place = place, name = target.name, act = "full", line = "You can't hold more land" }
	end
	local key, share = March.army(me, world, id, now)
	local odds = "You need soldiers"
	if key then
		odds = chance(me, world, target, share).text
	end
	return { place = place, name = target.name, act = "attack", line = odds }
end
return March
