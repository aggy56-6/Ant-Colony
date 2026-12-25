--!strict
-- What prestige hatches: the ashwing, the phoenix ant and the umbra knight. Charcoal, ember and gold, sharp-edged, and
-- each with one thing no other creature wears: feathers of coal that end in fire, a train of three plumes, and a dark
-- sun that turns behind the shoulders.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Pose)
local Rigger = require(script.Parent.Rigger)
local K, BODY = Pose.Kind, Rigger.BODY
local V, rgb, turn = Vector3.new, Kit.rgb, CFrame.Angles
type R = Rigger.Rigger

local COAL, SOOT = rgb(52, 44, 50), rgb(92, 78, 82)
local EMBER, FLAME, GLINT = rgb(255, 88, 18), rgb(255, 156, 30), rgb(255, 226, 120)
local GOLD = rgb(250, 194, 66)
local NEON: Kit.Look = { material = Enum.Material.Neon }
local BIG: Kit.Look = { shadow = true }
local METAL: Kit.Look = { reflectance = 0.15 }
local QUARTER = math.pi / 4

-- A lantern eye with a dark slit in each front corner of the head.
local function lamps(r: R, joint: number, headAt: Vector3, head: Vector3, size: number, color: Color3)
	for side = -1, 1, 2 do
		local at = headAt + V(side * (head.X / 2 - size * 0.36), head.Y * 0.1, -head.Z / 2 + size * 0.34)
		r.block(joint, at, V(size, size * 0.8, size), color, nil, NEON, turn(0, 0, side * 0.3))
		r.block(
			joint,
			at + V(side * 0.03, 0, -size * 0.3),
			V(size * 0.3, size * 0.6, size * 0.5),
			Rigger.INK,
			"fine"
		)
	end
end

type Feather = { at: number, long: number, wide: number, lean: number, color: Color3, tip: Color3 }
-- One wing: a bar along its front edge and feathers behind it, each fanned out further than the last and ending in fire.
local function wing(
	r: R,
	side: number,
	root: Vector3,
	span: number,
	bar: Color3,
	rise: number,
	rate: number,
	amp: number,
	feathers: { Feather }
)
	local j = r.joint(K.Wing, root, BODY, { side = side, amp = amp, rate = rate })
	local at = turn(0, side * 0.12, 0) * turn(0, 0, side * rise)
	r.block(j, root + at * V(side * span / 2, 0, 0), V(span, 0.24, 0.36), bar, "keep", BIG, at)
	for i, f in feathers do
		local lie = at * turn(0, side * f.lean, 0)
		local from = root + at * V(side * f.at, -0.05 - i * 0.035, 0.05)
		r.block(j, from + lie * V(0, 0, f.long / 2), V(f.wide, 0.13, f.long), f.color, nil, BIG, lie)
		r.block(
			j,
			from + lie * V(0, 0.03, f.long),
			V(f.wide * 0.72, 0.17, f.wide * 0.72),
			f.tip,
			nil,
			NEON,
			lie * turn(0, QUARTER, 0)
		)
	end
end

-- A lean ant burnt black, still glowing in the joints.
local function ashwing(r: R)
	local y = 1.5
	r.block(BODY, V(0, y, -0.35), V(1.0, 0.95, 1.25), COAL, "keep", BIG)
	r.block(BODY, V(0, y + 0.03, 0.1), V(1.1, 1.05, 0.2), EMBER, nil, NEON)
	r.block(BODY, V(0, y + 0.52, -0.42), V(0.74, 0.24, 0.8), r.colony, "colony", BIG)
	local hj = r.joint(K.Head, V(0, y + 0.05, -0.95), BODY)
	local headAt, head = V(0, y + 0.1, -1.4), V(1.04, 0.8, 0.9)
	r.block(hj, headAt, head, COAL, nil, BIG)
	lamps(r, hj, headAt, head, 0.38, FLAME)
	r.block(hj, headAt + V(0, -0.24, -0.46), V(0.5, 0.28, 0.34), SOOT)
	for side = -1, 1, 2 do -- horns swept back, still hot at the ends
		local base, bend = headAt + V(side * 0.34, 0.3, 0.1), headAt + V(side * 0.62, 0.72, 0.6)
		r.limb(hj, base, bend, 0.24, SOOT)
		r.limb(
			hj,
			bend - V(side * 0.03, 0.05, 0.05),
			headAt + V(side * 0.6, 0.92, 1.15),
			0.16,
			EMBER,
			nil,
			NEON
		)
	end
	local aj = r.joint(K.Abdomen, V(0, y, 0.3), BODY, { amp = 0.5 })
	r.block(aj, V(0, y - 0.02, 0.58), V(0.86, 0.8, 0.72), COAL, nil, BIG)
	r.block(aj, V(0, y - 0.04, 1.02), V(0.72, 0.68, 0.24), EMBER, nil, NEON)
	r.block(aj, V(0, y - 0.05, 1.42), V(0.74, 0.7, 0.62), COAL, "keep", BIG)
	for i = -1, 1 do -- a swallow's tail
		local lie = turn(0.06, i * 0.42, 0)
		r.block(
			aj,
			V(0, y - 0.02 - math.abs(i) * 0.05, 1.6) + lie * V(0, 0, 0.7),
			V(0.36, 0.12, if i == 0 then 1.1 else 1.5),
			if i == 0 then EMBER else SOOT,
			nil,
			if i == 0 then NEON else nil,
			lie
		)
	end
	for side = -1, 1, 2 do
		wing(r, side, V(side * 0.42, y + 0.34, -0.55), 3.1, SOOT, 0.2, 15, 0.6, {
			{ at = 0.72, long = 1.6, wide = 1.2, lean = 0.02, color = COAL, tip = FLAME },
			{ at = 1.68, long = 2.1, wide = 1.15, lean = 0.16, color = SOOT, tip = EMBER },
			{ at = 2.65, long = 2.45, wide = 1.05, lean = 0.36, color = COAL, tip = EMBER },
		})
	end
	r.dangle({ V(0.3, y - 0.4, -0.55) }, 0.8, 0.16, SOOT)
	return r.finish(2.6, 0.9, 0.35)
end

-- Red and gold, with a flame for a crest and a train as long as the rest of it.
local function phoenix(r: R)
	local red, wine = rgb(222, 48, 44), rgb(156, 30, 52)
	local y = 1.6
	r.block(BODY, V(0, y, -0.3), V(1.2, 1.2, 1.4), red, "keep", BIG)
	r.block(BODY, V(0, y - 0.08, -0.72), V(1.32, 0.86, 0.7), GOLD, nil, METAL) -- breastplate
	r.block(BODY, V(0, y + 0.62, -0.2), V(0.8, 0.26, 1.0), r.colony, "colony", BIG)
	local hj = r.joint(K.Head, V(0, y + 0.3, -1.0), BODY)
	local headAt, head = V(0, y + 0.48, -1.45), V(1.12, 0.92, 0.92)
	r.block(hj, headAt, head, red, nil, BIG)
	r.eyes(hj, headAt, head, 0.38, 0.08)
	for side = -1, 1, 2 do
		r.limb(
			hj,
			headAt + V(side * 0.26, -0.34, -0.36),
			headAt + V(side * 0.08, -0.5, -0.86),
			0.22,
			GOLD,
			nil,
			METAL
		)
	end
	-- the crest: three tongues of fire, the middle one tallest
	for i, c in { EMBER, FLAME, EMBER } do
		local x = (i - 2) * 0.4
		local lean = turn(0.55, 0, -x * 1.1)
		local tall = if i == 2 then 1.5 else 1.0
		r.block(
			hj,
			headAt + V(x, 0.38, 0.1) + lean * V(0, tall / 2, 0),
			V(0.26, tall, 0.34),
			c,
			if i == 2 then nil else "fine",
			NEON,
			lean
		)
	end
	local aj = r.joint(K.Abdomen, V(0, y, 0.4), BODY, { amp = 0.5 })
	r.block(aj, V(0, y - 0.02, 0.8), V(1.06, 1.0, 0.8), wine, nil, BIG)
	r.block(aj, V(0, y - 0.02, 1.3), V(1.16, 1.1, 0.28), GOLD, nil, METAL)
	r.block(aj, V(0, y - 0.04, 1.66), V(0.86, 0.82, 0.5), red, "keep", BIG)
	for i = -1, 1 do
		local root = V(i * 0.24, y + 0.06 - math.abs(i) * 0.08, 1.8)
		local plume = r.joint(K.Sway, root, aj, { amp = 0.1, phase = i * 1.3 })
		local lie = turn(0.14, i * 0.3, 0)
		local long = if i == 0 then 3.4 else 2.7
		r.block(
			plume,
			root + lie * V(0, 0, long / 2),
			V(0.42, 0.13, long),
			if i == 0 then red else wine,
			nil,
			BIG,
			lie
		)
		r.block(
			plume,
			root + lie * V(0, 0.035, long),
			V(0.78, 0.17, 0.78),
			if i == 0 then GLINT else FLAME,
			nil,
			NEON,
			lie * turn(0, QUARTER, 0)
		)
	end
	for side = -1, 1, 2 do
		wing(r, side, V(side * 0.5, y + 0.42, -0.6), 3.5, GOLD, 0.24, 10, 0.55, {
			{ at = 0.8, long = 1.8, wide = 1.35, lean = 0.02, color = wine, tip = FLAME },
			{ at = 1.88, long = 2.45, wide = 1.3, lean = 0.15, color = red, tip = FLAME },
			{ at = 2.98, long = 2.85, wide = 1.15, lean = 0.34, color = red, tip = GLINT },
		})
	end
	r.dangle({ V(0.36, y - 0.5, -0.5) }, 0.95, 0.18, GOLD)
	return r.finish(2.6, 0.9, 0.35)
end

-- A black-armoured giant with a crescent in each hand and an eclipse for a halo.
local function umbra(r: R)
	local night, steel = rgb(34, 30, 46), rgb(66, 58, 88)
	local plate: Kit.Look = { shadow = true, reflectance = 0.1 }
	local y = 1.55
	local chest, size = V(0, y + 0.1, -0.35), V(1.75, 1.35, 1.5)
	r.block(BODY, chest, size, night, "keep", plate)
	r.block(BODY, chest + V(0, 0.02, -0.68), V(1.2, 0.9, 0.3), GOLD, nil, METAL)
	r.block(BODY, chest + V(0, 0.06, -0.82), V(0.46, 0.46, 0.16), FLAME, nil, NEON, turn(0, 0, QUARTER))
	for side = -1, 1, 2 do -- shoulders like roofs
		r.block(
			BODY,
			V(side * 0.98, y + 0.72, -0.5),
			V(0.86, 0.34, 1.1),
			steel,
			nil,
			plate,
			turn(0, 0, side * -0.3)
		)
	end
	local hj = r.joint(K.Head, V(0, y + 0.55, -0.95), BODY)
	local headAt, head = V(0, y + 0.8, -1.42), V(1.14, 1.0, 1.0)
	r.block(hj, headAt, head, night, nil, plate)
	r.block(hj, headAt + V(0, 0.06, -0.47), V(0.92, 0.2, 0.16), FLAME, nil, NEON) -- the slit of its helmet
	r.block(hj, headAt + V(0, 0.58, 0.12), V(0.26, 0.5, 1.2), r.colony, "colony", BIG)
	local aj = r.joint(K.Abdomen, V(0, y, 0.45), BODY, { amp = 0.2 })
	r.block(aj, V(0, y + 0.1, 1.14), V(1.9, 1.3, 1.64), steel, nil, plate)
	r.block(aj, V(0, y + 0.14, 1.25), V(2.02, 1.4, 0.5), r.colony, nil, BIG)
	r.block(aj, V(0, y + 0.04, 2.15), V(1.3, 0.95, 0.7), night, "keep", plate)
	-- the dark sun
	local hub = V(0, y + 2.35, 0.55)
	local halo = r.joint(K.Halo, hub, BODY, { amp = 0.3, rate = 0.9 })
	local face = turn(math.pi / 2, 0, 0)
	r.disc(halo, CFrame.new(hub) * face, 0.2, 2.5, FLAME, nil, NEON)
	r.disc(halo, CFrame.new(hub) * face, 0.34, 2.06, night, "keep", BIG)
	for i = 0, 5 do
		local lean = turn(0, 0, i * math.pi / 3)
		r.block(
			halo,
			hub + lean * V(0, 1.55, 0),
			V(0.36, if i % 2 == 0 then 1.0 else 0.7, 0.14),
			if i % 2 == 0 then GLINT else EMBER,
			nil,
			NEON,
			lean
		)
	end
	for side = -1, 1, 2 do -- arms that end in crescents
		local shoulder, fist = V(side * 0.95, y + 0.25, -0.95), V(side * 1.75, y + 0.35, -1.7)
		local arm = r.joint(K.Arm, shoulder, BODY, { side = side, amp = 0.5, phase = side })
		r.limb(arm, shoulder, fist, 0.44, steel, nil, BIG)
		local bow = fist + V(side * 0.32, 0.12, -1.15)
		r.limb(arm, fist + V(0, 0, 0.1), bow, 0.34, GOLD, nil, METAL)
		r.limb(arm, bow - V(0, 0.02, -0.1), fist + V(-side * 0.5, 0.24, -2.0), 0.24, FLAME, nil, NEON)
	end
	r.legs({
		at = { -0.55, 0.1, 0.75 },
		foot = { -1.35, 0.25, 1.9 },
		hip = y - 0.25,
		spread = 0.8,
		knee = 1.8,
		kneeY = 2.15,
		reach = 2.2,
		thick = 0.4,
		color = steel,
		shin = night,
		toe = GOLD,
	})
	return r.finish(3.6, 1, 0.12, { bob = 0.16, roll = 0.045 })
end

return {
	builders = { ashwing = ashwing, phoenix = phoenix, umbra = umbra } :: { [string]: (R) -> Pose.Rig },
}
