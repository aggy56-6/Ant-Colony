--!strict
-- Beetles: a domed shell with the colony stripe down the middle, then horns, jaws or a cannon.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Pose)
local Rigger = require(script.Parent.Rigger)
local K, BODY = Pose.Kind, Rigger.BODY
local V, rgb = Vector3.new, Kit.rgb
type R = Rigger.Rigger

type Beetle = {
	shell: Color3,
	front: Color3, -- pronotum and head
	leg: Color3,
	shellSize: Vector3?,
	frontSize: Vector3?,
	headSize: Vector3?,
	shine: number?,
	thick: number?,
	collar: boolean?, -- colony ring where the shell meets the front plate
	y: number?, -- body centre height
	antennae: boolean?,
}
type Built = {
	head: number,
	headAt: Vector3,
	shellAt: Vector3,
	shell: Vector3,
	frontAt: Vector3,
	front: Vector3,
}

local function beetle(r: R, o: Beetle): Built
	local y = o.y or 1.3
	local shell = o.shellSize or V(2.5, 1.7, 3.0)
	local front = o.frontSize or V(2.0, 1.35, 1.2)
	local head = o.headSize or V(1.2, 0.95, 1.05)
	local look: Kit.Look = { reflectance = o.shine, shadow = true }
	local shellAt = V(0, y, 0.75)
	local frontAt = V(0, y - 0.02, shellAt.Z - shell.Z / 2 - front.Z * 0.12)
	local headAt = V(0, y - 0.1, frontAt.Z - front.Z / 2 - head.Z * 0.22)
	r.egg(BODY, shellAt, shell, o.shell, "keep", look)
	r.egg(BODY, frontAt, front, o.front, "keep", look)
	r.egg(BODY, shellAt + V(0, 0.02, 0), V(shell.X * 0.5, shell.Y * 1.08, shell.Z * 1.02), r.colony, "colony")
	if o.collar ~= false then
		r.egg(
			BODY,
			V(0, y, (shellAt.Z - shell.Z / 2 + frontAt.Z) / 2 + front.Z * 0.18),
			V(front.X * 1.06, front.Y * 1.12, front.Z * 0.5),
			r.colony
		)
	end
	local hj = r.joint(K.Head, frontAt + V(0, 0, -front.Z * 0.3), BODY)
	r.egg(hj, headAt, head, o.front, nil, look)
	r.eyes(hj, headAt + V(head.X * 0.33, head.Y * 0.32, -head.Z * 0.22), head.Y * 0.5)
	if o.antennae ~= false then
		for side = -1, 1, 2 do
			local root = headAt + V(side * head.X * 0.28, head.Y * 0.25, -head.Z * 0.3)
			local a = r.joint(K.Antenna, root, hj, { side = side, phase = side })
			r.taper(a, root, root + V(side * 0.75, 0.3, -0.6), 0.14, o.leg)
		end
	end
	local thick = o.thick or 0.34
	local knee = shell.X / 2 + 0.3
	r.legs({
		at = { frontAt.Z + 0.1, 0.3, 1.25 },
		foot = { frontAt.Z - 0.55, 0.35, 2.0 },
		hip = y - 0.15,
		knee = knee,
		reach = knee + 0.45,
		thick = thick,
		color = o.leg,
	})
	return { head = hj, headAt = headAt, shellAt = shellAt, shell = shell, frontAt = frontAt, front = front }
end

local function pincers(r: R, b: Built, length: number, thick: number, color: Color3)
	for side = -1, 1, 2 do
		local root = b.headAt + V(side * 0.3, -0.12, -0.35)
		local j = r.joint(K.Jaw, root, b.head, { side = side })
		r.taper(j, root, root + V(-side * 0.12, 0.04, -length), thick, color)
	end
end

local function ground(r: R)
	local green = rgb(28, 98, 84)
	local b = beetle(r, { shell = green, front = rgb(24, 66, 74), leg = rgb(28, 40, 46), shine = 0.12 })
	pincers(r, b, 0.85, 0.24, rgb(30, 34, 40))
	return r.finish(3.4, 0.9)
end

local function bombardier(r: R)
	local orange = rgb(222, 112, 40)
	local b = beetle(r, {
		shell = rgb(44, 58, 104),
		front = orange,
		leg = rgb(196, 92, 34),
		shellSize = V(2.1, 1.6, 2.5),
		frontSize = V(1.3, 1.15, 1.2),
		headSize = V(1.15, 1.0, 1.0),
		collar = false,
		shine = 0.08,
	})
	-- the cannon swings up over the back to fire forward
	local pivot = b.shellAt + V(0, 0.1, b.shell.Z * 0.36)
	local gun = r.joint(K.Abdomen, pivot, BODY, { amp = -0.9 })
	local dir = V(0, 0.35, 0.94)
	r.limb(gun, pivot, pivot + dir * 1.15, 1.05, orange, "keep", { shadow = true })
	r.limb(gun, pivot + dir * 0.75, pivot + dir * 1.32, 1.22, rgb(62, 48, 52))
	r.limb(
		gun,
		pivot + dir * 1.1,
		pivot + dir * 1.38,
		0.8,
		rgb(255, 176, 50),
		nil,
		{ material = Enum.Material.Neon }
	)
	return r.finish(3, 0.15, -0.15)
end

local function stag(r: R)
	local brown = rgb(84, 38, 28)
	local b = beetle(r, {
		shell = brown,
		front = rgb(54, 28, 26),
		leg = rgb(44, 26, 26),
		shellSize = V(2.3, 1.55, 2.6),
		frontSize = V(2.15, 1.35, 1.05),
		headSize = V(1.75, 1.05, 1.1),
		shine = 0.12,
		thick = 0.36,
		antennae = false,
	})
	local horn = rgb(196, 92, 44)
	for side = -1, 1, 2 do
		local root = b.headAt + V(side * 0.55, 0.05, -0.35)
		local j = r.joint(K.Jaw, root, b.head, { side = side })
		local elbow = root + V(side * 0.75, 0.2, -0.85)
		local tip = root + V(-side * 0.1, 0.5, -2.35)
		r.limb(j, root, elbow, 0.46, horn)
		r.taper(j, elbow + V(0, 0, 0.12), tip, 0.32, horn)
		r.limb(BODY, root, tip, 0.4, horn, "only")
	end
	return r.finish(3, 1.0)
end

local function hercules(r: R)
	local olive = rgb(196, 176, 74)
	local black = rgb(36, 30, 32)
	local b = beetle(r, {
		shell = olive,
		front = black,
		leg = black,
		shellSize = V(2.9, 2.0, 3.1),
		frontSize = V(2.5, 1.75, 1.5),
		headSize = V(1.3, 1.05, 1.2),
		shine = 0.1,
		thick = 0.42,
		y = 1.5,
		antennae = false,
	})
	-- upper horn sweeps from the back plate, lower horn from the head; they close like a clamp
	local up = b.frontAt + V(0, 0.45, -0.35)
	r.limb(BODY, up, up + V(0, 0.55, -2.6), 0.55, black, "only")
	r.limb(BODY, up, up + V(0, 0.75, -1.35), 0.62, black, nil, { shadow = true })
	r.limb(BODY, up + V(0, 0.68, -1.2), up + V(0, 0.55, -2.6), 0.46, black)
	r.taper(BODY, up + V(0, 0.6, -2.45), up + V(0, 0.05, -3.2), 0.32, black)
	r.egg(BODY, up + V(0, 0.38, -1.75), V(0.3, 0.55, 0.5), rgb(226, 170, 70))
	local low = b.headAt + V(0, 0.05, -0.4)
	local arm = r.joint(K.Arm, low, b.head, { amp = -0.5 })
	r.limb(arm, low, low + V(0, 0.05, -1.3), 0.48, black)
	r.taper(arm, low + V(0, 0.05, -1.15), low + V(0, 0.75, -2.0), 0.34, black)
	for side = -1, 1, 2 do
		for i = 0, 2 do
			r.egg(
				BODY,
				b.shellAt + V(side * (0.88 - i * 0.05), 0.62 - math.abs(i - 1) * 0.06, -0.7 + i * 0.75),
				V(0.42, 0.42, 0.42),
				black
			)
		end
	end
	return r.finish(3.2, 1.0, 0.12)
end

local function ladybird(r: R)
	local ink = rgb(36, 30, 36)
	local b = beetle(r, {
		shell = rgb(226, 56, 44),
		front = ink,
		leg = ink,
		shellSize = V(3.0, 2.3, 3.0),
		frontSize = V(1.9, 1.35, 1.1),
		headSize = V(1.3, 1.05, 0.95),
		shine = 0.12,
		collar = false,
		antennae = false,
		y = 1.35,
	})
	for side = -1, 1, 2 do
		r.egg(BODY, b.shellAt + V(side * 1.0, 0.68, -0.55), V(0.62, 0.62, 0.7), ink)
		r.egg(BODY, b.shellAt + V(side * 0.95, 0.68, 0.6), V(0.6, 0.62, 0.66), ink)
	end
	return r.finish(3, 0.8)
end

local function weevil(r: R)
	local moss, dark = rgb(96, 116, 92), rgb(52, 58, 56)
	local b = beetle(r, {
		shell = moss,
		front = rgb(78, 94, 80),
		leg = dark,
		shellSize = V(2.7, 2.1, 2.9),
		frontSize = V(1.9, 1.5, 1.2),
		headSize = V(1.15, 1.05, 1.0),
		shine = 0.05,
		thick = 0.42,
		antennae = false,
		y = 1.45,
	})
	-- the snout is the weapon: a long, bent beak with a hard tip
	local root = b.headAt + V(0, -0.05, -0.25)
	local bend = root + V(0, 0.05, -1.1)
	local beak = r.joint(K.Arm, root, b.head, { amp = -0.45 })
	r.limb(beak, root, bend, 0.52, dark)
	r.taper(beak, bend + V(0, 0.05, 0.1), bend + V(0, -0.55, -0.95), 0.4, dark)
	r.limb(BODY, root, bend + V(0, -0.5, -0.9), 0.46, dark, "only")
	for side = -1, 1, 2 do
		r.taper(beak, bend, bend + V(side * 0.75, 0.5, -0.35), 0.16, rgb(176, 128, 78))
	end
	return r.finish(2.8, 1.1)
end

local function antlion(r: R)
	local sand, tan = rgb(204, 170, 112), rgb(150, 112, 70)
	local b = beetle(r, {
		shell = sand,
		front = tan,
		leg = tan,
		shellSize = V(3.1, 1.7, 3.2),
		frontSize = V(1.5, 1.05, 1.0),
		headSize = V(1.7, 0.95, 1.2),
		collar = false,
		antennae = false,
		thick = 0.32,
		y = 1.25,
	})
	local jaw = rgb(110, 62, 40)
	for side = -1, 1, 2 do
		local root = b.headAt + V(side * 0.6, -0.05, -0.4)
		local j = r.joint(K.Jaw, root, b.head, { side = side })
		local elbow = root + V(side * 0.6, 0.1, -1.0)
		local tip = root + V(-side * 0.4, 0.3, -2.1)
		r.limb(j, root, elbow, 0.4, jaw)
		r.taper(j, elbow + V(0, 0, 0.1), tip, 0.27, jaw)
		r.limb(BODY, root, tip, 0.36, jaw, "only")
	end
	return r.finish(2.8, 0.3, 0.2)
end

local function cricket(r: R)
	local green, dark = rgb(122, 172, 66), rgb(70, 104, 46)
	local y = 1.55
	r.egg(BODY, V(0, y, 0.75), V(1.45, 1.4, 3.3), green, "keep", { shadow = true })
	r.egg(BODY, V(0, y + 0.12, 0.7), V(0.95, 1.36, 3.0), r.colony, "colony") -- folded wing cases
	r.egg(BODY, V(0, y + 0.05, -0.85), V(1.5, 1.45, 1.2), dark, nil, { shadow = true })
	local hj = r.joint(K.Head, V(0, y, -1.2), BODY)
	r.egg(hj, V(0, y, -1.7), V(1.25, 1.35, 1.0), green, nil, { shadow = true })
	r.eyes(hj, V(0.42, y + 0.35, -1.92), 0.56)
	for side = -1, 1, 2 do
		local root = V(side * 0.25, y + 0.55, -1.9)
		local a = r.joint(K.Antenna, root, hj, { side = side, phase = side })
		r.taper(a, root, root + V(side * 0.7, 1.0, 0.5), 0.12, dark)
		-- the great hind legs: knees high above the back
		local hip = V(side * 0.6, y - 0.1, 0.9)
		local knee = V(side * 1.35, y + 1.35, 2.0)
		local leg =
			r.joint(K.Tibia, hip, BODY, { side = side, amp = 0.2, phase = if side < 0 then 0 else math.pi })
		r.egg(
			leg,
			(hip + knee) / 2,
			V(0.62, 0.72, (knee - hip).Magnitude + 0.5),
			green,
			"keep",
			{ shadow = true },
			CFrame.lookAt(Vector3.zero, knee - hip)
		)
		r.taper(leg, knee, V(side * 1.55, 0.13, 2.75), 0.26, dark)
	end
	r.legs({
		at = { -0.75, 0 },
		foot = { -1.35, -0.1 },
		hip = y - 0.45,
		knee = 1.0,
		reach = 1.35,
		thick = 0.24,
		color = dark,
	})
	return r.finish(4.4, 1.6, 0.1)
end

local function firefly(r: R)
	local dark = rgb(58, 48, 60)
	local y = 1.35
	local glow = rgb(222, 255, 90)
	r.egg(BODY, V(0, y, -0.55), V(1.7, 1.15, 1.25), rgb(232, 92, 70), "keep", { shadow = true })
	r.egg(BODY, V(0, y + 0.08, -0.5), V(0.9, 1.2, 1.32), r.colony, "colony")
	r.egg(BODY, V(0, y, 0.45), V(1.35, 1.1, 1.5), dark, nil, { shadow = true })
	local aj = r.joint(K.Abdomen, V(0, y, 0.7), BODY, { amp = 0.7 })
	r.egg(aj, V(0, y - 0.05, 1.75), V(1.5, 1.35, 2.0), glow, "keep", { material = Enum.Material.Neon })
	local hj = r.joint(K.Head, V(0, y, -1.0), BODY)
	r.egg(hj, V(0, y, -1.45), V(1.25, 1.05, 1.05), dark, nil, { shadow = true })
	r.eyes(hj, V(0.4, y + 0.25, -1.68), 0.52)
	for side = -1, 1, 2 do
		-- raised shell halves, then the working wings
		r.egg(
			BODY,
			V(side * 1.0, y + 0.85, 0.35),
			V(0.95, 0.28, 2.1),
			dark,
			nil,
			{ shadow = true },
			CFrame.Angles(0.35, side * -0.5, side * 0.75)
		)
		local root = V(side * 0.35, y + 0.4, 0.2)
		local w = r.joint(K.Wing, root, BODY, { side = side, amp = 0.55, rate = 42 })
		r.egg(
			w,
			root + V(side * 1.5, 0.1, 0.5),
			V(3.0, 0.08, 1.3),
			rgb(236, 240, 220),
			"keep",
			{ transparency = 0.4 },
			CFrame.Angles(0, side * -0.3, 0)
		)
		local a = r.joint(K.Antenna, V(side * 0.3, y + 0.4, -1.75), hj, { side = side, phase = side })
		r.taper(a, V(side * 0.3, y + 0.4, -1.75), V(side * 0.95, y + 0.95, -2.4), 0.14, dark)
	end
	r.legs({
		at = { -0.7, 0.3 },
		foot = { -1.1, 0.8 },
		hip = y - 0.3,
		knee = 0.95,
		reach = 1.3,
		thick = 0.2,
		color = dark,
	})
	return r.finish(2.6, 0.2, 0.55)
end

return {
	builders = {
		beetle = ground,
		bombardier = bombardier,
		stag = stag,
		hercules = hercules,
		firefly = firefly,
		ladybird = ladybird,
		weevil = weevil,
		antlion = antlion,
		cricket = cricket,
	} :: { [string]: (R) -> Pose.Rig },
}
