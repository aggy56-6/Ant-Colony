--!strict
-- "Show me how": short lessons after the tutorial, each at the moment a player first needs it. Every step says what it
-- is waiting for in the saved state, so a lesson can be left and taken up again and never gets out of order. Only the
-- client reads this; WalkController picks and runs them, Escort shows the steps.
local Types = require(script.Parent.Parent.Types)
local Buildings = require(script.Parent.Buildings)
local Game = require(script.Parent.Game)
local Minigames = require(script.Parent.Minigames)
local Queens = require(script.Parent.Queens)
local Recipes = require(script.Parent.Recipes)
local Research = require(script.Parent.Research)
local Spells = require(script.Parent.Spells)
local Territories = require(script.Parent.Territories)
local Court = require(script.Parent.Parent.Logic.Court)
local Economy = require(script.Parent.Parent.Logic.Economy)
local Grid = require(script.Parent.Parent.Logic.Grid)
local Lineup = require(script.Parent.Parent.Logic.Lineup)
local Prestige = require(script.Parent.Parent.Logic.Prestige)
local Production = require(script.Parent.Parent.Logic.Production)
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
-- No step may ask for something the player can't do: whoever owns it already, has no money for it or finds none on the
-- shelf has to get past it (`done`), or to a step before it that ends the lesson for now (`leave`).
export type Step = {
	key: string,
	text: Text,
	inside: Text?, -- other words once the window is open, or the mode is on
	icon: string,
	done: ((Look) -> boolean)?, -- without it, the step is done when its button or `deed` was
	once: boolean?, -- done for good as soon as it was done once
	deed: Text?, -- what the player has to do, by the names Bridge.did sends
	skip: ((Look) -> boolean)?, -- there is nothing to do in it, even if nobody read it
	action: string?,
	watch: boolean?, -- that button only shows the army from above; the step goes on
	send: { string }?, -- the request that button makes; with `done` the step waits for what it brings
	leave: boolean?, -- nothing more can be done now: the lesson sleeps until this is done, then offers to go on
	wait: ((Look) -> number)?, -- seconds until it is done by itself: a short wait stays on the screen, a long one sleeps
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
	goal: string, -- what the player will have done at the end; on the card all the way
	why: Text, -- the invitation: what is in it for the player
	icon: string,
	fight: boolean?, -- goes on while there is fighting
	urgent: boolean?, -- does not wait its turn
	first: boolean?, -- begins by itself right after the tutorial, without an invitation
	ready: (Look) -> boolean, -- the moment to offer it
	steps: { Step },
}

local Walkthroughs = {
	FIRST = 75, -- seconds after the tutorial, or after joining, before the first one
	GAP = 270, -- between the end of one and the next
	URGENT = 60, -- the same for an urgent one
	OPENING = 480, -- seconds played after which nothing waits any more for the first lesson to begin
	LATER = 600, -- after "Later"; it comes back once
	INVITE = 10, -- seconds until an invitation starts by itself
	SHORT = 45, -- seconds of waiting that a lesson stays on the screen for
	CARD = 8, -- seconds the card says that a longer wait has begun
	STALL = 240, -- seconds on one step without getting any further, after which the lesson gives up
	AWAY = 60, -- seconds of a film or a game after which it asks before it goes on
	-- settings
	NOW = "walk", -- letter of the lesson that is on and the number of its last step done by reading, e.g. "a4"; "a4-" sleeps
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

-- Seconds until a building stands; one that no digger has begun yet takes as long as it likes.
local function untilBuilt(l: Look, uid: string?): number
	local b = if uid then l.me.buildings[uid] else nil
	return if not b or b.built then 0 elseif b.doneAt then math.max(0, b.doneAt - l.now) else math.huge
end
-- What a wait says: a countdown while it is short, or that there is time for other things.
local function counting(short: string, long: string, left: (Look) -> number): (Look) -> string
	return function(l)
		local seconds = left(l)
		return if seconds <= Walkthroughs.SHORT then `{short} {math.ceil(seconds)}` else long
	end
end
-- The army to send: the biggest one that isn't there already.
local function troop(l: Look, place: string?): string?
	local best: string?, most = nil, 0
	for uid, b in l.me.buildings do
		local def = Buildings.byId[b.id]
		local key = l.me.assign[uid] or "1"
		local army = l.me.armies[key]
		if def.unit and b.built and army and army.target ~= place then
			local n = 0
			for other, o in l.me.buildings do
				local d = Buildings.byId[o.id]
				n += if d.unit and o.built and (l.me.assign[other] or "1") == key then d.squad or 1 else 0
			end
			if n > most or n == most and (not best or key < best) then
				best, most = key, n
			end
		end
	end
	return best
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
	local function left(l: Look): number
		local ends = l.me.research.active[id]
		return if learned(l, id) then 0 elseif ends then math.max(0, ends - l.now) else math.huge
	end
	return {
		key = "save_" .. id,
		icon = "sugar",
		text = function(l)
			return if l.me.sugar >= def.cost
				then "Your ants are busy learning other things. I will call you when they have time!"
				else `You need {Format.short(def.cost)} Sugar for this. Sell more goods, then I will call you!`
		end,
		action = "OK!",
		leave = true,
		done = function(l)
			local research = l.me.research
			local full = size(research.active) >= (l.me.derived.researchSlots or 1)
				and #(research.queue or {}) >= Game.RESEARCH_QUEUE
			return begun(l) or l.me.sugar >= def.cost and not full
		end,
	}, {
		key = "learn_" .. id,
		icon = "research",
		text = "Your ants can learn new skills. Open Skills!",
		inside = `{def.name}: {what} Press Learn!`,
		open = "research",
		detail = reads(id),
		point = "menu:research",
		press = reads("learn:" .. id),
		done = begun,
	}, {
		key = "wait_" .. id,
		icon = "clock",
		text = counting(
			"Your ants are learning. Ready in",
			"Your ants are learning. Keep playing, I will call you!",
			left
		),
		wait = left,
		done = function(l)
			return learned(l, id)
		end,
	}
end

-- Buying one of a kind and building it. `pick` chooses what, nil = the shop has none to pay for now, which `none` says.
-- `enough` = the player has what this is for.
local function build(
	key: string,
	tab: string,
	icon: string,
	kind: (Types.BuildingDef) -> boolean,
	pick: (Look) -> string?,
	enough: (Look) -> boolean,
	none: string,
	buyText: string,
	placeText: string
): (Step, Step, Step)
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
	local function got(l: Look): boolean
		return held(l) ~= nil or digging(l) or enough(l)
	end
	return {
		key = "stock_" .. key,
		icon = "shop",
		text = none,
		action = "OK!",
		leave = true,
		done = function(l)
			return got(l) or pick(l) ~= nil
		end,
	}, {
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
		done = got,
	}, {
		key = "place_" .. key,
		icon = icon,
		text = placeText,
		place = held,
		once = true,
		done = function(l)
			return held(l) == nil or digging(l) or enough(l)
		end,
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
-- The last answers, by building id: looking for room is slow
type Room = { at: number, land: number, buildings: number, is: boolean }
local rooms: { [string]: Room } = {}
local function roomFor(l: Look, def: Types.BuildingDef): boolean
	local land, buildings = size(l.me.land), size(l.me.buildings)
	local known: Room? = rooms[def.id]
	if known and known.land == land and known.buildings == buildings and l.now - known.at <= 5 then
		return known.is
	end
	local is = fits(l, def)
	rooms[def.id] = { at = l.now, land = land, buildings = buildings, is = is }
	return is
end
local function roomForCourt(l: Look): boolean
	return roomFor(l, COURT)
end

-- Whether more land can be had right now.
local function canDig(l: Look): boolean
	return size(l.me.land) < Grid.CHUNKS ^ 2
		and l.me.sugar >= Grid.chunkPrice(l.me.land, l.me.derived.landMult)
end

local save1, learn1, wait1 = skill("royal_court", "a home where queens visit you.")
local queen: Walk = {
	id = "queen",
	code = "a",
	ask = "How do I get a queen?",
	goal = "Get your first queen",
	why = "Want a queen? She makes your whole colony better, all day long!",
	icon = "queens",
	ready = function(l)
		if l.me.derived.noInvites or next(l.me.queens.equipped) then
			return false
		end
		return l.met >= 9 and (learned(l, "royal_court") or l.me.sugar >= Research.byId.royal_court.cost)
	end,
	steps = {
		save1,
		learn1,
		wait1,
		{
			key = "full",
			icon = "shovel",
			text = "Her home is big and there is no room! Put some buildings into your Stash, then I will call you.",
			action = "OK!",
			leave = true,
			done = function(l)
				return stands(l, "queens_court") ~= nil or roomForCourt(l) or canDig(l)
			end,
		},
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
			text = counting(
				"Your diggers build it. Ready in",
				"Your diggers are busy. I will call you!",
				function(l)
					return untilBuilt(l, stands(l, "queens_court"))
				end
			),
			wait = function(l)
				return untilBuilt(l, stands(l, "queens_court"))
			end,
			building = function(l)
				return stands(l, "queens_court")
			end,
			done = function(l)
				return ready(l, "queens_court")
			end,
		},
		{
			key = "guest", -- the free one came, and was let go
			icon = "amber",
			text = `A visit costs {Game.QUEEN_ROLL_COST} Amber, the orange gems. Quests give you Amber. I will call you!`,
			action = "OK!",
			leave = true,
			done = function(l)
				return next(l.me.queens.owned) ~= nil
					or l.me.derived.noInvites == true
					or not l.me.queens.freeRollUsed
					or l.me.amber >= Game.QUEEN_ROLL_COST
			end,
		},
		{
			key = "invite",
			icon = "queens",
			text = "Her home is ready! Open Queens.",
			inside = function(l)
				return if l.me.queens.freeRollUsed
					then "Invite a queen!"
					else "Your first queen is free. Invite her!"
			end,
			open = "queens",
			detail = reads("court"),
			point = "menu:queens",
			press = reads("invite"),
			done = function(l)
				return next(l.me.queens.owned) ~= nil or l.me.derived.noInvites == true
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
				return next(l.me.queens.equipped) ~= nil or next(l.me.queens.owned) == nil
			end,
		},
		{
			key = "egg", -- from the second place they took
			icon = "egg",
			text = "You also have a queen egg! Open Queens.",
			inside = "Press Hatch and see who is inside!",
			open = "queens",
			tab = "eggs",
			detail = reads("eggs"),
			point = "menu:queens",
			press = reads("hatch:" .. Territories.EGG),
			done = function(l)
				return (l.me.eggs[Territories.EGG] or 0) == 0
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
	goal = "Learn a skill",
	why = "Your ants can learn! A skill makes your colony better for ever.",
	icon = "research",
	first = true,
	ready = function(l)
		return l.met >= 9 -- right after the tutorial: it is the first goal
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
local stockChamber, buyChamber, placeChamber = build(
	"chamber",
	"chambers",
	"home",
	isChamber,
	bestChamber,
	function(l)
		return shortage(l) <= 0 or l.me.derived.workers >= l.me.derived.workerCap
	end,
	"The shop has no chamber for you now. Sell some goods. I will call you when there is one!",
	"Workers live in chambers. Buy one in the shop!",
	"Build the chamber. New workers move in!"
)
local workers: Walk = {
	id = "workers",
	code = "c",
	ask = "Why are my foragers slow?",
	goal = "Get more workers",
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
		stockChamber,
		buyChamber,
		placeChamber,
		say("rule", "worker", function(l)
			return if shortage(l) <= 0
				then "All your foragers have workers now. New foragers need new workers. Chambers bring them!"
				else "More workers make more goods. More goods make more Sugar!"
		end, "Got it!"),
	},
}

local prices: Walk = {
	id = "prices",
	code = "d",
	ask = "When should I sell?",
	goal = "Sell for more Sugar",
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

local stockGranary, buyGranary, placeGranary = build(
	"granary",
	"special",
	"stash",
	function(def)
		return def.id == "granary"
	end,
	function(l)
		return if onShelf(l, "granary") then "granary" else nil
	end,
	function(l)
		return stands(l, "granary") ~= nil
	end,
	"Sell your goods, then your ants work again. A Granary holds more. I will call you when the shop has one!",
	"A Granary holds more goods. The shop has one now!",
	"Put the Granary in the middle of your foragers!"
)
local GRANARY = Buildings.get("granary")
-- The free one: once, for whoever never had any and has none now. BuildingService asks the same.
function Walkthroughs.freeGranary(me: Types.Profile): boolean
	if me.claims.granary or me.index.granary then
		return false
	end
	for _, b in me.buildings do
		if b.id == "granary" then
			return false -- the server refuses it then, and the lesson would wait for ever
		end
	end
	return true
end
local function toGive(l: Look): boolean
	return Walkthroughs.freeGranary(l.me)
end
-- Something can't be made any more until some of it is sold.
local function isFull(l: Look): boolean
	local carry = l.me.derived.carry
	local waiting = Production.waiting(l.me.buildings, l.me.derived.output, l.now)
	for id, most in carry do
		if most > 0 and (l.me.materials[id] or 0) + (waiting[id] or 0) >= most - 1 then
			return true
		end
	end
	return false
end
local MANY = 5 -- foragers that take a round to empty
-- What is in reach of the granary: foragers, and whether it stands already.
local function served(l: Look): (number, boolean)
	local uid = stands(l, "granary")
	local own = if uid then l.me.buildings[uid] else nil
	local n = 0
	for _, other in Production.foragers(l.me.buildings) do
		n += if own and Production.inReach(own, l.me.buildings[other]) then 1 else 0
	end
	return n, own ~= nil and own.built
end
local granary: Walk = {
	id = "granary",
	code = "e",
	ask = "How do I hold more goods?",
	goal = "Build a Granary",
	why = function(l)
		return if not toGive(l)
			then "Your bags are full, so your ants stop working! Want more room?"
			elseif isFull(l) then "Your bags are full, so your ants stop! I have a free Granary for you."
			else "So many foragers to empty! I have a free Granary for you."
	end,
	icon = "stash",
	ready = function(l)
		if l.met < 10 or l.me.prestige.level > 0 or stands(l, "granary") then
			return false -- whoever started over knows about room
		elseif not toGive(l) and (l.me.inventory.granary or 0) == 0 and not onShelf(l, "granary") then
			return false
		end
		return roomFor(l, GRANARY)
			and (isFull(l) or toGive(l) and #Production.foragers(l.me.buildings) >= MANY)
	end,
	steps = {
		{
			key = "gift",
			icon = "gift",
			text = `It makes room for {Format.commas(Game.BASE["storage.cap"])} more goods, so your ants work longer. It is free!`,
			action = "Take it!",
			send = { "TakeGranary" },
			done = function(l)
				return not toGive(l)
			end,
		},
		{
			key = "full",
			icon = "shovel",
			text = "There is no room for it! Buy land or put something into your Stash, then I will call you.",
			action = "OK!",
			leave = true,
			done = function(l)
				return stands(l, "granary") ~= nil or roomFor(l, GRANARY)
			end,
		},
		stockGranary,
		buyGranary,
		placeGranary,
		{
			key = "use",
			icon = "stash",
			text = function(l)
				local near, built = served(l)
				return if near == 0 and built
					then "It has no forager near it. Press Move and put it between your foragers!"
					elseif
						not built
					then "When it is ready, one press on it takes the goods of all foragers around it!"
					else `Room for {Format.commas(l.me.derived.storageCap)} more goods! One press on it empties all foragers around it.`
			end,
			building = function(l)
				return stands(l, "granary")
			end,
			action = "Got it!",
		},
	},
}

local function allLand(l: Look): boolean
	return size(l.me.land) >= Grid.CHUNKS ^ 2
end
local land: Walk = {
	id = "land",
	code = "f",
	ask = "How do I get more land?",
	goal = "Buy more land",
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
				return l.me.sugar >= Grid.chunkPrice(l.me.land, l.me.derived.landMult) or allLand(l)
			end,
		},
		{
			key = "patch",
			icon = "shovel",
			text = "Press More Land!",
			inside = "Press a green patch next to your base!",
			point = "land",
			deed = "BuyLand",
			once = true,
			done = allLand,
		},
		say("more", "home", function(l)
			return if allLand(l)
				then "All the land here is yours! There is no more to buy."
				else "Now you have room for more buildings. Every patch costs a bit more."
		end, "Got it!"),
	},
}

local save3, learn3, wait3 = skill("dig_1", "you get one more digger.")
local diggers: Walk = {
	id = "diggers",
	code = "g",
	ask = "How do I build faster?",
	goal = "Get one more digger",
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
	goal = "Find free Amber",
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
	goal = "See the secret shop",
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
			key = "closed",
			icon = "night",
			text = "The Night Market is closed now. I will call you when it opens!",
			action = "OK!",
			leave = true,
			done = function(l)
				return l.world.nightMarket.open
			end,
		},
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

local games: Walk = {
	id = "games",
	code = "j",
	ask = "Where can I play games?",
	goal = "Find the ant mound",
	why = "Want to play a game? You can win prizes!",
	icon = "trial",
	ready = function(l)
		return l.met >= 11
			and Minigames.unlocked(l.me)
			and stat(l, "play") >= 1500
			and stat(l, "game") == 0
			and stat(l, "trial") == 0
	end,
	steps = {
		{
			key = "power",
			icon = "soldier",
			text = `Reach {Minigames.POWER} Power first! More barracks give you more Power. I will call you!`,
			action = "OK!",
			leave = true,
			done = function(l)
				return Minigames.unlocked(l.me)
			end,
		},
		{
			key = "go",
			icon = "trial",
			text = "Play games at the big ant mound! It is next to the market.",
			action = "Take me!",
			send = { "Teleport", "trial" },
		},
		say("play", "trial", "Pick a game here. The better you play, the better your prize!", "Let's play!"),
	},
}

local save4, learn4, wait4 = skill("tinkering", "a workshop where you make better buildings.")
local isBurrow = function(def: Types.BuildingDef): boolean
	return def.id == "tinker_burrow"
end
local stockBurrow, buyBurrow, placeBurrow = build(
	"burrow",
	"special",
	"craft",
	isBurrow,
	function(l)
		return if onShelf(l, "tinker_burrow") then "tinker_burrow" else nil
	end,
	function(l)
		return stands(l, "tinker_burrow") ~= nil
	end,
	"Soon the shop sells a Tinker Burrow, your workshop. I will call you!",
	"The workshop is in the shop now. Buy it!",
	"Build your Tinker Burrow. It is a workshop!"
)
-- What can be made right now: a free workbench and everything a recipe wants.
local function craftable(l: Look): boolean
	if size(l.me.crafting) >= (l.me.derived.craftSlots or 1) then
		return false
	end
	for _, recipe in Recipes.list do
		local can = l.me.sugar >= recipe.sugar
			and (recipe.tier == 1 or l.me.claims["craftTier" .. recipe.tier] == true)
		for id, need in recipe.materials do
			can = can and Economy.owned(l.me, id) >= need
		end
		for id, need in recipe.buildings do
			can = can and (l.me.inventory[id] or 0) >= need
		end
		if can then
			return true
		end
	end
	return false
end
local function burrowLeft(l: Look): number
	return untilBuilt(l, stands(l, "tinker_burrow"))
end
local craft: Walk = {
	id = "craft",
	code = "k",
	ask = "How do I craft?",
	goal = "Make a better building",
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
		stockBurrow,
		buyBurrow,
		placeBurrow,
		{
			key = "dig",
			icon = "shovel",
			text = counting(
				"Your diggers build the workshop. Ready in",
				"Your diggers build the workshop. I will call you when it is ready!",
				burrowLeft
			),
			wait = burrowLeft,
			done = function(l)
				return ready(l, "tinker_burrow")
			end,
		},
		{
			key = "look",
			icon = "craft",
			text = "Your workshop is ready. Open Craft!",
			inside = "Each card is a better building. It shows which goods and buildings you need for it.",
			open = "craft",
			point = "menu:craft",
			action = "Next",
		},
		{
			key = "make",
			icon = "craft",
			text = "You have all you need for one! Open Craft!",
			inside = "You have all you need for one! Press Make it!",
			open = "craft",
			point = "menu:craft",
			deed = "Craft",
			once = true,
			done = function(l)
				return not craftable(l)
			end,
		},
		say("end", "craft", function(l)
			return if next(l.me.crafting)
				then "Your ants are making it! Come back to Craft later and press Collect."
				else "Save up what a card needs. Then press Make it!"
		end, "Got it!"),
	},
}

---------------------------------------------------------------- war and friends

-- The player's own land that somebody else is taking right now; the same one for as long as that lasts.
local danger = { id = "", by = "" }
local function threatened(l: Look): string?
	local function taken(id: string): boolean
		local t = l.world.territories[id]
		return t ~= nil
			and t.capturer ~= nil
			and t.capturer ~= l.id
			and (t.owner == l.id or id == "home_" .. l.slot)
	end
	if danger.by == l.id and taken(danger.id) then
		return danger.id
	end
	local found: string? = nil
	for id in l.world.territories do
		if taken(id) and (not found or id < found) then
			found = id
		end
	end
	danger = { id = found or "", by = l.id }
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

local garrison = Territories.kinds.PebbleGarrison -- what every fort gives
-- Whether this fort is wild and may be taken by this player.
local function open(l: Look, id: string): boolean
	local land = l.world.territories[id]
	return land.owner == nil
		and (land.protectedUntil == nil or id == "pebble_" .. l.slot)
		and (l.me.derived.leftLand[id] or 0) <= l.now
end
-- The fort of the lesson. It stays the same from step to step, whatever else happens in the yard, as long as something can
-- be done there. At first it is the one an army is marching to, one that is theirs, or the nearest wild one, their own first.
local chosen = { id = "", by = "" }
local function pickFort(l: Look): string
	local free: string?, own = nil, nil :: string?
	for i = 0, Game.MAX_PLAYERS - 1 do
		-- 0, 1, -1, 2, -2, 3: both ways round the yard
		local step = if i % 2 == 1 then (i + 1) // 2 else -(i // 2)
		local id = "pebble_" .. ((tonumber(l.slot) :: number) - 1 + step) % Game.MAX_PLAYERS + 1
		if marching(l, id) then
			return id
		elseif l.world.territories[id].owner == l.id then
			own = own or id
		elseif not free and open(l, id) then
			free = id
		end
	end
	return own or free or "pebble_" .. l.slot
end
local function fort(l: Look): string
	local id = chosen.id
	if chosen.by == l.id then
		if marching(l, id) or l.world.territories[id].owner == l.id then
			return id
		end
		local other = pickFort(l) -- the player may have sent them to another one instead
		if open(l, id) and not marching(l, other) then
			return id
		end
	end
	chosen = { id = pickFort(l), by = l.id }
	return chosen.id
end
local function mine(l: Look): boolean
	return l.world.territories[fort(l)].owner == l.id
end
local function sender(l: Look): string
	return `send:{troop(l, fort(l)) or "1"}:{fort(l)}`
end

local outpost: Walk = {
	id = "outpost",
	code = "l",
	ask = "How do I use my army?",
	goal = "Take a fort",
	why = "Your army is strong enough to take a fort! I will show you how to send it.",
	icon = "flag",
	fight = true,
	urgent = true, -- the moment they can win it: many never find the Army button
	ready = function(l)
		local power = l.me.derived.power
		local kind = Territories.kindOf(fort(l), l.world.territories[fort(l)])
		return l.met >= 9
			and stat(l, "capture:PebbleGarrison") == 0
			and l.me.derived.conquered < l.me.derived.conquerCap
			and power >= Lineup.worth(kind, kind.defenders, power)
			and open(l, fort(l))
			and troop(l, fort(l)) ~= nil
	end,
	steps = {
		{
			key = "weak",
			icon = "soldier",
			text = function(l)
				return if troop(l, nil)
					then "You can't hold more land now. Learn more about conquest in Skills first!"
					else "You need soldiers for this. Build barracks! I will call you when you have some."
			end,
			action = "OK!",
			leave = true,
			once = true,
			done = function(l)
				local id = fort(l)
				return marching(l, id)
					or mine(l)
					or troop(l, id) ~= nil and l.me.derived.conquered < l.me.derived.conquerCap
			end,
		},
		{
			key = "pick",
			icon = "swarm",
			text = "Your soldiers wait for orders. Open Army!",
			inside = "This is the map of the yard. Tap the fort in the light!",
			open = "colony",
			detail = function(l)
				return "?" .. fort(l)
			end,
			point = "menu:swarm",
			press = function(l)
				return "place:" .. fort(l)
			end,
			deed = function(l)
				return "place:" .. fort(l)
			end,
			skip = function(l)
				return marching(l, fort(l)) or mine(l) or troop(l, fort(l)) == nil
			end,
		},
		{
			key = "send",
			icon = "swarm",
			text = "Now send your soldiers to the fort. Open Army!",
			inside = "Here you see if you can win. Press the bright button to send your soldiers!",
			open = "colony",
			detail = fort,
			point = "menu:swarm",
			press = sender,
			once = true,
			done = function(l)
				return marching(l, fort(l)) or mine(l) or troop(l, fort(l)) == nil
			end,
		},
		{
			key = "march",
			icon = "flag",
			text = function(l)
				local place = l.world.territories[fort(l)]
				return if place.contested and place.progress > 0
					then "More bugs came! Beat them, then your flag goes up again."
					else "Run with your soldiers or watch them! They beat the guards, then your flag goes up."
			end,
			action = "Watch!",
			watch = true,
			lead = function(l)
				return Territories.byId[fort(l)].position
			end,
			once = true,
			done = function(l)
				return not marching(l, fort(l)) or mine(l)
			end,
		},
		say("why", "worker", function(l)
			return if mine(l)
				then `The fort is yours! It sends you {garrison.workers} workers and more Sugar.`
				else "A fort sends you workers and more Sugar. Get more soldiers and try again!"
		end),
		{
			key = "home",
			icon = "home",
			text = "You can call your soldiers back at any time. Open Army!",
			inside = "Press the red Recall button. Then they run home!",
			open = "colony",
			detail = fort,
			point = "menu:swarm",
			press = function(l)
				for _, key in { "1", "2", "3", "4" } do
					local army = l.me.armies[key]
					if army and army.target == fort(l) then
						return `send:{key}:{fort(l)}`
					end
				end
				return "send:1:" .. fort(l)
			end,
			once = true,
			done = function(l)
				return not marching(l, fort(l))
			end,
		},
		say("rule", "swarm", "Send soldiers to a place to guard it, or to take the next one.", "Got it!"),
	},
}

local defend: Walk = {
	id = "defend",
	code = "m",
	ask = "How do I defend my land?",
	goal = "Save your land",
	why = "Look out! Someone wants to take your land. Send your soldiers!",
	icon = "shield",
	fight = true,
	urgent = true,
	ready = function(l)
		return l.met >= 9 and l.me.derived.soldiers >= 2 and threatened(l) ~= nil
	end,
	steps = {
		{
			key = "send",
			icon = "swarm",
			text = "Your land is under attack! Open Army!",
			inside = "This place is in danger. Press the bright button to send your soldiers!",
			open = "colony",
			detail = threatened,
			point = "menu:swarm",
			press = function(l)
				local id = threatened(l)
				return `send:{troop(l, id) or "1"}:{id}`
			end,
			once = true,
			done = function(l)
				local id = threatened(l)
				return id == nil or marching(l, id) or troop(l, id) == nil
			end,
		},
		{
			key = "fight",
			icon = "flag",
			text = function(l)
				local id = threatened(l)
				return if id and not marching(l, id)
					then "You have no soldiers to send. Go and look who is there!"
					else "Your soldiers are on their way. Follow the lights!"
			end,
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
	goal = "Stay safe",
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
	goal = "Find a team",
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
			inside = function(l)
				return if l.me.supercolony.id
					then "This is your clan. Help each other, and win trophies together!"
					else "Pick a clan you like and join it. Clans win trophies together!"
			end,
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
	goal = "Cast a spell",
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
	goal = "Find out what Prestige does",
	why = "You sold so many goods that you can prestige. Want to know what that is?",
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
	outpost,
	granary,
	queen,
	workers,
	skills,
	quests,
	spells,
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
		local over = if step.done
			then step.done(l) or step.once and i <= last or step.leave and i < last
			else i <= last or step.skip ~= nil and step.skip(l)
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

-- Whether the first minutes still have the floor: the tutorial, and the lesson that begins by itself after it. Until that
-- has ended nothing else may ask for attention. Never for longer than OPENING, whatever keeps the lesson from coming.
function Walkthroughs.opening(me: Types.PlayerState): boolean
	local settings = me.settings
	if (tonumber(settings.tutorial) or 0) < 100 then
		return true
	end
	local now = tostring(settings[Walkthroughs.NOW] or "")
	local over = tostring(settings[Walkthroughs.DONE] or "") .. tostring(settings[Walkthroughs.PUT_OFF] or "")
	for _, walk in Walkthroughs.list do
		if walk.first then
			return now:match("^(%a)%d+$") == walk.code
				or me.claims.first_skill ~= nil
					and settings.tips ~= false
					and not over:find(walk.code, 1, true)
					and not now:find(walk.code, 1, true)
					and next(me.research.done) == nil
					and next(me.research.active) == nil
					and (me.stats.play or 0) < Walkthroughs.OPENING
		end
	end
	return false
end
-- What the save says about the lesson that is on, or sleeping.
function Walkthroughs.note(walk: Walk?, last: number, sleeping: boolean?): string
	return if walk then `{walk.code}{last}{if sleeping then "-" else ""}` else ""
end
-- Whether a lesson is on the screen right now, by the save. The server sends nobody against its player.
function Walkthroughs.busy(settings: { [string]: any }): boolean
	return type(settings[Walkthroughs.NOW]) == "string" and settings[Walkthroughs.NOW]:match("^%a%d+$") ~= nil
end

-- The one that was on when the player left, and how far it was.
function Walkthroughs.current(me: Types.PlayerState): (Walk?, number)
	local saved = me.settings[Walkthroughs.NOW]
	local code, last = tostring(saved or ""):match("^(%a)(%d+)%-?$")
	for _, walk in Walkthroughs.list do
		if walk.code == code then
			return walk, tonumber(last) or 0
		end
	end
	return nil, 0
end
return Walkthroughs
