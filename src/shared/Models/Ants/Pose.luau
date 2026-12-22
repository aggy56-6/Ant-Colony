--!strict
-- Turns joints into one world CFrame per part. Pure arithmetic: runs for hundreds of rigs a frame, so the legs work on
-- plain numbers and make nothing but the finished CFrames.
-- Walk: every leg is solved from its foot. A foot stands still on the ground while the body passes over it, then lifts,
-- reaches forward and plants. Neighbouring legs are half a cycle apart, so three feet of six always hold (tripod gait).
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
	groom: boolean, -- the leg that wipes the antennae now and then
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
	rear: number, -- radians the body tips nose-up at the strike
}
export type State = {
	moving: number,
	attack: number,
	fly: boolean,
	gait: number?, -- walked distance in cycles; without it legs run on time alone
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
	},
	STRIKE_AT = 0.42, -- attack progress at which the blow lands
	DUTY = 0.54, -- share of a cycle each foot spends on the ground
}
local K = Pose.Kind
local sin, cos, abs, max, min, sqrt = math.sin, math.cos, math.abs, math.max, math.min, math.sqrt
local Angles, newCF, newV = CFrame.Angles, CFrame.new, Vector3.new
local TAU = 2 * math.pi
local DUTY = Pose.DUTY

-- -0.4 at full wind-up, 1 when the blow lands, back to 0.
function Pose.strike(progress: number): number
	if progress <= 0 or progress >= 1 then
		return 0
	elseif progress < 0.28 then
		return -0.4 * sin(progress / 0.28 * math.pi / 2)
	elseif progress < Pose.STRIKE_AT then
		return -0.4 + 1.4 * (progress - 0.28) / (Pose.STRIKE_AT - 0.28)
	end
	return ((1 - progress) / (1 - Pose.STRIKE_AT)) ^ 2
end

local world: { CFrame } = {}

-- Every few seconds of standing about, a front foot comes up to clean an antenna: 0 not at all .. 1 fully raised.
local function grooming(t: number): number
	local p = (t * 0.11 + 0.5) % 1
	return if p < 0.2 then min(1, 1.6 * sin(p / 0.2 * math.pi)) else 0
end

-- Fills world[femur | tibia | foot] for each leg. `walk` 0..1 blends from standing to walking.
local function placeLegs(
	rig: Rig,
	root: CFrame,
	gait: number,
	walk: number,
	fly: boolean,
	t: number,
	groom: number
)
	local frame = if fly then world[2] else root
	local px, py, pz, r00, r01, r02, r10, r11, r12, r20, r21, r22 = frame:GetComponents()
	local from = 0
	local qx, qy, qz, q00, q01, q02, q10, q11, q12, q20, q21, q22 = 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1
	local sweep = DUTY * rig.stride * walk
	local lift = rig.manner.lift
	local settle = walk * (1 - walk) * 2 * lift -- feet are picked up while they find their standing place
	local pivotY = rig.groups[2].pivot.Y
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
		else
			if walk > 0 then
				local p = (gait + leg.phase) % 1
				if p < DUTY then
					z += (p / DUTY - 0.5) * sweep
				else
					local q = (p - DUTY) / (1 - DUTY)
					local up = sin(q * math.pi)
					z += (0.5 - q * q * (3 - 2 * q)) * sweep
					y += up * lift * walk
					x += leg.side * up * lift * 0.25 * walk
					tilt = -sin(q * TAU) * 0.5 * walk
				end
				y += settle
			end
			if groom > 0 and leg.groom then
				x += (leg.side * leg.upper * 0.42 - x) * groom
				y += (leg.fy + leg.lower * 0.72 + sin(t * 9) * leg.upper * 0.14 - y) * groom
				z += (leg.fz * 1.15 - z) * groom
				tilt -= 0.7 * groom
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
	placeLegs(rig, CFrame.identity, 0, 0, false, 0, 0)
	return table.move(world, 1, #rig.groups, 1, {})
end

-- `base` shifts where results land in `out`, so many rigs can fill one array.
function Pose.apply(rig: Rig, root: CFrame, t: number, state: State, out: { CFrame }, base: number?)
	local moving, fly = state.moving, state.fly
	local gait = state.gait or t * 2.2 * moving
	local cycle = gait * TAU
	local s = Pose.strike(state.attack)
	local groups = rig.groups
	local manner = rig.manner
	local still = 1 - moving
	local groom = if fly or moving > 0.05 or s ~= 0 then 0 else grooming(t) * (1 - moving * 20)
	-- the body's own swing, which the head cancels and the abdomen follows late
	local sway = sin(cycle)
	local pitch = if fly
		then -0.12 * moving
		else (sin(cycle * 2 + 0.8) * 0.4 * manner.roll - manner.lean) * moving
	local yaw = if fly then 0 else cos(cycle) * manner.roll * 0.8 * moving
	local roll = if fly then 0 else sway * manner.roll * moving + sin(t * 0.8) * 0.02 * still
	for g, j in groups do
		local kind = j.kind
		local local_: CFrame
		if kind == K.Femur or kind == K.Tibia or kind == K.Foot then
			continue
		elseif kind == K.Jaw then
			local open = if s < 0
				then 0.2 - s * 1.7
				elseif s > 0 then 0.2 * (1 - s) - 0.15 * s
				else 0.1 + 0.07 * sin(t * 2.7) + 0.05 * max(0, sin(t * 0.7)) * sin(t * 11)
			local_ = Angles(0, -j.side * open * j.amp, 0)
		elseif kind == K.Antenna then
			-- the two sweep out of step, faster on the move
			local_ = Angles(
				sin(t * 2.3 + j.phase * 1.4) * 0.12 + sin(cycle + j.phase * 1.57) * 0.14 * moving - 0.35 * s,
				sin(t * 1.3 + j.phase) * 0.2 - j.side * groom * 0.15,
				0
			)
		elseif kind == K.Feeler then
			-- tapping tips
			local_ = Angles(
				sin(t * 4.1 + j.phase * 1.4) * 0.12
					+ sin(cycle * 2 + j.phase * 1.57) * 0.16 * moving
					- groom * 0.3 * (1 + j.side),
				sin(t * 1.9 + j.phase * 2) * 0.16,
				0
			)
		elseif kind == K.Wing then
			local beat = if fly then sin(t * j.rate + j.phase) * j.amp else sin(t * 2) * 0.03
			local_ = Angles(0, 0, j.side * beat)
		elseif kind == K.Body then
			local rise = if fly
				then sin(t * 2.6) * 0.05 * rig.stride
				else (abs(sway) - 0.5) * manner.bob * moving + sin(t * 2.1) * 0.12 * manner.bob
			local_ = Angles(rig.rear * s + pitch, yaw, roll)
				+ newV(
					if fly then 0 else sin(t * 0.8) * 0.4 * manner.bob * still,
					rise - (if fly then 0 else abs(s) * manner.bob * 0.8),
					-s * rig.lunge
				)
		elseif kind == K.Root then
			world[1] = root
			continue
		elseif kind == K.Head then
			local_ = Angles(
				-0.3 * s - pitch * 0.9 - groom * 0.22,
				sin(t * 0.9) * sin(t * 0.37) * 0.3 * still * (1 - groom) - yaw * 0.9,
				-roll * 0.8 + groom * 0.16
			)
		elseif kind == K.Abdomen then
			local_ = Angles(
				j.amp * s + sin(t * 2) * 0.025 + sin(cycle * 2 - 1.1) * 0.05 * moving,
				cos(cycle - 1.1) * -0.07 * moving,
				sin(cycle - 1.1) * 0.05 * moving
			)
		elseif kind == K.Arm then
			local_ = Angles(-j.amp * s + sin(t * 1.4 + j.phase) * 0.05, 0, 0)
		elseif kind == K.Mallet then
			local_ = Angles(abs(sin(t * j.rate + j.phase)) * j.amp, 0, 0)
		elseif kind == K.Segment then
			local_ = Angles(0, sin(cycle * 0.5 + t * 1.2 + j.phase) * j.amp * (0.4 + 0.6 * moving), 0)
		elseif kind == K.Load then
			-- carried goods rock a beat behind the steps
			local_ = Angles(
				sin(cycle * 2 - 0.9) * 0.06 * j.amp * moving + sin(t * 1.6) * 0.02,
				0,
				sin(cycle - 0.7) * 0.13 * j.amp * moving + sin(t * 1.1) * 0.03
			)
		else
			local_ = Angles(sin(t * 2.2 + j.phase) * j.amp, sin(t * 3.1 + j.phase) * j.amp, 0)
		end
		world[g] = world[j.parent] * (local_ + j.offset)
	end
	if #rig.legs > 0 then
		-- full steps as soon as it really moves, so feet do not slide at low speed
		placeLegs(rig, root, gait, min(1, moving * 2.5), fly, t, groom)
	end
	local first = base or 0
	local owner, centred = rig.owner, rig.centred
	for i, offset in rig.offsets do
		local at = world[owner[i]]
		out[first + i] = if centred[i] then at else at * offset
	end
end

return Pose
