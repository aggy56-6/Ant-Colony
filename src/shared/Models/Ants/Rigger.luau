--!strict
-- Small layer over Kit that records which joint each part hangs on. Species are written in unscaled model space.
local Kit = require(script.Parent.Parent.Kit)
local Nature = require(script.Parent.Nature)
local Pose = require(script.Parent.Pose)
local K = Pose.Kind

-- What a part does in the far version (at most 5 parts): dropped (nil), kept, kept in the colony's
-- colour, or present only there. "fine" parts are in the full version alone; the middle one drops them as well.
export type Far = "keep" | "colony" | "only" | "fine"
export type Detail = "full" | "middle" | "far"
export type JointOptions = { side: number?, phase: number?, amp: number?, rate: number? }
-- One jointed leg, given for the right side at rest; the left one mirrors it.
export type LegSpec = {
	hip: Vector3,
	knee: Vector3,
	foot: Vector3, -- on the ground (y is ignored)
	thick: number,
	color: Color3,
	shin: Color3?,
	toe: Color3?,
	pointed: boolean?, -- ends in the bare shin, for creatures with a great many legs
	parent: number?, -- joint the hip sits on; the body by default
	phase: number?, -- of the right leg, in cycles; the left one is half a cycle off
}
export type Legs = {
	at: { number }, -- z of each hip, front to back
	foot: { number }, -- z of each foot
	hip: number, -- height of the hips
	spread: number, -- half width at the hips
	knee: number, -- half width at the knees
	kneeY: number,
	reach: number, -- half width at the feet; the middle pair stands a little wider
	thick: number,
	color: Color3,
	shin: Color3?,
	toe: Color3?,
}
export type Rigger = {
	colony: Color3,
	model: Model,
	joint: (kind: number, pivot: Vector3, parent: number?, options: JointOptions?) -> number,
	egg: (
		joint: number,
		pos: Vector3,
		size: Vector3,
		color: Color3,
		far: Far?,
		look: Kit.Look?,
		tilt: CFrame?
	) -> (),
	block: (
		joint: number,
		pos: Vector3,
		size: Vector3,
		color: Color3,
		far: Far?,
		look: Kit.Look?,
		tilt: CFrame?
	) -> (),
	-- tall at the back (+Z), sloping down to the front
	wedge: (
		joint: number,
		pos: Vector3,
		size: Vector3,
		color: Color3,
		far: Far?,
		look: Kit.Look?,
		tilt: CFrame?
	) -> (),
	disc: (
		joint: number,
		cf: CFrame,
		height: number,
		diameter: number,
		color: Color3,
		far: Far?,
		look: Kit.Look?
	) -> (),
	limb: (
		joint: number,
		a: Vector3,
		b: Vector3,
		thick: number,
		color: Color3,
		far: Far?,
		look: Kit.Look?
	) -> (),
	eyes: (joint: number, headAt: Vector3, head: Vector3, size: number, height: number?) -> (),
	antenna: (joint: number, root: Vector3, elbow: Vector3, tip: Vector3, thick: number, color: Color3) -> (),
	leg: (LegSpec) -> (),
	dangle: (hips: { Vector3 }, drop: number, thick: number, color: Color3) -> (),
	legs: (Legs) -> (),
	finish: (stride: number, lunge: number, rear: number?, manner: Manner?) -> Pose.Rig,
}

-- Unscaled; anything left out is worked out from the size of the legs.
export type Manner = { bob: number?, roll: number?, lift: number?, lean: number? }

local ROOT, BODY = 1, 2
-- GRAIN: the fine surface of the big shell blocks, like a carved wooden toy.
local Rigger = {
	ROOT = ROOT,
	BODY = BODY,
	GRAIN = Enum.Material.Wood,
	INK = Kit.rgb(24, 20, 26),
	EYE = Kit.rgb(255, 252, 244),
}

function Rigger.new(name: string, colony: Color3, scale: number, detail: Detail, bodyHeight: number): Rigger
	local far, middle = detail == "far", detail == "middle"
	local model = Kit.model(name)
	local joints: { Pose.Joint } = {}
	local parts: { BasePart } = {}
	local rest: { CFrame } = {}
	local owner: { number } = {}
	local planned: { { spec: LegSpec, side: number } } = {}

	local self = { colony = colony, model = model } :: Rigger

	function self.joint(kind, pivot, parent, options)
		-- the far version only moves as a whole, plus its wings
		if far and kind ~= K.Wing and #joints >= BODY then
			return BODY
		end
		local o: JointOptions = options or {}
		local from = if far and #joints >= BODY then BODY else parent or BODY
		if #joints == 0 then
			from = ROOT
		end
		local p = pivot * scale
		table.insert(joints, {
			kind = kind,
			parent = from,
			pivot = p,
			offset = if #joints == 0 then p else p - joints[from].pivot,
			side = o.side or 0,
			phase = o.phase or 0,
			amp = o.amp or 1,
			rate = o.rate or 1,
		})
		return #joints
	end
	self.joint(K.Root, Vector3.zero)
	self.joint(K.Body, Vector3.new(0, bodyHeight, 0), ROOT)

	local function add(joint: number, part: BasePart)
		table.insert(parts, part)
		table.insert(rest, part.CFrame)
		table.insert(owner, joint)
	end
	local function look(color: Color3, mode: Far?, extra: Kit.Look?): Kit.Look
		local l: Kit.Look = if extra then table.clone(extra) else {}
		l.color = if far and mode == "colony" then colony else color
		if l.shadow == nil or far then
			l.shadow = false
		end
		return l
	end
	-- true when this part has no place in the version being built
	local function skip(mode: Far?): boolean
		if far then
			return mode == nil or mode == "fine"
		end
		return mode == "only" or (middle and mode == "fine")
	end

	function self.egg(joint, pos, size, color, mode, extra, tilt)
		if not skip(mode) then
			local cf = CFrame.new(pos * scale) * (tilt or CFrame.identity)
			add(joint, Kit.egg(model, cf, size * scale, look(color, mode, extra)))
		end
	end
	function self.block(joint, pos, size, color, mode, extra, tilt)
		if not skip(mode) then
			local cf = CFrame.new(pos * scale) * (tilt or CFrame.identity)
			add(joint, Kit.block(model, cf, size * scale, look(color, mode, extra)))
		end
	end
	function self.wedge(joint, pos, size, color, mode, extra, tilt)
		if not skip(mode) then
			local cf = CFrame.new(pos * scale) * (tilt or CFrame.identity)
			add(joint, Kit.wedge(model, cf, size * scale, look(color, mode, extra)))
		end
	end
	function self.disc(joint, cf, height, diameter, color, mode, extra)
		if not skip(mode) then
			local at = cf.Rotation + cf.Position * scale
			add(joint, Kit.cylinder(model, at, height * scale, diameter * scale, look(color, mode, extra)))
		end
	end
	-- Square bar between two points.
	function self.limb(joint, a, b, thick, color, mode, extra)
		if not skip(mode) then
			local up = (b - a).Unit
			local side = if math.abs(up.Y) > 0.99 then Vector3.xAxis else up:Cross(Vector3.yAxis).Unit
			local cf = CFrame.fromMatrix((a + b) / 2 * scale, side, up)
			local size = Vector3.new(thick, (b - a).Magnitude, thick) * scale
			add(joint, Kit.block(model, cf, size, look(color, mode, extra)))
		end
	end

	-- Dark square eyes let into the front corners of a block head, each with a glint that keeps them friendly.
	function self.eyes(joint, headAt, head, size, height)
		for side = -1, 1, 2 do
			local at = headAt
				+ Vector3.new(
					side * (head.X / 2 - size * 0.4),
					height or head.Y * 0.1,
					-head.Z / 2 + size * 0.4
				)
			self.block(joint, at, Vector3.new(size, size * 1.12, size), Rigger.INK)
			self.block(
				joint,
				at + Vector3.new(side * 0.1, 0.24, -0.36) * size,
				Vector3.new(0.46, 0.46, 0.36) * size,
				Rigger.EYE,
				"fine"
			)
		end
	end

	-- Scape and bent outer half, mirrored to both sides.
	function self.antenna(joint, root, elbow, tip, thick, color)
		for side = -1, 1, 2 do
			local mirror = Vector3.new(side, 1, 1)
			local r, e, p = root * mirror, elbow * mirror, tip * mirror
			local a = self.joint(K.Antenna, r, joint, { side = side, phase = side })
			self.limb(a, r, e + (e - r).Unit * thick * 0.3, thick, color)
			local b = self.joint(K.Feeler, e, a, { side = side, phase = side })
			self.limb(b, e, p, thick * 0.82, color)
		end
	end

	function self.leg(spec)
		if not far then
			for side = -1, 1, 2 do
				table.insert(planned, { spec = spec, side = side })
			end
		end
	end

	-- Folded legs of a flier that never lands: thigh and shin, trailing a little in the wind.
	function self.dangle(hips, drop, thick, color)
		for i, h in hips do
			local j = self.joint(K.Sway, Vector3.new(0, h.Y, h.Z), BODY, { amp = 0.06, phase = i })
			for side = -1, 1, 2 do
				local hip = Vector3.new(side * h.X, h.Y, h.Z)
				local knee = hip + Vector3.new(side * 0.42, -drop * 0.3, -0.16)
				self.limb(j, hip, knee, thick, color, "fine")
				self.limb(
					j,
					knee,
					knee + Vector3.new(-side * 0.08, -drop * 0.7, 0.34 + i * 0.1),
					thick * 0.78,
					Kit.shade(color, -0.2)
				)
			end
		end
	end

	function self.legs(l: Legs)
		for i, z in l.at do
			local wide = if i > 1 and i < #l.at then 0.28 else 0
			self.leg({
				hip = Vector3.new(l.spread, l.hip, z),
				knee = Vector3.new(l.knee, l.kneeY, z + (l.foot[i] - z) * 0.45),
				foot = Vector3.new(l.reach + wide, 0, l.foot[i]),
				thick = l.thick,
				color = l.color,
				shin = l.shin,
				toe = l.toe,
				phase = if i % 2 == 1 then 0 else 0.5,
			})
		end
	end

	-- Bones long enough for the longest step, then their parts. Feet are flat blocks that never leave the level.
	local function growLegs(stride: number): { Pose.Leg }
		local legs: { Pose.Leg } = {}
		local sweep = stride * Pose.DUTY / 2
		for n, plan in planned do
			local l, side = plan.spec, plan.side
			local parent = l.parent or BODY
			local toe = Vector3.new(l.thick * 1.45, l.thick * (if l.pointed then 0.3 else 0.8), l.thick * 1.9)
			local ankle = Vector3.new(l.foot.X, toe.Y / 2, l.foot.Z)
			local upper, lower = (l.knee - l.hip).Magnitude, (ankle - l.knee).Magnitude
			local reach = ankle - l.hip
			local longest = (Vector3.new(reach.X, reach.Y, math.abs(reach.Z) + sweep)).Magnitude
				* (if parent == BODY then 1.06 else 1.25)
			local stretch = math.max(1, longest / (upper + lower))
			upper *= stretch * scale
			lower *= stretch * scale
			local pivot = joints[parent].pivot / scale
			local groups: { number } = {}
			for _, kind in { K.Femur, K.Tibia, K.Foot } do
				table.insert(groups, self.joint(kind, l.hip, parent, { side = side }))
			end
			local thick = l.thick * scale
			local shin = l.shin or l.color
			local function bone(group: number, size: Vector3, color: Color3, mode: Far?)
				if not skip(mode) then
					add(group, Kit.block(model, CFrame.identity, size, look(color, mode, nil)))
				end
			end
			bone(groups[1], Vector3.new(thick, upper + thick * 0.7, thick * 1.15), l.color)
			bone(groups[2], Vector3.new(thick * 0.8, lower, thick * 0.8), shin)
			if not l.pointed then
				bone(groups[3], toe * scale, l.toe or Kit.shade(shin, -0.2), "fine")
			end
			local phase = (l.phase or 0) + (if side < 0 then 0.5 else 0)
			table.insert(legs, {
				parent = parent,
				hx = side * l.hip.X * scale - pivot.X * scale,
				hy = (l.hip.Y - pivot.Y) * scale,
				hz = (l.hip.Z - pivot.Z) * scale,
				fx = side * ankle.X * scale,
				fy = ankle.Y * scale,
				fz = ankle.Z * scale,
				upper = upper,
				lower = lower,
				phase = phase % 1,
				side = side,
				femur = groups[1],
				tibia = groups[2],
				foot = if middle or l.pointed then 0 else groups[3],
				row = (n + 1) // 2,
				last = n > #planned - 2,
				second = (phase + 0.25) % 1 >= 0.5,
			})
		end
		return legs
	end

	function self.finish(stride, lunge, rear, manner)
		if far and #parts <= 3 then -- room for two crossed bars that still read as legs
			for side = -1, 1, 2 do
				self.limb(
					BODY,
					Vector3.new(-1.6, 0.5, side * 1.05),
					Vector3.new(1.6, 0.5, -side * 1.05),
					0.28,
					Kit.shade(parts[1].Color, -0.25),
					"only"
				)
			end
		end
		local m: Manner = manner or {}
		local bodyParts = #parts
		local legs = growLegs(stride)
		local rig: Pose.Rig = {
			model = model,
			parts = parts,
			rest = rest,
			joints = {},
			height = 0,
			groups = joints,
			owner = owner,
			offsets = {},
			centred = {},
			legs = legs,
			manner = {
				bob = (m.bob or 0.16) * scale,
				roll = m.roll or 0.06,
				lift = (m.lift or 0.5) * scale,
				lean = m.lean or 0,
			},
			stride = stride * scale,
			lunge = lunge * scale,
			rear = rear or 0,
			size = scale,
			belly = 0,
			wide = 0,
			detail = if far then 2 elseif middle then 3 else 1,
			nature = Nature[name] or error("no nature for " .. name),
		}
		local stand = Pose.stand(rig)
		local lowest = math.huge
		for i, part in parts do
			local joint = joints[owner[i]]
			if i > bodyParts then
				part.CFrame = stand[owner[i]]
				rest[i] = part.CFrame
				rig.offsets[i] = CFrame.identity
				rig.centred[i] = true
			else
				rig.offsets[i] = rest[i] - joint.pivot
				rig.centred[i] = false
			end
			if owner[i] ~= BODY then
				rig.joints[i] = joint
			end
			local cf, s = part.CFrame, part.Size
			local reach = math.abs(cf.RightVector.Y) * s.X
				+ math.abs(cf.UpVector.Y) * s.Y
				+ math.abs(cf.LookVector.Y) * s.Z
			rig.height = math.max(rig.height, cf.Position.Y + reach / 2)
			if owner[i] == BODY then
				lowest = math.min(lowest, cf.Position.Y - reach / 2)
				rig.wide = math.max(rig.wide, math.abs(cf.Position.X) + part.Size.X / 2)
			end
		end
		rig.belly = if lowest < math.huge then math.max(0, lowest) else 0
		return rig
	end
	return self
end

return Rigger
