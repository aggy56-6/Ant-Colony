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
			r.limb(a, root, root + V(side * 0.75, 0.3, -0.6), 0.14, o.leg)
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
		r.limb(j, root, root + V(-side * 0.05, 0, -length), thick, color)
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
		r.limb(j, elbow + V(0, 0, 0.12), tip, 0.32, horn)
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
	r.limb(BODY, up + V(0, 0.6, -2.45), up + V(0, 0.05, -3.2), 0.32, black)
	r.egg(BODY, up + V(0, 0.38, -1.75), V(0.3, 0.55, 0.5), rgb(226, 170, 70))
	local low = b.headAt + V(0, 0.05, -0.4)
	local arm = r.joint(K.Arm, low, b.head, { amp = -0.5 })
	r.limb(arm, low, low + V(0, 0.05, -1.3), 0.48, black)
	r.limb(arm, low + V(0, 0.05, -1.15), low + V(0, 0.75, -2.0), 0.34, black)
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
		r.limb(a, V(side * 0.3, y + 0.4, -1.75), V(side * 0.95, y + 0.95, -2.4), 0.14, dark)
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
	} :: { [string]: (R) -> Pose.Rig },
}
