--!strict
-- The fighters of "Last Ant Standing" and the retired champion who lets people in. Built with the same Rigger as every
-- other ant, but with fewer parts and bolder shapes: they are seen small, from above, dozens at a time. Each kind has its
-- own colour and outline, and only the champion is blue.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Parent.Ants.Pose)
local Rigger = require(script.Parent.Parent.Ants.Rigger)
local K, ROOT, BODY = Pose.Kind, Rigger.ROOT, Rigger.BODY
local V, rgb, turn = Vector3.new, Kit.rgb, CFrame.Angles
type R = Rigger.Rigger

local INK, IVORY, GOLD = Rigger.INK, rgb(255, 242, 214), rgb(255, 200, 70)
local NEON: Kit.Look = { material = Enum.Material.Neon }

-- What a kind needs besides its joints.
export type Extra = {
	sticks: { Stick }?, -- one-piece legs
	swell: { number }?, -- parts that grow and glow before it bursts
	halo: { number }?, -- parts that stay on the ground
	crown: { number }?, -- parts that are lost on dying
}
-- A leg of one piece, for creatures that come in crowds. `hip` and `foot` in studs, seen from the body and the ground.
export type Stick = { part: number, hip: Vector3, foot: Vector3, phase: number, side: number }
type Builder = (r: R, scale: number, colour: Color3) -> (Pose.Rig, Extra)

type Look = {
	color: Color3,
	rump: Color3?,
	chest: Vector3,
	head: Vector3,
	tail: Vector3,
	tailTilt: number?,
	jaw: number, -- length; 0 = none
	jawThick: number?,
	jawColor: Color3?,
	eye: number,
	leg: number,
	legColor: Color3?,
	knee: number,
	reach: number?,
	antennae: number?, -- thickness
	curl: number?,
}
type Built = { head: number, abdomen: number, headAt: Vector3, tailAt: Vector3 }

-- Head, one chest block with a waist, abdomen, jaws and six jointed legs.
local function ant(r: R, o: Look): Built
	local look: Kit.Look = { material = Rigger.GRAIN, shadow = true }
	local deep, dark = Kit.shade(o.color, -0.2), Kit.shade(o.color, -0.42)
	local headAt = V(0, 1.46, -0.7 - o.head.Z / 2)
	local tailAt = V(0, 1.42 + o.tail.Y * 0.08, 0.72 + o.tail.Z / 2)
	r.block(BODY, V(0, 1.34, -0.26), o.chest, Kit.shade(o.color, 0.12), nil, look)
	r.block(BODY, V(0, 1.24, 0.5), V(0.46, 0.5, 0.7), deep, nil, look)

	local head = r.joint(K.Head, V(0, 1.4, -0.7), BODY)
	r.block(head, headAt, o.head, o.color, nil, look)
	r.eyes(head, headAt, o.head, o.eye)
	if o.antennae then
		local root = headAt + V(o.head.X * 0.26, o.head.Y * 0.42, -o.head.Z * 0.3)
		r.antenna(head, root, root + V(0.42, 0.8, -0.1), root + V(0.84, 0.36, -1.05), o.antennae, dark)
	end
	if o.jaw > 0 then
		local thick = o.jawThick or 0.3
		local shell = o.jawColor or IVORY
		for side = -1, 1, 2 do
			local root = headAt + V(side * o.head.X * 0.3, -o.head.Y * 0.26, -o.head.Z * 0.42)
			local jaw = r.joint(K.Jaw, root, head, { side = side })
			local bend = root + V(side * o.jaw * 0.24, 0, -o.jaw)
			r.limb(jaw, root, bend, thick, shell)
			r.block(
				jaw,
				bend + V(-side * thick * 0.7, 0, -thick * 0.1),
				V(thick * 1.9, thick * 0.94, thick * 0.94),
				shell,
				nil,
				nil,
				turn(0, side * 0.35, 0)
			)
		end
	end

	local abdomen = r.joint(K.Abdomen, V(0, 1.24, 0.66), BODY, { amp = o.curl or 0.15 })
	r.block(abdomen, tailAt, o.tail, o.rump or o.color, nil, look, turn(o.tailTilt or 0, 0, 0))
	r.legs({
		at = { -0.5, -0.06, 0.34 },
		foot = { -1.5, 0.02, 1.55 },
		hip = 1.12,
		spread = o.chest.X * 0.4,
		knee = o.knee,
		kneeY = 1.98,
		reach = o.reach or o.knee + 0.6,
		thick = o.leg,
		color = o.legColor or o.color,
		shin = Kit.shade(o.legColor or o.color, -0.24),
	})
	return { head = head, abdomen = abdomen, headAt = headAt, tailAt = tailAt }
end

local Rigs = {}
local builders: { [string]: Builder } = {}
Rigs.builders = builders

-- Blue shell, golden crest and shoulders, a cape in the player's colour, and a ring of light on the ground, so the eye
-- finds it again after every scuffle.
function builders.champion(r, _, colour)
	local blue = rgb(34, 128, 255)
	r.disc(ROOT, CFrame.new(0, 0.1, 0.1), 0.08, 5.4, rgb(70, 214, 255), nil, {
		material = Enum.Material.Neon,
		transparency = 0.35,
	})
	r.disc(ROOT, CFrame.new(0, 0.16, 0.1), 0.08, 4.5, rgb(20, 66, 120), nil, { transparency = 0.5 })
	local a = ant(r, {
		color = blue,
		rump = rgb(70, 160, 255),
		chest = V(1.1, 0.96, 1.05),
		head = V(1.8, 1.4, 1.45),
		tail = V(1.6, 1.4, 1.7),
		jaw = 0.8,
		jawThick = 0.36,
		eye = 0.46,
		leg = 0.27,
		knee = 1.22,
		antennae = 0.18,
	})
	-- crest: three plumes, highest in front
	for i, size in { V(0.42, 1, 0.55), V(0.42, 0.8, 0.55), V(0.42, 0.55, 0.5) } do
		r.block(
			a.head,
			a.headAt + V(0, 0.66 + size.Y / 2, -0.62 + i * 0.44),
			size,
			Kit.shade(GOLD, (2 - i) * 0.14),
			nil,
			{ shadow = false },
			turn(0.22, 0, 0)
		)
	end
	r.block(a.head, a.headAt + V(0, 0.72, 0.1), V(1.3, 0.16, 1.3), GOLD, nil, { reflectance = 0.08 })
	r.block(BODY, V(0, 1.86, -0.24), V(1.4, 0.2, 0.86), GOLD, nil, { reflectance = 0.08 })
	-- cape: two lengths, the second swinging after the first
	local cloth: Kit.Look = { material = Enum.Material.Fabric, shadow = true }
	local cape = r.joint(K.Sway, V(0, 1.96, 0.1), BODY, { amp = 0.05 })
	r.block(cape, V(0, 2.32, 0.86), V(1.5, 0.12, 1.7), colour, nil, cloth, turn(-0.4, 0, 0))
	local tip = r.joint(K.Sway, V(0, 2.62, 1.62), cape, { amp = 0.11, phase = -1 })
	r.block(tip, V(0, 2.62, 2.36), V(1.8, 0.12, 1.56), Kit.shade(colour, 0.12), nil, cloth, turn(0.04, 0, 0))
	r.block(tip, V(0, 2.6, 3.08), V(1.84, 0.16, 0.2), GOLD, nil, nil, turn(0.04, 0, 0))
	return r.finish(3.7, 0.9, 0.05, { bob = 0.14, lean = 0.05 }), { halo = { 1, 2 } }
end

-- Small, red, all head: thirteen parts, because they come in crowds.
function builders.nipper(r, scale)
	local red = rgb(226, 52, 44)
	local look: Kit.Look = { material = Rigger.GRAIN, shadow = true }
	r.block(BODY, V(0, 1, 0), V(0.7, 0.66, 1.1), Kit.shade(red, -0.2), nil, look)
	local head = r.joint(K.Head, V(0, 1.05, -0.45), BODY)
	local headAt, size = V(0, 1.14, -1.05), V(1.5, 1.16, 1.2)
	r.block(head, headAt, size, red, nil, look)
	for side = -1, 1, 2 do
		r.block(
			head,
			headAt + V(side * 0.52, 0.2, -0.44),
			V(0.44, 0.5, 0.4),
			rgb(255, 236, 120),
			nil,
			nil,
			turn(0, 0, side * 0.3)
		)
		local root = headAt + V(side * 0.42, -0.3, -0.5)
		local jaw = r.joint(K.Jaw, root, head, { side = side })
		r.block(
			jaw,
			root + V(side * 0.1, 0, -0.42),
			V(0.32, 0.28, 0.95),
			IVORY,
			nil,
			nil,
			turn(0, side * 0.3, 0)
		)
	end
	local tail = r.joint(K.Abdomen, V(0, 1, 0.5), BODY, { amp = 0.15 })
	r.block(tail, V(0, 1.16, 1.2), V(1.15, 1, 1.3), Kit.shade(red, -0.34), nil, look)
	local sticks: { Stick } = {}
	for i, z in { -0.42, 0, 0.42 } do
		for side = -1, 1, 2 do
			local hip = V(side * 0.3, 0.98, z)
			local foot = V(side * (1.5 + i % 2 * -0.12), 0, z * 3)
			local length = (foot - hip).Magnitude
			table.insert(sticks, {
				part = #r.model:GetChildren() + 1,
				hip = (hip - V(0, 1.2, 0)) * scale,
				foot = foot * scale,
				phase = (if i % 2 == 1 then 0 else 0.5) + (if side < 0 then 0.5 else 0),
				side = side,
			})
			r.block(ROOT, V(side, 0.5, z), V(0.24, length, 0.24), Kit.shade(red, -0.42))
		end
	end
	return r.finish(3, 1.3, nil, { bob = 0.22, roll = 0.1, lift = 0.4 }), { sticks = sticks }
end

-- Green, tail up and glowing: the danger points at you.
function builders.spitter(r)
	local green, acid = rgb(66, 146, 70), rgb(176, 240, 62)
	local a = ant(r, {
		color = green,
		rump = rgb(120, 206, 62),
		chest = V(0.9, 0.8, 1),
		head = V(1.15, 1, 1.1),
		tail = V(1.8, 1.6, 1.8),
		tailTilt = 0.3,
		jaw = 0,
		eye = 0.38,
		leg = 0.2,
		knee = 1.3,
		reach = 2.05,
		antennae = 0.15,
		curl = -1.15,
	})
	r.block(
		a.abdomen,
		a.tailAt + V(0, 0.4, 1.12),
		V(0.8, 0.8, 0.6),
		Kit.shade(green, -0.3),
		nil,
		nil,
		turn(0.3, 0, 0)
	)
	r.block(a.abdomen, a.tailAt + V(0, 0.48, 1.44), V(0.56, 0.56, 0.4), acid, nil, NEON, turn(0.3, 0, 0))
	for side = -1, 1, 2 do -- glands shining through
		r.block(
			a.abdomen,
			a.tailAt + V(side * 0.62, 0.3, -0.1),
			V(0.66, 1.2, 0.7),
			acid,
			nil,
			NEON,
			turn(0.3, 0, 0)
		)
	end
	return r.finish(3.2, 0.25, 0.12), {}
end

-- A walking gate: broad as it is long, plum-dark, with a pair of ivory horns swept forward and plates on its back.
function builders.brute(r)
	local hide, plate = rgb(92, 62, 122), rgb(62, 44, 88)
	local a = ant(r, {
		color = hide,
		rump = Kit.shade(hide, -0.12),
		chest = V(1.75, 1.35, 1.35),
		head = V(1.95, 1.4, 1.25),
		tail = V(1.9, 1.6, 1.6),
		jaw = 0,
		eye = 0.36,
		leg = 0.42,
		legColor = rgb(76, 52, 100),
		knee = 1.5,
		reach = 1.95,
	})
	for side = -1, 1, 2 do
		local root = a.headAt + V(side * 0.92, 0.1, 0)
		local bend = root + V(side * 0.72, 0.16, -0.5)
		r.limb(a.head, root, bend, 0.5, IVORY, nil, { shadow = true })
		r.limb(a.head, bend + V(0, 0, 0.12), bend + V(-side * 0.16, 0.3, -1.3), 0.36, Kit.shade(IVORY, -0.08))
		-- a scowl
		r.block(
			a.head,
			a.headAt + V(side * 0.56, 0.52, -0.56),
			V(0.9, 0.26, 0.34),
			plate,
			nil,
			nil,
			turn(0, 0, side * 0.32)
		)
	end
	r.block(a.head, a.headAt + V(0, -0.36, -0.66), V(0.9, 0.5, 0.3), Kit.shade(hide, 0.3)) -- snout
	r.block(BODY, V(0, 2.16, -0.2), V(1.4, 0.34, 1.05), plate, nil, { shadow = true })
	r.block(a.abdomen, a.tailAt + V(0, 0.92, -0.1), V(1.3, 0.34, 1.1), plate, nil, { shadow = true })
	return r.finish(2.7, 0.8, 0.05, { bob = 0.2, roll = 0.08, lift = 0.42 }), {}
end

-- A tiny head behind a swollen orange belly full of light.
function builders.burster(r)
	local skin, glow = rgb(196, 92, 30), rgb(255, 176, 40)
	local a = ant(r, {
		color = skin,
		chest = V(0.8, 0.7, 0.9),
		head = V(1, 0.86, 0.9),
		tail = V(1.5, 1.3, 1.4),
		jaw = 0,
		eye = 0.34,
		leg = 0.22,
		knee = 1.45,
		reach = 2.1,
		antennae = 0.16,
	})
	local swell = { #r.model:GetChildren() + 1 }
	local belly = a.tailAt + V(0, 0.45, 0.35)
	r.block(a.abdomen, belly, V(2.3, 2.1, 2.3), glow, nil, NEON)
	-- a cage of dark straps keeps it in
	for _, size in { V(2.46, 0.44, 2.46), V(0.44, 2.26, 2.46), V(2.46, 2.26, 0.44) } do
		table.insert(swell, #r.model:GetChildren() + 1)
		r.block(a.abdomen, belly, size, Kit.shade(skin, -0.3), nil, { shadow = false })
	end
	return r.finish(2.9, 0.5, nil, { bob = 0.26, roll = 0.13 }), { swell = swell }
end

-- The boss of every fifth wave: magenta and black, a crown, a mantle, an egg-heavy tail.
function builders.matriarch(r)
	local shell, night = rgb(196, 44, 132), rgb(70, 26, 72)
	local a = ant(r, {
		color = shell,
		rump = shell,
		chest = V(1.35, 1.15, 1.2),
		head = V(1.75, 1.35, 1.35),
		tail = V(1.9, 1.65, 2.2),
		jaw = 0.95,
		jawThick = 0.38,
		eye = 0.42,
		leg = 0.3,
		legColor = night,
		knee = 1.6,
		reach = 2.35,
		antennae = 0.17,
		curl = 0.9,
	})
	for i = 0, 1 do -- bands
		r.block(
			a.abdomen,
			a.tailAt + V(0, 0, -0.5 + i * 0.85),
			V(2.02, 1.77, 0.34),
			night,
			nil,
			{ shadow = false }
		)
	end
	r.block(a.abdomen, a.tailAt + V(0, -0.06, 1.26), V(1.3, 1.1, 0.5), Kit.shade(shell, -0.25))
	local crown = {}
	local function jewel(at: Vector3, size: Vector3, color: Color3, look: Kit.Look?)
		table.insert(crown, #r.model:GetChildren() + 1)
		r.block(a.head, a.headAt + at, size, color, nil, look)
	end
	jewel(V(0, 0.82, 0.1), V(1.4, 0.34, 1.2), GOLD, { reflectance = 0.1 })
	for i = -1, 1 do
		local tall = if i == 0 then 0.9 else 0.6
		jewel(V(i * 0.52, 0.95 + tall / 2, -0.36), V(0.28, tall, 0.28), GOLD)
		jewel(V(i * 0.52, 0.95 + tall / 2, 0.56), V(0.28, tall, 0.28), Kit.shade(GOLD, -0.12))
	end
	jewel(V(0, 0.84, -0.54), V(0.36, 0.36, 0.14), rgb(90, 240, 255), NEON)
	-- mantle of spines, so she reads as a boss from straight above
	for side = -1, 1, 2 do
		r.limb(BODY, V(side * 0.5, 1.8, -0.4), V(side * 1.2, 2.7, 0.1), 0.34, night, nil, { shadow = true })
		r.limb(BODY, V(side * 0.4, 1.8, 0.2), V(side * 0.85, 2.6, 0.8), 0.28, night)
	end
	return r.finish(3.6, 0.9, 0.12, { bob = 0.16, roll = 0.05 }), { crown = crown }
end

-- The host: a champion long retired. Same crest, moth-eaten; a scar over one eye, half an antenna, a champion's belt
-- that no longer quite fits, and his boxing gloves.
function builders.host(r, scale, colour)
	local rust, old = rgb(206, 116, 58), rgb(224, 178, 84)
	local a = ant(r, {
		color = rust,
		rump = Kit.shade(rust, -0.08),
		chest = V(1.2, 1.05, 1.1),
		head = V(1.85, 1.5, 1.5),
		tail = V(1.85, 1.65, 1.8),
		jaw = 0.62,
		jawThick = 0.38,
		eye = 0.46,
		leg = 0.3,
		knee = 1.2,
	})
	-- one antenna whole, the other a bandaged stub
	local dark = Kit.shade(rust, -0.42)
	local root = a.headAt + V(0.46, 0.66, -0.44)
	local scape = r.joint(K.Antenna, root, a.head, { side = 1, phase = 1 })
	local elbow = root + V(0.4, 0.86, -0.1)
	r.limb(scape, root, elbow, 0.19, dark)
	local feeler = r.joint(K.Feeler, elbow, scape, { side = 1, phase = 1 })
	r.limb(feeler, elbow, root + V(0.84, 0.4, -1.1), 0.15, dark)
	local stub = a.headAt + V(-0.46, 0.66, -0.44)
	local broken = r.joint(K.Antenna, stub, a.head, { side = -1, phase = -1, amp = 1.6 })
	r.limb(broken, stub, stub + V(-0.18, 0.44, -0.06), 0.2, dark)
	r.block(broken, stub + V(-0.2, 0.5, -0.07), V(0.3, 0.2, 0.3), rgb(250, 244, 230))
	-- scar through the left eye, and a plaster on the rump
	for i, x in { -0.62, -0.42 } do
		r.block(
			a.head,
			a.headAt + V(x, 0.42 - i * 0.1, -0.77),
			V(0.12, if i == 1 then 0.8 else 0.4, 0.06),
			rgb(255, 206, 178),
			nil,
			nil,
			turn(0, 0, 0.5)
		)
	end
	for i = 0, 1 do
		r.block(
			a.abdomen,
			a.tailAt + V(0.5, 0.86, 0.2),
			V(0.26, 0.08 + i * 0.03, 0.86),
			rgb(250, 226, 190),
			nil,
			nil,
			turn(0, 0.8 + i * math.pi / 2, 0)
		)
	end
	r.block(a.head, a.headAt + V(0, -0.46, -0.78), V(1.1, 0.3, 0.2), rgb(250, 244, 230)) -- moustache
	for side = -1, 1, 2 do
		r.block(
			a.head,
			a.headAt + V(side * 0.66, -0.54, -0.76),
			V(0.46, 0.24, 0.2),
			rgb(250, 244, 230),
			nil,
			nil,
			turn(0, 0, side * -0.5)
		)
	end
	for i, tall in { 0.62, 0.44, 0.3 } do -- what is left of the crest
		r.block(
			a.head,
			a.headAt + V(if i == 2 then 0.08 else 0, 0.72 + tall / 2, -0.6 + i * 0.42),
			V(0.36, tall, 0.4),
			old,
			nil,
			nil,
			turn(0.25, 0, if i == 2 then -0.3 else 0.1)
		)
	end
	-- the belt, with its plate where everyone sees it
	r.block(BODY, V(0, 1.36, -0.5), V(1.36, 0.46, 0.7), INK)
	r.block(BODY, V(0, 1.95, -0.34), V(0.86, 0.14, 0.86), GOLD, nil, { material = Enum.Material.Metal })
	r.block(BODY, V(0, 2.04, -0.34), V(0.4, 0.1, 0.4), rgb(236, 66, 72), nil, NEON, turn(0, math.pi / 4, 0))
	local cloth: Kit.Look = { material = Enum.Material.Fabric, shadow = true }
	local cape = r.joint(K.Sway, V(0, 1.9, 0.1), BODY, { amp = 0.06 })
	r.block(cape, V(0, 2.12, 0.72), V(1.4, 0.12, 1.3), colour, nil, cloth, turn(-0.26, 0, 0))
	local tip = r.joint(K.Sway, V(0, 2.3, 1.34), cape, { amp = 0.12, phase = -1 })
	r.block(
		tip,
		V(-0.36, 2.42, 1.86),
		V(0.72, 0.12, 1.1),
		Kit.shade(colour, 0.1),
		nil,
		cloth,
		turn(-0.1, 0, 0)
	)
	r.block(tip, V(0.4, 2.4, 1.68), V(0.7, 0.12, 0.76), Kit.shade(colour, -0.1), nil, cloth, turn(-0.1, 0, 0))
	local rig = r.finish(3.4, 0.9, 0.05, { bob = 0.2, roll = 0.09 })
	-- he never took the gloves off
	for _, leg in rig.legs do
		for i, part in rig.parts do
			if leg.row == 1 and rig.owner[i] == leg.foot then
				part.Size = V(0.72, 0.7, 0.86) * scale
				part.Color = rgb(228, 44, 50)
			elseif leg.row == 1 and rig.owner[i] == leg.tibia then
				part.Color = rgb(250, 244, 230) -- tape
			end
		end
	end
	return rig, {}
end

return Rigs
