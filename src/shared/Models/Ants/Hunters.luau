--!strict
-- Mantis, tarantula, scorpion and centipede in blocks.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Pose)
local Rigger = require(script.Parent.Rigger)
local K, BODY = Pose.Kind, Rigger.BODY
local V, rgb, turn = Vector3.new, Kit.rgb, CFrame.Angles
type R = Rigger.Rigger

local INK = Rigger.INK
local NEON: Kit.Look = { material = Enum.Material.Neon }

local function mantis(old: boolean)
	return function(r: R)
		local green = if old then rgb(140, 130, 70) else rgb(112, 194, 74)
		local pale = if old then rgb(190, 172, 106) else rgb(184, 228, 120)
		local dark = Kit.shade(green, -0.3)
		local thorn = rgb(104, 72, 52)
		-- low abdomen, body reared up at the front
		local aj = r.joint(K.Abdomen, V(0, 1.75, 0.3), BODY, { amp = 0.12 })
		r.block(aj, V(0, 1.78, 1.3), V(1.2, 0.9, 2.2), green, "keep", { shadow = true })
		r.block(aj, V(0, 1.72, 2.6), V(0.86, 0.62, 0.6), dark, nil, { shadow = true })
		r.block(aj, V(0, 2.28, 1.45), V(1.06, 0.2, 2.56), r.colony, "colony", { shadow = true })
		r.block(aj, V(0, 2.4, 1.4), V(0.26, 0.14, 2.3), dark)
		r.limb(BODY, V(0, 1.75, 0.45), V(0, 2.75, -0.35), 0.76, green, nil, { shadow = true })
		r.limb(BODY, V(0, 1.75, 0.45), V(0, 3.75, -1.05), 0.66, green, "only", { shadow = true })
		r.limb(BODY, V(0, 2.6, -0.25), V(0, 3.55, -0.98), 0.58, green, nil, { shadow = true })
		r.limb(BODY, V(0, 2.98, -0.53), V(0, 3.25, -0.74), 0.74, r.colony)
		local hj = r.joint(K.Head, V(0, 3.55, -0.95), BODY)
		-- triangular face in steps: wide on top, narrow chin
		local headAt, head = V(0, 3.98, -1.22), V(1.5, 0.62, 0.72)
		r.block(hj, headAt, head, green, "keep", { shadow = true })
		r.block(hj, V(0, 3.58, -1.28), V(0.86, 0.34, 0.62), green)
		r.block(hj, V(0, 3.34, -1.32), V(0.46, 0.26, 0.5), pale)
		r.eyes(hj, headAt, head, 0.46, 0.08)
		if not old then
			local root = V(0.2, 4.28, -1.4)
			r.antenna(hj, root, root + V(0.3, 0.7, -0.1), root + V(0.75, 0.95, -0.85), 0.1, dark)
		end
		for side = -1, 1, 2 do
			-- folded raptorial arm: upper arm forward, toothed blade hanging down
			local shoulder = V(side * 0.34, 3.0, -0.7)
			local elbow = V(side * 0.85, 3.05, -2.05)
			local arm = r.joint(K.Arm, shoulder, BODY, { side = side, amp = 0.75, phase = side })
			r.limb(arm, shoulder, elbow, 0.38, green, nil, { shadow = true })
			local blade = r.joint(K.Arm, elbow, arm, { side = side, amp = -1.5 })
			r.limb(blade, elbow + V(0, 0.16, 0), V(side * 0.72, 1.75, -1.66), 0.32, pale)
			r.limb(blade, V(side * 0.72, 1.86, -1.62), V(side * 0.6, 1.25, -2.15), 0.2, dark)
			r.block(blade, V(side * 0.77, 2.4, -1.64), V(0.14, 0.7, 0.18), dark, "fine", nil, turn(0.3, 0, 0))
		end
		for i, l in
			{
				{ hip = V(0.4, 1.7, 0.3), knee = V(1.35, 2.75, -0.2), foot = V(2.0, 0, -0.95) },
				{ hip = V(0.4, 1.7, 0.8), knee = V(1.4, 2.75, 1.5), foot = V(2.1, 0, 2.4) },
			}
		do
			r.leg({
				hip = l.hip,
				knee = l.knee,
				foot = l.foot,
				thick = 0.22,
				color = green,
				shin = dark,
				phase = if i == 1 then 0 else 0.5,
			})
		end
		if old then
			-- battle scars, a torn wing case, a scowl and a crown of thorns
			local scar = rgb(238, 214, 180)
			r.block(aj, V(0.61, 1.9, 0.9), V(0.06, 0.12, 0.7), scar, nil, nil, turn(0.4, 0, 0))
			r.block(aj, V(0.61, 1.9, 1.5), V(0.06, 0.12, 0.7), scar, nil, nil, turn(0.4, 0, 0))
			r.block(aj, V(-0.78, 2.2, 1.8), V(0.5, 0.12, 2.2), pale, nil, nil, turn(0, -0.25, 0.5))
			for side = -1, 1, 2 do
				r.block(
					hj,
					headAt + V(side * 0.5, 0.3, -0.36),
					V(0.8, 0.17, 0.2),
					thorn,
					nil,
					nil,
					turn(0, 0, side * 0.32)
				)
			end
			for i = -2, 2 do
				r.limb(hj, V(i * 0.26, 4.2, -1.05), V(i * 0.36, 4.9 - math.abs(i) * 0.14, -0.85), 0.17, thorn)
			end
			r.block(
				BODY,
				V(0, 2.35, 0.3),
				V(0.96, 0.5, 0.8),
				rgb(96, 134, 64),
				nil,
				{ material = Enum.Material.Grass },
				turn(0.6, 0, 0)
			)
		end
		return r.finish(
			if old then 3.4 else 4,
			1.0,
			0.1,
			if old then { bob = 0.26, roll = 0.045, lift = 0.7 } else { lift = 0.6 }
		)
	end
end

local function spider(r: R)
	local fur, soft = rgb(92, 64, 58), rgb(122, 86, 74)
	local orange = rgb(240, 136, 58)
	local fuzz = Enum.Material.Fabric
	local y = 1.45
	local face, front = V(0, y, -0.6), V(1.6, 1.0, 1.5)
	r.block(BODY, face, front, fur, "keep", { shadow = true, material = fuzz })
	r.block(BODY, face + V(0, 0.52, 0.2), V(1.1, 0.16, 0.9), soft, nil, { material = fuzz })
	local aj = r.joint(K.Abdomen, V(0, y + 0.1, 0.25), BODY, { amp = 0.25 })
	r.block(aj, V(0, y + 0.35, 1.5), V(2.1, 1.6, 2.1), fur, "keep", { shadow = true, material = fuzz })
	r.block(aj, V(0, y + 1.2, 1.45), V(1.6, 0.3, 1.6), soft, nil, { material = fuzz })
	r.block(aj, V(0, y + 0.3, 2.66), V(1.4, 1.1, 0.4), soft, nil, { material = fuzz })
	-- hourglass on the back in the colony's colour
	r.block(aj, V(0, y + 1.36, 1.0), V(1.15, 0.2, 0.5), r.colony, "colony")
	r.block(aj, V(0, y + 1.36, 1.45), V(0.5, 0.2, 0.5), r.colony)
	r.block(aj, V(0, y + 1.36, 1.9), V(1.15, 0.2, 0.5), r.colony)
	r.eyes(BODY, face, front, 0.42, 0.14)
	for side = -1, 1, 2 do
		r.block(BODY, face + V(side * 0.2, 0.28, -0.74), Vector3.one * 0.2, INK) -- the small middle pair
		local root = V(side * 0.32, y - 0.15, -1.3)
		local j = r.joint(K.Arm, root, BODY, { side = side, amp = 0.9 })
		r.block(j, root + V(0, -0.1, -0.2), V(0.44, 0.54, 0.5), orange)
		r.limb(j, root + V(0, -0.25, -0.34), root + V(-side * 0.06, -0.8, -0.42), 0.18, INK)
	end
	for i, l in
		{
			{ V(0.6, y, -1.1), V(1.7, 2.8, -1.9), V(2.3, 0, -3.1) },
			{ V(0.7, y, -0.75), V(2.0, 2.85, -1.0), V(3.1, 0, -1.4) },
			{ V(0.7, y, -0.4), V(2.0, 2.85, 0.15), V(3.1, 0, 0.65) },
			{ V(0.6, y, -0.05), V(1.7, 2.8, 1.05), V(2.3, 0, 2.4) },
		}
	do
		r.leg({
			hip = l[1],
			knee = l[2],
			foot = l[3],
			thick = 0.36,
			color = orange,
			shin = fur,
			toe = orange,
			phase = if i % 2 == 1 then 0 else 0.5,
		})
	end
	return r.finish(4, 0.9, 0.3, { bob = 0.2, lift = 0.6 })
end

local function scorpion(r: R)
	local sand = rgb(216, 158, 84)
	local dark = rgb(142, 88, 54)
	local y = 0.95
	r.block(BODY, V(0, y, 0.55), V(1.5, 0.8, 1.9), sand, "keep", { shadow = true })
	r.block(BODY, V(0, y + 0.42, 0.2), V(1.3, 0.2, 0.5), r.colony, "colony")
	r.block(BODY, V(0, y + 0.42, 0.85), V(1.16, 0.2, 0.5), r.colony)
	local face, front = V(0, y + 0.04, -0.85), V(1.4, 0.84, 1.0)
	r.block(BODY, face, front, dark, nil, { shadow = true })
	r.eyes(BODY, face, front, 0.36, 0.12)
	for side = -1, 1, 2 do
		local shoulder = V(side * 0.6, y, -1.1)
		local elbow = V(side * 1.65, y + 0.15, -1.75)
		local arm = r.joint(K.Arm, shoulder, BODY, { side = side, amp = 0.12, phase = side })
		r.limb(arm, shoulder, elbow, 0.34, sand)
		-- a fat claw with one moving finger
		r.block(
			arm,
			elbow + V(-side * 0.02, 0.02, -0.55),
			V(0.86, 0.66, 1.0),
			sand,
			"keep",
			{ shadow = true }
		)
		r.limb(arm, elbow + V(side * 0.26, 0, -0.95), elbow + V(side * 0.12, 0, -1.85), 0.3, dark)
		local hinge = elbow + V(-side * 0.25, 0, -0.95)
		local finger = r.joint(K.Jaw, hinge, arm, { side = -side, amp = 1.2 })
		r.limb(finger, hinge, hinge + V(-side * 0.05, 0, -0.8), 0.26, dark)
	end
	-- tail: three links whipping forward together
	local a = V(0, y + 0.1, 1.4)
	local b, c, d = V(0, 2.0, 2.45), V(0, 3.35, 2.35), V(0, 4.05, 1.25)
	local t1 = r.joint(K.Arm, a, BODY, { amp = 0.6 })
	r.limb(t1, a, b, 0.62, sand, nil, { shadow = true })
	local t2 = r.joint(K.Arm, b, t1, { amp = 0.55, phase = 0.6 })
	r.limb(t2, b, c, 0.52, sand, nil, { shadow = true })
	r.limb(BODY, a, V(0, 3.7, 2.0), 0.6, sand, "only")
	r.block(t2, b, Vector3.one * 0.7, r.colony, nil, nil, turn(-0.4, 0, 0))
	local t3 = r.joint(K.Arm, c, t2, { amp = 0.15, phase = 1.2 })
	r.limb(t3, c, d, 0.44, sand, nil, { shadow = true })
	r.block(t3, c, Vector3.one * 0.62, r.colony, nil, nil, turn(0.4, 0, 0))
	r.block(t3, d + V(0, 0, -0.1), V(0.68, 0.66, 0.74), dark, nil, { shadow = true })
	r.limb(t3, d + V(0, -0.05, -0.4), d + V(0, -0.55, -0.85), 0.2, rgb(190, 255, 90), nil, NEON)
	r.legs({
		at = { -0.5, 0.15, 0.85 },
		foot = { -1.2, 0.25, 1.9 },
		hip = y,
		spread = 0.6,
		knee = 1.45,
		kneeY = 1.65,
		reach = 1.95,
		thick = 0.24,
		color = sand,
		shin = dark,
	})
	return r.finish(3, 0.5, 0.05, { bob = 0.12 })
end

local function centipede(r: R)
	local red = rgb(190, 62, 44)
	local plate = rgb(222, 94, 52)
	local leg = rgb(250, 190, 70)
	local y = 1.0
	local hj = r.joint(K.Segment, V(0, y, -2.2), BODY, { amp = 0.12, rate = 0 })
	local headAt, head = V(0, y + 0.1, -2.95), V(1.5, 1.0, 1.2)
	r.block(hj, headAt, head, red, "keep", { shadow = true })
	r.eyes(hj, headAt, head, 0.4, 0.14)
	local root = V(0.35, y + 0.55, -3.35)
	r.antenna(hj, root, root + V(0.45, 0.6, -0.4), root + V(1.0, 0.35, -1.5), 0.16, leg)
	for side = -1, 1, 2 do
		local jaw = V(side * 0.55, y - 0.2, -3.45)
		local j = r.joint(K.Jaw, jaw, hj, { side = side, amp = 1.2 })
		r.limb(j, jaw, jaw + V(-side * 0.12, 0, -0.75), 0.3, INK)
	end
	-- six links, each hung on the one in front so a wave runs down the body; every pair of feet lands in turn
	local parent = BODY
	for i = 1, 6 do
		local z = -1.75 + (i - 1) * 1.14
		local pivot = V(0, y, z - 0.52)
		local joint = r.joint(
			K.Segment,
			pivot,
			parent,
			{ amp = if i == 1 then 0.02 else 0.11, phase = -i * 0.95, rate = i }
		)
		parent = joint
		local w = 1.6 - math.abs(i - 3) * 0.08
		r.block(
			joint,
			V(0, y + 0.06, z),
			V(w, 0.92 - i % 2 * 0.06, 1.22), -- links overlap, so no daylight shows between them
			if i % 2 == 0 then r.colony else plate,
			if i % 2 == 0 then "colony" else nil,
			{ shadow = true }
		)
		r.leg({
			parent = joint,
			hip = V(0.6, y, z),
			knee = V(1.35, y + 0.55, z - 0.05),
			foot = V(1.9, 0, z + 0.15),
			thick = 0.24,
			pointed = true,
			color = leg,
			shin = Kit.shade(leg, -0.16),
			phase = (i - 1) * 0.36 % 1,
		})
	end
	r.limb(BODY, V(0, y, -2.5), V(0, y, 4.4), 0.95, plate, "only")
	local tail = V(0, y, 4.45)
	local tj = r.joint(K.Segment, tail, parent, { amp = 0.2, phase = -6.6, rate = 7 })
	for side = -1, 1, 2 do
		r.limb(tj, tail + V(side * 0.3, 0, 0), tail + V(side * 0.75, 0.3, 1.2), 0.22, red)
	end
	return r.finish(3, 1.1, 0.12, { bob = 0.1, roll = 0.03, lift = 0.35 })
end

return {
	builders = {
		mantis = mantis(false),
		boss_mantis = mantis(true),
		spider = spider,
		scorpion = scorpion,
		centipede = centipede,
	} :: { [string]: (R) -> Pose.Rig },
}
