--!strict
-- Mantis, tarantula, scorpion and centipede.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Pose)
local Rigger = require(script.Parent.Rigger)
local K, ROOT, BODY = Pose.Kind, Rigger.ROOT, Rigger.BODY
local V, rgb = Vector3.new, Kit.rgb
type R = Rigger.Rigger

local INK = Rigger.INK

-- True arched legs, one femur each, for bodies where the legs are the silhouette.
local function archedLegs(
	r: R,
	o: {
		hips: { Vector3 }, -- right side
		knees: { Vector3 },
		feet: { Vector3 },
		thick: number,
		femur: Color3,
		shin: Color3,
	}
)
	for i, h in o.hips do
		for side = -1, 1, 2 do
			local function m(v: Vector3): Vector3
				return V(side * v.X, v.Y, v.Z)
			end
			local phase = if i % 2 == 1 then 0 else math.pi
			local f = r.joint(K.Femur, m(h), ROOT, { phase = phase, amp = 0.24 })
			r.limb(f, m(h), m(o.knees[i]), o.thick, o.femur)
			local s = r.joint(K.Tibia, m(o.knees[i]), f, { side = side, phase = phase, amp = 0.16 })
			local foot = m(o.feet[i])
			r.taper(
				s,
				m(o.knees[i]) + (m(o.knees[i]) - foot).Unit * o.thick * 0.4,
				foot,
				o.thick * 0.78,
				o.shin
			)
		end
	end
end

local function mantis(old: boolean)
	return function(r: R)
		local green = if old then rgb(126, 118, 62) else rgb(104, 184, 66)
		local pale = if old then rgb(178, 160, 96) else rgb(176, 220, 112)
		local dark = Kit.shade(green, -0.35)
		-- low abdomen, body reared up at the front
		local aj = r.joint(K.Abdomen, V(0, 1.75, 0.3), BODY, { amp = 0.12 })
		r.egg(aj, V(0, 1.8, 1.5), V(1.5, 1.2, 3.0), green, "keep", { shadow = true })
		r.egg(aj, V(0, 2.05, 1.65), V(1.15, 1.05, 3.1), r.colony, "colony", { shadow = true })
		r.egg(aj, V(0, 2.22, 1.6), V(0.35, 1.0, 3.0), dark)
		r.limb(BODY, V(0, 1.75, 0.5), V(0, 3.55, -0.95), 0.72, green, "keep", { shadow = true })
		r.limb(BODY, V(0, 2.95, -0.47), V(0, 3.3, -0.75), 0.9, r.colony)
		local hj = r.joint(K.Head, V(0, 3.55, -0.95), BODY)
		-- triangular face: wide on top, pointed chin
		r.egg(hj, V(0, 3.85, -1.2), V(1.55, 0.75, 0.85), green, "keep", { shadow = true })
		r.egg(hj, V(0, 3.55, -1.38), V(0.62, 0.85, 0.62), pale)
		r.eyes(hj, V(0.68, 4.0, -1.25), 0.72)
		for side = -1, 1, 2 do
			local root = V(side * 0.2, 4.15, -1.35)
			local a = r.joint(K.Antenna, root, hj, { side = side, phase = side })
			r.taper(a, root, root + V(side * 0.6, 1.1, -0.7), 0.1, dark)
			-- folded raptorial arm: upper arm forward, spiked blade hanging down
			local shoulder = V(side * 0.4, 3.1, -0.75)
			local elbow = V(side * 0.85, 3.05, -2.05)
			local arm = r.joint(K.Arm, shoulder, BODY, { side = side, amp = 0.75, phase = side })
			r.limb(arm, shoulder, elbow, 0.4, green)
			local blade = r.joint(K.Arm, elbow, arm, { side = side, amp = -1.5 })
			r.taper(blade, elbow + V(0, 0.18, 0), V(side * 0.7, 1.55, -1.6), 0.36, pale)
			r.taper(blade, V(side * 0.72, 1.75, -1.68), V(side * 0.55, 1.1, -2.25), 0.2, dark)
		end
		archedLegs(r, {
			hips = { V(0.25, 1.75, 0.35), V(0.25, 1.75, 0.8) },
			knees = { V(1.35, 2.35, -0.1), V(1.4, 2.35, 1.5) },
			feet = { V(1.9, 0.1, -0.7), V(2.0, 0.1, 2.3) },
			thick = 0.24,
			femur = green,
			shin = dark,
		})
		if old then
			-- battle scars, a torn wing case and a crown of thorns
			local scar = rgb(232, 206, 170)
			r.limb(aj, V(0.35, 2.55, 0.9), V(0.62, 2.35, 1.6), 0.13, scar)
			r.limb(aj, V(0.3, 2.55, 1.4), V(0.6, 2.35, 2.05), 0.13, scar)
			r.limb(hj, V(-0.5, 4.25, -1.5), V(-0.2, 3.6, -1.62), 0.1, scar)
			r.egg(aj, V(-0.75, 2.2, 1.9), V(0.5, 0.14, 2.6), pale, nil, nil, CFrame.Angles(0, -0.25, 0.5))
			for side = -1, 1, 2 do
				r.taper(hj, V(side * 0.3, 4.08, -1.72), V(side * 1.15, 4.5, -1.45), 0.17, rgb(92, 62, 44))
			end
			for i = -2, 2 do
				r.taper(
					hj,
					V(i * 0.24, 4.1, -1.05),
					V(i * 0.36, 4.75 - math.abs(i) * 0.1, -0.85),
					0.17,
					rgb(92, 62, 44)
				)
			end
			r.egg(
				BODY,
				V(0, 2.35, 0.25),
				V(1.2, 0.9, 0.9),
				rgb(86, 120, 58),
				nil,
				{ material = Enum.Material.Grass }
			)
		end
		return r.finish(4, 1.0, 0.1)
	end
end

local function spider(r: R)
	local fur = rgb(74, 50, 46)
	local orange = rgb(238, 128, 52)
	local fuzz = Enum.Material.Fabric
	local y = 1.45
	r.egg(BODY, V(0, y, -0.55), V(1.9, 1.25, 1.9), fur, "keep", { shadow = true, material = fuzz })
	local aj = r.joint(K.Abdomen, V(0, y + 0.1, 0.25), BODY, { amp = 0.25 })
	r.egg(aj, V(0, y + 0.45, 1.55), V(2.5, 2.2, 2.7), fur, "keep", { shadow = true, material = fuzz })
	-- hourglass on the back in the colony's colour
	r.egg(aj, V(0, y + 0.72, 1.1), V(1.9, 2.1, 1.5), r.colony, "colony")
	r.egg(aj, V(0, y + 0.62, 2.05), V(1.6, 2.05, 1.4), r.colony)
	r.eyes(BODY, V(0.3, y + 0.5, -1.27), 0.54)
	for side = -1, 1, 2 do
		r.egg(BODY, V(side * 0.68, y + 0.38, -1.02), Vector3.one * 0.32, INK)
		local root = V(side * 0.32, y - 0.05, -1.35)
		local j = r.joint(K.Arm, root, BODY, { side = side, amp = 0.9 })
		r.egg(j, root + V(0, -0.05, -0.2), V(0.5, 0.6, 0.7), orange)
		r.taper(j, root + V(0, -0.2, -0.42), root + V(-side * 0.08, -1.0, -0.6), 0.2, INK)
	end
	archedLegs(r, {
		hips = { V(0.6, y, -1.1), V(0.75, y, -0.7), V(0.75, y, -0.35), V(0.6, y, 0) },
		knees = { V(1.6, 2.75, -2.0), V(2.0, 2.75, -1.0), V(2.0, 2.75, 0.15), V(1.6, 2.75, 1.05) },
		feet = { V(2.2, 0.12, -3.1), V(3.0, 0.12, -1.35), V(3.0, 0.12, 0.6), V(2.2, 0.12, 2.3) },
		thick = 0.4,
		femur = orange,
		shin = fur,
	})
	return r.finish(4, 0.9, 0.3)
end

local function scorpion(r: R)
	local sand = rgb(206, 146, 74)
	local dark = rgb(126, 74, 42)
	local y = 0.95
	r.egg(BODY, V(0, y, 0.15), V(1.75, 1.05, 2.8), sand, "keep", { shadow = true })
	r.egg(BODY, V(0, y + 0.1, 0.3), V(1.5, 1.05, 1.5), r.colony, "colony")
	r.egg(BODY, V(0, y + 0.02, -1.05), V(1.6, 0.95, 1.2), dark, nil, { shadow = true })
	r.eyes(BODY, V(0.34, y + 0.42, -1.4), 0.46)
	for side = -1, 1, 2 do
		local shoulder = V(side * 0.6, y, -1.3)
		local elbow = V(side * 1.65, y + 0.15, -1.9)
		local arm = r.joint(K.Arm, shoulder, BODY, { side = side, amp = 0.12, phase = side })
		r.limb(arm, shoulder, elbow, 0.36, sand)
		-- a fat claw with one moving finger
		r.egg(arm, elbow + V(-side * 0.02, 0.02, -0.6), V(1.0, 0.78, 1.35), sand, "keep", { shadow = true })
		r.taper(arm, elbow + V(side * 0.22, 0, -1.0), elbow + V(side * 0.02, 0, -2.0), 0.3, dark)
		local hinge = elbow + V(-side * 0.25, 0, -0.95)
		local finger = r.joint(K.Jaw, hinge, arm, { side = -side, amp = 1.2 })
		r.taper(finger, hinge, hinge + V(-side * 0.05, 0, -0.9), 0.26, dark)
	end
	-- tail: three links whipping forward together
	local a = V(0, y + 0.1, 1.4)
	local b, c, d = V(0, 2.0, 2.45), V(0, 3.35, 2.35), V(0, 4.05, 1.25)
	local t1 = r.joint(K.Arm, a, BODY, { amp = 0.6 })
	r.limb(t1, a, b, 0.66, sand, nil, { shadow = true })
	local t2 = r.joint(K.Arm, b, t1, { amp = 0.55, phase = 0.6 })
	r.limb(t2, b, c, 0.58, sand, nil, { shadow = true })
	r.limb(BODY, a, V(0, 3.7, 2.0), 0.6, sand, "only")
	r.egg(t2, b, Vector3.one * 0.8, r.colony)
	local t3 = r.joint(K.Arm, c, t2, { amp = 0.15, phase = 1.2 })
	r.limb(t3, c, d, 0.5, sand, nil, { shadow = true })
	r.egg(t3, c, Vector3.one * 0.72, r.colony)
	r.egg(t3, d + V(0, 0, -0.1), V(0.8, 0.8, 0.95), dark, nil, { shadow = true })
	r.taper(
		t3,
		d + V(0, 0, -0.45),
		d + V(0, -0.55, -1.0),
		0.22,
		rgb(190, 255, 90),
		nil,
		{ material = Enum.Material.Neon }
	)
	r.legs({
		at = { -0.55, 0.05, 0.65 },
		foot = { -0.9, 0.2, 1.4 },
		hip = y + 0.05,
		knee = 1.35,
		reach = 1.85,
		thick = 0.26,
		color = dark,
	})
	return r.finish(3, 0.5, 0.05)
end

local function centipede(r: R)
	local red = rgb(176, 50, 36)
	local plate = rgb(214, 82, 44)
	local leg = rgb(250, 190, 70)
	local y = 0.85
	local hj = r.joint(K.Segment, V(0, y, -1.9), BODY, { amp = 0.12 })
	r.egg(hj, V(0, y + 0.1, -2.75), V(1.6, 1.05, 1.45), red, "keep", { shadow = true })
	r.eyes(hj, V(0.48, y + 0.45, -3.02), 0.52)
	for side = -1, 1, 2 do
		local root = V(side * 0.35, y + 0.35, -3.3)
		local a = r.joint(K.Antenna, root, hj, { side = side, phase = side })
		r.taper(a, root, root + V(side * 0.9, 0.8, -1.1), 0.18, leg)
		local jaw = V(side * 0.6, y - 0.1, -3.05)
		local j = r.joint(K.Jaw, jaw, hj, { side = side, amp = 1.2 })
		r.taper(j, jaw, jaw + V(-side * 0.25, 0, -1.0), 0.32, INK)
	end
	-- seven links, each hung on the one in front so a wave runs down the body
	local parent = BODY
	for i = 1, 7 do
		local z = -1.85 + (i - 1) * 0.98
		local pivot = V(0, y, z - 0.45)
		local joint =
			r.joint(K.Segment, pivot, parent, { amp = if i == 1 then 0.02 else 0.17, phase = -i * 0.95 })
		parent = joint
		local w = 1.65 - math.abs(i - 3) * 0.07
		local striped = i % 2 == 0
		r.egg(
			joint,
			V(0, y + 0.08, z),
			V(w, 1.05, 1.35),
			if striped then r.colony else plate,
			if i == 2 or i == 4 or i == 6 then "colony" else nil,
			{ shadow = true }
		)
		-- one bar per pair, rowing in a wave
		local rake = 0.25 + i * 0.07
		for side = -1, 1, 2 do
			local hip = V(side * 0.45, y, z)
			local f = r.joint(K.Femur, hip, joint, { phase = -i * 1.1, amp = 0.38 })
			r.taper(f, hip, V(side * 1.75, 0.12, z + rake), 0.27, leg)
		end
	end
	r.limb(BODY, V(0, y, -2.5), V(0, y, 4.4), 0.95, plate, "only")
	local tail = V(0, y, 4.35)
	local tj = r.joint(K.Segment, tail, parent, { amp = 0.2, phase = -7.5 })
	for side = -1, 1, 2 do
		r.taper(tj, tail + V(side * 0.25, 0, 0.1), tail + V(side * 0.75, 0.35, 1.5), 0.22, red)
	end
	return r.finish(4, 1.1, 0.12)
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
