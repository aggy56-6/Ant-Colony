--!strict
-- Default profile and version migrations. Never change what an old key means: add a migration instead.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Challenges = require(Shared.Config.Challenges)
local Game = require(Shared.Config.Game)
local Permanent = require(Shared.Logic.Permanent)
local Prestige = require(Shared.Logic.Prestige)
local Protection = require(Shared.Logic.Protection)
local Queens = require(Shared.Config.Queens)

local Template = {}

-- `furnished`: with its first chambers built instead of in the Stash, for a colony that has nobody to learn anything.
function Template.new(now: number, furnished: boolean?): Types.Profile
	local land = {}
	for _, key in Game.START_CHUNKS do
		land[key] = true
	end
	local buildings: { [string]: Types.Building } = {}
	local inventory: { [string]: number } = table.clone(Game.START_INVENTORY :: any)
	local ready = table.clone(Game.START_BUILDINGS)
	if not furnished then
		table.clear(ready)
	end
	for i, b in ready do
		inventory[b.id] = nil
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
		inventory = inventory,
		buildings = buildings,
		nextUid = #ready + 1,
		land = land,
		digQueue = {},
		research = { done = {}, active = {}, queue = {} },
		queens = { owned = {}, met = {}, equipped = {}, rolls = 0, freeRollUsed = false },
		crafting = {},
		quests = { day = 0, slots = {}, completed = 0, tierClaimed = 0 },
		hourly = { hour = 0, slots = {}, bonus = false, captured = {}, duels = 0 },
		challenges = { claimed = {}, best = {}, day = 0 },
		bonus = { day = 0, drops = 0, land = false },
		trial = { score = 0, wave = 0, lastWave = 0, lastAmber = 0, day = 0, today = 0 },
		minigames = { ready = {}, best = {}, day = 0, today = 0 },
		spells = { readyAt = 0, cast = 0 },
		shop = { restockAt = 0, items = {}, tier = 1, since = {}, wishSince = 0 },
		armies = { ["1"] = { name = "Army 1" } },
		assign = {},
		stats = {},
		settings = {},
		identity = { name = "", color = 0, emblem = "" },
		passes = {},
		boosts = {},
		wishes = {},
		receipts = {},
		codes = {},
		claims = {},
		daily = { day = 0, claimed = 0 },
		playGifts = { day = 0, seconds = 0, claimed = {} },
		index = {},
		track = {},
		badges = {},
		supercolony = {
			seq = 0,
			outbox = {},
			chestWeek = 0,
			day = 0,
			victims = {},
			won = 0,
			extra = 0,
			places = {},
		},
		prestige = { level = 0, earned = 0, built = 0, paid = 0 },
		eggs = {},
		member = { day = 0, was = false },
		groupGift = { readyAt = 0, count = 0 },
		well = { round = 0, thrown = 0, base = 0 },
		kept = {},
		dug = {},
		everBuilt = {},
		landBack = { slot = "", held = {}, offer = {}, most = 0, leftAt = 0, nextAt = 0 },
		protection = Game.PROTECTION.SECONDS,
	}
end

-- migrations[n] upgrades a version n profile to n + 1
local migrations: { [number]: (any) -> () } = {
	-- Tiles went from 3 studs to 2, with 96 to a side instead of 64. Everything keeps its place in the yard; buildings
	-- cover as many tiles as before, so nothing can come to overlap or leave its land.
	[1] = function(saved)
		for _, b in saved.buildings or {} do
			b.x, b.z = math.floor(b.x * 1.5), math.floor(b.z * 1.5)
		end
	end,
	-- Buildings bought with Sugar had been guessed into the permanent stash. They stay, as ordinary ones. Written before
	-- the first Robux product was on sale, so nothing anybody paid for can be among them.
	[2] = function(saved)
		if not saved.kept then
			return -- worked out below, without a guess
		end
		local level = if saved.prestige then saved.prestige.level or 0 else 0
		for _, id in Prestige.unguess(saved.kept, level) do
			if saved.dug then
				Permanent.settle(saved, id)
			end
		end
	end,
	-- Every copy that was finished once stands at once from then on, not only permanent ones.
	[3] = function(saved)
		if saved.dug then
			Permanent.countOrdinary(saved)
		end
	end,
}

-- Keys that hold a fixed set of fields. The others are open-ended maps and lists, where a missing entry means "none".
local RECORDS = {
	"research",
	"queens",
	"quests",
	"hourly",
	"challenges",
	"bonus",
	"trial",
	"minigames",
	"spells",
	"shop",
	"identity",
	"supercolony",
	"daily",
	"playGifts",
	"prestige",
	"member",
	"groupGift",
	"well",
	"landBack",
}

-- Upgrades old saves and fills in keys added since they were written. Errors on a save from a newer version: writing it
-- back from here would damage it.
function Template.upgrade(saved: any, now: number): Types.Profile
	local fresh = Template.new(now)
	if type(saved) ~= "table" then
		return fresh
	end
	assert((saved.version or 1) <= Game.DATA_VERSION, "saved by a newer version of the game")
	while (saved.version or 1) < Game.DATA_VERSION do
		local v = saved.version or 1
		local step = migrations[v] or error(`no migration from save version {v}`)
		step(saved)
		saved.version = v + 1
	end
	local challenged, sheltered = saved.challenges ~= nil, saved.protection ~= nil
	local counted, noted = saved.kept ~= nil, saved.dug ~= nil
	local introduced = saved.queens ~= nil and saved.queens.met ~= nil
	for key, value in fresh :: any do
		if saved[key] == nil then
			saved[key] = value
		end
	end
	for _, key in RECORDS do
		for field, value in (fresh :: any)[key] do
			if saved[key][field] == nil then
				saved[key][field] = value
			end
		end
	end
	if not introduced then
		-- Copies used to pile up without a use. They become levels, as far as those go.
		for id, copies in saved.queens.owned do
			saved.queens.met[id] = true
			saved.queens.owned[id] = math.min(copies, Queens.LEVELS)
		end
	end
	if not counted then
		saved.kept = Prestige.fromOldSave(saved)
	end
	if not noted then
		Permanent.fromOldSave(saved)
	end
	if not challenged then
		saved.challenges.best = Challenges.fromOldSave(saved)
		saved.challenges.day = saved.lastSeen // 86400
	end
	if not sheltered then
		saved.protection = Protection.fromOldSave(saved)
		saved.protectedUntil = nil -- was a moment on the clock, and ran out while the player was away
	end
	return saved
end
return Template
