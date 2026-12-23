--!strict
-- Winged ant, wasps, bees, lacewing, dragonfly and moth, all built from blocks and thin panels. Wings carry the
-- silhouette; the colony colour sits on the back, seen from above.
local Kit = require(script.Parent.Parent.Kit)
local Formicids = require(script.Parent.Formicids)
local Pose = require(script.Parent.Pose)
local Rigger = require(script.Parent.Rigger)
local K, BODY = Pose.Kind, Rigger.BODY
local V, rgb, turn = Vector3.new, Kit.rgb, CFrame.Angles
type R = Rigger.Rigger

local INK = Rigger.INK
local NEON: Kit.Look = { material = Enum.Material.Neon }

type Wing = {
	root: Vector3, -- right side; mirrored
	span: number,
	chord: number,
	sweep: number, -- radians back
	rise: number, -- radians up at rest
	color: Color3,
	amp: number,
	rate: number,
	phase: number?,
	clear: number?, -- transparency
	far: Rigger.Far?,
	spar: Color3?, -- stiff leading edge
}
local function wings(r: R, w: Wing)
	for side = -1, 1, 2 do
		local root = V(side * w.root.X, w.root.Y, w.root.Z)
		local j = r.joint(K.Wing, root, BODY, { side = side, amp = w.amp, rate = w.rate, phase = w.phase })
		local at = turn(0, -side * w.sweep, 0) * turn(0, 0, side * w.rise)
		r.block(
			j,
			root + at * V(side * w.span * 0.46, 0, 0),
			V(w.span, 0.07, w.chord * 0.86),
			w.color,
			w.far,
			{ transparency = w.clear or 0 },
			at
		)
		if w.spar then
			r.block(
				j,
				root + at * V(side * w.span * 0.43, 0.01, -w.chord * 0.42),
				V(w.span * 0.92, 0.12, w.chord * 0.13),
				w.spar,
				"fine",
				nil,
				at
			)
		end
	end
end

local function alate(r: R)
	Formicids.ant(r, {
		color = rgb(150, 86, 58),
		jaw = 0,
		head = V(1.2, 1.05, 1.05),
		abdomen = V(1.25, 1.1, 1.6),
	})
	wings(r, {
		root = V(0.25, 1.8, -0.2),
		span = 3.2,
		chord = 1.25,
		sweep = 0.45,
		rise = 0.14,
		color = rgb(255, 236, 196),
		clear = 0.2,
		amp = 0.55,
		rate = 40,
		far = "keep",
		spar = rgb(214, 158, 96),
	})
	return r.finish(3.2, 0.4, 0.2)
end

local function wasp(o: {
	main: Color3,
	dark: Color3,
	fat: number,
	wing: Color3,
	queen: boolean?,
})
	return function(r: R)
		local f = o.fat
		local y = 1.45
		local grain: Kit.Look = { shadow = true, material = Rigger.GRAIN }
		r.block(BODY, V(0, y, -0.36), V(0.98 * f, 0.94 * f, 1.27), o.dark, "keep", { shadow = true })
		-- the colony's collar
		r.block(BODY, V(0, y + 0.05, -0.5), V(1.1 * f, 1.1 * f, 0.44), r.colony)
		local hj = r.joint(K.Head, V(0, y, -0.9), BODY)
		local headAt, head = V(0, y + 0.02, -1.36), V(1.22 * f, 1.02 * f, 0.84)
		r.block(hj, headAt, head, o.main, nil, grain)
		r.eyes(hj, headAt, head, 0.4 * f, 0.1)
		r.block(
			hj,
			headAt + V(0, -head.Y * 0.34, -0.44),
			V(0.56 * f, 0.28, 0.16),
			Kit.shade(o.main, 0.45),
			"fine"
		)
		local root = V(0.25, y + 0.45, -1.65)
		r.antenna(hj, root, root + V(0.3, 0.5, -0.15), root + V(0.6, 0.35, -0.9), 0.13, o.dark)
		-- pinched waist, a stack of striped blocks, long sting
		local pivot = V(0, y - 0.05, 0.4)
		local aj = r.joint(K.Abdomen, pivot, BODY, { amp = 1.25 })
		r.limb(aj, V(0, y, 0.2), V(0, y - 0.05, 0.8), 0.26, o.dark)
		r.block(aj, V(0, y - 0.1, 0.98), V(0.92 * f, 0.88 * f, 0.5), o.main, nil, grain)
		r.block(aj, V(0, y - 0.1, 1.36), V(1.18 * f, 1.14 * f, 0.36), o.dark)
		r.block(aj, V(0, y - 0.1, 1.74), V(1.24 * f, 1.2 * f, 0.5), o.main, nil, grain)
		r.block(aj, V(0, y - 0.1, 1.05), V(1.1 * f, 1.06 * f, 1.9), o.main, "only", grain)
		r.block(aj, V(0, y - 0.1, 2.1), V(1.16 * f, 1.12 * f, 0.34), r.colony, "colony")
		r.block(aj, V(0, y - 0.12, 2.46), V(0.88 * f, 0.84 * f, 0.44), o.main, nil, grain)
		r.block(aj, V(0, y - 0.13, 2.78), V(0.54 * f, 0.5 * f, 0.3), o.dark)
		r.limb(aj, V(0, y - 0.14, 2.85), V(0, y - 0.25, 3.45), 0.15, Kit.shade(o.dark, 0.2))
		wings(r, {
			root = V(0.25, y + 0.5, -0.4),
			span = 3.1,
			chord = 0.95,
			sweep = 0.35,
			rise = 0.2,
			color = o.wing,
			clear = 0.25,
			amp = 0.6,
			rate = 46,
			far = "keep",
			spar = if o.queen then nil else Kit.shade(o.main, -0.3),
		})
		r.dangle(
			if o.queen
				then { V(0.35 * f, y - 0.45, -0.55), V(0.35 * f, y - 0.45, 0.05) }
				else {
					V(0.35 * f, y - 0.4, -0.65),
					V(0.35 * f, y - 0.4, -0.25),
					V(0.35 * f, y - 0.4, 0.12),
				},
			1.1,
			0.16,
			o.main
		)
		if o.queen then
			local gold = rgb(255, 206, 84)
			local top = headAt + V(0, head.Y / 2, 0)
			r.block(hj, top + V(0, 0.08, 0.02), V(0.92, 0.24, 0.72), gold, nil, { reflectance = 0.2 })
			for i = -1, 1 do
				r.block(
					hj,
					top + V(i * 0.36, if i == 0 then 0.42 else 0.32, -0.24),
					V(0.2, if i == 0 then 0.62 else 0.42, 0.18),
					gold,
					nil,
					{ reflectance = 0.2 }
				)
			end
			r.block(
				hj,
				top + V(0, 0.1, -0.38),
				V(0.24, 0.24, 0.16),
				rgb(255, 70, 110),
				nil,
				NEON,
				turn(0, 0, 0.785)
			)
			-- fur mantle
			r.block(
				BODY,
				V(0, y + 0.12, 0),
				V(1.5 * f, 1.2 * f, 0.5),
				rgb(255, 240, 206),
				nil,
				{ material = Enum.Material.Fabric }
			)
			for side = -1, 1, 2 do
				r.limb(hj, V(side * 0.34, y - 0.38, -1.7), V(side * 0.14, y - 0.5, -2.15), 0.2, o.dark)
				r.block(
					hj,
					headAt + V(side * 0.42, 0.42, -0.44),
					V(0.62, 0.16, 0.16),
					o.dark,
					nil,
					nil,
					turn(0, 0, side * 0.35)
				)
			end
			wings(r, {
				root = V(0.25, y + 0.4, 0.1),
				span = 2.3,
				chord = 0.8,
				sweep = 0.8,
				rise = 0.12,
				color = o.wing,
				clear = 0.3,
				amp = 0.6,
				rate = 46,
				phase = 0.5,
			})
		end
		return r.finish(2.6, 0.9, 0.45)
	end
end

local function bumblebee(r: R)
	local gold, ink, white = rgb(255, 200, 52), rgb(56, 46, 50), rgb(250, 244, 230)
	local fuzz: Kit.Look = { shadow = true, material = Enum.Material.Fabric }
	local soft: Kit.Look = { material = Enum.Material.Fabric }
	local y = 1.6
	r.block(BODY, V(0, y, -0.5), V(1.6, 1.45, 1.0), gold, "keep", fuzz)
	r.block(BODY, V(0, y + 0.06, 0.05), V(1.72, 1.6, 0.42), r.colony, nil, soft)
	local hj = r.joint(K.Head, V(0, y - 0.05, -1.0), BODY)
	local headAt, head = V(0, y - 0.08, -1.42), V(1.25, 1.1, 0.8)
	r.block(hj, headAt, head, ink, nil, fuzz)
	r.block(hj, headAt + V(0, -0.1, -0.42), V(0.46, 0.7, 0.12), gold)
	r.eyes(hj, headAt, head, 0.38, 0.14)
	local aj = r.joint(K.Abdomen, V(0, y, 0.2), BODY, { amp = 0.9 })
	r.block(aj, V(0, y - 0.05, 0.62), V(1.95, 1.8, 0.62), ink, "colony", fuzz)
	r.block(aj, V(0, y - 0.05, 1.18), V(2.05, 1.9, 0.56), gold, "keep", soft)
	r.block(aj, V(0, y - 0.05, 1.7), V(1.85, 1.7, 0.5), ink, nil, soft)
	r.block(aj, V(0, y - 0.08, 2.12), V(1.35, 1.25, 0.42), white, nil, soft)
	r.block(aj, V(0, y - 0.1, 2.42), V(0.24, 0.24, 0.4), ink)
	local root = V(0.3, y + 0.42, -1.7)
	r.antenna(hj, root, root + V(0.25, 0.42, -0.1), root + V(0.5, 0.3, -0.7), 0.14, ink)
	r.dangle({ V(0.55, y - 0.62, -0.7), V(0.55, y - 0.62, -0.25), V(0.55, y - 0.62, 0.2) }, 0.85, 0.2, ink)
	wings(r, {
		root = V(0.45, y + 0.75, -0.35),
		span = 2.7,
		chord = 1.15,
		sweep = 0.3,
		rise = 0.3,
		color = rgb(236, 244, 250),
		clear = 0.25,
		amp = 0.65,
		rate = 50,
		far = "keep",
		spar = ink,
	})
	return r.finish(2.4, 0.9, 0.35)
end

-- A flying nurse: pale green, golden eyes, great veiled wings and a glowing drop of tonic at the tail.
local function lacewing(r: R)
	local green, pale = rgb(136, 206, 96), rgb(206, 240, 176)
	local y = 1.6
	r.block(BODY, V(0, y, -0.45), V(0.88, 0.88, 1.25), green, nil, { shadow = true })
	r.block(BODY, V(0, y + 0.06, -0.5), V(1.0, 1.05, 0.6), r.colony, "keep")
	local hj = r.joint(K.Head, V(0, y, -1.05), BODY)
	local headAt, head = V(0, y + 0.04, -1.42), V(1.05, 0.88, 0.76)
	r.block(hj, headAt, head, pale)
	r.eyes(hj, headAt, head, 0.42, 0.06)
	local aj = r.joint(K.Abdomen, V(0, y, 0.2), BODY, { amp = 0.35 })
	r.limb(aj, V(0, y, 0), V(0, y + 0.08, 1.3), 0.56, green, "keep", { shadow = true })
	r.limb(
		aj,
		V(0, y + 0.08, 1.25),
		V(0, y + 0.15, 2.5),
		0.42,
		Kit.shade(green, -0.12),
		nil,
		{ shadow = true }
	)
	r.limb(aj, V(0, y + 0.08, 1.15), V(0, y + 0.09, 1.4), 0.66, pale)
	r.block(aj, V(0, y + 0.18, 2.75), V(0.76, 0.76, 0.76), rgb(120, 255, 170), nil, NEON, turn(0, 0, 0.785))
	local root = V(0.25, y + 0.42, -1.7)
	r.antenna(hj, root, root + V(0.35, 0.6, -0.2), root + V(0.85, 0.7, -1.3), 0.1, green)
	r.dangle({ V(0.25, y - 0.35, -0.8), V(0.25, y - 0.35, -0.2) }, 0.9, 0.12, green)
	for i, w in { { -0.7, 4.1, 1.7, 0.1, 0 }, { 0, 3.5, 1.6, 0.5, 0.9 } } do
		wings(r, {
			root = V(0.25, y + 0.42, w[1]),
			span = w[2],
			chord = w[3],
			sweep = w[4],
			rise = 0.2,
			color = if i == 1 then rgb(214, 255, 214) else rgb(190, 246, 214),
			clear = 0.3,
			amp = 0.5,
			rate = 22,
			phase = w[5],
			far = if i == 1 then "keep" else nil,
			spar = green,
		})
	end
	return r.finish(2.6, 0.3, 0.1)
end

local function dragonfly(r: R)
	local teal, navy = rgb(32, 158, 172), rgb(38, 74, 116)
	local y = 1.5
	r.block(BODY, V(0, y, -0.55), V(0.98, 0.98, 1.4), teal, "keep", { shadow = true })
	r.block(BODY, V(0, y + 0.1, -0.5), V(0.62, 1.0, 1.54), r.colony)
	local hj = r.joint(K.Head, V(0, y, -1.25), BODY)
	local headAt, head = V(0, y + 0.02, -1.6), V(0.86, 0.8, 0.7)
	r.block(hj, headAt, head, navy)
	r.block(hj, headAt + V(0, -0.22, -0.36), V(0.44, 0.26, 0.14), rgb(150, 226, 226))
	for side = -1, 1, 2 do -- great wraparound eyes
		r.block(hj, headAt + V(side * 0.46, 0.16, -0.12), V(0.56, 0.66, 0.66), rgb(64, 208, 206))
		r.block(hj, headAt + V(side * 0.52, 0.16, -0.32), V(0.38, 0.4, 0.36), INK)
		r.block(hj, headAt + V(side * 0.58, 0.27, -0.46), V(0.15, 0.15, 0.14), Rigger.EYE, "fine")
	end
	local aj = r.joint(K.Abdomen, V(0, y, 0.2), BODY, { amp = 0.25 })
	r.limb(aj, V(0, y, 0.1), V(0, y + 0.1, 2.0), 0.46, teal, "keep", { shadow = true })
	local tip = r.joint(K.Abdomen, V(0, y + 0.1, 2.0), aj, { amp = 0.3 })
	r.limb(tip, V(0, y + 0.1, 1.95), V(0, y + 0.2, 3.7), 0.38, navy, "colony", { shadow = true })
	r.limb(aj, V(0, y + 0.03, 0.75), V(0, y + 0.06, 1.25), 0.56, r.colony)
	r.limb(tip, V(0, y + 0.13, 2.3), V(0, y + 0.15, 2.65), 0.48, r.colony)
	r.limb(tip, V(0, y + 0.16, 3), V(0, y + 0.18, 3.25), 0.46, teal)
	r.block(tip, V(0, y + 0.2, 3.78), V(0.72, 0.18, 0.44), navy)
	for i, w in { { -0.85, 4.1, 0.85, -0.12, 0 }, { -0.1, 3.7, 1.05, 0.2, 1.8 } } do
		wings(r, {
			root = V(0.25, y + 0.45, w[1]),
			span = w[2],
			chord = w[3],
			sweep = w[4],
			rise = if i == 1 then 0.12 else 0.06,
			color = rgb(206, 240, 250),
			clear = 0.3,
			amp = 0.34,
			rate = 38,
			phase = w[5],
			far = if i == 1 then "keep" else nil,
			spar = navy,
		})
	end
	r.dangle({ V(0.25, y - 0.4, -0.95), V(0.25, y - 0.4, -0.45) }, 0.9, 0.13, navy)
	return r.finish(2.6, 0.5, 0.1)
end

local function moth(r: R)
	local plum = rgb(132, 82, 74)
	local cream = rgb(246, 226, 190)
	local fuzz = Enum.Material.Fabric
	local y = 1.5
	r.block(BODY, V(0, y, -0.3), V(1.35, 1.2, 1.2), cream, nil, { shadow = true, material = fuzz })
	r.block(BODY, V(0, y + 0.06, -0.78), V(1.5, 1.36, 0.5), r.colony, nil, { material = fuzz })
	local hj = r.joint(K.Head, V(0, y, -1.0), BODY)
	local headAt, head = V(0, y, -1.4), V(1.15, 1.0, 0.8)
	r.block(hj, headAt, head, cream, nil, { material = fuzz })
	r.eyes(hj, headAt, head, 0.4, 0.06)
	for side = -1, 1, 2 do -- comb antennae: a rib with a broad vane
		local root = V(side * 0.3, y + 0.45, -1.65)
		local a = r.joint(K.Antenna, root, hj, { side = side, phase = side })
		local dir = V(side * 0.6, 0.55, -0.5)
		local face = CFrame.lookAt(Vector3.zero, dir)
		r.block(a, root + dir, V(0.46, 0.1, 1.6), rgb(232, 170, 94), nil, nil, face)
		r.block(a, root + dir * 0.95, V(0.12, 0.18, 1.8), plum, "fine", nil, face)
	end
	local aj = r.joint(K.Abdomen, V(0, y, 0.2), BODY, { amp = 0.4 })
	r.block(aj, V(0, y - 0.05, 0.62), V(1.1, 1.05, 0.7), plum, "colony", { shadow = true, material = fuzz })
	r.block(aj, V(0, y - 0.05, 1.08), V(1.16, 1.1, 0.3), cream)
	r.block(aj, V(0, y - 0.05, 1.45), V(1.0, 0.95, 0.5), plum, nil, { shadow = true, material = fuzz })
	r.block(aj, V(0, y - 0.05, 1.8), V(0.94, 0.88, 0.26), cream)
	r.block(aj, V(0, y - 0.05, 2.1), V(0.68, 0.64, 0.42), plum, nil, { material = fuzz })
	-- broad painted wings in two panels each: dark forewing, pale hindwing, colony eye-spots
	local spec = {
		{
			at = V(0.4, y + 0.35, -0.45),
			span = 3.9,
			chord = 2.1,
			sweep = -0.1,
			color = plum,
			eye = 1.1,
			phase = 0,
		},
		{
			at = V(0.4, y + 0.22, 0.35),
			span = 2.7,
			chord = 1.9,
			sweep = 0.55,
			color = rgb(228, 142, 90),
			eye = 0.9,
			phase = -0.35,
		},
	}
	for n, w in spec do
		for side = -1, 1, 2 do
			local root = V(side * w.at.X, w.at.Y, w.at.Z)
			local j = r.joint(K.Wing, root, BODY, { side = side, amp = 0.62, rate = 9, phase = w.phase })
			local at = turn(0, -side * w.sweep, 0) * turn(0, 0, side * 0.12)
			local function on(x: number, z: number?): Vector3
				return root + at * V(side * w.span * x, 0, z or 0)
			end
			r.block(
				j,
				on(0.52, 0.1),
				V(w.span * 0.86, 0.12, w.chord),
				w.color,
				if n == 1 then "keep" else nil,
				{ shadow = true },
				at
			)
			if n == 1 then -- pale scalloped margin
				r.block(j, on(0.98, 0.1), V(w.span * 0.12, 0.15, w.chord * 0.72), cream, "fine", nil, at)
			end
			r.block(j, on(0.62), V(w.eye * 1.35, 0.18, w.eye * 1.35), cream, nil, nil, at)
			r.block(j, on(0.62), V(w.eye, 0.24, w.eye), r.colony, if n == 1 then "keep" else nil, nil, at)
			if n == 1 then
				r.block(j, on(0.62), V(w.eye * 0.45, 0.3, w.eye * 0.45), INK, nil, nil, at)
			end
		end
	end
	return r.finish(2.6, 0.4, 0.2)
end

return {
	builders = {
		alate = alate,
		wasp = wasp({ main = rgb(255, 206, 54), dark = rgb(58, 48, 52), fat = 1, wing = rgb(250, 236, 210) }),
		hornet = wasp({
			main = rgb(238, 130, 42),
			dark = rgb(92, 46, 40),
			fat = 1.22,
			wing = rgb(230, 180, 122),
		}),
		boss_wasp_queen = wasp({
			main = rgb(255, 182, 40),
			dark = rgb(64, 38, 54),
			fat = 1.2,
			wing = rgb(255, 220, 160),
			queen = true,
		}),
		dragonfly = dragonfly,
		bumblebee = bumblebee,
		lacewing = lacewing,
		moth = moth,
	} :: { [string]: (R) -> Pose.Rig },
}
