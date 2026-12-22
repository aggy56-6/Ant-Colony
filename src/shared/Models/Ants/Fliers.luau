--!strict
-- Winged ant, wasps, dragonfly and moth. Wings carry the silhouette; the colony colour sits on the back, seen from above.
local Kit = require(script.Parent.Parent.Kit)
local Formicids = require(script.Parent.Formicids)
local Pose = require(script.Parent.Pose)
local Rigger = require(script.Parent.Rigger)
local K, BODY = Pose.Kind, Rigger.BODY
local V, rgb = Vector3.new, Kit.rgb
type R = Rigger.Rigger

local INK = Rigger.INK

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
}
local function wings(r: R, w: Wing)
	for side = -1, 1, 2 do
		local root = V(side * w.root.X, w.root.Y, w.root.Z)
		local j = r.joint(K.Wing, root, BODY, { side = side, amp = w.amp, rate = w.rate, phase = w.phase })
		local turn = CFrame.Angles(0, -side * w.sweep, 0) * CFrame.Angles(0, 0, side * w.rise)
		r.egg(
			j,
			root + turn * V(side * w.span * 0.46, 0, 0),
			V(w.span, 0.1, w.chord),
			w.color,
			w.far,
			{ transparency = w.clear or 0 },
			turn
		)
	end
end

local function alate(r: R)
	Formicids.ant(r, {
		color = rgb(128, 72, 50),
		jaw = 0,
		head = V(1.3, 1.15, 1.1),
		abdomen = V(1.3, 1.2, 2.0),
	})
	wings(r, {
		root = V(0.25, 1.6, -0.1),
		span = 3.2,
		chord = 1.25,
		sweep = 0.45,
		rise = 0.12,
		color = rgb(255, 236, 196),
		clear = 0.25,
		amp = 0.55,
		rate = 40,
		far = "keep",
	})
	return r.finish(2.6, 0.4, 0.2)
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
		r.egg(BODY, V(0, y, -0.35), V(1.15 * f, 1.15 * f, 1.4), o.dark, "keep", { shadow = true })
		-- the colony's collar
		r.egg(BODY, V(0, y + 0.06, -0.45), V(1.24 * f, 1.24 * f, 0.62), r.colony, nil)
		local hj = r.joint(K.Head, V(0, y, -0.95), BODY)
		r.egg(hj, V(0, y, -1.4), V(1.35 * f, 1.15 * f, 0.95), o.main, nil, { shadow = true })
		r.eyes(hj, V(0.42 * f, y + 0.24, -1.58), 0.56 * f)
		for side = -1, 1, 2 do
			local root = V(side * 0.25, y + 0.42, -1.7)
			local a = r.joint(K.Antenna, root, hj, { side = side, phase = side })
			r.taper(a, root, root + V(side * 0.6, 0.6, -0.8), 0.14, o.dark)
		end
		-- pinched waist, striped teardrop, long sting
		local pivot = V(0, y - 0.05, 0.4)
		local aj = r.joint(K.Abdomen, pivot, BODY, { amp = 1.25 })
		r.limb(aj, V(0, y, 0.2), V(0, y - 0.05, 0.85), 0.24, o.dark)
		r.egg(aj, V(0, y - 0.12, 1.75), V(1.35 * f, 1.3 * f, 2.3), o.main, "keep", { shadow = true })
		r.egg(aj, V(0, y - 0.12, 1.3), V(1.38 * f, 1.33 * f, 0.5), o.dark)
		r.egg(aj, V(0, y - 0.12, 1.85), V(1.46 * f, 1.41 * f, 0.55), r.colony, "colony")
		r.egg(aj, V(0, y - 0.12, 2.42), V(1.14 * f, 1.1 * f, 0.4), o.dark)
		r.taper(aj, V(0, y - 0.14, 2.75), V(0, y - 0.25, 3.5), 0.17, o.dark)
		wings(r, {
			root = V(0.25, y + 0.5, -0.4),
			span = 3.1,
			chord = 0.95,
			sweep = 0.35,
			rise = 0.2,
			color = o.wing,
			clear = 0.3,
			amp = 0.6,
			rate = 46,
			far = "keep",
		})
		for i, z in { -0.55, 0 } do
			local bar = r.joint(K.Femur, V(0, y - 0.35, z), BODY)
			for side = -1, 1, 2 do
				r.taper(
					bar,
					V(side * 0.3, y - 0.35, z),
					V(side * 0.75, y - 1.35, z + 0.35 + i * 0.25),
					0.17,
					o.main
				)
			end
		end
		if o.queen then
			local gold = rgb(255, 206, 84)
			r.disc(
				hj,
				CFrame.new(0, y + 0.72, -1.35) * CFrame.Angles(0.15, 0, 0),
				0.28,
				0.95,
				gold,
				nil,
				{ reflectance = 0.2 }
			)
			Kit.ring(CFrame.new(0, y + 1.0, -1.38), 5, 0.38, function(i, cf)
				r.block(
					hj,
					cf.Position,
					V(0.2, if i == 1 then 0.75 else 0.5, 0.12),
					gold,
					nil,
					{ reflectance = 0.2 },
					cf.Rotation
				)
			end)
			r.egg(
				hj,
				V(0, y + 0.76, -1.86),
				Vector3.one * 0.3,
				rgb(255, 70, 110),
				nil,
				{ material = Enum.Material.Neon }
			)
			r.egg(
				BODY,
				V(0, y + 0.1, -0.15),
				V(1.75 * f, 1.4 * f, 1.0),
				rgb(255, 240, 206),
				nil,
				{ material = Enum.Material.Fabric }
			)
			for side = -1, 1, 2 do
				r.taper(hj, V(side * 0.3, y - 0.3, -1.75), V(side * 0.12, y - 0.45, -2.25), 0.24, o.dark)
				r.taper(hj, V(side * 0.14, y + 0.34, -2.02), V(side * 0.92, y + 0.7, -1.82), 0.16, o.dark)
				r.taper(aj, V(side * 0.4, y - 0.3, 2.3), V(side * 0.7, y - 0.4, 3.0), 0.16, o.dark)
			end
			wings(r, {
				root = V(0.25, y + 0.4, 0.1),
				span = 2.3,
				chord = 0.8,
				sweep = 0.8,
				rise = 0.12,
				color = o.wing,
				clear = 0.35,
				amp = 0.6,
				rate = 46,
				phase = 0.5,
			})
		end
		return r.finish(2.6, 0.9, 0.45)
	end
end

local function bumblebee(r: R)
	local gold, ink, white = rgb(255, 196, 40), rgb(40, 34, 38), rgb(250, 244, 230)
	local fuzz: Kit.Look = { shadow = true, material = Enum.Material.Fabric }
	local y = 1.6
	r.egg(BODY, V(0, y, -0.45), V(1.9, 1.75, 1.6), gold, "keep", fuzz)
	r.egg(BODY, V(0, y + 0.06, -0.15), V(2.0, 1.9, 0.75), r.colony, nil, { material = Enum.Material.Fabric })
	local hj = r.joint(K.Head, V(0, y - 0.05, -1.1), BODY)
	r.egg(hj, V(0, y - 0.1, -1.5), V(1.4, 1.25, 0.95), ink, nil, fuzz)
	r.eyes(hj, V(0.44, y + 0.18, -1.7), 0.56)
	local aj = r.joint(K.Abdomen, V(0, y, 0.2), BODY, { amp = 0.9 })
	r.egg(aj, V(0, y - 0.05, 1.15), V(2.3, 2.15, 2.5), ink, "colony", fuzz)
	r.egg(aj, V(0, y - 0.05, 1.05), V(2.4, 2.25, 0.8), gold, nil, { material = Enum.Material.Fabric })
	r.egg(aj, V(0, y - 0.08, 2.05), V(1.75, 1.65, 1.0), white, nil, { material = Enum.Material.Fabric })
	for side = -1, 1, 2 do
		local root = V(side * 0.3, y + 0.4, -1.75)
		local a = r.joint(K.Antenna, root, hj, { side = side, phase = side })
		r.taper(a, root, root + V(side * 0.5, 0.5, -0.6), 0.16, ink)
	end
	for _, z in { -0.6, 0.1 } do
		local bar = r.joint(K.Femur, V(0, y - 0.6, z), BODY)
		for side = -1, 1, 2 do
			r.taper(bar, V(side * 0.5, y - 0.6, z), V(side * 0.85, y - 1.4, z + 0.3), 0.24, ink)
		end
	end
	wings(r, {
		root = V(0.45, y + 0.75, -0.35),
		span = 2.7,
		chord = 1.15,
		sweep = 0.3,
		rise = 0.3,
		color = rgb(236, 244, 250),
		clear = 0.3,
		amp = 0.65,
		rate = 50,
		far = "keep",
	})
	return r.finish(2.4, 0.9, 0.35)
end

-- A flying nurse: pale green, golden eyes, great veiled wings and a glowing drop of tonic at the tail.
local function lacewing(r: R)
	local green, pale = rgb(136, 206, 96), rgb(206, 240, 176)
	local y = 1.6
	r.egg(BODY, V(0, y, -0.45), V(1.05, 1.05, 1.5), green, nil, { shadow = true })
	r.egg(BODY, V(0, y + 0.08, -0.45), V(1.12, 1.14, 0.8), r.colony, "keep")
	local hj = r.joint(K.Head, V(0, y, -1.1), BODY)
	r.egg(hj, V(0, y, -1.45), V(1.1, 0.95, 0.85), pale)
	r.eyes(hj, V(0.44, y + 0.18, -1.55), 0.66)
	local aj = r.joint(K.Abdomen, V(0, y, 0.2), BODY, { amp = 0.35 })
	r.limb(aj, V(0, y, 0), V(0, y + 0.15, 2.6), 0.62, green, "keep", { shadow = true })
	r.egg(
		aj,
		V(0, y + 0.18, 2.85),
		V(0.95, 0.95, 1.05),
		rgb(120, 255, 170),
		nil,
		{ material = Enum.Material.Neon }
	)
	for side = -1, 1, 2 do
		local root = V(side * 0.25, y + 0.38, -1.7)
		local a = r.joint(K.Antenna, root, hj, { side = side, phase = side })
		r.taper(a, root, root + V(side * 0.8, 0.7, -1.2), 0.1, green)
		r.taper(BODY, V(side * 0.25, y - 0.4, -0.7), V(side * 0.6, y - 1.1, -1.0), 0.14, green)
	end
	for i, w in { { -0.7, 4.1, 1.7, 0.1, 0 }, { 0, 3.5, 1.6, 0.5, 0.9 } } do
		wings(r, {
			root = V(0.25, y + 0.42, w[1]),
			span = w[2],
			chord = w[3],
			sweep = w[4],
			rise = 0.2,
			color = if i == 1 then rgb(214, 255, 214) else rgb(190, 246, 214),
			clear = 0.35,
			amp = 0.5,
			rate = 22,
			phase = w[5],
			far = if i == 1 then "keep" else nil,
		})
	end
	return r.finish(2.6, 0.3, 0.1)
end

local function dragonfly(r: R)
	local teal = rgb(26, 146, 160)
	local navy = rgb(30, 60, 96)
	local y = 1.5
	r.egg(BODY, V(0, y, -0.55), V(1.15, 1.15, 1.7), teal, "keep", { shadow = true, reflectance = 0.08 })
	r.egg(BODY, V(0, y + 0.1, -0.5), V(0.9, 1.2, 1.76), r.colony)
	local hj = r.joint(K.Head, V(0, y, -1.3), BODY)
	r.egg(hj, V(0, y, -1.65), V(1.0, 0.95, 0.8), navy)
	r.eyes(hj, V(0.42, y + 0.2, -1.78), 0.85)
	local aj = r.joint(K.Abdomen, V(0, y, 0.2), BODY, { amp = 0.25 })
	r.limb(aj, V(0, y, 0.1), V(0, y + 0.1, 2.0), 0.5, teal, "keep", { shadow = true })
	local tip = r.joint(K.Abdomen, V(0, y + 0.1, 2.0), aj, { amp = 0.3 })
	r.limb(tip, V(0, y + 0.1, 1.95), V(0, y + 0.2, 3.7), 0.42, navy, "colony", { shadow = true })
	r.limb(aj, V(0, y + 0.02, 0.75), V(0, y + 0.06, 1.35), 0.58, r.colony)
	r.limb(tip, V(0, y + 0.13, 2.35), V(0, y + 0.16, 2.9), 0.5, r.colony)
	r.egg(tip, V(0, y + 0.2, 3.75), V(0.75, 0.4, 0.6), navy)
	wings(r, {
		root = V(0.25, y + 0.45, -0.85),
		span = 4.1,
		chord = 0.85,
		sweep = -0.12,
		rise = 0.12,
		color = rgb(206, 240, 250),
		clear = 0.35,
		amp = 0.34,
		rate = 38,
		far = "keep",
	})
	wings(r, {
		root = V(0.25, y + 0.42, -0.1),
		span = 3.7,
		chord = 1.05,
		sweep = 0.2,
		rise = 0.06,
		color = rgb(206, 240, 250),
		clear = 0.35,
		amp = 0.34,
		rate = 38,
		phase = 1.8,
	})
	for _, z in { -0.95, -0.35 } do
		for side = -1, 1, 2 do
			r.taper(BODY, V(side * 0.25, y - 0.4, z), V(side * 0.6, y - 1.1, z - 0.4), 0.15, navy)
		end
	end
	return r.finish(2.6, 0.5, 0.1)
end

local function moth(r: R)
	local plum = rgb(122, 74, 66)
	local cream = rgb(246, 226, 190)
	local fuzz = Enum.Material.Fabric
	local y = 1.5
	r.egg(BODY, V(0, y, -0.4), V(1.6, 1.45, 1.6), cream, nil, { shadow = true, material = fuzz })
	r.egg(BODY, V(0, y + 0.06, -0.7), V(1.75, 1.6, 0.85), r.colony, nil, { material = fuzz })
	local hj = r.joint(K.Head, V(0, y, -1.1), BODY)
	r.egg(hj, V(0, y - 0.05, -1.5), V(1.25, 1.1, 0.95), cream, nil, { material = fuzz })
	for side = -1, 1, 2 do
		r.egg(hj, V(side * 0.42, y + 0.15, -1.75), V(0.42, 0.52, 0.45), INK, nil, { reflectance = 0.1 })
	end
	for side = -1, 1, 2 do -- feathery comb antennae
		local root = V(side * 0.3, y + 0.35, -1.75)
		local a = r.joint(K.Antenna, root, hj, { side = side, phase = side })
		r.egg(
			a,
			root + V(side * 0.6, 0.55, -0.5),
			V(0.5, 0.14, 1.9),
			rgb(226, 160, 84),
			nil,
			nil,
			CFrame.lookAt(Vector3.zero, V(side * 0.6, 0.55, -0.5))
		)
	end
	local aj = r.joint(K.Abdomen, V(0, y, 0.2), BODY, { amp = 0.4 })
	r.egg(aj, V(0, y - 0.05, 1.2), V(1.2, 1.15, 2.4), plum, "colony", { shadow = true, material = fuzz })
	r.egg(aj, V(0, y - 0.05, 0.95), V(1.24, 1.2, 0.5), cream)
	r.egg(aj, V(0, y - 0.05, 1.6), V(1.16, 1.12, 0.45), cream)
	-- broad painted wings: dark forewing, pale hindwing, colony eye-spots
	local spec = {
		{
			at = V(0.4, y + 0.35, -0.45),
			span = 3.9,
			chord = 2.3,
			sweep = -0.1,
			color = plum,
			eye = 1.25,
			phase = 0,
		},
		{
			at = V(0.4, y + 0.22, 0.35),
			span = 2.7,
			chord = 2.2,
			sweep = 0.55,
			color = rgb(224, 132, 82),
			eye = 1.05,
			phase = -0.35,
		},
	}
	for n, w in spec do
		for side = -1, 1, 2 do
			local root = V(side * w.at.X, w.at.Y, w.at.Z)
			local j = r.joint(K.Wing, root, BODY, { side = side, amp = 0.62, rate = 9, phase = w.phase })
			local turn = CFrame.Angles(0, -side * w.sweep, 0) * CFrame.Angles(0, 0, side * 0.12)
			local function on(x: number): Vector3
				return root + turn * V(side * w.span * x, 0, 0)
			end
			r.egg(
				j,
				on(0.45),
				V(w.span, 0.16, w.chord),
				w.color,
				if n == 1 then "keep" else nil,
				{ shadow = true },
				turn
			)
			r.egg(j, on(0.62), V(w.eye * 1.4, 0.22, w.eye * 1.4), cream, nil, nil, turn)
			r.egg(j, on(0.62), V(w.eye, 0.3, w.eye), r.colony, if n == 1 then "keep" else nil, nil, turn)
			if n == 1 then
				r.egg(j, on(0.62), V(w.eye * 0.45, 0.38, w.eye * 0.45), INK, nil, nil, turn)
			end
		end
	end
	return r.finish(2.6, 0.4, 0.2)
end

return {
	builders = {
		alate = alate,
		wasp = wasp({ main = rgb(255, 204, 44), dark = rgb(42, 34, 38), fat = 1, wing = rgb(250, 236, 210) }),
		hornet = wasp({
			main = rgb(236, 122, 34),
			dark = rgb(74, 34, 30),
			fat = 1.22,
			wing = rgb(226, 170, 110),
		}),
		boss_wasp_queen = wasp({
			main = rgb(255, 176, 30),
			dark = rgb(48, 26, 40),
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
