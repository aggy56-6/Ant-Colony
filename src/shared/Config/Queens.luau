--!strict
-- Visiting queens: passive leaders crowned at the Queen's Court. How chances, levels and prices follow from these numbers
-- is in Logic/Court. After changing any of them run `lune run tools/queens`.
local Types = require(script.Parent.Parent.Types)
local Rarity = require(script.Parent.Rarity)

local Queens = {
	list = {} :: { Types.QueenDef },
	byId = {} :: { [string]: Types.QueenDef },
	byRarity = {} :: { [string]: { Types.QueenDef } },
	-- Percent of a guest of each rarity before luck, shared by its queens.
	chance = {
		Common = 42,
		Uncommon = 29,
		Rare = 18,
		Epic = 7.3,
		Legendary = 2.6,
		Mythic = 0.7,
		Secret = 0.28,
		Divine = 0.1,
		Titan = 0.02,
	} :: { [string]: number },
	-- Luck multiplies the Titan's share, and the others' by luck ^ this: the rarer, the more it helps. All luck skills and
	-- ten prestiges make 150, with which the Titan is 1.5% of the guests (tests/unit/court).
	luck = {
		Common = 0,
		Uncommon = 0,
		Rare = 0.15,
		Epic = 0.3,
		Legendary = 0.4,
		Mythic = 0.53,
		Secret = 0.62,
		Divine = 0.75,
		Titan = 1,
	} :: { [string]: number },
	-- Royal Favour: every `every`th invite brings at least this rarity, and somebody new if there is one. Each number is
	-- a multiple of the one before, so counting invites is all there is to remember.
	favour = {
		{ every = 10, rarity = "Epic" },
		{ every = 30, rarity = "Legendary" },
		{ every = 90, rarity = "Mythic" },
		{ every = 180, rarity = "Secret" },
		{ every = 360, rarity = "Divine" },
		{ every = 720, rarity = "Titan" },
	} :: { { every: number, rarity: Types.Rarity } },

	LEVELS = 5, -- most copies one can keep; each after the first is a level
	LEVEL = 0.2, -- what a level adds, as a share of her first level's boosts

	-- Share of the Amber paid for the invite that comes back when a queen one already has is refunded
	refund = {
		Common = 0.5,
		Uncommon = 0.5,
		Rare = 0.5,
		Epic = 0.5,
		Legendary = 0.5,
		Mythic = 0.9,
		Secret = 1.8,
		Divine = 4,
		Titan = 9,
	} :: { [string]: number },
	-- Amber for a copy sold later. Below her refund, so nobody has to keep one just to sell her.
	sell = {
		Common = 20,
		Uncommon = 25,
		Rare = 30,
		Epic = 40,
		Legendary = 50,
		Mythic = 100,
		Secret = 200,
		Divine = 450,
		Titan = 1000,
	} :: { [string]: number },
}
for _, rarity in Rarity.order do
	Queens.byRarity[rarity] = {}
end

local function queen(
	id: string,
	name: string,
	title: string,
	rarity: Types.Rarity,
	rgb: { number },
	mods: { { any } }
)
	local modifiers: { Types.Modifier } = {}
	for i, m in mods do
		modifiers[i] = { stat = m[1], op = m[2], value = m[3] }
	end
	local def: Types.QueenDef = {
		id = id,
		name = name,
		title = title,
		rarity = rarity,
		modifiers = modifiers,
		color = Color3.fromRGB(rgb[1], rgb[2], rgb[3]),
	}
	table.insert(Queens.list, def)
	table.insert(Queens.byRarity[rarity], def)
	Queens.byId[id] = def
end

-- Her words are made from these boosts by Logic/Court. Something for the economy and something for war at nearly every
-- step; flat boosts keep the early ones useful for good.
-- stylua: ignore start
queen("breeze", "Breeze", "Sky Princess", "Common", { 170, 215, 240 }, { { "unit.damage:flying", "pct", 0.15 }, { "walk.speed", "pct", 0.1 } })
queen("clove", "Clove", "Harvest Queen", "Common", { 200, 160, 80 }, { { "forage.rate", "pct", 0.12 } })
queen("nettle", "Nettle", "Young Queen", "Common", { 130, 180, 90 }, { { "unit.damage", "pct", 0.1 }, { "unit.hp", "pct", 0.1 } })
queen("cobble", "Cobble", "Shellwright", "Uncommon", { 140, 140, 155 }, { { "unit.hp:heavy", "pct", 0.3 }, { "storage.cap", "pct", 0.25 } })
queen("bristle", "Bristle", "Drill Queen", "Uncommon", { 190, 110, 70 }, { { "unit.damage:infantry", "pct", 0.2 }, { "unit.hp:infantry", "pct", 0.2 } })
queen("fern", "Fern", "Watcher", "Uncommon", { 80, 160, 100 }, { { "unit.range", "pct", 0.2 } })
queen("sorrel", "Sorrel", "Elder Queen", "Uncommon", { 170, 90, 80 }, { { "diggers", "add", 3 }, { "build.speed", "pct", 0.15 } })
queen("marigold", "Marigold", "Stateswoman", "Rare", { 255, 175, 50 }, { { "income", "pct", 0.18 }, { "workers.mult", "pct", 0.1 }, { "quest.slots", "add", 1 } })
queen("ember", "Ember", "Kiln Queen", "Rare", { 240, 100, 50 }, { { "unit.damage:artillery", "pct", 0.35 }, { "unit.hp:artillery", "pct", 0.35 } })
queen("swift", "Swift", "Storm Chaser", "Rare", { 90, 150, 220 }, { { "unit.damage:flying", "pct", 0.35 }, { "unit.speed:flying", "pct", 0.25 } })
queen("umbra", "Umbra", "Night Queen", "Epic", { 90, 60, 130 }, { { "conquer.speed", "pct", 0.75 }, { "unit.damage", "pct", 0.2 } })
queen("sage", "Sage", "Scholar", "Epic", { 130, 200, 180 }, { { "research.slots", "add", 1 }, { "research.speed", "pct", 0.3 } })
queen("thorn", "Thorn", "Warqueen", "Legendary", { 170, 40, 60 }, { { "conquer.points", "add", 1 }, { "unit.damage", "pct", 0.35 } })
queen("goldie", "Goldie", "Merchant Queen", "Legendary", { 255, 215, 70 }, { { "income", "pct", 0.45 } })
queen("aurora", "Aurora", "Empress of Dawn", "Mythic", { 255, 160, 200 }, { { "workers.mult", "pct", 0.2 }, { "forage.rate", "pct", 0.5 } })
queen("obsidian", "Obsidian", "Iron Empress", "Mythic", { 50, 50, 65 }, { { "soldiers.cap", "add", 12 }, { "unit.hp", "pct", 0.4 } })
queen("mirage", "Mirage", "The Vanishing", "Secret", { 200, 240, 230 }, { { "conquer.cap", "add", 5 }, { "diggers", "add", 5 }, { "income", "pct", 0.5 } })
queen("tempest", "Tempest", "Stormmother", "Secret", { 100, 120, 240 }, { { "unit.damage", "pct", 0.75 }, { "unit.speed", "pct", 0.2 } })
queen("solstice", "Solstice", "Queen of the Long Day", "Divine", { 255, 240, 160 }, { { "income", "pct", 0.9 }, { "workers.mult", "pct", 0.3 } })
queen("primordia", "Primordia", "The First Queen", "Titan", { 60, 230, 200 }, { { "forage.rate", "pct", 1 }, { "unit.damage", "pct", 0.8 }, { "unit.hp", "pct", 0.8 } })
-- stylua: ignore end
return Queens
