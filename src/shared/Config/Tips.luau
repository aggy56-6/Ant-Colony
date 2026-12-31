--!strict
-- Conveniences a player could miss: what each tip says on each device, when it is worth showing, and how the game knows
-- that the player has found out already. Only the client reads this; what was learned is saved in two short settings.
local Types = require(script.Parent.Parent.Types)
local Buildings = require(script.Parent.Buildings)
local Daily = require(script.Parent.Daily)
local Research = require(script.Parent.Research)
local Prestige = require(script.Parent.Parent.Logic.Prestige)
local Clock = require(script.Parent.Parent.Util.Clock)

export type Kind = "mouse" | "touch" | "gamepad"
-- Text for each device, at most a dozen words; a device without one never gets the tip. `keys` = the key cap to draw.
export type Words = { mouse: string?, touch: string?, gamepad: string? }
-- How often the player did what since they joined, by the names Bridge.did sends, and a few things that are measured:
-- "card" foragers opened, "open" windows, "open:shop" and so on, and the seconds "played", "walked", "slow" and "stuck":
-- without selling, building, learning or taking anything.
export type Seen = { [string]: number }
export type Tip = {
	id: string,
	code: string, -- one letter in the save, a to z and then A to Z: never reuse or change one
	again: string?, -- a second letter: it may come once more
	icon: string,
	text: Words,
	say: ((me: Types.PlayerState) -> string)?, -- on the card in place of `text`, when it is about this player's own things
	keys: Words?,
	learn: { string }, -- any of these from Bridge.did, and the player knows it
	done: ((me: Types.PlayerState) -> boolean)?, -- the same, read off the save
	ready: ((me: Types.PlayerState, seen: Seen) -> boolean)?, -- worth showing now; without it the tip only stands on the list
	mark: string?, -- button it points at, see UI/Guide
	at: string?, -- building it points at: "forager" | "dig" | "aura" | "barracks"
}

local Tips = {
	FIRST = 40, -- seconds of play before the first one
	GAP = 180, -- between two
	CALM = 3, -- nothing else may have been going on for so long
	SHOW = 14, -- on the screen
	READ = 4, -- on the screen that count as read
	SAVE = 3, -- from learning something to saving it
	STUCK = 180, -- seconds without any progress after which Help is pointed at, in the first hour
	NEAR = 70, -- studs from which a tip points at a building
	DONE = "tipsDone", -- the settings, each a row of codes
	SHOWN = "tipsShown",
}

local function has(seen: Seen, name: string, times: number): boolean
	return (seen[name] or 0) >= times
end
local function built(test: (Types.BuildingDef) -> boolean): (Types.PlayerState) -> number
	return function(me)
		local n = 0
		for _, b in me.buildings do
			local def = Buildings.byId[b.id]
			if def and b.built and test(def) then
				n += 1
			end
		end
		return n
	end
end
local function size(map: { [any]: any }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

local barracks = built(function(def)
	return def.unit ~= nil
end)
local auras = built(function(def)
	return def.aura ~= nil
end)
local tables = built(function(def)
	return def.tag == "command"
end)
local runners = built(function(def)
	return def.tag == "autobuy"
end)
local routes = "" -- the research that lets an army follow a route
for _, def in Research.list do
	if table.find(def.unlocks, "feature:auto_conquer") then
		routes = def.id
	end
end

-- The first one that is ready is shown, so what helps most stands first.
Tips.list = {
	{
		id = "help",
		code = "D",
		again = "E",
		icon = "help",
		text = {
			mouse = "Not sure what to do? Press More, then Help!",
			touch = "Not sure what to do? Tap More, then Help!",
			gamepad = "Not sure what to do? Choose More, then Help!",
		},
		learn = { "help" },
		ready = function(me, seen)
			return has(seen, "stuck", Tips.STUCK) and (me.stats.play or 0) < 3600
		end,
		mark = "menu:help",
	},
	{
		id = "amber",
		code = "Q",
		icon = "amber",
		text = {
			mouse = "Amber invites queens. Goals, quests, gifts and bosses give you more",
			touch = "Amber invites queens. Goals, quests, gifts and bosses give you more",
			gamepad = "Amber invites queens. Goals, quests, gifts and bosses give you more",
		},
		learn = { "about:amber" },
		done = function(me)
			return next(me.queens.owned) ~= nil or me.prestige.level > 0
		end,
		ready = function(me)
			return me.amber > 0 and (me.stats.play or 0) < 7200
		end,
		mark = "amber",
	},
	{
		id = "pad",
		code = "a",
		icon = "home",
		text = { gamepad = "Press View to walk through the buttons, B to leave" },
		keys = { gamepad = "View" },
		learn = { "pad" },
		ready = function()
			return true
		end,
	},
	{
		id = "harvest",
		code = "b",
		icon = "m:crumbs",
		text = {
			mouse = "Click the label over a forager to harvest it at once",
			touch = "Tap the label over a forager to harvest it at once",
			gamepad = "Stand by a forager and press X to harvest it",
		},
		keys = { gamepad = "X" },
		learn = { "label", "collectKey" },
		ready = function(_, seen)
			return has(seen, "card", 3)
		end,
		at = "forager",
	},
	{
		id = "run",
		code = "c",
		icon = "speed",
		text = {
			mouse = "Hold Shift to run",
			touch = "Tap Run to cross the yard faster",
			gamepad = "Click the left stick to run",
		},
		keys = { mouse = "Shift", gamepad = "L3" },
		learn = { "run" },
		ready = function(_, seen)
			return has(seen, "walked", 25)
		end,
		mark = "run",
	},
	{
		id = "smooth",
		code = "d",
		icon = "settings",
		text = {
			mouse = "Game feels slow? Turn on Low detail in Settings",
			touch = "Game feels slow? Turn on Low detail in Settings",
			gamepad = "Game feels slow? Turn on Low detail in Settings",
		},
		learn = {},
		done = function(me)
			return me.settings.lowDetail == true
		end,
		ready = function(_, seen)
			return has(seen, "slow", 20)
		end,
		mark = "menu:settings",
	},
	{
		id = "collectKey",
		code = "e",
		icon = "m:berry",
		text = { mouse = "Next to a forager? Press E to harvest it" },
		keys = { mouse = "E" },
		learn = { "collectKey" },
		ready = function(_, seen)
			return has(seen, "label", 4)
		end,
		at = "forager",
	},
	{
		id = "workers",
		code = "f",
		icon = "worker",
		text = {
			mouse = "Click your workers to hear if your foragers need more hands",
			touch = "Tap your workers to hear if your foragers need more hands",
			gamepad = "Choose your workers to hear if your foragers need more hands",
		},
		learn = { "workers" }, -- a walkthrough teaches it
		mark = "count:workers",
	},
	{
		id = "focus",
		code = "g",
		icon = "shovel",
		text = {
			mouse = "Click a dig, then All diggers here, to finish it sooner",
			touch = "Tap a dig, then All diggers here, to finish it sooner",
			gamepad = "Press Move on a dig: All diggers here finishes it sooner",
		},
		learn = { "FocusDig" },
		done = function(me)
			return me.digFocus ~= nil
		end,
		ready = function(me)
			return #me.digQueue >= 2
		end,
		at = "dig",
	},
	{
		id = "home",
		code = "h",
		icon = "home",
		text = { mouse = "Press H to go straight home", gamepad = "Press LB to go straight home" },
		keys = { mouse = "H", gamepad = "LB" },
		learn = { "key:home" },
		ready = function(_, seen)
			return has(seen, "Teleport:home", 2)
		end,
	},
	{
		id = "quick",
		code = "i",
		icon = "mandibles",
		text = { mouse = "Point at a building: F moves, C stashes, X removes" },
		keys = { mouse = "F" },
		learn = { "quick" },
		ready = function(_, seen)
			return has(seen, "move", 2)
		end,
	},
	{
		id = "reach",
		code = "j",
		icon = "stash",
		text = {
			mouse = "Point at a Granary or Marker to see its reach",
			touch = "Tap a Granary or Marker to see its reach",
			gamepad = "Press Move on a Granary or Marker: see its reach",
		},
		learn = { "reach" },
		ready = function(me)
			return auras(me) > 0
		end,
		at = "aura",
	},
	{
		id = "digOrder",
		code = "k",
		icon = "shovel",
		text = {
			mouse = "Choose what is dug first: Army, then Digs",
			touch = "Choose what is dug first: Army, then Digs",
			gamepad = "Choose what is dug first: Army, then Digs",
		},
		learn = { "PrioritizeDig" },
		ready = function(me)
			return #me.digQueue > me.derived.diggers
		end,
		mark = "menu:swarm",
	},
	{
		id = "hourly",
		code = "l",
		icon = "quests",
		text = {
			mouse = "New quests every hour: Quests, then Hourly",
			touch = "New quests every hour: Quests, then Hourly",
			gamepad = "New quests every hour: Quests, then Hourly",
		},
		learn = { "ClaimHourly" },
		done = function(me)
			return (me.stats.hourly or 0) > 0
		end,
		ready = function(me, seen)
			return #me.hourly.slots > 0 and has(seen, "played", 420)
		end,
		mark = "menu:quests",
	},
	{
		id = "line",
		code = "m",
		icon = "research",
		text = {
			mouse = "Line up more skills. The next one starts by itself",
			touch = "Line up more skills. The next one starts by itself",
			gamepad = "Line up more skills. The next one starts by itself",
		},
		learn = { "QueueResearch" },
		ready = function(me)
			return next(me.research.active) ~= nil and size(me.research.done) >= 2
		end,
		mark = "menu:research",
	},
	{
		id = "tree",
		code = "n",
		icon = "research",
		text = {
			mouse = "Drag your skills to look around, roll the wheel to zoom",
			touch = "Drag your skills to look around, pinch to zoom",
			gamepad = "Right stick moves the skills, triggers zoom",
		},
		learn = { "tree" },
		ready = function(_, seen)
			return has(seen, "open:research", 2)
		end,
		mark = "menu:research",
	},
	{
		id = "armies",
		code = "o",
		icon = "soldier",
		text = {
			mouse = "Two armies? Click a barracks and pick Army 2",
			touch = "Two armies? Tap a barracks and pick Army 2",
			gamepad = "Two armies? Press Move on a barracks, then Army 2",
		},
		learn = { "AssignBarracks" },
		done = function(me)
			return next(me.assign) ~= nil
		end,
		ready = function(me)
			return me.derived.armySlots >= 2 and barracks(me) >= 3
		end,
		at = "barracks",
	},
	{
		id = "flags",
		code = "p",
		icon = "flag",
		text = {
			mouse = "Click a flag in the yard to send an army there",
			touch = "Tap a flag in the yard to send an army there",
		},
		learn = { "flag" },
		ready = function(_, seen)
			return has(seen, "SendArmy", 2)
		end,
	},
	{
		id = "pins",
		code = "q",
		icon = "stash",
		text = {
			mouse = "Pin a building in your Stash to keep it on the hotbar",
			touch = "Pin a building in your Stash to keep it on the hotbar",
			gamepad = "Pin a building in your Stash to keep it on the hotbar",
		},
		learn = {},
		done = function(me)
			for i = 4, 8 do
				if (me.settings["pin" .. i] or "") ~= "" then
					return true
				end
			end
			return false
		end,
		ready = function(me)
			return size(me.inventory) > 3
		end,
		mark = "menu:stash",
	},
	{
		id = "menuKeys",
		code = "r",
		icon = "shop",
		text = {
			mouse = "B goes to the Shop, M opens Army, N Skills",
			gamepad = "D-pad up goes to the Shop, down opens Army",
		},
		keys = { mouse = "B", gamepad = "D-pad" },
		learn = { "key:shop", "key:map", "key:research" },
		ready = function(_, seen)
			return has(seen, "open", 8)
		end,
	},
	{
		id = "tabs",
		code = "s",
		icon = "book",
		text = { gamepad = "LB and RB switch between the tabs of a window" },
		keys = { gamepad = "RB" },
		learn = { "tabs" },
		ready = function(_, seen)
			return has(seen, "open", 3)
		end,
	},
	{
		id = "ranking",
		code = "t",
		icon = "queens",
		text = {
			mouse = "Click the top of the leaderboard to fold it away",
			touch = "See everyone's Power: More, then Colonies",
			gamepad = "Choose the top of the leaderboard to fold it away",
		},
		learn = { "ranking" },
		ready = function(_, seen)
			return has(seen, "played", 600)
		end,
		mark = "ranking",
	},
	{
		id = "route",
		code = "u",
		icon = "swarm",
		text = {
			mouse = "Armies follow a route now: Army, then Add to route",
			touch = "Armies follow a route now: Army, then Add to route",
			gamepad = "Armies follow a route now: Army, then Add to route",
		},
		learn = { "QueueConquest" },
		ready = function(me)
			return me.research.done[routes] == true
		end,
		mark = "menu:swarm",
	},
	{
		id = "overhead",
		code = "v",
		icon = "picnic",
		text = {
			mouse = "War Table: press Overhead in Army to see the whole yard",
			touch = "War Table: tap Overhead in Army to see the whole yard",
			gamepad = "War Table: choose Overhead in Army to see the whole yard",
		},
		learn = { "overhead" },
		ready = function(me)
			return tables(me) > 0
		end,
		mark = "menu:swarm",
	},
	{
		id = "runners",
		code = "w",
		icon = "worker",
		text = {
			mouse = "Press Auto in the Shop and your runners buy it",
			touch = "Tap Auto in the Shop and your runners buy it",
			gamepad = "Choose Auto in the Shop and your runners buy it",
		},
		learn = { "SetAutoBuy" },
		ready = function(me)
			return runners(me) > 0
		end,
		mark = "menu:shop",
	},
	{
		id = "tomorrow",
		code = "F",
		again = "G",
		icon = "calendar",
		text = {
			mouse = "Come back every day for a free prize: More, then Daily",
			touch = "Come back every day for a free prize: More, then Daily",
			gamepad = "Come back every day for a free prize: More, then Daily",
		},
		say = function(me)
			local day = Daily.days[Daily.next(me)]
			local prize = if day.building
				then `a free {Buildings.get(day.building).name}`
				elseif day.minutes then "a big bag of Sugar"
				else `{day.amber} Amber`
			return `Come back tomorrow for {prize}!`
		end,
		learn = {},
		done = function(me)
			return me.daily.claimed > 1
		end,
		ready = function(me, seen)
			-- before most visits end, once today's has been taken
			return has(seen, "played", 1500) and me.daily.claimed > 0 and not Daily.ready(me, Clock.now())
		end,
	},
	{
		id = "codes",
		code = "x",
		icon = "gift",
		text = {
			mouse = "Codes give free Sugar and Amber: Shop, then Codes",
			touch = "Codes give free Sugar and Amber: Shop, then Codes",
			gamepad = "Codes give free Sugar and Amber: Shop, then Codes",
		},
		learn = { "RedeemCode" },
		done = function(me)
			return next(me.codes) ~= nil
		end,
		ready = function(_, seen)
			return has(seen, "played", 900)
		end,
		mark = "menu:shop",
	},
	{
		id = "land_free",
		code = "L",
		icon = "flag",
		text = {
			mouse = "Your land goes free when you leave. Come back and get it again!",
			touch = "Your land goes free when you leave. Come back and get it again!",
			gamepad = "Your land goes free when you leave. Come back and get it again!",
		},
		learn = { "TakeLandBack" },
		ready = function(me)
			return me.derived.conquered > 0
		end,
	},
	{
		id = "trophies",
		code = "A",
		icon = "trophy",
		text = {
			mouse = "Trophies come from rivals, land and bosses: Clan, then Trophies",
			touch = "Trophies come from rivals, land and bosses: Clan, then Trophies",
			gamepad = "Trophies come from rivals, land and bosses: Clan, then Trophies",
		},
		learn = { "trophies" },
		ready = function(me)
			return me.supercolony.id ~= nil
		end,
		mark = "menu:supercolony",
	},
	{
		id = "prestige",
		code = "H",
		icon = "prestige",
		text = {
			mouse = "Sell a lot to prestige: a new mound and boosts for ever!",
			touch = "Sell a lot to prestige: a new mound and boosts for ever!",
			gamepad = "Sell a lot to prestige: a new mound and boosts for ever!",
		},
		learn = {},
		done = function(me)
			return me.prestige.level > 0
		end,
		ready = function(me)
			local share = Prestige.share(me)
			return share >= 0.04 and share < 0.9
		end,
		mark = "chip:prestige",
	},
	-- The game shows or says these at the right moment itself, so they only stand on the list.
	{
		id = "rotate",
		code = "y",
		icon = "mandibles",
		text = {
			mouse = "Placing something? R turns it",
			touch = "Placing something? Drag it into place, tap Rotate to turn it",
			gamepad = "Placing something? X turns it",
		},
		keys = { mouse = "R", gamepad = "X" },
		learn = { "rotate" },
	},
	{
		id = "drops",
		code = "z",
		icon = "amber",
		text = {
			mouse = "Amber falls on your land now and then. Run over it",
			touch = "Amber falls on your land now and then. Run over it",
			gamepad = "Amber falls on your land now and then. Run over it",
		},
		learn = {},
		done = function(me)
			return (me.stats.drop or 0) > 0
		end,
	},
	{
		id = "visit",
		code = "B",
		icon = "flag",
		text = {
			mouse = "Pick any place on the yard's map, then Go there",
			touch = "Pick any place on the yard's map, then Go there",
			gamepad = "Pick any place on the yard's map, then Go there",
		},
		learn = { "Visit" },
		ready = function(_, seen)
			return has(seen, "open:colony", 3)
		end,
	},
	{
		id = "booth",
		code = "P",
		icon = "flag",
		text = {
			mouse = "Want extra powers? See the Passes booth at the market!",
			touch = "Want extra powers? See the Passes booth at the market!",
			gamepad = "Want extra powers? See the Passes booth at the market!",
		},
		learn = { "booth" },
		done = function(me)
			return next(me.passes) ~= nil
		end,
		ready = function(_, seen)
			return has(seen, "stall", 3)
		end,
	},
	{
		id = "member",
		code = "C",
		icon = "robux",
		text = {
			mouse = "Roblox Plus and Premium give gifts here: Shop, then Passes",
			touch = "Roblox Plus and Premium give gifts here: Shop, then Passes",
			gamepad = "Roblox Plus and Premium give gifts here: Shop, then Passes",
		},
		learn = { "ClaimMember" },
		done = function(me)
			return me.member.day > 0
		end,
		ready = function(_, seen)
			return has(seen, "played", 1500)
		end,
	},
} :: { Tip }

local function noted(me: Types.PlayerState, setting: string, tip: Tip): boolean
	local codes = me.settings[setting]
	return type(codes) == "string" and codes:find(tip.code, 1, true) ~= nil
end

-- Whether the player has used this themselves.
function Tips.known(me: Types.PlayerState, tip: Tip): boolean
	return noted(me, Tips.DONE, tip) or (tip.done ~= nil and tip.done(me))
end

-- Whether it was on the screen as often as it may be.
function Tips.shown(me: Types.PlayerState, tip: Tip): boolean
	local codes = me.settings[Tips.SHOWN]
	return type(codes) == "string" and codes:find(tip.again or tip.code, 1, true) ~= nil
end

-- What to show next on this device, if anything.
function Tips.pick(kind: Kind, me: Types.PlayerState, seen: Seen): Tip?
	for _, tip in Tips.list do
		if
			(tip.text :: any)[kind]
			and tip.ready
			and not Tips.known(me, tip)
			and not Tips.shown(me, tip)
			and tip.ready(me, seen)
		then
			return tip
		end
	end
	return nil
end
return Tips
