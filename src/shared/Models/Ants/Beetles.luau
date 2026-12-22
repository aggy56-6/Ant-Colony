--!strict
-- Beetles: a stepped block shell with the colony stripe down the middle, then horns, jaws or a cannon.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Pose)
local Rigger = require(script.Parent.Rigger)
local K, BODY = Pose.Kind, Rigger.BODY
local V, rgb, turn = Vector3.new, Kit.rgb, CFrame.Angles
type R = Rigger.Rigger

local NEON: Kit.Look = { material = Enum.Material.Neon }

type Beetle = {
	shell: Color3,
	front: Color3, -- neck plate and head
	leg: Color3,
	shellSize: Vector3?, -- of the whole dome
	frontSize: Vector3?,
	headSize: Vector3?,
	shine: number?,
	thick: number?,
	collar: boolean?, -- colony ring where the shell meets the neck plate
	y: number?, -- body centre height
	antennae: boolean?,
	eye: number?,
}
type Built = {
	head: number,
	headAt: Vector3,
	headSize: Vector3,
	shellAt: Vector3,
	shell: Vector3,
	frontAt: Vector3,
	front: Vector3,
}

local function beetle(r: R, o: Beetle): Built
	local y = o.y or 1.3
	local shell = o.shellSize or V(2.3, 1.6, 2.7)
	local front = o.frontSize or V(1.8, 1.15, 0.9)
	local head = o.headSize or V(1.2, 0.9, 0.95)
	local look: Kit.Look = { reflectance = o.shine, shadow = true }
	local shellAt = V(0, y, 0.8)
	local frontAt = V(0, y - 0.05, shellAt.Z - shell.Z / 2 - front.Z * 0.42)
	local headAt = V(0, y - 0.12, frontAt.Z - front.Z / 2 - head.Z * 0.42)
	local low = shell.Y * 0.58
	-- shell in two steps, a sloped back edge, and the seam in the colony's colour
	r.block(BODY, shellAt + V(0, -shell.Y * 0.16, 0), V(shell.X, low, shell.Z), o.shell, "keep", look)
	r.block(
		BODY,
		shellAt + V(0, shell.Y * 0.28, -0.04),
		V(shell.X * 0.78, shell.Y * 0.44, shell.Z * 0.78),
		Kit.shade(o.shell, 0.1),
		nil,
		look
	)
	r.block(
		BODY,
		shellAt + V(0, shell.Y * 0.2, 0),
		V(shell.X * 0.24, shell.Y * 0.72, shell.Z * 0.9),
		r.colony,
		"colony"
	)
	r.block(
		BODY,
		shellAt + V(0, -shell.Y * 0.2, shell.Z / 2 + 0.1),
		V(shell.X * 0.72, low * 0.7, 0.3),
		Kit.shade(o.shell, -0.18)
	)
	r.block(BODY, frontAt, front, o.front, "keep", look)
	r.block(
		BODY,
		frontAt + V(0, front.Y * 0.5, 0.04),
		V(front.X * 0.7, 0.22, front.Z * 0.7),
		Kit.shade(o.front, 0.16),
		"fine"
	)
	if o.collar ~= false then
		r.block(
			BODY,
			V(0, frontAt.Y + 0.02, shellAt.Z - shell.Z / 2 - 0.02),
			V(front.X * 1.08, front.Y * 1.14, 0.26),
			r.colony
		)
	end
	local hj = r.joint(K.Head, frontAt + V(0, 0, -front.Z * 0.4), BODY)
	r.block(hj, headAt, head, o.front, nil, look)
	r.eyes(hj, headAt, head, o.eye or head.Y * 0.38, head.Y * 0.16)
	if o.antennae ~= false then
		local root = headAt + V(head.X * 0.3, head.Y * 0.42, -head.Z * 0.35)
		r.antenna(hj, root, root + V(0.42, 0.4, -0.2), root + V(0.75, 0.2, -0.85), 0.14, o.leg)
	end
	local thick = o.thick or 0.28
	local knee = shell.X / 2 + 0.42
	r.legs({
		at = { frontAt.Z + 0.1, 0.35, 1.3 },
		foot = { frontAt.Z - 0.75, 0.4, 2.35 },
		hip = y - 0.28,
		spread = shell.X * 0.36,
		knee = knee,
		kneeY = y + 0.45,
		reach = knee + 0.5,
		thick = thick,
		color = o.leg,
		shin = Kit.shade(o.leg, -0.15),
	})
	return {
		head = hj,
		headAt = headAt,
		headSize = head,
		shellAt = shellAt,
		shell = shell,
		frontAt = frontAt,
		front = front,
	}
end

-- Jaws of an arm and an inward tooth.
local function pincers(r: R, b: Built, length: number, thick: number, color: Color3)
	for side = -1, 1, 2 do
		local root = b.headAt + V(side * b.headSize.X * 0.28, -b.headSize.Y * 0.22, -b.headSize.Z * 0.42)
		local j = r.joint(K.Jaw, root, b.head, { side = side })
		local bend = root + V(side * 0.16, 0, -length)
		r.limb(j, root, bend, thick, color)
		r.limb(
			j,
			bend + V(side * thick * 0.3, 0, 0.05),
			bend + V(-side * thick * 1.2, 0, -thick * 0.7),
			thick * 0.85,
			color
		)
	end
end

local function ground(r: R)
	local b = beetle(r, {
		shell = rgb(34, 118, 98),
		front = rgb(28, 78, 86),
		leg = rgb(40, 58, 66),
		shine = 0.08,
	})
	pincers(r, b, 0.62, 0.26, rgb(226, 190, 128))
	-- ribbed wing cases
	for side = -1, 1, 2 do
		r.block(
			BODY,
			b.shellAt + V(side * b.shell.X * 0.27, b.shell.Y * 0.5, -0.04),
			V(0.16, 0.1, b.shell.Z * 0.66),
			rgb(120, 196, 160),
			"fine"
		)
	end
	return r.finish(4.6, 0.9, nil, { bob = 0.13 })
end

local function bombardier(r: R)
	local orange = rgb(230, 122, 44)
	local b = beetle(r, {
		shell = rgb(54, 70, 122),
		front = orange,
		leg = rgb(204, 100, 40),
		shellSize = V(1.95, 1.45, 2.2),
		frontSize = V(1.25, 1.0, 0.9),
		headSize = V(1.1, 0.95, 0.95),
		collar = false,
		shine = 0.05,
	})
	-- the cannon swings up over the back to fire forward
	local pivot = b.shellAt + V(0, 0.1, b.shell.Z * 0.4)
	local gun = r.joint(K.Abdomen, pivot, BODY, { amp = -0.9 })
	local dir = V(0, 0.35, 0.94)
	r.limb(gun, pivot, pivot + dir * 1.1, 0.95, orange, "keep", { shadow = true })
	r.limb(gun, pivot + dir * 0.3, pivot + dir * 0.5, 1.08, rgb(74, 58, 62))
	r.limb(gun, pivot + dir * 0.85, pivot + dir * 1.3, 1.12, rgb(74, 58, 62))
	r.limb(gun, pivot + dir * 1.1, pivot + dir * 1.36, 0.66, rgb(255, 176, 50), nil, NEON)
	return r.finish(3, 0.15, -0.15, { bob = 0.14 })
end

local function stag(r: R)
	local b = beetle(r, {
		shell = rgb(110, 52, 38),
		front = rgb(78, 42, 36),
		leg = rgb(66, 40, 38),
		shellSize = V(2.15, 1.45, 2.4),
		frontSize = V(2.0, 1.2, 0.85),
		headSize = V(1.65, 1.0, 1.0),
		shine = 0.08,
		thick = 0.32,
		antennae = false,
	})
	local horn = rgb(214, 110, 52)
	for side = -1, 1, 2 do
		-- antler: out, forward, in, with a tine on the inside
		local root = b.headAt + V(side * 0.55, 0.08, -0.4)
		local j = r.joint(K.Jaw, root, b.head, { side = side })
		local elbow = root + V(side * 0.62, 0.18, -0.75)
		local wrist = elbow + V(side * 0.02, 0.16, -0.95)
		r.limb(j, root, elbow, 0.42, horn, nil, { shadow = true })
		r.limb(j, elbow + V(0, -0.03, 0.14), wrist, 0.36, horn)
		r.limb(
			j,
			wrist + V(side * 0.06, 0, 0.12),
			wrist + V(-side * 0.55, 0.08, -0.5),
			0.28,
			Kit.shade(horn, 0.2)
		)
		r.limb(j, elbow + V(0, 0.08, -0.4), elbow + V(-side * 0.5, 0.14, -0.55), 0.24, Kit.shade(horn, 0.2))
		r.limb(BODY, root, wrist, 0.4, horn, "only")
	end
	return r.finish(3.2, 1.0, nil, { bob = 0.2, roll = 0.045 })
end

local function hercules(r: R)
	local black = rgb(52, 44, 48)
	local b = beetle(r, {
		shell = rgb(204, 184, 82),
		front = black,
		leg = black,
		shellSize = V(2.7, 1.9, 2.8),
		frontSize = V(2.3, 1.6, 1.2),
		headSize = V(1.3, 1.0, 1.05),
		shine = 0.06,
		thick = 0.38,
		y = 1.5,
		antennae = false,
	})
	-- upper horn sweeps from the neck plate, lower horn from the head; they close like a clamp
	local horn = Kit.shade(black, 0.1)
	local up = b.frontAt + V(0, 0.6, -0.4)
	r.limb(BODY, up, up + V(0, 0.55, -2.6), 0.55, black, "only")
	r.limb(BODY, up, up + V(0, 0.75, -1.3), 0.6, horn, nil, { shadow = true })
	r.limb(BODY, up + V(0, 0.7, -1.15), up + V(0, 0.6, -2.4), 0.46, horn, nil, { shadow = true })
	r.limb(BODY, up + V(0, 0.68, -2.3), up + V(0, 0.1, -2.85), 0.34, rgb(236, 180, 76))
	r.block(BODY, up + V(0, 0.36, -1.75), V(0.28, 0.36, 0.4), rgb(236, 180, 76))
	local low = b.headAt + V(0, 0.05, -0.4)
	local arm = r.joint(K.Arm, low, b.head, { amp = -0.5 })
	r.limb(arm, low, low + V(0, 0.05, -1.3), 0.44, horn)
	r.limb(arm, low + V(0, 0, -1.15), low + V(0, 0.62, -1.7), 0.34, rgb(236, 180, 76))
	-- spots on the shell's shoulders
	for side = -1, 1, 2 do
		for i, z in { -0.75, 0.75 } do
			r.block(
				BODY,
				b.shellAt + V(side * (b.shell.X * 0.32 - i * 0.04), 0.84, z),
				V(0.36, 0.22, 0.42),
				black
			)
		end
		r.block(BODY, b.shellAt + V(side * b.shell.X * 0.5, -0.25, 0.1), V(0.12, 0.4, 0.6), black, "fine")
	end
	return r.finish(3.6, 1.0, 0.12, { bob = 0.26, roll = 0.04 })
end

local function ladybird(r: R)
	local ink = rgb(48, 40, 46)
	local b = beetle(r, {
		shell = rgb(232, 64, 50),
		front = ink,
		leg = ink,
		shellSize = V(2.7, 2.1, 2.6),
		frontSize = V(1.8, 1.2, 0.8),
		headSize = V(1.3, 1.0, 0.85),
		shine = 0.06,
		collar = false,
		y = 1.4,
		thick = 0.26,
	})
	for side = -1, 1, 2 do
		r.block(BODY, b.shellAt + V(side * 0.72, 0.92, -0.5), V(0.5, 0.32, 0.56), ink)
		r.block(BODY, b.shellAt + V(side * 0.72, 0.92, 0.5), V(0.46, 0.32, 0.5), ink)
		r.block(BODY, b.shellAt + V(side * 1.3, -0.25, 0.05), V(0.2, 0.6, 0.62), ink)
	end
	return r.finish(3.2, 0.8, nil, { roll = 0.08 })
end

local function weevil(r: R)
	local dark = rgb(66, 74, 72)
	local b = beetle(r, {
		shell = rgb(112, 136, 106),
		front = rgb(90, 110, 92),
		leg = dark,
		shellSize = V(2.5, 1.95, 2.6),
		frontSize = V(1.8, 1.35, 0.95),
		headSize = V(1.15, 1.0, 0.95),
		thick = 0.36,
		antennae = false,
		y = 1.45,
	})
	-- the snout is the weapon: a long, bent beak with a hard tip
	local root = b.headAt + V(0, -0.1, -0.35)
	local bend = root + V(0, 0.05, -0.95)
	local beak = r.joint(K.Arm, root, b.head, { amp = -0.45 })
	r.limb(beak, root, bend, 0.5, dark, nil, { shadow = true })
	r.limb(beak, bend + V(0, 0.1, 0.12), bend + V(0, -0.5, -0.7), 0.4, dark)
	r.limb(beak, bend + V(0, -0.42, -0.62), bend + V(0, -0.72, -0.86), 0.28, rgb(230, 200, 150))
	r.limb(BODY, root, bend + V(0, -0.5, -0.9), 0.46, dark, "only")
	local feeler = rgb(190, 142, 88)
	local at = bend + V(0.2, 0.08, 0.2)
	r.antenna(beak, at, at + V(0.42, 0.38, 0.1), at + V(0.62, 0.3, -0.6), 0.14, feeler)
	-- armour studs
	for side = -1, 1, 2 do
		for _, z in { 0.15 } do
			r.block(BODY, b.shellAt + V(side * 0.72, 0.94, z), V(0.26, 0.2, 0.26), rgb(196, 206, 160), "fine")
		end
	end
	return r.finish(3, 1.1, nil, { bob = 0.22, roll = 0.045 })
end

local function antlion(r: R)
	local tan = rgb(168, 126, 80)
	local b = beetle(r, {
		shell = rgb(214, 180, 120),
		front = tan,
		leg = tan,
		shellSize = V(2.8, 1.6, 2.8),
		frontSize = V(1.4, 0.95, 0.8),
		headSize = V(1.6, 0.9, 1.05),
		collar = false,
		antennae = false,
		thick = 0.28,
		y = 1.25,
	})
	local jaw = rgb(128, 74, 48)
	for side = -1, 1, 2 do
		local root = b.headAt + V(side * 0.55, -0.05, -0.42)
		local j = r.joint(K.Jaw, root, b.head, { side = side })
		local elbow = root + V(side * 0.52, 0.08, -0.85)
		local tip = root + V(-side * 0.2, 0.25, -1.85)
		r.limb(j, root, elbow, 0.38, jaw, nil, { shadow = true })
		r.limb(j, elbow + V(side * 0.05, 0, 0.14), tip, 0.28, jaw)
		r.limb(j, elbow, elbow + V(-side * 0.42, 0.04, -0.18), 0.2, rgb(240, 214, 164))
		r.limb(BODY, root, tip, 0.36, jaw, "only")
		-- bristled flanks
		for _, z in { -0.7, 0.3 } do
			r.block(BODY, b.shellAt + V(side * 1.45, -0.2, z), V(0.36, 0.2, 0.3), tan, "fine")
		end
	end
	return r.finish(2.8, 0.3, 0.2)
end

local function cricket(r: R)
	local green, dark = rgb(132, 184, 74), rgb(82, 120, 56)
	local y = 1.55
	r.block(BODY, V(0, y, 0.7), V(1.2, 1.0, 2.5), green, "keep", { shadow = true })
	r.block(BODY, V(0, y - 0.05, 2.1), V(0.84, 0.7, 0.5), dark)
	r.block(BODY, V(0, y + 0.52, 0.75), V(0.9, 0.24, 2.5), r.colony, "colony") -- folded wing cases
	r.block(BODY, V(0, y + 0.66, 0.6), V(0.4, 0.14, 1.9), Kit.shade(r.colony, 0.3), "fine")
	r.block(BODY, V(0, y + 0.05, -0.86), V(1.36, 1.22, 0.8), dark, nil, { shadow = true })
	local hj = r.joint(K.Head, V(0, y, -1.2), BODY)
	local headAt, head = V(0, y + 0.05, -1.68), V(1.15, 1.2, 0.86)
	r.block(hj, headAt, head, green, nil, { shadow = true })
	r.block(hj, headAt + V(0, -0.4, -0.42), V(0.6, 0.36, 0.2), Kit.shade(green, 0.3))
	r.eyes(hj, headAt, head, 0.4, 0.2)
	local root = V(0.25, y + 0.6, -1.95)
	r.antenna(hj, root, root + V(0.35, 0.8, -0.2), root + V(0.9, 1.0, 1.4), 0.11, dark)
	r.legs({
		at = { -0.95, -0.35 },
		foot = { -1.8, -0.2 },
		hip = y - 0.4,
		spread = 0.5,
		knee = 1.05,
		kneeY = y + 0.35,
		reach = 1.5,
		thick = 0.2,
		color = dark,
	})
	-- the great hind legs: knees high above the back
	r.leg({
		hip = V(0.62, y - 0.1, 0.7),
		knee = V(1.3, y + 1.4, 1.75),
		foot = V(1.65, 0, 2.5),
		thick = 0.36,
		color = green,
		shin = dark,
	})
	return r.finish(4.8, 1.6, 0.1, { bob = 0.26, roll = 0.04, lift = 0.6 })
end

local function firefly(r: R)
	local dark = rgb(76, 64, 80)
	local y = 1.35
	local glow = rgb(222, 255, 90)
	r.block(BODY, V(0, y, -0.55), V(1.5, 0.95, 0.95), rgb(238, 104, 78), "keep", { shadow = true })
	r.block(BODY, V(0, y + 0.08, -0.5), V(0.7, 1.0, 1.05), r.colony, "colony")
	r.block(BODY, V(0, y, 0.4), V(1.15, 0.9, 1.0), dark, nil, { shadow = true })
	local aj = r.joint(K.Abdomen, V(0, y, 0.7), BODY, { amp = 0.7 })
	r.block(aj, V(0, y, 1.3), V(1.3, 1.1, 0.9), glow, "keep", NEON)
	r.block(aj, V(0, y, 1.32), V(1.38, 1.18, 0.18), dark)
	r.block(aj, V(0, y - 0.05, 2.0), V(1.05, 0.9, 0.7), Kit.shade(glow, 0.3), nil, NEON)
	local hj = r.joint(K.Head, V(0, y, -1.0), BODY)
	local headAt, head = V(0, y + 0.02, -1.42), V(1.15, 0.95, 0.9)
	r.block(hj, headAt, head, dark, nil, { shadow = true })
	r.eyes(hj, headAt, head, 0.36)
	local root = V(0.3, y + 0.45, -1.75)
	r.antenna(hj, root, root + V(0.35, 0.45, -0.15), root + V(0.65, 0.4, -0.8), 0.13, dark)
	for side = -1, 1, 2 do
		-- raised shell halves, then the working wings
		r.block(
			BODY,
			V(side * 1.0, y + 0.85, 0.35),
			V(0.85, 0.2, 1.8),
			dark,
			nil,
			{ shadow = true },
			turn(0.35, side * -0.5, side * 0.75)
		)
		local wingRoot = V(side * 0.35, y + 0.4, 0.2)
		local w = r.joint(K.Wing, wingRoot, BODY, { side = side, amp = 0.55, rate = 42 })
		r.block(
			w,
			wingRoot + V(side * 1.4, 0.1, 0.5),
			V(2.7, 0.07, 1.1),
			rgb(236, 240, 220),
			"keep",
			{ transparency = 0.35 },
			turn(0, side * -0.3, 0)
		)
	end
	r.dangle({ V(0.4, y - 0.4, -0.7), V(0.4, y - 0.4, 0), V(0.4, y - 0.4, 0.5) }, 1.0, 0.17, dark)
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
