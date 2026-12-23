--!strict
-- The queens of the lower ranks, Common to Rare: honest cloth, straw, stone and leaves. One strong shape each.
local Kit = require(script.Parent.Parent.Kit)
local Pose = require(script.Parent.Parent.Ants.Pose)
local Rigger = require(script.Parent.Parent.Ants.Rigger)
local Body = require(script.Parent.Body)
local Dress = require(script.Parent.Dress)
local K, BODY = Pose.Kind, Rigger.BODY
local V, C, rgb, turn = Vector3.new, CFrame.new, Kit.rgb, CFrame.Angles
local shade = Kit.shade
type R = Rigger.Rigger
type Drift = Dress.Drift
export type Look = (r: R, drifts: { Drift }) -> ()

local pi = math.pi
local FABRIC: Kit.Look = { material = Enum.Material.Fabric }
local NEON: Kit.Look = { material = Enum.Material.Neon }
local SHINE: Kit.Look = { reflectance = 0.15 }
local GOLD, WOOD, LEAF, CREAM = rgb(255, 202, 66), rgb(134, 88, 52), rgb(92, 170, 76), rgb(255, 246, 226)
local looks: { [string]: Look } = {}

-- Breeze, Sky Princess: young, slim, four clear wings, a collar of cloud and a dandelion for a parasol.
function looks.breeze(r)
	local sky, white = rgb(150, 206, 242), rgb(250, 253, 255)
	local q = Body.build(r, {
		color = sky,
		belly = rgb(184, 224, 248),
		stripe = white,
		tail = 0.82,
		tailTilt = 0.2,
		eye = 0.5,
		chest = V(1.12, 0.74, 0.9),
	})
	Dress.wings(r, {
		root = V(0.34, 2.9, 0.34),
		span = 2.9,
		chord = 1.1,
		sweep = 0.5,
		rise = 0.62,
		color = rgb(226, 244, 255),
		tip = rgb(190, 228, 255),
		spar = rgb(108, 172, 224),
		clear = 0.18,
	})
	Dress.wings(r, {
		root = V(0.34, 2.5, 0.46),
		span = 2.2,
		chord = 0.9,
		sweep = 0.6,
		rise = 0.05,
		color = rgb(226, 244, 255),
		tip = rgb(190, 228, 255),
		clear = 0.18,
		phase = 0.4,
	})
	Dress.ring(V(0, 3.16, -0.22), 7, 0.62, 0.56, function(cf, i)
		local s = if i % 2 == 1 then 0.62 else 0.5
		r.block(BODY, cf.Position, V(s, s * 0.8, s), white, nil, FABRIC, cf.Rotation * turn(0, 0.5, 0))
	end)
	Dress.circlet(r, q, rgb(214, 224, 236), {}, rgb(120, 220, 255))
	for i = -1, 1 do -- three feathers
		local lean = turn(0.14, 0, -i * 0.42)
		local foot = q.top + V(i * 0.22, 0.2, 0.1)
		local h = if i == 0 then 1.3 else 1
		r.block(q.crown, foot + lean * V(0, h / 2, 0), V(0.34, h, 0.12), white, nil, nil, lean)
		r.block(
			q.crown,
			foot + lean * V(0, h - 0.06, 0),
			V(0.4, 0.34, 0.2),
			rgb(94, 176, 236),
			nil,
			nil,
			lean
		)
	end
	local held, hand = Dress.staff(r, q)
	local head = hand + V(0.35, 2.5, -0.1)
	r.limb(held, hand - V(0.12, 0.9, 0), head, 0.12, rgb(126, 190, 104))
	r.block(held, head, V(0.34, 0.34, 0.34), rgb(214, 190, 130))
	for i = 0, 5 do
		local a = i / 6 * 2 * pi
		local out = V(math.cos(a), math.sin(a), if i % 2 == 0 then 0.3 else -0.3).Unit
		r.limb(held, head, head + out * 0.62, 0.07, white)
		r.block(held, head + out * 0.68, V(0.3, 0.3, 0.3), white, nil, FABRIC, turn(a, a, 0))
	end
end

-- Clove, Harvest Queen: a wide straw hat stuck with wheat and poppies, a sheaf under her arm.
function looks.clove(r)
	local straw, ripe = rgb(238, 200, 108), rgb(226, 166, 62)
	local q = Body.build(r, {
		color = rgb(196, 138, 66),
		belly = rgb(212, 164, 84),
		stripe = rgb(140, 88, 44),
		feelers = 0.75,
		lid = 0.1,
	})
	-- brim, crown of the hat, ribbon
	local tilt = turn(0.1, 0, 0)
	r.block(q.crown, q.top + V(0, 0.04, 0.05), V(3.3, 0.16, 2.5), straw, nil, { shadow = true }, tilt)
	r.block(q.crown, q.top + V(0, 0.06, 0.05), V(2.4, 0.17, 3.2), shade(straw, -0.05), nil, nil, tilt)
	r.block(q.crown, q.top + V(0, 0.34, 0.08), V(1.6, 0.4, 1.5), rgb(196, 62, 54), nil, FABRIC, tilt)
	r.block(q.crown, q.top + V(0, 0.7, 0.12), V(1.44, 0.7, 1.34), straw, nil, nil, tilt)
	local function wheat(joint: number, foot: Vector3, lean: CFrame, long: number)
		r.block(joint, foot + lean * V(0, long / 2, 0), V(0.08, long, 0.08), ripe, nil, nil, lean)
		for i = 0, 2 do
			r.block(
				joint,
				foot + lean * V(0, long + i * 0.22, 0),
				V(0.34 - i * 0.05, 0.2, 0.22),
				if i % 2 == 0 then ripe else shade(ripe, 0.3),
				nil,
				nil,
				lean * turn(0, i * 0.8, 0)
			)
		end
	end
	for i = -1, 1 do
		wheat(q.crown, q.top + V(0.62 + i * 0.12, 0.4, -0.5 + i * 0.24), turn(-0.1, 0, -0.42 - i * 0.24), 0.8)
	end
	for i = 0, 1 do -- poppies on the ribbon
		local at = q.top + V(-0.5 + i * 0.52, 0.32, -0.76)
		r.block(q.crown, at, V(0.42, 0.42, 0.2), rgb(240, 82, 60), nil, nil, turn(0, 0, 0.4 + i))
		r.block(q.crown, at - V(0, 0, 0.1), V(0.16, 0.16, 0.12), Rigger.INK, "fine")
	end
	-- the sheaf, tied in the middle
	local held, hand = Dress.staff(r, q, true)
	for i = -2, 2 do
		wheat(held, hand + V(i * 0.1, -0.7, -0.1 + i % 2 * 0.12), turn(0.12 * (i % 2), 0, -i * 0.17), 1.5)
	end
	r.block(held, hand + V(0, 0.02, -0.06), V(0.84, 0.24, 0.48), rgb(196, 62, 54), nil, FABRIC)
	-- apron with a pocket
	r.block(BODY, V(0, 2.05, -0.56), V(0.98, 1.1, 0.1), CREAM, nil, FABRIC, turn(-0.06, 0, 0))
	r.block(BODY, V(0, 1.84, -0.62), V(0.56, 0.44, 0.1), rgb(226, 206, 160), "fine", FABRIC)
end

-- Nettle, Young Queen: just hatched and spoiling for a fight. Stinging leaves, wing stubs, a wooden sword.
function looks.nettle(r)
	local green, deep = rgb(142, 196, 84), rgb(62, 124, 56)
	local q = Body.build(r, {
		color = green,
		belly = rgb(120, 178, 78),
		stripe = deep,
		tail = 0.88,
		head = V(1.9, 1.5, 1.5),
		eye = 0.54,
		frown = 0.22,
		feelers = 0.8,
		jaw = 0.36,
	})
	-- a leaf: stalk side broad, then a point; toothed edges come from the turned blocks
	local function leaf(joint: number, foot: Vector3, lean: CFrame, long: number, wide: number, color: Color3)
		r.block(joint, foot + lean * V(0, long * 0.36, 0), V(wide, long * 0.66, 0.12), color, nil, nil, lean)
		for i = 0, 1 do
			local w = wide * (0.8 - i * 0.24)
			r.block(
				joint,
				foot + lean * V(0, long * (0.44 + i * 0.3), 0),
				V(w, w, 0.18),
				shade(color, 0.12 + i * 0.1),
				nil,
				nil,
				lean * turn(0, 0, pi / 4)
			)
		end
	end
	r.block(q.crown, q.top + V(0, 0.08, 0), V(1.5, 0.24, 1.2), deep)
	for i = -2, 2 do
		local up = 1.5 - math.abs(i) * 0.24
		leaf(
			q.crown,
			q.top + V(i * 0.34, 0.1, -0.14 + math.abs(i) * 0.16),
			turn(0.06, -i * 0.25, -i * 0.36),
			up,
			0.52,
			if i % 2 == 0 then rgb(96, 182, 70) else deep
		)
	end
	for side = -1, 1, 2 do -- what is left of her wings, and a collar leaf
		r.block(
			BODY,
			V(side * 0.6, 2.86, 0.42),
			V(0.7, 0.42, 0.1),
			rgb(226, 244, 214),
			nil,
			{ transparency = 0.15 },
			turn(0.5, -side * 0.5, side * 0.6)
		)
		leaf(BODY, V(side * 0.3, 3.1, -0.4), turn(-0.5, side * 0.4, -side * 1.9), 1.1, 0.5, deep)
	end
	for i = 0, 3 do -- stinging hairs down the back
		r.limb(
			q.tail,
			q.tailAt + V(0, 0.7, -0.62 + i * 0.44),
			q.tailAt + V(0, 1.42 - i * 0.1, -0.44 + i * 0.52),
			0.14,
			rgb(232, 246, 200)
		)
	end
	local held, hand = Dress.staff(r, q)
	r.block(held, hand + V(0.02, 0.24, -0.02), V(0.86, 0.16, 0.24), rgb(96, 60, 38))
	r.block(held, hand + V(0.02, 1.2, -0.02), V(0.32, 1.8, 0.16), rgb(206, 160, 100))
	r.block(
		held,
		hand + V(0.02, 2.1, -0.02),
		V(0.23, 0.23, 0.15),
		rgb(206, 160, 100),
		nil,
		nil,
		turn(0, 0, pi / 4)
	)
end

-- Cobble, Shellwright: half mason, half snail. A great spiral shell on her back, a wall for a crown, a hammer.
function looks.cobble(r)
	local stone, dark = rgb(160, 162, 176), rgb(108, 110, 126)
	local q = Body.build(r, {
		color = rgb(142, 144, 160),
		look = { material = Enum.Material.Slate },
		limbs = rgb(92, 92, 108),
		tail = 0,
		head = V(1.85, 1.3, 1.45),
		chest = V(1.55, 0.86, 1.1),
		lid = 0.15,
		feelers = 0.6,
	})
	-- the shell winds in from both sides
	local shell, line = rgb(226, 178, 128), rgb(172, 108, 74)
	local middle = V(0, 2.3, 2.35)
	r.block(q.tail, V(0, 1.12, 2.3), V(1.2, 0.86, 2.9), shade(stone, 0.12), nil, { shadow = true })
	r.block(q.tail, V(0, 0.98, 3.86), V(0.8, 0.5, 0.4), dark)
	for i, step in { { 3.3, 1.5 }, { 2.66, 1.9 }, { 1.96, 2.28 }, { 1.24, 2.64 }, { 0.56, 2.96 } } do
		r.disc(
			q.tail,
			C(middle + V(0, (i - 1) * 0.07, -(i - 1) * 0.09)) * turn(0, 0, pi / 2),
			step[2],
			step[1],
			if i % 2 == 1 then shell else line,
			nil,
			{ shadow = i < 3 }
		)
	end
	for side = -1, 1, 2 do -- cobbles for shoulders
		r.block(
			BODY,
			V(side * 0.86, 3.02, -0.16),
			V(0.78, 0.56, 0.9),
			stone,
			nil,
			Kit.studded({ shadow = true }),
			turn(0, 0, -side * 0.2)
		)
	end
	-- battlements
	r.block(
		q.crown,
		q.top + V(0, 0.2, 0),
		V(1.62, 0.44, 1.36),
		stone,
		nil,
		{ material = Enum.Material.Slate }
	)
	Dress.ring(q.top, 8, 0.68, 0.55, function(cf, i)
		if i % 2 == 1 then
			r.block(
				q.crown,
				cf.Position + V(0, 0.66, 0),
				V(0.5, 0.56, 0.34),
				if i % 4 == 1 then stone else dark,
				nil,
				Kit.studded({}),
				cf.Rotation
			)
		end
	end)
	r.block(q.crown, q.top + V(0, 0.24, -0.68), V(0.34, 0.34, 0.16), rgb(120, 200, 255), nil, NEON)
	local held, hand = Dress.staff(r, q)
	r.limb(held, hand - V(0, 0.7, 0), hand + V(0.1, 1.3, 0), 0.2, WOOD)
	r.block(held, hand + V(0.1, 1.42, 0), V(1.24, 0.7, 0.7), dark, nil, { material = Enum.Material.Slate })
	r.block(held, hand + V(0.1, 1.42, 0), V(0.3, 0.8, 0.8), GOLD, nil, SHINE)
end

-- Bristle, Drill Queen: a brush of a crest, epaulettes, and a baton she points with.
function looks.bristle(r)
	local coat, brush = rgb(196, 102, 58), rgb(214, 48, 44)
	local q = Body.build(r, {
		color = coat,
		belly = rgb(168, 84, 50),
		stripe = rgb(248, 214, 150),
		chest = V(1.42, 0.86, 1),
		frown = 0.34,
		lid = 0.14,
		jaw = 0.4,
		feelers = 0.7,
	})
	-- helmet with a cheek guard on both sides; the crest stands across it
	r.block(q.crown, q.top + V(0, 0.02, 0.06), V(1.96, 0.34, 1.6), rgb(196, 150, 72), nil, SHINE)
	r.block(q.crown, q.top + V(0, 0.32, 0.1), V(1.5, 0.4, 1.24), rgb(220, 176, 92), nil, SHINE)
	for side = -1, 1, 2 do
		r.block(
			q.crown,
			q.headAt + V(side * 0.95, 0.26, 0.24),
			V(0.16, 1, 0.62),
			rgb(196, 150, 72),
			nil,
			SHINE
		)
	end
	for i = -5, 5 do
		local lean = turn(0, 0, -i * 0.25)
		r.block(
			q.crown,
			q.top + V(0, 0.2, 0.12) + lean * V(0, 1.02, 0),
			V(0.22, 1.04 - math.abs(i) * 0.03, 0.46),
			if i % 2 == 0 then brush else shade(brush, 0.22),
			nil,
			nil,
			lean
		)
	end
	for side = -1, 1, 2 do
		r.block(BODY, V(side * 0.84, 3.16, -0.2), V(0.72, 0.2, 0.9), GOLD, nil, Kit.studded({}))
		for i = -1, 1 do
			r.block(BODY, V(side * 1.14, 2.94, -0.2 + i * 0.28), V(0.12, 0.34, 0.16), GOLD, "fine")
		end
		for i = 0, 2 do -- bristles down her sides
			local at = q.tailAt + V(side * 0.86, 0.6, -0.4 + i * 0.5)
			r.limb(q.tail, at, at + V(side * 0.46, 0.5, 0.2), 0.12, rgb(248, 214, 150))
		end
	end
	r.block(BODY, V(0, 2.78, -0.72), V(0.18, 0.72, 0.1), rgb(120, 52, 36), "fine")
	for i = 0, 1 do -- medals
		r.block(BODY, V(-0.36, 2.86 - i * 0.04, -0.72 - i * 0.02), V(0.2, 0.34, 0.1), brush, "fine")
	end
	r.block(BODY, V(-0.36, 2.62, -0.74), V(0.26, 0.26, 0.12), GOLD, nil, SHINE, turn(0, 0, pi / 4))
	local held, hand = Dress.staff(r, q)
	r.limb(held, hand - V(0.24, 0.5, 0), hand + V(0.5, 1.2, -0.2), 0.16, rgb(74, 48, 40))
	r.block(held, hand + V(0.52, 1.24, -0.2), V(0.34, 0.34, 0.34), GOLD, nil, SHINE)
end

-- Fern, Watcher: curled fronds for a crown, a cloak of leaflets, a spyglass always at hand.
function looks.fern(r)
	local green, dark = rgb(96, 172, 104), rgb(44, 106, 64)
	local q = Body.build(r, {
		color = green,
		belly = rgb(74, 148, 88),
		stripe = rgb(178, 224, 130),
		lid = 0.22,
		feelers = 0,
	})
	r.block(q.crown, q.top + V(0, 0.08, 0), V(1.4, 0.24, 1.14), dark)
	-- a frond that rolls itself up, one on each side and a small one in front
	local function curl(foot: Vector3, side: number, size: number, color: Color3)
		local at, a = foot, pi / 2
		for i = 0, 8 do
			local step = size * (0.5 - i * 0.034)
			local to = at + V(side * math.cos(a), math.sin(a), 0) * step
			r.limb(
				q.crown,
				at,
				to,
				size * (0.34 - i * 0.018),
				if i % 2 == 0 then color else shade(color, 0.18)
			)
			at = to
			a += if i < 2 then -0.24 else -0.86
		end
	end
	curl(q.top + V(0.4, 0.1, 0), 1, 1.12, rgb(118, 194, 84))
	curl(q.top + V(-0.4, 0.1, 0), -1, 1.12, rgb(118, 194, 84))
	r.block(
		q.crown,
		q.top + V(0, 0.4, -0.4),
		V(0.4, 0.62, 0.2),
		rgb(178, 224, 130),
		nil,
		nil,
		turn(0, 0, pi / 4)
	)
	-- leaflets from the neck back over the abdomen, on a stalk
	local fronds = r.joint(K.Sway, V(0, 3, 0.4), BODY, { amp = 0.03 })
	r.limb(fronds, V(0, 2.92, 0.3), V(0, 3.36, 3.1), 0.2, dark)
	for i = 0, 5 do
		local wide = 1.7 - math.abs(i - 1.6) * 0.22
		for side = -1, 1, 2 do
			r.block(
				fronds,
				V(side * wide * 0.44, 2.96 + i * 0.08 - wide * 0.1, 0.46 + i * 0.5),
				V(wide, 0.12, 0.42),
				if i % 2 == 0 then rgb(118, 194, 84) else green,
				if i == 5 then "fine" else nil,
				nil,
				turn(0, side * 0.32, -side * 0.36)
			)
		end
	end
	for side = -1, 1, 2 do
		r.block(BODY, V(side * 0.42, 3.1, -0.62), V(0.9, 0.36, 0.12), dark, nil, nil, turn(0, 0, side * 0.5))
	end
	local held, hand = Dress.staff(r, q)
	local along = V(-0.1, 0.62, -0.8).Unit
	r.limb(held, hand - along * 0.4, hand + along * 0.45, 0.34, WOOD)
	r.limb(held, hand + along * 0.4, hand + along * 0.95, 0.44, rgb(214, 166, 82), nil, SHINE)
	r.limb(held, hand + along * 0.92, hand + along * 1.02, 0.34, rgb(196, 236, 255), nil, NEON)
	r.limb(held, hand - along * 0.52, hand - along * 0.36, 0.42, rgb(214, 166, 82), nil, SHINE)
end

-- Sorrel, Elder Queen: a grey bun, thick spectacles, a knitted shawl, and the spade she still digs with.
function looks.sorrel(r)
	local wine, wool, hair = rgb(172, 86, 78), rgb(236, 222, 196), rgb(226, 226, 232)
	local q = Body.build(r, {
		color = wine,
		belly = rgb(144, 70, 68),
		stripe = rgb(214, 150, 122),
		stoop = 0.34,
		lid = 0.3,
		brow = hair,
		feelers = 0.7,
		head = V(1.7, 1.3, 1.35),
	})
	Dress.glasses(r, q, GOLD, 0.78, 0)
	-- hair in steps, the bun, two pins; a very small crown
	r.block(q.head, q.headAt + V(0, 0.58, 0.16), V(1.84, 0.46, 1.36), hair, nil, FABRIC)
	r.block(q.head, q.headAt + V(0, 0.2, 0.52), V(1.86, 0.9, 0.7), shade(hair, -0.08), nil, FABRIC)
	local bun = q.top + V(0, 0.5, 0.42)
	r.block(q.head, bun, V(1.05, 0.8, 0.95), hair, nil, FABRIC)
	r.block(q.head, bun + V(0, 0.02, 0), V(1.14, 0.3, 1.04), shade(hair, -0.12), nil, FABRIC)
	for side = -1, 1, 2 do
		r.limb(
			q.head,
			bun + V(-side * 0.7, -0.32, 0.1),
			bun + V(side * 0.8, 0.52, -0.1),
			0.1,
			rgb(214, 80, 70)
		)
	end
	r.block(q.crown, bun + V(0, 0.52, 0), V(0.66, 0.26, 0.6), GOLD, nil, SHINE)
	Dress.ring(bun, 4, 0.24, 0.22, function(cf)
		r.block(q.crown, cf.Position + V(0, 0.78, 0), V(0.14, 0.32, 0.14), GOLD, nil, SHINE, cf.Rotation)
	end)
	-- shawl: two crossed ends in front, a point behind, a fringe
	for side = -1, 1, 2 do
		r.block(
			BODY,
			V(side * 0.42, 2.72, -0.72),
			V(0.62, 1.3, 0.16 + side * 0.04),
			if side > 0 then wool else shade(wool, -0.1),
			nil,
			FABRIC,
			turn(0, 0, -side * 0.62)
		)
		r.block(
			BODY,
			V(side * 0.8, 2.86, -0.1),
			V(0.5, 0.8, 1.24),
			wool,
			nil,
			FABRIC,
			turn(0, 0, -side * 0.24)
		)
	end
	local shawl = r.joint(K.Sway, V(0, 3, 0.4), BODY, { amp = 0.03 })
	r.block(shawl, V(0, 2.68, 0.66), V(1.9, 0.9, 0.2), wool, nil, FABRIC, turn(-0.4, 0, 0))
	r.block(shawl, V(0, 2.2, 0.94), V(1.3, 0.7, 0.18), rgb(206, 116, 96), nil, FABRIC, turn(-0.4, 0, 0))
	r.block(BODY, V(0, 2.9, -0.86), V(0.36, 0.36, 0.14), rgb(255, 150, 70), nil, NEON, turn(0, 0, pi / 4))
	local held, hand = Dress.staff(r, q)
	local foot = V(hand.X + 0.36, 0, hand.Z - 0.24)
	r.limb(held, foot + V(0, 0.7, 0), hand + V(0, 0.9, 0), 0.2, WOOD)
	r.block(held, hand + V(0, 0.98, 0), V(0.74, 0.2, 0.22), WOOD)
	r.block(held, foot + V(0, 0.52, 0), V(0.86, 0.84, 0.14), rgb(176, 184, 196), nil, SHINE)
	r.block(held, foot + V(0, 0.11, 0), V(0.5, 0.2, 0.12), rgb(206, 212, 222), nil, SHINE)
end

-- Marigold, Stateswoman: her whole head is the heart of a flower. A sash, a medal and a speech to give.
function looks.marigold(r)
	local orange, yellow = rgb(255, 146, 34), rgb(255, 206, 60)
	local q = Body.build(r, {
		color = rgb(250, 176, 62),
		belly = rgb(255, 160, 52),
		stripe = rgb(255, 232, 150),
		feelers = 0.72,
	})
	for ring = 0, 1 do
		local n = if ring == 0 then 11 else 10
		for i = 0, n - 1 do
			local a = (i + ring * 0.5) / n * 2 * pi
			local out = 1.62 - ring * 0.42
			r.block(
				q.head,
				q.headAt + V(math.sin(a) * out, math.cos(a) * out, 0.5 - ring * 0.18),
				V(0.86 - ring * 0.12, 1.06, 0.2),
				if ring == 1 then yellow elseif i % 2 == 0 then orange else rgb(255, 122, 30),
				nil,
				{ shadow = ring == 0 },
				turn(0, 0, -a) * turn(0.2, 0, 0)
			)
		end
	end
	r.block(q.head, q.headAt + V(0, 0, 0.5), V(2.2, 2, 0.3), rgb(206, 96, 26))
	Dress.circlet(r, q, GOLD, { 0.5, 0.3, 0.3, 0.3, 0.3 }, rgb(120, 230, 120))
	for side = -1, 1, 2 do
		r.block(
			BODY,
			V(side * 0.5, 3.1, -0.5),
			V(0.98, 0.42, 0.16),
			LEAF,
			nil,
			nil,
			turn(-0.4, 0, side * 0.36)
		)
	end
	r.block(BODY, V(0.04, 2.5, -0.74), V(0.36, 1.6, 0.12), rgb(70, 120, 214), nil, FABRIC, turn(0, 0, 0.62))
	r.block(BODY, V(0.46, 1.94, -0.77), V(0.42, 0.42, 0.16), GOLD, nil, SHINE, turn(0, 0, pi / 4))
	local held, hand = Dress.staff(r, q, true)
	r.block(held, hand + V(0, 0.34, -0.12), V(1, 1.14, 0.1), CREAM)
	r.limb(held, hand + V(-0.62, 0.92, -0.12), hand + V(0.62, 0.92, -0.12), 0.24, rgb(236, 214, 164))
	r.limb(held, hand + V(-0.62, -0.24, -0.12), hand + V(0.62, -0.24, -0.12), 0.24, rgb(236, 214, 164))
	for i = 0, 2 do
		r.block(held, hand + V(-0.06, 0.62 - i * 0.26, -0.18), V(0.6, 0.08, 0.06), rgb(150, 110, 80), "fine")
	end
	r.block(held, hand + V(0.26, -0.02, -0.2), V(0.24, 0.24, 0.1), rgb(214, 60, 60), "fine")
end

-- Ember, Kiln Queen: brick and soot outside, fire within. A chimney on her back and a crown that burns.
function looks.ember(r)
	local soot, brick, glow, hot = rgb(84, 62, 66), rgb(190, 84, 56), rgb(255, 116, 32), rgb(255, 206, 80)
	local q = Body.build(r, {
		color = soot,
		belly = brick,
		stripe = glow,
		bands = NEON,
		limbs = rgb(60, 46, 52),
		blush = false,
		iris = hot,
		brow = rgb(44, 34, 40),
		frown = 0.16,
		feelers = 0.7,
	})
	for i, at in { V(-0.3, 2.86, -0.7), V(0.26, 2.68, -0.7), V(-0.04, 2.2, -0.52) } do -- cracks in the clay
		r.block(BODY, at, V(0.12, 0.52, 0.12), glow, nil, NEON, turn(0, 0, 0.7 - i * 0.62))
	end
	for side = -1, 1, 2 do -- fire doors in the side of the kiln
		r.block(q.tail, q.tailAt + V(side * q.tailSize.X * 0.49, -0.1, 0), V(0.18, 1, 0.76), rgb(66, 50, 54))
		r.block(
			q.tail,
			q.tailAt + V(side * q.tailSize.X * 0.52, -0.14, 0),
			V(0.18, 0.66, 0.46),
			hot,
			nil,
			NEON
		)
	end
	local pot = q.tailAt + V(0, 0.9, 0.2)
	r.block(q.tail, pot + V(0, 0.3, 0), V(1, 0.9, 1), shade(brick, -0.12), nil, { shadow = true })
	r.block(q.tail, pot + V(0, 0.84, 0), V(1.24, 0.3, 1.24), shade(brick, 0.2), nil, Kit.studded({}))
	-- a flame: three stacked tongues, each on its own hinge
	local function flame(joint: number, foot: Vector3, size: number, phase: number)
		local low = r.joint(K.Sway, foot, joint, { amp = 0.1, phase = phase })
		r.block(low, foot + V(0, 0.34, 0) * size, V(0.5, 0.74, 0.5) * size, glow, nil, NEON, turn(0, 0.5, 0))
		local tip = r.joint(K.Sway, foot + V(0, 0.6, 0) * size, low, { amp = 0.2, phase = phase + 0.9 })
		r.block(
			tip,
			foot + V(0, 0.84, 0) * size,
			V(0.32, 0.62, 0.32) * size,
			rgb(255, 162, 48),
			nil,
			NEON,
			turn(0.1, 0.9, 0.1)
		)
		r.block(tip, foot + V(0, 1.24, 0) * size, V(0.16, 0.4, 0.16) * size, hot, nil, NEON)
	end
	flame(q.tail, pot + V(0, 0.92, 0), 1.5, 0)
	r.block(q.crown, q.top + V(0, 0.12, 0), V(1.44, 0.3, 1.16), rgb(56, 42, 48))
	for i = -2, 2 do
		local far = math.abs(i)
		flame(q.crown, q.top + V(i * 0.32, 0.2, -0.24 + far * 0.18), 1.12 - far * 0.2, i * 1.3)
	end
	local held, hand = Dress.staff(r, q)
	r.limb(held, hand - V(0, 1, 0), hand + V(0.2, 1.5, -0.1), 0.14, rgb(56, 52, 62))
	r.block(held, hand + V(0.22, 1.62, -0.1), V(0.5, 0.5, 0.5), glow, nil, NEON, turn(0.6, 0.6, 0))
	r.block(held, hand + V(0.2, 1.36, -0.1), V(0.62, 0.14, 0.62), rgb(56, 52, 62))
end

-- Swift, Storm Chaser: flying cap, goggles, a scarf in the wind, and wings swept like a swallow's.
function looks.swift(r)
	local blue, navy, leather = rgb(86, 156, 230), rgb(58, 104, 196), rgb(142, 88, 54)
	local q = Body.build(r, {
		color = blue,
		belly = rgb(70, 134, 214),
		stripe = CREAM,
		tail = 0.8,
		tailTilt = 0.24,
		chest = V(1.2, 0.78, 0.95),
		feelers = 0,
	})
	for i, w in { { 3.3, 0.9, 0.62, 0.34, 2.92 }, { 2.4, 0.66, 0.9, -0.16, 2.5 } } do
		Dress.wings(r, {
			root = V(0.36, w[5], 0.34),
			span = w[1],
			chord = w[2],
			sweep = w[3],
			rise = w[4],
			color = navy,
			tip = CREAM,
			spar = rgb(120, 190, 250),
			face = 0.9,
			phase = i * 0.4,
		})
	end
	-- cap, flaps, goggles pushed up
	r.block(q.crown, q.top + V(0, -0.02, 0.04), V(1.92, 0.56, 1.56), leather, nil, FABRIC)
	r.block(q.crown, q.top + V(0, 0.32, 0.08), V(1.44, 0.3, 1.16), shade(leather, 0.1), nil, FABRIC)
	for side = -1, 1, 2 do
		r.block(
			q.crown,
			q.headAt + V(side * 0.95, 0.08, 0.2),
			V(0.2, 0.92, 0.66),
			shade(leather, -0.14),
			nil,
			FABRIC
		)
		local lens = C(q.top + V(side * 0.42, 0.06, -0.86)) * turn(pi / 2 - 0.15, 0, 0)
		r.disc(q.crown, lens, 0.24, 0.74, GOLD, nil, SHINE)
		r.disc(q.crown, lens, 0.32, 0.54, rgb(140, 232, 255), nil, NEON)
		-- a gilded swallow wing on each side of the cap
		for i = 0, 2 do
			r.block(
				q.crown,
				q.top + V(side * (1.06 + i * 0.16), 0.36 + i * 0.26, 0.3 + i * 0.1),
				V(0.14, 0.9 - i * 0.12, 0.34),
				if i == 1 then shade(GOLD, 0.35) else GOLD,
				nil,
				SHINE,
				turn(-0.5, 0, -side * 0.5)
			)
		end
	end
	r.block(BODY, V(0, 3.16, -0.24), V(1.34, 0.42, 1.2), rgb(232, 66, 62), nil, FABRIC)
	for side = -1, 1, 2 do -- the scarf streams behind her
		local a = r.joint(K.Sway, V(side * 0.3, 3.14, 0.4), BODY, { amp = 0.16, phase = side, rate = 1 })
		r.block(
			a,
			V(side * 0.42, 3.24, 1.02),
			V(0.46, 0.1, 1.3),
			rgb(232, 66, 62),
			nil,
			FABRIC,
			turn(-0.16, side * 0.2, 0)
		)
		local b = r.joint(K.Sway, V(side * 0.52, 3.34, 1.6), a, { amp = 0.24, phase = side + 1.2 })
		r.block(
			b,
			V(side * 0.64, 3.48, 2.14),
			V(0.5, 0.1, 1.2),
			CREAM,
			nil,
			FABRIC,
			turn(-0.22, side * 0.2, 0)
		)
	end
	for side = -1, 1, 2 do -- forked tail
		r.block(
			q.tail,
			q.tailAt + V(side * 0.52, 0.5, 2.5),
			V(0.42, 0.12, 2),
			navy,
			nil,
			nil,
			turn(-0.24, side * 0.34, 0)
		)
	end
end
return looks
