--!strict
--!native
--!optimize 2
-- Turns joints into one world CFrame per part. Pure arithmetic: runs for hundreds of rigs a frame, so the legs work on
-- plain numbers and make nothing but the finished CFrames.
-- Walk: every leg is solved from its foot. A foot stands still on the ground while the body passes over it, then lifts,
-- reaches forward and plants. Neighbouring legs are half a cycle apart, so three feet of six always hold (tripod gait).
local Curves = require(script.Parent.Curves)
local Frame = require(script.Parent.Frame)
local Idles = require(script.Parent.Idles)
local Nature = require(script.Parent.Nature)
local Reactions = require(script.Parent.Reactions)

export type Joint = {
	kind: number, -- Pose.Kind
	parent: number, -- index of an earlier joint
	pivot: Vector3, -- model space, at rest
	offset: Vector3, -- pivot relative to the parent's pivot
	side: number, -- +1 right (+X), -1 left, 0 centre
	phase: number,
	amp: number,
	rate: number,
}
export type Leg = {
	parent: number, -- group that carries the hip
	hx: number, -- hip relative to that group's pivot
	hy: number,
	hz: number,
	fx: number, -- ankle at rest, relative to the root
	fy: number,
	fz: number,
	upper: number, -- femur length
	lower: number, -- tibia length
	phase: number, -- share of a cycle
	side: number,
	femur: number, -- group indices; their frames sit mid-bone with Y pointing away from the hip
	tibia: number,
	foot: number,
	row: number, -- counted from the front
	last: boolean, -- hindmost pair: stays put when the others step
	second: boolean, -- belongs to the tripod that settles last
}
-- How a creature carries itself. Lengths in studs, angles in radians.
export type Manner = {
	bob: number, -- rise and fall per step
	roll: number,
	lift: number, -- how high the feet are raised
	lean: number, -- nose down while walking
}
export type Rig = {
	model: Model,
	parts: { BasePart },
	rest: { CFrame },
	joints: { [number]: Joint? }, -- by part index; nil = moves with the body
	height: number,
	groups: { Joint }, -- parents before children; [1] planted root, [2] body
	owner: { number }, -- part index -> group index
	offsets: { CFrame }, -- part CFrame relative to its group's pivot
	centred: { boolean }, -- parts whose offset is nothing at all (most leg parts)
	legs: { Leg },
	manner: Manner,
	stride: number, -- studs covered by one full gait cycle
	lunge: number,
	rear: number, -- radians the body tips nose-up when it means trouble
	size: number, -- the scale it was built at
	wide: number, -- half the width of its body
	belly: number, -- how far the body can sink before it touches the ground
	detail: number, -- 1 full, 2 far, 3 crowd
	nature: Nature.Nature,
}
export type State = {
	moving: number,
	attack: number,
	special: boolean?, -- the attack is the use of its power, see Nature
	fly: boolean,
	gait: number?, -- walked distance in cycles; without it legs run on time alone
	-- everything below may be left out
	seed: number?, -- unit id; decides which idle habits are played when
	advance: number?, -- share of a full stride covered per cycle, 1 by default
	spin: number?, -- radians turned per cycle; the feet walk the circle
	turn: number?, -- -1..1, how hard it is turning (+ = left): the body leans in, head first, abdomen last
	surge: number?, -- -1..1, setting off (+) or pulling up (-)
	alert: number?, -- 0..1, enemies are near
	hurt: number?, -- progress of a flinch, with the push in the creature's own space and its force 0..1
	hurtX: number?,
	hurtZ: number?,
	hurtPower: number?,
	cheer: number?, -- progress of a victory dance
	dig: number?, -- 0..1, at work with jaws and feet
	carry: number?, -- goods: 1 held (default), 0 set down in front, -1 gone into the ground
	limp: number?, -- 0..1, legs folded over the belly
	splay: number?, -- 0..1, legs give way outwards and the belly meets the ground
	crouch: number?, -- 0..1, squashed by a landing
	greet: number?, -- 0..1, touching antennae with somebody `greetYaw` radians to the left
	greetYaw: number?,
	far: number?, -- fliers that sting: studs to the target, along and down
	below: number?,
}

local Pose = {
	Kind = {
		Root = 1,
		Body = 2,
		Femur = 3, -- the three leg kinds are placed by the leg solver
		Tibia = 4,
		Head = 5,
		Jaw = 6,
		Antenna = 7,
		Abdomen = 8,
		Wing = 9,
		Arm = 10, -- claws, pincers, stinger tails: swings by amp at the strike
		Mallet = 11, -- beats all the time
		Segment = 12, -- centipede body
		Sway = 13, -- cloth, crests
		Foot = 14,
		Feeler = 15, -- the bent outer half of an antenna
		Load = 16, -- whatever is being carried
		Bolas = 17, -- a weight on a thread
		Halo = 19, -- a wheel behind the back, turning all the time
		Orb = 18, -- a ball on the ground, rolling as far as its owner walks; amp = its radius
	},
	STRIKE_AT = Curves.STRIKE_AT, -- attack progress at which the blow lands
	DUTY = 0.54, -- share of a cycle each foot spends on the ground
}
local K = Pose.Kind
local sin, cos, abs, max, min, sqrt = math.sin, math.cos, math.abs, math.max, math.min, math.sqrt
local Angles, newCF, newV = CFrame.Angles, CFrame.new, Vector3.new
local TAU = 2 * math.pi
local DUTY = Pose.DUTY

-- -0.4 at full wind-up, 1 when the blow lands, back to 0.
function Pose.strike(progress: number): number
	return Curves.hit(progress) - 0.4 * Curves.wind(progress)
end

local world: { CFrame } = {}
local frame = Frame.new()

-- Fills world[femur | tibia | foot] for each leg. `walk` 0..1 blends from standing to walking.
local function placeLegs(
	rig: Rig,
	root: CFrame,
	gait: number,
	walk: number,
	fly: boolean,
	t: number,
	stride: number,
	spin: number
)
	local base = if fly then world[2] else root
	local px, py, pz, r00, r01, r02, r10, r11, r12, r20, r21, r22 = base:GetComponents()
	local from = 0
	local qx, qy, qz, q00, q01, q02, q10, q11, q12, q20, q21, q22 = 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1
	local lift = rig.manner.lift
	local pivotY = rig.groups[2].pivot.Y
	local c = frame
	local air, limp, splay = min(1, c.air), c.limp, c.splay
	local step, stepUp = c.step, c.stepUp
	local special = c.pawRight ~= 0
		or c.pawLeft ~= 0
		or c.kickRight ~= 0
		or c.kickLeft ~= 0
		or step ~= 0
		or air ~= 0
		or limp ~= 0
		or splay ~= 0
	local paws = rig.nature.paws
	for _, leg in rig.legs do
		if leg.parent ~= from then
			from = leg.parent
			qx, qy, qz, q00, q01, q02, q10, q11, q12, q20, q21, q22 = world[from]:GetComponents()
		end
		-- where the ankle should be, in the root's space
		local x, y, z, tilt = leg.fx, leg.fy, leg.fz, 0
		if fly then -- tucked up under the body
			x *= 0.62
			y = leg.hy - (leg.upper + leg.lower) * 0.3
			z = z * 0.6 + leg.upper * 0.3 + sin(t * 5 + leg.phase * TAU) * leg.upper * 0.06
			tilt = -0.7
			if from ~= 2 then
				y += rig.groups[from].pivot.Y - pivotY
			end
		elseif walk > 0 then
			-- one tripod sets off, and comes home, before the other, so a stop takes two steps
			local k = min(1, walk * 1.6 - (if leg.second then 0.6 else 0))
			if k > 0 then
				k = k * k * (3 - 2 * k)
				local p = (gait + leg.phase) % 1
				local along: number
				if p < DUTY then
					along = p / DUTY - 0.5
				else
					local q = (p - DUTY) / (1 - DUTY)
					local up = sin(q * math.pi)
					along = 0.5 - q * q * (3 - 2 * q)
					y += up * lift * k
					x += leg.side * up * lift * 0.25 * k
					tilt = -sin(q * TAU) * 0.5 * k
				end
				if spin ~= 0 then
					local a = -along * DUTY * spin * k
					local ca, sa = cos(a), sin(a)
					x, z = x * ca + z * sa, z * ca - x * sa
				end
				z += along * DUTY * stride * k
				y += k * (1 - k) * 2.6 * lift -- picked up while it finds its standing place
			end
		end
		if special then
			local hang = air
			local side, reach = leg.side, leg.upper + leg.lower
			local hipX, hipY, hipZ = leg.hx, leg.hy + pivotY, leg.hz
			if from ~= 2 then
				local pivot = rig.groups[from].pivot
				hipX, hipY, hipZ = leg.hx + pivot.X, leg.hy + pivot.Y, leg.hz + pivot.Z
			end
			if not leg.last then
				z -= step
				y += stepUp
			end
			if leg.row <= paws then
				local w = min(1, if side > 0 then c.pawRight else c.pawLeft)
				if w > 0 then
					x += (hipX + side * c.pawX * reach - x) * w
					y += (max(hipY + c.pawY * reach, leg.fy + 0.08 * reach) - y) * w + 0.4 * reach * w * (1 - w)
					z += (hipZ + c.pawZ * reach - z) * w
					tilt -= 0.7 * w
					hang *= 1 - w
				end
			elseif leg.last then
				local w = if side > 0 then c.kickRight else c.kickLeft
				if w > 0 then
					x += (hipX + side * 0.5 * reach - x) * w
					y += (max(hipY - 0.28 * reach, leg.fy + 0.14 * reach) - y) * w + 0.8 * reach * w * (1 - w)
					z += (hipZ + 0.72 * reach - z) * w
					tilt += 0.6 * w
				end
			end
			if splay > 0 then
				x += side * reach * 0.12 * splay
			end
			if hang > 0 then
				x += (hipX + (x - hipX) * 0.8 - x) * hang
				y += (hipY - 0.55 * reach - y) * hang
				z += (hipZ + (z - hipZ) * 0.7 + 0.12 * reach - z) * hang
				tilt -= 0.6 * hang
			end
			if limp > 0 then
				local curl = 0.3 + 0.05 * sin(leg.phase * 9 + leg.row)
				x += (hipX + side * curl * 0.7 * reach - x) * limp
				y += (hipY - (0.44 - curl * 0.5) * reach - y) * limp
				z += (hipZ + (z - hipZ) * 0.3 - z) * limp
				tilt -= 0.9 * limp
			end
		end
		local fx, fy, fz =
			px + r00 * x + r01 * y + r02 * z,
			py + r10 * x + r11 * y + r12 * z,
			pz + r20 * x + r21 * y + r22 * z
		local hx, hy, hz = leg.hx, leg.hy, leg.hz
		hx, hy, hz =
			qx + q00 * hx + q01 * hy + q02 * hz,
			qy + q10 * hx + q11 * hy + q12 * hz,
			qz + q20 * hx + q21 * hy + q22 * hz
		-- hip to ankle, kept within what the two bones can span
		local dx, dy, dz = fx - hx, fy - hy, fz - hz
		local far = max(1e-4, sqrt(dx * dx + dy * dy + dz * dz))
		dx, dy, dz = dx / far, dy / far, dz / far
		local a, b = leg.upper, leg.lower
		local span = min(max(far, abs(a - b) * 1.02 + 1e-3), (a + b) * 0.999)
		if span ~= far then
			fx, fy, fz = hx + dx * span, hy + dy * span, hz + dz * span
		end
		-- the knee rises in the upright plane through both
		local dot = r01 * dx + r11 * dy + r21 * dz
		local nx, ny, nz = r01 - dx * dot, r11 - dy * dot, r21 - dz * dot
		local n = sqrt(nx * nx + ny * ny + nz * nz)
		if n < 1e-3 then -- leg straight down: bend outwards
			local s = leg.side
			dot = r00 * dx + r10 * dy + r20 * dz
			nx, ny, nz = s * (r00 - dx * dot), s * (r10 - dy * dot), s * (r20 - dz * dot)
			n = sqrt(nx * nx + ny * ny + nz * nz)
		end
		nx, ny, nz = nx / n, ny / n, nz / n
		local along = (a * a + span * span - b * b) / (2 * span)
		local rise = sqrt(max(0, a * a - along * along))
		local kx, ky, kz = dx * along + nx * rise, dy * along + ny * rise, dz * along + nz * rise -- from the hip
		-- both bones turn about the same axle, square to that plane
		local wx, wy, wz = dy * nz - dz * ny, dz * nx - dx * nz, dx * ny - dy * nx
		local ux, uy, uz = kx / a, ky / a, kz / a
		world[leg.femur] = newCF(
			hx + kx / 2,
			hy + ky / 2,
			hz + kz / 2,
			wx,
			ux,
			wy * uz - wz * uy,
			wy,
			uy,
			wz * ux - wx * uz,
			wz,
			uz,
			wx * uy - wy * ux
		)
		kx, ky, kz = hx + kx, hy + ky, hz + kz
		ux, uy, uz = (fx - kx) / b, (fy - ky) / b, (fz - kz) / b
		world[leg.tibia] = newCF(
			(kx + fx) / 2,
			(ky + fy) / 2,
			(kz + fz) / 2,
			wx,
			ux,
			wy * uz - wz * uy,
			wy,
			uy,
			wz * ux - wx * uz,
			wz,
			uz,
			wx * uy - wy * ux
		)
		if leg.foot > 0 then
			local c, s = cos(tilt), sin(tilt)
			world[leg.foot] = newCF(
				fx,
				fy,
				fz,
				r00,
				r01 * c + r02 * s,
				r02 * c - r01 * s,
				r10,
				r11 * c + r12 * s,
				r12 * c - r11 * s,
				r20,
				r21 * c + r22 * s,
				r22 * c - r21 * s
			)
		end
	end
end

-- Rest pose of the leg groups, for the builder.
function Pose.stand(rig: Rig): { CFrame }
	for g, j in rig.groups do
		world[g] = newCF(j.pivot)
	end
	Frame.clear(frame)
	placeLegs(rig, CFrame.identity, 0, 0, false, 0, 0, 0)
	return table.move(world, 1, #rig.groups, 1, {})
end

-- Moves whatever is carried from its place on the body to the ground in front, and then into it.
local function setDown(rig: Rig, root: CFrame, carry: number)
	for g, j in rig.groups do
		if j.kind == K.Load then
			local k = Curves.smooth(1 - carry)
			local sink = min(0, carry) * (rig.height + 0.5)
			local ground = root * newCF(0, sink, j.pivot.Z - 1.5 * rig.size)
			world[g] = world[g]:Lerp(ground, k) + newV(0, sin(k * math.pi) * 0.5 * rig.size, 0)
		end
	end
end

-- `base` shifts where results land in `out`, so many rigs can fill one array.
function Pose.apply(rig: Rig, root: CFrame, t: number, state: State, out: { CFrame }, base: number?)
	local moving, fly, attack = state.moving, state.fly, state.attack
	local gait = state.gait or t * 2.2 * moving
	local cycle = gait * TAU
	local groups = rig.groups
	local manner, nature, size = rig.manner, rig.nature, rig.size
	local still = 1 - moving
	local striking = attack > 0 and attack < 1
	local slow = t * nature.pace -- the clock of breathing and habits
	local limp, splay, alert = state.limp or 0, state.splay or 0, state.alert or 0
	local alive = 1 - max(limp, splay)

	-- what it is doing, gathered in one frame
	local c = frame
	Frame.clear(c)
	if striking then
		local act = if state.special then nature.special or nature.attack else nature.attack
		act(c, attack, size, rig.lunge, state.far or rig.lunge * 2, state.below or 0)
	end
	if rig.detail ~= 2 then
		-- habits make way for walking, fighting, watching and dying
		local calm = max(0, still - moving * 3) * (1 - alert) * alive
		if striking then
			calm *= 1 - Curves.smooth(attack * 5) + Curves.smooth(attack * 5 - 4)
		end
		if state.dig or state.greet then
			calm *= (1 - (state.dig or 0)) * (1 - (state.greet or 0))
		end
		if calm > 0 then
			Idles.play(c, nature.idles, slow, state.seed or 0, calm, size)
		end
	end
	if alert > 0 then
		Reactions.wary(c, alert * alive, t, size, rig.rear)
	end
	local hurt = state.hurt
	if hurt then
		Reactions.flinch(c, hurt, state.hurtPower or 1, state.hurtX or 0, state.hurtZ or 1, size)
	end
	if state.cheer then
		Reactions.cheer(c, state.cheer, t, size, fly)
	end
	if state.dig then
		Reactions.dig(c, state.dig, t, size)
	end
	local greet = state.greet or 0
	if greet > 0 then
		local towards = max(-1, min(1, state.greetYaw or 0))
		c.headYaw += towards * 0.75 * greet
		c.yaw += towards * 0.25 * greet
		c.headPitch += 0.08 * sin(t * 5) * greet
		c.feeler += (0.12 + 0.16 * sin(t * 11)) * greet
	end
	local crouch = state.crouch or 0
	if splay > 0 or crouch > 0 then
		c.y -= rig.belly * (0.96 * splay + 0.55 * crouch)
		c.splay += splay + 0.5 * crouch
		c.headPitch -= 0.35 * splay
		c.feeler -= 0.5 * splay
	end
	c.limp = limp
	c.beat -= limp
	if c.hop ~= 0 or c.leap ~= 0 then
		root *= newCF(0, c.hop, -c.leap)
	end

	-- the body's own swing, which the head cancels and the abdomen follows late
	local sway = sin(cycle)
	local turn, surge = state.turn or 0, state.surge or 0
	local pitch = if fly
		then -0.12 * moving - 0.16 * surge
		else (sin(cycle * 2 + 0.8) * 0.4 * manner.roll - manner.lean) * moving + 0.07 * surge
	local yaw = if fly then 0 else cos(cycle) * manner.roll * 0.8 * moving
	local roll = if fly
		then 0.5 * turn
		else sway * manner.roll * moving + sin(slow * 0.8) * 0.02 * still + 0.09 * turn
	for g, j in groups do
		local kind = j.kind
		local local_: CFrame
		if kind == K.Femur or kind == K.Tibia or kind == K.Foot then
			continue
		elseif kind == K.Jaw then
			local open = 0.1
				+ 0.07 * sin(t * 2.7) * alive
				+ 0.05 * max(0, sin(t * 0.7)) * sin(t * 11) * alive
				+ c.jaw
			local_ = Angles(0, -j.side * open * j.amp, 0)
		elseif kind == K.Antenna then
			-- the two sweep out of step, faster on the move, with a flick now and then
			local flick = sin(t * 1.7 + j.phase)
			flick *= flick
			flick *= flick
			local_ = Angles(
				sin(t * 2.3 + j.phase * 1.4) * 0.12 * alive
					+ sin(cycle + j.phase * 1.57) * 0.14 * moving
					+ flick * flick * sin(t * 25) * 0.09 * alive
					+ c.feeler,
				sin(t * 1.3 + j.phase) * 0.2 * alive - j.side * c.spread,
				0
			)
		elseif kind == K.Feeler then
			-- tapping tips
			local_ = Angles(
				sin(t * 4.1 + j.phase * 1.4) * 0.12 * alive
					+ sin(cycle * 2 + j.phase * 1.57) * 0.16 * moving
					+ c.feeler * 0.45,
				sin(t * 1.9 + j.phase * 2) * 0.16 * alive,
				0
			)
		elseif kind == K.Wing then
			local beat = if fly
				then sin(t * j.rate + j.phase) * j.amp * max(0, 1 + c.beat)
				else sin(t * 2) * 0.03 * alive
			local_ = Angles(0, 0, j.side * (beat + c.wing - 0.5 * limp))
		elseif kind == K.Body then
			local rise = if fly
				then sin(slow * 2.6) * 0.05 * rig.stride * alive
				else (abs(sway) - 0.5) * manner.bob * moving + sin(slow * 2.1) * 0.12 * manner.bob * alive
			local_ = Angles(pitch + c.pitch + c.coil, yaw + c.yaw, roll + c.roll)
				+ newV(
					(if fly then 0 else sin(slow * 0.8) * 0.4 * manner.bob * still * alive) + c.x,
					rise + c.y,
					c.z + 0.16 * size * surge
				)
		elseif kind == K.Root then
			world[1] = root
			continue
		elseif kind == K.Head then
			local_ = Angles(
				-pitch * 0.9 + c.headPitch,
				sin(slow * 0.9) * sin(slow * 0.37) * 0.2 * still * alive - yaw * 0.9 + 0.32 * turn + c.headYaw,
				-roll * 0.8 + c.headRoll
			)
		elseif kind == K.Abdomen then
			local_ = Angles(
				j.amp * c.tail
					+ c.tailPitch
					+ sin(slow * 2) * 0.03 * alive
					+ sin(cycle * 2 - 1.1) * 0.05 * moving
					+ 0.09 * surge,
				cos(cycle - 1.1) * -0.07 * moving - 0.26 * turn + c.tailYaw,
				sin(cycle - 1.1) * 0.05 * moving
			)
		elseif kind == K.Arm then
			local side = j.side
			local swing = if side > 0
				then c.armRight
				elseif side < 0 then c.armLeft
				else c.middle + (c.tip - c.middle) * min(1, j.phase)
			local_ = Angles(
				-j.amp * swing + sin(slow * 1.4 + j.phase) * 0.05 * alive,
				if j.parent == 2 then -side * c.armYaw else 0,
				0
			)
		elseif kind == K.Mallet then
			local own = abs(sin(t * j.rate + j.phase)) * j.amp * alive
			local_ =
				Angles(own + (c.mallet + (if j.side > 0 then c.armRight else c.armLeft) - own) * c.drum, 0, 0)
		elseif kind == K.Segment then
			-- links 2 to 4 lie down again, so only what is in front of them rears up
			local link = j.rate
			local lay = if link < 2 or link > 4 then 0 elseif link == 3 then 0.4 else 0.3
			local_ = Angles(
				if link == 0 then c.headPitch else -c.coil * lay,
				sin(cycle * 0.5 + t * 1.2 * alive + j.phase) * j.amp * (0.4 + 0.6 * moving)
					+ (if link == 0 then c.headYaw + 0.3 * turn else -0.06 * turn),
				0
			)
		elseif kind == K.Load then
			-- carried goods rock a beat behind the steps
			local_ = Angles(
				sin(cycle * 2 - 0.9) * 0.06 * j.amp * moving + sin(t * 1.6) * 0.02,
				0,
				sin(cycle - 0.7) * 0.13 * j.amp * moving + sin(t * 1.1) * 0.03
			) + newV(0, c.load, 0)
		elseif kind == K.Bolas then
			local round = t * 9
			local_ = Angles(c.cast + (sin(t * 1.9) * 0.12 + sin(cycle) * 0.2 * moving) * alive, 0, 0)
				* Angles(0, round, 0)
				* Angles(c.whirl, 0, 0)
				* Angles(0, -round, 0)
		elseif kind == K.Halo then
			local_ = Angles(c.middle * j.amp, 0, t * j.rate * alive + c.whirl)
		elseif kind == K.Orb then
			-- the ground it has covered, and what it is pushed on top of that
			local far = gait * rig.stride * (state.advance or 1) + c.orb
			local_ = Angles(-far / (j.amp * size), 0, 0) + newV(0, c.orbUp, -c.orb)
		else
			local_ = Angles(sin(t * 2.2 + j.phase) * j.amp, sin(t * 3.1 + j.phase) * j.amp, 0)
		end
		world[g] = world[j.parent] * (local_ + j.offset)
	end
	local carry = state.carry
	if carry and carry < 1 then
		setDown(rig, root, carry)
	end
	if #rig.legs > 0 then
		-- full steps as soon as it really moves, so feet do not slide at low speed
		placeLegs(
			rig,
			root,
			gait,
			min(1, moving * 2.5) * alive,
			fly,
			t,
			rig.stride * (state.advance or 1),
			state.spin or 0
		)
	end
	local first = base or 0
	local owner, centred = rig.owner, rig.centred
	for i, offset in rig.offsets do
		local at = world[owner[i]]
		out[first + i] = if centred[i] then at else at * offset
	end
end

return Pose
