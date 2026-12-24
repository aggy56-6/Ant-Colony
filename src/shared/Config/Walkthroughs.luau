--!strict
-- "Show me how": short lessons after the tutorial, each at the moment a player first needs it. Every step says what it
-- is waiting for in the saved state, so a lesson can be left and taken up again and never gets out of order. Only the
-- client reads this; WalkController picks and runs them, Escort shows the steps.
local Types = require(script.Parent.Parent.Types)
local Buildings = require(script.Parent.Buildings)
local Game = require(script.Parent.Game)
local Queens = require(script.Parent.Queens)
local Research = require(script.Parent.Research)
local Spells = require(script.Parent.Spells)
local Territories = require(script.Parent.Territories)
local Court = require(script.Parent.Parent.Logic.Court)
local Economy = require(script.Parent.Parent.Logic.Economy)
local Grid = require(script.Parent.Parent.Logic.Grid)
local Lineup = require(script.Parent.Parent.Logic.Lineup)
local Prestige = require(script.Parent.Parent.Logic.Prestige)
local Format = require(script.Parent.Parent.Util.Format)

-- What a lesson looks at. `id` is the player's as an owner of land; `met` how much of the interface is there (Facts.met).
export type Look = {
	me: Types.PlayerState,
	world: Types.WorldState,
	slot: string,
	id: string,
	met: number,
	now: number,
}
type Text = string | (Look) -> string
-- What to do in a step comes from its fields: `action` a button on the card; `open` a window, reached by the button
-- `point`, where `press` is the thing to press; `buy` something in the shop; `place` a building; `building` one that is
-- being dug; `lead` a place in the yard to walk to.
export type Step = {
	key: string,
	text: Text,
	inside: Text?, -- other words once the window is open, or the mode is on
	icon: string,
	done: ((Look) -> boolean)?, -- without it, the step is done when its button or `deed` was
	once: boolean?, -- done for good as soon as it was done once
	deed: string?, -- what the player has to do, by the names Bridge.did sends
	action: string?,
	leave: boolean?, -- nothing more can be done now: the lesson ends here and is offered again when it can go on
	wait: number?, -- the card goes after so many seconds, and the lesson goes on when this is done
	open: string?,
	detail: ((Look) -> string?)?, -- what to show in that window: a tab, a skill, a place
	point: string?,
	press: ((Look) -> string)?,
	buy: ((Look) -> string?)?,
	tab: string?, -- page of the shop
	place: ((Look) -> string?)?,
	building: ((Look) -> string?)?,
	lead: ((Look) -> Vector3?)?,
	radius: number?, -- how close one has to get there
}
export type Walk = {
	id: string,
	code: string, -- one letter in the save: never reuse or change one
	ask: string, -- on the Help page
	why: Text, -- the invitation: what is in it for the player
	icon: string,
	fight: boolean?, -- goes on while there is fighting
	urgent: boolean?, -- does not wait its turn
	ready: (Look) -> boolean, -- the moment to offer it
	steps: { Step },
}

local Walkthroughs = {
	FIRST = 75, -- seconds after the tutorial, or after joining, before the first one
	GAP = 270, -- between the end of one and the next
	URGENT = 60, -- the same for an urgent one
	LATER = 600, -- after "Later"; it comes back once
	INVITE = 10, -- seconds until an invitation starts by itself
	CARD = 7, -- seconds the card of a waiting step stays
	-- settings
	NOW = "walk", -- letter of the lesson that is on and the number of its last step done by reading, e.g. "a4"
	DONE = "walksDone",
	PUT_OFF = "walksLater",
}

---------------------------------------------------------------- looking things up

local function size(map: { [any]: any }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end
local function first(map: { [string]: any }): string?
	local found: string? = nil
	for key in map do
		if not found or key < found then
			found = key
		end
	end
	return found
end
local function find(l: Look, test: (Types.BuildingDef, Types.Building) -> boolean): string?
	local found: string? = nil
	for uid, b in l.me.buildings do
		if test(Buildings.get(b.id), b) and (not found or uid < found) then
			found = uid
		end
	end
	return found
end
local function stands(l: Look, id: string): string?
	return find(l, function(def)
		return def.id == id
	end)
end
local function ready(l: Look, id: string): boolean
	return find(l, function(def, b)
		return def.id == id and b.built
	end) ~= nil
end
local function learned(l: Look, id: string): boolean
	return l.me.research.done[id] == true
end
local function stat(l: Look, name: string): number
	return l.me.stats[name] or 0
end
local function onShelf(l: Look, id: string): boolean
	local def = Buildings.get(id)
	for _, item in l.me.shop.items do
		if item.id == id and item.stock > 0 then
			return l.me.sugar >= def.cost and Economy.room(l.me, def) > 0
		end
	end
	return false
end
local function reads(what: string): (Look) -> string
	return function()
		return what
	end
end

---------------------------------------------------------------- steps that many lessons share

local function say(key: string, icon: string, text: Text, action: string?): Step
	return { key = key, icon = icon, text = text, action = action or "Next" }
end

-- Learning a skill: enough Sugar, the way to it, and the wait.
local function skill(id: string, what: string): (Step, Step, Step)
	local def = Research.byId[id]
	local function begun(l: Look): boolean
		return learned(l, id)
			or l.me.research.active[id] ~= nil
			or table.find(l.me.research.queue or {}, id) ~= nil
	end
	return {
		key = "save_" .. id,
		icon = "sugar",
		text = `You need {Format.short(def.cost)} Sugar for this. Sell more goods, then I will call you!`,
		action = "OK!",
		leave = true,
		done = function(l)
			return begun(l) or l.me.sugar >= def.cost
		end,
	}, {
		key = "learn_" .. id,
		icon = "research",
		text = "Your ants can learn new skills. Open Skills!",
		inside = `{def.name}: {what} Press the green button!`,
		open = "research",
		detail = reads(id),
		point = "menu:research",
		press = reads("learn:" .. id),
		done = begun,
	}, {
		key = "wait_" .. id,
		icon = "clock",
		text = `Your ants are learning. It takes {Format.time(def.time)}. Keep playing, I will call you!`,
		wait = Walkthroughs.CARD,
		done = function(l)
			return learned(l, id)
		end,
	}
end

-- Buying one of a kind and building it. `pick` chooses what, `enough` = there is nothing left to do.
local function build(
	key: string,
	tab: string,
	icon: string,
	kind: (Types.BuildingDef) -> boolean,
	pick: (Look) -> string?,
	buyText: string,
	placeText: string
): (Step, Step)
	local function held(l: Look): string?
		for id, n in l.me.inventory do
			if n > 0 and kind(Buildings.get(id)) then
				return id
			end
		end
		return nil
	end
	local function digging(l: Look): boolean
		return find(l, function(def, b)
			return kind(def) and not b.built
		end) ~= nil
	end
	return {
		key = "buy_" .. key,
		icon = icon,
		text = buyText,
		inside = function(l)
			local id = pick(l)
			return if id then `Buy the {Buildings.get(id).name}!` else "Pick one you can pay for!"
		end,
		open = "shop",
		point = "buy",
		tab = tab,
		buy = pick,
		once = true,
		done = function(l)
			return held(l) ~= nil or digging(l)
		end,
	}, {
		key = "place_" .. key,
		icon = icon,
		text = placeText,
		place = held,
		once = true,
		done = digging,
	}
end

---------------------------------------------------------------- the queen

local COURT = Buildings.get("queens_court")
local function reigns(l: Look): Types.QueenDef?
	return Queens.byId[l.me.queens.equipped[1] or first(l.me.queens.owned) or ""]
end
local function fits(l: Look, def: Types.BuildingDef): boolean
	local middle = math.floor(Game.PLOT_TILES / 2 - def.size[1] / 2)
	return Grid.nearestFree(Buildings.byId, l.me.land, l.me.buildings, def, middle, middle, 0, middle) ~= nil
end
local room = { at = -math.huge, land = -1, buildings = -1, is = true } -- the last answer: looking for room is slow
local function roomForCourt(l: Look): boolean
	local land, buildings = size(l.me.land), size(l.me.buildings)
	if room.land ~= land or room.buildings ~= buildings or l.now - room.at > 5 then
		room = { at = l.now, land = land, buildings = buildings, is = fits(l, COURT) }
	end
	return room.is
end

local save1, learn1, wait1 = skill("royal_court", "a home where queens visit you.")
local queen: Walk = {
	id = "queen",
	code = "a",
	ask = "How do I get a queen?",
	why = "Want a queen? She makes your whole colony better, all day long!",
	icon = "queens",
	ready = function(l)
		if l.me.derived.noInvites or next(l.me.queens.equipped) then
			return false
		end
		return l.met >= 10 and (learned(l, "royal_court") or l.me.sugar >= Research.byId.royal_court.cost)
	end,
	steps = {
		save1,
		learn1,
		wait1,
		{
			key = "room",
			icon = "shovel",
			text = "Your queen's home is big and there is no room! Press More Land.",
			inside = "Press a green patch to buy it!",
			point = "land",
			done = function(l)
				return stands(l, "queens_court") ~= nil or roomForCourt(l)
			end,
		},
		{
			key = "place",
			icon = "gift",
			text = "This Queen's Court is a gift! It is a home for queens. Take it!",
			place = function(l)
				return if (l.me.inventory.queens_court or 0) > 0 then "queens_court" else nil
			end,
			done = function(l)
				return stands(l, "queens_court") ~= nil
			end,
		},
		{
			key = "dig",
			icon = "shovel",
			text = "Your diggers build it. Almost done!",
			building = function(l)
				return stands(l, "queens_court")
			end,
			done = function(l)
				return ready(l, "queens_court")
			end,
		},
		{
			key = "invite",
			icon = "queens",
			text = "Her home is ready! Open Queens.",
			inside = "Your first queen is free. Invite her!",
			open = "queens",
			detail = reads("court"),
			point = "menu:queens",
			press = reads("invite"),
			done = function(l)
				return next(l.me.queens.owned) ~= nil
			end,
		},
		{
			key = "crown",
			icon = "queens",
			text = "A queen only helps when she wears a crown. Open Queens!",
			inside = function(l)
				local her = reigns(l)
				return `Give {if her then her.name else "her"} the crown, so she helps you!`
			end,
			open = "queens",
			detail = reads("queens"),
			point = "menu:queens",
			press = function(l)
				return "crown:" .. (first(l.me.queens.owned) or "")
			end,
			done = function(l)
				return next(l.me.queens.equipped) ~= nil
			end,
		},
		say("boost", "queens", function(l)
			local her = reigns(l)
			return if her
				then `{her.name} is your queen! She gives you {Court.words(
					her,
					l.me.queens.owned[her.id] or 1
				)}.`
				else "Your queen helps your whole colony, all day long."
		end, "Wow!"),
		say(
			"more",
			"amber",
			`Rare queens help more. Each visit costs {Game.QUEEN_ROLL_COST} Amber, the orange gems. Quests give you Amber!`,
			"Got it!"
		),
	},
}

---------------------------------------------------------------- goods, workers and room

local save2, learn2, wait2 = skill("forage_1", "all your foragers work faster.")
local skills: Walk = {
	id = "skills",
	code = "b",
	ask = "What are skills?",
	why = "Your ants can learn! A skill makes your colony better for ever.",
	icon = "research",
	ready = function(l)
		return l.met >= 10
			and next(l.me.research.done) == nil
			and next(l.me.research.active) == nil
			and l.me.sugar >= Research.byId.forage_1.cost
	end,
	steps = {
		save2,
		learn2,
		wait2,
		say(
			"again",
			"research",
			"Done! Look at Skills often. A red number there means you can learn something.",
			"Got it!"
		),
	},
}

local function shortage(l: Look): number
	return l.me.derived.jobs - l.me.derived.workers
end
-- The chamber with the most workers that can be paid for.
local function bestChamber(l: Look): string?
	local best: Types.BuildingDef? = nil
	for _, item in l.me.shop.items do
		local def = Buildings.byId[item.id]
		if
			def
			and def.workers
			and onShelf(l, item.id)
			and (not best or (best.workers or 0) < def.workers)
		then
			best = def
		end
	end
	return if best then best.id else nil
end
local function isChamber(def: Types.BuildingDef): boolean
	return def.workers ~= nil
end
local buyChamber, placeChamber = build(
	"chamber",
	"chambers",
	"home",
	isChamber,
	bestChamber,
	"Workers live in chambers. Buy one in the shop!",
	"Build the chamber. New workers move in!"
)
local workers: Walk = {
	id = "workers",
	code = "c",
	ask = "Why are my foragers slow?",
	why = "Your foragers are slow. They need more workers! Want to fix it?",
	icon = "worker",
	ready = function(l)
		local d = l.me.derived
		return shortage(l) >= math.max(6, d.jobs * 0.2) and d.workers < d.workerCap and bestChamber(l) ~= nil
	end,
	steps = {
		{
			key = "count",
			icon = "worker",
			text = "Here you see your workers. Press it!",
			point = "count:workers",
			deed = "workers",
		},
		buyChamber,
		placeChamber,
		say("rule", "worker", "More workers make more goods. More goods make more Sugar!", "Got it!"),
	},
}

local prices: Walk = {
	id = "prices",
	code = "d",
	ask = "When should I sell?",
	why = "Do you want more Sugar for your goods? Here is a trick!",
	icon = "sell",
	ready = function(l)
		return stat(l, "earn") >= 2e4 and stat(l, "earn") < 5e6 and next(l.me.materials) ~= nil
	end,
	steps = {
		{
			key = "look",
			icon = "sell",
			text = "Go to the market. Press Sell!",
			inside = "Prices go up and down. Green with an arrow up: sell now! Red: wait a little.",
			open = "sell",
			detail = reads("sell"),
			point = "sell",
			action = "Got it!",
		},
	},
}

local buyGranary, placeGranary = build("granary", "special", "stash", function(def)
	return def.id == "granary"
end, function(l)
	return if onShelf(l, "granary") then "granary" else nil
end, "A Granary holds more goods. The shop has one now!", "Build it in the middle of your foragers!")
local granary: Walk = {
	id = "granary",
	code = "e",
	ask = "How do I hold more goods?",
	why = "Your bags are full, so your ants stop working! Want more room?",
	icon = "stash",
	ready = function(l)
		if stands(l, "granary") or not onShelf(l, "granary") then
			return false
		end
		for id, have in l.me.materials do
			if l.me.derived.carry[id] and have >= Economy.limit(l.me.derived.carry, id) then
				return true
			end
		end
		return false
	end,
	steps = {
		{
			key = "stock",
			icon = "stash",
			text = "Sell your goods, then your ants work again. A Granary holds more. Look for it in the shop!",
			action = "OK!",
			leave = true,
			done = function(l)
				return stands(l, "granary") ~= nil
					or (l.me.inventory.granary or 0) > 0
					or onShelf(l, "granary")
			end,
		},
		buyGranary,
		placeGranary,
		say(
			"use",
			"stash",
			"When it is ready, one press on it takes the goods of all foragers around it!",
			"Got it!"
		),
	},
}

local land: Walk = {
	id = "land",
	code = "f",
	ask = "How do I get more land?",
	why = "Your base gets full. You can buy more land!",
	icon = "shovel",
	ready = function(l)
		return l.met >= 10
			and size(l.me.land) == #Game.START_CHUNKS
			and size(l.me.buildings) >= 14
			and l.me.sugar >= Grid.chunkPrice(l.me.land, l.me.derived.landMult) * 1.5
	end,
	steps = {
		{
			key = "save",
			icon = "sugar",
			text = function(l)
				local price = Grid.chunkPrice(l.me.land, l.me.derived.landMult)
				return `New land costs {Format.short(price)} Sugar. Sell more goods first!`
			end,
			action = "OK!",
			leave = true,
			once = true,
			done = function(l)
				return l.me.sugar >= Grid.chunkPrice(l.me.land, l.me.derived.landMult)
			end,
		},
		{
			key = "patch",
			icon = "shovel",
			text = "Press the shovel for More Land!",
			inside = "Press a green patch next to your base!",
			point = "land",
			deed = "BuyLand",
		},
		say("more", "home", "Now you have room for more buildings. Every patch costs a bit more.", "Got it!"),
	},
}

local save3, learn3, wait3 = skill("dig_1", "you get one more digger.")
local diggers: Walk = {
	id = "diggers",
	code = "g",
	ask = "How do I build faster?",
	why = "Many buildings wait to be dug. More diggers build faster!",
	icon = "shovel",
	ready = function(l)
		return l.met >= 10
			and #l.me.digQueue >= l.me.derived.diggers + 2
			and not learned(l, "dig_1")
			and l.me.sugar >= Research.byId.dig_1.cost
	end,
	steps = {
		save3,
		learn3,
		wait3,
		say(
			"den",
			"shovel",
			"One more digger! The shop also sells Digger Dens: each one is another digger.",
			"Got it!"
		),
	},
}

---------------------------------------------------------------- Amber, the night and the mound

local quests: Walk = {
	id = "quests",
	code = "h",
	ask = "How do I get Amber?",
	why = "Amber is the orange gem. It buys special things. Want some for free?",
	icon = "amber",
	ready = function(l)
		return stat(l, "play") >= 700 and l.me.quests.completed == 0 and stat(l, "hourly") == 0
	end,
	steps = {
		{
			key = "look",
			icon = "quests",
			text = "Quests pay Amber. Open Quests!",
			inside = "Do what it says here, then press Claim. New quests come every hour!",
			open = "quests",
			detail = reads("daily"),
			point = "menu:quests",
			action = "Got it!",
		},
		say("also", "amber", "Amber also falls on your land now and then. Run over it to get it!", "Got it!"),
	},
}

local night: Walk = {
	id = "night",
	code = "i",
	ask = "What is the Night Market?",
	why = "It is night! A secret shop is open now. Want to see it?",
	icon = "night",
	ready = function(l)
		local market = l.world.nightMarket
		if l.met < 12 or not market.open or market.changesAt - l.now < 60 or stat(l, "night") > 0 then
			return false
		end
		for _, item in market.items do
			if item.stock > 0 and l.me.amber >= item.amber then
				return true
			end
		end
		return false
	end,
	steps = {
		{
			key = "look",
			icon = "night",
			text = "The Night Market opens a few times a day. Press the moon!",
			inside = "Soldiers with magic powers live here! You pay with Amber, the orange gems.",
			open = "nightMarket",
			point = "night",
			action = "Got it!",
		},
	},
}

local MOUND = Territories.MOUND.Position
local games: Walk = {
	id = "games",
	code = "j",
	ask = "Where can I play games?",
	why = "Want to play a game? You can win prizes!",
	icon = "trial",
	ready = function(l)
		return l.met >= 11 and stat(l, "play") >= 1500 and stat(l, "game") == 0 and stat(l, "trial") == 0
	end,
	steps = {
		{
			key = "go",
			icon = "trial",
			text = "Play games at the big ant mound! It is next to the market.",
			point = "buy",
			deed = "Teleport:market",
		},
		{
			key = "there",
			icon = "trial",
			text = "Follow the lights to the ant mound!",
			lead = function()
				return MOUND
			end,
			radius = 26,
		},
		say("play", "trial", "Pick a game here. The better you play, the better your prize!", "Let's play!"),
	},
}

local save4, learn4, wait4 = skill("tinkering", "a workshop where you make better buildings.")
wait4.wait, wait4.leave, wait4.action = nil, true, "OK!" -- eight minutes: other lessons go first
local isBurrow = function(def: Types.BuildingDef): boolean
	return def.id == "tinker_burrow"
end
local buyBurrow, placeBurrow = build("burrow", "special", "craft", isBurrow, function(l)
	return if onShelf(l, "tinker_burrow") then "tinker_burrow" else nil
end, "The workshop is in the shop now. Buy it!", "Build your Tinker Burrow. It is a workshop!")
local craft: Walk = {
	id = "craft",
	code = "k",
	ask = "How do I craft?",
	why = "You can make better buildings out of your goods. Want to know how?",
	icon = "craft",
	ready = function(l)
		if l.met < 11 or stat(l, "craft") > 0 or not learned(l, "dig_1") then
			return false
		elseif ready(l, "tinker_burrow") then
			return true
		elseif stands(l, "tinker_burrow") then
			return false
		elseif learned(l, "tinkering") then
			return onShelf(l, "tinker_burrow") or (l.me.inventory.tinker_burrow or 0) > 0
		end
		return l.me.research.active.tinkering == nil and l.me.sugar >= Research.byId.tinkering.cost * 1.5
	end,
	steps = {
		{
			key = "before",
			icon = "research",
			text = `First learn {Research.byId.dig_1.name} in Skills. Then you can make things!`,
			action = "OK!",
			leave = true,
			done = function(l)
				return learned(l, "dig_1")
			end,
		},
		save4,
		learn4,
		wait4,
		{
			key = "stock",
			icon = "shop",
			text = "Soon the shop sells a Tinker Burrow, your workshop. I will call you!",
			action = "OK!",
			leave = true,
			done = function(l)
				return stands(l, "tinker_burrow") ~= nil
					or (l.me.inventory.tinker_burrow or 0) > 0
					or onShelf(l, "tinker_burrow")
			end,
		},
		buyBurrow,
		placeBurrow,
		{
			key = "dig",
			icon = "shovel",
			text = "Your diggers build the workshop. I will call you when it is ready!",
			action = "OK!",
			leave = true,
			done = function(l)
				return ready(l, "tinker_burrow")
			end,
		},
		{
			key = "look",
			icon = "craft",
			text = "Your workshop is ready. Open Craft!",
			inside = "Pick something. It shows which goods you need. Then press Craft!",
			open = "craft",
			point = "menu:craft",
			action = "Got it!",
		},
	},
}

---------------------------------------------------------------- war and friends

-- The player's own land that somebody else is taking right now.
local function threatened(l: Look): string?
	local found: string? = nil
	for id, t in l.world.territories do
		if t.capturer and t.capturer ~= l.id and (t.owner == l.id or id == "home_" .. l.slot) then
			if not found or id < found then
				found = id
			end
		end
	end
	return found
end
local function marching(l: Look, id: string): boolean
	for _, army in l.me.armies do
		if army.target == id then
			return true
		end
	end
	return false
end

local garrison = Territories.kinds.PebbleGarrison
local outpost: Walk = {
	id = "outpost",
	code = "l",
	ask = "How do I take more land in the yard?",
	why = "Your army is strong now. Take a fort! It sends you more workers.",
	icon = "flag",
	fight = true,
	ready = function(l)
		local id = "pebble_" .. l.slot
		local power = l.me.derived.power
		return l.met >= 11
			and stat(l, "capture") >= 1
			and stat(l, "capture:PebbleGarrison") == 0
			and l.world.territories[id].owner == nil
			and l.me.derived.conquered < l.me.derived.conquerCap
			and power >= Lineup.worth(garrison, garrison.defenders, power)
	end,
	steps = {
		{
			key = "send",
			icon = "swarm",
			text = "Send your soldiers to the fort. Open Army!",
			inside = "Press the green button to send your soldiers!",
			open = "colony",
			detail = function(l)
				return "pebble_" .. l.slot
			end,
			point = "menu:swarm",
			press = reads("send:1"),
			once = true,
			done = function(l)
				local id = "pebble_" .. l.slot
				return marching(l, id) or l.world.territories[id].owner == l.id
			end,
		},
		{
			key = "march",
			icon = "flag",
			text = "Run with your soldiers! They beat the guards, then your flag goes up.",
			lead = function(l)
				return Territories.byId["pebble_" .. l.slot].position
			end,
			once = true,
			done = function(l)
				local id = "pebble_" .. l.slot
				return not marching(l, id) or l.world.territories[id].owner == l.id
			end,
		},
		say("why", "worker", function(l)
			return if l.world.territories["pebble_" .. l.slot].owner == l.id
				then `The fort is yours! It sends you {garrison.workers} workers and more Sugar.`
				else "A fort sends you workers and more Sugar. Get more soldiers and try again!"
		end, "Got it!"),
	},
}

local defend: Walk = {
	id = "defend",
	code = "m",
	ask = "How do I defend my land?",
	why = "Look out! Someone wants to take your land. Send your soldiers!",
	icon = "shield",
	fight = true,
	urgent = true,
	ready = function(l)
		return l.met >= 11 and l.me.derived.soldiers >= 2 and threatened(l) ~= nil
	end,
	steps = {
		{
			key = "send",
			icon = "swarm",
			text = "Your land is under attack! Open Army!",
			inside = "This place is in danger. Press the green button to send your soldiers!",
			open = "colony",
			detail = threatened,
			point = "menu:swarm",
			press = reads("send:1"),
			once = true,
			done = function(l)
				local id = threatened(l)
				return id == nil or marching(l, id)
			end,
		},
		{
			key = "fight",
			icon = "flag",
			text = "Your soldiers are on their way. Follow the lights!",
			lead = function(l)
				local id = threatened(l)
				return if id then Territories.byId[id].position else nil
			end,
			once = true,
			done = function(l)
				return threatened(l) == nil
			end,
		},
		say(
			"rule",
			"shield",
			"Soldiers who stay at a place keep it safe. More barracks, more soldiers!",
			"Got it!"
		),
	},
}

local SHIELD = 5 * 60
local shield: Walk = {
	id = "shield",
	code = "n",
	ask = "Can other players attack me?",
	why = "Your shield is almost gone. Here is how you stay safe!",
	icon = "shield",
	ready = function(l)
		local ends = l.me.derived.protectedUntil
		return ends ~= nil and ends > l.now and ends - l.now < SHIELD
	end,
	steps = {
		say("ends", "shield", function(l)
			return if l.me.derived.protectedUntil
				then "Now nobody can attack you. Later, other players can take your land. They can never break your buildings!"
				else "Other players can take your land. They can never break your buildings!"
		end),
		say(
			"army",
			"soldier",
			"Build more barracks. Strong soldiers win your land back, and take theirs!",
			"Got it!"
		),
	},
}

local clan: Walk = {
	id = "clan",
	code = "o",
	ask = "How do I join a clan?",
	why = "Want to be in a team? A clan plays together and helps each other!",
	icon = "supercolony",
	ready = function(l)
		return l.met >= 12 and stat(l, "play") >= 3600 and l.me.supercolony.id == nil
	end,
	steps = {
		{
			key = "look",
			icon = "supercolony",
			text = "Clans are teams of players. Open Clan!",
			inside = "Pick a clan you like and join it. Clans win trophies together!",
			open = "supercolony",
			point = "menu:supercolony",
			action = "Got it!",
		},
	},
}

---------------------------------------------------------------- spells

local function crowned(l: Look): Types.QueenDef?
	return Queens.byId[l.me.queens.equipped[1] or ""]
end
local spells: Walk = {
	id = "spells",
	code = "s",
	ask = "How do I cast a spell?",
	why = function(l)
		local her = crowned(l)
		return `{if her then her.name else "Your queen"} can cast a spell on your enemies. Want to try it?`
	end,
	icon = "queens",
	fight = true, -- the best moment for one
	ready = function(l)
		return crowned(l) ~= nil
			and l.met >= 10
			and l.me.derived.soldiers >= Spells.SQUAD
			and l.me.spells.cast == 0
			and l.me.spells.readyAt <= l.now
	end,
	steps = {
		{
			key = "queen",
			icon = "queens",
			text = "Only a queen with a crown casts spells. Get one first, then I will show you!",
			action = "OK!",
			leave = true,
			once = true,
			done = function(l)
				return crowned(l) ~= nil
			end,
		},
		{
			key = "rest",
			icon = "clock",
			text = "Your spell isn't ready yet. Look at Spells in the Army window later!",
			action = "OK!",
			leave = true,
			once = true,
			done = function(l)
				return l.me.spells.readyAt <= l.now
			end,
		},
		{
			key = "open",
			icon = "queens",
			text = "Your queen's spell is in the Army window. Open it!",
			inside = function(l)
				local her = crowned(l)
				return if her
					then `This is {Spells.byQueen[her.id].name}, the spell of {her.name}. Press Cast!`
					else "Press Cast!"
			end,
			open = "colony",
			detail = reads("spells"),
			point = "menu:swarm",
			press = reads("castspell"),
			deed = "spellview",
		},
		{
			key = "cast",
			icon = "queens",
			text = "Open Army and press Cast to aim again!",
			inside = "Drag the map or tap to aim the circle. Then press Cast here!",
			open = "colony",
			detail = reads("spells"),
			point = "menu:swarm",
			press = reads("castspell"),
			deed = "CastSpell",
		},
		say("again", "clock", function(l)
			local her = crowned(l)
			local rest = if her then Spells.rest(her.id) else Spells.REST
			return `Boom! In {Format.time(rest)} you can cast again. It grows with your army!`
		end, "Great!"),
	},
}

---------------------------------------------------------------- prestige

local prestige: Walk = {
	id = "prestige",
	code = "p",
	ask = "What is Prestige?",
	why = "You earned so much Sugar that you can prestige. Want to know what that is?",
	icon = "prestige",
	ready = function(l)
		return l.met >= 12 and l.me.prestige.level == 0 and Prestige.ready(l.me)
	end,
	steps = {
		say("what", "prestige", function(l)
			local more = Prestige.need(l.me.prestige.level) - Prestige.earned(l.me)
			return if more > 0
				then `Sell goods for {Format.short(more)} more Sugar to prestige: a new mound with better boosts for ever!`
				else "You can prestige now! Your mound starts over, but with better boosts for ever."
		end),
		say(
			"keep",
			"stash",
			"You keep your skills, queens, Amber and gifts. Sugar, land and normal buildings start over."
		),
		{
			key = "look",
			icon = "prestige",
			text = "Look at it here. Nothing happens yet!",
			inside = "Here you see what stays and what goes. It is your choice, and there is no hurry!",
			open = "prestige",
			point = "chip:prestige",
			action = "Got it!",
		},
	},
}

-- What helps most stands first: the first one that is ready is offered.
Walkthroughs.list = {
	defend,
	queen,
	workers,
	skills,
	granary,
	quests,
	spells,
	outpost,
	prices,
	land,
	diggers,
	shield,
	prestige,
	games,
	night,
	craft,
	clan,
} :: { Walk }
Walkthroughs.byId = {} :: { [string]: Walk }
for _, walk in Walkthroughs.list do
	assert(not Walkthroughs.byId[walk.id], walk.id)
	Walkthroughs.byId[walk.id] = walk
end

---------------------------------------------------------------- where somebody is

function Walkthroughs.read(text: Text?, l: Look): string
	return if type(text) == "function" then text(l) else (text :: any) or ""
end

-- The step that is on, as its place in the list; nil when there is nothing left. `last` = the last one done by reading.
function Walkthroughs.at(walk: Walk, l: Look, last: number): number?
	for i, step in walk.steps do
		local over = if step.done then step.done(l) or step.once and i <= last else i <= last
		if not over then
			return i
		end
	end
	return nil
end

local function noted(me: Types.PlayerState, setting: string, walk: Walk): boolean
	local codes = me.settings[setting]
	return type(codes) == "string" and codes:find(walk.code, 1, true) ~= nil
end
function Walkthroughs.known(me: Types.PlayerState, walk: Walk): boolean
	return noted(me, Walkthroughs.DONE, walk)
end
function Walkthroughs.putOff(me: Types.PlayerState, walk: Walk): boolean
	return noted(me, Walkthroughs.PUT_OFF, walk)
end

-- The one that was on when the player left, and how far it was.
function Walkthroughs.current(me: Types.PlayerState): (Walk?, number)
	local saved = me.settings[Walkthroughs.NOW]
	local code, last = tostring(saved or ""):match("^(%a)(%d+)$")
	for _, walk in Walkthroughs.list do
		if walk.code == code then
			return walk, tonumber(last) or 0
		end
	end
	return nil, 0
end
return Walkthroughs
