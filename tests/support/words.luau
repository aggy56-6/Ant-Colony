-- Everything the game can say to a player in passing, at its longest: for checking that all of it can be read.
-- `shared(path)` requires a shared module, `Facts` is the client's.
local Words = {}

Words.PLAYER = "Commander_Longshanks" -- as long as a display name can be
Words.COLONY = "Grand Marble Kingdom" -- 20 letters, as many as fit in a name
Words.LOTS = 999.9e15 -- "999.9Qa"

-- Every step of the tutorial, asked from the game itself, with a colony much larger than a beginner's.
function Words.steps(shared, Facts)
	local Territories = shared("Config/Territories")
	local function me(change)
		local state = {
			buildings = {},
			inventory = {},
			materials = {},
			armies = {},
			claims = { welcome = true },
			stats = { earn = 100 },
			settings = {},
			sugar = 1e6,
			derived = {
				output = {},
				diggers = 188,
				soldiers = 188,
				soldierCap = 1888,
				conquerCap = 188,
				workers = 1888,
				jobs = 0,
			},
			research = { done = {} },
			trial = { score = 0 },
			minigames = { best = {} },
			shop = {
				items = {
					{ id = "crumb_pile", stock = 1 },
					{ id = "seed_cache", stock = 1 },
					{ id = "egg_chamber", stock = 1 },
					{ id = "soldier_den", stock = 1 },
				},
			},
		}
		change(state)
		return state
	end
	local function built(state, ...)
		for i, id in { ... } do
			state.buildings[id .. i] = { id = id, built = true }
			state.derived.output[id .. i] = if id == "crumb_pile" then {} else nil
		end
	end
	local function army(state)
		built(state, "crumb_pile", "crumb_pile", "soldier_den", "soldier_den")
	end
	local held = {}
	for id, def in Territories.byId do
		held[id] = { owner = nil, progress = 0 }
	end
	local list, seen = {}, {}
	local function ask(change, progress)
		held.twig_1.progress = progress or 0
		local step = Facts.tutorial(me(change), { territories = held }, "1")
		if step and not seen[step.text] then
			seen[step.text] = true
			table.insert(list, step)
		end
	end
	local function first(s) -- nothing sold yet
		s.stats.earn = 0
		built(s, "crumb_pile")
	end
	for _, id in { "crumb_pile", "" } do
		ask(function(s)
			s.inventory[id] = 1
		end)
	end
	ask(function(s)
		s.sugar = 0
	end)
	ask(function(s)
		s.buildings.a, s.stats.earn = { id = "crumb_pile" }, 0
	end)
	for read = 0, 10, 10 do
		for _, chamber in { "", "egg_chamber" } do
			ask(function(s)
				first(s)
				s.derived.workers, s.settings.tutorial, s.inventory[chamber] = 0, read, 1
			end)
		end
	end
	ask(function(s)
		first(s)
		s.derived.workers, s.buildings.c = 0, { id = "egg_chamber" }
	end)
	ask(first)
	ask(function(s)
		first(s)
		s.materials.crumbs = 5
	end)
	ask(function(s)
		built(s, "crumb_pile")
		s.claims = {}
	end)
	for read = 0, 20, 20 do
		for _, den in { "", "soldier_den" } do
			ask(function(s)
				built(s, "crumb_pile")
				s.settings.tutorial, s.inventory[den] = read, 1
			end)
		end
	end
	for progress = 0, 2 do
		held.twig_1.contested = progress == 2
		ask(function(s)
			army(s)
			s.armies["1"] = { target = "twig_1" }
		end, math.min(1, progress))
	end
	ask(function(s)
		army(s)
		s.derived.soldiers = 0
	end)
	ask(army)
	for _, spare in { "", "crumb_pile", "seed_cache" } do
		for read = 0, 30, 30 do
			ask(function(s)
				army(s)
				s.stats.capture, s.settings.tutorial, s.inventory[spare] = 1, read, 1
			end)
			ask(function(s)
				built(s, "crumb_pile", "soldier_den")
				s.stats.capture, s.settings.tutorial, s.inventory[spare] = 1, read, 1
			end)
		end
	end
	ask(function(s)
		army(s)
		built(s, "crumb_pile", "crumb_pile", "crumb_pile")
		s.stats.capture, s.settings.tutorial = 1, 30
	end)
	return list
end

-- What a {expression} in a sentence may become. The first pattern that is found in it counts.
local FILL = {
	{ "ways", "the Long Watch instinct or the Night Shift pass" },
	{ "Clock", "23h 59m" },
	{ "Format.time", "23h 59m" },
	{ "NAME_MIN", "3" },
	{ "MAX", "20" },
	{ "Format.short", "999.9Qa" },
	{ "Facts.payback", "999.9Qa Sugar" },
	{ "Units", "Bombardier Beetle" },
	{ "Buildings", "Golden Honeypot Vault" },
	{ "Materials", "Bottled Dreams" },
	{ "Mutations", "Dewkissed" },
	{ "Research", "Instinctive Conquest" },
	{ "Territories", "Marble Garrison" },
	{ "target.name", "Marble Garrison" },
	{ "ownerName", Words.PLAYER },
	{ "data.from", Words.PLAYER },
	{ "%f[%w]s%.name", Words.COLONY },
	{ "perk", "Common Stores" },
	{ "lead", ", led by an elite Bombardier Beetle" },
	{ "moreLand", "Press G to buy more land" },
	{ "%.name", "Golden Honeypot Vault" },
	{ "what", "88x Golden Honeypot Vault" },
	{ "text", "88x Golden Honeypot Vault" },
	{ "", "888" },
}
local function filled(sentence)
	return (
		sentence:gsub("%b{}", function(expression)
			for _, rule in FILL do
				if expression:find(rule[1]) then
					return rule[2]
				end
			end
			return ""
		end)
	)
end
Words.filled = filled

-- Every sentence written straight into a toast, and every reason the server gives for a no. `read(path)` = the source.
function Words.toasts(files, read)
	local list, seen = {}, {}
	local function add(sentence)
		local text = filled(sentence)
		if #text > 3 and not seen[text] then
			seen[text] = true
			table.insert(list, text)
		end
	end
	for _, path in files do
		local source = read(path)
		for _, quote in { '"', "`" } do
			if path:find("server") then
				for sentence in source:gmatch(`return false, {quote}([^{quote}\n]+){quote}`) do
					add(sentence)
				end
			end
			for call in source:gmatch("toast[%w:]*(%b())") do
				for sentence in call:gmatch(`{quote}([^{quote}\n]+){quote}`) do
					if sentence:find(" ") then
						add(sentence)
					end
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return #a > #b
	end)
	return list
end
return Words
