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
		trial = { score = 0 },
		minigames = { best = {} },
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
		me.buildings = {}
		me.inventory = { crumb_pile = 1, egg_chamber = 1, sentry_mound = 1 }
		me.shop = { items = { { id = "crumb_pile", stock = 3 }, { id = "seed_cache", stock = 3 } } }
		me.derived.workers, me.derived.jobs = 0, 0
		t.eq(step(), "place")
		me.inventory.crumb_pile = nil
		me.buildings["3"] = { id = "crumb_pile" }
		t.eq(step(), "dig")
		me.buildings["3"].built = true
		me.derived.output["3"] = { rate = 0 }
		t.eq(step(), "still")
		local ask = Facts.tutorial(me, world, "1")
		t.eq({ ask.answer, ask.building }, { "chamber", "3" })
		for _, kind in Facts.kinds do
			t.ok(kind.id == ask.answer or kind.wrong.still, `{kind.id} is explained`)
			t.ok(kind.id == "barracks" or kind.wrong.whichArmy, `{kind.id} is explained`)
		end
		me.settings.tutorial = ask.lesson
		t.eq(step(), "placeChamber")
		me.inventory.egg_chamber = nil
		me.buildings["4"] = { id = "egg_chamber" }
		t.eq(step(), "digChamber")
		me.buildings["4"].built, me.derived.workers, me.derived.jobs = true, 4, 2
		t.eq(step(), "collect")
		me.materials.crumbs = 40
		t.eq(step(), "sell")
		me.materials, me.stats.earn = {}, 60
		t.eq(step(), "gift")
		me.claims.welcome = true
		me.inventory.soldier_den = 1
		t.eq(step(), "whichArmy")
		t.eq(Facts.tutorial(me, world, "1").answer, "barracks")
		me.settings.tutorial = 20
		t.eq(step(), "barracks")
		t.eq(Facts.tutorial(me, world, "1").place, "soldier_den", "the one that wins the first battle")
		me.inventory = {}
		t.eq(step(), "give", "sold it, and the shop has none")
		me.shop.items[3] = { id = "sentry_mound", stock = 1 }
		t.eq(step(), "buyBarracks")
		me.buildings["6"] = { id = "soldier_den" }
		me.inventory = { crumb_pile = 1 }
		t.eq(step(), "hatch")
		me.derived.soldiers = 2
		t.eq(step(), "camp")
		me.armies["1"] = { target = "twig_1" }
		t.eq(step(), "march")
		t.eq(Facts.tutorial(me, world, "1").action, "Watch!")
		me.derived.soldiers = 0
		t.eq(step(), "hatch", "all fell: wait for the next ones")
		me.derived.soldiers = 1
		t.eq(step(), "march", "who go there by themselves")
		world.territories.twig_1.owner, me.stats.capture = "7", 1
		me.derived.workers = 14
		local camp = Facts.tutorial(me, world, "1")
		t.eq({ camp.key, camp.point }, { "learn_conquered", "count:workers" })
		t.ok(camp.text:find("10 more workers! 12 have no job", 1, true), camp.text)
		me.settings.tutorial = camp.lesson
		t.eq(step(), "placeNext", "has one to spare")
		me.inventory = {}
		t.eq(step(), "buyNext")
		t.ok(Facts.tutorial(me, world, "1").text:find("12 workers", 1, true), "who are free")
		t.eq(Facts.tutorial(me, world, "1").buy, "seed_cache")
		me.sugar = 0
		t.eq(step(), "power", "no Sugar, no shopping")
		t.ok(Facts.tutorial(me, world, "1").text:find(`Reach {h:shared("Config/Minigames").POWER}`, 1, true))
		me.settings.tutorial = Facts.tutorial(me, world, "1").lesson
		t.eq(step(), "help", "and where Help is")
		me.settings.tutorial = Facts.tutorial(me, world, "1").lesson
		t.eq(step(), "done")
		t.ok(Facts.tutorial(me, world, "1").text:find("Prestige!", 1, true), "what the game is about")
		me.stats.power = aim
		t.eq(Facts.tutorial(me, world, "1").text:find("Power", 1, true), nil, "reached already")
		me.sugar, me.inventory.seed_cache = 500, 1
		t.eq(step(), "placeNext", "bought but still in the stash")
		me.inventory.seed_cache = nil
		me.buildings["8"] = { id = "seed_cache" }
		t.eq(step(), "done")
		world.territories.twig_1.owner, me.stats.capture = nil, 1
		t.eq(step(), "done", "losing the camp later does not take anyone back")
		me.settings.tutorial = Facts.TUTORIAL_DONE
		t.eq(step(), nil)
		h:assertClean()
	end,
	["the rest of the interface comes with the first goals, or with time"] = function(t)
		local Facts, me = setup()
		me.stats.play = 200
		t.eq(Facts.met(me), 9)
		me.claims.goal_foragers_4 = true
		t.eq(Facts.met(me), 10)
		me.claims.goal_learn_1 = true
		t.eq(Facts.met(me), 11)
		me.claims = {}
		me.stats.play = 600
		t.eq(Facts.met(me), 11)
		me.stats.play = 3600
		t.eq(Facts.met(me), Facts.WHOLE, "a colony from before the goals has it all")
	end,
	["a save from the old tutorial goes on from wherever it stopped"] = function(t)
		local Facts, me, world = setup() -- its two chambers stand from the start
		me.shop = { items = { { id = "seed_cache", stock = 3 } } }
		me.derived.workers, me.derived.jobs = 8, 2
		local function step()
			return Facts.tutorial(me, world, "1").key
		end
		me.buildings["3"] = { id = "crumb_pile", built = true }
		me.derived.output["3"] = { rate = 0.6 }
		t.eq(step(), "collect", "nobody stands still there")
		me.stats.earn, me.claims.welcome = 60, true
		for read = 0, 90, 10 do
			me.settings.tutorial = read
			t.eq(step(), if read < 20 then "whichArmy" else "barracks")
		end
		me.buildings["4"], me.inventory.crumb_pile = { id = "soldier_den", built = true }, 1
		me.derived.soldiers, me.stats.capture = 2, 1
		for read = 0, 90, 10 do
			me.settings.tutorial = read
			t.eq(step(), if read < 30 then "learn_conquered" else "placeNext")
		end
	end,
	["someone who sold their crumb piles is told to buy one"] = function(t)
		local Facts, me, world = setup()
		me.inventory = {}
		me.shop = { items = { { id = "crumb_pile", stock = 2 } } }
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
		local Facts, me, _, h, env = setup()
		me.derived.workers, me.derived.jobs, me.derived.employed = 8, 0, 0
		me.derived.workerCap, me.derived.workerMult = 150, 1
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
		t.ok(words:find("need 4 more workers. Build a chamber!", 1, true), words)
		me.buildings = { ["3"] = { id = "berry_patch", built = true } }
		me.derived.output = { ["3"] = { rate = 1, cap = 9, crew = 8, jobs = 12 } }
		local nook = h:shared("Config/Buildings", env).get("larva_nook")
		t.eq(Facts.chamber(me, nook), "+4 workers: 50% more goods", "all four find a job")
		me.derived.workerCap = 8
		t.eq(Facts.chamber(me, nook), "+4 workers. No room! Learn Cosier Chambers")
		text, short, words = Facts.workforce(me)
		t.ok(words:find("Learn Cosier Chambers", 1, true), words)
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
	["mutations are told in plain words and in the building's own numbers, all from Config"] = function(t)
		local Facts, me, _, h = setup()
		local Mutations, Buildings = h:shared("Config/Mutations"), h:shared("Config/Buildings")
		local all, gilded = 0, Mutations.byId.gilded
		for _, m in Mutations.list do
			all += Facts.mutationChance(m)
		end
		t.near(all, 1, 1e-9)
		local pile, den = Buildings.get("crumb_pile"), Buildings.get("soldier_den")
		t.eq(Facts.mutated(pile, gilded), `Gilded: makes {gilded.mult}x the goods`)
		t.eq(
			Facts.mutated(den, gilded),
			`Gilded: soldiers {math.round((gilded.soldiers - 1) * 100)}% stronger`
		)
		me.buildings = {
			["1"] = { id = "mutation_pool", x = 10, z = 10, rot = 0, built = true },
			["2"] = { id = "crumb_pile", x = 20, z = 10, rot = 0, built = true },
			["3"] = { id = "soldier_den", x = 10, z = 20, rot = 0, built = true, mutation = "gilded" },
			["4"] = { id = "crumb_pile", x = 80, z = 80, rot = 0, built = true },
		}
		me.derived.output["2"] = { rate = 1, cap = 1, crew = 2, jobs = 2 }
		t.eq({ Facts.poolReach(me, "1") }, { 1, 1 })
		t.eq(Facts.mayMutate(me, "2"), "Mutation: 60 becomes 90, 120 or 180")
		t.eq(Facts.mayMutate(me, "3"), nil, "has one already")
		t.eq(Facts.mayMutate(me, "4"), nil, "too far")
	end,
}
