-- 3D sets for the mock-up thumbnails. Usage: lune run tools/preview/export .out/t.json ../thumbnails/scene <set>
-- Creatures, buildings and props are the game's own models; faces (big eyes, brows, mouths) are drawn on here.
-- Item names are render groups: "ground", "back", "hero"... render.mjs outlines and cuts them out by name.
return function(h, env, set)
	local g = env.genv
	local V, C, A, rgb = g.Vector3.new, g.CFrame.new, g.CFrame.Angles, g.Color3.fromRGB
	local function find(path)
		return h:find("ReplicatedStorage/Shared/" .. path, env)
	end
	local Ants, Kit = find("Models/Ants"), find("Models/Kit")
	local Buildings = find("Models/Buildings")
	local Props = find("Models/World/Props")
	local colony = find("Config/Palette").colony
	local RED, BLUE, GREEN, GOLD, PURPLE = colony[1], colony[2], colony[3], colony[4], colony[5]
	local rng = Kit.random("thumb" .. set)
	local out, groups = {}, {}
	local function group(name)
		if not groups[name] then
			groups[name] = Kit.model(name)
			table.insert(out, { name, groups[name] })
		end
		return groups[name]
	end
	local function flat(color, extra)
		local l = extra or {}
		l.color = color
		return l
	end
	local INK = rgb(24, 20, 26)

	-- One creature, posed by the game's own rigs. Its small dark eyes are swapped for big cartoon ones on the same head.
	-- o: `state` goes to Ants.pose as it is (moving, gait, attack, cheer...), t = its clock
	--    brow (radians, > 0 angry, < 0 worried), mouth "grin"|"grit"|"gasp"|"frown" (wide, drop, out: where), eye (size), gap (between them), aim (point it looks at)
	--    jaw (radians, wider open), part (studs, jaws moved apart to show the mouth), chin (studs, and down), feel (radians, antennae outwards)
	--    big (size of the head), turn (0..1, how far the head turns to `aim`), tilt (and leans), arms (a mantis' claws)
	local function ant(name, key, color, scale, root, o)
		o = o or {}
		local parent = group(name)
		local rig = Ants.build(key, color, scale, o.lod)
		local cf = {}
		local state = o.state
			or { moving = o.moving or 0, gait = o.gait or 0, attack = o.attack or 0, fly = false }
		state.moving, state.attack, state.fly = state.moving or 0, state.attack or 0, state.fly or false
		Ants.pose(rig, root, o.t or 0, state, cf)
		local eyes = {}
		for i, part in rig.parts do
			part.CFrame = cf[i]
			local c = part.Color
			if #eyes < 2 and i > 1 and c.R > 0.99 and c.G > 0.98 and c.B > 0.95 and c.B < 0.96 then
				table.insert(eyes, i - 1) -- the dark block comes just before its glint
			end
		end
		rig.model.Parent = parent
		if #eyes < 2 or o.plain then
			return rig
		end
		local head = eyes[1] - 1
		for i = eyes[1] - 1, 1, -1 do -- the biggest block of the head
			local a, b = rig.parts[i].Size, rig.parts[head].Size
			if rig.owner[i] == rig.owner[eyes[1]] and a.X * a.Y * a.Z > b.X * b.Y * b.Z then
				head = i
			end
		end
		-- a head `big` times its size, grown from the neck: everything below works in the head's rest space
		local big, neck = o.big or 1, rig.groups[rig.owner[head]].pivot
		local H = cf[head] * rig.rest[head]:Inverse() -- rest space of the head -> world
		local Hinv = H:Inverse()
		if o.turn then -- the head turns towards what it looks at
			local at = H * neck
			H = H:Lerp(g.CFrame.lookAt(at, o.aim) * A(0, 0, o.tilt or 0) * C(-neck), o.turn)
		end
		local B
		for i in rig.parts do
			B = B or (rig.owner[i] == 2 and cf[i] * rig.rest[i]:Inverse())
		end
		local function grown(c)
			return c.Rotation + neck + (c.Position - neck) * big
		end
		local function onHead(joint)
			while joint do
				if joint == rig.groups[rig.owner[head]] then
					return true
				end
				joint = if joint.parent > 2 then rig.groups[joint.parent] else nil
			end
			return false
		end
		for i, part in rig.parts do
			local joint = rig.joints[i]
			if not joint then
				continue
			end
			local pivot = C(joint.pivot)
			local at = Hinv * cf[i]
			if joint.kind == 6 and (o.jaw or o.part) then
				at = C(joint.side * (o.part or 0) * scale, -(o.chin or 0) * scale, 0)
					* pivot
					* A(0, -joint.side * (o.jaw or 0.1), 0)
					* C((o.tooth or 1) * (rig.rest[i].Position - joint.pivot))
					* rig.rest[i].Rotation
			elseif (joint.kind == 7 or joint.kind == 15) and o.feel then
				local base = C((if joint.kind == 15 then rig.groups[joint.parent] else joint).pivot)
				at = base * A(o.nod or 0, 0, -joint.side * o.feel) * base:Inverse() * at
			elseif joint.kind == 10 and o.arms and joint.side ~= 0 then
				-- claws: { raised, spread, unfolded }
				local upper = if joint.parent > 2 then rig.groups[joint.parent] else joint
				local move = C(upper.pivot)
					* A(o.arms[1], -joint.side * o.arms[2], 0)
					* C(upper.pivot):Inverse()
				if upper ~= joint then
					move *= pivot * A(o.arms[3], 0, 0) * pivot:Inverse()
				end
				part.CFrame = B * move * rig.rest[i]
			end
			if onHead(joint) then
				part.CFrame = H * grown(at)
				part.Size *= big * (if joint.kind == 6 then o.tooth or 1 else 1)
			end
		end
		local headAt, size = grown(rig.rest[head]).Position, rig.parts[head].Size
		local face = headAt.Z - size.Z / 2
		local function drawn(color) -- unlit and without an outline, like the pupils
			return flat(color, { material = g.Enum.Material.Neon, shadow = false })
		end
		local dark, pink, white = drawn(rgb(66, 12, 22)), drawn(rgb(238, 92, 104)), drawn(rgb(238, 236, 232))
		local e = rig.parts[eyes[1]].Size.X * (o.eye or 1.5) -- side of an eyeball
		for _, i in eyes do
			local at = grown(rig.rest[i]).Position
			local side = if at.X > 0 then 1 else -1
			local ball, glint = rig.parts[i], rig.parts[i + 1]
			local x = side * math.max(size.X / 2 - e * 0.36, e * 0.53) * (o.gap or 1)
			local mid = V(x, at.Y + e * (o.lift or 0.18), face + e * 0.2)
			ball.Color, ball.Material = rgb(255, 255, 255), g.Enum.Material.SmoothPlastic
			ball.Size = V(e, e * 1.16, e * 0.8)
			ball.CFrame = H * C(mid)
			local to = V(0, 0, -1)
			if o.aim then
				to = (H:Inverse() * o.aim - mid).Unit
			end
			local pupil = e * 0.56 * (o.pupil or 1)
			local room, up = (e - pupil) / 2 * 0.86, (e * 1.16 - pupil * 1.2) / 2 * 0.86
			local px = math.clamp(to.X / math.max(0.3, -to.Z), -1, 1) * room
				+ (o.cross or 0.12) * -side * room
			local py = math.clamp(to.Y / math.max(0.3, -to.Z), -1, 1) * up
			local front = mid + V(px, py, -e * 0.4)
			Kit.block(parent, H * C(front), V(pupil, pupil * 1.2, e * 0.08), drawn(INK))
			glint.Material = g.Enum.Material.Neon
			glint.Size = V(pupil * 0.42, pupil * 0.42, e * 0.06)
			glint.CFrame = H * C(front + V(pupil * 0.2, pupil * 0.28, -e * 0.05)) -- +X is the left of the picture
			if o.brow then
				Kit.block(
					parent,
					H
						* C(mid + V(-side * e * 0.04, e * (o.browUp or 0.68), -e * 0.26))
						* A(0, 0, side * o.brow),
					V(1.16, 0.27, 0.5) * e,
					flat(o.browColor or INK)
				)
			end
		end
		if o.crown then -- { size, back }
			local w = size.X * o.crown
			local at = H * C(headAt.X, headAt.Y + size.Y / 2, headAt.Z) * A(-0.06, 0, 0)
			local gold = flat(rgb(255, 196, 30))
			local deep = rgb(236, 150, 16)
			Kit.block(parent, at * C(0, w * 0.13, 0), V(w, w * 0.26, w * 0.8), gold)
			Kit.block(parent, at * C(0, w * 0.03, 0), V(w * 1.08, w * 0.1, w * 0.88), flat(deep))
			for i = -2, 2 do
				local tall = if i == 0 then 0.52 elseif math.abs(i) == 1 then 0.36 else 0.46
				local x = i * w * 0.215
				Kit.block(
					parent,
					at * C(x, w * (0.24 + tall / 2), -w * 0.32),
					V(w * 0.14, w * tall, w * 0.14),
					gold
				)
				Kit.block(
					parent,
					at * C(x, w * (0.26 + tall), -w * 0.32) * A(0, 0, math.pi / 4),
					V(0.15, 0.15, 0.15) * w,
					flat(if i % 2 == 0 then rgb(255, 60, 84) else rgb(70, 200, 255))
				)
			end
		end
		if o.mouth then
			local w = size.X * (o.wide or 0.46)
			local at = H * C(headAt.X, headAt.Y - size.Y * (o.drop or 0.27), face - (o.out or 0) * scale)
			local function bit(x, y, z, sx, sy, look)
				Kit.block(parent, at * C(x * w, y * w, -z * w), V(sx * w, sy * w, 0.12 * w), look)
			end
			if o.mouth == "grin" then
				bit(0, 0.02, 0, 1.2, 0.46, dark)
				bit(0, -0.28, 0, 0.84, 0.2, dark)
				bit(0, 0.14, 0.03, 1.04, 0.18, white)
				bit(0, -0.25, 0.03, 0.5, 0.18, pink)
				for side = -1, 1, 2 do
					bit(side * 0.67, 0.2, 0, 0.16, 0.26, dark)
				end
			elseif o.mouth == "gasp" then
				bit(0, 0, 0, 0.62, 0.8, dark)
				bit(0, 0, -0.01, 0.82, 0.54, dark)
				bit(0, -0.24, 0.03, 0.42, 0.2, pink)
			elseif o.mouth == "grit" then
				bit(0, 0, 0, 1.1, 0.56, dark)
				for i = -1.5, 1.5 do
					bit(i * 0.25, 0.12, 0.03, 0.21, 0.2, white)
					bit(i * 0.25, -0.12, 0.03, 0.21, 0.2, white)
				end
			elseif o.mouth == "frown" then
				for i = -2, 2 do
					bit(i * 0.18, -math.abs(i) ^ 1.6 * 0.09, 0, 0.2, 0.17, drawn(INK))
				end
			end
		end
		return rig
	end

	local function building(name, id, color, cf)
		local m = Buildings.build(id, color)
		m:PivotTo(cf)
		m.Parent = group(name)
		return m
	end
	local function lawn(color, r)
		Kit.cylinder(
			group("ground"),
			C(0, -0.5, 0),
			1,
			(r or 3000) * 2,
			flat(color or rgb(112, 190, 62), { material = g.Enum.Material.Grass })
		)
	end
	-- tufts of grass, skipping where keep(x, z) says no
	local function tufts(name, n, x0, x1, z0, z1, height, keep, count)
		for _ = 1, n do
			local x, z = rng:NextNumber(x0, x1), rng:NextNumber(z0, z1)
			if not keep or keep(x, z) then
				Props.grass(group(name), C(x, 0, z), rng, height * rng:NextNumber(0.6, 1.2), count or 6)
			end
		end
	end
	local function cloud(x, y, z, s)
		for _, b in
			{
				{ -1.1, 0, 0.75 },
				{ 0, 0.25, 1.15 },
				{ 1.05, 0.02, 0.85 },
				{ 1.9, -0.1, 0.5 },
				{ -1.9, -0.12, 0.45 },
			}
		do
			Kit.egg(
				group("sky"),
				C(x + b[1] * s, y + b[2] * s, z),
				V(1.9, 1.15, 1.2) * s * b[3],
				flat(rgb(255, 255, 255), { shadow = false, material = g.Enum.Material.Neon })
			)
		end
	end
	local function crumb(name, cf, s)
		Kit.block(group(name), cf, V(1.1, 0.9, 0.95) * s, flat(rgb(240, 196, 116)))
	end
	-- a patch of dry, trodden earth, low blocks of it
	local function dirt(name, x, z, r, color)
		Kit.cylinder(
			group(name),
			C(x, 0.03, z),
			0.1,
			r * 2,
			flat(color, { material = g.Enum.Material.Ground })
		)
	end

	if set == "start" then
		lawn(rgb(128, 170, 84))
		dirt("back", 0, 0, 9, rgb(150, 122, 84))
		building("back", "crumb_pile", RED, C(-5.4, 0, 9) * A(0, -0.35, 0))
		ant("hero", "worker", RED, 2, C(1.2, 0, -2) * A(0, 0.3, 0) * A(-0.02, 0, 0.03), {
			state = { crouch = 0.35 },
			brow = -0.42,
			mouth = "frown",
			eye = 1.62,
			big = 1.2,
			part = 0.26,
			chin = 0.2,
			jaw = -0.2,
			tooth = 0.75,
			turn = 0.6,
			tilt = 0.08,
			feel = 0.35,
			nod = -0.1,
			aim = V(2, 0.2, -14),
		})
		crumb("hero", C(0.9, 0.36, -8) * A(0.05, 0.6, 0), 0.8)
		tufts("grass", 70, -34, 34, 18, 44, 6)
		tufts("grass", 26, -16, 18, -4, 14, 1.7, function(x, z)
			return x ^ 2 + z ^ 2 > 110
		end, 4)
	elseif set == "empire" then
		lawn(rgb(98, 190, 54))
		dirt("ground", 0, 0, 34, rgb(222, 184, 112))
		building("royal", "royal_hive", GOLD, C(0, 0, 0) * A(0, 0.1, 0))
		building("back", "elder_root", GREEN, C(-24, 0, 6) * A(0, 0.1, 0))
		building("back", "sunstone_forge", RED, C(24, 0, 12) * A(0, -0.3, 0))
		building("back", "stormglass_spire", BLUE, C(-14, 0, 32))
		building("back", "dream_hollow", PURPLE, C(11, 0, 34))
		building("back", "moonwell", BLUE, C(-46, 0, 26) * A(0, 0.3, 0))
		for row = 0, 1 do
			for i = 0, 15 do
				ant(
					"army",
					if (i + row) % 3 == 1 then "worker_leaf" else "worker_crumb",
					RED,
					1.15,
					C(32 - i * 4.6 - row * 2, 0, -19.5 - row * 5 + math.sin(i * 0.5 + row) * 0.8)
						* A(0, 1.2, 0),
					{ moving = 1, gait = i * 0.27 + row * 0.4, eye = 1.5, aim = V(0, 6, -60) }
				)
			end
		end
		ant("hero", "worker", RED, 4.3, C(12, 0, -33) * A(0, 0.12, 0) * A(-0.02, 0, 0.06), {
			state = { cheer = 0.17 },
			t = 0.1,
			brow = -0.16,
			browUp = 0.86,
			mouth = "grin",
			eye = 1.62,
			big = 1.15,
			part = 0.3,
			chin = 0.2,
			jaw = -0.2,
			tooth = 0.75,
			turn = 0.75,
			tilt = -0.1,
			aim = V(4, 13, -80),
		})
		tufts("grass", 90, -90, 90, 56, 120, 9)
		cloud(-120, 95, 300, 30)
		cloud(110, 120, 320, 36)
	elseif set == "boss" then
		lawn(rgb(96, 150, 64))
		ant("boss", "boss_mantis", PURPLE, 6.4, C(-13, -0.4, 9) * A(0, -0.42, 0), {
			state = { attack = 0.25 },
			brow = 0.42,
			browUp = 0.56,
			eye = 1.3,
			pupil = 0.8,
			browColor = rgb(62, 36, 26),
			mouth = "grit",
			wide = 0.44,
			drop = 0.6,
			out = 0.05,
			big = 1.35,
			arms = { 0.75, 0.75, 1.0 },
			aim = V(7, 0, -30),
		})
		ant("hero", "worker", RED, 2.1, C(7.5, 0, -21) * A(0, 0.5, 0) * A(0.12, 0, 0), {
			state = { moving = 0.2, gait = 0.3, hurt = 0.14, hurtX = 0.3, hurtZ = 0.8 },
			brow = -0.4,
			browUp = 0.85,
			mouth = "gasp",
			eye = 1.7,
			pupil = 0.62,
			big = 1.2,
			part = 0.3,
			chin = 0.2,
			jaw = -0.2,
			tooth = 0.75,
			turn = 0.7,
			feel = 0.3,
			aim = V(2, 6, -44),
		})
		for row = 0, 8 do
			for i = 0, 9 do
				local x = 21 + i * 5.8 + (row % 2) * 2.9 - row * 0.2
				local z = -9 + row * 8
				ant(
					"army",
					if (i + row) % 5 == 0 then "major" else "soldier",
					RED,
					1.5,
					C(x, 0, z) * A(0, 0.8, 0),
					{
						state = { moving = 0.5, gait = rng:NextNumber(), alert = 1 },
						brow = 0.4,
						eye = 1.4,
						aim = V(-8, 14, -40),
						lod = if row > 3 then 3 else 1,
					}
				)
			end
		end
		tufts("grass", 90, -110, 110, 60, 130, 20)
		tufts("grass", 34, -46, 14, -14, 30, 3, function(x, z)
			return (x + 15) ^ 2 + (z - 6) ^ 2 > 230 and (x - 9) ^ 2 + (z + 15) ^ 2 > 90
		end, 5)
	elseif set == "versus" then
		lawn(rgb(104, 188, 58))
		dirt("ground", 6, -2, 16, rgb(196, 156, 96))
		-- the one: a Hercules Beetle, horn up in the middle of its sweep
		ant("hero", "hercules", RED, 4.2, C(16, 0, 2) * A(0, 0.85, 0), {
			state = { attack = 0.4 },
			brow = 0.45,
			big = 1.3,
			eye = 1.5,
			pupil = 0.8,
			gap = 1.18,
			turn = 1,
			drop = 0.34,
			mouth = "grit",
			aim = V(4, 9, -50),
		})
		-- the hundred: Guard Ants, a wedge that is widest at the back
		local n = 0
		for row = 0, 9 do
			for i = 0, 9 do
				n += 1
				local x = -9 - i * 5.2 - (row % 2) * 2.6 + rng:NextNumber(-0.6, 0.6) + row * 0.9
				local z = -12 + row * 6.4 + rng:NextNumber(-0.6, 0.6)
				ant("army", if n % 4 == 0 then "soldier" else "ant", BLUE, 1.7, C(x, 0, z) * A(0, -0.95, 0), {
					state = { moving = 1, gait = rng:NextNumber(), alert = 1 },
					brow = 0.4,
					eye = 1.5,
					aim = V(4, 6, -30),
					lod = if row > 4 then 3 else 1,
				})
			end
		end
		for i, p in
			{
				{ 1, 12, -8, 0.3, 0.6, 0.5 },
				{ -14, 11.2, -9, 0.3, -0.4, -0.7 },
				{ -25, 11.5, -8, 0.2, 0.5, 0.5 },
			}
		do
			ant("flung", "ant", BLUE, 1.9, C(p[1], p[2], p[3]) * A(p[4], p[5], p[6]), {
				state = { splay = 1, cheer = 0.17 },
				t = i,
				brow = -0.4,
				mouth = "gasp",
				eye = 1.8,
				pupil = 0.65,
				part = 0.28,
				chin = 0.18,
				tooth = 0.75,
				big = 1.2,
				aim = V(4, 6, -44),
			})
		end
		tufts("grass", 100, -110, 110, 70, 140, 14)
		cloud(-110, 70, 300, 24)
		cloud(120, 90, 320, 30)
	elseif set == "rarity" then
		lawn(rgb(98, 190, 54))
		local rarity = find("Config/Rarity").color
		local steps = {
			-- x, width, height, rarity, creature, scale, turn, colour
			{ 24, 9, 2, "Common", "ant", 2.3, 0.35, RED },
			{ 14, 10, 4.5, "Rare", "ladybird", 2.5, 0.25, RED },
			{ 3, 11, 7.5, "Epic", "wasp", 2.7, 0.2, RED },
			{ -9.5, 13, 11, "Mythic", "velvet", 2.6, 0.1, RED },
			{ -27, 22, 13, "Titan", "centipede", 5, 0.25, RED },
		}
		for i, s in steps do
			local x, w, y, key = s[1], s[2], s[3], s[5]
			Kit.block(group("steps"), C(x, y / 2, 4), V(w, y, 16), flat(rarity[s[4]]))
			Kit.block(
				group("steps"),
				C(x, y + 0.2, 4),
				V(w + 0.5, 0.7, 16.5),
				flat(Kit.shade(rarity[s[4]], 0.25))
			)
			ant(
				if key == "centipede" then "titan" else "cast",
				key,
				s[8],
				s[6],
				C(x, y + 0.55, 1) * A(0, s[7], 0),
				{
					state = if key == "centipede"
						then { attack = 0.28 }
						else { moving = 1, gait = i * 0.3, fly = key == "wasp" },
					brow = if i == 1 then -0.35 else 0.35,
					mouth = if i == 1 then "frown" elseif i == 5 then "grit" else nil,
					pupil = if i == 5 then 0.8 else 1,
					big = if i == 5 then 1.15 else 1.2,
					turn = 0.6,
					eye = 1.5,
					aim = V(4, 14, -60),
				}
			)
		end
		tufts("grass", 90, -90, 90, 34, 110, 9)
		cloud(-120, 95, 300, 30)
		cloud(110, 120, 320, 36)
	elseif set == "iconjoy" then
		ant("hero", "worker_crumb", RED, 1, C() * A(-0.1, 0.2, 0.05), {
			state = { cheer = 0.17 },
			t = 0.1,
			brow = -0.2,
			browUp = 0.8,
			mouth = "grin",
			eye = 1.7,
			big = 1.25,
			part = 0.3,
			chin = 0.2,
			jaw = -0.2,
			tooth = 0.75,
			turn = 0.8,
			tilt = 0.08,
			aim = V(0, 1.5, -12),
		})
	elseif set == "iconrage" then
		ant("hero", "boss_mantis", PURPLE, 1, C() * A(0, 0.3, 0), {
			state = { attack = 0.25 },
			brow = 0.42,
			browUp = 0.56,
			eye = 1.3,
			pupil = 0.8,
			browColor = rgb(62, 36, 26),
			mouth = "grit",
			wide = 0.44,
			drop = 0.6,
			out = 0.05,
			big = 1.4,
			arms = { 0.75, 0.75, 1.0 },
			aim = V(0, 3, -12),
		})
	elseif set == "treasure" then
		-- round 3: the prize. A queen egg from prestige opens, and a worker who can't believe it
		lawn(rgb(74, 96, 190))
		local Eggs = find("Models/Eggs")
		local egg = Eggs.build("silver")
		egg:ScaleTo(8.6)
		egg:PivotTo(C(-14, -4, 4) * A(0, 0.25, 0) * A(0, 0, 0.1))
		Eggs.pose(egg, 3.4, 0.3)
		for _, part in egg:GetChildren() do -- compose.mjs draws one clear crack instead
			if part.Name == "Glint" or part.Name == "Seam" then
				part.Parent = nil
			end
		end
		egg.Parent = group("egg")
		ant("hero", "worker", RED, 7, C(16.5, -5, -14) * A(0, -0.25, 0) * A(-0.04, 0, 0.04), {
			state = { cheer = 0.17 },
			t = 0.1,
			brow = -0.3,
			browUp = 0.95,
			mouth = "grin",
			eye = 1.75,
			pupil = 0.85,
			big = 1.3,
			part = 0.3,
			chin = 0.2,
			jaw = -0.2,
			tooth = 0.75,
			turn = 0.85,
			tilt = -0.1,
			aim = V(-12, 17, -50),
		})
	elseif set == "chase" then
		-- round 3: the danger. The Old Mantis right behind a worker who runs at the camera
		lawn(rgb(96, 150, 64))
		ant("boss", "boss_mantis", PURPLE, 9, C(-14, -9, 14) * A(0, -0.25, 0), {
			state = { attack = 0.25 },
			brow = 0.42,
			browUp = 0.56,
			eye = 1.35,
			pupil = 0.8,
			browColor = rgb(62, 36, 26),
			mouth = "grit",
			wide = 0.5,
			drop = 0.6,
			out = 0.05,
			big = 1.7,
			arms = { 0.75, 0.75, 1.0 },
			aim = V(10, 2, -36),
			turn = 0.6,
		})
		ant("hero", "worker", RED, 5.4, C(13, -1, -24) * A(0, 0.25, 0) * A(0.1, 0, 0.1), {
			state = { moving = 1, gait = 0.3 },
			brow = -0.42,
			browUp = 0.9,
			mouth = "gasp",
			eye = 1.75,
			pupil = 0.6,
			big = 1.3,
			part = 0.3,
			chin = 0.2,
			jaw = -0.2,
			tooth = 0.75,
			turn = 0.75,
			tilt = 0.1,
			feel = 0.4,
			aim = V(2, 9, -70),
		})
		tufts("grass", 90, -110, 110, 60, 130, 18)
	elseif set == "steal" then
		-- round 3: the mischief. The yard's own sandwich leaves on the backs of the colony
		lawn(rgb(98, 186, 56))
		for i = -12, 12 do
			for j = -3, 12 do
				Kit.block(
					group("ground"),
					C(i * 13, 0.05, j * 13),
					V(13, 0.3, 13),
					flat(
						if (i + j) % 2 == 0
							then rgb(255, 246, 230)
							elseif i % 2 == 0 then rgb(226, 54, 50)
							else rgb(240, 120, 110)
					)
				)
			end
		end
		local World, def = find("Models/World"), nil
		for _, d in find("Config/Territories").list do
			if d.kind == "Picnic" then
				def = d
			end
		end
		local site = World.site(def)
		site:PivotTo(C())
		local a = math.rad(135)
		local foot = V(math.sin(a) * 112, 0, -math.cos(a) * 112)
		local lift = C(-22, 6.5, 62) * A(0.03, 0.5, 0.06) * C(-foot)
		for _, part in site:GetDescendants() do
			if
				part:IsA("BasePart")
				and part.Size.X < 60
				and part.Size.Z < 60
				and part.Position.Y > 1.2
				and ((part.Position - foot) * V(1, 0, 1)).Magnitude < 24
			then
				part.CFrame = lift * part.CFrame
				part.Parent = group("prize")
			end
		end
		for row = 0, 2 do
			for i = 0, 6 do
				ant(
					"army",
					"worker",
					RED,
					2.7,
					C(8 - i * 8.5, 0, 40 + row * 13 - (row % 2) * 2) * A(0, 0.7, 0),
					{
						state = { moving = 1, gait = i * 0.27 + row * 0.4 },
						brow = 0.3,
						mouth = if row == 0 then "grit" else nil,
						eye = 1.6,
						big = 1.2,
						aim = V(14, 5, -60),
					}
				)
			end
		end
		ant("hero", "worker_crumb", RED, 6, C(16.5, -4, -16) * A(0, 0.1, 0) * A(-0.02, 0, 0.05), {
			state = { cheer = 0.17 },
			t = 0.1,
			brow = 0.3,
			browUp = 0.72,
			mouth = "grin",
			eye = 1.7,
			big = 1.3,
			part = 0.3,
			chin = 0.2,
			jaw = -0.2,
			tooth = 0.75,
			turn = 0.8,
			tilt = -0.08,
			aim = V(6, 12, -80),
		})
		cloud(-120, 95, 300, 30)
		cloud(110, 120, 320, 36)
	elseif set == "rich" then
		-- round 3: the progress. The same worker, crowned, on a hill of Amber and Sugar
		lawn(rgb(98, 190, 54))
		for i = 1, 520 do
			local r, turn = 34 * math.sqrt(rng:NextNumber()), rng:NextNumber(0, 6.28)
			local y = 10 * (1 - r / 34) ^ 0.8
			local size = rng:NextNumber(2, 3.4)
			local sugar = i % 3 == 0
			Kit.block(
				group("hill"),
				C(math.cos(turn) * r, y, math.sin(turn) * r * 0.7)
					* A(rng:NextNumber(0, 3), rng:NextNumber(0, 3), rng:NextNumber(0, 3)),
				V(size, size * (if sugar then 1 else 1.25), size),
				flat(
					if sugar
						then rgb(255, 255, 255)
						elseif i % 3 == 1 then rgb(255, 150, 20)
						else rgb(255, 190, 40),
					{ material = g.Enum.Material.SmoothPlastic }
				)
			)
		end
		Kit.egg(group("hill"), C(0, 0, 0), V(60, 15, 40), flat(rgb(240, 140, 20)))
		ant("hero", "worker", RED, 5.9, C(2, 4, -12) * A(0, -0.1, 0) * A(-0.03, 0, -0.04), {
			state = { cheer = 0.17 },
			t = 0.1,
			brow = -0.12,
			browUp = 0.72,
			mouth = "grin",
			eye = 1.7,
			big = 1.35,
			part = 0.3,
			chin = 0.2,
			jaw = -0.2,
			tooth = 0.75,
			turn = 0.8,
			tilt = 0.08,
			crown = 0.85,
			feel = 0.5,
			aim = V(4, 18, -80),
		})
		cloud(-120, 95, 300, 30)
		cloud(110, 120, 320, 36)
	end
	return out
end
