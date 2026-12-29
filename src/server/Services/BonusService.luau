--!strict
-- Small Amber for playing: drops on the player's own land, and the first place captured each day. None fall during the
-- Amber Rain (RainService). The numbers are in Config/Bonus. Where a drop lies, when it comes and what it holds is decided
-- here; the client only draws it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Bonus = require(Shared.Config.Bonus)
local Buildings = require(Shared.Config.Buildings)
local Events = require(Shared.Config.Events)
local Game = require(Shared.Config.Game)
local Territories = require(Shared.Config.Territories)
local Walkthroughs = require(Shared.Config.Walkthroughs)
local Grid = require(Shared.Logic.Grid)
local Pick = require(Shared.Logic.Pick)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local TRIES = 40 -- spots looked at for each drop
local EXPLAIN = 3 -- drops ever picked up before nobody needs to be told any more

local BonusService = {}
local random = Random.new()
local nextAt: { [Colony]: number } = {}
local serial = 0

-- Anything with a footprint of one tile, for Grid.
local TINY = { size = { 1, 1 } } :: any

local function between(range: { number }): number
	return random:NextNumber(range[1], range[2])
end

-- The counters of today, emptied at midnight UTC.
local function today(colony: Colony): { day: number, drops: number, land: boolean }
	local day = Clock.now() // 86400
	if colony.data.bonus.day < day then
		colony:set({ "bonus" }, { day = day, drops = 0, land = false })
	end
	return colony.data.bonus
end

-- Where a drop lies in the yard.
function BonusService.place(colony: Colony, drop: Types.AmberDrop): CFrame
	return Territories.plotCFrame(tonumber(colony.slot) :: number) * Grid.tileCFrame(drop.x, drop.z)
end

local function feet(colony: Colony): Vector3?
	local character = colony.player.Character
	return if character then character:GetPivot().Position else nil
end

local function away(a: Vector3, b: Vector3): number
	return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end

-- A free tile well away from the player, or the furthest one found.
local function spot(colony: Colony): (number?, number?)
	local data = colony.data
	local chunks: { string } = {}
	for key in data.land do
		table.insert(chunks, key)
	end
	local body = feet(colony)
	local plot = Territories.plotCFrame(tonumber(colony.slot) :: number)
	local bestX: number?, bestZ: number?, best = nil, nil, -1
	for _ = 1, TRIES do
		local parts = string.split(chunks[random:NextInteger(1, #chunks)], ",")
		local x = (tonumber(parts[1]) :: number) * Game.CHUNK_TILES
			+ random:NextInteger(0, Game.CHUNK_TILES - 1)
		local z = (tonumber(parts[2]) :: number) * Game.CHUNK_TILES
			+ random:NextInteger(0, Game.CHUNK_TILES - 1)
		if not Grid.blocked(Buildings.byId, data.land, data.buildings, TINY, x, z, 0) then
			local gap = if body then away((plot * Grid.tileCFrame(x, z)).Position, body) else 0
			if gap > best then
				bestX, bestZ, best = x, z, gap
			end
			if gap >= Bonus.drops.walk then
				break
			end
		end
	end
	return bestX, bestZ
end

-- Lets one fall right now. False when the land is full.
function BonusService.drop(colony: Colony): boolean
	local x, z = spot(colony)
	if not x or not z then
		return false
	end
	local row = Pick.weighted(Bonus.drops.amounts, function(r)
		return r.weight
	end, random:NextNumber()) :: { amber: number, weight: number }
	local now = Clock.now()
	serial += 1
	colony:derive(
		"drop",
		{ id = tostring(serial), x = x, z = z, amber = row.amber, at = now, gone = now + Bonus.drops.stay }
	)
	if (colony.data.stats.drop or 0) < EXPLAIN then
		colony:toast("info", "Amber fell on your land! Run to the glow")
	end
	return true
end

local function raining(): boolean
	local id = World.root.event.id
	local def = if id then Events.byId[id] else nil
	return def ~= nil and def.drops == true
end

local function clear(colony: Colony)
	colony:derive("drop", nil)
	nextAt[colony] = Clock.now() + between(Bonus.drops.gap)
end

local function step(colony: Colony)
	local now = Clock.now()
	local due, drop = nextAt[colony], colony.data.derived.drop
	if not due then
		return
	elseif drop then
		if now >= drop.gone then
			clear(colony)
		end
	elseif Walkthroughs.opening(colony.data) then
		nextAt[colony] = math.max(due, now + Bonus.drops.after)
	elseif now >= due and today(colony).drops < Bonus.drops.perDay and not raining() then
		if not BonusService.drop(colony) then
			clear(colony)
		end
	end
end

function BonusService.Start()
	Bus.joined:Connect(function(colony: Colony)
		nextAt[colony] = Clock.now() + between(Bonus.drops.first)
	end)
	Bus.leaving:Connect(function(colony: Colony)
		nextAt[colony] = nil
	end)
	Every(1, step)
	Bus.feat:Connect(function(colony: Colony, metric: string)
		if metric == "capture" and not today(colony).land then
			colony:set({ "bonus", "land" }, true)
			colony:give("amber", Bonus.FIRST_LAND)
			colony:toast("reward", `First capture today: +{Bonus.FIRST_LAND} Amber!`)
		end
	end)

	ColonyService.handle("TakeDrop", function(colony, id)
		local drop = colony.data.derived.drop
		local now = Clock.now()
		if not drop or drop.id ~= id or now >= drop.gone then
			return false, "That one is gone"
		elseif now < drop.at + Bonus.drops.settle then
			return false, "It is still falling"
		end
		local body = feet(colony)
		if not body or away(body, BonusService.place(colony, drop).Position) > Bonus.drops.reach then
			return false, "Run closer to pick it up"
		end
		clear(colony)
		colony:set({ "bonus", "drops" }, today(colony).drops + 1)
		colony:give("amber", drop.amber)
		Bus.metric:Fire(colony, "drop", 1)
		return true, { amber = drop.amber }
	end)
end
return BonusService
