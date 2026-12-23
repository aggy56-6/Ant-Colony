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
