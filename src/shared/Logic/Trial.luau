--!strict
--!native
--!optimize 2
-- "Last Ant Standing" as a pure simulation: the same seed and the same inputs give the same fight on every machine. The
-- player's device runs it at once, the server runs it again from the inputs, and only the server's result counts.
-- So nothing here may differ between two machines: no math.sin, no math.random, no clock, and every position is rounded
-- (`q`), which swallows a last digit that another processor works out differently.
-- The state is plain data without holes, so that it can be sent whole when the two disagree after all.
-- Who takes part is an Entry: the queen, and a copy of the player's army boiled down to at most 14 ants. The server
-- works it out once (`Trial.entry`, the only place with logarithms and powers) and sends it along with the seed.
local Config = require(script.Parent.Parent.Config.Trial)
local Units = require(script.Parent.Parent.Config.Units)

export type Phase = "fight" | "cheer" | "choose" | "over"
export type Mood = "rise" | "walk" | "aim" | "act" | "rest" -- `aim` is the warning, `act` a charge
export type Role = "bite" | "shoot" | "mend"
export type Recruit = { unit: string, role: Role, hp: number, damage: number }
export type Entry = {
	queen: string,
	might: number, -- times the health and damage of an army of Config.army.base
	start: number, -- the first wave; the ones before it are given
	ants: { Recruit },
}
-- Soldiers of one barracks, as UnitService.squads gives them
export type Squad = { unit: string, count: number, hp: number, damage: number }
export type Ant = {
	id: number,
	unit: string,
	role: Role,
	x: number,
	z: number,
	fx: number,
	fz: number,
	hp: number,
	most: number,
	damage: number,
	prey: number, -- id of the enemy it goes for, 0 = none
	at: number, -- tick of its next blow
	moving: boolean,
	down: boolean, -- beaten; may get up after the wave
	shield: number,
	till: number, -- a helper leaves at this tick; 0 = here to stay
}
-- What an ability left on the floor: number `part` of the queen's ability
export type Field = { id: number, part: number, x: number, z: number, left: number }
export type Cast = { part: number, at: number } -- still to come
export type Dart = { id: number, x: number, z: number, vx: number, vz: number, damage: number, left: number }
export type Decoy = { id: number, part: number, x: number, z: number, left: number }
export type Foe = {
	id: number,
	kind: string,
	x: number,
	z: number,
	fx: number, -- where it looks, or charges
	fz: number,
	hp: number,
	mood: Mood,
	left: number, -- ticks until the mood ends
	move: string, -- what it is taking aim for: "bite" "spit" "charge" "burst" "slam" "call"
	hit: boolean, -- a charge hurts once
	moonAt: number, -- tick from which an Amber Moon may hit it again
	prey: number, -- 0 = the queen, n = the nth ant, -n = the nth decoy
	dazed: number, -- does nothing before this tick
	sx: number, -- being pushed, studs a tick
	sz: number,
}
export type Hero = {
	x: number,
	z: number,
	fx: number,
	fz: number,
	moving: boolean,
	hp: number,
	most: number,
	speed: number, -- studs a tick
	damage: number,
	reach: number,
	jaws: number,
	bite: number, -- ticks between two bites
	biteAt: number,
	dash: number, -- ticks of dashing left
	dashAt: number, -- tick from which it can dash again
	dashRest: number,
	safeAt: number, -- nothing hurts before this tick
	struck: { number }, -- ids this dash has cut through
	rush: number, -- damage of an ability's dash, 0 = an ordinary one
	power: number, -- one blow without upgrades
	shield: number,
	castAt: number, -- tick from which her ability is ready
	castRest: number,
	ax: number, -- where the last cast was aimed
	az: number,
	unseen: number, -- until this tick
	next: number, -- times the next bite
	iron: number, -- until this tick
	frenzy: number, -- her ants, until this tick
	pace: number, -- and how much faster
}
export type Shot = { id: number, x: number, z: number, vx: number, vz: number, damage: number, left: number }
export type Ring = { id: number, x: number, z: number, radius: number, damage: number, hit: boolean }
export type Crumb = { id: number, x: number, z: number, left: number }
export type State = {
	tick: number,
	dice: number, -- the random generator
	phase: Phase,
	left: number, -- ticks until the cheering ends
	wave: number,
	clock: number, -- ticks in this wave
	score: number,
	kills: number,
	nextId: number,
	due: { { kind: string, at: number } }, -- still to come up in this wave, soonest first
	entry: Entry,
	hero: Hero,
	ants: { Ant },
	fields: { Field },
	casts: { Cast },
	darts: { Dart },
	decoys: { Decoy },
	foes: { Foe },
	shots: { Shot },
	rings: { Ring },
	crumbs: { Crumb },
	offer: { string }, -- upgrade ids to choose from
	ups: { [string]: number },
}
-- What just happened, for whoever draws it
export type Event = {
	what: string, -- "wave" "bite" "hit" "die" "hurt" "dash" "spit" "slam" "blast" "call" "clear" "eat" "over" "charge" "aim"
	-- "cast" "act" "bolt" "burst" "nip" "shoot" "lick" "fall" "rally" "shielded"
	x: number,
	z: number,
	id: number,
	kind: string,
	amount: number,
}

local Trial = {}

---------------------------------------------------------------- inputs, one byte each

-- 0 stands still, 1 to 32 run in a direction, clockwise from -Z; DASH and CAST are added to it. PICK + 1 to 3 chooses
-- an upgrade, which takes no time.
Trial.DIRECTIONS = 32
Trial.DASH = 64
Trial.CAST = 128
Trial.PICK = 240
-- Whoever appears at least this far out came through a gate, not out of the ground.
Trial.GATE = Config.RADIUS - 8
local DIRECTIONS, DASH, CAST, PICK = Trial.DIRECTIONS, Trial.DASH, Trial.CAST, Trial.PICK

-- An eighth of the circle written out; the rest by symmetry.
local SIN = {
	0,
	0.19509032201612825,
	0.3826834323650898,
	0.5555702330196022,
	0.7071067811865476,
	0.8314696123025452,
	0.9238795325112867,
	0.9807852804032304,
	1,
}
local DX: { number }, DZ: { number } = {}, {}
for i = 0, DIRECTIONS - 1 do
	local quarter, step = i // 8, i % 8
	local s, c = SIN[step + 1], SIN[9 - step]
	if quarter == 0 then
		DX[i + 1], DZ[i + 1] = s, -c
	elseif quarter == 1 then
		DX[i + 1], DZ[i + 1] = c, s
	elseif quarter == 2 then
		DX[i + 1], DZ[i + 1] = -s, c
	else
		DX[i + 1], DZ[i + 1] = -c, -s
	end
end

function Trial.direction(index: number): (number, number)
	return DX[index] or 0, DZ[index] or 0
end

-- The byte for a push in a direction, for the client. Any angle function will do here: only the result travels.
function Trial.input(x: number, z: number, dash: boolean, cast: boolean?): number
	local byte = 0
	if x * x + z * z > 0.04 then
		byte = math.round(math.atan2(x, -z) / (2 * math.pi) * DIRECTIONS) % DIRECTIONS + 1
	end
	return byte + (if dash then DASH else 0) + (if cast then CAST else 0)
end

---------------------------------------------------------------- numbers

local TICKS, RADIUS = Config.TICKS, Config.RADIUS
local HERO, FOES, WAVE, EFFECT, SWARM = Config.hero, Config.foes, Config.wave, Config.effect, Config.swarm
local NIPPER, SPITTER, BRUTE, BURSTER, MATRIARCH =
	Config.nipper, Config.spitter, Config.brute, Config.burster, Config.matriarch
local GRID = 1024
local floor, sqrt, min, max = math.floor, math.sqrt, math.min, math.max

local function q(v: number): number
	return floor(v * GRID + 0.5) / GRID
end

-- Park and Miller's generator; every product stays an exact whole number.
local function roll(s: State): number
	s.dice = s.dice * 16807 % 2147483647
	return s.dice / 2147483647
end

-- How much tougher and stronger enemies are in a wave, next to the first. Multiplied out: a power function may differ
-- in its last digit between two machines.
local GROWN: { number } = { 1 }
function Trial.toughness(wave: number): number
	for w = #GROWN + 1, wave do
		GROWN[w] = GROWN[w - 1] * WAVE.grow
	end
	return GROWN[wave]
end

-- What a blow of theirs does in this wave. In a wave that never ends they get angry, so nobody holds out for ever.
local function fury(s: State): number
	return Trial.toughness(s.wave) * (1 + max(0, s.clock - WAVE.patience) * WAVE.anger)
end

local function none() end
type Tell = (what: string, x: number, z: number, id: number, kind: string, amount: number) -> ()

local function id(s: State): number
	s.nextId += 1
	return s.nextId
end

local function add(s: State, kind: string, x: number, z: number)
	table.insert(s.foes, {
		id = id(s),
		kind = kind,
		x = q(x),
		z = q(z),
		fx = 0,
		fz = -1,
		hp = q(FOES[kind].hp * Trial.toughness(s.wave)),
		mood = "rise" :: Mood,
		left = WAVE.rise,
		move = "",
		hit = false,
		moonAt = 0,
		prey = 0,
		dazed = 0,
		sx = 0,
		sz = 0,
	})
end

---------------------------------------------------------------- waves

local ORDER = { "nipper", "spitter", "brute", "burster" }

-- Fills `due` with the wave: a few kinds by weight until its strength is used up, in groups.
local function muster(s: State)
	local w = s.wave - 1
	local rule = WAVE.strength
	local budget = min(rule[3], rule[1] + rule[2] * w)
	local kinds: { string } = {}
	for _, kind in ORDER do
		local foe = FOES[kind]
		if s.wave >= foe.from then
			local count = if s.wave == foe.from and kind ~= "nipper" then 2 else 0 -- meet the new one for certain
			for _ = 1, count do
				table.insert(kinds, kind)
				budget -= foe.cost
			end
		end
	end
	while budget >= 1 do
		local total = 0
		for _, kind in ORDER do
			local foe = FOES[kind]
			if s.wave >= foe.from and foe.cost <= budget then
				total += foe.weight
			end
		end
		local pick = roll(s) * total
		local chosen = "nipper"
		for _, kind in ORDER do
			local foe = FOES[kind]
			if s.wave >= foe.from and foe.cost <= budget then
				chosen = kind
				pick -= foe.weight
				if pick <= 0 then
					break
				end
			end
		end
		table.insert(kinds, chosen)
		budget -= FOES[chosen].cost
	end
	-- shuffled, so that the special ones do not all come last
	for i = #kinds, 2, -1 do
		local j = floor(roll(s) * i) + 1
		kinds[i], kinds[j] = kinds[j], kinds[i]
	end
	local at = WAVE.start
	local gap = max(WAVE.gapLeast, WAVE.gap - w * 2)
	local group = WAVE.group + min(5, w // 3)
	table.clear(s.due)
	if s.wave % MATRIARCH.every == 0 then
		table.insert(s.due, { kind = "matriarch", at = at })
	end
	for i, kind in kinds do
		table.insert(s.due, { kind = kind, at = at })
		if i % group == 0 then
			at += gap
		end
	end
end

local function begin(s: State, tell: Tell)
	s.wave += 1
	s.clock = 0
	s.phase = "fight"
	muster(s)
	tell("wave", s.hero.x, s.hero.z, 0, "", s.wave)
end

-- Where a group comes from: through one of the six gates in the rim, or out of the floor. Never close to the champion.
local GATES = {
	{ 0.5, 0.8660254 },
	{ 1, 0 },
	{ 0.5, -0.8660254 },
	{ -0.5, -0.8660254 },
	{ -1, 0 },
	{ -0.5, 0.8660254 },
}
local function hole(s: State): (number, number)
	local x, z = 0, 0
	for _ = 1, 6 do
		if roll(s) < 0.55 then
			local gate = GATES[floor(roll(s) * #GATES) + 1]
			x, z = gate[1] * Trial.GATE, gate[2] * Trial.GATE
		else
			local i = floor(roll(s) * DIRECTIONS) + 1
			local out = RADIUS * (0.3 + 0.45 * roll(s))
			x, z = DX[i] * out, DZ[i] * out
		end
		local dx, dz = x - s.hero.x, z - s.hero.z
		if dx * dx + dz * dz > 20 * 20 then
			break
		end
	end
	return x, z
end

local function arrive(s: State)
	local due = s.due
	local first = due[1]
	if not first or first.at > s.clock then
		return
	end
	local x, z = hole(s) -- one group, one place
	local n, i = 0, 1
	while i <= #due and due[i].at <= s.clock do
		if #s.foes >= WAVE.crowd then
			break
		end
		local kind = due[i].kind
		if kind == "matriarch" then
			local far = sqrt(s.hero.x * s.hero.x + s.hero.z * s.hero.z)
			if far > 15 then
				add(s, kind, -s.hero.x / far * 25, -s.hero.z / far * 25)
			else
				add(s, kind, 0, -35)
			end
		else
			local turn = n * 5 % DIRECTIONS + 1
			add(s, kind, x + DX[turn] * 3.2, z + DZ[turn] * 3.2)
			n += 1
		end
		i += 1
	end
	if i > 1 then
		table.move(due, i, #due + i - 1, 1)
	end
end

---------------------------------------------------------------- upgrades

local function offer(s: State)
	local pool: { string } = {}
	for _, upgrade in Config.upgrades do
		if (s.ups[upgrade.id] or 0) < upgrade.most then
			-- nobody hungry, no meal
			if upgrade.swarm and #s.entry.ants == 0 then
				continue
			elseif upgrade.id ~= "meal" or s.hero.hp < s.hero.most * 0.65 then
				table.insert(pool, upgrade.id)
			end
		end
	end
	table.clear(s.offer)
	for _ = 1, 3 do
		local i = floor(roll(s) * #pool) + 1
		table.insert(s.offer, pool[i])
		table.remove(pool, i)
	end
end

-- A fallen ant is back, beside its queen.
local function rise(s: State, ant: Ant, tell: Tell)
	local turn = ant.id * 7 % DIRECTIONS + 1
	ant.down, ant.hp, ant.shield, ant.prey = false, q(ant.most * SWARM.half), 0, 0
	ant.x, ant.z = q(s.hero.x * 0.8 + DX[turn] * 9), q(s.hero.z * 0.8 + DZ[turn] * 9)
	tell("rally", ant.x, ant.z, ant.id, ant.unit, 0)
end

local function heal(hero: Hero, amount: number)
	hero.hp = q(min(hero.most, hero.hp + amount))
end

local function take(s: State, upgrade: string)
	local hero = s.hero
	local n = (s.ups[upgrade] or 0) + 1
	s.ups[upgrade] = n
	if upgrade == "jaws" then
		hero.damage = q(hero.power * (1 + EFFECT.jaws * n))
	elseif upgrade == "haste" then
		hero.bite = floor(hero.bite * EFFECT.haste + 0.5)
	elseif upgrade == "reach" then
		hero.reach += EFFECT.reach
	elseif upgrade == "wide" then
		hero.jaws += 1
	elseif upgrade == "shell" then
		local more = q(HERO.hp / HERO.damage * hero.power * EFFECT.shell)
		hero.most += more
		heal(hero, more)
	elseif upgrade == "feet" then
		hero.speed = q(HERO.speed * (1 + EFFECT.feet * n) / TICKS)
	elseif upgrade == "dash" then
		hero.dashRest = floor(hero.dashRest * EFFECT.dash + 0.5)
	elseif upgrade == "meal" then
		heal(hero, hero.most * EFFECT.meal)
	elseif upgrade == "voice" then
		hero.castRest = floor(hero.castRest * EFFECT.voice + 0.5)
	elseif upgrade == "plates" then
		for i, ant in s.ants do
			local first = s.entry.ants[i]
			if first then
				local share = ant.hp / ant.most
				ant.most = q(first.hp * (1 + EFFECT.plates * n))
				ant.hp = q(ant.most * share)
			end
		end
	end
end

---------------------------------------------------------------- blows

local function strike(foe: Foe, amount: number, tell: Tell)
	foe.hp = q(foe.hp - amount)
	tell("hit", foe.x, foe.z, foe.id, foe.kind, amount)
end

type Part = Config.Part
local function iron(s: State): Part? -- the part of her ability that hardens her, while it lasts
	if s.tick < s.hero.iron then
		for _, part in Config.abilities[s.entry.queen].parts do
			if part.act == "taunt" then
				return part
			end
		end
	end
	return nil
end

-- `by` can be hurt back; `from` says what it was.
local function hurt(s: State, amount: number, from: string, by: Foe?, tell: Tell): boolean
	local hero = s.hero
	if s.tick < hero.safeAt or s.tick < hero.unseen or hero.dash > 0 or hero.hp <= 0 then
		return false
	end
	local dealt = amount * fury(s)
	hero.safeAt = s.tick + HERO.mercy
	local hard = iron(s)
	if hard then
		dealt *= hard.share or 1
		if by then
			strike(by, hero.power * (hard.damage or 0), tell)
		end
	end
	local thorns = s.ups.thorns
	if by and thorns then
		strike(by, EFFECT.thorns * hero.power * thorns, tell)
	end
	if hero.shield > 0 then
		local held = min(hero.shield, dealt)
		hero.shield = q(hero.shield - held)
		dealt -= held
		if dealt <= 0 then
			tell("shielded", hero.x, hero.z, 0, from, held)
			return true
		end
	end
	dealt = q(dealt)
	hero.hp = max(0, q(hero.hp - dealt))
	tell("hurt", hero.x, hero.z, 0, from, dealt)
	return true
end

local function wound(s: State, ant: Ant, amount: number, tell: Tell)
	if ant.down then
		return
	end
	local dealt = amount * fury(s) * SWARM.soft
	local held = min(ant.shield, dealt)
	ant.shield = q(ant.shield - held)
	ant.hp = q(ant.hp - (dealt - held))
	if ant.hp <= 0 then
		ant.hp, ant.down, ant.prey, ant.moving = 0, true, 0, false
		tell("fall", ant.x, ant.z, ant.id, ant.unit, 0)
	end
end

-- Everybody on her side within `reach` of a point.
local function blow(s: State, x: number, z: number, reach: number, amount: number, from: string, tell: Tell)
	local gx, gz = s.hero.x - x, s.hero.z - z
	local far = reach + HERO.size * 0.5
	if gx * gx + gz * gz < far * far then
		hurt(s, amount, from, nil, tell)
	end
	for _, ant in s.ants do
		gx, gz = ant.x - x, ant.z - z
		if gx * gx + gz * gz < reach * reach then
			wound(s, ant, amount, tell)
		end
	end
end

-- Takes the beaten off the floor.
local function bury(s: State, tell: Tell)
	local foes = s.foes
	local kept = 0
	for i = 1, #foes do
		local foe = foes[i]
		if foe.hp > 0 then
			kept += 1
			foes[kept] = foe
		else
			s.kills += 1
			s.score += FOES[foe.kind].points
			tell("die", foe.x, foe.z, foe.id, foe.kind, FOES[foe.kind].points)
			local hunger = s.ups.hunger
			if hunger then
				heal(s.hero, s.hero.most * EFFECT.hunger * hunger)
			end
			local chance = Config.crumb.chance + EFFECT.crumbs * (s.ups.crumbs or 0)
			if foe.kind == "matriarch" or roll(s) < chance then
				table.insert(s.crumbs, { id = id(s), x = foe.x, z = foe.z, left = Config.crumb.life })
			end
		end
	end
	for i = #foes, kept + 1, -1 do
		foes[i] = nil
	end
end

local function inside(x: number, z: number, size: number): (number, number)
	local far = x * x + z * z
	local most = RADIUS - size
	if far > most * most then
		local k = most / sqrt(far)
		return x * k, z * k
	end
	return x, z
end

---------------------------------------------------------------- her ability

local function might(s: State): number
	return s.hero.power * (1 + EFFECT.royal * (s.ups.royal or 0))
end

local function shove(foe: Foe, x: number, z: number, push: number, daze: number, tick: number)
	local gx, gz = foe.x - x, foe.z - z
	local far = max(0.5, sqrt(gx * gx + gz * gz))
	local heavy = if foe.kind == "matriarch" then 0.15 elseif foe.kind == "brute" then 0.6 else 1
	foe.sx, foe.sz = q(foe.sx + gx / far * push * heavy), q(foe.sz + gz / far * push * heavy)
	if daze > 0 then
		foe.dazed = max(foe.dazed, tick + floor(daze * (if foe.kind == "matriarch" then 0.4 else 1)))
		if foe.mood == "aim" or foe.mood == "act" then
			foe.mood, foe.left = "walk", 8
		end
	end
end

local function nova(s: State, x: number, z: number, part: Part, damage: number, tell: Tell)
	local radius = part.radius or 0
	for _, foe in s.foes do
		local gx, gz = foe.x - x, foe.z - z
		local reach = radius + FOES[foe.kind].size
		if foe.mood ~= "rise" and gx * gx + gz * gz < reach * reach then
			strike(foe, damage, tell)
			shove(foe, x, z, part.push or 0, part.daze or 0, s.tick)
		end
	end
end

local function nearest(s: State, x: number, z: number, within: number): Foe?
	local best: Foe?, gap = nil, within
	for _, foe in s.foes do
		if foe.mood ~= "rise" and foe.hp > 0 then
			local gx, gz = foe.x - x, foe.z - z
			local far = sqrt(gx * gx + gz * gz)
			if far < gap then
				best, gap = foe, far
			end
		end
	end
	return best
end

local acts: { [string]: (State, Part, number, number, number, Tell) -> () } = {}
-- (state, part, its number, damage, times the usual for whatever is not damage, tell)

function acts.nova(s, part, _, damage, _, tell)
	nova(s, s.hero.x, s.hero.z, part, damage, tell)
end

function acts.gust(s, part, _, damage, _, tell)
	local hero = s.hero
	for _, foe in s.foes do
		local gx, gz = foe.x - hero.x, foe.z - hero.z
		local along = gx * hero.ax + gz * hero.az
		local aside = math.abs(gx * hero.az - gz * hero.ax)
		if foe.mood ~= "rise" and along > -2 and along < (part.length or 0) and aside < 5 + along * 0.3 then
			strike(foe, damage, tell)
			shove(foe, hero.x, hero.z, part.push or 0, part.daze or 0, s.tick)
		end
	end
end

function acts.crumbs(s, part)
	for n = 1, part.count or 0 do
		local turn = floor(roll(s) * DIRECTIONS) + 1
		local x, z = inside(s.hero.x + DX[turn] * (5 + n), s.hero.z + DZ[turn] * (5 + n), 2)
		table.insert(s.crumbs, { id = id(s), x = q(x), z = q(z), left = Config.crumb.life })
	end
end

function acts.shots(s, part, _, damage)
	local count = part.count or 1
	local speed = (part.speed or 0) / TICKS
	for n = 1, count do
		local turn = (n - 1) * DIRECTIONS // count + 1
		table.insert(s.darts, {
			id = id(s),
			x = s.hero.x,
			z = s.hero.z,
			vx = q(DX[turn] * speed),
			vz = q(DZ[turn] * speed),
			damage = damage,
			left = part.life or 0,
		})
	end
end

function acts.shield(s, part, _, _, extra)
	local hero = s.hero
	hero.shield = q(max(hero.shield, hero.most * (part.queen or 0) * extra))
	for _, ant in s.ants do
		ant.shield = q(max(ant.shield, ant.most * (part.ants or 0) * extra))
	end
end

function acts.frenzy(s, part, _, _, extra)
	s.hero.frenzy, s.hero.pace = s.tick + (part.life or 0), 1 + ((part.power or 1) - 1) * extra
end

function acts.field(s, part, index)
	local x, z = s.hero.x, s.hero.z
	local aim = if part.ahead then nearest(s, x, z, part.ahead) else nil
	if aim then
		x, z = aim.x, aim.z
	end
	local count, out = part.count or 1, part.out or 0
	for n = 1, count do
		local turn = (n - 1) * DIRECTIONS // count + 1
		local fx, fz = inside(x + DX[turn] * out, z + DZ[turn] * out, 2)
		table.insert(s.fields, { id = id(s), part = index, x = q(fx), z = q(fz), left = part.life or 0 })
	end
end

function acts.call(s, part, _, damage)
	for n = 1, part.count or 0 do
		local turn = n * 9 % DIRECTIONS + 1
		local x, z = inside(s.hero.x + DX[turn] * 9, s.hero.z + DZ[turn] * 9, SWARM.size)
		local hp = q(damage * HERO.hp / HERO.damage)
		table.insert(s.ants, {
			id = id(s),
			unit = "worker_guard",
			role = "bite" :: Role,
			x = q(x),
			z = q(z),
			fx = 0,
			fz = -1,
			hp = hp,
			most = hp,
			damage = q(damage),
			prey = 0,
			at = s.tick,
			moving = false,
			down = false,
			shield = 0,
			till = s.tick + (part.life or 0),
		})
	end
end

function acts.mend(s, part, _, _, extra, tell)
	heal(s.hero, s.hero.most * (part.queen or 0) * extra)
	local up = part.back or 0
	for _, ant in s.ants do
		if not ant.down then
			ant.hp = q(min(ant.most, ant.hp + ant.most * (part.ants or 0) * extra))
		elseif up > 0 and ant.till == 0 then
			up -= 1
			rise(s, ant, tell)
		end
	end
end

function acts.rush(s, part, _, damage)
	local hero = s.hero
	hero.dash, hero.rush = part.life or 0, damage
	hero.fx, hero.fz = hero.ax, hero.az
	table.clear(hero.struck)
end

function acts.unseen(s, part, _, _, extra)
	s.hero.unseen, s.hero.next = s.tick + (part.life or 0), (part.power or 1) * extra
end

function acts.taunt(s, part)
	s.hero.iron = s.tick + (part.life or 0)
end

function acts.decoys(s, part, index)
	local count, out = part.count or 0, part.out or 0
	for n = 1, count do
		local turn = (n - 1) * DIRECTIONS // count + 1
		local x, z = inside(s.hero.x + DX[turn] * out, s.hero.z + DZ[turn] * out, 2)
		table.insert(s.decoys, { id = id(s), part = index, x = q(x), z = q(z), left = part.life or 0 })
	end
end

function acts.bolt(s, part, _, damage, _, tell) -- on somebody in sight, whoever chance picks
	local pool: { Foe } = {}
	for _, foe in s.foes do
		local gx, gz = foe.x - s.hero.x, foe.z - s.hero.z
		if foe.mood ~= "rise" and foe.hp > 0 and gx * gx + gz * gz < 45 * 45 then
			table.insert(pool, foe)
		end
	end
	if #pool > 0 then
		local foe = pool[floor(roll(s) * #pool) + 1]
		tell("bolt", foe.x, foe.z, foe.id, "", part.radius or 0)
		nova(s, foe.x, foe.z, part, damage, tell)
	end
end

local function act(s: State, index: number, tell: Tell)
	local part = Config.abilities[s.entry.queen].parts[index]
	local power = might(s)
	tell("act", s.hero.x, s.hero.z, index, part.act, part.radius or part.length or 0)
	acts[part.act](s, part, index, (part.damage or 0) * power, power / s.hero.power, tell)
end

local function cast(s: State, tell: Tell)
	local hero = s.hero
	hero.castAt = s.tick + hero.castRest
	-- she aims by herself: at whoever is nearest, or straight ahead
	local prey = nearest(s, hero.x, hero.z, 32)
	hero.ax, hero.az = hero.fx, hero.fz
	if prey then
		local gx, gz = prey.x - hero.x, prey.z - hero.z
		local far = max(0.01, sqrt(gx * gx + gz * gz))
		hero.ax, hero.az = q(gx / far), q(gz / far)
	end
	tell("cast", hero.x, hero.z, 0, s.entry.queen, 0)
	for index, part in Config.abilities[s.entry.queen].parts do
		for n = 1, part.times or 1 do
			table.insert(
				s.casts,
				{ part = index, at = s.tick + (part.wait or 0) + (n - 1) * (part.gap or 0) }
			)
		end
	end
end

-- What her ability still does: later parts, fields, stings in flight, mirages.
local slowed: { [number]: number } = {} -- by the id of an enemy, for this tick
local function burn(s: State, field: Field)
	local hero = s.hero
	local part = Config.abilities[s.entry.queen].parts[field.part]
	if part.follow then
		field.x, field.z = hero.x, hero.z
	end
	local beat = field.left % 10 == 0
	local radius = part.radius or 0
	local slow, damage = part.slow, if beat then (part.damage or 0) * might(s) else 0
	if slow or damage > 0 then
		for _, foe in s.foes do
			local gx, gz = foe.x - field.x, foe.z - field.z
			local reach = radius + FOES[foe.kind].size * 0.6
			if foe.mood ~= "rise" and gx * gx + gz * gz < reach * reach then
				if slow then
					local much = if foe.kind == "matriarch" then (1 + slow) / 2 else slow
					slowed[foe.id] = min(slowed[foe.id] or 1, much)
				end
				if damage > 0 then
					foe.hp = q(foe.hp - damage) -- quietly: there would be too many numbers
				end
			end
		end
	end
	if beat and (part.queen or part.ants) then
		local extra = might(s) / hero.power
		local gx, gz = hero.x - field.x, hero.z - field.z
		if gx * gx + gz * gz < radius * radius then
			heal(hero, hero.most * (part.queen or 0) * extra)
		end
		for _, ant in s.ants do
			gx, gz = ant.x - field.x, ant.z - field.z
			if not ant.down and gx * gx + gz * gz < radius * radius then
				ant.hp = q(min(ant.most, ant.hp + ant.most * (part.ants or 0) * extra))
			end
		end
	end
end

local function aftermath(s: State, tell: Tell)
	local n = 1
	while n <= #s.casts do
		local due = s.casts[n]
		if due.at <= s.tick then
			table.remove(s.casts, n)
			act(s, due.part, tell)
		else
			n += 1
		end
	end
	table.clear(slowed)
	for i = #s.fields, 1, -1 do
		local field = s.fields[i]
		field.left -= 1
		burn(s, field)
		if field.left <= 0 then
			table.remove(s.fields, i)
		end
	end
	for i = #s.darts, 1, -1 do
		local dart = s.darts[i]
		dart.x, dart.z, dart.left = q(dart.x + dart.vx), q(dart.z + dart.vz), dart.left - 1
		local gone = dart.left <= 0
		for _, foe in s.foes do
			local gx, gz = foe.x - dart.x, foe.z - dart.z
			local reach = FOES[foe.kind].size + 1
			if not gone and foe.mood ~= "rise" and foe.hp > 0 and gx * gx + gz * gz < reach * reach then
				gone = true
				strike(foe, dart.damage, tell)
			end
		end
		if gone then
			table.remove(s.darts, i)
		end
	end
	for i = #s.decoys, 1, -1 do
		local decoy = s.decoys[i]
		decoy.left -= 1
		if decoy.left <= 0 then
			local part = Config.abilities[s.entry.queen].parts[decoy.part]
			table.remove(s.decoys, i)
			tell("burst", decoy.x, decoy.z, decoy.id, "", part.radius or 0)
			nova(s, decoy.x, decoy.z, part, (part.damage or 0) * might(s), tell)
		end
	end
	local hero = s.hero
	if hero.unseen > 0 and s.tick >= hero.unseen then
		hero.unseen, hero.next = 0, 1
	end
end

---------------------------------------------------------------- the queen

local function champion(s: State, input: number, tell: Tell)
	local hero, foes, tick = s.hero, s.foes, s.tick
	local direction = input % DASH
	local dx, dz = DX[direction] or 0, DZ[direction] or 0
	hero.moving = direction > 0
	if hero.moving and hero.dash == 0 then
		hero.fx, hero.fz = dx, dz
	end
	if input >= CAST and tick >= hero.castAt and s.phase == "fight" then
		cast(s, tell)
	end
	if input % CAST >= DASH and hero.dash == 0 and tick >= hero.dashAt then
		hero.dash, hero.rush = HERO.dash, 0
		hero.dashAt = tick + HERO.dash + hero.dashRest
		table.clear(hero.struck)
		tell("dash", hero.x, hero.z, 0, "", 0)
	end
	if hero.dash > 0 then
		hero.dash -= 1
		local step = HERO.dashSpeed / TICKS
		hero.x, hero.z = inside(hero.x + hero.fx * step, hero.z + hero.fz * step, HERO.size)
		if hero.dash == 0 then
			hero.safeAt = max(hero.safeAt, tick + 3)
		end
		local cut = hero.power * EFFECT.strike * (s.ups.strike or 0) + hero.rush
		if cut > 0 then
			for _, foe in foes do
				local gx, gz = foe.x - hero.x, foe.z - hero.z
				local reach = HERO.size + FOES[foe.kind].size + 1
				if
					foe.mood ~= "rise"
					and gx * gx + gz * gz < reach * reach
					and not table.find(hero.struck, foe.id)
				then
					table.insert(hero.struck, foe.id)
					strike(foe, cut, tell)
				end
			end
		end
	elseif hero.moving then
		hero.x, hero.z = inside(hero.x + dx * hero.speed, hero.z + dz * hero.speed, HERO.size)
	end
	hero.x, hero.z = q(hero.x), q(hero.z)

	-- its jaws, by themselves
	if tick >= hero.biteAt then
		local bitten: { Foe } = {}
		for n = 1, hero.jaws do
			local best: Foe?, gap = nil, hero.reach + HERO.size
			for _, foe in foes do
				if foe.mood ~= "rise" and foe.hp > 0 and not table.find(bitten, foe) then
					local gx, gz = foe.x - hero.x, foe.z - hero.z
					local far = sqrt(gx * gx + gz * gz) - FOES[foe.kind].size
					if far < gap then
						best, gap = foe, far
					end
				end
			end
			if not best then
				break
			end
			local prey = best :: Foe
			if n == 1 then
				hero.biteAt = tick + hero.bite
				tell("bite", prey.x, prey.z, prey.id, prey.kind, hero.next)
			end
			table.insert(bitten, prey)
			strike(prey, hero.damage * hero.next, tell)
		end
		if #bitten > 0 then
			hero.next = 1
		end
	end

	local moons = s.ups.moon
	if moons then
		local rule = EFFECT.moon
		for n = 1, moons do
			local x, z = Trial.moon(s, n)
			for _, foe in foes do
				if foe.mood ~= "rise" and tick >= foe.moonAt then
					local gx, gz = foe.x - x, foe.z - z
					local reach = rule.size + FOES[foe.kind].size
					if gx * gx + gz * gz < reach * reach then
						foe.moonAt = tick + rule.rest
						strike(foe, rule.damage * hero.power, tell)
					end
				end
			end
		end
	end
	local acid = s.ups.acid
	if acid and tick % EFFECT.acid.every == 0 then
		local reach = Trial.cloud(s)
		for _, foe in foes do
			if foe.mood ~= "rise" then
				local gx, gz = foe.x - hero.x, foe.z - hero.z
				local out = reach + FOES[foe.kind].size
				if gx * gx + gz * gz < out * out then
					foe.hp = q(foe.hp - EFFECT.acid.damage * hero.power * acid)
				end
			end
		end
	end

	for i = #s.crumbs, 1, -1 do
		local crumb = s.crumbs[i]
		crumb.left -= 1
		local gx, gz = crumb.x - hero.x, crumb.z - hero.z
		local near = Config.crumb.size + HERO.size
		if gx * gx + gz * gz < near * near then
			heal(hero, hero.most * Config.crumb.heal)
			tell("eat", crumb.x, crumb.z, crumb.id, "", hero.most * Config.crumb.heal)
			table.remove(s.crumbs, i)
		elseif crumb.left <= 0 then
			table.remove(s.crumbs, i)
		end
	end
end

-- Where the nth Amber Moon is. It jumps from one direction of the table to the next; the picture glides between them.
function Trial.moon(s: State, n: number): (number, number)
	local count = max(1, s.ups.moon or 1)
	local turn = (s.tick // 2 + (n - 1) * DIRECTIONS // count) % DIRECTIONS + 1
	return s.hero.x + DX[turn] * EFFECT.moon.out, s.hero.z + DZ[turn] * EFFECT.moon.out
end
function Trial.cloud(s: State): number
	return EFFECT.acid.out + EFFECT.acid.more * ((s.ups.acid or 1) - 1)
end

---------------------------------------------------------------- her swarm

local known: { [number]: Foe } = {}

-- The enemy an ant goes for: the nearest of those its queen can see. 0 when there is none.
local function quarry(s: State, ant: Ant): number
	local best, gap = 0, math.huge
	for _, foe in known do
		local hx, hz = foe.x - s.hero.x, foe.z - s.hero.z
		if hx * hx + hz * hz < SWARM.sight * SWARM.sight then
			local gx, gz = foe.x - ant.x, foe.z - ant.z
			local far = gx * gx + gz * gz
			if far < gap or (far == gap and foe.id < best) then
				best, gap = foe.id, far
			end
		end
	end
	return best
end

-- A healer licks whoever needs it most.
local function lick(s: State, ant: Ant, amount: number, tell: Tell): boolean
	local hero = s.hero
	local worst: Ant?, share = nil, hero.hp / hero.most
	for _, other in s.ants do
		if not other.down and other.hp / other.most < share then
			worst, share = other, other.hp / other.most
		end
	end
	if share >= 0.95 then
		return false
	elseif worst then
		worst.hp = q(min(worst.most, worst.hp + amount))
		tell("lick", worst.x, worst.z, ant.id, ant.unit, 0)
	else
		heal(hero, amount)
		tell("lick", hero.x, hero.z, ant.id, ant.unit, 0)
	end
	return true
end

local function swarm(s: State, tell: Tell)
	local hero, ants, tick = s.hero, s.ants, s.tick
	table.clear(known)
	for _, foe in s.foes do
		if foe.mood ~= "rise" and foe.hp > 0 then
			known[foe.id] = foe
		end
	end
	local pace = if tick < hero.frenzy then hero.pace else 1
	local drilled = 1 + EFFECT.drill * (s.ups.drill or 0)
	for i, ant in ants do
		if ant.till > 0 and tick >= ant.till and not ant.down then
			ant.down, ant.hp, ant.moving = true, 0, false
			tell("fall", ant.x, ant.z, ant.id, ant.unit, 0)
		end
		if ant.down then
			continue
		end
		if ant.role ~= "mend" and ((tick + i) % 8 == 0 or (ant.prey > 0 and not known[ant.prey])) then
			ant.prey = quarry(s, ant)
		end
		local dx, dz, go = 0, 0, 0
		local prey = known[ant.prey]
		if prey then
			dx, dz = prey.x - ant.x, prey.z - ant.z
			local far = max(0.01, sqrt(dx * dx + dz * dz))
			dx, dz = dx / far, dz / far
			local reach = if ant.role == "shoot" then SWARM.range else FOES[prey.kind].size + SWARM.size + 1.2
			if far > reach then
				go = min(SWARM.speed * pace / TICKS, far - reach + 0.2)
			elseif tick >= ant.at then
				ant.at = tick + floor(SWARM.rest / pace + 0.5)
				tell(if ant.role == "shoot" then "shoot" else "nip", prey.x, prey.z, ant.id, ant.unit, 0)
				strike(prey, ant.damage * drilled, tell)
			end
			ant.fx, ant.fz = q(dx), q(dz)
		else
			-- its place around her
			local turn = i * 13 % DIRECTIONS + 1
			local out = if i % 2 == 0 then 9 else 12
			dx, dz = hero.x + DX[turn] * out - ant.x, hero.z + DZ[turn] * out - ant.z
			local far = max(0.01, sqrt(dx * dx + dz * dz))
			dx, dz = dx / far, dz / far
			if far > (if ant.moving then 0.8 else 2.5) then
				go = min(SWARM.speed * pace * (if far > 15 then 1.4 else 1) / TICKS, far)
				ant.fx, ant.fz = q(dx), q(dz)
			end
			if
				ant.role == "mend"
				and tick >= ant.at
				and lick(s, ant, ant.damage * SWARM.mend * drilled, tell)
			then
				ant.at = tick + floor(SWARM.rest * 1.5 / pace)
			end
		end
		ant.moving = go > 0
		local px, pz = 0, 0
		for n, other in ants do
			if n ~= i and not other.down then
				local gx, gz = ant.x - other.x, ant.z - other.z
				local near = gx * gx + gz * gz
				if near < 6.8 then
					if near < 0.0001 then
						gx, gz, near = DX[i % DIRECTIONS + 1], DZ[i % DIRECTIONS + 1], 1
					end
					local push = 0.15 * (2.6 / sqrt(near) - 1)
					px += gx * push
					pz += gz * push
				end
			end
		end
		local x, z = inside(ant.x + dx * go + px, ant.z + dz * go + pz, SWARM.size)
		ant.x, ant.z = q(x), q(z)
	end
end

---------------------------------------------------------------- the enemies

-- Whom an enemy goes for: the queen gladly, an ant that is in the way, a mirage before all.
local function choosePrey(s: State, foe: Foe): number
	local hero = s.hero
	local gx, gz = hero.x - foe.x, hero.z - foe.z
	local gap = (gx * gx + gz * gz) * 0.5
	local hard = iron(s)
	if hard and gap * 2 < (hard.radius or 0) ^ 2 then
		return 0
	end
	local best = 0
	for n, decoy in s.decoys do
		gx, gz = decoy.x - foe.x, decoy.z - foe.z
		local far = (gx * gx + gz * gz) * 0.1
		if far < gap then
			best, gap = -n, far
		end
	end
	if best == 0 and s.tick < hero.unseen then
		gap = math.huge
	end
	for n, ant in s.ants do
		if not ant.down then
			gx, gz = ant.x - foe.x, ant.z - foe.z
			local far = gx * gx + gz * gz
			if far < gap then
				best, gap = n, far
			end
		end
	end
	return best
end

-- A big one never stands on the queen, where nobody could see her: both give way until they only touch. She may dash
-- through it, and it may run her over.
local function part(foe: Foe, hero: Hero, room: number)
	local dx, dz = hero.x - foe.x, hero.z - foe.z
	local far = sqrt(dx * dx + dz * dz)
	if far >= room or hero.dash > 0 then
		return
	elseif far < 0.01 then
		dx, dz, far = foe.fx, foe.fz, 1
	end
	local step = (room - far) * 0.35 / far
	local x, z = inside(hero.x + dx * step, hero.z + dz * step, HERO.size)
	hero.x, hero.z = q(x), q(z)
	x, z = inside(foe.x - dx * step, foe.z - dz * step, FOES[foe.kind].size)
	foe.x, foe.z = q(x), q(z)
end

local solid: { number } = {} -- how wide each one is just now, so that pushing costs little
local function enemies(s: State, tell: Tell)
	local hero, foes, tick = s.hero, s.foes, s.tick
	local quick = min(WAVE.speed[2], 1 + WAVE.speed[1] * (s.wave - 1))
	quick += max(0, s.clock - WAVE.patience) * WAVE.hurry
	local born = 0 -- called by a matriarch in this tick
	local bornX, bornZ = 0, 0
	table.clear(solid)
	for i, foe in foes do
		solid[i] = if foe.mood == "rise" then -1000 else FOES[foe.kind].size
	end
	for i = 1, #foes do
		local foe = foes[i]
		local kind = foe.kind
		local def = FOES[kind]
		if foe.sx ~= 0 or foe.sz ~= 0 then
			local x, z = inside(foe.x + foe.sx, foe.z + foe.sz, def.size)
			foe.x, foe.z, foe.sx, foe.sz = q(x), q(z), q(foe.sx * 0.8), q(foe.sz * 0.8)
			if foe.sx * foe.sx + foe.sz * foe.sz < 0.002 then
				foe.sx, foe.sz = 0, 0
			end
		end
		local slow = slowed[foe.id]
		if tick < foe.dazed or (slow and tick % 6 >= slow * 6) then
			continue -- a slowed one misses some of the ticks, which slows down everything it does
		end
		local prey = foe.prey
		if
			(tick + foe.id) % 12 == 0
			or (prey > 0 and (not s.ants[prey] or s.ants[prey].down))
			or (prey < 0 and not s.decoys[-prey])
		then
			prey = choosePrey(s, foe)
			foe.prey = prey
		end
		local hx, hz, wide = hero.x, hero.z, HERO.size
		if prey > 0 then
			hx, hz, wide = s.ants[prey].x, s.ants[prey].z, SWARM.size
		elseif prey < 0 then
			hx, hz = s.decoys[-prey].x, s.decoys[-prey].z
		end
		local dx, dz = hx - foe.x, hz - foe.z
		local far = max(0.01, sqrt(dx * dx + dz * dz))
		dx, dz = dx / far, dz / far
		local mood = foe.mood
		local left = foe.left - 1
		foe.left = left
		local go = 0 -- studs in this tick, along (dx, dz)
		if mood == "walk" then
			foe.fx, foe.fz = dx, dz
			go = def.speed * quick / TICKS
			local aim = 0
			if kind == "nipper" then
				if far < def.size + wide + NIPPER.reach then
					go = 0
					if left <= 0 then
						aim, foe.move = NIPPER.aim, "bite"
					end
				end
			elseif kind == "spitter" then
				if far < SPITTER.near then
					go = -go * SPITTER.retreat
				elseif far < SPITTER.far then
					go = 0
				end
				if left <= 0 and far < SPITTER.far + 4 then
					aim, foe.move = SPITTER.aim, "spit"
				end
			elseif kind == "brute" then
				if left <= 0 and far < BRUTE.far then
					aim, foe.move, foe.hit = BRUTE.aim, "charge", false
				end
			elseif kind == "burster" then
				if far < def.size + wide + BURSTER.near then
					aim, foe.move = BURSTER.swell, "burst"
				end
			else
				if far < 10 then
					go = 0
				end
				if left <= 0 then
					aim, foe.move = MATRIARCH.aim, if roll(s) < 0.62 then "slam" else "call"
				end
			end
			if aim > 0 then
				foe.mood, foe.left, go = "aim", aim, 0
				tell("aim", foe.x, foe.z, foe.id, kind, aim)
			end
		elseif mood == "aim" then
			local move = foe.move
			if move ~= "charge" or left >= BRUTE.lock then
				foe.fx, foe.fz = dx, dz
			end
			if move == "burst" then
				go = def.speed * quick * 0.3 / TICKS
			end
			if left <= 0 then
				foe.mood, foe.left = "rest", 0
				if move == "bite" then
					foe.left = NIPPER.rest
					if far < def.size + wide + NIPPER.reach + 1 then
						if prey == 0 then
							hurt(s, def.damage, kind, foe, tell)
						elseif prey > 0 then
							wound(s, s.ants[prey], def.damage, tell)
						end
					end
				elseif move == "spit" then
					foe.left = SPITTER.rest
					local speed = SPITTER.glob.speed / TICKS
					table.insert(s.shots, {
						id = id(s),
						x = foe.x + dx * def.size,
						z = foe.z + dz * def.size,
						vx = q(dx * speed),
						vz = q(dz * speed),
						damage = def.damage,
						left = SPITTER.glob.life,
					})
					tell("spit", foe.x, foe.z, foe.id, kind, 0)
				elseif move == "charge" then
					foe.mood, foe.left = "act", BRUTE.charge
					tell("charge", foe.x, foe.z, foe.id, kind, 0)
				elseif move == "burst" then
					foe.hp = 0
					tell("blast", foe.x, foe.z, foe.id, kind, BURSTER.blast)
					for _, other in foes do
						local gx, gz = other.x - foe.x, other.z - foe.z
						if other ~= foe and gx * gx + gz * gz < BURSTER.blast * BURSTER.blast then
							strike(other, def.damage * BURSTER.crowd, tell)
						end
					end
					blow(s, foe.x, foe.z, BURSTER.blast, def.damage, kind, tell)
				elseif move == "slam" then
					foe.left = MATRIARCH.rest
					table.insert(s.rings, {
						id = id(s),
						x = foe.x,
						z = foe.z,
						radius = def.size,
						damage = def.damage,
						hit = false,
					})
					tell("slam", foe.x, foe.z, foe.id, kind, MATRIARCH.ring.reach)
				else
					foe.left = MATRIARCH.rest
					born = min(WAVE.crowd - #foes, MATRIARCH.calls + s.wave // MATRIARCH.every - 1)
					bornX, bornZ = foe.x, foe.z
					tell("call", foe.x, foe.z, foe.id, kind, 0)
				end
			end
		elseif mood == "act" then -- only brutes: a straight line, whatever is in it
			dx, dz = foe.fx, foe.fz
			go = BRUTE.chargeSpeed / TICKS
			if not foe.hit then
				local gx, gz = hero.x - foe.x, hero.z - foe.z
				local reach = def.size + HERO.size + 0.4
				if gx * gx + gz * gz < reach * reach then
					foe.hit = hurt(s, def.damage, kind, foe, tell)
				end
			end
			-- ants in the way are run over: a blow in every fourth tick
			if left % 4 == 0 then
				for _, ant in s.ants do
					local gx, gz = ant.x - foe.x, ant.z - foe.z
					local reach = def.size + SWARM.size
					if gx * gx + gz * gz < reach * reach then
						wound(s, ant, def.damage * 0.5, tell)
					end
				end
			end
			if left <= 0 or foe.x * foe.x + foe.z * foe.z > (RADIUS - def.size - 0.5) ^ 2 then
				foe.mood, foe.left = "rest", BRUTE.rest
			end
		elseif mood == "rest" then
			if kind == "nipper" then
				foe.fx, foe.fz = dx, dz
				go = if far < 6 then -def.speed * 0.25 / TICKS else 0
			elseif kind == "spitter" and far < SPITTER.near then
				go = -def.speed * quick * SPITTER.retreat / TICKS
			end
			if left <= 0 then
				foe.mood, foe.left = "walk", 0
				if kind == "matriarch" or kind == "brute" then
					foe.left = 20
				end
			end
		elseif left <= 0 then -- up at last
			foe.mood, foe.left = "walk", if kind == "matriarch" then 30 else 0
			foe.fx, foe.fz = dx, dz
		end

		-- They push each other aside; each pair in every second tick.
		local px, pz = 0, 0
		if mood ~= "rise" and mood ~= "act" then
			local x, z = foe.x, foe.z
			for j = 1 + (i + tick) % 2, #foes, 2 do
				local other = foes[j]
				local room = def.size + solid[j]
				local gx = x - other.x
				if gx < room and gx > -room and j ~= i then
					local gz = z - other.z
					local near = gx * gx + gz * gz
					if near < room * room then
						if near < 0.0001 then
							gx, gz, near = DX[i % DIRECTIONS + 1], DZ[i % DIRECTIONS + 1], 1
						end
						local push = 0.3 * (room / sqrt(near) - 1) * (if kind == "matriarch" then 0.1 else 1)
						px += gx * push
						pz += gz * push
					end
				end
			end
		end
		if go ~= 0 or px ~= 0 or pz ~= 0 then
			local x, z = inside(foe.x + dx * go + px, foe.z + dz * go + pz, def.size)
			foe.x, foe.z = q(x), q(z)
		end
		if (kind == "matriarch" or kind == "brute") and mood ~= "rise" and mood ~= "act" then
			part(foe, hero, def.size + HERO.size)
		end
		foe.fx, foe.fz = q(foe.fx), q(foe.fz)
	end
	for n = 1, born do
		local turn = (n * 5 + s.tick) % DIRECTIONS + 1
		local x, z = inside(bornX + DX[turn] * 8, bornZ + DZ[turn] * 8, 2)
		add(s, "nipper", x, z)
	end
end

local function dangers(s: State, tell: Tell)
	local hero = s.hero
	for i = #s.shots, 1, -1 do
		local shot = s.shots[i]
		shot.x, shot.z, shot.left = q(shot.x + shot.vx), q(shot.z + shot.vz), shot.left - 1
		local gx, gz = shot.x - hero.x, shot.z - hero.z
		local near = SPITTER.glob.size * 0.8 + HERO.size * 0.7
		local gone = shot.left <= 0 or shot.x * shot.x + shot.z * shot.z > RADIUS * RADIUS
		if not gone and gx * gx + gz * gz < near * near and hero.dash == 0 then
			gone = true
			hurt(s, shot.damage, "spitter", nil, tell)
		end
		for _, ant in s.ants do
			local ax, az = shot.x - ant.x, shot.z - ant.z
			if not gone and not ant.down and ax * ax + az * az < 4 then
				gone = true
				wound(s, ant, shot.damage, tell)
			end
		end
		if gone then
			tell("splat", shot.x, shot.z, shot.id, "", 0)
			table.remove(s.shots, i)
		end
	end
	local rule = MATRIARCH.ring
	for i = #s.rings, 1, -1 do
		local ring = s.rings[i]
		local before = ring.radius
		ring.radius = q(before + rule.speed / TICKS)
		local gx, gz = hero.x - ring.x, hero.z - ring.z
		local gap = sqrt(gx * gx + gz * gz) - ring.radius
		if not ring.hit and gap < rule.width and gap > -rule.width then
			ring.hit = hurt(s, ring.damage, "matriarch", nil, tell)
		end
		for _, ant in s.ants do
			local ax, az = ant.x - ring.x, ant.z - ring.z
			local far = ax * ax + az * az
			if far >= before * before and far < ring.radius * ring.radius then -- it passes each of them once
				wound(s, ant, ring.damage * 0.6, tell)
			end
		end
		if ring.radius >= rule.reach then
			table.remove(s.rings, i)
		end
	end
end

---------------------------------------------------------------- the whole

-- The wave in which an army of this strength begins, and how many times the health and damage of the smallest it has.
function Trial.standing(strength: number): (number, number)
	local rule = Config.army
	local times = max(rule.least, strength) / rule.base
	-- 1 + 2 * log2 is the wave that is a match for it
	return max(1, floor(1.5 + math.log(times, 2) * 2 - rule.early)), times ^ rule.weight
end

-- What an army turns into. For the server: it uses functions that two machines may round differently.
function Trial.entry(queen: string, strength: number, squads: { Squad }): Entry
	local rule = Config.army
	local start, might = Trial.standing(strength)
	-- each kind gets as many of the places as it has of the army's power, and every strong one at least one
	type Kind = { squad: Squad, power: number, bodies: number }
	local kinds: { Kind } = {}
	local all, soldiers = 0, 0
	local merged: { [string]: Squad } = {}
	for _, squad in squads do
		local same = merged[squad.unit]
		if same then
			same.hp += (squad.hp - same.hp) * squad.count / (same.count + squad.count)
			same.damage += (squad.damage - same.damage) * squad.count / (same.count + squad.count)
			same.count += squad.count
		else
			merged[squad.unit] = table.clone(squad)
		end
	end
	for _, squad in merged do
		local def = Units.byId[squad.unit]
		local blows = max(squad.damage, squad.hp * 0.05) / def.cooldown
		local power = squad.count * Units.worth(squad.unit) * sqrt(blows * squad.hp)
		table.insert(kinds, { squad = squad, power = power, bodies = 0 })
		all += power
		soldiers += squad.count
	end
	table.sort(kinds, function(a, b)
		return if a.power ~= b.power then a.power > b.power else a.squad.unit < b.squad.unit
	end)
	local bodies = min(rule.ants, soldiers)
	for _ = 1, bodies do
		local best: Kind?, need = nil, -math.huge
		for i, kind in kinds do
			if kind.bodies < kind.squad.count then
				local n = if kind.bodies == 0 and i <= bodies
					then 100 - i
					else kind.power / all * bodies - kind.bodies
				if n > need then
					best, need = kind, n
				end
			end
		end
		if best then
			best.bodies += 1
		end
	end
	local ants: { Recruit } = {}
	for _, kind in kinds do
		local squad = kind.squad
		local def = Units.byId[squad.unit]
		for _ = 1, kind.bodies do
			local share = 0.5 / bodies + 0.5 * kind.power / all / kind.bodies
			-- a beetle takes more, a wasp bites harder
			local tough = math.clamp((squad.hp * def.cooldown / max(1, squad.damage) / 10) ^ 0.25, 0.75, 1.4)
			table.insert(ants, {
				unit = def.id,
				role = (if def.heal then "mend" elseif def.range >= 12 then "shoot" else "bite") :: Role,
				hp = max(1, q(SWARM.hp * might * share * tough)),
				damage = q(SWARM.damage * might * share / tough),
			})
		end
	end
	return {
		queen = queen,
		might = q(might),
		start = start,
		ants = ants,
	}
end

function Trial.new(seed: number, entry: Entry): State
	local noble = Config.noble(entry.queen)
	local power = q(HERO.damage * entry.might * noble)
	local hp = q(HERO.hp * entry.might * noble)
	local s: State = {
		tick = 0,
		dice = floor(seed) % 2147483646 + 1,
		phase = "fight",
		left = 0,
		wave = entry.start - 1,
		clock = 0,
		score = 0,
		kills = 0,
		nextId = 0,
		due = {},
		entry = entry,
		hero = {
			x = 0,
			z = 0,
			fx = 0,
			fz = -1,
			moving = false,
			hp = hp,
			most = hp,
			speed = q(HERO.speed / TICKS),
			damage = power,
			reach = HERO.reach,
			jaws = HERO.jaws,
			bite = HERO.bite,
			biteAt = 0,
			dash = 0,
			dashAt = 0,
			dashRest = HERO.dashRest,
			safeAt = 0,
			struck = {},
			rush = 0,
			power = power,
			shield = 0,
			castAt = 0,
			castRest = Config.abilities[entry.queen].rest,
			ax = 0,
			az = -1,
			unseen = 0,
			next = 1,
			iron = 0,
			frenzy = 0,
			pace = 1,
		},
		ants = {},
		fields = {},
		casts = {},
		darts = {},
		decoys = {},
		foes = {},
		shots = {},
		rings = {},
		crumbs = {},
		offer = {},
		ups = {},
	}
	for w = 1, entry.start - 1 do -- the waves a strong army is spared count as cleared
		s.score += WAVE.points * w + WAVE.credit
	end
	for i, recruit in entry.ants do
		local turn = i * 13 % DIRECTIONS + 1
		local out = if i % 2 == 0 then 9 else 12
		table.insert(s.ants, {
			id = id(s),
			unit = recruit.unit,
			role = recruit.role,
			x = q(DX[turn] * out),
			z = q(DZ[turn] * out),
			fx = 0,
			fz = -1,
			hp = recruit.hp,
			most = recruit.hp,
			damage = recruit.damage,
			prey = 0,
			at = i * 2,
			moving = false,
			down = false,
			shield = 0,
			till = 0,
		})
	end
	begin(s, none)
	return s
end

-- After a wave: the hurt recover a little, some of the fallen get up, and helpers go home.
local function regroup(s: State, tell: Tell)
	local fallen = 0
	for i = #s.ants, 1, -1 do
		local ant = s.ants[i]
		if ant.till > 0 then
			if not ant.down then
				tell("fall", ant.x, ant.z, ant.id, ant.unit, 0)
			end
			table.remove(s.ants, i)
		elseif ant.down then
			fallen += 1
		end
	end
	local back = math.ceil(fallen * min(1, SWARM.back + EFFECT.brood * (s.ups.brood or 0)))
	for _, ant in s.ants do
		ant.prey = 0
		if not ant.down then
			ant.hp = q(min(ant.most, ant.hp + ant.most * SWARM.heal))
		elseif back > 0 then
			back -= 1
			rise(s, ant, tell)
		end
	end
end

-- Plays one byte. False when it makes no sense now: a move while choosing, a choice while fighting, or anything after
-- the end. The state is untouched then.
function Trial.step(s: State, input: number, listen: Tell?): boolean
	local tell: Tell = listen or none
	if input > PICK then
		local upgrade = s.offer[input - PICK]
		if s.phase ~= "choose" or not upgrade then
			return false
		end
		take(s, upgrade)
		table.clear(s.offer)
		begin(s, tell)
		return true
	elseif s.phase == "choose" or s.phase == "over" or input % DASH > DIRECTIONS or input >= PICK then
		return false
	end
	s.tick += 1
	s.clock += 1
	arrive(s)
	champion(s, input, tell)
	aftermath(s, tell)
	swarm(s, tell)
	bury(s, tell) -- so that nobody bites after it has died
	enemies(s, tell)
	dangers(s, tell)
	bury(s, tell)
	if s.hero.hp <= 0 or s.tick >= Config.LONGEST then
		s.phase = "over"
		tell("over", s.hero.x, s.hero.z, 0, "", s.score)
	elseif s.phase == "cheer" then
		s.left -= 1
		if s.left <= 0 then
			s.phase = "choose"
			offer(s)
		end
	elseif #s.foes == 0 and #s.due == 0 then
		s.phase, s.left = "cheer", WAVE.cheer
		s.score += WAVE.points * s.wave
		table.clear(s.shots)
		table.clear(s.rings)
		for _, list in { s.decoys, s.fields, s.darts, s.casts } :: { { any } } do
			table.clear(list)
		end
		local hero = s.hero
		hero.unseen, hero.next, hero.iron, hero.shield = 0, 1, 0, 0
		heal(hero, hero.most * HERO.rest)
		regroup(s, tell)
		tell("clear", s.hero.x, s.hero.z, 0, "", s.wave)
	end
	return true
end

-- A number that two equal fights share and two different ones practically never.
function Trial.mark(s: State): number
	local hero = s.hero
	local sum = s.tick * 31 + s.dice + s.score * 7 + hero.hp * 1024 + hero.x * 3072 + hero.z * 5120
	for i, foe in s.foes do
		sum += (foe.x * 1024 + foe.z * 2048 + foe.hp * 1024 + foe.left) * (i % 7 + 1)
	end
	for i, ant in s.ants do
		sum += (ant.x * 1024 + ant.z * 2048 + ant.hp * 1024) * (i % 5 + 1)
	end
	return floor(sum) % 1000000007
end

return Trial
