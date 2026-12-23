--!strict
-- Ants, velvet ants and termites. Carved-toy look: a cuboid head with dark corner eyes, three thorax blocks, a stepped
-- waist, a big raised abdomen block and slim legs with high knees; then what makes each caste readable from above.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Pose)
local Rigger = require(script.Parent.Rigger)
local K, BODY = Pose.Kind, Rigger.BODY
local V, rgb, turn = Vector3.new, Kit.rgb, CFrame.Angles
type R = Rigger.Rigger

local INK, CREAM = Rigger.INK, rgb(242, 226, 190)
local GOLD = rgb(255, 200, 70)
local NEON: Kit.Look = { material = Enum.Material.Neon }

type Ant = {
	color: Color3,
	abdomenColor: Color3?,
	chestColor: Color3?, -- front thorax block
	legColor: Color3?,
	head: Vector3?, -- size
	chest: Vector3?,
	abdomen: Vector3?,
	jaw: number?, -- length; 0 = none
	jawThick: number?,
	jawColor: Color3?,
	antennae: boolean?,
	band: number?, -- share of the abdomen wrapped in the colony colour; 0 = none
	curl: number?, -- how the abdomen moves at the strike; < 0 lifts it over the head
	leg: number?, -- thickness
	material: Enum.Material?,
	knee: number?,
	eye: number?,
}
type Built = {
	head: number,
	abdomen: number,
	headAt: Vector3,
	headSize: Vector3,
	tail: Vector3,
	tailSize: Vector3,
}

local function ant(r: R, o: Ant): Built
	local head = o.head or V(1.3, 1.1, 1.15)
	local chest = o.chest or V(0.86, 0.78, 0.72)
	local tail = o.abdomen or V(1.4, 1.25, 1.45)
	local light, deep, dark = Kit.shade(o.color, 0.12), Kit.shade(o.color, -0.16), Kit.shade(o.color, -0.38)
	local look: Kit.Look = { material = o.material or Rigger.GRAIN, shadow = true }
	local headAt = V(0, 1.42, -0.86 - head.Z / 2)
	local tailAt = V(0, 1.5, 0.92 + tail.Z / 2)
	local rump = o.abdomenColor or o.color

	-- thorax: three blocks stepping down to the waist
	r.block(BODY, V(0, 1.36, -0.56), chest, o.chestColor or light, nil, look)
	r.block(BODY, V(0, 1.3, 0.05), V(chest.X * 0.9, chest.Y * 0.85, 2.1), deep, "only", look) -- one bar from afar
	r.block(BODY, V(0, 1.26, 0.08), V(chest.X * 0.84, chest.Y * 0.84, 0.7), o.color, nil, look)
	r.block(BODY, V(0, 1.2, 0.62), V(0.4, 0.5, 0.56), deep, nil, look)

	local hj = r.joint(K.Head, V(0, 1.38, -0.86), BODY)
	r.block(hj, headAt, head, o.color, "keep", look)
	r.eyes(hj, headAt, head, o.eye or 0.34)
	if o.antennae ~= false then
		local root = headAt + V(head.X * 0.24, head.Y * 0.4, -head.Z * 0.3)
		r.antenna(hj, root, root + V(0.42, 0.82, -0.12), root + V(0.78, 0.3, -1.05), 0.14, dark)
	end
	local jaw = o.jaw or 0.5
	if jaw > 0 then
		local thick = o.jawThick or 0.24
		local shell = o.jawColor or dark
		for side = -1, 1, 2 do
			-- an arm reaching out, then a tooth turning in
			local root = headAt + V(side * head.X * 0.27, -head.Y * 0.28, -head.Z * 0.42)
			local j = r.joint(K.Jaw, root, hj, { side = side })
			local bend = root + V(side * jaw * 0.2, 0, -jaw)
			r.limb(j, root, bend, thick, shell)
			r.block(
				j,
				bend + V(-side * thick * 0.62, 0, -thick * 0.1),
				V(thick * 1.7, thick * 0.92, thick * 0.9),
				shell,
				"fine",
				nil,
				turn(0, side * 0.35, 0)
			)
		end
	end

	local aj = r.joint(K.Abdomen, V(0, 1.2, 0.8), BODY, { amp = o.curl or 0.15 })
	r.block(aj, tailAt, tail, rump, "colony", look)
	local band = o.band or 0.3
	if band > 0 then
		r.block(
			aj,
			tailAt + V(0, 0, -tail.Z * 0.12),
			V(tail.X + 0.12, tail.Y + 0.12, tail.Z * band),
			r.colony
		)
	end
	-- stepped tail end
	r.block(
		aj,
		tailAt + V(0, -0.04, tail.Z / 2 + 0.08),
		V(tail.X * 0.72, tail.Y * 0.7, 0.36),
		Kit.shade(rump, -0.16),
		"fine",
		{ material = look.material }
	)
	local knee = o.knee or 1.12
	r.legs({
		at = { -0.62, -0.02, 0.4 },
		foot = { -1.55, 0.02, 1.6 },
		hip = 1.12,
		spread = chest.X * 0.42,
		knee = knee,
		kneeY = 1.98,
		reach = knee + 0.6,
		thick = o.leg or 0.2,
		color = o.legColor or o.color,
		shin = Kit.shade(o.legColor or o.color, -0.14),
	})
	return { head = hj, abdomen = aj, headAt = headAt, headSize = head, tail = tailAt, tailSize = tail }
end

local function guard(r: R)
	ant(r, { color = rgb(186, 104, 60), chestColor = r.colony, jaw = 0.55 })
	return r.finish(3.8, 0.7)
end

local function soldier(r: R)
	local rust = rgb(156, 60, 38)
	local a = ant(r, {
		color = rust,
		head = V(1.75, 1.3, 1.35),
		jaw = 0.82,
		jawThick = 0.34,
		jawColor = rgb(240, 212, 160),
		leg = 0.24,
		eye = 0.4,
	})
	-- helmet crest
	r.block(a.head, a.headAt + V(0, 0.72, 0.12), V(0.36, 0.5, 1.2), r.colony, nil, { shadow = false })
	return r.finish(3.4, 0.9)
end

local function spitter(body: Color3, acid: Color3, crown: boolean)
	return function(r: R)
		local a = ant(r, {
			color = body,
			abdomenColor = acid,
			abdomen = V(1.55, 1.45, 1.6),
			head = V(1.2, 1.05, 1.1),
			jaw = 0.34,
			curl = -1.15,
			band = 0.26,
			antennae = not crown,
			chestColor = if crown then r.colony else nil,
		})
		-- glowing nozzle at the tip
		r.block(
			a.abdomen,
			a.tail + V(0, 0.02, a.tailSize.Z / 2 + 0.42),
			V(0.5, 0.5, 0.5),
			Kit.shade(acid, 0.35),
			"keep",
			NEON
		)
		if crown then -- swept horns in two steps
			for side = -1, 1, 2 do
				local root = a.headAt + V(side * 0.34, 0.45, 0.1)
				local bend = root + V(side * 0.38, 0.6, 0.1)
				r.limb(a.head, root, bend, 0.3, acid)
				r.limb(
					a.head,
					bend - V(0, 0.08, 0),
					bend + V(side * 0.08, 0.62, 0.36),
					0.2,
					Kit.shade(acid, 0.25)
				)
			end
		end
		return r.finish(3.2, 0.25, 0.12)
	end
end

local function bullet(r: R)
	local a = ant(r, {
		color = rgb(74, 42, 38),
		legColor = rgb(112, 58, 42),
		head = V(1.4, 1.2, 1.25),
		chest = V(1.1, 0.98, 0.8),
		abdomen = V(1.35, 1.25, 1.6),
		jaw = 0.68,
		jawThick = 0.3,
		jawColor = rgb(226, 128, 54),
		curl = 1.0,
		leg = 0.28,
		knee = 1.25,
	})
	-- the sting that names it
	local at = a.tail + V(0, -0.12, a.tailSize.Z / 2 + 0.2)
	r.limb(a.abdomen, at, at + V(0, -0.24, 0.72), 0.2, rgb(255, 208, 120), "keep")
	return r.finish(3, 0.7, 0.35, { bob = 0.18 })
end

local function drummer(r: R)
	ant(r, {
		color = rgb(164, 92, 60),
		abdomen = V(1.1, 0.95, 1.2),
		band = 0,
		jaw = 0,
		curl = 0.1,
		antennae = false,
	})
	local tilt = CFrame.new(0, 2.5, 0.8) * turn(0.3, 0, 0)
	r.disc(BODY, tilt, 0.95, 1.8, r.colony, "colony", { shadow = true })
	r.disc(BODY, tilt * CFrame.new(0, 0.02, 0), 1.06, 1.56, CREAM, "keep")
	r.limb(BODY, V(0, 1.5, 0.45), V(0, 2.3, 0.75), 0.5, rgb(110, 74, 48))
	for side = -1, 1, 2 do
		local hand = V(side * 0.95, 1.75, -0.4)
		local m = r.joint(K.Mallet, hand, BODY, { side = side, phase = side * 0.785, amp = 0.7, rate = 5 })
		r.limb(BODY, V(side * 0.4, 1.4, -0.5), hand, 0.2, rgb(164, 92, 60))
		r.limb(m, hand, V(side * 0.55, 3.55, 0.2), 0.15, rgb(110, 74, 48))
		r.block(m, V(side * 0.54, 3.6, 0.22), Vector3.one * 0.48, CREAM, nil, nil, turn(0.4, 0, side * 0.2))
	end
	return r.finish(3.2, 0.6, nil, { bob = 0.24 })
end

local function medic(r: R)
	local a = ant(r, {
		color = rgb(240, 226, 198),
		legColor = rgb(206, 178, 136),
		jaw = 0,
		abdomen = V(1.25, 1.1, 1.35),
		chestColor = r.colony,
	})
	-- a leaf tray carrying one big dewdrop
	local leaf = rgb(96, 184, 84)
	local load = r.joint(K.Load, V(0, 1.75, 0.1), BODY)
	r.block(load, V(0, 1.98, 0.25), V(1.5, 0.12, 1.7), leaf, "keep", { shadow = true }, turn(0.1, 0, 0))
	r.block(load, V(0, 1.78, 0.2), V(0.36, 0.36, 0.5), Kit.shade(leaf, -0.25))
	r.block(
		load,
		V(0, 2.5, 0.25),
		V(0.92, 0.92, 0.92),
		rgb(120, 214, 246),
		"keep",
		{ transparency = 0.15, reflectance = 0.15 },
		turn(0.1, 0.78, 0)
	)
	-- nurse's cap with a leaf cross
	r.block(a.head, a.headAt + V(0, 0.62, 0.16), V(0.95, 0.34, 0.6), rgb(255, 252, 244))
	r.block(a.head, a.headAt + V(0, 0.66, -0.16), V(0.4, 0.14, 0.1), leaf, "fine")
	r.block(a.head, a.headAt + V(0, 0.66, -0.16), V(0.14, 0.32, 0.12), leaf, "fine")
	return r.finish(3.4, 0.2)
end

local function major(r: R)
	local a = ant(r, {
		color = rgb(122, 50, 44),
		abdomenColor = r.colony,
		head = V(2.0, 1.5, 1.5),
		chest = V(1.15, 1.0, 0.8),
		abdomen = V(1.5, 1.35, 1.55),
		jaw = 0.85,
		jawThick = 0.4,
		jawColor = rgb(230, 192, 128),
		leg = 0.3,
		knee = 1.3,
		band = 0,
		antennae = false,
		eye = 0.42,
	})
	-- gold helm: brim, dome, crest
	r.block(a.head, a.headAt + V(0, 0.62, 0.12), V(2.16, 0.24, 1.5), GOLD, nil, { reflectance = 0.1 })
	r.block(
		a.head,
		a.headAt + V(0, 0.92, 0.2),
		V(1.5, 0.44, 1.16),
		Kit.shade(GOLD, 0.2),
		nil,
		{ reflectance = 0.1 }
	)
	r.block(a.head, a.headAt + V(0, 1.24, 0.2), V(0.3, 0.42, 1.3), r.colony)
	-- colony standard on its back
	local wood = rgb(120, 82, 52)
	r.limb(BODY, V(0, 1.4, 0.3), V(0, 5.6, 0.75), 0.17, wood, "keep")
	local cloth = r.joint(K.Sway, V(0, 4.6, 0.65), BODY, { amp = 0.09 })
	r.block(cloth, V(0, 4.55, 0.66), V(2.1, 1.7, 0.12), r.colony, "colony", { shadow = true })
	r.block(cloth, V(0, 4.55, 0.66), V(0.6, 0.6, 0.2), CREAM, nil, nil, turn(0, 0, math.pi / 4))
	return r.finish(3, 0.7, nil, { bob = 0.22, roll = 0.045 })
end

local function velvet(r: R)
	local fur, black = rgb(232, 80, 38), rgb(48, 38, 42)
	local fuzz = Enum.Material.Fabric
	local a = ant(r, {
		color = fur,
		legColor = black,
		head = V(1.35, 1.15, 1.1),
		chest = V(1.25, 1.15, 0.86),
		abdomen = V(1.65, 1.5, 1.85),
		jaw = 0,
		curl = 1.1,
		leg = 0.28,
		knee = 1.25,
		material = fuzz,
	})
	r.block(a.abdomen, a.tail + V(0, 0, 0.55), V(1.74, 1.59, 0.36), black, nil, { material = fuzz })
	r.block(BODY, V(0, 1.98, -0.3), V(0.86, 0.24, 1.0), black, nil, { material = fuzz })
	r.block(a.head, a.headAt + V(0, 0.64, 0.1), V(0.7, 0.22, 0.7), black, nil, { material = fuzz })
	local at = a.tail + V(0, -0.15, a.tailSize.Z / 2 + 0.2)
	r.limb(a.abdomen, at, at + V(0, -0.3, 0.8), 0.17, CREAM, "keep")
	return r.finish(3, 0.7, 0.3)
end

local function termite(nozzle: boolean, king: boolean)
	return function(r: R)
		local cream = rgb(242, 222, 184)
		local amber = if nozzle then rgb(122, 66, 46) else rgb(228, 136, 50)
		local head = V(1.45, 1.25, 1.45)
		local headAt = V(0, 1.25, -1.35)
		local look: Kit.Look = { shadow = true, material = Rigger.GRAIN }
		r.block(BODY, V(0, 1.1, -0.35), V(1.05, 0.9, 0.62), cream, nil, look)
		r.block(BODY, V(0, 1.1, 0.3), V(1.1, 0.86, 2.2), cream, "only", look)
		r.block(BODY, V(0, 1.08, 0.2), V(1.16, 0.84, 0.5), Kit.shade(cream, -0.1), nil, look)
		local hj = r.joint(K.Head, V(0, 1.15, -0.65), BODY)
		r.block(hj, headAt, head, amber, "keep", look)
		r.eyes(hj, headAt, head, if king then 0.44 else 0.36)
		if nozzle then
			r.limb(hj, headAt + V(0, 0.12, -0.6), headAt + V(0, 0.26, -1.25), 0.52, amber, "keep")
			r.limb(hj, headAt + V(0, 0.25, -1.15), headAt + V(0, 0.36, -1.7), 0.34, Kit.shade(amber, 0.15))
			r.block(hj, headAt + V(0, 0.36, -1.74), Vector3.one * 0.26, rgb(200, 255, 120), nil, NEON)
		else
			for side = -1, 1, 2 do
				local root = headAt + V(side * 0.42, -0.3, -0.62)
				local j = r.joint(K.Jaw, root, hj, { side = side })
				local bend = root + V(side * 0.2, 0, -0.66)
				r.limb(j, root, bend, 0.32, INK)
				r.limb(j, bend + V(side * 0.08, 0, 0.1), bend + V(-side * 0.42, 0, -0.32), 0.26, INK)
			end
		end
		-- a termite has no waist: a long abdomen of stepped rings
		local aj = r.joint(K.Abdomen, V(0, 1.1, 0.4), BODY, { amp = 0.15 })
		r.block(aj, V(0, 1.16, 0.78), V(1.36, 1.1, 0.66), cream, nil, look)
		r.block(aj, V(0, 1.2, 1.28), V(1.56, 1.3, 0.46), r.colony)
		r.block(aj, V(0, 1.18, 1.78), V(1.46, 1.2, 0.62), cream, "colony", look)
		r.block(aj, V(0, 1.16, 2.24), V(1.3, 1.06, 0.4), r.colony)
		if not king then
			r.block(aj, V(0, 1.12, 2.58), V(0.96, 0.78, 0.36), Kit.shade(cream, -0.1))
		end
		r.legs({
			at = { -0.5, 0, 0.5 },
			foot = { -1.35, 0.05, 1.45 },
			hip = 1.0,
			spread = 0.46,
			knee = 1.12,
			kneeY = 1.66,
			reach = 1.6,
			thick = if king then 0.3 else 0.22,
			color = rgb(214, 168, 112),
			shin = rgb(186, 140, 92),
		})
		if king then
			local plate = rgb(110, 60, 44)
			r.block(hj, headAt + V(0, 0.74, 0.1), V(1.16, 0.32, 1.02), GOLD, "keep", { reflectance = 0.2 })
			for i, at in
				{
					V(-0.44, 0, -0.38),
					V(0.44, 0, -0.38),
					V(0, 0.08, -0.4),
					V(-0.44, 0, 0.38),
					V(0.44, 0, 0.38),
				}
			do
				r.block(
					hj,
					headAt + V(0, 1.1, 0.1) + at,
					V(0.26, if i == 3 then 0.66 else 0.5, 0.22),
					GOLD,
					nil,
					{ reflectance = 0.2 }
				)
			end
			r.block(
				hj,
				headAt + V(0, 0.76, -0.46),
				V(0.26, 0.26, 0.2),
				rgb(255, 60, 60),
				nil,
				NEON,
				turn(0, 0, 0.785)
			)
			for i = 0, 2 do -- back plates
				r.block(
					aj,
					V(0, 1.84 - i * 0.08, 0.8 + i * 0.6),
					V(1.0 - i * 0.12, 0.34, 0.46),
					plate,
					nil,
					nil,
					turn(0.5, 0, 0)
				)
			end
			for side = -1, 1, 2 do
				-- royal scowl
				r.block(
					hj,
					headAt + V(side * 0.46, 0.44, -0.74),
					V(0.72, 0.18, 0.2),
					plate,
					nil,
					nil,
					turn(0, 0, side * 0.32)
				)
			end
		end
		return r.finish(
			if king then 2.6 else 3.2,
			0.7,
			nil,
			if king then { bob = 0.24, roll = 0.05 } else nil
		)
	end
end

local function worker(cargo: "none" | "crumb" | "leaf")
	return function(r: R)
		local a = ant(r, {
			color = rgb(218, 134, 74),
			head = V(1.2, 1.04, 1.08),
			chest = V(0.76, 0.7, 0.72),
			abdomen = V(1.24, 1.14, 1.3),
			jaw = 0.42,
			jawThick = 0.22,
			leg = 0.18,
			knee = 1.05,
			chestColor = if cargo == "none" then r.colony else nil,
		})
		-- loads ride on the head, steadied by the jaws, and rock with the steps
		local top = a.headAt + V(0, a.headSize.Y / 2, 0.1)
		if cargo == "crumb" then
			local load = r.joint(K.Load, top, a.head)
			local bread = rgb(240, 198, 118)
			r.block(
				load,
				top + V(0, 0.4, 0),
				V(1.0, 0.82, 0.92),
				bread,
				"keep",
				{ shadow = true },
				turn(0.12, 0.5, 0.08)
			)
			r.block(
				load,
				top + V(0.05, 0.84, 0.03),
				V(0.72, 0.2, 0.66),
				rgb(206, 138, 70),
				nil,
				nil,
				turn(0.12, 0.5, 0.08)
			)
		elseif cargo == "leaf" then
			local load = r.joint(K.Load, top, a.head)
			local green = rgb(110, 192, 80)
			local tilt = turn(0, 0, 0.16)
			r.block(load, top + V(0, 0.74, 0), V(0.13, 1.5, 1.7), green, "keep", { shadow = true }, tilt)
			r.block(
				load,
				top + V(-0.02, 0.86, 1.05),
				V(0.19, 0.9, 0.5),
				Kit.shade(green, -0.12),
				nil,
				nil,
				tilt
			)
			r.block(
				load,
				top + V(0, 0.86, 0.15),
				V(0.2, 0.14, 2.5),
				rgb(196, 232, 140),
				nil,
				nil,
				tilt * turn(0.12, 0, 0)
			)
		end
		return r.finish(
			3.4,
			0.4,
			nil,
			if cargo == "none" then nil else { lean = 0.05, bob = 0.2, roll = 0.075 }
		)
	end
end

local function digger(r: R)
	local a = ant(r, {
		color = rgb(202, 118, 68),
		jaw = 0.62,
		jawThick = 0.36,
		jawColor = rgb(132, 112, 104),
		antennae = false,
	})
	-- hard hat: brim, dome, ridge, lamp
	local yellow = rgb(255, 204, 52)
	local top = a.headAt + V(0, a.headSize.Y / 2, 0)
	r.block(a.head, top + V(0, 0.06, -0.06), V(1.5, 0.14, 1.4), yellow, nil, { shadow = true })
	r.block(a.head, top + V(0, 0.32, 0.06), V(1.14, 0.42, 1.04), yellow, "keep")
	r.block(a.head, top + V(0, 0.54, 0.06), V(0.3, 0.18, 1.12), Kit.shade(yellow, -0.15))
	r.block(a.head, top + V(0, 0.32, -0.5), V(0.34, 0.3, 0.16), rgb(255, 246, 200), nil, NEON)
	return r.finish(3.4, 0.5)
end

return {
	builders = {
		ant = guard,
		soldier = soldier,
		spitter = spitter(rgb(124, 138, 58), rgb(200, 218, 64), false),
		venom_adept = spitter(rgb(98, 62, 130), rgb(178, 92, 222), true),
		bullet = bullet,
		drummer = drummer,
		medic = medic,
		major = major,
		velvet = velvet,
		termite = termite(false, false),
		termite_gunner = termite(true, false),
		boss_termite_king = termite(false, true),
		worker = worker("none"),
		worker_crumb = worker("crumb"),
		worker_leaf = worker("leaf"),
		digger = digger,
	} :: { [string]: (R) -> Pose.Rig },
	ant = ant,
}
