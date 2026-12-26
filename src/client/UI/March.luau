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
local Facts = require(script.Parent.Facts)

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

-- The strongest army that is not in a fight somewhere, and its share of the whole power. Those at home go before those
-- that guard a place. Without one: what to do about it.
function March.army(
	me: Types.PlayerState,
	world: Types.WorldState,
	id: string,
	now: number
): (string?, number, string)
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
		local sent = table.clone(me)
		sent.derived = table.clone(me.derived)
		sent.derived.power *= share
		odds = Facts.odds(sent, kind, land.guards).text
	end
	return { place = place, name = target.name, act = "attack", line = odds }
end
return March
