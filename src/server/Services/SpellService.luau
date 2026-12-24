--!strict
-- Queens' spells: anywhere in the yard, at the price of a wait. What each one does is in Config/Spells; this turns its
-- parts into moments, and Sim/Combat decides whom they may touch, by the same rules as for soldiers who were sent there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Spells = require(Shared.Config.Spells)
local Territories = require(Shared.Config.Territories)
local Units = require(Shared.Config.Units)
local Protection = require(Shared.Logic.Protection)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local World = require(Server.World)
local Combat = require(Server.Sim.Combat)
local ColonyService = require(script.Parent.ColonyService)
local HourlyService = require(script.Parent.HourlyService)
local MinigameService = require(script.Parent.MinigameService)
local ProtectionService = require(script.Parent.ProtectionService)
local TerritoryService = require(script.Parent.TerritoryService)
local UnitService = require(script.Parent.UnitService)
type Colony = ColonyService.Colony
type Unit = Combat.Unit
type Zone = Combat.Zone
-- One spell on its way
type Cast = {
	colony: Colony,
	spell: Spells.Spell,
	spots: { Vector3 },
	goals: { Zone | false }, -- the place each circle lies on
	might: number, -- of her level
	strength: number, -- of the army
	hit: { [Unit]: boolean },
}

local SpellService = {}
local sim = UnitService.sim

local function placeAt(at: Vector3, radius: number): Zone?
	local best: Zone?, bestGap = nil, radius
	for _, zone in sim.zoneList do
		local gap = math.sqrt((at.X - zone.x) ^ 2 + (at.Z - zone.z) ^ 2) - zone.radius
		if gap < bestGap then
			best, bestGap = zone, gap
		end
	end
	return best
end

-- Players far stronger than somebody leave them their own camp and mound; soldiers can't be sent there either.
local function tooWeak(colony: Colony, u: Unit): boolean
	local owner = if u.player then ColonyService.byId(u.owner) else nil
	return owner ~= nil
		and (u.goal == nil or u.goal.id == "twig_" .. owner.slot or u.goal.id == "home_" .. owner.slot)
		and TerritoryService.outclasses(colony, owner)
end

local function prey(cast: Cast, i: number): { Unit }
	local at, goal = cast.spots[i], cast.goals[i]
	local found: { Unit } = {}
	for _, u in sim:prey(cast.colony.id, if goal then goal else nil, at.X, at.Z, cast.spell.radius) do
		if not tooWeak(cast.colony, u) then
			table.insert(found, u)
		end
	end
	return found
end

-- `share` of an army like the caster's, over those who are there.
local function wound(cast: Cast, share: number, most: number?)
	local pool = share * cast.might * cast.strength * Spells.TOUGH / #cast.spots
	for i in cast.spots do
		local targets = prey(cast, i)
		if most and #targets > most then
			table.sort(targets, function(a, b)
				return a.hp > b.hp or a.hp == b.hp and a.nid < b.nid
			end)
			targets = table.move(targets, 1, most, 1, {})
		end
		local each = pool / math.max(Spells.SPREAD, #targets)
		for _, u in targets do
			local feels = if u.def.tier >= Units.BOSS_TIER
				then Spells.BOSS
				elseif not u.player and u.goal and u.goal.id == "picnic" then Spells.PICNIC
				else 1
			cast.hit[u] = true
			sim:wound(u, each * feels, cast.colony.id)
		end
	end
end

local function friends(cast: Cast): { Unit }
	local at = cast.spots[(#cast.spots + 1) // 2]
	return sim:friends(cast.colony.id, at.X, at.Z, cast.spell.radius)
end

-- One moment of a part. `n` = how many of them there are.
local function pulse(cast: Cast, part: Spells.Part, n: number)
	if part.damage then
		wound(cast, part.damage / n, part.most)
	end
	if part.act == "pull" or part.act == "push" then
		local step = (part.reach or 0) / n * (if part.act == "push" then -1 else 1)
		for i, at in cast.spots do
			for _, u in prey(cast, i) do
				sim:drag(u, at.X, at.Z, step)
			end
		end
	elseif part.act == "hold" or part.slow then
		for i in cast.spots do
			for _, u in prey(cast, i) do
				if part.act == "hold" then
					sim:hold(u, part.seconds or 0)
				else
					sim:hinder(u, part.slow or 1, Spells.PULSE * 1.5)
				end
			end
		end
	elseif part.act == "call" then
		local at = cast.spots[1]
		UnitService.conjure(
			cast.colony,
			part.unit or "worker_guard",
			part.count or 1,
			cast.strength * cast.might * (part.strength or 0),
			part.seconds or 0,
			at.X,
			at.Z,
			if cast.goals[1] then cast.goals[1] :: Zone else nil
		)
	end
	if part.heal or part.act == "shield" or part.act == "rally" then
		for _, u in friends(cast) do
			if part.heal then
				sim:mend(u, part.heal * cast.might / n)
			elseif part.act == "shield" then
				sim:cover(u, (part.shield or 0) * cast.might, part.seconds or 0)
			else
				sim:rally(u, (part.seconds or 0) * cast.might)
			end
		end
	end
end

-- How often a part acts, and how far apart.
local function beats(part: Spells.Part): (number, number)
	if part.act == "field" then
		return math.max(1, math.floor((part.seconds or 0) / Spells.PULSE)), Spells.PULSE
	elseif part.act == "pull" or part.act == "push" then
		return 5, 0.1 -- a glide, not a jump
	end
	return part.times or 1, part.gap or 0
end

local function report(cast: Cast)
	local hit, fell = 0, 0
	for u in cast.hit do
		hit += 1
		fell += if u.alive then 0 else 1
	end
	if hit > 0 then
		cast.colony:toast(
			"good",
			`{cast.spell.name} hit {hit} {if hit == 1 then "enemy" else "enemies"}, {fell} fell`
		)
	elseif not cast.spell.helps then
		cast.colony:toast("info", `{cast.spell.name} hit nobody. Aim at your enemies!`)
	end
end

local function run(cast: Cast)
	local colony = cast.colony
	local last = 0
	for _, part in cast.spell.parts do
		local n, gap = beats(part)
		for i = 1, n do
			local at = (part.wait or 0) + (i - 1) * gap
			last = math.max(last, at)
			task.delay(Spells.DELAY + at, function()
				if ColonyService.byId(colony.id) == colony then
					pulse(cast, part, n)
				end
			end)
		end
	end
	task.delay(Spells.DELAY + last + 0.2, report, cast)
end

-- Whether it is meant for another player: their land, or their soldiers and nobody else's.
local function attacks(colony: Colony, spell: Spells.Spell, spots: { Vector3 }): boolean
	for _, at in spots do
		local zone = placeAt(at, spell.radius)
		if zone and Protection.isAttack(World.root, colony.id, zone.id) then
			return true
		end
	end
	local rivals, others = false, false
	for _, u in sim.units do
		for _, at in spots do
			if
				u.alive
				and (u.x - at.X) ^ 2 + (u.z - at.Z) ^ 2 <= spell.radius ^ 2
				and not sim:friendly(colony.id, u.owner)
			then
				if ColonyService.byId(u.owner) then
					rivals = rivals or not sim.shielded[u.owner]
				else
					others = true
				end
			end
		end
	end
	return rivals and not others and not spell.helps
end

function SpellService.cast(
	colony: Colony,
	queen: string,
	x: number,
	z: number,
	defy: boolean?
): (boolean, any?)
	local data = colony.data
	local spell = Spells.byQueen[queen]
	if HourlyService.learning(colony) then
		return false, "Finish your first lessons first"
	elseif not spell or not data.queens.owned[queen] or not table.find(data.queens.equipped, queen) then
		return false, "Only a crowned queen casts spells"
	elseif MinigameService.playing(colony) then
		return false, "Not while you are playing an Ant Game"
	elseif x * x + z * z > (Spells.REACH + 1) ^ 2 then
		return false, "That is outside the yard"
	end
	local now = Clock.now()
	local wait = data.spells.readyAt - now
	if wait > 0 then
		return false, `Your spell is ready in {Format.time(math.ceil(wait))}`
	end
	local home = Territories.plotCFrame(tonumber(colony.slot) :: number).Position
	local spots = Spells.spots(spell, x, z, home.X, home.Z)
	if sim.shielded[colony.id] and attacks(colony, spell, spots) then
		if not defy then
			return false, Protection.ENDS
		end
		ProtectionService.giveUp(colony)
	end
	colony:set({ "spells" }, { readyAt = now + Spells.rest(queen), cast = data.spells.cast + 1 })
	local goals: { Zone | false } = {}
	for i, at in spots do
		goals[i] = placeAt(at, spell.radius) or false
	end
	run({
		colony = colony,
		spell = spell,
		spots = spots,
		goals = goals,
		might = Spells.might(data.queens.owned[queen]),
		strength = math.max(Spells.LEAST, (UnitService.strength(colony))),
		hit = {},
	})
	for _, witness in ColonyService.all() do
		witness:effect("spell", {
			queen = queen,
			x = x,
			z = z,
			homeX = home.X,
			homeZ = home.Z,
			by = colony.slot,
		})
	end
	return true
end

function SpellService.Init()
	ColonyService.handle("CastSpell", SpellService.cast)
end
return SpellService
