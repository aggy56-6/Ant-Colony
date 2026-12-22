--!strict
-- Ants, velvet ants and termites: one six-legged base, then what makes each caste readable from above.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Pose)
local Rigger = require(script.Parent.Rigger)
local K, BODY = Pose.Kind, Rigger.BODY
local V, rgb = Vector3.new, Kit.rgb
type R = Rigger.Rigger

local INK, CREAM = Rigger.INK, rgb(242, 226, 190)

type Ant = {
	color: Color3,
	abdomenColor: Color3?,
	legColor: Color3?,
	head: Vector3?, -- size
	thorax: Vector3?,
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
	local head = o.head or V(1.5, 1.25, 1.25)
	local thorax = o.thorax or V(0.9, 0.85, 1.35)
	local tail = o.abdomen or V(1.45, 1.35, 1.85)
	local dark = Kit.shade(o.color, -0.35)
	local look: Kit.Look = { material = o.material, shadow = true }
	local headAt = V(0, 1.3, -0.45 - head.Z / 2)
	local tailAt = V(0, 1.25, 0.4 + tail.Z / 2)

	r.egg(BODY, V(0, 1.15, 0), thorax, Kit.shade(o.color, -0.1), "keep", look)
	local hj = r.joint(K.Head, V(0, 1.2, -0.45), BODY)
	r.egg(hj, headAt, head, Kit.shade(o.color, 0.07), "keep", look)
	r.eyes(hj, headAt + V(head.X * 0.31, head.Y * 0.2, -head.Z * 0.29), head.Y * 0.5)
	if o.antennae ~= false then
		for side = -1, 1, 2 do
			local root = headAt + V(side * head.X * 0.17, head.Y * 0.4, -head.Z * 0.12)
			local a = r.joint(K.Antenna, root, hj, { side = side, phase = side })
			r.taper(a, root - V(side * 0.03, 0.06, 0), root + V(side * 0.5, 1.02, -0.5), 0.15, dark)
		end
	end
	local jaw = o.jaw or 0.62
	if jaw > 0 then
		for side = -1, 1, 2 do
			local root = headAt + V(side * head.X * 0.24, -head.Y * 0.2, -head.Z * 0.36)
			local j = r.joint(K.Jaw, root, hj, { side = side })
			local thick = o.jawThick or 0.24
			r.egg(
				j,
				root + V(-side * 0.02, 0, -jaw * 0.45),
				V(thick * 1.25, thick, jaw * 1.3),
				o.jawColor or dark,
				nil,
				nil,
				CFrame.Angles(0, side * 0.32, 0)
			)
		end
	end
	local aj = r.joint(K.Abdomen, V(0, 1.15, 0.45), BODY, { amp = o.curl or 0.15 })
	r.egg(aj, tailAt, tail, o.abdomenColor or o.color, "colony", look)
	local band = o.band or 0.78
	if band > 0 then
		r.egg(aj, tailAt + V(0, 0, -tail.Z * 0.04), V(tail.X * 1.09, tail.Y * 1.09, tail.Z * band), r.colony)
	end
	local knee = o.knee or 1.2
	r.legs({
		at = { -0.42, 0, 0.42 },
		foot = { -1.05, 0, 1.15 },
		hip = 1.3,
		knee = knee,
		reach = knee + 0.5,
		thick = o.leg or 0.24,
		color = o.legColor or dark,
	})
	return { head = hj, abdomen = aj, headAt = headAt, headSize = head, tail = tailAt, tailSize = tail }
end

-- Neckerchief in the colony's colour, for the castes that carry nothing.
local function scarf(r: R)
	r.egg(BODY, V(0, 1.12, -0.42), V(1.16, 1.12, 0.5), r.colony, nil, nil, CFrame.Angles(-0.25, 0, 0))
end

local function guard(r: R)
	ant(r, { color = rgb(176, 102, 62) })
	scarf(r)
	return r.finish(2.6, 0.7)
end

local function soldier(r: R)
	local rust = rgb(140, 52, 34)
	local a = ant(r, {
		color = rust,
		head = V(1.95, 1.5, 1.5),
		jaw = 1.05,
		jawThick = 0.36,
		jawColor = rgb(238, 214, 168),
		leg = 0.28,
	})
	-- bark-plate helmet crest
	r.egg(a.head, a.headAt + V(0, 0.42, 0.18), V(0.5, 1.05, 1.35), r.colony, nil, { shadow = false })
	return r.finish(2.6, 0.9)
end

local function spitter(body: Color3, acid: Color3, crown: boolean)
	return function(r: R)
		local a = ant(r, {
			color = body,
			abdomenColor = acid,
			abdomen = V(1.6, 1.55, 2.0),
			head = V(1.35, 1.15, 1.2),
			jaw = 0.4,
			curl = -1.15,
			band = 0.55,
			antennae = not crown,
		})
		-- glowing nozzle at the tip
		r.egg(
			a.abdomen,
			a.tail + V(0, 0.05, a.tailSize.Z * 0.5),
			V(0.55, 0.55, 0.75),
			Kit.shade(acid, 0.35),
			"keep",
			{ material = Enum.Material.Neon }
		)
		if crown then
			for side = -1, 1, 2 do
				r.taper(
					a.head,
					a.headAt + V(side * 0.3, 0.3, 0.05),
					a.headAt + V(side * 0.8, 1.35, 0.55),
					0.28,
					acid
				)
			end
		end
		return r.finish(2.6, 0.25, 0.12)
	end
end

local function bullet(r: R)
	local black = rgb(58, 34, 32)
	local a = ant(r, {
		color = black,
		legColor = rgb(92, 48, 36),
		head = V(1.5, 1.3, 1.45),
		thorax = V(1.15, 1.1, 1.4),
		abdomen = V(1.4, 1.35, 1.9),
		jaw = 0.8,
		jawThick = 0.32,
		jawColor = rgb(214, 120, 52),
		curl = 1.0,
		leg = 0.32,
		knee = 1.3,
	})
	-- the sting that names it
	r.limb(
		a.abdomen,
		a.tail + V(0, -0.05, a.tailSize.Z * 0.42),
		a.tail + V(0, -0.3, a.tailSize.Z * 0.5 + 0.75),
		0.2,
		rgb(255, 208, 120),
		"keep"
	)
	return r.finish(2.8, 0.7, 0.35)
end

local function drummer(r: R)
	ant(r, {
		color = rgb(150, 84, 58),
		abdomen = V(1.2, 1.1, 1.5),
		band = 0,
		jaw = 0,
		curl = 0.1,
		antennae = false,
	})
	local tilt = CFrame.new(0, 2.15, 0.75) * CFrame.Angles(0.3, 0, 0)
	r.disc(BODY, tilt, 0.85, 1.9, r.colony, "colony", { shadow = true })
	r.disc(BODY, tilt * CFrame.new(0, 0.02, 0), 1, 1.65, CREAM, "keep")
	for side = -1, 1, 2 do
		local hand = V(side * 1.05, 1.6, -0.35)
		local m = r.joint(K.Mallet, hand, BODY, { side = side, phase = side * 0.785, amp = 0.7, rate = 5 })
		r.limb(m, hand, V(side * 0.6, 3.35, 0.2), 0.17, rgb(110, 74, 48))
		r.egg(m, V(side * 0.58, 3.4, 0.22), Vector3.one * 0.55, CREAM)
	end
	return r.finish(2.6, 0.6)
end

local function medic(r: R)
	local pale = rgb(238, 224, 196)
	local a = ant(r, {
		color = pale,
		legColor = rgb(196, 168, 128),
		jaw = 0,
		head = V(1.45, 1.25, 1.2),
		abdomen = V(1.35, 1.25, 1.7),
	})
	-- a leaf carrying one big dewdrop
	local leaf = rgb(96, 178, 84)
	r.egg(
		BODY,
		V(0, 1.75, 0.35),
		V(1.7, 0.16, 2.1),
		leaf,
		"keep",
		{ shadow = true },
		CFrame.Angles(0.12, 0, 0)
	)
	r.egg(
		BODY,
		V(0, 2.3, 0.4),
		V(1.15, 1.1, 1.15),
		rgb(120, 214, 246),
		"keep",
		{ transparency = 0.2, reflectance = 0.15 }
	)
	r.egg(a.head, a.headAt + V(0, 0.5, 0.05), V(1.0, 0.45, 0.9), leaf)
	return r.finish(2.6, 0.2)
end

local function major(r: R)
	local dark = rgb(108, 44, 40)
	local a = ant(r, {
		color = dark,
		abdomenColor = r.colony,
		head = V(2.3, 1.75, 1.7),
		thorax = V(1.2, 1.1, 1.5),
		abdomen = V(1.55, 1.45, 1.9),
		jaw = 1.0,
		jawThick = 0.44,
		jawColor = rgb(226, 190, 128),
		leg = 0.34,
		knee = 1.4,
		band = 0,
		antennae = false,
	})
	local gold = rgb(244, 192, 74)
	r.egg(a.head, a.headAt + V(0, 0.35, 0.2), V(1.5, 1.3, 1.35), gold, nil, { reflectance = 0.1 })
	-- colony standard on its back
	local wood = rgb(120, 82, 52)
	r.limb(BODY, V(0, 1.4, 0.3), V(0, 5.6, 0.75), 0.17, wood)
	local cloth = r.joint(K.Sway, V(0, 4.6, 0.65), BODY, { amp = 0.09 })
	r.block(cloth, V(0, 4.55, 0.66), V(2.1, 1.7, 0.12), r.colony, "colony", { shadow = true })
	r.block(cloth, V(0, 4.55, 0.66), V(0.6, 0.6, 0.2), CREAM, nil, nil, CFrame.Angles(0, 0, math.pi / 4))
	return r.finish(2.8, 0.7)
end

local function velvet(r: R)
	local fur = rgb(226, 72, 34)
	local black = rgb(40, 32, 36)
	local fuzz = Enum.Material.Fabric
	local a = ant(r, {
		color = fur,
		abdomenColor = fur,
		legColor = black,
		head = V(1.4, 1.25, 1.2),
		thorax = V(1.35, 1.3, 1.5),
		abdomen = V(1.75, 1.65, 2.2),
		jaw = 0,
		curl = 1.1,
		leg = 0.3,
		knee = 1.3,
		material = fuzz,
	})
	r.egg(a.abdomen, a.tail + V(0, 0, 0.62), V(1.66, 1.58, 0.8), black, nil, { material = fuzz })
	r.limb(
		a.abdomen,
		a.tail + V(0, -0.1, a.tailSize.Z * 0.42),
		a.tail + V(0, -0.4, a.tailSize.Z * 0.5 + 0.8),
		0.17,
		CREAM,
		"keep"
	)
	r.egg(BODY, V(0, 1.6, 0), V(1.0, 0.7, 1.1), black, nil, { material = fuzz })
	return r.finish(2.6, 0.7, 0.3)
end

local function termite(nozzle: boolean, king: boolean)
	return function(r: R)
		local cream = rgb(240, 218, 178)
		local amber = if nozzle then rgb(110, 58, 40) else rgb(222, 128, 44)
		local head = V(1.6, 1.4, 1.65)
		local headAt = V(0, 1.2, -1.35)
		r.egg(BODY, V(0, 1.05, 0), V(1.2, 1.05, 1.4), cream, "keep", { shadow = true })
		local hj = r.joint(K.Head, V(0, 1.1, -0.6), BODY)
		r.egg(hj, headAt, head, amber, "keep", { shadow = true })
		r.eyes(hj, headAt + V(0.5, 0.3, -0.42), if king then 0.62 else 0.54)
		if nozzle then
			r.limb(hj, headAt + V(0, 0.1, -0.5), headAt + V(0, 0.3, -1.6), 0.46, amber, "keep")
			r.egg(
				hj,
				headAt + V(0, 0.31, -1.62),
				Vector3.one * 0.4,
				rgb(200, 255, 120),
				nil,
				{ material = Enum.Material.Neon }
			)
		else
			for side = -1, 1, 2 do
				local root = headAt + V(side * 0.42, -0.15, -0.6)
				local j = r.joint(K.Jaw, root, hj, { side = side })
				r.limb(j, root, root + V(side * 0.2, 0, -0.6), 0.32, INK)
				r.taper(j, root + V(side * 0.2, 0, -0.5), root + V(-side * 0.18, 0, -1.1), 0.24, INK)
			end
		end
		-- a termite has no waist: a fat, banded, sausage of an abdomen
		local aj = r.joint(K.Abdomen, V(0, 1.05, 0.4), BODY, { amp = 0.15 })
		r.egg(aj, V(0, 1.1, 1.45), V(1.65, 1.45, 2.7), cream, "colony", { shadow = true })
		r.egg(aj, V(0, 1.12, 1.15), V(1.72, 1.54, 0.8), r.colony)
		r.egg(aj, V(0, 1.12, 2.0), V(1.5, 1.34, 0.6), r.colony)
		r.legs({
			at = { -0.45, 0, 0.45 },
			foot = { -1.0, 0.05, 1.1 },
			hip = 1.1,
			knee = 1.05,
			reach = 1.45,
			thick = 0.24,
			color = rgb(196, 152, 102),
		})
		if king then
			local gold = rgb(255, 200, 70)
			local plate = rgb(96, 52, 40)
			r.disc(hj, CFrame.new(headAt + V(0, 0.68, 0.1)), 0.35, 1.05, gold, "keep", { reflectance = 0.2 })
			Kit.ring(CFrame.new(headAt + V(0, 0.95, 0.1)), 5, 0.42, function(_, cf)
				r.block(
					hj,
					cf.Position,
					V(0.3, 0.66, 0.14),
					gold,
					nil,
					{ reflectance = 0.2 },
					cf.Rotation * CFrame.Angles(0.15, 0, 0)
				)
			end)
			r.egg(
				hj,
				headAt + V(0, 0.95, -0.4),
				Vector3.one * 0.24,
				rgb(255, 60, 60),
				nil,
				{ material = Enum.Material.Neon }
			)
			for i = 0, 3 do -- back plates
				r.egg(
					aj,
					V(0, 1.72 - i * 0.12, 0.65 + i * 0.55),
					V(1.2 - i * 0.12, 0.6, 0.6),
					plate,
					nil,
					nil,
					CFrame.Angles(0.5, 0, 0)
				)
			end
			for side = -1, 1, 2 do -- royal scowl
				r.taper(
					hj,
					headAt + V(side * 0.16, 0.42, -0.86),
					headAt + V(side * 0.98, 0.78, -0.62),
					0.17,
					plate
				)
			end
			for side = -1, 1, 2 do -- stubs of shed royal wings
				r.egg(
					BODY,
					V(side * 0.75, 1.75, 0.35),
					V(0.9, 0.1, 1.5),
					rgb(214, 190, 150),
					nil,
					{ transparency = 0.25 },
					CFrame.Angles(0.2, side * 0.6, side * 0.4)
				)
			end
		end
		return r.finish(2.4, 0.7)
	end
end

local function worker(cargo: "none" | "crumb" | "leaf")
	return function(r: R)
		local a = ant(r, {
			color = rgb(206, 132, 76),
			head = V(1.25, 1.1, 1.05),
			thorax = V(0.75, 0.7, 1.2),
			abdomen = V(1.2, 1.1, 1.45),
			jaw = 0.4,
			leg = 0.2,
			knee = 1.05,
		})
		if cargo == "none" then
			scarf(r)
		elseif cargo == "crumb" then
			local at = a.headAt + V(0, 1.0, -0.1)
			r.block(
				a.head,
				at,
				V(1.1, 0.9, 0.95),
				rgb(236, 190, 110),
				"keep",
				nil,
				CFrame.Angles(0.3, 0.5, 0.2)
			)
		elseif cargo == "leaf" then
			local tilt = CFrame.Angles(0, 0, 0.18)
			local at = a.headAt + V(0, 1.25, -0.35)
			r.egg(a.head, at, V(0.16, 1.7, 2.6), rgb(104, 186, 78), "keep", { shadow = true }, tilt)
		end
		return r.finish(2.4, 0.4)
	end
end

local function digger(r: R)
	local a = ant(r, {
		color = rgb(192, 112, 66),
		head = V(1.5, 1.25, 1.2),
		jaw = 0.85,
		jawThick = 0.42,
		jawColor = rgb(120, 100, 92),
		antennae = false,
	})
	-- seed-husk hard hat: brim, dome, stem
	local yellow = rgb(255, 200, 48)
	r.disc(
		a.head,
		CFrame.new(a.headAt + V(0, 0.46, 0.12)) * CFrame.Angles(0.24, 0, 0),
		0.14,
		1.6,
		yellow,
		nil,
		{ shadow = true }
	)
	r.egg(a.head, a.headAt + V(0, 0.5, 0.18), V(1.3, 1.1, 1.25), yellow, "keep")
	r.limb(a.head, a.headAt + V(0, 0.95, 0.24), a.headAt + V(0, 1.35, 0.42), 0.2, rgb(140, 96, 50))
	return r.finish(2.4, 0.5)
end

return {
	builders = {
		ant = guard,
		soldier = soldier,
		spitter = spitter(rgb(112, 124, 52), rgb(196, 214, 60), false),
		venom_adept = spitter(rgb(84, 52, 112), rgb(170, 84, 214), true),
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
