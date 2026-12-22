--!strict
-- Default profile and version migrations. Never change what an old key means: add a migration instead.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)

local Template = {}

function Template.new(now: number): Types.Profile
	local land = {}
	for _, key in Game.START_CHUNKS do
		land[key] = true
	end
	local buildings: { [string]: Types.Building } = {}
	for i, b in Game.START_BUILDINGS do
		buildings[tostring(i)] = {
			id = b.id,
			x = b.x,
			z = b.z,
			rot = b.rot,
			built = true,
			stored = 0,
			lastTick = now,
			worker = false,
		}
	end
	return {
		version = Game.DATA_VERSION,
		sugar = Game.START_SUGAR,
		amber = Game.START_AMBER,
		createdAt = now,
		lastSeen = now,
		materials = {},
		inventory = table.clone(Game.START_INVENTORY :: any),
		buildings = buildings,
		nextUid = #Game.START_BUILDINGS + 1,
		land = land,
		digQueue = {},
		research = { done = {}, active = {} },
		queens = { owned = {}, equipped = {}, rolls = 0, freeRollUsed = false },
		crafting = {},
		quests = { day = 0, slots = {}, completed = 0, tierClaimed = 0 },
		shop = { restockAt = 0, items = {} },
		armies = { ["1"] = { name = "Army 1" } },
		assign = {},
		stats = {},
		settings = {},
		identity = { name = "", color = 0, emblem = "" },
		passes = {},
		receipts = {},
		codes = {},
		claims = {},
		protectedUntil = now + Game.NEW_PLAYER_PROTECTION,
	}
end

-- migrations[n] upgrades a version n profile to n + 1
local migrations: { [number]: (any) -> () } = {}

-- Upgrades old saves and fills in top-level keys added since they were written.
function Template.upgrade(saved: any, now: number): Types.Profile
	local fresh = Template.new(now)
	if type(saved) ~= "table" then
		return fresh
	end
	while (saved.version or 1) < Game.DATA_VERSION do
		local v = saved.version or 1
		local step = migrations[v] or error(`no migration from save version {v}`)
		step(saved)
		saved.version = v + 1
	end
	for key, value in fresh :: any do
		if saved[key] == nil then
			saved[key] = value
		end
	end
	return saved
end
return Template
