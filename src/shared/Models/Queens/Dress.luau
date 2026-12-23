--!strict
-- Pieces of a queen's wardrobe that more than one of them wears, each in its own cut: wings, capes, collars, crowns.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Parent.Ants.Pose)
local Rigger = require(script.Parent.Parent.Ants.Rigger)
local Body = require(script.Parent.Body)
local K, BODY = Pose.Kind, Rigger.BODY
local V, C, turn = Vector3.new, CFrame.new, CFrame.Angles
type R = Rigger.Rigger
type Queen = Body.Queen

-- What the rig cannot do by itself: whole pieces that circle, spin, hover or fly off. See Queens.pose.
export type Drift = {
	joint: number, -- everything on it moves
	kind: "orbit" | "wheel" | "bob" | "toss" | "part",
	at: Vector3, -- the point it moves about, at rest
	rate: number, -- turns a second
	phase: number, -- turns
	reach: Vector3, -- how far, in studs of the model
}

local Dress = {}

-- A joint whose pieces only move by `drift`; anything on it is meant to hang in the air.
function Dress.afloat(
	r: R,
	drifts: { Drift },
	kind: "orbit" | "wheel" | "bob" | "toss" | "part",
	at: Vector3,
	rate: number,
	phase: number,
	reach: Vector3,
	on: number?
): number
	local joint = r.joint(K.Sway, at, on or BODY, { amp = 0 })
	table.insert(drifts, { joint = joint, kind = kind, at = at, rate = rate, phase = phase, reach = reach })
	return joint
end

export type Wing = {
	root: Vector3, -- right side; mirrored
	span: number,
	chord: number,
	sweep: number, -- radians back
	rise: number, -- radians up
	color: Color3,
	tip: Color3?,
	spar: Color3?, -- stiff upper edge
	clear: number?,
	face: number?, -- radians the flat side is turned to the front
	material: Enum.Material?,
	phase: number?,
}
-- A pair of wings held open: a broad blade, a narrower end and the edge they hang from.
function Dress.wings(r: R, w: Wing)
	local look: Kit.Look = { transparency = w.clear or 0, material = w.material }
	for side = -1, 1, 2 do
		local root = w.root * V(side, 1, 1)
		local j = r.joint(K.Wing, root, BODY, { side = side, amp = 0.35, rate = 26, phase = w.phase })
		local at = turn(0, -side * w.sweep, 0) * turn(0, 0, side * w.rise) * turn(w.face or 1.1, 0, 0)
		r.block(
			j,
			root + at * V(side * w.span * 0.34, 0, 0),
			V(w.span * 0.68, 0.08, w.chord),
			w.color,
			nil,
			look,
			at
		)
		r.block(
			j,
			root + at * V(side * w.span * 0.83, 0, -w.chord * 0.14),
			V(w.span * 0.34, 0.11, w.chord * 0.64),
			w.tip or Kit.shade(w.color, 0.3),
			nil,
			look,
			at
		)
		if w.spar then
			r.block(
				j,
				root + at * V(side * w.span * 0.5, 0, -w.chord * 0.52),
				V(w.span, 0.16, 0.14),
				w.spar,
				nil,
				nil,
				at
			)
		end
	end
end

-- Cloth from the shoulders down to the saddle, in two hinged lengths.
function Dress.cape(r: R, color: Color3, width: number, lining: Color3?, look: Kit.Look?): number
	local cloth: Kit.Look = look or { material = Enum.Material.Fabric }
	cloth = table.clone(cloth)
	cloth.shadow = true
	local upper = r.joint(K.Sway, V(0, 3.02, 0.42), BODY, { amp = 0.03 })
	r.block(upper, V(0, 2.84, 0.86), V(width, 1.06, 0.14), color, nil, cloth, turn(-1.18, 0, 0))
	local lower = r.joint(K.Sway, V(0, 2.66, 1.28), upper, { amp = 0.05, phase = 0.8 })
	r.block(lower, V(0, 2.92, 2.04), V(width * 1.2, 0.15, 1.6), color, nil, cloth, turn(-0.32, 0, 0))
	r.block(
		lower,
		V(0, 3.18, 2.84),
		V(width * 1.32, 0.3, 0.24),
		lining or Kit.shade(color, 0.4),
		nil,
		nil,
		turn(-0.32, 0, 0)
	)
	return lower
end

-- `count` pieces standing on a circle; fn gets the frame at the rim, facing outwards, and the number.
function Dress.ring(at: Vector3, count: number, wide: number, deep: number, fn: (CFrame, number) -> ())
	for i = 1, count do
		local a = (i - 1) / count * 2 * math.pi
		-- stretched, so that it can follow the square of a head
		fn(C(at + V(math.sin(a) * wide, 0, -math.cos(a) * deep)) * turn(0, -a, 0), i)
	end
end

-- A band round the brow with points of the given heights, the first in front.
function Dress.circlet(
	r: R,
	q: Queen,
	metal: Color3,
	heights: { number },
	gem: Color3?,
	look: Kit.Look?,
	thick: number?
)
	local shine: Kit.Look = look or { reflectance = 0.15 }
	local w, d = q.headSize.X * 0.74, q.headSize.Z * 0.74
	r.block(q.crown, q.top + V(0, 0.12, 0), V(w, 0.3, d), metal, nil, shine)
	Dress.ring(q.top, #heights, w * 0.44, d * 0.44, function(cf, i)
		local h = heights[i]
		r.block(
			q.crown,
			cf.Position + V(0, 0.2 + h / 2, 0),
			V(thick or 0.2, h, thick or 0.2),
			metal,
			nil,
			shine,
			cf.Rotation
		)
	end)
	if gem then
		r.block(
			q.crown,
			q.top + V(0, 0.16, -d / 2 - 0.02),
			V(0.3, 0.3, 0.16),
			gem,
			nil,
			{ material = Enum.Material.Neon },
			turn(0, 0, math.pi / 4)
		)
	end
end

-- Something long held upright; it stays upright however high the hand goes.
function Dress.staff(r: R, q: Queen, left: boolean?): (number, Vector3)
	local hand = if left then q.handLeft else q.handRight
	local side = if left then -1 else 1
	return r.joint(
		K.Arm,
		hand,
		if left then q.left else q.right,
		{ side = side, amp = Body.RAISE + Body.REACH, phase = 1 }
	),
		hand
end

-- Spectacles: a rim and a glass before each eye, and the bridge.
function Dress.glasses(r: R, q: Queen, rim: Color3, size: number, drop: number)
	local z = q.headAt.Z - q.headSize.Z / 2 - 0.12
	local y = q.headAt.Y + q.headSize.Y * 0.04 - drop
	for side = -1, 1, 2 do
		local at = C(side * q.headSize.X * 0.3, y, z) * turn(math.pi / 2, 0, 0)
		r.disc(q.head, at, 0.1, size, rim)
		r.disc(q.head, at, 0.17, size * 0.76, Kit.rgb(214, 240, 250), nil, { reflectance = 0.15 })
		r.disc(q.head, at, 0.24, size * 0.36, Rigger.INK)
	end
	r.block(q.head, V(0, y, z), V(q.headSize.X * 0.28, 0.09, 0.09), rim)
end
return Dress
