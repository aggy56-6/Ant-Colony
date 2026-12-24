-- The pure rules behind the interface: hints, hotbar order, badges.
local Harness = require("../harness")

local function setup()
	local h = Harness.new()
	local env = h:env("client", h:join("Maple", 7))
	local Facts = h:find("StarterPlayer/StarterPlayerScripts/Client/UI/Facts", env)
	local me = {
		sugar = 500,
		settings = {},
		inventory = { crumb_pile = 2, sentry_mound = 1 },
		buildings = {
			["1"] = { id = "egg_chamber", built = true },
			["2"] = { id = "egg_chamber", built = true },
		},
		materials = {},
		stats = {},
		claims = {},
		armies = {},
		research = { done = {}, active = {} },
		quests = { slots = {} },
		derived = {
			output = {},
			soldiers = 0,
			soldierCap = 20,
			power = 632,
			diggers = 5,
			conquerCap = 7,
			workers = 8,
			researchSlots = 1,
		},
	}
	local world =
		{ territories = { twig_1 = { progress = 0 } }, plots = { ["1"] = { owner = "7" } }, event = {} }
	return Facts, me, world, h, env
end

return {
	["the odds shown for wild land match what a siege needs, and the guards are listed once each"] = function(
		t
	)
		local h = Harness.new()
		local env = h:env("client", h:join("Maple", 7))
		local Facts = h:find("StarterPlayer/StarterPlayerScripts/Client/UI/Facts", env)
		local function shared(path)
			return h:shared(path, env)
		end
		local kinds = shared("Config/Territories").kinds
		local function odds(power, kind, guards)
			return Facts.odds({ derived = { power = power } }, kinds[kind], guards).level
		end
		t.eq(
			{ odds(152, "TwigCamp"), odds(152, "PebbleGarrison") },
			{ "good", "bad" },
			"right after the tutorial"
		)
		t.eq({ odds(632, "PebbleGarrison"), odds(632, "StumpFort") }, { "even", "bad" }, "in the first hour")
		t.eq(odds(35000, "StumpFort"), "good")
		local mine = shared("Logic/Lineup").garrison(kinds.Picnic, 35000, 0.5)
		t.eq(odds(35000, "Picnic", mine), "even", "never easy, not even for the strongest")
		t.eq(odds(10000, "Picnic", mine), "bad")
		local total, seen = 0, {}
		for _, guard in Facts.guards(mine) do
			t.ok(not seen[guard.unit.id])
			seen[guard.unit.id] = true
			total += guard.count
		end
		t.eq(total, 16)
	end,
	["the first-minutes hints follow what the player has done"] = function(t)
		local Facts, me, world, h = setup()
		local function step()
			local s = Facts.tutorial(me, world, "1")
			return s and s.key
		end
		-- a lesson stays until it is read, and points at its own counter
		local function learn(about, ...)
			local s = Facts.tutorial(me, world, "1")
			t.eq(s.key, "learn_" .. about)
			t.eq(s.point, "count:" .. about)
			for _, part in { ... } do
				t.ok(s.text:find(part, 1, true), `"{s.text}" says {part}`)
			end
			t.ok(s.lesson > (me.settings.tutorial or 0) and s.lesson < Facts.TUTORIAL_DONE)
			me.settings.tutorial = s.lesson
		end
		t.eq(step(), "place")
		me.inventory.crumb_pile = 1
		me.buildings["3"] = { id = "crumb_pile" }
		t.eq(step(), "dig")
		me.buildings["3"].built = true
		me.derived.output["3"] = 0.6
		t.eq(step(), "collect")
		me.materials.crumbs = 40
		t.eq(step(), "sell")
		me.materials, me.stats.earn = {}, 60
		t.eq(step(), "gift")
		me.claims.welcome = true
		me.inventory.soldier_den = 1
		t.eq(step(), "barracks")
		t.eq(Facts.tutorial(me, world, "1").place, "soldier_den", "the one that wins the first battle")
		me.inventory = {}
		t.eq(step(), "buyBarracks", "sold it")
		me.inventory = { crumb_pile = 1 }
		me.buildings["6"] = { id = "soldier_den" }
		learn("diggers", "5")
		t.eq(step(), "place2")
		me.inventory = {}
		t.eq(step(), "hatch")
		me.derived.soldiers = 2
		learn("soldiers", "20")
		t.eq(step(), "camp")
		me.armies["1"] = { target = "twig_1" }
		t.eq(step(), "march")
		world.territories.twig_1.owner, me.stats.capture = "7", 1
		learn("conquered", "+10 workers", "7")
		learn("workers", "8", "chambers")
		t.eq(step(), "chamber")
		me.inventory.egg_chamber = 1
		t.eq(step(), "placeChamber", "bought but still in the stash")
		local Buildings = h:shared("Config/Buildings")
		local text = Facts.tutorial(me, world, "1").text
		t.ok(text:find(`+{Buildings.get("egg_chamber").workers} workers`, 1, true), text)
		me.inventory.egg_chamber = nil
		me.buildings["5"] = { id = "egg_chamber" }
		t.eq(step(), "done")
		world.territories.twig_1.owner, me.stats.capture = nil, 1
		t.eq(step(), "done", "losing the camp later does not take anyone back")
		me.settings.tutorial = Facts.TUTORIAL_DONE
		t.eq(step(), nil)
	end,

	["someone who sold their crumb piles is told to buy one"] = function(t)
		local Facts, me, world = setup()
		me.inventory = {}
		local step = Facts.tutorial(me, world, "1")
		t.eq(step.key, "buyForager")
		t.eq(step.open, "shop")
	end,

	["hotbar shows pins in order, then the dearest buildings"] = function(t)
		local Facts, me = setup()
		me.inventory = { crumb_pile = 2, sentry_mound = 1, soldier_den = 1, seed_cache = 1 }
		t.eq(Facts.hotbar(me, 2)[1], "soldier_den")
		me.settings = { pin4 = "", pin5 = "crumb_pile", pin6 = "toadstool" }
		local bar = Facts.hotbar(me, 3)
		t.eq(#bar, 3)
		t.eq(bar[1], "crumb_pile", "pinned first")
		t.eq(bar[2], "soldier_den", "a pin that ran out is skipped")
	end,

	["research badge needs a free slot, sugar and the earlier instincts"] = function(t)
		local Facts, me, _, h, env = setup()
		local Research = h:shared("Config/Research", env)
		me.sugar = 0
		t.eq(Facts.researchReady(me), 0)
		me.sugar = math.huge
		local open = Facts.researchReady(me)
		t.ok(open > 0)
		local first, later
		for _, def in Research.list do
			first = first or (#def.requires == 0 and def)
			later = later or (#def.requires > 0 and def)
		end
		t.eq(Facts.researchState(me, first), "ready")
		t.eq(Facts.researchState(me, later), "locked")
		me.research.active[first.id] = 1
		t.eq(Facts.researchState(me, first), "active")
		t.eq(Facts.researchReady(me), 0, "slot taken")
		me.research = { done = { [first.id] = true }, active = {} }
		t.eq(Facts.researchState(me, first), "done")
	end,

	["diggers: how many are free, and where more come from once every den is dug"] = function(t)
		local Facts, me, _, h, env = setup()
		local function shared(path)
			return h:shared(path, env)
		end
		me.queens = { owned = {} }
		t.eq(Facts.diggers({ diggers = 11, diggersBusy = 9 }), "Diggers: 11, 2 free")
		local den = shared("Config/Buildings").get("digger_den")
		me.inventory = { digger_den = den.limit }
		local ways = Facts.others(me, den)
		t.ok(ways:find("More Shovels", 1, true) and ways:find("Tunnel School", 1, true), ways)
		t.eq(Facts.others(me, shared("Config/Buildings").get("granary")), nil, "nothing else to say")
	end,
	["the Workers counter says whether hands are missing, and what helps"] = function(t)
		local Facts, me = setup()
		me.derived.workers, me.derived.jobs, me.derived.employed = 8, 0, 0
		local text, short = Facts.workforce(me)
		t.eq(text, "Workers: 8, 8 free")
		t.eq(short, false)
		me.derived.jobs, me.derived.employed = 6, 6
		text, short = Facts.workforce(me)
		t.eq(text, "Workers: 8, 2 free")
		t.eq(short, false)
		me.derived.jobs, me.derived.employed = 12, 8
		local words
		text, short, words = Facts.workforce(me)
		t.eq(text, "Workers: 8, 4 needed")
		t.ok(short)
		t.ok(words:find("chambers", 1, true), words)
	end,

	["crews, granary stock and what a chamber is good for"] = function(t)
		local Facts, me, _, h = setup()
		me.buildings["3"] = { id = "berry_patch", built = true }
		local Buildings = h:shared("Config/Buildings")
		local wanted = Buildings.get("berry_patch").jobs
		local crew, jobs = Facts.crew(me, "3")
		t.eq(crew, 0)
		t.eq(jobs, wanted, "known before the server has said a word")
		me.derived.output["3"] = { rate = 1, cap = 9, crew = 2, jobs = 5 }
		crew, jobs = Facts.crew(me, "3")
		t.eq(crew, 2)
		t.eq(jobs, 5)
		t.eq(Facts.fills(Buildings.get("crumb_pile").jobs * 2), ", fills 2 Crumb Piles")
		t.eq(Facts.fills(0), "")
		local list, total = Facts.granary({ goods = { crumbs = 5, berry = 40, honey = 0.4 } })
		t.eq(#list, 2, "nothing to show for less than one")
		t.eq(list[1].id, "berry", "the most first")
		t.eq(total, 45)
		t.eq(#Facts.granary({}), 0)
		t.eq(Facts.raises(me, "storage.cap").id, "granary_2", "research makes it bigger")
		me.research.done.granary_2 = true
		t.eq(Facts.raises(me, "storage.cap").id, "granary_3")
		me.research.done.granary_3 = true
		t.eq(Facts.raises(me, "storage.cap"), nil, "until all of it is learned")
		t.eq(Facts.fill(3200, 8000), { text = "3.2K/8K", share = 0.4, level = "ok" })
		t.eq(Facts.fill(6400, 8000).level, "near")
		t.eq(Facts.fill(9000, 8000), { text = "Full! 9K", share = 1, level = "full" })
		me.derived.carry, me.materials = { crumbs = 360, berry = 720 }, { crumbs = 100 }
		t.eq(Facts.stash(me).text, "100/1.08K")
		me.materials.crumbs = 360
		t.eq(Facts.stash(me).text, "Crumbs full!")
		t.eq(Facts.stash(me).level, "near")
		t.eq(Facts.carried(me, "crumbs").level, "full")
		me.materials.berry = 720
		t.eq(Facts.stash(me), { text = "Stash full!", share = 1, level = "full" })
		me.materials.berry, me.materials.honey = 700, 720
		t.eq(Facts.stash(me).text, "2 goods full!", "goods from elsewhere count")
	end,

	["research can join the queue once everything before it is done, running or in line"] = function(t)
		local Facts, me, _, h, env = setup()
		local Research = h:shared("Config/Research", env)
		local a, b, c = Research.byId.swarm_1, Research.byId.swarm_2, Research.byId.swarm_3
		t.eq(#Facts.queue(me), 0, "a save without a queue is fine")
		t.ok(Facts.canQueue(me, a))
		t.eq(Facts.canQueue(me, b), false)
		me.research.active[a.id] = 1
		t.eq(Facts.canQueue(me, a), false, "already being learned")
		t.ok(Facts.canQueue(me, b))
		me.research.queue = { b.id }
		t.eq(Facts.canQueue(me, b), false, "already in line")
		t.ok(Facts.canQueue(me, c))
		me.sugar = 0
		t.eq(Facts.queueWaits(me), false, "the slot is taken")
		me.research.active, me.research.done = {}, { [a.id] = true }
		t.ok(Facts.queueWaits(me), "only Sugar is missing")
		me.sugar = math.huge
		t.eq(Facts.queueWaits(me), false)
	end,

	["every picture the interface asks for exists"] = function(t)
		local Facts, _, _, h, env = setup()
		local Icons = h:find("StarterPlayer/StarterPlayerScripts/Client/UI/Icons", env)
		for _, m in h:shared("Config/Materials", env).list do
			t.ok(Icons.has("m:" .. m.id), "no icon for " .. m.id)
		end
		for _, def in h:shared("Config/Buildings", env).list do
			for _, fact in Facts.building(def) do
				t.ok(Icons.has(fact.icon), `{def.id}: no icon {fact.icon}`)
				t.ok(fact.text ~= "", def.id)
			end
		end
	end,
}
