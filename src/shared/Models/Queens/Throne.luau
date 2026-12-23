--!strict
-- The queens of the upper ranks, Epic to Titan: light, metal and things that hang in the air around them.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Parent.Ants.Pose)
local Rigger = require(script.Parent.Parent.Ants.Rigger)
local Body = require(script.Parent.Body)
local Dress = require(script.Parent.Dress)
local K, BODY = Pose.Kind, Rigger.BODY
local V, C, rgb, turn = Vector3.new, CFrame.new, Kit.rgb, CFrame.Angles
local shade, afloat = Kit.shade, Dress.afloat
type R = Rigger.Rigger
type Drift = Dress.Drift
export type Look = (r: R, drifts: { Drift }) -> ()

local pi = math.pi
local FABRIC: Kit.Look = { material = Enum.Material.Fabric }
local NEON: Kit.Look = { material = Enum.Material.Neon }
local SHINE: Kit.Look = { reflectance = 0.18 }
local GOLD, WOOD, CREAM, WHITE = rgb(255, 202, 66), rgb(134, 88, 52), rgb(255, 246, 226), rgb(255, 255, 255)
local looks: { [string]: Look } = {}

-- Umbra, Night Queen: a crescent moon behind her head, a high-collared cloak, stars that never leave her.
function looks.umbra(r, drifts)
	local night, moon = rgb(66, 44, 112), rgb(255, 238, 168)
	local q = Body.build(r, {
		color = rgb(112, 80, 164),
		belly = rgb(84, 58, 134),
		stripe = rgb(176, 140, 240),
		blush = false,
		iris = rgb(222, 196, 255),
		lid = 0.5,
		brow = rgb(48, 32, 84),
	})
	-- the crescent: blocks along an arc, thickest in the middle, open towards the upper right
	local middle = q.headAt + V(0.1, 0.66, 0.74)
	for i = -5, 5 do
		local a = pi * 1.25 + i * 0.27
		local thick = 0.86 - math.abs(i) * 0.13
		r.block(
			q.head,
			middle + V(math.cos(a) * (2.3 - thick * 0.5), math.sin(a) * (2.3 - thick * 0.5), i % 2 * 0.05),
			V(thick, 0.74, 0.26),
			moon,
			nil,
			NEON,
			turn(0, 0, a)
		)
	end
	Dress.circlet(r, q, rgb(214, 206, 240), { 0.9, 0.4, 0.4, 0.4, 0.4 }, rgb(196, 140, 255), nil, 0.16)
	for side = -1, 1, 2 do -- collar wings of the cloak
		r.block(
			BODY,
			V(side * 0.78, 3.36, 0.16),
			V(0.16, 1.3, 1.1),
			night,
			nil,
			FABRIC,
			turn(0.3, side * 0.4, -side * 0.42)
		)
		r.block(
			BODY,
			V(side * 0.72, 3.34, 0.1),
			V(0.14, 1.06, 0.86),
			rgb(170, 110, 226),
			nil,
			FABRIC,
			turn(0.3, side * 0.4, -side * 0.42)
		)
		r.block(
			BODY,
			V(side * 0.98, 2.24, 0.1),
			V(0.2, 1.8, 1.3),
			night,
			nil,
			FABRIC,
			turn(0, 0, side * 0.16)
		)
	end
	local cloak = Dress.cape(r, night, 2.3, rgb(176, 140, 240))
	for i, at in { V(-0.7, 2.8, 1.5), V(0.5, 2.96, 1.9), V(-0.1, 3.1, 2.36) } do
		r.block(cloak, at, V(0.24, 0.2, 0.24), moon, "fine", NEON, turn(0.3, i, 0.2))
	end
	for i = 0, 4 do
		local at = V(0, 3.9 + i % 2 * 0.8, 0.4)
		local star = afloat(r, drifts, "orbit", at, 0.05, i / 5, V(0.3, 0.12, 0.3))
		local a = i / 5 * 2 * pi
		local s = if i % 2 == 0 then 0.34 else 0.24
		r.block(
			star,
			at + V(math.sin(a) * 2.5, 0, math.cos(a) * 2.5),
			V(s, s, s),
			moon,
			nil,
			{ material = Enum.Material.Neon, name = "Bob" },
			turn(0.78, 0.6, 0.78)
		)
	end
end

-- Sage, Scholar: a square cap with a tassel, half-moon glasses, an open book in the air and her library on her back.
function looks.sage(r, drifts)
	local mint, robe = rgb(142, 208, 188), rgb(38, 104, 104)
	local q = Body.build(r, {
		color = mint,
		belly = rgb(108, 184, 166),
		stripe = rgb(230, 246, 226),
		tail = 0.9,
		lid = 0.25,
		feelers = 0.8,
	})
	Dress.glasses(r, q, rgb(150, 100, 60), 0.68, 0.06)
	r.block(q.crown, q.top + V(0, 0.14, 0), V(1.6, 0.4, 1.36), robe, nil, FABRIC)
	r.block(
		q.crown,
		q.top + V(0, 0.42, 0),
		V(2.4, 0.18, 2.4),
		shade(robe, -0.2),
		nil,
		{ shadow = true },
		turn(0, pi / 4, 0)
	)
	r.block(q.crown, q.top + V(0, 0.56, 0), V(0.34, 0.14, 0.34), GOLD, nil, SHINE)
	local end_ = q.top + V(1.42, 0.54, -0.62)
	r.limb(q.crown, q.top + V(0.12, 0.6, -0.06), end_ + V(0, 0.04, 0), 0.09, GOLD)
	local tassel = r.joint(K.Sway, end_, q.crown, { amp = 0.12 })
	r.limb(tassel, end_ + V(0, 0.06, 0), end_ - V(0, 0.6, 0), 0.09, GOLD)
	r.block(tassel, end_ - V(0, 0.76, 0), V(0.26, 0.46, 0.26), GOLD)
	-- robe collar and stole
	r.block(BODY, V(0, 3.12, -0.2), V(1.62, 0.32, 1.26), robe, nil, FABRIC)
	for side = -1, 1, 2 do
		r.block(BODY, V(side * 0.36, 2.4, -0.76), V(0.34, 1.5, 0.12), robe, nil, FABRIC)
		r.block(BODY, V(side * 0.36, 1.78, -0.84), V(0.36, 0.24, 0.12), GOLD, "fine")
	end
	-- three books and a scroll, strapped down
	local pile = q.tailAt + V(0, 0.84, -0.1)
	for i, book in
		{
			{ rgb(196, 70, 62), 1.7, 1.3, 0.1 },
			{ rgb(66, 110, 190), 1.5, 1.2, -0.24 },
			{ rgb(234, 176, 70), 1.24, 1.02, 0.2 },
		} :: { { any } }
	do
		local at = pile + V(0, (i - 1) * 0.43 + 0.22, 0)
		r.block(q.tail, at, V(book[2], 0.42, book[3]), book[1], nil, { shadow = true }, turn(0, book[4], 0))
		r.block(
			q.tail,
			at,
			V(book[2] - 0.2, 0.28, book[3] + 0.12),
			CREAM,
			nil,
			nil,
			turn(0, book[4], 0) * C(0.05, 0, 0)
		)
	end
	r.limb(q.tail, pile + V(-0.7, 1.43, 0.1), pile + V(0.7, 1.43, -0.1), 0.34, rgb(240, 222, 180))
	-- the book she is writing
	local open = V(-1.1, 3.1, -1.95)
	local float = afloat(r, drifts, "bob", open, 0.22, 0, V(0, 0.14, 0))
	for side = -1, 1, 2 do
		local lean = turn(0.9, 0, 0) * turn(0, 0, side * 0.24)
		r.block(
			float,
			open + lean * V(side * 0.44, 0, 0),
			V(0.88, 0.1, 1.1),
			rgb(120, 70, 50),
			nil,
			{ name = "Bob" },
			lean
		)
		r.block(float, open + lean * V(side * 0.42, 0.1, 0), V(0.76, 0.12, 0.96), CREAM, nil, nil, lean)
	end
	-- her quill
	local held, hand = Dress.staff(r, q)
	local lean = turn(0.2, 0, -0.35)
	r.limb(held, hand - V(0.12, 0.42, 0.06), hand + lean * V(0, 0.5, 0), 0.08, CREAM)
	r.block(held, hand + lean * V(0, 0.94, 0), V(0.46, 1.1, 0.08), WHITE, nil, nil, lean)
	r.block(held, hand + lean * V(0.04, 1.5, 0), V(0.3, 0.44, 0.12), rgb(90, 190, 170), nil, nil, lean)
end

-- Thorn, Warqueen: briar all over. Seven thorns for a crown, spiked shoulders, a torn red cape and a lance.
function looks.thorn(r)
	local crimson, briar, bone = rgb(178, 42, 62), rgb(72, 32, 46), rgb(250, 222, 186)
	local steel: Kit.Look = { material = Enum.Material.Metal, reflectance = 0.1 }
	local q = Body.build(r, {
		color = crimson,
		belly = rgb(140, 30, 50),
		stripe = briar,
		limbs = briar,
		chest = V(1.5, 0.9, 1.06),
		frown = 0.42,
		lid = 0.22,
		brow = briar,
		jaw = 0.5,
		feelers = 0.7,
	})
	-- a thorn in two steps, bending the way it is told
	local function spine(
		joint: number,
		foot: Vector3,
		way: Vector3,
		long: number,
		thick: number,
		color: Color3
	)
		local bend = foot + way.Unit * long * 0.62
		r.limb(joint, foot, bend, thick, color)
		r.limb(
			joint,
			bend - way.Unit * 0.06,
			bend + (way.Unit + V(0, 0.45, 0)).Unit * long * 0.46,
			thick * 0.52,
			shade(color, 0.3)
		)
	end
	r.block(q.crown, q.top + V(0, 0.12, 0), V(1.62, 0.34, 1.32), briar, nil, steel)
	for i = -3, 3 do
		local far = math.abs(i)
		spine(
			q.crown,
			q.top + V(i * 0.24, 0.16, -0.36 + far * 0.16),
			V(i * 0.26, 1, 0.08 + far * 0.06),
			1.5 - far * 0.26,
			0.3,
			if far % 2 == 0 then crimson else briar
		)
	end
	r.block(
		q.crown,
		q.top + V(0, 0.18, -0.68),
		V(0.4, 0.4, 0.16),
		rgb(255, 70, 90),
		nil,
		NEON,
		turn(0, 0, pi / 4)
	)
	for side = -1, 1, 2 do
		r.block(
			BODY,
			V(side * 0.96, 3.02, -0.2),
			V(0.86, 0.6, 1.1),
			rgb(96, 88, 104),
			nil,
			steel,
			turn(0, 0, -side * 0.3)
		)
		r.block(
			BODY,
			V(side * 1.02, 3.28, -0.2),
			V(0.66, 0.24, 1.22),
			GOLD,
			nil,
			SHINE,
			turn(0, 0, -side * 0.3)
		)
		for i = 0, 1 do
			spine(
				BODY,
				V(side * (0.96 + i * 0.24), 3.3 - i * 0.2, -0.4 + i * 0.44),
				V(side * 1.1, 0.9, 0),
				0.92,
				0.26,
				bone
			)
		end
		for i = 0, 2 do
			local at = q.tailAt + V(side * 0.8, 0.66, -0.6 + i * 0.6)
			spine(q.tail, at, V(side * 0.9, 1, 0.5), 0.9, 0.24, bone)
		end
	end
	r.block(BODY, V(0, 2.74, -0.74), V(0.94, 0.62, 0.14), rgb(96, 88, 104), nil, steel)
	r.block(BODY, V(0, 2.74, -0.82), V(0.34, 0.34, 0.12), GOLD, nil, SHINE, turn(0, 0, pi / 4))
	Dress.cape(r, rgb(214, 38, 50), 1.9, rgb(255, 206, 110))
	-- the lance, a rose below its head
	local held, hand = Dress.staff(r, q)
	r.limb(held, hand - V(0, 1.7, 0), hand + V(0, 2.6, 0), 0.18, WOOD)
	r.block(held, hand + V(0, 2.72, 0), V(0.62, 0.42, 0.42), rgb(236, 48, 76), nil, FABRIC, turn(0, 0.5, 0))
	r.block(held, hand + V(0, 2.72, 0), V(0.42, 0.62, 0.62), rgb(255, 110, 130), nil, FABRIC, turn(0, 0.9, 0))
	r.block(held, hand + V(0, 3.24, 0), V(0.46, 0.7, 0.2), rgb(210, 216, 228), nil, steel)
	r.block(
		held,
		hand + V(0, 3.6, 0),
		V(0.34, 0.34, 0.16),
		rgb(236, 240, 248),
		nil,
		steel,
		turn(0, 0, pi / 4)
	)
end

-- Goldie, Merchant Queen: gold from crown to toe, a bursting treasure chest on her back, scales in her hand.
function looks.goldie(r, drifts)
	local gold, deep, red = rgb(255, 206, 62), rgb(226, 150, 36), rgb(202, 48, 76)
	local rich: Kit.Look = { reflectance = 0.14 }
	local q = Body.build(r, {
		color = gold,
		belly = rgb(255, 214, 92),
		stripe = red,
		bands = FABRIC,
		look = rich,
		limbs = deep,
		tail = 0.92,
		lid = 0.16,
		feelers = 0.72,
	})
	-- three tiers of a tall crown, stones between them
	for i, w in { 1.62, 1.28, 0.9 } do
		local y = 0.16 + (i - 1) * 0.5
		r.block(q.crown, q.top + V(0, y, 0), V(w, 0.36, w * 0.84), gold, nil, SHINE)
		r.block(q.crown, q.top + V(0, y + 0.26, 0), V(w * 0.8, 0.24, w * 0.7), red, nil, FABRIC)
		for side = -1, 1 do
			r.block(
				q.crown,
				q.top + V(side * w * 0.36, y, -w * 0.42 - 0.04),
				V(0.22, 0.22, 0.12),
				if (i + side) % 2 == 0 then rgb(90, 224, 170) else rgb(255, 90, 130),
				if side == 0 then nil else "fine",
				NEON,
				turn(0, 0, pi / 4)
			)
		end
	end
	r.block(
		q.crown,
		q.top + V(0, 1.62, 0),
		V(0.5, 0.5, 0.5),
		rgb(120, 236, 255),
		nil,
		NEON,
		turn(0.78, 0, 0.78)
	)
	-- a chain of coins round her neck
	for i = -3, 3 do
		r.disc(
			BODY,
			C(i * 0.27, 2.66 + math.abs(i) * 0.13, -0.78 + math.abs(i) * 0.05) * turn(pi / 2, 0, 0),
			0.14 + i % 2 * 0.06,
			if i == 0 then 0.62 else 0.38,
			if i == 0 then rgb(255, 226, 120) else gold,
			nil,
			SHINE
		)
	end
	-- the chest: its lid stands open on what it holds
	local foot = q.tailAt + V(0, 0.86, 0)
	r.block(q.tail, foot + V(0, 0.44, 0), V(2, 1, 1.5), rgb(150, 88, 48), nil, { shadow = true })
	for side = -1, 1 do
		r.block(q.tail, foot + V(side * 0.84, 0.44, 0), V(0.2, 1.1, 1.62), deep, nil, SHINE)
	end
	r.block(q.tail, foot + V(0, 0.98, 0), V(1.74, 0.3, 1.24), gold, nil, SHINE)
	r.block(
		q.tail,
		foot + V(0, 1.42, 0.86),
		V(2, 1.1, 0.3),
		rgb(150, 88, 48),
		nil,
		{ shadow = true },
		turn(-0.3, 0, 0)
	)
	for i, at in
		{ V(-0.5, 1.22, -0.1), V(0.42, 1.26, 0.1), V(0, 1.4, 0.2), V(-0.1, 1.2, -0.4), V(0.56, 1.2, -0.36) }
	do
		r.disc(
			q.tail,
			C(foot + at) * turn(0.5 * i, 0.9 * i, 0.4),
			0.14,
			0.62,
			shade(gold, i * 0.08),
			nil,
			SHINE
		)
	end
	r.block(
		q.tail,
		foot + V(-0.62, 1.3, 0.3),
		V(0.36, 0.36, 0.36),
		rgb(255, 80, 120),
		nil,
		NEON,
		turn(0.6, 0.6, 0)
	)
	r.block(
		q.tail,
		foot + V(0.66, 1.34, 0.36),
		V(0.34, 0.34, 0.34),
		rgb(90, 224, 170),
		nil,
		NEON,
		turn(0.6, 0.2, 0.4)
	)
	-- scales
	local held, hand = Dress.staff(r, q, true)
	local beam = hand + V(-0.5, 1.06, 0)
	r.limb(held, hand - V(0, 0.4, 0), beam + V(0, 0.16, 0), 0.14, deep, nil, SHINE)
	local swing = r.joint(K.Sway, beam, held, { amp = 0.05 })
	r.block(swing, beam, V(1.9, 0.14, 0.16), gold, nil, SHINE)
	for side = -1, 1, 2 do
		r.limb(swing, beam + V(side * 0.88, 0, 0), beam + V(side * 0.88, -0.74, 0), 0.06, deep)
		r.disc(swing, C(beam + V(side * 0.88, -0.78, 0)), 0.12, 0.8, gold, nil, SHINE)
	end
	r.block(swing, beam + V(-0.88, -0.6, 0), V(0.32, 0.3, 0.32), rgb(120, 236, 255), nil, NEON)
	r.disc(swing, C(beam + V(0.88, -0.64, 0)), 0.2, 0.44, shade(gold, 0.3), nil, SHINE)
	-- the coin she tosses
	local at = q.handRight + V(0, 0.34, -0.06)
	local coin = afloat(r, drifts, "toss", at, 3, 0, V(0, 2.2, 0), q.right)
	r.disc(coin, C(at) * turn(pi / 2, 0, 0), 0.16, 0.74, gold, nil, { reflectance = 0.2, name = "Bob" })
	r.disc(coin, C(at) * turn(pi / 2, 0, 0), 0.24, 0.42, shade(gold, 0.4), nil, SHINE)
end

-- Aurora, Empress of Dawn: the sun comes up behind her; ribbons of northern light instead of wings.
function looks.aurora(r, drifts)
	local rose, dawn = rgb(255, 156, 196), rgb(255, 214, 130)
	local q = Body.build(r, {
		color = rose,
		belly = rgb(255, 178, 206),
		stripe = rgb(255, 236, 190),
		eye = 0.5,
		feelers = 0.8,
	})
	-- a half sun: disc and nine rays, warm in the middle and pink towards the horizon
	local heart = V(0, 3.5, 0.82)
	r.disc(BODY, C(heart) * turn(pi / 2, 0, 0), 0.2, 3, rgb(255, 224, 150), nil, NEON)
	for i = -4, 4 do
		local a = i * 0.39
		local far = math.abs(i)
		local long = if i % 2 == 0 then 1.7 else 1.15
		r.block(
			BODY,
			heart + V(math.sin(a) * (1.4 + long / 2), math.cos(a) * (1.4 + long / 2), 0),
			V(0.52 - far * 0.03, long, 0.16),
			dawn:Lerp(rgb(255, 104, 170), far / 4),
			nil,
			NEON,
			turn(0, 0, -a)
		)
	end
	-- ribbons: three lengths a side, each hinged on the one before
	local hues = { rgb(120, 240, 200), rgb(130, 190, 255), rgb(200, 140, 255) }
	for side = -1, 1, 2 do
		for band = 0, 1 do
			local at = V(side * 0.5, 2.9 - band * 0.55, 0.26)
			local on = BODY
			for i = 1, 3 do
				local a = 0.5 - i * 0.36 - band * 0.3
				local to = at + V(side * math.cos(a), math.sin(a), 0.42).Unit * (1.15 - band * 0.12)
				on = r.joint(K.Sway, at, on, { amp = 0.07 + i * 0.03, phase = side + i * 0.8 + band * 2 })
				local cf = CFrame.lookAt((at + to) / 2, to)
				r.block(
					on,
					cf.Position,
					V(0.1, 0.86 - i * 0.14, (to - at).Magnitude + 0.12),
					hues[(i + band - 1) % 3 + 1],
					if band == 1 and i == 3 then "fine" else nil,
					{ material = Enum.Material.Neon, transparency = 0.25 },
					cf.Rotation
				)
				at = to
			end
		end
	end
	Dress.circlet(r, q, GOLD, { 1.2, 0.76, 0.52, 0.4, 0.4, 0.52, 0.76 }, rgb(255, 120, 180), SHINE, 0.18)
	r.block(
		q.crown,
		q.top + V(0, 1.44, -0.48),
		V(0.36, 0.36, 0.36),
		rgb(255, 240, 180),
		nil,
		NEON,
		turn(0.78, 0, 0.78)
	)
	r.block(BODY, V(0, 3.14, -0.24), V(1.5, 0.3, 1.24), CREAM, nil, FABRIC)
	r.block(BODY, V(0, 2.8, -0.76), V(0.4, 0.4, 0.14), dawn, nil, NEON, turn(0, 0, pi / 4))
	-- the morning star between her hands
	local star = V(0, 2.62, -1.7)
	local float = afloat(r, drifts, "bob", star, 0.3, 0, V(0, 0.12, 0))
	r.block(
		float,
		star,
		V(0.52, 0.52, 0.52),
		rgb(255, 250, 214),
		nil,
		{ material = Enum.Material.Neon, name = "Bob" },
		turn(0.78, 0, 0.78)
	)
	r.block(float, star, V(0.86, 0.16, 0.16), rgb(255, 190, 210), nil, NEON)
	r.block(float, star, V(0.16, 0.86, 0.16), rgb(255, 190, 210), nil, NEON)
end

-- Obsidian, Iron Empress: black glass and iron, violet light in the cracks, a wall of a shield. Slivers circle her.
function looks.obsidian(r, drifts)
	local glass, iron, violet = rgb(46, 42, 62), rgb(98, 100, 118), rgb(176, 92, 255)
	local polish: Kit.Look = { reflectance = 0.22 }
	local steel: Kit.Look = { material = Enum.Material.Metal, reflectance = 0.08 }
	local q = Body.build(r, {
		color = glass,
		look = polish,
		stripe = violet,
		bands = NEON,
		limbs = rgb(66, 64, 84),
		blush = false,
		iris = rgb(214, 150, 255),
		brow = iron,
		frown = 0.3,
		lid = 0.3,
		head = V(1.9, 1.4, 1.5),
		chest = V(1.7, 0.96, 1.16),
		tail = 1.08,
		jaw = 0.44,
		feelers = 0,
	})
	-- a blade of glass: a post with a tip split off at a slant
	local function shard(
		joint: number,
		foot: Vector3,
		lean: CFrame,
		long: number,
		wide: number,
		look: Kit.Look?
	)
		r.block(
			joint,
			foot + lean * V(0, long * 0.4, 0),
			V(wide, long * 0.8, wide * 0.62),
			glass,
			nil,
			look or polish,
			lean
		)
		r.wedge(
			joint,
			foot + lean * V(0, long * 0.98, 0),
			V(wide * 0.62, long * 0.36, wide),
			shade(glass, 0.25),
			nil,
			polish,
			lean * turn(0, pi / 2, 0)
		)
	end
	r.block(q.crown, q.top + V(0, 0.14, 0), V(1.78, 0.4, 1.44), iron, nil, steel)
	r.block(q.crown, q.top + V(0, 0.16, -0.7), V(1.1, 0.16, 0.16), violet, nil, NEON)
	for i = -2, 2 do
		shard(
			q.crown,
			q.top + V(i * 0.4, 0.24, 0.02 + math.abs(i) * 0.12),
			turn(0.05, 0, -i * 0.13),
			1.9 - math.abs(i) * 0.42,
			0.42
		)
	end
	for side = -1, 1, 2 do -- pauldrons and the ridge along her back
		r.block(
			BODY,
			V(side * 1.1, 3.04, -0.2),
			V(0.98, 0.84, 1.3),
			iron,
			nil,
			steel,
			turn(0, 0, -side * 0.22)
		)
		r.block(
			BODY,
			V(side * 1.14, 3.06, -0.2),
			V(0.78, 0.18, 1.42),
			violet,
			nil,
			NEON,
			turn(0, 0, -side * 0.22)
		)
		shard(BODY, V(side * 1.24, 3.36, -0.1), turn(0, 0, -side * 0.5), 1.24, 0.46)
		for i = 0, 2 do
			shard(
				q.tail,
				q.tailAt + V(side * 0.56, 0.86, -0.7 + i * 0.72),
				turn(-0.4, 0, -side * 0.36),
				1.36 - i * 0.24,
				0.44
			)
		end
	end
	r.block(BODY, V(0, 2.76, -0.8), V(1.1, 0.78, 0.16), iron, nil, steel)
	for i = 0, 1 do
		r.block(
			BODY,
			V(-0.2 + i * 0.34, 2.8 - i * 0.12, -0.9),
			V(0.12, 0.6, 0.1),
			violet,
			nil,
			NEON,
			turn(0, 0, 0.7 - i * 1.3)
		)
	end
	-- tower shield
	local held, hand = Dress.staff(r, q, true)
	local face = hand + V(-0.34, -0.3, -0.2)
	r.block(held, face, V(1.5, 2.5, 0.24), glass, nil, { reflectance = 0.2, shadow = true })
	r.block(held, face, V(1.68, 0.2, 0.34), iron, nil, steel)
	r.block(held, face + V(0, 1.2, 0), V(1.66, 0.2, 0.34), iron, nil, steel)
	r.block(held, face - V(0, 1.2, 0), V(1.66, 0.2, 0.34), iron, nil, steel)
	r.block(held, face + V(0, 0, -0.16), V(0.6, 0.6, 0.2), violet, nil, NEON, turn(0, 0, pi / 4))
	-- mace
	local grip, fist = Dress.staff(r, q)
	r.limb(grip, fist - V(0, 0.9, 0), fist + V(0, 1.5, 0), 0.2, iron, nil, steel)
	r.block(grip, fist + V(0, 1.8, 0), V(0.76, 0.76, 0.76), glass, nil, polish, turn(0, 0.4, 0))
	r.block(grip, fist + V(0, 1.8, 0), V(0.5, 0.96, 0.5), violet, nil, NEON, turn(0, 0.4, 0))
	for i = 0, 3 do
		local at = V(0, 4.3 + i % 2 * 0.9, 0.5)
		local a = (i / 4 + 0.16) * 2 * pi
		local float = afloat(r, drifts, "orbit", at, 0.06, i / 4 + 0.16, V(0.7, 0.16, 0.7))
		r.block(
			float,
			at + V(math.sin(a) * 2.7, 0, math.cos(a) * 2.7),
			V(0.26, 0.92, 0.2),
			if i % 2 == 0 then violet else glass,
			nil,
			{ material = if i % 2 == 0 then Enum.Material.Neon else nil, reflectance = 0.2, name = "Bob" },
			turn(0.3, a, 0.4)
		)
	end
end

-- Mirage, The Vanishing: glass-clear and in pieces that only just keep together, between two echoes of herself.
function looks.mirage(r, drifts)
	local ice, veil, mirror = rgb(190, 244, 234), rgb(226, 255, 250), rgb(214, 236, 246)
	local clear: Kit.Look = { transparency = 0.38, reflectance = 0.1 }
	local q = Body.build(r, {
		color = ice,
		look = clear,
		limbs = rgb(150, 220, 212),
		blush = false,
		iris = rgb(70, 236, 220),
		brow = rgb(120, 200, 196),
		lid = 0.3,
		tail = 0,
		waist = false,
		feelers = 1.1,
	})
	-- the abdomen: slices that belong together, with air between them
	local root = V(0, 1.5, 1.5)
	for i, s in { { 1.4, 0.4 }, { 1.86, 0.5 }, { 2.1, 0.56 }, { 1.8, 0.5 }, { 1.2, 0.4 } } do
		local at = root + V(0, i * 0.06, (i - 1) * 0.72)
		local slice = afloat(
			r,
			drifts,
			"part",
			at,
			0.16,
			i * 0.17,
			V(if i % 2 == 0 then 0.5 else -0.5, 0.5, 0.3),
			q.tail
		)
		r.block(
			slice,
			at,
			V(s[1], s[1] * 0.9, s[2]),
			ice,
			nil,
			{ transparency = 0.38, reflectance = 0.1, name = "Bob" }
		)
		r.block(slice, at, V(s[1] * 0.56, s[1] * 0.5, s[2] + 0.1), veil, nil, NEON)
	end
	-- a crown broken in five that hovers
	for i = -2, 2 do
		local far = math.abs(i)
		local at = q.top + V(i * 0.42, 0.62 - far * 0.08, -0.3 + far * 0.22)
		local float = afloat(r, drifts, "part", at, 0.3, i * 0.21, V(i * 0.4, 0.7, 0), q.crown)
		r.block(
			float,
			at,
			V(0.3, 1.16 - far * 0.26, 0.2),
			if i % 2 == 0 then mirror else rgb(120, 236, 224),
			nil,
			{ reflectance = 0.3, name = "Bob" },
			turn(0, 0, -i * 0.2)
		)
	end
	-- veil from the brow down her back
	r.block(q.head, q.top + V(0, 0.07, 0), V(1.5, 0.12, 1.24), mirror, nil, { reflectance = 0.3 })
	local hang = r.joint(K.Sway, q.top + V(0, 0, 0.6), q.head, { amp = 0.05 })
	r.block(
		hang,
		q.top + V(0, -0.8, 0.94),
		V(2, 1.9, 0.08),
		veil,
		nil,
		{ transparency = 0.5 },
		turn(-0.24, 0, 0)
	)
	local trail = r.joint(K.Sway, q.top + V(0, -1.7, 1.2), hang, { amp = 0.09, phase = 1 })
	r.block(
		trail,
		q.top + V(0, -2, 1.9),
		V(2.3, 0.08, 1.6),
		veil,
		nil,
		{ transparency = 0.6 },
		turn(0.2, 0, 0)
	)
	-- echoes: the same head and shoulders, a step to either side
	for side = -1, 1, 2 do
		local off = V(side * 2.25, -0.16, 0.9)
		local echo = afloat(r, drifts, "part", q.headAt + off, 0.12, side * 0.25, V(side * 0.9, 0.1, 0.2))
		local ghost: Kit.Look = { transparency = 0.7, name = "Bob" }
		r.block(echo, q.headAt + off, q.headSize * 0.96, ice, nil, ghost)
		r.block(echo, q.chestAt + off, V(1.2, 1.1, 0.8), ice, nil, ghost)
		for eye = -1, 1, 2 do
			r.block(
				echo,
				q.headAt + off + V(eye * 0.56, 0.04, -0.7),
				V(0.34, 0.4, 0.16),
				rgb(70, 236, 220),
				"fine",
				{ material = Enum.Material.Neon, transparency = 0.45 }
			)
		end
	end
	for i = 0, 4 do -- mirrors
		local a = i / 5 * 2 * pi
		local at = V(0, 3.5 + i % 3 * 0.8, 0.5)
		local float = afloat(r, drifts, "orbit", at, 0.08, i / 5, V(0.5, 0.2, 0.5))
		r.block(
			float,
			at + V(math.sin(a) * 2.9, 0, math.cos(a) * 2.9),
			V(0.5, 0.72, 0.08),
			mirror,
			nil,
			{ reflectance = 0.45, name = "Bob" },
			turn(0, a, pi / 4)
		)
	end
end

-- Tempest, Stormmother: thunderheads for a mantle and wings of lightning.
function looks.tempest(r, drifts)
	local storm, cloud, bolt = rgb(92, 108, 224), rgb(78, 84, 116), rgb(255, 240, 120)
	local q = Body.build(r, {
		color = storm,
		belly = rgb(66, 78, 176),
		stripe = bolt,
		bands = NEON,
		limbs = rgb(56, 64, 140),
		blush = false,
		iris = rgb(200, 244, 255),
		brow = rgb(46, 50, 98),
		frown = 0.34,
		lid = 0.24,
		feelers = 0.72,
	})
	-- lightning runs along these points; every stretch is one bar
	local function strike(joint: number, points: { Vector3 }, thick: number, color: Color3)
		for i = 2, #points do
			r.limb(joint, points[i - 1], points[i], thick * (1 - (i - 2) * 0.17), color, nil, NEON)
		end
	end
	for side = -1, 1, 2 do
		for row, wing in
			{
				{
					V(0.5, 3, 0.6),
					V(1.7, 4.5, 0.9),
					V(1.9, 3.8, 0.95),
					V(3.1, 5.2, 1.2),
					V(3.2, 4.5, 1.2),
					V(4, 5.4, 1.4),
				},
				{
					V(0.5, 2.7, 0.7),
					V(1.8, 3.3, 1.1),
					V(1.9, 2.7, 1.1),
					V(3, 3.5, 1.5),
					V(3.1, 3, 1.5),
					V(3.7, 3.4, 1.8),
				},
			}
		do
			local j = r.joint(
				K.Wing,
				wing[1] * V(side, 1, 1),
				BODY,
				{ side = side, amp = 0.4, rate = 22, phase = row }
			)
			local points = {}
			for i, p in wing do
				points[i] = p * V(side, 1, 1)
			end
			strike(j, points, if row == 1 then 0.44 else 0.34, if row == 1 then bolt else rgb(150, 226, 255))
		end
	end
	-- clouds piled on her shoulders and rolling down her back
	for i, puff in
		{
			{ V(-0.98, 3.02, -0.1), 1.1 },
			{ V(0.98, 3.02, -0.1), 1.1 },
			{ V(-0.5, 3.22, 0.5), 1.06 },
			{ V(0.52, 3.16, 0.56), 1.16 },
			{ V(-1.34, 2.7, 0.3), 0.8 },
			{ V(1.36, 2.68, 0.26), 0.84 },
			{ V(-0.44, 2.72, 1.16), 1 },
			{ V(0.5, 2.6, 1.34), 0.92 },
		} :: { { any } }
	do
		local s = puff[2]
		r.block(
			BODY,
			puff[1],
			V(s, s * 0.78, s),
			if i % 3 == 0 then shade(cloud, 0.22) elseif i % 3 == 1 then cloud else shade(cloud, 0.1),
			nil,
			{ material = Enum.Material.Fabric, shadow = i < 5 },
			turn(0.1 * i, 0.7 * i, 0)
		)
	end
	-- crown: three bolts standing on a band of cloud
	r.block(q.crown, q.top + V(0, 0.14, 0), V(1.66, 0.36, 1.36), shade(cloud, -0.2), nil, FABRIC)
	for i = -1, 1 do
		local foot = q.top + V(i * 0.5, 0.2, -0.2 + math.abs(i) * 0.2)
		local h = if i == 0 then 1.9 else 1.3
		local s = if i == 0 then 1 else i
		strike(q.crown, {
			foot,
			foot + V(s * 0.3 + i * 0.1, h * 0.46, 0),
			foot + V(-s * 0.04 + i * 0.1, h * 0.4, 0),
			foot + V(s * 0.24 + i * 0.3, h, 0),
		}, 0.28, bolt)
	end
	-- a fork that calls the thunder
	local held, hand = Dress.staff(r, q)
	local steel = rgb(196, 206, 226)
	r.limb(held, hand - V(0, 1.6, 0), hand + V(0, 1.9, 0), 0.18, steel, nil, SHINE)
	r.block(held, hand + V(0, 1.94, 0), V(1.12, 0.18, 0.22), steel, nil, SHINE)
	for i = -1, 1 do
		r.limb(
			held,
			hand + V(i * 0.48, 1.96, 0),
			hand + V(i * 0.48, if i == 0 then 3 else 2.66, 0),
			0.17,
			if i == 0 then bolt else steel,
			nil,
			if i == 0 then NEON else SHINE
		)
	end
	for i = 0, 5 do -- rain
		local a = i / 6 * 2 * pi
		local at = V(0, 3.6 + i % 3 * 0.7, 0.4)
		local drop = afloat(r, drifts, "orbit", at, 0.14, i / 6, V(0.5, 0.3, 0.5))
		r.block(
			drop,
			at + V(math.sin(a) * 2.5, 0, math.cos(a) * 2.5),
			V(0.13, 0.62, 0.13),
			rgb(150, 226, 255),
			if i > 3 then "fine" else nil,
			{ material = Enum.Material.Neon, name = "Bob" },
			turn(0, a, 0) * turn(0, 0, 0.3)
		)
	end
end

-- Solstice, Queen of the Long Day: a turning sun at her back, four white wings, and three small worlds.
function looks.solstice(r, drifts)
	local white, gold, sun = rgb(255, 248, 226), rgb(255, 204, 74), rgb(255, 232, 130)
	local q = Body.build(r, {
		color = rgb(255, 232, 158),
		belly = white,
		stripe = gold,
		bands = SHINE,
		limbs = gold,
		eye = 0.5,
		lid = 0.16,
		brow = rgb(222, 158, 44),
		tail = 1.05,
		feelers = 0.8,
	})
	local heart = V(0, 4, 0.96)
	r.disc(BODY, C(heart) * turn(pi / 2, 0, 0), 0.24, 3.5, sun, nil, NEON)
	r.disc(BODY, C(heart) * turn(pi / 2, 0, 0), 0.34, 2.8, gold, nil, SHINE)
	r.limb(BODY, V(0, 2.9, 0.2), V(0, 3.1, 0.9), 0.3, gold)
	local wheel = afloat(r, drifts, "wheel", heart, 0.035, 0, Vector3.zero)
	for i = 0, 11 do
		local a = i / 12 * 2 * pi
		local long = if i % 2 == 0 then 1.24 else 0.74
		r.block(
			wheel,
			heart + V(math.sin(a) * (1.7 + long / 2), math.cos(a) * (1.7 + long / 2), 0.02),
			V(if i % 2 == 0 then 0.46 else 0.32, long, 0.16),
			if i % 2 == 0 then gold else sun,
			nil,
			{ material = Enum.Material.Neon, name = "Bob" },
			turn(0, 0, -a)
		)
	end
	for i, w in { { 3.5, 1.2, 0.36, 2.98 }, { 2.7, 1, -0.22, 2.56 } } do
		Dress.wings(r, {
			root = V(0.4, w[4], 0.36),
			span = w[1],
			chord = w[2],
			sweep = 0.42,
			rise = w[3],
			color = white,
			tip = sun,
			spar = gold,
			face = 1.2,
			phase = i * 0.5,
		})
	end
	Dress.circlet(r, q, gold, { 1.5, 0.9, 0.6, 0.6, 0.6, 0.6, 0.9 }, rgb(255, 130, 60), SHINE, 0.22)
	r.block(q.crown, q.top + V(0, 1.74, -0.46), V(0.44, 0.44, 0.44), WHITE, nil, NEON, turn(0.78, 0, 0.78))
	-- collar and long front of the gown
	r.block(BODY, V(0, 3.14, -0.22), V(1.68, 0.32, 1.3), white, nil, FABRIC)
	r.block(BODY, V(0, 2.3, -0.72), V(0.62, 1.8, 0.14), white, nil, FABRIC)
	for i = 0, 2 do
		r.block(
			BODY,
			V(0, 2.86 - i * 0.52, -0.82),
			V(0.3 - i * 0.05, 0.3 - i * 0.05, 0.12),
			gold,
			nil,
			NEON,
			turn(0, 0, pi / 4)
		)
	end
	for side = -1, 1, 2 do
		r.block(
			q.tail,
			q.tailAt + V(side * q.tailSize.X / 2, 0.1, 0),
			V(0.14, 0.62, 0.62),
			gold,
			nil,
			NEON,
			turn(pi / 4, 0, 0)
		)
	end
	local held, hand = Dress.staff(r, q)
	r.limb(held, hand - V(0, 1.6, 0), hand + V(0, 2, 0), 0.17, gold, nil, SHINE)
	r.disc(held, C(hand + V(0, 2.4, 0)) * turn(pi / 2, 0, 0), 0.2, 0.96, gold, nil, SHINE)
	r.disc(held, C(hand + V(0, 2.4, 0)) * turn(pi / 2, 0, 0), 0.3, 0.62, sun, nil, NEON)
	for i = 0, 2 do
		local at = V(0, 3.7 + i * 0.8, 0.4)
		local a = i / 3 * 2 * pi
		local s = 0.62 - i * 0.12
		local world = afloat(r, drifts, "orbit", at, 0.1 - i * 0.02, i / 3, V(0.4, 0.2, 0.4))
		local spot = at + V(math.sin(a) * (3.1 - i * 0.2), 0, math.cos(a) * (3.1 - i * 0.2))
		r.block(
			world,
			spot,
			V(s, s, s),
			({ rgb(96, 190, 255), rgb(255, 130, 90), rgb(150, 230, 130) })[i + 1],
			nil,
			{ name = "Bob" },
			turn(0.4, 0.5, 0)
		)
		r.block(world, spot, V(s * 1.8, 0.08, s * 1.8), gold, nil, SHINE, turn(0.4, 0.5, 0.3))
	end
end

-- Primordia, The First Queen: older than the hill. Stone with living light in it, roots for antlers, six torn wings,
-- eggs that glow in her abdomen and circle her.
function looks.primordia(r, drifts)
	local rock, moss, life = rgb(58, 82, 88), rgb(92, 158, 84), rgb(72, 255, 218)
	local root = rgb(126, 96, 72)
	local rune: Kit.Look = NEON
	local q = Body.build(r, {
		color = rock,
		look = { material = Enum.Material.Slate },
		limbs = rgb(48, 66, 74),
		blush = false,
		iris = life,
		brow = shade(rock, 0.2),
		lid = 0.2,
		head = V(1.86, 1.42, 1.48),
		chest = V(1.56, 0.94, 1.1),
		tail = 0,
		feelers = 0,
		jaw = 0.4,
	})
	-- five rings of stone, light in every gap, windows with eggs in them
	local base = V(0, 1.56, 1.6)
	local rings = { { 1.7, 0.6 }, { 2.2, 0.84 }, { 2.5, 0.94 }, { 2.1, 0.8 }, { 1.4, 0.62 } }
	local z = 0
	for i, s in rings do
		local y = 0.08 * i
		z += s[2] / 2
		local at = base + V(0, y, z)
		r.block(
			q.tail,
			at,
			V(s[1], s[1] * 0.88, s[2]),
			if i % 2 == 1 then rock else shade(rock, 0.1),
			nil,
			{ material = Enum.Material.Slate, shadow = true }
		)
		z += s[2] / 2 + 0.12
		if i < #rings then
			local w = math.min(s[1], rings[i + 1][1]) - 0.3
			r.block(q.tail, base + V(0, y + 0.04, z - 0.06), V(w, w * 0.88, 0.3), life, nil, rune)
		end
		if i > 1 and i < 5 then
			for side = -1, 1, 2 do
				r.egg(
					q.tail,
					at + V(side * s[1] * 0.49, -0.06, 0),
					V(0.34, 0.76, 0.56),
					rgb(190, 255, 236),
					nil,
					rune
				)
			end
		end
	end
	for i, at in { V(-0.5, 1.12, 0.1), V(0.46, 1.16, 0.7), V(-0.1, 1.04, -0.8) } do -- moss and mushrooms
		local spot = base + V(0, 0.24, 1.9) + at
		r.block(q.tail, spot, V(1, 0.24, 0.8), moss, nil, Kit.studded({}), turn(0.05 * i, i, 0))
		if i < 3 then
			local h = 0.66 + i * 0.16
			r.block(q.tail, spot + V(0, h / 2, 0), V(0.2, h, 0.2), CREAM)
			r.block(q.tail, spot + V(0, h, 0), V(0.74, 0.3, 0.74), rgb(255, 128, 92), nil, nil, turn(0, i, 0))
			r.block(
				q.tail,
				spot + V(0, h + 0.2, 0),
				V(0.42, 0.16, 0.42),
				rgb(255, 190, 150),
				"fine",
				nil,
				turn(0, i, 0)
			)
		end
	end
	-- antlers of root with lights at every end
	for side = -1, 1, 2 do
		local at = q.top + V(side * 0.56, -0.05, 0.1)
		local function branch(from: Vector3, to: Vector3, thick: number, lit: boolean)
			local a, b = at + from * V(side, 1, 1), at + to * V(side, 1, 1)
			r.limb(q.crown, a, b, thick, root)
			if lit then
				r.block(q.crown, b, V(0.34, 0.34, 0.34), life, nil, rune, turn(0.78, 0, 0.78))
			end
		end
		branch(V(0, 0, 0), V(0.7, 0.9, 0.05), 0.32, false)
		branch(V(0.66, 0.84, 0.05), V(0.56, 2, 0.1), 0.24, true)
		branch(V(0.66, 0.84, 0.05), V(1.62, 1.36, 0.1), 0.24, false)
		branch(V(1.56, 1.32, 0.1), V(1.7, 2.24, 0.1), 0.18, true)
		branch(V(1.56, 1.32, 0.1), V(2.4, 1.5, 0.1), 0.18, true)
	end
	r.block(q.crown, q.top + V(0, 0.1, 0), V(1.4, 0.24, 1.1), moss, nil, Kit.studded({}))
	r.block(q.head, q.headAt + V(0, 0.42, -0.74), V(0.36, 0.36, 0.14), life, nil, rune, turn(0, 0, pi / 4))
	-- wings that have seen everything
	for i, w in
		{ { 3.4, 0.96, 0.6, 3.06, 0.4 }, { 3, 0.86, 0.16, 2.72, 0.5 }, { 2.2, 0.72, -0.3, 2.36, 0.66 } }
	do
		Dress.wings(r, {
			root = V(0.44, w[4], 0.4),
			span = w[1],
			chord = w[2],
			sweep = w[5],
			rise = w[3],
			color = rgb(86, 200, 190),
			tip = rgb(150, 255, 226),
			spar = root,
			clear = 0.28,
			phase = i * 0.4,
		})
	end
	-- runes on her breast, moss on her shoulders
	r.block(BODY, V(0, 2.76, -0.78), V(0.14, 0.7, 0.1), life, nil, rune)
	for side = -1, 1, 2 do
		r.block(BODY, V(side * 0.3, 2.84, -0.78), V(0.14, 0.5, 0.1), life, nil, rune, turn(0, 0, side * 0.7))
		r.block(
			BODY,
			V(side * 0.78, 3.22, -0.16),
			V(0.86, 0.3, 1.1),
			moss,
			nil,
			Kit.studded({}),
			turn(0, 0, -side * 0.16)
		)
	end
	-- a staff with the first egg in it
	local held, hand = Dress.staff(r, q)
	r.limb(held, hand - V(0, 1.7, 0), hand + V(0, 1.7, 0), 0.22, root)
	for side = -1, 1, 2 do
		r.limb(held, hand + V(0, 1.62, 0), hand + V(side * 0.52, 2.2, 0), 0.18, root)
		r.limb(held, hand + V(side * 0.5, 2.14, 0), hand + V(side * 0.3, 2.86, 0), 0.15, root)
	end
	r.egg(held, hand + V(0, 2.32, 0), V(0.72, 0.96, 0.72), rgb(190, 255, 236), nil, rune)
	for i = 0, 5 do
		local a = i / 6 * 2 * pi
		local at = V(0, 4.3 + i % 3 * 0.7, 0.6)
		local egg = afloat(r, drifts, "orbit", at, 0.045, i / 6, V(0.5, 0.24, 0.5))
		r.egg(
			egg,
			at + V(math.sin(a) * 3.5, 0, math.cos(a) * 3.5),
			V(0.4, 0.56, 0.4),
			if i % 2 == 0 then life else rgb(190, 255, 236),
			nil,
			{ material = Enum.Material.Neon, name = "Bob" }
		)
	end
end
return looks
