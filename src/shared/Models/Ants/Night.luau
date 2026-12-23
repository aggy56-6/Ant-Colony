--!strict
-- The hunters of the Night Market: bolas spider, assassin bug, vampire moth, jewel wasp, whip scorpion and moon roller.
-- Dark bodies, moonlit trims and one glowing piece each, which is also the piece its power comes from.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Pose)
local Rigger = require(script.Parent.Rigger)
local K, ROOT, BODY = Pose.Kind, Rigger.ROOT, Rigger.BODY
local V, rgb, turn = Vector3.new, Kit.rgb, CFrame.Angles
type R = Rigger.Rigger

local INK = Rigger.INK
local MOON = rgb(236, 240, 214)
local NEON: Kit.Look = { material = Enum.Material.Neon }
local FUR: Kit.Look = { material = Enum.Material.Fabric }
local FUR_BIG: Kit.Look = { material = Enum.Material.Fabric, shadow = true }
local BIG: Kit.Look = { shadow = true }
local QUARTER = math.pi / 4

-- Two glowing eyes with a dark slit instead of the usual dark ones: these see at night.
local function lamps(r: R, joint: number, headAt: Vector3, head: Vector3, size: number, color: Color3)
	for side = -1, 1, 2 do
		local at = headAt + V(side * (head.X / 2 - size * 0.38), head.Y * 0.12, -head.Z / 2 + size * 0.36)
		r.block(joint, at, V(size, size * 1.05, size), color, nil, NEON)
		r.block(
			joint,
			at + V(side * 0.04, 0, -size * 0.3),
			V(size * 0.3, size * 0.74, size * 0.5),
			INK,
			"fine"
		)
	end
end

-- Pale and round, humps like a crumpled moth; one arm always holds a thread with a sticky drop at its end.
local function bolas(r: R)
	local cream, sand, plum = rgb(240, 220, 184), rgb(196, 152, 122), rgb(104, 72, 108)
	local drop = rgb(255, 170, 214)
	local y = 1.35
	local face, front = V(0, y, -0.55), V(1.35, 0.95, 1.2)
	r.block(BODY, face, front, plum, "keep", FUR_BIG)
	r.block(BODY, face + V(0, 0.52, 0.12), V(0.9, 0.2, 0.8), sand, nil, FUR)
	lamps(r, BODY, face, front, 0.36, rgb(255, 214, 120))
	local aj = r.joint(K.Abdomen, V(0, y, 0.1), BODY, { amp = 0.22 })
	r.block(aj, V(0, y + 0.4, 1.25), V(2.45, 1.25, 1.95), cream, "keep", FUR_BIG)
	r.block(aj, V(0, y + 1.1, 1.2), V(1.95, 0.7, 1.5), Kit.shade(cream, 0.25), nil, FUR_BIG)
	r.block(aj, V(0, y + 0.36, 2.36), V(1.75, 0.95, 0.5), sand, nil, FUR)
	r.block(aj, V(0, y + 0.42, 1.25), V(2.6, 0.62, 0.7), r.colony, "colony", FUR)
	r.block(aj, V(0, y + 1.42, 1.3), V(0.62, 0.24, 1.5), r.colony, nil, FUR)
	for side = -1, 1, 2 do
		-- shoulder humps
		r.block(
			aj,
			V(side * 0.86, y + 1.55, 0.95),
			V(0.78, 0.6, 0.8),
			sand,
			nil,
			FUR,
			turn(0, 0, side * -0.25)
		)
	end
	-- the throwing arm, raised, and the other one, folded in front
	local shoulder, elbow, hand = V(0.5, y + 0.1, -0.95), V(1.15, y + 1.35, -1.35), V(0.95, y + 2.3, -2.15)
	local arm = r.joint(K.Arm, shoulder, BODY, { side = 1, amp = 0.8, phase = 1 })
	r.limb(arm, shoulder, elbow, 0.27, sand, nil, BIG)
	r.limb(arm, elbow - V(0.02, 0.06, -0.03), hand, 0.21, plum)
	local thread = r.joint(K.Bolas, hand, arm)
	r.limb(thread, hand, hand - V(0, 1.45, 0), 0.1, MOON)
	r.block(thread, hand - V(0, 1.62, 0), Vector3.one * 0.62, drop, nil, NEON, turn(QUARTER, QUARTER, 0))
	local other = r.joint(K.Arm, V(-0.5, y, -0.95), BODY, { side = -1, amp = 0.7, phase = -1 })
	r.limb(other, V(-0.5, y, -0.95), V(-1.05, y + 0.75, -1.55), 0.27, sand)
	r.limb(other, V(-1.03, y + 0.7, -1.5), V(-0.45, y + 0.1, -2.1), 0.21, plum)
	for i, l in
		{
			{ V(0.55, y, -0.7), V(1.6, 2.55, -1.15), V(2.35, 0, -1.8) },
			{ V(0.6, y, -0.35), V(1.75, 2.6, 0.1), V(2.75, 0, 0.35) },
			{ V(0.5, y, -0.1), V(1.5, 2.6, 1.0), V(2.1, 0, 2.2) },
		}
	do
		r.leg({
			hip = l[1],
			knee = l[2],
			foot = l[3],
			thick = 0.24,
			color = sand,
			shin = plum,
			toe = cream,
			phase = if i % 2 == 1 then 0 else 0.5,
		})
	end
	return r.finish(3.6, 0.5, 0.2, { bob = 0.16, lift = 0.55 })
end

-- Long and low under a cloak in the colony's colour, a cog of thorns on its neck, a folded dagger under its chin.
local function assassin(r: R)
	local coal, ash, blood = rgb(58, 50, 62), rgb(104, 92, 104), rgb(214, 48, 58)
	local y = 1.25
	r.block(BODY, V(0, y, -0.55), V(1.0, 0.85, 1.15), coal, "keep", BIG)
	r.block(BODY, V(0, y - 0.12, 1.15), V(1.5, 0.68, 2.6), blood, nil, BIG)
	-- cloak in three overlapping leaves
	r.block(BODY, V(0, y + 0.36, 0.5), V(1.75, 0.26, 1.5), r.colony, "colony", BIG, turn(0.1, 0, 0))
	r.block(
		BODY,
		V(0, y + 0.24, 1.55),
		V(1.95, 0.22, 1.5),
		Kit.shade(r.colony, -0.2),
		nil,
		BIG,
		turn(0.02, 0, 0)
	)
	r.block(BODY, V(0, y + 0.12, 2.5), V(1.35, 0.2, 1.1), r.colony, nil, nil, turn(-0.08, 0, 0))
	for i = 0, 3 do -- the cog
		local a = -0.7 + i * 0.5
		r.block(
			BODY,
			V(0, y + 0.42 + math.cos(a) * 0.32, -0.55 + math.sin(a) * 0.62),
			V(0.2, 0.44, 0.24),
			if i % 2 == 0 then blood else ash,
			nil,
			nil,
			turn(a, 0, 0)
		)
	end
	local hj = r.joint(K.Head, V(0, y + 0.05, -1.05), BODY)
	r.limb(hj, V(0, y + 0.02, -1.0), V(0, y + 0.18, -1.55), 0.42, ash)
	local headAt, head = V(0, y + 0.24, -1.8), V(0.86, 0.66, 0.9)
	r.block(hj, headAt, head, coal, "keep", BIG)
	lamps(r, hj, headAt, head, 0.34, rgb(255, 92, 72))
	local root = headAt + V(0.2, 0.3, -0.25)
	r.antenna(hj, root, root + V(0.35, 0.75, -0.1), root + V(0.7, 0.75, -1.0), 0.09, ash)
	-- the dagger: hinged at the snout, folded back under the chin
	local snout = headAt + V(0, -0.12, -0.42)
	local beak = r.joint(K.Arm, snout, hj, { amp = -1.5 })
	r.limb(beak, snout, snout + V(0, -0.52, 0.12), 0.24, ash)
	r.limb(beak, snout + V(0, -0.46, 0.1), snout + V(0, -0.72, 0.85), 0.16, blood, nil, NEON)
	for side = -1, 1, 2 do
		-- grabbing forelegs
		local shoulder, elbow = V(side * 0.42, y, -0.85), V(side * 1.0, y + 0.42, -1.6)
		local arm = r.joint(K.Arm, shoulder, BODY, { side = side, amp = 0.6, phase = side })
		r.limb(arm, shoulder, elbow, 0.3, coal, nil, BIG)
		local claw = r.joint(K.Arm, elbow, arm, { side = side, amp = -0.9 })
		r.limb(claw, elbow + V(0, 0.08, 0), V(side * 0.72, y - 0.4, -2.05), 0.22, blood)
	end
	for i, l in
		{
			{ V(0.45, y - 0.1, -0.4), V(1.5, 2.15, -0.55), V(2.2, 0, -0.95) },
			{ V(0.55, y - 0.1, 0.35), V(1.6, 2.25, 1.0), V(2.3, 0, 1.9) },
		}
	do
		r.leg({
			hip = l[1],
			knee = l[2],
			foot = l[3],
			thick = 0.2,
			color = coal,
			shin = ash,
			toe = blood,
			phase = if i == 1 then 0 else 0.5,
		})
	end
	return r.finish(4.8, 1.1, 0.05, { bob = 0.1, lift = 0.5, lean = 0.05 })
end

-- Black velvet and red silk: scalloped wings with swallow tails, a white ruff and a long red tongue.
local function vampire(r: R)
	local night, wine, red = rgb(62, 44, 74), rgb(138, 34, 62), rgb(255, 58, 78)
	local y = 1.5
	r.block(BODY, V(0, y, -0.3), V(1.15, 1.1, 1.15), night, nil, FUR_BIG)
	r.block(BODY, V(0, y + 0.1, -0.78), V(1.5, 1.36, 0.42), rgb(246, 236, 240), nil, FUR)
	r.block(BODY, V(0, y + 0.52, -0.2), V(0.8, 0.24, 0.9), r.colony, nil, FUR)
	local hj = r.joint(K.Head, V(0, y, -0.98), BODY)
	local headAt, head = V(0, y + 0.02, -1.38), V(1.1, 0.95, 0.76)
	r.block(hj, headAt, head, night, nil, FUR_BIG)
	lamps(r, hj, headAt, head, 0.42, red)
	for side = -1, 1, 2 do -- comb antennae, laid back like ears
		local root = headAt + V(side * 0.32, 0.42, 0.05)
		local a = r.joint(K.Antenna, root, hj, { side = side, phase = side })
		local dir = V(side * 0.42, 0.9, 0.12)
		r.block(a, root + dir * 0.6, V(0.42, 0.1, 1.15), wine, nil, nil, CFrame.lookAt(Vector3.zero, dir))
	end
	-- the tongue is rolled up under the chin until it finds a vein
	local lip = headAt + V(0, -0.36, -0.3)
	local tongue = r.joint(K.Arm, lip, hj, { amp = -1.25 })
	r.limb(tongue, lip, lip + V(0, -0.7, 0.1), 0.18, wine)
	local tip = r.joint(K.Arm, lip + V(0, -0.66, 0.1), tongue, { amp = -1.2 })
	r.limb(tip, lip + V(0, -0.66, 0.1), lip + V(0, -0.5, 0.75), 0.13, red, nil, NEON)
	local aj = r.joint(K.Abdomen, V(0, y, 0.2), BODY, { amp = 0.5 })
	r.block(aj, V(0, y - 0.05, 0.6), V(1.0, 0.98, 0.7), night, "keep", FUR_BIG)
	r.block(aj, V(0, y - 0.07, 1.1), V(1.1, 1.06, 0.4), red, nil, NEON)
	r.block(aj, V(0, y - 0.08, 1.55), V(0.84, 0.8, 0.6), night, nil, FUR)
	for side = -1, 1, 2 do
		local root = V(side * 0.38, y + 0.36, -0.45)
		local fore = r.joint(K.Wing, root, BODY, { side = side, amp = 0.66, rate = 11 })
		local at = turn(0, -side * -0.16, 0) * turn(0, 0, side * 0.14)
		local function on(x: number, z: number): Vector3
			return root + at * V(side * x, 0, z)
		end
		r.block(fore, on(1.85, 0.1), V(3.5, 0.12, 1.55), night, "keep", BIG, at)
		r.block(fore, on(1.85, -0.72), V(3.7, 0.18, 0.2), wine, nil, nil, at)
		-- bat-like points along the back edge
		for i, x in { 1.0, 2.7 } do
			r.block(
				fore,
				on(x, 0.86),
				V(0.92, 0.07, 0.92),
				if i == 1 then wine else night,
				if i == 2 then "fine" else nil,
				nil,
				at * turn(0, QUARTER, 0)
			)
		end
		r.block(fore, on(2.3, 0.05), V(0.95, 0.2, 0.95), r.colony, "colony", nil, at * turn(0, QUARTER, 0))
		r.block(fore, on(2.3, 0.05), V(0.42, 0.28, 0.42), red, nil, NEON, at * turn(0, QUARTER, 0))
		local back = V(side * 0.36, y + 0.24, 0.3)
		local hind = r.joint(K.Wing, back, BODY, { side = side, amp = 0.55, rate = 11, phase = -0.45 })
		local sweep = turn(0, -side * 0.7, 0) * turn(0, 0, side * 0.08)
		r.block(hind, back + sweep * V(side * 1.15, 0, 0.1), V(2.1, 0.11, 1.35), wine, nil, BIG, sweep)
		r.block(hind, back + sweep * V(side * 2.7, 0, 0.35), V(1.7, 0.06, 0.36), night, nil, nil, sweep)
	end
	r.dangle({ V(0.36, y - 0.45, -0.6), V(0.36, y - 0.45, 0) }, 0.8, 0.14, wine)
	return r.finish(2.6, 0.7, 0.25)
end

-- Cut like a gemstone: emerald blocks set on their edge, red thighs, and a needle with glowing venom.
local function jewel(r: R)
	local emerald, teal, ruby = rgb(28, 190, 128), rgb(24, 122, 148), rgb(236, 74, 62)
	local venom = rgb(214, 120, 255)
	local cut: Kit.Look = { shadow = true, reflectance = 0.22 }
	local facet: Kit.Look = { reflectance = 0.22 }
	local y = 1.5
	r.block(BODY, V(0, y, -0.5), V(0.98, 0.98, 1.05), emerald, "keep", cut, turn(0, 0, QUARTER))
	r.block(BODY, V(0, y, -0.5), V(1.12, 1.12, 0.36), r.colony, nil, nil, turn(0, 0, QUARTER))
	r.block(BODY, V(0, y - 0.05, 0.18), V(0.74, 0.74, 0.5), teal, nil, cut, turn(0, 0, QUARTER))
	local hj = r.joint(K.Head, V(0, y + 0.05, -1.0), BODY)
	local headAt, head = V(0, y + 0.08, -1.42), V(1.12, 0.92, 0.78)
	r.block(hj, headAt, head, emerald, nil, cut)
	r.eyes(hj, headAt, head, 0.4, 0.08)
	r.block(hj, headAt + V(0, 0.44, -0.2), Vector3.one * 0.4, venom, nil, NEON, turn(QUARTER, 0, QUARTER)) -- third eye
	for side = -1, 1, 2 do
		r.limb(
			hj,
			headAt + V(side * 0.22, -0.4, -0.3),
			headAt + V(side * 0.06, -0.56, -0.8),
			0.18,
			ruby,
			"fine"
		)
	end
	local root = headAt + V(0.24, 0.4, -0.25)
	r.antenna(hj, root, root + V(0.5, 0.75, -0.3), root + V(1.15, 0.25, -1.25), 0.11, teal)
	local aj = r.joint(K.Abdomen, V(0, y - 0.05, 0.42), BODY, { amp = 1.2 })
	r.limb(aj, V(0, y - 0.04, 0.35), V(0, y + 0.08, 1.05), 0.22, ruby)
	r.block(aj, V(0, y + 0.06, 1.3), V(0.86, 0.86, 0.6), teal, nil, cut, turn(0, 0, QUARTER))
	r.block(aj, V(0, y + 0.04, 1.8), V(1.02, 1.02, 0.55), emerald, "keep", cut, turn(0, 0, QUARTER))
	r.block(aj, V(0, y + 0.02, 2.16), V(0.94, 0.94, 0.3), r.colony, "colony", nil, turn(0, 0, QUARTER))
	r.block(aj, V(0, y - 0.02, 2.5), V(0.62, 0.62, 0.5), emerald, nil, facet, turn(0, 0, QUARTER))
	r.limb(aj, V(0, y - 0.05, 2.7), V(0, y - 0.2, 3.55), 0.14, rgb(255, 214, 120))
	r.block(aj, V(0, y - 0.21, 3.6), Vector3.one * 0.32, venom, nil, NEON, turn(QUARTER, 0, QUARTER))
	for n, w in { { -0.45, 3.3, 0.9, 0.3 }, { 0.05, 2.4, 0.72, 0.75 } } do
		for side = -1, 1, 2 do
			local hinge = V(side * 0.3, y + 0.55, w[1])
			local j =
				r.joint(K.Wing, hinge, BODY, { side = side, amp = 0.55, rate = 46, phase = (n - 1) * 0.6 })
			local at = turn(0, -side * w[4], 0) * turn(0, 0, side * 0.22)
			r.block(
				j,
				hinge + at * V(side * w[2] * 0.47, 0, 0),
				V(w[2], 0.07, w[3]),
				rgb(130, 210, 246),
				if n == 1 then "keep" else nil,
				{ transparency = 0.3 },
				at
			)
			if n == 1 then
				r.block(
					j,
					hinge + at * V(side * w[2] * 0.45, 0.01, -w[3] * 0.44),
					V(w[2] * 0.92, 0.12, 0.13),
					emerald,
					"fine",
					nil,
					at
				)
			end
		end
	end
	r.dangle({ V(0.36, y - 0.4, -0.75), V(0.36, y - 0.4, -0.3), V(0.36, y - 0.4, 0.12) }, 1.15, 0.2, ruby)
	return r.finish(2.6, 0.9, 0.4)
end

-- No sting, but a whip as long as itself, two tanks of acid at its root and claws like doors.
local function whip(r: R)
	local plum, dark, rust = rgb(92, 48, 66), rgb(52, 36, 50), rgb(178, 84, 58)
	local acid = rgb(176, 255, 74)
	local y = 1.05
	local face, front = V(0, y, -0.75), V(1.5, 0.78, 1.7)
	r.block(BODY, face, front, plum, "keep", BIG)
	r.block(BODY, face + V(0, 0.44, 0.15), V(1.0, 0.2, 1.1), rust)
	r.eyes(BODY, face, front, 0.34, 0.14)
	-- broad plates down the back
	for i, z in { 0.4, 1.05, 1.7 } do
		local w = 1.95 - math.abs(i - 1.6) * 0.22
		local own = i == 2
		r.block(
			BODY,
			V(0, y + 0.05 + (i % 2) * 0.05, z),
			V(w, 0.86, 0.7),
			if own then r.colony else plum,
			if own then "colony" else nil,
			BIG
		)
	end
	for side = -1, 1, 2 do
		r.block(
			BODY,
			V(side * 0.52, y + 0.28, 2.2),
			V(0.62, 0.62, 0.62),
			acid,
			nil,
			NEON,
			turn(0.3, 0, QUARTER)
		)
		-- great toothed claws, held like a boxer's fists
		local shoulder, elbow = V(side * 0.6, y, -1.35), V(side * 1.55, y + 0.3, -1.95)
		local arm = r.joint(K.Arm, shoulder, BODY, { side = side, amp = 0.16, phase = side })
		r.limb(arm, shoulder, elbow, 0.46, plum, nil, BIG)
		r.block(arm, elbow + V(-side * 0.06, 0.02, -0.55), V(1.05, 0.84, 1.15), dark, "keep", BIG)
		r.block(arm, elbow + V(-side * 0.06, 0.46, -0.5), V(0.7, 0.16, 0.8), r.colony)
		r.limb(arm, elbow + V(side * 0.3, 0, -1.0), elbow + V(side * 0.02, 0, -1.95), 0.34, rust)
		local hinge = elbow + V(-side * 0.4, 0, -1.0)
		local finger = r.joint(K.Jaw, hinge, arm, { side = -side, amp = 1.1 })
		r.limb(finger, hinge, hinge + V(side * 0.02, 0, -0.75), 0.3, rust)
	end
	-- the first pair of legs has become a pair of feelers
	local root = V(0.62, y + 0.2, -1.2)
	r.antenna(BODY, root, root + V(1.15, 1.15, -0.5), root + V(2.0, -0.4, -2.5), 0.15, rust)
	-- the whip: four links that crack one after the other
	local links = { V(0, y + 0.1, 2.0), V(0, 1.95, 2.95), V(0, 3.15, 3.3), V(0, 4.35, 2.95), V(0, 5.25, 2.1) }
	local parent = BODY
	for i = 1, 4 do
		local j = r.joint(K.Arm, links[i], parent, { amp = 0.5 - i * 0.03, phase = (i - 1) * 0.33 })
		r.limb(j, links[i], links[i + 1], 0.42 - i * 0.07, if i % 2 == 1 then dark else rust, nil, BIG)
		parent = j
	end
	r.block(parent, links[5], Vector3.one * 0.44, acid, nil, NEON, turn(QUARTER, 0, QUARTER))
	r.limb(BODY, links[1], links[4], 0.4, dark, "only")
	for i, z in { -0.55, 0.1, 0.8 } do
		r.leg({
			hip = V(0.7, y - 0.05, z),
			knee = V(1.6, 1.95, z + (i - 1.7) * 0.4),
			foot = V(if i == 2 then 2.5 else 2.2, 0, ({ -1.15, 0.3, 1.95 })[i]),
			thick = 0.27,
			color = rust,
			shin = dark,
			pointed = true,
			phase = if i % 2 == 1 then 0 else 0.5,
		})
	end
	return r.finish(3, 0.6, 0.06, { bob = 0.12 })
end

-- A scarab in midnight blue and gold that has rolled the moon all the way here.
local function roller(r: R)
	local navy, deep = rgb(54, 62, 128), rgb(34, 38, 82)
	local gold = rgb(246, 190, 74)
	local shell: Kit.Look = { shadow = true, reflectance = 0.08 }
	local y = 1.55
	r.block(BODY, V(0, y - 0.1, 1.75), V(2.5, 1.2, 2.7), navy, "keep", shell)
	r.block(BODY, V(0, y + 0.55, 1.75), V(2.0, 0.8, 2.1), Kit.shade(navy, 0.1), nil, shell)
	r.block(BODY, V(0, y + 0.55, 1.75), V(0.5, 1.02, 2.5), r.colony, "colony")
	r.block(BODY, V(0, y, 0.42), V(2.1, 1.35, 0.7), deep, nil, shell)
	r.block(BODY, V(0, y + 0.02, 0.06), V(1.7, 1.12, 0.3), gold, nil, { reflectance = 0.15 })
	for i, p in { V(0.72, 0.98, 1.2), V(-0.66, 0.98, 1.75), V(0.62, 0.98, 2.4) } do -- stars
		r.block(
			BODY,
			V(p.X, y + p.Y, p.Z),
			V(0.26, 0.14, 0.26),
			MOON,
			if i > 1 then "fine" else nil,
			NEON,
			turn(0, QUARTER, 0)
		)
	end
	-- a shovel of a head with a crescent of gold
	local hj = r.joint(K.Head, V(0, y + 0.1, 0), BODY)
	local headAt, head = V(0, y + 0.3, -0.42), V(1.5, 0.9, 0.9)
	r.block(hj, headAt, head, navy, nil, shell)
	r.eyes(hj, headAt, head, 0.38, 0.1)
	for side = -1, 1, 2 do
		local base = headAt + V(side * 0.3, 0.4, 0.05)
		local bend = headAt + V(side * 0.98, 1.0, 0.1)
		r.limb(hj, base, bend, 0.34, gold, nil, { reflectance = 0.15, shadow = true })
		r.limb(
			hj,
			bend - V(side * 0.05, 0.05, 0),
			headAt + V(side * 0.72, 1.95, -0.1),
			0.25,
			gold,
			nil,
			{ reflectance = 0.15 }
		)
	end
	-- the moon stands on the ground by itself; walking and pushing roll it
	local centre, wide = V(0, 1.5, -2.35), 3.0
	local orb = r.joint(K.Orb, centre, ROOT, { amp = wide / 2 })
	r.egg(
		orb,
		centre,
		Vector3.one * wide,
		rgb(255, 236, 176),
		"keep",
		{ material = Enum.Material.Neon, shadow = true }
	)
	for i, d in
		{
			V(0.5, 0.75, -0.4),
			V(-0.7, 0.2, -0.65),
			V(0.15, -0.8, -0.55),
			V(-0.3, 0.6, 0.75),
			V(0.6, -0.4, 0.7),
		}
	do
		local out = d.Unit
		r.egg(
			orb,
			centre + out * (wide * 0.44),
			V(1.3 - i % 3 * 0.25, 1.3 - i % 3 * 0.25, 0.4),
			rgb(214, 176, 116),
			nil,
			nil,
			CFrame.lookAt(Vector3.zero, out)
		)
	end
	for side = -1, 1, 2 do
		-- arms round the moon
		local shoulder, elbow = V(side * 0.85, y, 0.1), V(side * 1.75, y + 1.15, -0.75)
		local arm = r.joint(K.Arm, shoulder, BODY, { side = side, amp = 0.5, phase = side })
		r.limb(arm, shoulder, elbow, 0.42, navy, nil, BIG)
		r.limb(arm, elbow - V(0, 0.08, -0.04), V(side * 1.25, y + 0.75, -1.75), 0.32, deep)
		r.block(arm, V(side * 1.2, y + 0.76, -1.85), V(0.3, 0.5, 0.42), gold, "fine")
	end
	for i, l in
		{
			{ V(0.95, y - 0.4, 1.0), V(2.0, 2.2, 0.85), V(2.6, 0, 0.3) },
			{ V(0.95, y - 0.4, 2.2), V(2.0, 2.2, 2.7), V(2.5, 0, 3.6) },
		}
	do
		r.leg({
			hip = l[1],
			knee = l[2],
			foot = l[3],
			thick = 0.4,
			color = navy,
			shin = deep,
			toe = gold,
			phase = if i == 1 then 0 else 0.5,
		})
	end
	return r.finish(3.4, 0.9, 0.05, { bob = 0.24, roll = 0.04 })
end

return {
	builders = {
		bolas = bolas,
		assassin = assassin,
		vampire = vampire,
		jewel = jewel,
		whip = whip,
		roller = roller,
	} :: { [string]: (R) -> Pose.Rig },
}
