--!strict
-- The one body all visiting queens share: an ant standing up like a centaur, four legs on the ground, two hands free,
-- head held high and a great banded abdomen behind. Queens/Court and Queens/Throne dress it.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Parent.Ants.Pose)
local Rigger = require(script.Parent.Parent.Ants.Rigger)
local K, BODY = Pose.Kind, Rigger.BODY
local V, turn = Vector3.new, CFrame.Angles
type R = Rigger.Rigger

export type Options = {
	color: Color3,
	belly: Color3?, -- abdomen
	stripe: Color3?, -- its bands
	bands: Kit.Look?, -- how the bands look
	limbs: Color3?,
	look: Kit.Look?, -- surface of the big blocks
	head: Vector3?, -- size
	chest: Vector3?, -- size of the shoulder block
	tail: number?, -- size of the abdomen, 1 by default; 0 = the queen brings her own
	tailTilt: number?, -- radians the abdomen is lifted
	waist: boolean?, -- false = nothing joins the halves
	stoop: number?, -- how far the head hangs forward
	eye: number?,
	iris: Color3?, -- glowing eyes in this colour
	lid: number?, -- 0..1, how far the lids are down; 0 = wide awake
	brow: Color3?,
	frown: number?, -- radians the brows lean inwards
	blush: boolean?, -- false = no red cheeks
	feelers: number?, -- length of the antennae
	jaw: number?,
}
export type Queen = {
	head: number, -- joints
	crown: number, -- lifts off the head when `load` is raised
	tail: number,
	right: number, -- the hands
	left: number,
	headAt: Vector3,
	headSize: Vector3,
	top: Vector3, -- where a crown stands
	chest: Vector3, -- size
	chestAt: Vector3,
	handRight: Vector3,
	handLeft: Vector3,
	tailAt: Vector3, -- middle of the abdomen's widest block
	tailSize: Vector3,
	color: Color3,
}

local Body = {}
Body.RAISE, Body.REACH = 1.3, 0.75 -- radians the upper arm and the forearm lift at armRight = 1

local function arm(r: R, side: number, color: Color3, shade: Color3): (number, Vector3)
	local shoulder, elbow, hand =
		V(side * 0.7, 2.86, -0.3), V(side * 1.26, 2.2, -0.4), V(side * 1.14, 2.3, -1.16)
	local upper = r.joint(K.Arm, shoulder, BODY, { side = side, amp = -Body.RAISE })
	r.limb(upper, shoulder, elbow, 0.26, color)
	local fore = r.joint(K.Arm, elbow, upper, { side = side, amp = -Body.REACH, phase = 1 })
	r.limb(fore, elbow + (elbow - hand).Unit * 0.08, hand, 0.21, shade)
	r.block(fore, hand, V(0.3, 0.3, 0.3), shade, "fine")
	return fore, hand
end

local function face(r: R, o: Options, joint: number, at: Vector3, size: Vector3)
	local eye = o.eye or 0.46
	local dark = Kit.shade(o.color, -0.35)
	for side = -1, 1, 2 do
		local spot = at + V(side * (size.X / 2 - eye * 0.38), size.Y * 0.04, -size.Z / 2 + eye * 0.38)
		local iris = o.iris
		r.block(
			joint,
			spot,
			V(eye, eye * 1.2, eye),
			iris or Rigger.INK,
			nil,
			if iris then { material = Enum.Material.Neon } else nil
		)
		local lid = 0.14 + (o.lid or 0) * 0.62 -- of the eye's height, from the top down
		if not iris then
			r.block(
				joint,
				spot + V(side * 0.12, 0.38 - lid, -0.36) * eye,
				V(0.46, 0.46, 0.36) * eye,
				Rigger.EYE
			)
		end
		r.block(
			joint,
			spot + V(side * 0.03, eye * (0.66 - lid / 2), -0.05),
			V(eye * 1.18, eye * lid, eye * 1.14),
			o.brow or Kit.shade(o.color, 0.34),
			nil,
			nil,
			turn(0, 0, side * (o.frown or -0.2))
		)
		if o.blush ~= false then
			r.block(
				joint,
				at + V(side * size.X * 0.3, -size.Y * 0.27, -size.Z / 2 - 0.02),
				V(0.34, 0.17, 0.1),
				o.color:Lerp(Kit.rgb(255, 96, 120), 0.55)
			)
		end
		-- two lashes at the outer corner, nearly level: high and slanted they read as cross brows from afar
		local root = spot + V(side * eye * 0.55, eye * 0.2, -eye * 0.3)
		for i = 0, 1 do
			r.limb(
				joint,
				root + V(0, -i * 0.2, 0),
				root + V(side * (0.26 - i * 0.04), 0.04 - i * 0.22, -0.06),
				0.09,
				Rigger.INK,
				if i == 0 then nil else "fine"
			)
		end
	end
	local jaw = o.jaw or 0.26
	for side = -1, 1, 2 do
		local root = at + V(side * size.X * 0.24, -size.Y * 0.36, -size.Z * 0.46)
		local j = r.joint(K.Jaw, root, joint, { side = side })
		r.limb(j, root, root + V(-side * jaw * 0.28, -0.04, -jaw), 0.16, dark)
	end
end

function Body.build(r: R, o: Options): Queen
	local color = o.color
	local grain: Kit.Look = table.clone(o.look or { material = Rigger.GRAIN })
	grain.shadow = true
	local light, deep = Kit.shade(color, 0.14), Kit.shade(color, -0.16)
	local limbs = o.limbs or deep
	local chest = o.chest or V(1.3, 0.8, 1)
	local chestAt = V(0, 2.76, -0.2)

	-- saddle, waist, upright trunk, shoulders, neck
	r.block(BODY, V(0, 1.38, 0.42), V(1.06, 0.92, 1.3), color, nil, grain)
	if o.waist ~= false then
		r.block(BODY, V(0, 1.42, 1.22), V(0.44, 0.5, 0.5), deep)
	end
	r.block(BODY, V(0, 2.1, -0.1), V(0.9, 0.86, 0.72), deep, nil, grain)
	r.block(BODY, chestAt, chest, light, nil, grain)
	local stoop = o.stoop or 0
	r.block(BODY, V(0, 3.24, -0.24 - stoop * 0.5), V(0.5, 0.3, 0.5), deep)

	local size = o.head or V(1.75, 1.36, 1.4)
	local headAt = V(0, 3.32 - stoop * 0.5 + size.Y / 2, -0.42 - stoop)
	local head = r.joint(K.Head, V(0, 3.3 - stoop * 0.5, -0.24 - stoop * 0.6), BODY)
	r.block(head, headAt, size, color, nil, grain)
	face(r, o, head, headAt, size)
	local top = headAt + V(0, size.Y / 2, 0.08)
	local long = o.feelers or 1
	if long > 0 then
		local root = headAt + V(size.X * 0.36, size.Y * 0.42, -size.Z * 0.36)
		local elbow = root + V(0.42, 0.66, -0.12) * long
		r.antenna(head, root, elbow, elbow + V(0.62, 0.04, -0.66) * long, 0.13, Kit.shade(color, -0.4))
	end

	-- the abdomen: three stepped blocks, a band in every step, a blunt tip
	local k = (o.tail or 1) * 1.12
	local belly, stripe = o.belly or color, o.stripe or Kit.shade(color, 0.45)
	local tilt = turn(-(o.tailTilt or 0.2), 0, 0)
	local root = V(0, 1.42, 1.3)
	local tail = r.joint(K.Abdomen, root, BODY, { amp = 0.2 })
	local function at(z: number): Vector3
		return root + tilt * V(0, 0.12 * k, z * k)
	end
	local widest = V(2.1, 1.9, 1.1) * k
	if k > 0 then
		local band = o.bands
		r.block(tail, at(0.42), V(1.46, 1.36, 0.76) * k, Kit.shade(belly, 0.1), nil, grain, tilt)
		r.block(tail, at(0.86), V(1.72, 1.6, 0.26) * k, stripe, nil, band, tilt)
		r.block(tail, at(1.48), widest, belly, nil, grain, tilt)
		r.block(tail, at(2.12), V(1.92, 1.72, 0.26) * k, stripe, nil, band, tilt)
		r.block(tail, at(2.6), V(1.66, 1.48, 0.8) * k, Kit.shade(belly, -0.08), nil, grain, tilt)
		r.block(tail, at(3.08), V(1.36, 1.2, 0.24) * k, stripe, nil, band, tilt)
		r.block(tail, at(3.34), V(1.02, 0.88, 0.4) * k, Kit.shade(belly, -0.18), nil, nil, tilt)
	end

	local right, handRight = arm(r, 1, limbs, Kit.shade(limbs, -0.12))
	local left, handLeft = arm(r, -1, limbs, Kit.shade(limbs, -0.12))
	for i, z in { 0.02, 0.8 } do
		local foot = if i == 1 then -0.85 else 1.95
		r.leg({
			hip = V(0.46, 1.2, z),
			knee = V(1.2, 1.86, z + (foot - z) * 0.42),
			foot = V(if i == 1 then 1.5 else 1.72, 0, foot),
			thick = 0.24,
			color = limbs,
			shin = Kit.shade(limbs, -0.14),
			phase = (i - 1) * 0.5,
		})
	end
	return {
		head = head,
		crown = r.joint(K.Load, top, head, { amp = 0 }),
		tail = tail,
		right = right,
		left = left,
		headAt = headAt,
		headSize = size,
		top = top,
		chest = chest,
		chestAt = chestAt,
		handRight = handRight,
		handLeft = handLeft,
		tailAt = at(1.48),
		tailSize = widest,
		color = color,
	}
end
return Body
