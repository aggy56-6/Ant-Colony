--!strict
-- Utility buildings, auras and decorations.
local Types = require(script.Parent.Parent.Types)
local Mutations = require(script.Parent.Mutations)
type Def = Types.BuildingDef
local BEST = Mutations.list[#Mutations.list]

local list: { Def } = {}
local function special(def: any)
	def.kind = "special"
	def.shop = if def.shop == nil then def.cost > 0 else def.shop
	def.order = #list + 1
	table.insert(list, def :: Def)
end
local function decor(
	id: string,
	name: string,
	cost: number,
	w: number,
	d: number,
	desc: string,
	amber: number?
)
	table.insert(
		list,
		{
			id = id,
			name = name,
			desc = desc,
			kind = "decor",
			rarity = if amber then "Rare" else "Common",
			order = 100 + #list,
			cost = if amber then 0 else cost,
			amber = amber,
			shop = amber == nil,
			buildTime = 0,
			size = { w, d },
		} :: Def
	)
end

-- stylua: ignore start
special({ id = "digger_den", name = "Digger Den", rarity = "Uncommon", cost = 10000, dearer = 100, buildTime = 0, size = { 6, 6 }, limit = 3,
	desc = "Gives you one more digger.", modifiers = { { stat = "diggers", op = "add", value = 1 } } })
special({ id = "tunnel_school", name = "Tunnel School", rarity = "Epic", cost = 0, amber = 500, buildTime = 600, size = { 7, 7 }, limit = 1,
	desc = "Gives you two more diggers.", modifiers = { { stat = "diggers", op = "add", value = 2 } } })
special({ id = "granary", name = "Granary", rarity = "Rare", cost = 50000, buildTime = 225, size = { 8, 8 }, limit = 4, tag = "storage",
	desc = "Room for more goods, and one tap collects from all foragers in reach.", aura = { radius = 14, stat = "collect", pct = 0 } })
special({ id = "scent_marker_work", name = "Forage Marker", rarity = "Rare", cost = 100000, buildTime = 600, size = { 4, 4 }, limit = 6,
	desc = "Foragers nearby work 10% faster.", aura = { radius = 12, stat = "forage.rate", pct = 0.1 } })
special({ id = "scent_marker_war", name = "War Marker", rarity = "Rare", cost = 100000, buildTime = 600, size = { 4, 4 }, limit = 6,
	desc = "Soldiers from nearby hit 10% harder.", aura = { radius = 12, stat = "unit.damage", pct = 0.1 } })
special({ id = "scent_marker_shell", name = "Shell Marker", rarity = "Epic", cost = 2500000, buildTime = 1800, size = { 4, 4 }, limit = 6,
	desc = "Soldiers from nearby are 10% tougher.", aura = { radius = 12, stat = "unit.hp", pct = 0.1 } })
special({ id = "elder_marker", name = "Elder Marker", rarity = "Mythic", cost = 0, buildTime = 900, size = { 5, 5 }, limit = 4, shop = false,
	desc = "Foragers nearby work 20% faster.", aura = { radius = 14, stat = "forage.rate", pct = 0.2 } })
special({ id = "tinker_burrow", name = "Tinker Burrow", rarity = "Epic", cost = 250000, buildTime = 900, size = { 8, 7 }, limit = 1, tag = "craft",
	requires = "tinkering", desc = "A workshop: turn goods and buildings into better buildings." })
special({ id = "queens_court", name = "Queen's Court", rarity = "Legendary", cost = 0, buildTime = 20, size = { 10, 10 }, limit = 1, keep = true, tag = "queens",
	requires = "royal_court", desc = "Queens visit you here. Give one a crown and she helps your whole colony!" })
special({ id = "market_runner", name = "Market Runner Post", rarity = "Legendary", cost = 5000000, buildTime = 1800, size = { 7, 6 }, limit = 1, tag = "autobuy",
	requires = "auto_buy", desc = "Buys the buildings you choose as soon as the shop has them." })
special({ id = "war_table", name = "War Table", rarity = "Legendary", cost = 10000000, buildTime = 900, size = { 8, 8 }, limit = 1, tag = "command",
	requires = "war_table", desc = "See the whole yard from above and send your armies from there." })
special({ id = "thinking_moss", name = "Thinking Moss", rarity = "Epic", cost = 0, amber = 125, buildTime = 900, size = { 5, 5 }, limit = 6,
	desc = "You learn skills 6% faster.", modifiers = { { stat = "research.speed", op = "pct", value = 0.06 } } })
special({ id = "amber_seep", name = "Amber Seep", rarity = "Legendary", cost = 0, amber = 150, buildTime = 900, size = { 7, 7 }, limit = 2, tag = "amber",
	desc = "Gives you 10 Amber every 30 minutes. Fills up to 40 while you are away." })
special({ id = "swap_post", name = "Swap Post", rarity = "Rare", cost = 0, amber = 180, buildTime = 600, size = { 6, 6 }, limit = 1, tag = "trade",
	desc = "Send goods to an ally. A moth brings them." })
special({ id = "mutation_pool", name = "Mutation Pool", rarity = "Mythic", cost = 25000000, buildTime = 21600, size = { 8, 8 }, limit = 2, tag = "mutate",
	desc = `Changes buildings nearby for good: up to {BEST.mult}x the goods or {math.round((BEST.soldiers - 1) * 100)}% stronger soldiers!`, aura = { radius = 12, stat = "mutate", pct = 0.02 } })
special({ id = "thorn_wall", name = "Thorn Tower", rarity = "Rare", cost = 60000, buildTime = 300, size = { 4, 4 }, limit = 8, tag = "turret",
	desc = "Hits enemies near your mound." })
special({ id = "resin_dome", name = "Resin Dome", rarity = "Mythic", cost = 0, buildTime = 7200, size = { 9, 9 }, limit = 1, shop = false,
	desc = "Soldiers from nearby are 25% tougher.", aura = { radius = 20, stat = "unit.hp", pct = 0.25 } })
special({ id = "council_hill", name = "Council Hill", rarity = "Epic", cost = 250000, buildTime = 900, size = { 9, 9 }, limit = 1, tag = "supercolony",
	requires = "council", desc = "Where colonies meet. Found your own clan here." })
-- only the reward calendar gives this one away, a new one each week, and they add up
special({ id = "rainbow_falls", name = "Rainbow Falls", rarity = "Mythic", cost = 0, buildTime = 600, size = { 9, 9 }, limit = 3, shop = false,
	desc = "All your foragers, everywhere, work 20% faster.", modifiers = { { stat = "forage.rate", op = "pct", value = 0.2 } } })
-- upgraded foragers, made in the Tinker Burrow. They keep the crew of what they are made of
special({ id = "golden_vault", name = "Golden Honeypot Vault", rarity = "Legendary", cost = 0, buildTime = 3600, size = { 8, 8 }, shop = false,
	desc = "Triple the honey.", material = "honey", rate = 18, jobs = 40 })
special({ id = "royal_vat", name = "Imperial Jelly Vat", rarity = "Mythic", cost = 0, buildTime = 7200, size = { 9, 8 }, shop = false,
	desc = "Twice the jelly.", material = "jelly", rate = 24, jobs = 120 })
special({ id = "grand_archive", name = "Grand Spore Archive", rarity = "Mythic", cost = 0, buildTime = 9000, size = { 9, 9 }, shop = false,
	desc = "Twice the spores.", material = "spores", rate = 32, jobs = 160 })

decor("clover", "Clover Patch", 200, 2, 2, "Might have four leaves.")
decor("dirt_path", "Dirt Path", 200, 2, 2, "Pressed flat by many small feet.")
decor("grass_tuft", "Grass Tuft", 200, 2, 2, "A small jungle.")
decor("toadstool", "Toadstool", 1000, 3, 3, "Decorative. Do not eat.")
decor("pebble_lamp", "Glow Pebble", 2500, 2, 2, "Lights the way home.")
decor("daisy", "Daisy", 5000, 3, 3, "Taller than anything you own.")
decor("bottle_cap", "Bottle Cap Plaza", 20000, 6, 6, "A shiny relic from the giants.")
decor("snail_shell", "Snail Shell", 0, 4, 4, "Vacant. Lovely acoustics.", 25)
decor("lost_marble", "Lost Marble", 0, 4, 4, "A whole galaxy in glass.", 60)
decor("queen_statue", "Queen Statue", 0, 6, 6, "Everyone salutes on the way past.", 100)
-- stylua: ignore end

return list
