--!strict
-- New-player protection: who has it, what it covers and how to say so. The server counts it down (ProtectionService).
-- `protectedUntil` on plots, places and `derived` is when it ends, 0 while the tutorial holds the clock, nil without it.
local Shared = script.Parent.Parent
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Territories = require(Shared.Config.Territories)

local P = Game.PROTECTION
local TUTORIAL_DONE = 100 -- value of the "tutorial" setting once it is over

local Protection = { ENDS = "Attacking a player ends your protection" } -- why a request was refused that would

function Protection.on(data: Types.Profile): boolean
	return data.protection > 0
end

-- In the tutorial, unless it was left standing for so long that somebody must be hiding in it.
function Protection.learning(data: Types.Profile): boolean
	return (tonumber(data.settings.tutorial) or 0) < TUTORIAL_DONE
		and (data.stats.play or 0) < P.TUTORIAL_MAX_PLAY
end

-- Before it was counted in play time, protection ran out while a player was away. Whoever has played less than it lasts
-- gets the rest; an established colony gets nothing.
function Protection.fromOldSave(saved: Types.Profile): number
	return if Protection.learning(saved) then P.SECONDS else math.max(0, P.SECONDS - (saved.stats.play or 0))
end

-- The plot whose newcomer this place can be kept for, nil for land that is open to everyone at any time.
function Protection.slotOf(def: Types.TerritoryDef): string?
	return if P.KINDS[def.kind] then def.id:match("%d+$") else nil
end

-- Whether marching there is an attack on another player, which only somebody without protection can do.
function Protection.isAttack(world: Types.WorldState, me: string, id: string): boolean
	local land, def = world.territories[id], Territories.byId[id]
	if not land or not def then
		return false
	end
	local owner = land.owner
		or (if def.kind == "Home" then world.plots[tostring(def.homeSlot)].owner else nil)
	local allies = world.allies[me]
	if not owner or owner == me or (allies and allies[owner]) then
		return false
	end
	for _, plot in world.plots do
		if plot.owner == owner then
			return not plot.wild
		end
	end
	return false
end

-- "32 min"
function Protection.left(protectedUntil: number, now: number): string
	return `{math.max(1, math.ceil((protectedUntil - now) / 60))} min`
end

function Protection.sign(protectedUntil: number, now: number): string
	return if protectedUntil == 0
		then "New here: safe for now"
		else `New here: safe for {Protection.left(protectedUntil, now)}`
end
return Protection
