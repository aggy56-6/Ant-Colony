--!strict
--!native
--!optimize 2
-- "Last Ant Standing" as a pure simulation: the same seed and the same inputs give the same fight on every machine. The
-- player's device runs it at once, the server runs it again from the inputs, and only the server's result counts.
-- So nothing here may differ between two machines: no math.sin, no math.random, no clock, and every position is rounded
-- (`q`), which swallows a last digit that another processor works out differently.
-- The state is plain data without holes, so that it can be sent whole when the two disagree after all.
local Config = require(script.Parent.Parent.Config.Trial)

export type Phase = "fight" | "cheer" | "choose" | "over"
export type Mood = "rise" | "walk" | "aim" | "act" | "rest" -- `aim` is the warning, `act` a charge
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
	hero: Hero,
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
	x: number,
	z: number,
	id: number,
	kind: string,
	amount: number,
}

local Trial = {}

---------------------------------------------------------------- inputs, one byte each

-- 0 stands still, 1 to 32 run in a direction, clockwise from -Z; DASH is added to either. PICK + 1 to 3 chooses an
-- upgrade, which takes no time.
Trial.DIRECTIONS = 32
Trial.DASH = 64
Trial.PICK = 128
-- Whoever appears at least this far out came through a gate, not out of the ground.
Trial.GATE = Config.RADIUS - 8
local DIRECTIONS, DASH, PICK = Trial.DIRECTIONS, Trial.DASH, Trial.PICK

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
function Trial.input(x: number, z: number, dash: boolean): number
	local byte = 0
	if x * x + z * z > 0.04 then
		byte = math.round(math.atan2(x, -z) / (2 * math.pi) * DIRECTIONS) % DIRECTIONS + 1
	end
	return byte + (if dash then DASH else 0)
end

---------------------------------------------------------------- numbers

local TICKS, RADIUS = Config.TICKS, Config.RADIUS
local HERO, FOES, WAVE, EFFECT = Config.hero, Config.foes, Config.wave, Config.effect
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

local function grow(rule: { number }, wave: number): number
	local w = wave - 1
	return 1 + rule[1] * w + rule[2] * w * w
end
function Trial.toughness(wave: number): number
	return grow(WAVE.hp, wave)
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
		hp = floor(FOES[kind].hp * grow(WAVE.hp, s.wave)),
		mood = "rise" :: Mood,
		left = WAVE.rise,
		move = "",
		hit = false,
		moonAt = 0,
	})
end

---------------------------------------------------------------- waves

local ORDER = { "nipper", "spitter", "brute", "burster" }

-- Fills `due` with the wave: a few kinds by weight until its strength is used up, in groups.
local function muster(s: State)
	local w = s.wave - 1
	local rule = WAVE.strength
	local budget = rule[1] + rule[2] * w + rule[3] * w * w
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
	local group = WAVE.group + w // 3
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
			if upgrade.id ~= "meal" or s.hero.hp < s.hero.most * 0.65 then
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

local function heal(hero: Hero, amount: number)
	hero.hp = q(min(hero.most, hero.hp + amount))
end

local function take(s: State, upgrade: string)
	local hero = s.hero
	local n = (s.ups[upgrade] or 0) + 1
	s.ups[upgrade] = n
	if upgrade == "jaws" then
		hero.damage = HERO.damage * (1 + EFFECT.jaws * n)
	elseif upgrade == "haste" then
		hero.bite = floor(hero.bite * EFFECT.haste + 0.5)
	elseif upgrade == "reach" then
		hero.reach += EFFECT.reach
	elseif upgrade == "wide" then
		hero.jaws += 1
	elseif upgrade == "shell" then
		hero.most += EFFECT.shell
		heal(hero, EFFECT.shell)
	elseif upgrade == "feet" then
		hero.speed = q(HERO.speed * (1 + EFFECT.feet * n) / TICKS)
	elseif upgrade == "dash" then
		hero.dashRest = floor(hero.dashRest * EFFECT.dash + 0.5)
	elseif upgrade == "meal" then
		heal(hero, hero.most * EFFECT.meal)
	end
end

---------------------------------------------------------------- blows

-- `by` can be hurt back; `from` says what it was.
local function hurt(s: State, amount: number, from: string, by: Foe?, tell: Tell): boolean
	local hero = s.hero
	if s.tick < hero.safeAt or hero.dash > 0 or hero.hp <= 0 then
		return false
	end
	local dealt = q(amount * grow(WAVE.damage, s.wave))
	hero.hp = max(0, q(hero.hp - dealt))
	hero.safeAt = s.tick + HERO.mercy
	tell("hurt", hero.x, hero.z, 0, from, dealt)
	local thorns = s.ups.thorns
	if by and thorns then
		by.hp -= EFFECT.thorns * thorns
		tell("hit", by.x, by.z, by.id, by.kind, EFFECT.thorns * thorns)
	end
	return true
end

local function strike(foe: Foe, amount: number, tell: Tell)
	foe.hp = q(foe.hp - amount)
	tell("hit", foe.x, foe.z, foe.id, foe.kind, amount)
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
				heal(s.hero, EFFECT.hunger * hunger)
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

---------------------------------------------------------------- the champion

local function inside(x: number, z: number, size: number): (number, number)
	local far = x * x + z * z
	local most = RADIUS - size
	if far > most * most then
		local k = most / sqrt(far)
		return x * k, z * k
	end
	return x, z
end

local function champion(s: State, input: number, tell: Tell)
	local hero, foes, tick = s.hero, s.foes, s.tick
	local direction = input % DASH
	local dx, dz = DX[direction] or 0, DZ[direction] or 0
	hero.moving = direction > 0
	if hero.moving and hero.dash == 0 then
		hero.fx, hero.fz = dx, dz
	end
	if input >= DASH and hero.dash == 0 and tick >= hero.dashAt then
		hero.dash = HERO.dash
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
		local cuts = s.ups.strike
		if cuts then
			for _, foe in foes do
				local gx, gz = foe.x - hero.x, foe.z - hero.z
				local reach = HERO.size + FOES[foe.kind].size + 1
				if
					foe.mood ~= "rise"
					and gx * gx + gz * gz < reach * reach
					and not table.find(hero.struck, foe.id)
				then
					table.insert(hero.struck, foe.id)
					strike(foe, EFFECT.strike * cuts, tell)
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
				tell("bite", prey.x, prey.z, prey.id, prey.kind, 0)
			end
			table.insert(bitten, prey)
			strike(prey, hero.damage, tell)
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
						strike(foe, rule.damage * (1 + 0.15 * (s.wave - 1)), tell)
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
					foe.hp = q(foe.hp - EFFECT.acid.damage * acid)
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
			heal(hero, Config.crumb.heal)
			tell("eat", crumb.x, crumb.z, crumb.id, "", Config.crumb.heal)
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

---------------------------------------------------------------- the enemies

local solid: { number } = {} -- how wide each one is just now, so that pushing costs little
local function enemies(s: State, tell: Tell)
	local hero, foes = s.hero, s.foes
	local hx, hz = hero.x, hero.z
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
				if far < def.size + HERO.size + NIPPER.reach then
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
				if far < def.size + HERO.size + BURSTER.near then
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
					if far < def.size + HERO.size + NIPPER.reach + 1 then
						hurt(s, def.damage, kind, foe, tell)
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
					if far < BURSTER.blast + HERO.size * 0.5 then
						hurt(s, def.damage, kind, nil, tell)
					end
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
			if not foe.hit and far < def.size + HERO.size + 0.4 then
				foe.hit = hurt(s, def.damage, kind, foe, tell)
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
			local wide, x, z = def.size, foe.x, foe.z
			for j = 1 + (i + s.tick) % 2, #foes, 2 do
				local other = foes[j]
				local room = wide + solid[j]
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
		if gone then
			tell("splat", shot.x, shot.z, shot.id, "", 0)
			table.remove(s.shots, i)
		end
	end
	local rule = MATRIARCH.ring
	for i = #s.rings, 1, -1 do
		local ring = s.rings[i]
		ring.radius = q(ring.radius + rule.speed / TICKS)
		local gx, gz = hero.x - ring.x, hero.z - ring.z
		local gap = sqrt(gx * gx + gz * gz) - ring.radius
		if not ring.hit and gap < rule.width and gap > -rule.width then
			ring.hit = hurt(s, ring.damage, "matriarch", nil, tell)
		end
		if ring.radius >= rule.reach then
			table.remove(s.rings, i)
		end
	end
end

---------------------------------------------------------------- the whole

function Trial.new(seed: number): State
	local s: State = {
		tick = 0,
		dice = floor(seed) % 2147483646 + 1,
		phase = "fight",
		left = 0,
		wave = 0,
		clock = 0,
		score = 0,
		kills = 0,
		nextId = 0,
		due = {},
		hero = {
			x = 0,
			z = 0,
			fx = 0,
			fz = -1,
			moving = false,
			hp = HERO.hp,
			most = HERO.hp,
			speed = q(HERO.speed / TICKS),
			damage = HERO.damage,
			reach = HERO.reach,
			jaws = HERO.jaws,
			bite = HERO.bite,
			biteAt = 0,
			dash = 0,
			dashAt = 0,
			dashRest = HERO.dashRest,
			safeAt = 0,
			struck = {},
		},
		foes = {},
		shots = {},
		rings = {},
		crumbs = {},
		offer = {},
		ups = {},
	}
	begin(s, none)
	return s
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
		heal(s.hero, HERO.rest)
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
	return floor(sum) % 1000000007
end

return Trial
