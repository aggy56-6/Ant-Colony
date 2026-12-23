--!strict
-- Visiting queens: passive leaders crowned at the Queen's Court. Weights are percent odds before luck and MUST be shown in the UI.
local Types = require(script.Parent.Parent.Types)
local Queens = {
	list = {} :: { Types.QueenDef },
	byId = {} :: { [string]: Types.QueenDef },
	duplicateAmber = {
		Common = 10,
		Uncommon = 15,
		Rare = 25,
		Epic = 45,
		Legendary = 80,
		Mythic = 150,
		Secret = 300,
		Divine = 700,
		Titan = 1500,
	} :: { [string]: number },
}

local function queen(
	id: string,
	name: string,
	title: string,
	rarity: Types.Rarity,
	weight: number,
	desc: string,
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
		weight = weight,
		desc = desc,
		modifiers = modifiers,
		color = Color3.fromRGB(rgb[1], rgb[2], rgb[3]),
	}
	table.insert(Queens.list, def)
	Queens.byId[id] = def
end

-- stylua: ignore start
queen("breeze", "Breeze", "Sky Princess", "Common", 20, "+8% flying unit damage", { 170, 215, 240 }, { { "unit.damage:flying", "pct", 0.08 } })
queen("clove", "Clove", "Harvest Queen", "Common", 17, "+8% forage speed", { 200, 160, 80 }, { { "forage.rate", "pct", 0.08 } })
queen("nettle", "Nettle", "Young Queen", "Common", 15, "+8% unit damage and health", { 130, 180, 90 }, { { "unit.damage", "pct", 0.08 }, { "unit.hp", "pct", 0.08 } })
queen("cobble", "Cobble", "Shellwright", "Uncommon", 9.5, "+15% heavy unit health", { 140, 140, 155 }, { { "unit.hp:heavy", "pct", 0.15 } })
queen("bristle", "Bristle", "Drill Queen", "Uncommon", 8.5, "+15% infantry damage", { 190, 110, 70 }, { { "unit.damage:infantry", "pct", 0.15 } })
queen("fern", "Fern", "Watcher", "Uncommon", 7.6, "+10% unit range", { 80, 160, 100 }, { { "unit.range", "pct", 0.1 } })
queen("sorrel", "Sorrel", "Elder Queen", "Uncommon", 6.6, "+2 diggers", { 170, 90, 80 }, { { "diggers", "add", 2 } })
queen("marigold", "Marigold", "Stateswoman", "Rare", 5, "+10% sale income, +60 worker cap, +1 quest", { 255, 175, 50 }, { { "income", "pct", 0.1 }, { "workers.cap", "add", 60 }, { "quest.slots", "add", 1 } })
queen("ember", "Ember", "Kiln Queen", "Rare", 3.4, "+25% artillery damage", { 240, 100, 50 }, { { "unit.damage:artillery", "pct", 0.25 } })
queen("swift", "Swift", "Storm Chaser", "Rare", 2.6, "+20% flying damage and speed", { 90, 150, 220 }, { { "unit.damage:flying", "pct", 0.2 }, { "unit.speed:flying", "pct", 0.2 } })
queen("umbra", "Umbra", "Night Queen", "Epic", 1.5, "Capture 50% faster", { 90, 60, 130 }, { { "conquer.speed", "pct", 0.5 } })
queen("sage", "Sage", "Scholar", "Epic", 1.3, "+1 research slot, research 20% faster", { 130, 200, 180 }, { { "research.slots", "add", 1 }, { "research.speed", "pct", 0.2 } })
queen("thorn", "Thorn", "Warqueen", "Legendary", 0.8, "+1 capture at once, +20% unit damage", { 170, 40, 60 }, { { "conquer.points", "add", 1 }, { "unit.damage", "pct", 0.2 } })
queen("goldie", "Goldie", "Merchant Queen", "Legendary", 0.6, "+30% sale income", { 255, 215, 70 }, { { "income", "pct", 0.3 } })
queen("aurora", "Aurora", "Empress of Dawn", "Mythic", 0.25, "+200 worker cap, +25% forage speed", { 255, 160, 200 }, { { "workers.cap", "add", 200 }, { "forage.rate", "pct", 0.25 } })
queen("obsidian", "Obsidian", "Iron Empress", "Mythic", 0.2, "+8 soldier cap, +25% unit health", { 50, 50, 65 }, { { "soldiers.cap", "add", 8 }, { "unit.hp", "pct", 0.25 } })
queen("mirage", "Mirage", "The Vanishing", "Secret", 0.08, "+4 territory cap, +2 diggers", { 200, 240, 230 }, { { "conquer.cap", "add", 4 }, { "diggers", "add", 2 } })
queen("tempest", "Tempest", "Stormmother", "Secret", 0.05, "+50% unit damage", { 100, 120, 240 }, { { "unit.damage", "pct", 0.5 } })
queen("solstice", "Solstice", "Queen of the Long Day", "Divine", 0.015, "+60% sale income, +400 worker cap", { 255, 240, 160 }, { { "income", "pct", 0.6 }, { "workers.cap", "add", 400 } })
queen("primordia", "Primordia", "The First Queen", "Titan", 0.005, "+50% to forage speed, unit damage and unit health", { 60, 230, 200 }, { { "forage.rate", "pct", 0.5 }, { "unit.damage", "pct", 0.5 }, { "unit.hp", "pct", 0.5 } })
-- stylua: ignore end
return Queens
