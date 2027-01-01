--!strict
-- What to do next, one at a time, once the tutorial is over. Ordered so that something is always about ten minutes away
-- and a new part of the game turns up regularly. Both sides read these: the client to show, the server to pay.
local Types = require(script.Parent.Parent.Types)
local Buildings = require(script.Parent.Buildings)
local Game = require(script.Parent.Game)
local Minigames = require(script.Parent.Minigames)
local Rarity = require(script.Parent.Rarity)
local Territories = require(script.Parent.Territories)
local Lineup = require(script.Parent.Parent.Logic.Lineup)

export type Goal = {
	id: string,
	text: string, -- what to do, the verb first
	why: string, -- what it is good for
	icon: string,
	open: string, -- screen that helps with it, or "land" to buy some
	tab: string?,
	walk: string?, -- the lesson that shows how, see Config/Walkthroughs
	need: number,
	amber: number,
	side: boolean?, -- takes others or a lot of Amber, so it never holds up the goals after it
	have: (me: Types.PlayerState) -> number,
	-- For what isn't always there: "side" as above, "skip" = stepped over as if it did not exist
	when: ((me: Types.PlayerState) -> "now" | "side" | "skip")?,
	fill: ((me: Types.PlayerState) -> (string, string?, string?))?, -- text and tab for this player, and another screen if
	-- something else has to be done first (then no lesson)
}

local function count(map: { [any]: any }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

local function foragers(rarity: string): (Types.PlayerState) -> number
	local least = table.find(Rarity.order, rarity) :: number
	return function(me)
		local n = 0
		for _, b in me.buildings do
			local def = Buildings.byId[b.id]
			if def and b.built and def.material and (table.find(Rarity.order, def.rarity) or 0) >= least then
				n += 1
			end
		end
		return n
	end
end

local function stat(name: string): (Types.PlayerState) -> number
	return function(me)
		return me.stats[name] or 0
	end
end

local startLand = #Game.START_CHUNKS
local list: { Goal } = {
	{ -- the first one can be paid for right after the tutorial
		id = "learn_1",
		text = "Learn a skill",
		why = "It makes your ants better!",
		icon = "research",
		open = "research",
		walk = "skills",
		need = 1,
		amber = 10,
		have = stat("research"),
	},
	{
		id = "capture_2",
		text = "Take a second place in the yard",
		why = "You get a free queen egg!",
		icon = "flag",
		open = "colony",
		walk = "outpost",
		need = 2,
		amber = 5,
		have = stat("capture"),
		fill = function(me) -- soldiers first, while the army can't win the easy fort in front of its mound
			local first, power = Territories.first, me.derived.power
			if power < Lineup.worth(first, first.defenders, power) * Territories.war.odds[2].from then
				return "Get more soldiers for a second place", "barracks", "shop"
			end
			return "Take a second place in the yard", nil, nil
		end,
	},
	{
		id = "foragers_4",
		text = "Build 4 foragers",
		why = "More goods, more Sugar!",
		icon = "m:seeds",
		open = "shop",
		tab = "foragers",
		need = 4,
		amber = 5,
		have = foragers("Common"),
	},
	{
		id = "queen_1",
		text = "Get your first queen",
		why = "She makes your ants stronger!",
		icon = "queens",
		open = "queens",
		walk = "queen",
		need = 1,
		amber = 25,
		have = function(me)
			-- where Roblox allows no invitations nobody may be stuck on this
			return if me.derived.noInvites then 1 else count(me.queens.met)
		end,
	},
	{
		id = "power", -- opens the Ant Games
		text = `Reach {Minigames.POWER} Power`,
		why = "It opens the Ant Games!",
		icon = "soldier",
		open = "shop",
		tab = "barracks",
		need = Minigames.POWER,
		amber = 10,
		have = Minigames.power,
	},
	{
		id = "uncommon",
		text = "Build an Uncommon forager",
		why = "It makes much more!",
		icon = "m:leaves",
		open = "shop",
		tab = "foragers",
		need = 1,
		amber = 10,
		have = foragers("Uncommon"),
	},
	{
		id = "capture_3",
		text = "Take 3 places in the yard",
		why = "More workers, more Sugar!",
		icon = "flag",
		open = "colony",
		walk = "outpost",
		need = 3,
		amber = 10,
		have = stat("capture"),
	},
	{ -- only while a wild colony is there for it, see RivalService
		id = "rival",
		text = "Beat your rival",
		why = "It wants your land! Big prize!",
		icon = "swarm",
		open = "colony",
		need = 1,
		amber = 25,
		have = stat("rival"),
		when = function(me)
			local rival = me.derived.rival
			return if not rival then "skip" elseif rival.late then "side" else "now"
		end,
		fill = function(me)
			local rival = me.derived.rival
			if rival then
				return `Beat {rival.name}'s mound`, "home_" .. rival.slot
			end
			return "Beat your rival", nil
		end,
	},
	{
		id = "quest_1",
		text = "Finish a daily quest",
		why = "You get free Amber!",
		icon = "quests",
		open = "quests",
		walk = "quests",
		need = 1,
		amber = 10,
		have = function(me)
			return me.quests.completed
		end,
	},
	{
		id = "land_1",
		text = "Buy more land",
		why = "More room to build!",
		icon = "shovel",
		open = "land",
		walk = "land",
		need = 1,
		amber = 10,
		have = function(me)
			return count(me.land) - startLand
		end,
	},
	{
		id = "rare",
		text = "Build a Rare forager",
		why = "It makes even more!",
		icon = "m:berry",
		open = "shop",
		tab = "foragers",
		need = 1,
		amber = 20,
		have = foragers("Rare"),
	},
	{
		id = "clan",
		text = "Join a clan",
		why = "Play with friends!",
		side = true,
		icon = "supercolony",
		open = "supercolony",
		walk = "clan",
		need = 1,
		amber = 30,
		have = function(me)
			return if me.supercolony.id then 1 else 0
		end,
	},
	{
		id = "tinker",
		text = "Build a workshop",
		why = "Then you can craft!",
		icon = "craft",
		open = "shop",
		tab = "special",
		walk = "craft",
		need = 1,
		amber = 25,
		have = function(me)
			for _, b in me.buildings do
				if b.id == "tinker_burrow" and b.built then
					return 1
				end
			end
			return 0
		end,
	},
	{
		id = "epic",
		text = "Build an Epic forager",
		why = "It makes a lot more!",
		icon = "m:honey",
		open = "shop",
		tab = "foragers",
		need = 1,
		amber = 30,
		have = foragers("Epic"),
	},
	{
		id = "boss",
		text = "Hit a giant boss",
		why = "You get a big prize!",
		icon = "event",
		open = "colony",
		need = 1,
		amber = 30,
		have = stat("bossDamage"),
	},
	{
		id = "legendary",
		text = "Build a Legendary forager",
		why = "Only few players have one!",
		icon = "m:quartz",
		open = "shop",
		tab = "foragers",
		need = 1,
		amber = 60,
		have = foragers("Legendary"),
	},
	{
		id = "mythic",
		text = "Build a Mythic forager",
		why = "The best there is!",
		icon = "m:stormglass",
		open = "shop",
		tab = "foragers",
		need = 1,
		amber = 100,
		have = foragers("Mythic"),
	},
}

local Goals = { list = list, byId = {} :: { [string]: Goal } }
for _, goal in list do
	Goals.byId[goal.id] = goal
end

function Goals.claimKey(id: string): string
	return "goal_" .. id
end

local function whenOf(goal: Goal, me: Types.PlayerState): string
	return if goal.when then goal.when(me) elseif goal.side then "side" else "now"
end
local function filled(goal: Goal?, me: Types.PlayerState): Goal?
	if goal and goal.fill then
		local own = table.clone(goal)
		local text, tab, open = goal.fill(me)
		own.text, own.tab = text, tab
		if open then
			own.open, own.walk = open, nil
		end
		return own
	end
	return goal
end

-- What comes after this one, so that there is always something to look forward to.
function Goals.following(me: Types.PlayerState, goal: Goal): Goal?
	local at = table.find(list, Goals.byId[goal.id])
	for i = (at or #list) + 1, #list do
		if
			whenOf(list[i], me) == "now"
			and not me.claims[Goals.claimKey(list[i].id)]
			and list[i].have(me) < list[i].need
		then
			return filled(list[i], me)
		end
	end
	return nil
end

-- The first one not claimed yet, or nil when all are done. A side goal waits until the end, unless it is reached before.
function Goals.current(me: Types.PlayerState): Goal?
	local later: Goal? = nil
	for _, goal in list do
		if not me.claims[Goals.claimKey(goal.id)] then
			local when = whenOf(goal, me)
			if when == "now" or goal.have(me) >= goal.need then
				return filled(goal, me)
			elseif when == "side" then
				later = later or goal
			end
		end
	end
	return filled(later, me)
end
return Goals
