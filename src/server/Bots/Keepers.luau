--!strict
-- The Guard Ants of a wild colony that always stay at its mound (`keepers` in Config/Bots). The army goes out for land and
-- raids; these never do, so whoever comes finds somebody to fight. While enemies stand there no new ones come.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Bots = require(Shared.Config.Bots)
local Units = require(Shared.Config.Units)
local World = require(Server.World)
local Combat = require(Server.Sim.Combat)
local ColonyService = require(Server.Services.ColonyService)
local UnitService = require(Server.Services.UnitService)

export type State = { list: { [number]: Combat.Unit }, busyAt: number, nextAt: number, each: number }

local KEEPERS = Bots.keepers
local DEF = Units.byId[KEEPERS.unit]
local PLAIN = math.sqrt(DEF.hp * DEF.damage / DEF.cooldown) -- strength of one from the catalogue
local RETUNE = 0.1 -- smaller changes than this are not worth it

local Keepers = {}

function Keepers.new(): State
	return { list = {}, busyAt = -math.huge, nextAt = 0, each = 0 }
end

-- `strength` = of all `count` together; `enemies` = whether somebody else stands on the mound.
function Keepers.step(
	colony: ColonyService.Colony,
	state: State,
	count: number,
	strength: number,
	enemies: boolean,
	now: number
)
	local id = "home_" .. colony.slot
	local land, zone = World.root.territories[id], UnitService.sim.zones[id]
	local each = strength / count / PLAIN
	if enemies or land.owner or land.capturer then
		state.busyAt = now
	end
	if now - state.busyAt < KEEPERS.QUIET then
		return
	end
	if math.abs(each / math.max(state.each, 1e-6) - 1) > RETUNE then
		state.each = each
		for _, u in state.list do
			if u.alive then
				UnitService.scaleNpc(u, each, each, false)
			end
		end
	end
	if now < state.nextAt then
		return
	end
	for seat = 1, count do
		local u = state.list[seat]
		if not u or not u.alive then
			state.nextAt = now + KEEPERS.GAP
			state.list[seat] = UnitService.spawnRaider({
				colony = colony,
				unit = DEF.id,
				seat = seat,
				x = zone.x,
				z = zone.z,
				goal = zone,
				hpScale = state.each,
				damageScale = state.each,
				speed = DEF.speed,
				elite = false,
				keeper = true,
			})
			return
		end
	end
end
return Keepers
