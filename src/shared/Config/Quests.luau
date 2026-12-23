--!strict
-- Daily quest pool. Metrics are reported through Bus.metric(player, metric, amount, arg).
local Types = require(script.Parent.Parent.Types)
local Quests = { list = {} :: { Types.QuestDef }, byId = {} :: { [string]: Types.QuestDef } }
local AMBER = { Easy = 5, Medium = 7, Hard = 10, Insane = 25 }

-- id, difficulty, metric, filter, target, text
local rows: { { any } } = {
	{ "collect_s", "Easy", "collect", false, 2000, "Collect %s materials" },
	{ "collect_m", "Medium", "collect", false, 20000, "Collect %s materials" },
	{ "collect_xl", "Insane", "collect", false, 250000, "Collect %s materials" },
	{ "crumbs", "Easy", "collect", "crumbs", 500, "Collect %s Crumbs" },
	{ "honeydew", "Easy", "collect", "honeydew", 500, "Collect %s Honeydew" },
	{ "chambers", "Easy", "build", "chamber", 5, "Dig %s chambers" },
	{ "foragers", "Easy", "build", "forager", 5, "Build %s forager sites" },
	{ "barracks", "Easy", "build", "barracks", 2, "Build %s barracks" },
	{ "decor", "Easy", "build", "decor", 3, "Place %s decorations" },
	{ "kills_s", "Easy", "kill", false, 25, "Defeat %s enemy units" },
	{ "kills_m", "Medium", "kill", false, 150, "Defeat %s enemy units" },
	{ "kills_xl", "Insane", "kill", false, 2500, "Defeat %s enemy units" },
	{ "camp", "Easy", "capture", "TwigCamp", 1, "Capture a Twig Camp" },
	{ "capture", "Medium", "capture", false, 4, "Capture %s territories" },
	{ "lab", "Medium", "capture", "FlowerLab", 1, "Capture a Flower Lab" },
	{ "picnic", "Hard", "capture", "Picnic", 1, "Capture the Picnic" },
	{ "hold", "Hard", "hold", "Picnic", 300, "Hold the Picnic for 5 minutes" },
	{ "home", "Hard", "capture", "Home", 1, "Capture another colony's home mound" },
	{ "earn", "Medium", "earn", false, 1000000, "Earn %s Sugar" },
	{ "earn_s", "Easy", "earn", false, 25000, "Earn %s Sugar" },
	{ "spend", "Easy", "buy", false, 10, "Buy %s items from the shop" },
	{ "research", "Medium", "research", false, 2, "Finish %s research projects" },
	{ "play", "Medium", "play", false, 1800, "Play for 30 minutes" },
	{ "ally", "Hard", "allied", false, 1800, "Stay allied for 30 minutes" },
	{ "boss", "Hard", "bossDamage", false, 25000, "Deal %s damage to a boss" },
}
for i, r in rows do
	local def: Types.QuestDef = {
		id = r[1],
		difficulty = r[2],
		metric = r[3],
		filter = r[4] or nil,
		target = r[5],
		text = r[6],
		amber = (AMBER :: any)[r[2]],
	}
	Quests.list[i] = def
	Quests.byId[def.id] = def
end
-- Every QUEST_TIER_SIZE claimed quests, over any number of days: 25 Amber, 3 times, then a crafted building, then again.
Quests.pattern = { "Easy", "Easy", "Medium", "Medium", "Hard", "Insane" } -- difficulty of each daily slot; repeats
Quests.tiers =
	{ { amber = 25 }, { amber = 25 }, { amber = 25 }, { building = "elder_marker" } } :: { { amber: number?, building: string? } }
return Quests
