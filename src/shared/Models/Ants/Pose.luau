--!strict
-- Turns joints into one world CFrame per part. Pure arithmetic: runs for hundreds of rigs a frame.
-- Tripod gait: a pair of legs shares one femur bar that yaws, so left and right are always in antiphase and
-- alternating bars (phase 0, pi, 0) keep three feet down.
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
export type Rig = {
	model: Model,
	parts: { BasePart },
	rest: { CFrame },
	joints: { [number]: Joint? }, -- by part index; nil = moves with the body
	height: number,
	groups: { Joint }, -- parents before children; [1] planted root, [2] body
	owner: { number }, -- part index -> group index
	offsets: { CFrame }, -- part CFrame relative to its group's pivot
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
		Femur = 3,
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
	},
	STRIKE_AT = 0.42, -- attack progress at which the blow lands
}
local K = Pose.Kind
local sin, cos, abs, max = math.sin, math.cos, math.abs, math.max
local Angles, newCF, newV = CFrame.Angles, CFrame.new, Vector3.new
local TAU = 2 * math.pi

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

-- `base` shifts where results land in `out`, so many rigs can fill one array.
function Pose.apply(rig: Rig, root: CFrame, t: number, state: State, out: { CFrame }, base: number?)
	local moving, fly = state.moving, state.fly
	local cycle = (state.gait or t * 2.2 * moving) * TAU
	local s = Pose.strike(state.attack)
	local groups = rig.groups
	local size = rig.stride
	for g, j in groups do
		local kind = j.kind
		local local_: CFrame
		if kind == K.Tibia then
			local side = j.side
			if fly then
				local_ = Angles(-0.75 + sin(t * 5 + j.phase) * 0.06, 0, -0.5 * side)
			else
				local swing = cycle + j.phase
				local lift = cos(swing) * side
				local_ = Angles(
					sin(swing) * side * j.amp * moving,
					0,
					if lift > 0 then side * lift * 0.55 * moving else 0
				)
			end
		elseif kind == K.Femur then
			local_ = Angles(0, if fly then 0 else sin(cycle + j.phase) * j.amp * moving, 0)
		elseif kind == K.Jaw then
			local open = if s < 0
				then 0.2 - s * 1.7
				elseif s > 0 then 0.2 * (1 - s) - 0.15 * s
				else 0.14 + 0.08 * sin(t * 2.7)
			local_ = Angles(0, -j.side * open * j.amp, 0)
		elseif kind == K.Antenna then
			local_ = Angles(
				sin(t * 2.3 + j.phase) * 0.14 + 0.1 * moving * sin(cycle),
				sin(t * 1.7 + j.phase) * 0.18,
				0
			)
		elseif kind == K.Wing then
			local beat = if fly then sin(t * j.rate + j.phase) * j.amp else sin(t * 2) * 0.03
			local_ = Angles(0, 0, j.side * beat)
		elseif kind == K.Body then
			local bob = if fly
				then sin(t * 2.6) * 0.05
				else abs(sin(cycle)) * 0.035 * moving + sin(t * 2.1) * 0.008
			local_ = Angles(
				rig.rear * s - (if fly then 0.12 * moving else 0),
				0,
				if fly then 0 else sin(cycle) * 0.035 * moving
			) + newV(0, bob * size, -s * rig.lunge * 0.6)
		elseif kind == K.Root then
			world[1] = root * newCF(0, 0, -max(s, 0) * rig.lunge * 0.4)
			continue
		elseif kind == K.Head then
			local_ = Angles(-0.3 * s, sin(t * 0.9) * 0.1 * (1 - moving), 0)
		elseif kind == K.Abdomen then
			local_ = Angles(
				j.amp * s + sin(t * 2) * 0.025 + sin(cycle * 2) * 0.03 * moving,
				sin(cycle) * 0.05 * moving,
				0
			)
		elseif kind == K.Arm then
			local_ = Angles(-j.amp * s + sin(t * 1.4 + j.phase) * 0.05, 0, 0)
		elseif kind == K.Mallet then
			local_ = Angles(abs(sin(t * j.rate + j.phase)) * j.amp, 0, 0)
		elseif kind == K.Segment then
			local_ = Angles(0, sin(cycle * 0.5 + t * 1.2 + j.phase) * j.amp * (0.4 + 0.6 * moving), 0)
		else
			local_ = Angles(sin(t * 2.2 + j.phase) * j.amp, sin(t * 3.1 + j.phase) * j.amp, 0)
		end
		world[g] = world[j.parent] * (local_ + j.offset)
	end
	local first = base or 0
	local owner = rig.owner
	for i, offset in rig.offsets do
		out[first + i] = world[owner[i]] * offset
	end
end

return Pose
