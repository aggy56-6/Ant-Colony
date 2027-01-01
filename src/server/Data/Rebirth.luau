--!strict
-- What a prestige does to a save. Every field of Types.Profile has its fate here; prestige.spec fails for one without.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Config = require(Shared.Config.Prestige)
local Prestige = require(Shared.Logic.Prestige)
local Template = require(script.Parent.Template)

local Rebirth = {}

-- "keep" = as it is, "new" = like a new player's, "some" = settled below
Rebirth.fate = {
	version = "keep",
	sugar = "some",
	amber = "keep",
	createdAt = "keep",
	lastSeen = "keep",
	materials = "new",
	inventory = "some",
	buildings = "new",
	nextUid = "keep", -- a new building must not be taken for the one that had its number
	land = "new",
	digQueue = "new",
	digFocus = "new",
	research = "some", -- what is learned stays and what is being learned goes on; the queue would eat the first Sugar
	queens = "keep",
	crafting = "new",
	quests = "keep",
	hourly = "keep",
	challenges = "keep",
	trial = "keep",
	spells = "keep", -- a prestige must not shorten the wait
	minigames = "keep", -- an unclaimed prize is handed over first, see PrestigeService
	bonus = "keep",
	shop = "some", -- the wish stays
	armies = "some", -- their names stay
	assign = "new",
	stats = "keep",
	settings = "keep",
	identity = "keep",
	passes = "keep",
	boosts = "keep",
	wishes = "keep",
	receipts = "keep",
	codes = "keep",
	claims = "some", -- nothing is given twice, but the workshop's levels were bought with Sugar
	daily = "keep",
	playGifts = "keep",
	index = "keep",
	track = "keep",
	badges = "keep",
	supercolony = "keep",
	prestige = "some",
	eggs = "keep",
	member = "keep",
	groupGift = "keep",
	well = "new", -- the price of a coin was written down by what the old life earned
	kept = "some",
	dug = "some",
	everBuilt = "keep",
	landBack = "new", -- the land of the old life is gone for good
	protection = "some",
} :: { [string]: "keep" | "new" | "some" }

-- The fields that change, each as a new value; `data` itself is left alone, so whoever writes them can do it in one step.
-- `digFocus` is only cleared, see there. `keep` = the building the player puts in the permanent stash.
function Rebirth.changes(data: Types.PlayerState, now: number, keep: string?): { [string]: any }
	local fresh = Template.new(now) :: any
	local out: { [string]: any } = {}
	for field, fate in Rebirth.fate do
		if fate == "new" and fresh[field] ~= nil then
			out[field] = fresh[field]
		end
	end
	local level = data.prestige.level + 1
	out.sugar = Prestige.startSugar(level)
	out.prestige = {
		level = level,
		earned = data.stats.earn or 0,
		built = data.stats.build or 0,
		paid = data.prestige.paid,
	}

	local after = table.clone(data)
	after.kept, after.dug = table.clone(data.kept), table.clone(data.dug)
	if keep then
		after.kept[keep] = (after.kept[keep] or 0) + 1
		if data.everBuilt[keep] then
			after.dug[keep] = (after.dug[keep] or 0) + 1
		end
	end
	local stays = Prestige.stays(after)
	out.kept, out.dug = {}, {}
	for id, count in after.kept do
		out.kept[id] = if stays[id] then math.min(count, stays[id]) else nil
	end
	for id, count in after.dug do
		out.dug[id] = if stays[id] then math.min(count, stays[id]) else nil
	end
	out.inventory = stays
	for id, count in Config.STASH do
		out.inventory[id] = (stays[id] or 0) + count
	end

	out.research = { done = data.research.done, active = data.research.active, queue = {} }
	out.shop = fresh.shop
	out.shop.wish = data.shop.wish
	out.armies = {}
	for key, army in data.armies do
		out.armies[key] = { name = army.name }
	end
	out.claims = table.clone(data.claims)
	for key in data.claims do
		if key:match("^craftTier") then
			out.claims[key] = nil
		end
	end
	out.protection = math.max(data.protection, Config.SHELTER)
	return out
end
return Rebirth
