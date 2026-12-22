--!strict
-- Turns catalogue rows and state into the short texts the screens show. Pure, so it is tested without any interface.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Buildings = require(Shared.Config.Buildings)
local Materials = require(Shared.Config.Materials)
local Quests = require(Shared.Config.Quests)
local Research = require(Shared.Config.Research)
local Territories = require(Shared.Config.Territories)
local Units = require(Shared.Config.Units)
local Economy = require(Shared.Logic.Economy)
local Format = require(Shared.Util.Format)

export type Fact = { icon: string, text: string }

local Facts = {}

local function pct(n: number): string
	return string.format("%d%%", math.round(n * 100))
end
Facts.pct = pct

-- The one line that sells a building: what it makes, houses or hatches.
function Facts.headline(def: Types.BuildingDef): Fact
	if def.material and def.rate then
		return {
			icon = "m:" .. def.material,
			text = `{Format.short(def.rate)} {Materials.byId[def.material].name} / 10s`,
		}
	elseif def.workers then
		return { icon = "worker", text = `+{def.workers} workers` }
	elseif def.unit then
		return { icon = "soldier", text = `{def.squad or 1}x {Units.byId[def.unit].name}` }
	elseif def.kind == "decor" then
		return { icon = "heart", text = "Decoration" }
	elseif def.aura then
		return { icon = "speed", text = `Reaches {def.aura.radius} tiles` }
	end
	return { icon = "craft", text = "Utility" }
end

-- Everything worth knowing about a building, for its details panel.
function Facts.building(def: Types.BuildingDef): { Fact }
	local out: { Fact } = { Facts.headline(def) }
	if def.material and def.rate then
		local material = Materials.byId[def.material]
		table.insert(out, {
			icon = "sugar",
			text = `{Format.short(material.price * def.rate * 6)} Sugar / min`,
		})
	end
	if def.majors and def.majors > 0 then
		table.insert(out, { icon = "worker", text = `Room for {def.majors} majors` })
	end
	if def.unit then
		local unit = Units.byId[def.unit]
		table.insert(out, { icon = "heart", text = `{Format.short(unit.hp)} health` })
		if unit.damage > 0 then
			table.insert(
				out,
				{ icon = "mandibles", text = `{Format.short(unit.damage / unit.cooldown)} damage / s` }
			)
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
		table.insert(out, { icon = "research", text = `+{pct(kind.research)} research` })
	end
	if kind.kind == "Home" then
		table.insert(out, { icon = "sugar", text = `Skims {pct(Game.HOME_TRIBUTE)} of its sales` })
	end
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

-- Sugar an hour from everything the staffed foragers bring in, at today's prices.
function Facts.hourly(me: Types.PlayerState, prices: { [string]: number }): number
	local total = 0
	for uid, output in me.derived.output do
		local b = me.buildings[uid]
		local def = if b then Buildings.byId[b.id] else nil
		if def and def.material then
			total += output.rate * 3600 * Materials.byId[def.material].price * (prices[def.material] or 1)
		end
	end
	return total * me.derived.incomeMult
end

function Facts.slotOf(world: Types.WorldState, userId: string): string?
	for slot, plot in world.plots do
		if plot.owner == userId then
			return slot
		end
	end
	return nil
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
			kind = Territories.kinds[def.kind],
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

-- Hotbar order: pinned buildings first, then whatever else is in the stash, cheapest last.
Facts.PINS = { "pin4", "pin5", "pin6", "pin7", "pin8" } -- settings keys, named after the hotbar slot
function Facts.hotbar(me: Types.PlayerState, slots: number): { string }
	local out: { string } = {}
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

Facts.TUTORIAL_DONE = 100 -- value of the "tutorial" setting once the hints are over or skipped
export type Step = { key: string, text: string, icon: string, open: string? }
-- The current first-minutes hint, worked out from state alone so it can never get stuck or out of order.
function Facts.tutorial(me: Types.PlayerState, world: Types.WorldState, slot: string?): Step?
	if (tonumber(me.settings.tutorial) or 0) >= Facts.TUTORIAL_DONE then
		return nil
	end
	local foragers, chambers, waiting, barracks = 0, 0, 0, 0
	for uid, b in me.buildings do
		local def = Buildings.byId[b.id]
		if def.material then
			foragers += 1
			if b.built and me.derived.output[uid] then
				waiting += 1
			end
		elseif def.workers then
			chambers += 1
		elseif def.unit then
			barracks += 1
		end
	end
	local spareChamber, spareBarracks: string? = false, nil
	for id, count in me.inventory do
		local def = Buildings.byId[id]
		if count > 0 and def then
			spareChamber = spareChamber or def.workers ~= nil
			spareBarracks = if def.unit then def.name else spareBarracks
		end
	end
	local earned = (me.stats.earn or 0) > 0
	if foragers == 0 and (me.inventory.crumb_pile or 0) > 0 then
		return { key = "place", icon = "stash", text = "Tap a Crumb Pile below and place it on your land" }
	elseif foragers < 2 and (me.inventory.crumb_pile or 0) > 0 then
		return { key = "place2", icon = "stash", text = "Nice! Place your second Crumb Pile too" }
	elseif foragers == 0 then
		return {
			key = "buyForager",
			icon = "shop",
			text = "Buy a Crumb Pile so your workers can forage",
			open = "shop",
		}
	elseif waiting == 0 then
		return { key = "dig", icon = "shovel", text = "Your diggers are on it. This only takes a moment" }
	elseif not earned and next(me.materials) == nil then
		return { key = "collect", icon = "m:crumbs", text = "Tap your Crumb Pile to collect what it gathered" }
	elseif not earned then
		return { key = "sell", icon = "sell", text = "Sell your materials for Sugar", open = "sell" }
	elseif chambers <= #Game.START_BUILDINGS and spareChamber then
		return {
			key = "placeChamber",
			icon = "stash",
			text = "Place your new chamber so its workers can move in",
		}
	elseif chambers <= #Game.START_BUILDINGS then
		return {
			key = "chamber",
			icon = "worker",
			text = "Buy a chamber: more workers run more foragers",
			open = "shop",
		}
	elseif barracks == 0 and spareBarracks then
		return { key = "barracks", icon = "soldier", text = `Place your {spareBarracks} to raise soldiers` }
	elseif barracks == 0 then
		return {
			key = "buyBarracks",
			icon = "shop",
			text = "Buy a Sentry Mound to raise your first soldiers",
			open = "shop",
		}
	elseif me.derived.soldiers == 0 then
		return { key = "hatch", icon = "soldier", text = "Your first soldier is on its way out of the mound" }
	end
	local camp = if slot then world.territories["twig_" .. slot] else nil
	if camp and camp.owner == nil then
		for _, army in me.armies do
			if army.target == "twig_" .. (slot :: string) then
				return {
					key = "march",
					icon = "flag",
					text = "Your army is marching. Hold the camp to raise your flag",
				}
			end
		end
		return {
			key = "camp",
			icon = "swarm",
			text = "Send Army 1 to the Twig Camp in front of your mound",
			open = "colony",
		}
	end
	return {
		key = "done",
		icon = "queens",
		text = "Your colony is thriving. The whole yard is yours to take!",
	}
end
return Facts
