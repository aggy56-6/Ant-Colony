--!strict
-- Small layer over Kit that records which joint each part hangs on. Species are written in unscaled model space.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Pose)
local K = Pose.Kind

-- What a part does in the far version (at most 5 parts): dropped (nil), kept, kept in the colony's
-- colour, or present only there.
export type Far = "keep" | "colony" | "only"
export type JointOptions = { side: number?, phase: number?, amp: number?, rate: number? }
export type Legs = {
	at: { number }, -- z of each hip, front to back
	foot: { number }, -- z of each foot
	hip: number, -- height of the femur bar
	knee: number, -- half width at the knees
	reach: number, -- half width at the feet
	thick: number,
	color: Color3,
	kneeY: number?,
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
	taper: (
		joint: number,
		a: Vector3,
		b: Vector3,
		thick: number,
		color: Color3,
		far: Far?,
		look: Kit.Look?
	) -> (),
	eyes: (joint: number, right: Vector3, size: number) -> (),
	legs: (Legs) -> (),
	finish: (stride: number, lunge: number, rear: number?) -> Pose.Rig,
}

local ROOT, BODY = 1, 2
local Rigger = { ROOT = ROOT, BODY = BODY, INK = Kit.rgb(24, 20, 26), EYE = Kit.rgb(250, 247, 238) }

function Rigger.new(name: string, colony: Color3, scale: number, far: boolean, bodyHeight: number): Rigger
	local model = Kit.model(name)
	local joints: { Pose.Joint } = {}
	local parts: { BasePart } = {}
	local rest: { CFrame } = {}
	local owner: { number } = {}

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
			return mode == nil
		end
		return mode == "only"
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
	function self.disc(joint, cf, height, diameter, color, mode, extra)
		if not skip(mode) then
			local at = cf.Rotation + cf.Position * scale
			add(joint, Kit.cylinder(model, at, height * scale, diameter * scale, look(color, mode, extra)))
		end
	end
	function self.limb(joint, a, b, thick, color, mode, extra)
		if not skip(mode) then
			add(joint, Kit.limb(model, a * scale, b * scale, thick * scale, look(color, mode, extra)))
		end
	end

	-- As heavy as a limb of that thickness, but ending in a point: shins, antennae, claws, thorns.
	function self.taper(joint, a, b, thick, color, mode, extra)
		if not skip(mode) then
			local up = (b - a).Unit
			a -= (b - a) * 0.08 -- the pointed root end disappears into whatever it grows from
			local side = if math.abs(up.Y) > 0.99 then Vector3.xAxis else up:Cross(Vector3.yAxis).Unit
			local cf = CFrame.fromMatrix((a + b) / 2 * scale, side, up)
			local size = Vector3.new(thick * 1.35, (b - a).Magnitude, thick * 1.35) * scale
			add(joint, Kit.egg(model, cf, size, look(color, mode, extra)))
		end
	end

	-- White ball and dark pupil per side, looking ahead and slightly out.
	function self.eyes(joint, right, size)
		for side = -1, 1, 2 do
			local at = Vector3.new(side * right.X, right.Y, right.Z)
			self.egg(joint, at, Vector3.new(0.9, 1.08, 1) * size, Rigger.EYE)
			self.egg(
				joint,
				at + Vector3.new(side * 0.13, 0.03, -0.26) * size,
				Vector3.new(0.66, 0.76, 0.6) * size,
				Rigger.INK
			)
		end
	end

	-- One femur bar per pair (it runs through the body) and a shin per foot: 9 parts for six jointed legs.
	function self.legs(l: Legs)
		if far then
			return
		end
		local sock = Kit.shade(l.color, -0.25)
		for i, z in l.at do
			local phase = if i % 2 == 1 then 0 else math.pi
			local hip = Vector3.new(0, l.hip, z)
			local bar = self.joint(K.Femur, hip, ROOT, { phase = phase, amp = 0.32 })
			self.limb(bar, hip - Vector3.xAxis * l.knee, hip + Vector3.xAxis * l.knee, l.thick, l.color)
			for side = -1, 1, 2 do
				local knee = Vector3.new(side * l.knee, l.hip, z)
				local shin = self.joint(K.Tibia, knee, bar, { side = side, phase = phase, amp = 0.22 })
				-- start a little above the knee so the joint reads as a pointed elbow
				local foot = Vector3.new(side * l.reach, l.thick * 0.3, l.foot[i])
				local top = knee + (knee - foot).Unit * l.thick * 0.5
				self.taper(shin, top, foot, l.thick * 0.94, sock)
			end
		end
	end

	function self.finish(stride, lunge, rear)
		if far and #parts <= 3 then -- room for two crossed bars that still read as legs
			for side = -1, 1, 2 do
				self.limb(
					BODY,
					Vector3.new(-1.5, 0.55, side * 0.95),
					Vector3.new(1.5, 0.55, -side * 0.95),
					0.3,
					Kit.shade(parts[1].Color, -0.4),
					"only"
				)
			end
		end
		local offsets: { CFrame } = {}
		local byPart: { [number]: Pose.Joint? } = {}
		local height = 0
		for i, part in parts do
			local joint = joints[owner[i]]
			offsets[i] = rest[i] - joint.pivot
			if owner[i] ~= BODY then
				byPart[i] = joint
			end
			local cf, s = part.CFrame, part.Size
			local reach = math.abs(cf.RightVector.Y) * s.X
				+ math.abs(cf.UpVector.Y) * s.Y
				+ math.abs(cf.LookVector.Y) * s.Z
			height = math.max(height, cf.Position.Y + reach / 2)
		end
		return {
			model = model,
			parts = parts,
			rest = rest,
			joints = byPart,
			height = height,
			groups = joints,
			owner = owner,
			offsets = offsets,
			stride = stride * scale,
			lunge = lunge * scale,
			rear = rear or 0,
		}
	end
	return self
end

return Rigger
