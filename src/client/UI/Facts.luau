--!strict
-- Turns catalogue rows and state into the short texts the screens show. Pure, so it is tested without any interface.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Goals = require(Shared.Config.Goals)
local Bots = require(Shared.Config.Bots)
local Buildings = require(Shared.Config.Buildings)
local Challenges = require(Shared.Config.Challenges)
local Hourly = require(Shared.Config.Hourly)
local Materials = require(Shared.Config.Materials)
local Mutations = require(Shared.Config.Mutations)
local Queens = require(Shared.Config.Queens)
local Quests = require(Shared.Config.Quests)
local Raids = require(Shared.Config.Raids)
local Rarity = require(Shared.Config.Rarity)
local Research = require(Shared.Config.Research)
local Shop = require(Shared.Config.Shop)
local Spells = require(Shared.Config.Spells)
local Territories = require(Shared.Config.Territories)
local Units = require(Shared.Config.Units)
local Digging = require(Shared.Logic.Digging)
local Economy = require(Shared.Logic.Economy)
local Lineup = require(Shared.Logic.Lineup)
local Permanent = require(Shared.Logic.Permanent)
local Production = require(Shared.Logic.Production)
local Format = require(Shared.Util.Format)

export type Fact = { icon: string, text: string }

local Facts = {}

local function pct(n: number): string
	return string.format("%d%%", math.round(n * 100))
end
Facts.pct = pct

local PILE = Buildings.get("crumb_pile")
-- What a number of workers is good for, in the forager everyone knows.
function Facts.fills(workers: number): string
	local piles = workers // (PILE.jobs or 1)
	return if piles < 1 then "" else `, fills {piles} {PILE.name}{if piles > 1 then "s" else ""}`
end

-- The same for a player who has foragers already: what this chamber would do for them, right now.
function Facts.chamber(me: Types.PlayerState, def: Types.BuildingDef): string
	local derived = me.derived
	local more = math.floor((def.workers or 0) * derived.workerMult)
	local room = derived.workerCap - derived.workers
	local needed = derived.jobs - derived.employed
	if derived.employed == 0 then
		return Facts.headline(def).text
	elseif needed <= 0 then
		return `+{Format.short(more)} workers for new foragers`
	elseif room <= 0 then
		local learn = Facts.raises(me, "workers.cap")
		return if learn
			then `+{Format.short(more)} workers. No room! Learn {learn.name}`
			else `+{Format.short(more)} workers. No room left!`
	end
	local gain = Production.gain(me.buildings, derived.output, math.min(more, room)) or 0
	return `+{Format.short(more)} workers: {if gain < 0.01 then "a bit" else Facts.pct(gain)} more goods`
end

-- The one line that sells a building: what it makes, houses or hatches.
function Facts.headline(def: Types.BuildingDef): Fact
	if def.material and def.rate then
		return {
			icon = "m:" .. def.material,
			text = `{Format.short(def.rate)} {Materials.byId[def.material].name}/10s`,
		}
	elseif def.workers then
		return { icon = "worker", text = `+{def.workers} workers{Facts.fills(def.workers)}` }
	elseif def.unit then
		return { icon = "soldier", text = `{def.squad or 1}x {Units.byId[def.unit].name}` }
	elseif def.kind == "decor" then
		return { icon = "heart", text = "Decoration" }
	elseif def.tag == "storage" then
		return {
			icon = "stash",
			text = `Room for {Format.short(Game.BASE["storage.cap"])} goods`,
		}
	elseif def.aura then
		return { icon = "speed", text = `Reaches {def.aura.radius} tiles` }
	end
	return { icon = "craft", text = "Utility" }
end

-- What a barracks from the Night Market is worth without its power: beside the squad sold for Sugar at the same rarity that
-- comes closest. Nil for every other building.
local function might(def: Types.BuildingDef): number
	local unit = Units.byId[def.unit or ""]
	return (def.squad or 1) * math.sqrt(unit.hp * unit.damage / unit.cooldown)
end
function Facts.compare(def: Types.BuildingDef): Fact?
	local power = Units.powers[def.unit or ""]
	if power and power.kind == "champion" then
		return { icon = "mandibles", text = "Beats your best soldier" }
	elseif not def.unit or not def.amber then
		return nil
	elseif Units.byId[def.unit].class == "support" then
		return { icon = "heart", text = "Grows with your army" }
	end
	local name, squad, gap, share = nil :: string?, 1, math.huge, 1
	for _, other in Buildings.list do
		if other.unit and other.shop and other.rarity == def.rarity then
			local ratio = might(def) / might(other)
			if math.abs(math.log(ratio)) < gap then
				name, squad = Units.byId[other.unit].name, other.squad or 1
				gap, share = math.abs(math.log(ratio)), ratio
			end
		end
	end
	if not name then
		return nil
	end
	-- the whole squad beside the whole squad there; short, a phone has one line for it
	return {
		icon = "mandibles",
		text = `{if share < 0.95 then "Almost" else "Like"} {if squad == 1 then "a" else `{squad}x`} {name}`,
	}
end

-- The power of the ant that hatches here, in one sentence.
function Facts.power(def: Types.BuildingDef): string?
	local power = Units.powers[def.unit or ""]
	return if power then `{power.name}: {power.text}` else nil
end

-- Sugar a minute from a forager with all its workers, at the usual price.
function Facts.earns(def: Types.BuildingDef): number
	return if def.material and def.rate then Materials.byId[def.material].price * def.rate * 6 else 0
end

---------------------------------------------------------------- mutations

-- The server never touches a building that has one: nothing is replaced and nothing gets worse.
Facts.POOL_WHAT = "A mutation makes a building better for good. This pool mutates those in reach, one by one."
Facts.POOL_KEEPS = "Each building mutates only once, never for the worse. After that you can't stash it."

-- 0..1
function Facts.mutationChance(mutation: Mutations.MutationDef): number
	local all = 0
	for _, m in Mutations.list do
		all += m.weight
	end
	return mutation.weight / all
end

-- What a mutation does for this building, in plain words.
function Facts.mutated(def: Types.BuildingDef, mutation: Mutations.MutationDef): string
	return if def.unit
		then `{mutation.name}: soldiers {pct(mutation.soldiers - 1)} stronger`
		else `{mutation.name}: makes {mutation.mult}x the goods`
end

-- How long one pool needs for one building, on average.
function Facts.poolPace(pool: Types.BuildingDef): string
	local seconds = Game.MUTATE_SECONDS / (pool.aura :: Types.Aura).pct
	return `About one mutation every {math.round(seconds / 60)} minutes.`
end

local function canMutate(def: Types.BuildingDef): boolean
	return Buildings.isForager(def) or def.unit ~= nil
end
-- Buildings in reach of this pool: how many are still to change, and how many have.
function Facts.poolReach(me: Types.PlayerState, uid: string): (number, number)
	local left, done = 0, 0
	for _, b in me.buildings do
		if b.built and canMutate(Buildings.get(b.id)) and Production.inReach(me.buildings[uid], b) then
			if b.mutation then
				done += 1
			else
				left += 1
			end
		end
	end
	return left, done
end

-- What a pool near by may make of this building, in its own numbers; nil if there is none or it has changed already.
function Facts.mayMutate(me: Types.PlayerState, uid: string): string?
	local b = me.buildings[uid]
	local def = Buildings.get(b.id)
	if not b.built or b.mutation or not canMutate(def) then
		return nil
	end
	local near = false
	for _, pool in me.buildings do
		local aura = Buildings.get(pool.id).aura
		near = near or (aura ~= nil and aura.stat == "mutate" and Production.inReach(pool, b))
	end
	if not near then
		return nil
	end
	local output = me.derived.output[uid]
	local now = if def.unit then Units.byId[def.unit].hp elseif output then output.rate * 60 else 0
	local values = {}
	for i, m in Mutations.list do
		values[i] = if now > 0
			then Format.short(now * (if def.unit then m.soldiers else m.mult))
			else `{m.mult}x`
	end
	local last = table.remove(values)
	local all = `{table.concat(values, ", ")} or {last}`
	return if def.unit
		then `Mutation: {Format.short(now)} health becomes {all}`
		elseif now > 0 then `Mutation: {Format.short(now)} becomes {all}`
		else `Mutation: makes {all} the goods`
end

----------------------------------------------------------------

-- Everything worth knowing about a building, for its details panel. `mutation` = the one it has.
function Facts.building(def: Types.BuildingDef, mutation: Mutations.MutationDef?): { Fact }
	local stronger = if mutation then mutation.soldiers else 1
	local out: { Fact } = { Facts.headline(def) }
	if def.material and def.rate then
		table.insert(out, {
			icon = "sugar",
			text = `{Format.short(Facts.earns(def))} Sugar / min`,
		})
		table.insert(out, { icon = "worker", text = `Needs {def.jobs or 1} workers` })
		table.insert(out, {
			icon = "stash",
			text = `Room for {Format.short(def.rate / 10 * Game.CARRY_SECONDS)} more`,
		})
	end
	if def.majors and def.majors > 0 then
		table.insert(out, { icon = "worker", text = `{def.majors} can be super workers` })
	end
	if def.prestige and def.aura then
		local more = pct(def.aura.pct)
		table.insert(out, {
			icon = "speed",
			text = if def.aura.stat == "forage.rate"
				then `{more} faster foragers`
				elseif def.aura.stat == "unit.hp" then `{more} tougher soldiers`
				else `{more} stronger hits`,
		})
	end
	if def.tag == "storage" and def.aura then
		table.insert(out, { icon = "speed", text = `Reaches {def.aura.radius} tiles` })
	end
	local compared = Facts.compare(def)
	if compared then
		table.insert(out, compared)
	end
	if def.unit then
		local unit = Units.byId[def.unit]
		table.insert(out, { icon = "heart", text = `{Format.short(unit.hp * stronger)} health` })
		if unit.damage > 0 then
			table.insert(out, {
				icon = "mandibles",
				text = `{Format.short(unit.damage * stronger / unit.cooldown)} damage / s`,
			})
		end
		table.insert(out, { icon = "clock", text = `Hatches every {Format.time(def.spawnInterval or 0)}` })
	end
	if def.buildTime > 0 then
		table.insert(out, { icon = "shovel", text = `{Format.time(def.buildTime)} to dig` })
	end
	return out
end

-- Rewards for holding a kind of territory.
function Facts.bonuses(kind: Types.TerritoryKindDef): { Fact }
	local out: { Fact } = {}
	if kind.workers > 0 then
		table.insert(out, { icon = "worker", text = `+{kind.workers} workers` })
	end
	if kind.income > 0 then
		table.insert(out, { icon = "sugar", text = `+{pct(kind.income)} income` })
	end
	if kind.research > 0 then
		table.insert(out, { icon = "research", text = `+{pct(kind.research)} learning speed` })
	end
	if kind.kind == "Home" then
		table.insert(out, { icon = "sugar", text = `You get {pct(Game.HOME_TRIBUTE)} of its sales` })
	end
	return out
end

-- How the player's soldiers compare with what holds a wild place, waves included.
export type Odds = { need: number, text: string, level: "good" | "even" | "bad" }
function Facts.odds(me: Types.PlayerState, kind: Types.TerritoryKindDef, guards: { Types.Posting }?): Odds
	local need = Lineup.worth(kind, guards or kind.defenders, me.derived.power)
	local ratio = me.derived.power / need
	for _, row in Territories.war.odds do
		if ratio >= row.from then
			return { need = need, text = row.text, level = row.level :: any }
		end
	end
	error("the last row fits everyone")
end

-- How many times a boost that runs right now multiplies what it is for: 1 without one.
function Facts.boosted(me: Types.PlayerState, key: string, now: number): number
	for _, boost in Shop.boosts do
		if boost.key == key and (me.boosts[key] or 0) > now then
			return boost.modifiers[1].value
		end
	end
	return 1
end
-- "2x Sugar 12:30", while it runs
function Facts.boostLine(me: Types.PlayerState, key: string, now: number): string?
	local times = Facts.boosted(me, key, now)
	local word = if key == "sugar" then "Sugar" else "Speed"
	return if times > 1 then `{times}x {word} {Format.time(me.boosts[key] - now)}` else nil
end

-- What the two currencies are for and where they come from, in one line.
Facts.ABOUT = {
	amber = "Amber invites queens and buys special buildings. You get it for goals, quests, gifts and bosses!",
	sugar = "Sugar buys buildings, land and skills. Collect your goods and sell them to get more!",
} :: { [string]: string }

function Facts.hasBarracks(me: Types.PlayerState): boolean
	for _, b in me.buildings do
		local def = Buildings.byId[b.id]
		if def and def.unit and b.built then
			return true
		end
	end
	return false
end

-- "2x Centipede, elite", one line per species, the strongest first.
export type Guard = { unit: Types.UnitDef, count: number, elite: boolean }
function Facts.guards(list: { Types.Posting }): { Guard }
	local out: { Guard }, seen = {}, {} :: { [string]: Guard }
	for _, p in list do
		local guard = seen[p.unit] :: Guard
		if not seen[p.unit] then
			guard = { unit = Units.byId[p.unit], count = 0, elite = false }
			seen[p.unit] = guard
			table.insert(out, guard)
		end
		guard.count += p.count
		guard.elite = guard.elite or (p.boost or 1) >= Territories.war.ELITE
	end
	table.sort(out, function(a, b)
		local pa, pb = Lineup.power(a.unit), Lineup.power(b.unit)
		return if pa == pb then a.unit.id < b.unit.id else pa > pb
	end)
	return out
end

-- Ids of the territories a colony holds, the least useful first.
function Facts.held(world: Types.WorldState, owner: string): { string }
	local out: { string } = {}
	for _, def in Territories.list do
		local state = world.territories[def.id]
		if state and state.owner == owner then
			table.insert(out, def.id)
		end
	end
	local function worth(id: string): number
		return Territories.worth(Territories.kinds[Territories.byId[id].kind])
	end
	table.sort(out, function(a, b)
		local x, y = worth(a), worth(b)
		return if x == y then a < b else x < y
	end)
	return out
end

function Facts.questText(def: Types.QuestDef): string
	return (def.text:gsub("%%s", Format.commas(def.target)))
end

-- "done" | "active" | "ready" | "poor" (only sugar is missing) | "locked"
function Facts.researchState(me: Types.PlayerState, def: Types.ResearchDef): string
	if me.research.done[def.id] then
		return "done"
	elseif me.research.active[def.id] then
		return "active"
	end
	for _, id in def.requires do
		if not me.research.done[id] then
			return "locked"
		end
	end
	return if me.sugar >= def.cost then "ready" else "poor"
end

local function count(map: { [string]: any }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end
Facts.count = count

-- Research the player could start this second; shown as the badge on the HUD.
function Facts.researchReady(me: Types.PlayerState): number
	if count(me.research.active) >= me.derived.researchSlots then
		return 0
	end
	local n = 0
	for _, def in Research.list do
		if Facts.researchState(me, def) == "ready" then
			n += 1
		end
	end
	return n
end

function Facts.questsReady(me: Types.PlayerState): number
	local n = 0
	for _, slot in me.quests.slots do
		local def = Quests.byId[slot.id]
		if def and not slot.claimed and slot.progress >= def.target then
			n += 1
		end
	end
	return n
end

-- What a quest pays this player: research raises it.
function Facts.questAmber(me: Types.PlayerState, amber: number): number
	local bonus = 1
	for id in me.research.done do
		local def = Research.byId[id]
		if def then
			for _, m in def.modifiers do
				bonus += if m.stat == "amber.gain" and m.op == "pct" then m.value else 0
			end
		end
	end
	return math.floor(amber * bonus)
end

function Facts.hourlyText(slot: Types.HourlySlot): string
	local def = Hourly.byId[slot.id]
	local text = if slot.target == 1 and def.one then def.one else def.text
	local material = if slot.arg then Materials.byId[slot.arg] else nil
	return (text:gsub("%%s", Format.short(slot.target))) .. (if material then material.name else "")
end

function Facts.challengeText(c: Challenges.Challenge, step: number): string
	local need = c.steps[step]
	return if need == 1 and c.one then c.one else (c.text:gsub("%%s", Format.short(need)))
end

-- Things to claim on each tab of the quests window. The daily tab counts the reward track too.
function Facts.dailyClaims(me: Types.PlayerState): number
	local track = me.quests.completed >= (me.quests.tierClaimed + 1) * Game.QUEST_TIER_SIZE
	return Facts.questsReady(me) + (if track then 1 else 0)
end
function Facts.hourlyClaims(me: Types.PlayerState): number
	local n = if not me.hourly.bonus and Hourly.allDone(me.hourly.slots) then 1 else 0
	for _, slot in me.hourly.slots do
		n += if Hourly.done(slot) and not slot.claimed then 1 else 0
	end
	return n
end
function Facts.challengeClaims(me: Types.PlayerState): number
	local n = 0
	for _, c in Challenges.list do
		n += if Challenges.waiting(me, c) > 0 then 1 else 0
	end
	return n
end
-- The badge on the Quests button.
function Facts.claims(me: Types.PlayerState): number
	return Facts.dailyClaims(me) + Facts.hourlyClaims(me) + Facts.challengeClaims(me)
end

-- Workers at one of the player's foragers, and how many it wants.
function Facts.crew(me: Types.PlayerState, uid: string): (number, number)
	local output, b = me.derived.output[uid], me.buildings[uid]
	local wanted = if output and output.jobs then output.jobs elseif b then Buildings.get(b.id).jobs else nil
	return if output then output.crew or 0 else 0, math.max(1, wanted or 1)
end

-- The Workers counter, whether it is bad news, and what it means in one sentence. The number they own comes first and
-- the rest in words, or workers won in battle would seem to change nothing; see Facts.diggers.
function Facts.workforce(me: Types.PlayerState): (string, boolean, string)
	local have, wanted = me.derived.workers, me.derived.jobs
	local own = `Workers: {Format.short(have)}`
	if wanted > have then
		local learn = if have >= me.derived.workerCap then Facts.raises(me, "workers.cap") else nil
		return `{own}, {Format.short(wanted - have)} needed`,
			true,
			if learn
				then `You have no room for more workers. Learn {learn.name}, then build a chamber!`
				else `Your foragers need {wanted - have} more workers. Build a chamber! It is a home for workers.`
	end
	return `{own}, {Format.short(have - wanted)} free`,
		false,
		if wanted == 0
			then `You have {have} workers. Build foragers to give them jobs!`
			elseif
				have > wanted
			then `Every job is filled. Free workers: {have - wanted}. Build more foragers!`
			else "Every job is filled. New foragers will need more workers!"
end

-- The Diggers counter. Not "9/11": beside counters that show how many there are of how many can be, that reads as two
-- more to buy.
function Facts.diggers(derived: { [string]: any }): string
	return `Diggers: {derived.diggers}, {math.max(0, derived.diggers - derived.diggersBusy)} free`
end

-- The countdown of a site: the work left. It runs as many times faster than a clock as there are diggers on it.
function Facts.digLeft(b: Types.Building, now: number): string?
	return if b.doneAt then Format.time(Digging.left(b, now)) else nil
end

-- What the diggers on one site mean, for its card.
function Facts.digSpeed(count: number, all: boolean): string
	if count <= 1 then
		return "1 digger works here. Send more to go faster!"
	end
	return `{if all then "All " else ""}{count} diggers work here: {count} times as fast`
end

-- Where to get more of what this building gives, once there are as many of it as may be.
function Facts.others(me: Types.PlayerState, def: Types.BuildingDef): string?
	local modifier = if def.modifiers then def.modifiers[1] else nil
	if not modifier then
		return nil
	end
	local function gives(modifiers: { Types.Modifier }?): boolean
		for _, m in modifiers or {} :: { Types.Modifier } do
			if m.stat == modifier.stat and m.value > 0 then
				return true
			end
		end
		return false
	end
	local ways: { string } = {}
	for _, node in Research.list do
		if gives(node.modifiers) and not me.research.done[node.id] then
			table.insert(ways, `learn {node.name}`)
			break
		end
	end
	for _, other in Buildings.list do
		if gives(other.modifiers) and (other.shop or other.amber) and Economy.room(me, other) > 0 then
			table.insert(ways, `{if other.amber then "find" else "buy"} the {other.name}`)
			break
		end
	end
	for _, queen in Queens.list do
		if gives(queen.modifiers) and not me.queens.owned[queen.id] then
			table.insert(ways, `invite {queen.name}`)
			break
		end
	end
	return if #ways > 0 then `For more, {table.concat(ways, " or ")}!` else nil
end

-- What waits in a granary, the most first, with its total.
export type Pile = { id: string, amount: number }
function Facts.granary(b: Types.Building?): ({ Pile }, number)
	local list: { Pile }, total = {}, 0
	local goods: { [string]: number } = if b and b.goods then b.goods else {}
	for id, amount in goods do
		if Materials.byId[id] and amount >= 1 then
			table.insert(list, { id = id, amount = amount })
			total += amount
		end
	end
	table.sort(list, function(x, y)
		return if x.amount == y.amount then x.id < y.id else x.amount > y.amount
	end)
	return list, total
end
-- The next research that raises a stat, for hints like "Learn Wide Granaries". Nil once all of it is learned.
function Facts.raises(me: Types.PlayerState, stat: string): Types.ResearchDef?
	local found: Types.ResearchDef? = nil
	for _, def in Research.list do
		for _, m in def.modifiers do
			if m.stat == stat and not me.research.done[def.id] and (not found or def.cost < found.cost) then
				found = def
			end
		end
	end
	return found
end

Facts.NEAR = 0.8 -- the share from which on something counts as nearly full
-- How full something with a limit is: its text, the share for a bar, and whether it is worth a warning.
export type Fill = { text: string, share: number, level: "ok" | "near" | "full" }
function Facts.fill(held: number, cap: number): Fill
	local share = if cap > 0 then held / cap else 1
	local full = held >= cap
	return {
		text = if full
			then `Full! {Format.short(math.floor(held))}`
			else `{Format.short(math.floor(held))}/{Format.short(cap)}`,
		share = math.min(1, share),
		level = if full then "full" elseif share >= Facts.NEAR then "near" else "ok",
	}
end
-- How much of one material is carried.
function Facts.carried(me: Types.PlayerState, material: string): Fill
	return Facts.fill(me.materials[material] or 0, Economy.limit(me.derived.carry, material))
end
-- How much of it the colony has, carried and waiting together, against its limit: when that is full, foragers stop.
-- `waiting` is Production.waiting.
function Facts.colonyHas(me: Types.PlayerState, material: string, waiting: { [string]: number }): Fill
	local held = (me.materials[material] or 0) + (waiting[material] or 0)
	return Facts.fill(held, Economy.limit(me.derived.carry, material))
end
-- And of everything carried: "full" once nothing the foragers make has room left, "near" while some goods are at their limit.
-- `text` names what is full, or counts the goods.
function Facts.stash(me: Types.PlayerState): Fill
	local held, most, open = 0, 0, false
	local full: { string } = {}
	for _, def in Materials.list do
		local have = me.materials[def.id] or 0
		if have > 0 or me.derived.carry[def.id] then
			local limit = Economy.limit(me.derived.carry, def.id)
			held += have
			most += limit
			if have >= limit then
				table.insert(full, def.name)
			else
				open = true
			end
		end
	end
	local fill = Facts.fill(held, most)
	if #full > 0 then
		fill.level = if open then "near" else "full"
		fill.text = if not open
			then "Stash full!"
			elseif #full == 1 then `{full[1]} full!`
			else `{#full} goods full!`
	else
		fill.level = "ok"
	end
	return fill
end

---------------------------------------------------------------- research queue

function Facts.queue(me: Types.PlayerState): { string }
	return me.research.queue or {}
end

-- Whether this can join the queue: everything it needs is learned, being learned or in line before it.
function Facts.canQueue(me: Types.PlayerState, def: Types.ResearchDef): boolean
	local line = Facts.queue(me)
	if me.research.done[def.id] or me.research.active[def.id] or table.find(line, def.id) then
		return false
	end
	for _, id in def.requires do
		if not (me.research.done[id] or me.research.active[id] or table.find(line, id)) then
			return false
		end
	end
	return true
end

-- A slot is free, yet the first in line cannot start: it is only missing Sugar.
function Facts.queueWaits(me: Types.PlayerState): boolean
	local first = Research.byId[Facts.queue(me)[1] or ""]
	return first ~= nil
		and count(me.research.active) < me.derived.researchSlots
		and Facts.researchState(me, first) == "poor"
end

-- Sugar for selling everything held right now.
function Facts.stockValue(me: Types.PlayerState, prices: { [string]: number }): number
	local total = 0
	for id, amount in me.materials do
		if Materials.byId[id] then
			total += Economy.saleValue(id, amount, prices[id] or 1, me.derived.incomeMult)
		end
	end
	return total
end

-- What is carried and can be sold, the most precious first.
function Facts.goods(me: Types.PlayerState): { Types.MaterialDef }
	local list = {}
	for i = #Materials.list, 1, -1 do
		if (me.materials[Materials.list[i].id] or 0) > 0 then
			table.insert(list, Materials.list[i])
		end
	end
	return list
end

function Facts.slotOf(world: Types.WorldState, userId: string): string?
	for slot, plot in world.plots do
		if plot.owner == userId then
			return slot
		end
	end
	return nil
end

-- Sugar of a prize that follows the player's income.
function Facts.prize(me: Types.PlayerState, prize: { floor: number, minutes: number }): number
	return Economy.packSugar(me, prize.floor, prize.minutes / 60)
end

-- What beating somebody's base brings, said before the player attacks.
function Facts.spoils(
	me: Types.PlayerState,
	world: Types.WorldState,
	plot: Types.PublicPlot,
	friend: boolean
): { Fact }
	local S = Raids.spoils
	local owner = plot.owner :: string
	if plot.wild then
		local sugar = Facts.prize(me, Bots.MOUND_BONUS) * Raids.richer(plot.level or 1)
		if (plot.level or 1) >= Raids.level.MOST then
			return {
				{ icon = "swarm", text = "Beat it once more: gone for good!" },
				{
					icon = "sugar",
					text = `Wipe it out: {Format.short(math.floor(sugar + Facts.prize(me, Bots.wiped.bonus)))} Sugar`,
				},
			}
		end
		return {
			{ icon = "sugar", text = `Beat it: about {Format.short(math.floor(sugar))} Sugar` },
			{
				icon = "swarm",
				text = `It evolves when beaten. Beat level {Raids.numerals[Raids.level.MOST]}: gone for good`,
			},
		}
	end
	if plot.protectedUntil or friend then
		return {}
	end
	local revenge = me.derived.revenge
	local avenging = revenge ~= nil and revenge.id == owner
	local row = world.leaders[owner]
	if row and me.derived.power > Game.BULLY * math.max(Game.BULLY_FLOOR, row.power or 0) then
		return { { icon = "no", text = "Far weaker than you: no prize" } }
	elseif plot.beatenTill and not avenging then
		return { { icon = "no", text = "Beaten lately: no prize right now" } }
	end
	local most = Facts.prize(me, S.prize) * if avenging then S.REVENGE_TIMES else 1
	return {
		{
			icon = "sugar",
			text = `{if avenging then "Revenge" else "Beat them"}: up to {Format.short(math.floor(most))} Sugar`,
		},
		{ icon = "sell", text = `And +{math.round(S.BOOST * 100)}% on sales for {S.BOOST_TIME // 60} min` },
		{
			icon = "soldier",
			text = if avenging then "They beat you. Hit back!" else "Only if they fight back",
		},
	}
end

-- Why this queen can't cast her spell right now; nil when she can.
function Facts.spellTrouble(me: Types.PlayerState, queen: string, now: number): string?
	local wait = me.spells.readyAt - now
	if not table.find(me.queens.equipped, queen) or not Spells.byQueen[queen] then
		return "Only a crowned queen casts spells"
	elseif wait > 0 then
		return `Your spell is ready in {Format.time(math.ceil(wait))}`
	end
	return nil
end

-- Soldiers that the barracks of one army can field.
function Facts.squad(me: Types.PlayerState, key: string): number
	local n = 0
	for uid, b in me.buildings do
		local def = Buildings.byId[b.id]
		if def.unit and b.built and (me.assign[uid] or "1") == key then
			n += def.squad or 1
		end
	end
	return n
end

export type Target = {
	id: string,
	name: string,
	position: Vector3,
	kind: Types.TerritoryKindDef?, -- nil for an event outpost
	homeSlot: number?,
	defenders: number,
}
-- A territory or a live event outpost, whichever has this id.
function Facts.target(world: Types.WorldState, id: string): Target?
	local def = Territories.byId[id]
	if def then
		local state = world.territories[id]
		local home = if def.kind == "Home" then world.plots[tostring(def.homeSlot)] else nil
		return {
			id = id,
			name = if home and home.name then home.name else def.name,
			position = def.position,
			kind = Territories.kindOf(id, state),
			homeSlot = def.homeSlot,
			defenders = if state then state.defenders else 0,
		}
	end
	local outposts = world.event.outposts
	local outpost = outposts and outposts[id]
	if outpost then
		return {
			id = id,
			name = outpost.name,
			position = Vector3.new(outpost.x, 0, outpost.z),
			defenders = outpost.defenders,
		}
	end
	return nil
end

-- How many of the hotbar's own tools there are yet: Move and Army, right after the tutorial. Until then buildings take
-- their places, so the first building stands in slot 2 + Facts.tools(me). Slot 1 is always the Stash.
function Facts.tools(me: Types.PlayerState): number
	return if (tonumber(me.settings.tutorial) or 0) < Facts.TUTORIAL_DONE then 0 else 2
end

-- Hotbar order: pinned buildings first, then whatever else is in the stash, cheapest last.
Facts.PINS = { "pin4", "pin5", "pin6", "pin7", "pin8" } -- settings keys, named after the hotbar slot
-- `first`: the one a lesson wants to be placed now goes before all others.
function Facts.hotbar(me: Types.PlayerState, slots: number, first: string?): { string }
	local out: { string } = {}
	if first and (me.inventory[first] or 0) > 0 then
		table.insert(out, first)
	end
	for _, key in Facts.PINS do
		local id = me.settings[key]
		if type(id) == "string" and (me.inventory[id] or 0) > 0 and not table.find(out, id) then
			table.insert(out, id)
		end
	end
	local rest: { string } = {}
	for id, n in me.inventory do
		if n > 0 and Buildings.byId[id] and not table.find(out, id) then
			table.insert(rest, id)
		end
	end
	table.sort(rest, function(a, b)
		local da, db = Buildings.byId[a], Buildings.byId[b]
		return if da.cost == db.cost then a < b else da.cost > db.cost
	end)
	for _, id in rest do
		table.insert(out, id)
	end
	for i = #out, slots + 1, -1 do
		out[i] = nil
	end
	return out
end

---------------------------------------------------------------- first minutes

-- What to say once a building went back to the Stash. `b` = how it stood before.
function Facts.stashed(def: Types.BuildingDef, b: Types.Building?): string
	return if b and not b.built
		then `{def.name} is in your Stash. Digging starts over`
		else `{def.name} is back in your Stash`
end

-- What to ask before `count` copies are given up for `price`.
function Facts.sellWarning(
	me: Types.PlayerState,
	def: Types.BuildingDef,
	count: number,
	price: string
): string
	local lost = Permanent.loses(me, def.id, count)
	if count > 1 then
		return if lost
			then `{count} x {def.name}, and one is permanent! You lose them for good and get only {price}.`
			else `You lose {count} x {def.name} for good and get only {price}.`
	end
	return if lost
		then `{def.name} is permanent! You lose it for good and get only {price}.`
		else `You lose your {def.name} for good and get only {price}.`
end

-- Whether that many copies are worth a question before they are sold.
function Facts.dear(me: Types.PlayerState, def: Types.BuildingDef, count: number): boolean
	local ask = Game.SELL_ASK
	return Permanent.loses(me, def.id, count)
		or (table.find(Rarity.order, def.rarity) or 0) >= (table.find(Rarity.order, ask.RARITY) :: number)
		or def.cost * count > Economy.hourly(me, {}) / 60 * ask.MINUTES
end

-- What the merchant pays for `count` of a building.
-- `bare`: the number alone, for beside a picture of the coin.
function Facts.payback(def: Types.BuildingDef, count: number, bare: boolean?): string
	local sugar, amber = Economy.sellBack(def)
	if bare then
		return Format.short((if amber > 0 then amber else sugar) * count)
	end
	return if amber > 0 then `{Format.short(amber * count)} Amber` else `{Format.short(sugar * count)} Sugar`
end
-- A building is never "sold" on a button: "Sell" is what one does with goods, and the tutorial teaches that it makes money.
function Facts.removes(def: Types.BuildingDef, count: number): string
	return `Remove +{Facts.payback(def, count, true)}`
end
function Facts.removed(name: string, def: Types.BuildingDef, count: number): string
	return `Removed {name}: +{Facts.payback(def, count)}`
end
Facts.TUTORIAL_DONE = 100 -- value of the "tutorial" setting once it is over or skipped
Facts.TUTORIAL_PARTS = 8
Facts.READ = 1.6 -- seconds a big button of the tutorial waits, so that nobody presses it before reading
local CONQUERED = 50 -- the "tutorial" setting once the card about the first camp was read

-- The three kinds of building a colony lives on, always with the same words, colour and picture. `makes` stands alone
-- on a card, `role` is the whole sentence.
export type Kind = {
	id: string, -- BuildingDef.kind
	name: string,
	one: string,
	makes: string,
	role: string,
	tone: string,
	icon: string,
	example: string,
	wrong: { [string]: string }, -- why it is not the answer to a question, by step key
}
Facts.kinds = {
	{
		id = "forager",
		name = "Foragers",
		one = "Forager",
		makes = "Make things to sell",
		role = "Foragers make things you sell for Sugar",
		tone = "leaf",
		icon = "m:seeds",
		example = "crumb_pile",
		wrong = {
			still = "That needs workers too! Try another one.",
			whichArmy = "Foragers only make goods. Try another one!",
		},
	},
	{
		id = "chamber",
		name = "Chambers",
		one = "Chamber",
		makes = "Homes for workers",
		role = "Chambers are homes for workers",
		tone = "honey",
		icon = "home",
		example = "egg_chamber",
		wrong = { whichArmy = "Workers never fight! Try another one." },
	},
	{
		id = "barracks",
		name = "Barracks",
		one = "Barracks",
		makes = "Make soldiers",
		role = "Barracks make soldiers who take land",
		tone = "berry",
		icon = "soldier",
		example = "soldier_den",
		wrong = { still = "Soldiers only fight. Try another one!" },
	},
} :: { Kind }
function Facts.kind(id: string?): Kind?
	for _, kind in Facts.kinds do
		if kind.id == id then
			return kind
		end
	end
	return nil
end

export type Step = {
	key: string,
	part: number, -- 1..TUTORIAL_PARTS, for the dots on the card and for what the HUD shows so far
	text: string, -- one short sentence or two; the light shows where
	on: { [string]: string }?, -- other words for a device, by Pointer.kind()
	inside: string?, -- other words once the window it is about is open
	fight: string?, -- other words while the soldiers one watches are fighting
	icon: string,
	kind: string?, -- the kind of building it is about, see Facts.kinds
	open: string?, -- screen it happens in, and its tab
	tab: string?,
	buy: string?, -- building id to buy there
	place: string?, -- building id to put on the plot
	action: string?, -- label of the card's own button
	fills: { from: number, ends: number }?, -- a bar along the card, by the clock
	hold: boolean?, -- that button wants to be held, so nobody presses it before reading
	answer: string?, -- a question: the kind of building that is right
	lesson: number?, -- done by an answer or a press: what the "tutorial" setting becomes
	point: string?, -- marked part of the screen to press for that, or to get to the window `open`
	show: string?, -- marked part of the screen to look at before pressing the card's own button
	deed: string?, -- done as soon as the player did this, by the names Bridge.did sends
	-- only in walkthroughs, see Config/Walkthroughs
	goal: string?, -- what all this is for
	detail: string?, -- what that window should show
	press: string?, -- the marked thing to press in it
	lead: Vector3?, -- a place in the yard to walk to
	radius: number?,
	soft: boolean?, -- nothing has to be done now, so nothing goes dark
	building: string?, -- own building (uid) it is about
	last: boolean?, -- so near the end that the way out makes room for the menus
	give: string?, -- kind of building the server hands out, because the player has none and can't afford one
}

-- How much of the interface somebody has met: 9 right after the tutorial, 12 all of it. The first goals bring the rest,
-- or time does, for who goes another way.
Facts.WHOLE = 12
local MEET: { { goal: string, played: number } } = { -- the goal is claimed, or this many seconds are played
	{ goal = "learn_1", played = 360 },
	{ goal = "foragers_4", played = 540 },
	{ goal = "uncommon", played = 720 },
}
function Facts.met(me: Types.PlayerState): number
	local part = if me.research.done.royal_court then 11 else 9 -- whoever may invite queens finds the way to them
	for i, by in MEET do
		if me.claims[Goals.claimKey(by.goal)] or (me.stats.play or 0) >= by.played then
			part = math.max(part, 9 + i)
		end
	end
	return part
end

-- Where a new player is in their first minutes, worked out from state alone so it can never get stuck or out of order.
-- Everybody meets the same three things: a forager stands still without workers, a chamber brings them, and barracks
-- hatch the soldiers who take a camp. Colonies from before that began with chambers and skip what they don't need.
function Facts.tutorial(me: Types.PlayerState, world: Types.WorldState, slot: string?): Step?
	if (tonumber(me.settings.tutorial) or 0) >= Facts.TUTORIAL_DONE then
		return nil
	end
	local foragers, chambers, troops = 0, 0, 0
	local ready: string?, barracksAt: string? = nil, nil -- a finished forager, the largest barracks
	local squadAt = 0
	for uid, b in me.buildings do
		local def = Buildings.byId[b.id]
		if def.material then
			foragers += 1
			if b.built and me.derived.output[uid] and (not ready or uid < ready) then
				ready = uid
			end
		elseif def.workers then
			chambers += 1
		elseif def.unit then
			troops += def.squad or 1
			if (def.squad or 1) > squadAt then
				barracksAt, squadAt = uid, def.squad or 1
			end
		end
	end
	local chamber: string?, barracks: string?, spare: string?, squad = nil, nil, nil, 0
	for id, count in me.inventory do
		local def = Buildings.byId[id]
		if count > 0 and def then
			chamber = if def.workers then id else chamber
			spare = if def.material and id ~= "crumb_pile" then id else spare
			if def.unit and (def.squad or 1) > squad then
				barracks, squad = id, def.squad or 1
			end
		end
	end
	local pile = (me.inventory.crumb_pile or 0) > 0
	spare = if pile then "crumb_pile" else spare
	local earned = (me.stats.earn or 0) > 0
	local pileName = if ready then Buildings.get(me.buildings[ready].id).name else "forager"
	local workers = me.derived.workers or 0

	-- A step with the building already in the hand: the same words, and what builds it on this device.
	local function hand(key: string, part: number, icon: string, kind: string, id: string, why: string): Step
		return {
			key = key,
			part = part,
			icon = icon,
			kind = kind,
			text = why .. " Click a spot, then Build!",
			on = { touch = why .. " Tap a spot, then Build!", gamepad = why .. " Press A to build it!" },
			place = id,
		}
	end
	-- None of a kind left: buy the cheapest, or get one when there is none on the shelf to pay for.
	local function missing(key: string, part: number, kind: string, tab: string): Step
		local about = Facts.kind(kind) :: Kind
		local def = Economy.cheapest(me, kind)
		if not def then
			return {
				key = "give",
				part = part,
				icon = "gift",
				kind = kind,
				text = "You have none left. Here is a free one!",
				action = "Take it!",
				give = kind,
			}
		end
		return {
			key = key,
			part = part,
			icon = about.icon,
			kind = kind,
			text = "You have none left. Buy one in the shop!",
			inside = `Buy a {def.name}!`,
			open = "shop",
			tab = tab,
			buy = def.id,
		}
	end

	if foragers == 0 and spare then
		return hand(
			"place",
			1,
			"m:crumbs",
			"forager",
			spare,
			"This is a forager. It makes food you can sell!"
		)
	elseif foragers == 0 then
		return missing("buyForager", 1, "forager", "foragers")
	elseif not ready and not earned then
		return {
			key = "dig",
			part = 1,
			icon = "shovel",
			kind = "forager",
			text = "Your ants dig a tunnel to it...",
		}
	elseif not earned and workers == 0 then
		if chambers > 0 then
			return {
				key = "digChamber",
				part = 2,
				icon = "worker",
				kind = "chamber",
				text = "Here come your workers...",
			}
		elseif chamber then
			return hand(
				"placeChamber",
				2,
				"worker",
				"chamber",
				chamber,
				`It stands still: it needs workers! {Buildings.get(chamber).workers} live in this chamber.`
			)
		end
		return missing("chamber", 2, "chamber", "chambers")
	elseif not earned and next(me.materials) == nil then
		-- the label harvests without opening anything: worth knowing from the first haul on
		return {
			key = "collect",
			part = 3,
			icon = "m:crumbs",
			kind = "forager",
			text = `Your workers made something! Click your {pileName}.`,
			on = {
				touch = `Your workers made something! Tap your {pileName}.`,
				gamepad = `Your workers made something! Go to your {pileName} and press X.`,
			},
			building = ready,
		}
	elseif not earned then
		return {
			key = "sell",
			part = 4,
			icon = "sugar",
			text = "Now sell your goods! Click Sell. You get Sugar, your money.",
			on = {
				touch = "Now sell your goods! Tap Sell. You get Sugar, your money.",
				gamepad = "Now sell your goods! Press Sell. You get Sugar, your money.",
			},
			inside = "Sell all your goods!",
			open = "sell",
			tab = "sell",
		}
	elseif not me.claims.welcome then
		return {
			key = "gift",
			part = 5,
			icon = "gift",
			text = "Sugar! It buys new buildings. Here is a gift for you!",
			action = "Open!",
		}
	elseif troops < 2 and barracks then
		local hatches = if squad > 1 then `{squad} soldiers hatch` else "A soldier hatches"
		return hand(
			"barracks",
			6,
			"soldier",
			"barracks",
			barracks,
			`Bad ants took a camp! {hatches} from these barracks.`
		)
	elseif troops < 2 then
		return missing("buyBarracks", 6, "barracks", "barracks")
	end
	local target = if slot then "twig_" .. slot else ""
	local camp = world.territories[target]
	if camp and camp.owner == nil and (me.stats.capture or 0) == 0 then
		local sent = false
		for _, army in me.armies do
			sent = sent or army.target == target
		end
		if sent and me.derived.soldiers > 0 then
			local up = camp.progress > 0
			local flag = if camp.wave
				then "Reinforcements! More bugs attack while your flag goes up. Beat them too!"
				elseif up and camp.contested then "More bugs came! Beat them, then your flag goes up again."
				elseif up then "You won! Your flag goes up."
				else nil
			return {
				key = "march",
				part = 7,
				icon = "flag",
				text = flag or "Your soldiers run to the camp. Watch them fight!",
				-- while watching
				inside = flag or "There they go! They run to the camp.",
				fight = if flag then nil else "Now they fight! Beat all the bugs to take the camp.",
				action = "Watch!",
			}
		elseif me.derived.soldiers < 2 then
			return {
				key = "hatch",
				part = 6,
				icon = "soldier",
				kind = "barracks",
				text = `Soldiers hatch one by one. {me.derived.soldiers} of 2 ready!`,
				fills = me.derived.hatching,
				building = barracksAt,
			}
		end
		return {
			key = "camp",
			part = 7,
			icon = "swarm",
			text = "Your soldiers are ready. Take the camp back!",
			action = "Attack!",
		}
	end
	if
		camp
		and camp.owner ~= nil
		and (me.stats.capture or 0) > 0
		and (tonumber(me.settings.tutorial) or 0) < CONQUERED
	then
		return {
			key = "learn_conquered",
			part = 7,
			icon = "flag",
			text = `The camp is yours! It sends you {Territories.kinds.TwigCamp.workers} workers. More land makes you stronger!`,
			action = "Got it!",
			lesson = CONQUERED,
		}
	end
	local free = workers - (me.derived.jobs or 0)
	local new = Economy.cheapest(me, "forager")
	for _, item in me.shop.items do -- something else than crumbs, if it can be paid for
		if item.id == "seed_cache" and item.stock > 0 and me.sugar >= Buildings.get(item.id).cost then
			new = Buildings.get(item.id)
		end
	end
	if foragers < 2 and spare then
		local jobs = Buildings.get(spare).jobs or 1
		local whom = if free == 1 then "it" elseif jobs >= free then "them" else `{jobs} of them`
		return hand(
			"placeNext",
			8,
			"m:seeds",
			"forager",
			spare,
			if free > 0
				then `{free} {if free == 1 then "worker has" else "workers have"} no job. This forager gives {whom} work!`
				else "One more forager makes more goods!"
		)
	elseif foragers < 2 and new then
		return {
			key = "buyNext",
			part = 8,
			icon = "shop",
			kind = "forager",
			-- what the camp is good for, while it is still theirs
			text = if camp
					and camp.owner ~= nil
					and free > 0
				then `The {Territories.kinds.TwigCamp.workers} new workers need a job. Buy one more forager!`
				elseif
					free > 0
				then `{free} {if free == 1 then "worker has" else "workers have"} no job. Buy one more forager!`
				else "Buy one more forager. You make more!",
			inside = `Buy a {new.name}!`,
			open = "shop",
			tab = "foragers",
			buy = new.id,
		}
	end
	return {
		key = "done",
		part = 8,
		icon = "prestige",
		text = "How to win: Sell goods → build more → take land → Prestige!",
		action = "Hold to play!",
		hold = true,
		last = true,
		lesson = Facts.TUTORIAL_DONE,
	}
end
return Facts
