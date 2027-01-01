-- 3D sets for the mock-up thumbnails. Usage: lune run tools/preview/export .out/t.json ../thumbnails/scene <set>
-- Creatures, buildings and props are the game's own models; faces (big eyes, brows, mouths) are drawn on here.
-- Item names are render groups: "ground", "back", "hero"... render.mjs outlines and cuts them out by name.
return function(h, env, set)
	local g = env.genv
	local V, C, A, rgb = g.Vector3.new, g.CFrame.new, g.CFrame.Angles, g.Color3.fromRGB
	local function find(path)
		return h:find("ReplicatedStorage/Shared/" .. path, env)
	end
	-- round 9: "startreal" is the set "start" without the drawn faces, see `real` below
	local natural = #set > 4 and string.sub(set, -4) == "real"
	if set == "startreal" or set == "empirereal" or set == "cityreal" then
		set = string.sub(set, 1, -5)
	end
	local Ants, Kit = find("Models/Ants"), find("Models/Kit")
	local Buildings, Queens = find("Models/Buildings"), find("Models/Queens")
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

	local function drawCrown(parent, at, w, dull)
		local function look(color)
			return flat(if dull then color:Lerp(rgb(120, 112, 96), dull) else color)
		end
		local gold, deep = look(rgb(255, 196, 30)), look(rgb(236, 150, 16))
		Kit.block(parent, at * C(0, w * 0.13, 0), V(w, w * 0.26, w * 0.8), gold)
		Kit.block(parent, at * C(0, w * 0.03, 0), V(w * 1.08, w * 0.1, w * 0.88), deep)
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
				look(if i % 2 == 0 then rgb(255, 60, 84) else rgb(70, 200, 255))
			)
		end
	end

	-- One creature, posed by the game's own rigs. Its small dark eyes are swapped for big cartoon ones on the same head.
	-- o: `state` goes to Ants.pose as it is (moving, gait, attack, cheer...), t = its clock
	--    brow (radians, > 0 angry, < 0 worried), mouth "grin"|"grit"|"gasp"|"frown" (wide, drop, out: where), eye (size), gap (between them), aim (point it looks at)
	--    jaw (radians, wider open), part (studs, jaws moved apart to show the mouth), chin (studs, and down), feel (radians, antennae outwards)
	--    queen (0..1: one of Models/Queens, so far into putting on her crown), gild (0..1, how golden), dull (0..1, how grey), team (0..1, how much of the colony colour)
	--    glare (eyes that glow in this colour)
	--    real (the game's own face and proportions: of all this only the turned head and the antennae)
	--    big (size of the head), turn (0..1, how far the head turns to `aim`), tilt (and leans), arms (a mantis' claws)
	local function ant(name, key, color, scale, root, o)
		o = o or {}
		if natural then
			o = {
				real = true,
				state = o.state,
				t = o.t,
				queen = o.queen,
				lod = o.lod,
				moving = o.moving,
				gait = o.gait,
				attack = o.attack,
				turn = o.turn,
				tilt = o.tilt,
				aim = o.aim,
				feel = o.feel,
				nod = o.nod,
			}
		end
		local parent = group(name)
		local queen = o.queen and Queens.build(key, scale)
		local rig = if queen then queen.body else Ants.build(key, color, scale, o.lod)
		local cf = {}
		local state = o.state
			or { moving = o.moving or 0, gait = o.gait or 0, attack = o.attack or 0, fly = false }
		state.moving, state.attack, state.fly = state.moving or 0, state.attack or 0, state.fly or false
		if queen then
			Queens.pose(queen, root, 1, cf, queen.crowned, o.queen)
		else
			Ants.pose(rig, root, o.t or 0, state, cf)
		end
		local eyes = {}
		for i, part in rig.parts do
			part.CFrame = cf[i]
			local c = part.Color
			local iris = queen and part.Material == g.Enum.Material.Neon and rig.owner[i] == rig.owner[i + 1]
			if #eyes < 2 and iris and math.abs(rig.rest[i].Position.X) > 0.1 then
				table.insert(eyes, i) -- the glowing eyes of a queen, with the lid after each
			elseif #eyes < 2 and i > 1 and c.R > 0.99 and c.G > 0.98 and c.B > 0.95 and c.B < 0.96 then
				table.insert(eyes, i - 1) -- the dark block comes just before its glint
			end
		end
		for _, part in rig.parts do
			if part.Color.R > 0.95 and part.Color.B > 0.9 then
				continue
			end
			if o.team then
				part.Color = part.Color:Lerp(color, o.team)
			elseif o.gild and part.Material ~= g.Enum.Material.Neon then
				local light = part.Color.R * 0.5 + part.Color.G * 0.4 + part.Color.B * 0.1
				local gold = rgb(150, 74, 4):Lerp(rgb(255, 214, 60), math.clamp(light * 1.7, 0, 1))
				part.Color = part.Color:Lerp(gold, o.gild)
				part.Material = g.Enum.Material.SmoothPlastic
			elseif o.dull then
				local grey = part.Color.R * 0.35 + part.Color.G * 0.45 + part.Color.B * 0.2
				part.Color = part.Color:Lerp(g.Color3.new(grey, grey, grey * 1.06), o.dull)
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
		local H0, Hinv = H, H:Inverse()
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
			local tail: any = joint -- `tail`: how much larger the abdomen is, grown from the waist
			while o.tail and tail and tail.kind ~= 8 do
				tail = if tail.parent > 2 then rig.groups[tail.parent] else nil
			end
			if o.tail and tail then
				local waist = tail.pivot
				part.CFrame = H0
					* C(waist)
					* A(o.lifted or 0, 0, 0)
					* (at.Rotation + (at.Position - waist) * o.tail)
				part.Size *= o.tail
			end
			if onHead(joint) then
				part.CFrame = H * grown(at)
				part.Size *= big * (if joint.kind == 6 then o.tooth or 1 else 1)
			end
		end
		if o.real then
			for _, i in eyes do -- unlit, or the sun turns them grey
				local c = rig.parts[i].Color
				if c.R + c.G + c.B < 0.6 then
					rig.parts[i].Material = g.Enum.Material.Neon
				end
			end
			return rig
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
			if o.glare then
				ball.Color, ball.Material = o.glare, g.Enum.Material.Neon
			end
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
			if o.queen then
				glint.Color = rgb(255, 255, 255)
			end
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
		if o.crown then -- its width in heads
			drawCrown(
				parent,
				H * C(headAt.X, headAt.Y + size.Y / 2, headAt.Z) * A(-0.06, 0, 0),
				size.X * o.crown
			)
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
			elseif o.mouth == "roar" then
				bit(0, 0, 0, 0.96, 0.8, dark)
				bit(0, -0.27, 0.03, 0.4, 0.14, pink)
				for side = -1, 1, 2 do
					bit(side * 0.35, -0.28, 0.03, 0.18, 0.24, white)
				end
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
	local function lawn(color, r, y)
		Kit.cylinder(
			group("ground"),
			C(0, (y or 0) - 0.5, 0),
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

	-- the sandwich of the Picnic, its foot at `at`
	local function sandwich(parent, at)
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
		local lift = at * C(-foot)
		for _, part in site:GetDescendants() do
			if
				part:IsA("BasePart")
				and part.Size.X < 60
				and part.Size.Z < 60
				and part.Position.Y > 1.2
				and ((part.Position - foot) * V(1, 0, 1)).Magnitude < 24
			then
				part.CFrame = lift * part.CFrame
				part.Parent = parent
			end
		end
	end
	-- a heap of Amber and Sugar
	local function heap(name, x, z, r, height, n, least)
		for i = 1, n do
			local far, turn = r * math.sqrt(rng:NextNumber()), rng:NextNumber(0, 6.28)
			local size = rng:NextNumber(least or 2, (least or 2) * 1.7)
			Kit.block(
				group(name),
				C(x + math.cos(turn) * far, height * (1 - far / r) ^ 0.8, z + math.sin(turn) * far * 0.7)
					* A(rng:NextNumber(0, 3), rng:NextNumber(0, 3), rng:NextNumber(0, 3)),
				V(size, size * 1.15, size),
				flat(
					if i % 4 == 0
						then rgb(255, 255, 255)
						elseif i % 2 == 1 then rgb(255, 150, 20)
						else rgb(255, 196, 40),
					{ material = g.Enum.Material.SmoothPlastic }
				)
			)
		end
		Kit.egg(group(name), C(x, 0, z), V(r * 1.8, height * 1.6, r * 1.25), flat(rgb(240, 140, 20)))
	end
	local SAD =
		{ brow = -0.45, browUp = 0.86, mouth = "frown", eye = 1.7, big = 1.3, part = 0.26, chin = 0.2 }
	local GLAD = { brow = -0.14, browUp = 0.74, mouth = "grin", eye = 1.7, big = 1.3, part = 0.3, chin = 0.2 }
	local function mood(base, extra)
		local o = { jaw = -0.2, tooth = 0.75, turn = 0.8 }
		for _, from in { base, extra } do
			for k, v in from do
				o[k] = v
			end
		end
		return o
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
		sandwich(group("prize"), C(-22, 6.5, 62) * A(0.03, 0.5, 0.06))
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
	elseif set == "future" then
		-- round 4: poor to rich, one. A grey nobody looks up at the golden ruler it can become
		lawn(rgb(20, 120, 84))
		heap("hill", -17, 12, 40, 12, 620, 2.4)
		ant(
			"giant",
			"worker",
			RED,
			10.7,
			C(-15, -7.2, 6) * A(0, 0.2, 0) * A(0.1, 0, -0.03),
			mood(GLAD, {
				state = { cheer = 0.17 },
				t = 0.1,
				gild = 0.8,
				crown = 0.85,
				feel = 0.5,
				aim = V(12, 2, -60),
			})
		)
		dirt("ground", 24, -20, 13, rgb(110, 112, 118))
		ant(
			"hero",
			"worker",
			RED,
			3.6,
			C(20.5, 0, -22) * A(0, 0.1, 0),
			mood(SAD, {
				state = { crouch = 0.3 },
				dull = 0.75,
				tilt = -0.1,
				feel = 0.35,
				aim = V(-50, 45, -50),
			})
		)
	elseif set == "grow" then
		-- round 4: poor to rich, two. One colony, three times: a crumb, a mound, a palace
		lawn(rgb(98, 190, 54))
		dirt("ground", 27, -14, 15, rgb(120, 112, 108))
		for _, b in { { "royal", "royal_hive", -33, 30, 1.5 } } do
			local m = Buildings.build(b[2], GOLD)
			m:ScaleTo(b[5])
			m:PivotTo(C(b[3], 0, b[4]) * A(0, 0.1, 0))
			m.Parent = group(b[1])
		end
		ant(
			"hero",
			"worker",
			RED,
			3.1,
			C(23, 0, -20) * A(0, 0.1, 0),
			mood(SAD, {
				state = { crouch = 0.3 },
				dull = 0.6,
				feel = 0.1,
				nod = 0.6,
				aim = V(20, 0, -60),
			})
		)
		ant(
			"hero",
			"worker_crumb",
			RED,
			4.1,
			C(11, 0, -12) * A(0, 0.1, 0),
			mood(GLAD, {
				state = { moving = 1, gait = 0.3 },
				aim = V(4, 12, -80),
			})
		)
		ant(
			"hero",
			"worker",
			RED,
			7.6,
			C(-10, -1.5, -10) * A(0, 0.05, 0),
			mood(GLAD, {
				state = { cheer = 0.17 },
				t = 0.1,
				crown = 0.85,
				feel = 0.5,
				aim = V(4, 14, -80),
			})
		)
		crumb("hero", C(20.6, 0.9, -32) * A(0.05, 0.6, 0), 1.9)
	elseif set == "storm" then
		-- round 4: the power. A crowned queen calls her lightning down on an army
		lawn(rgb(92, 66, 190), nil, -4.5)
		ant("queen", "tempest", RED, 5.8, C(16, -4.7, -6) * A(0, -0.3, 0), {
			queen = 0.6,
			brow = 0.36,
			browUp = 0.7,
			eye = 1.5,
			mouth = "grin",
			big = 1.35,
			turn = 0.8,
			aim = V(-6, 12, -70),
		})
		for i, p in
			{
				{ -4.5, 5.5, -18, 0.3, 0.6, 0.5 },
				{ -28, 6, -16, 0.3, -0.4, -0.5 },
			}
		do
			ant(
				"flung",
				"ant",
				RED,
				3,
				C(p[1], p[2], p[3]) * A(p[4], p[5], p[6]),
				mood(SAD, {
					state = { splay = 1, cheer = 0.17 },
					t = i,
					mouth = "gasp",
					pupil = 0.65,
					aim = V(4, 6, -60),
				})
			)
		end
		for i = 1, 26 do
			ant(
				"army",
				"soldier",
				RED,
				2,
				C(-2 - (i % 9) * 5, -4.5, 14 + (i // 9) * 9) * A(0, -0.8, 0),
				{ state = { moving = 1, gait = i * 0.3 }, brow = -0.4, eye = 1.5, aim = V(10, 20, -30) }
			)
		end
	elseif set == "rivals" then
		-- round 4: the grudge. Two neighbours, nose to nose
		lawn(rgb(98, 190, 54))
		for side = -1, 1, 2 do
			local color = if side > 0 then RED else BLUE
			ant(
				if side > 0 then "hero" else "rival",
				"soldier",
				color,
				7,
				C(if side > 0 then 19 else -21.5, -1.5, -8) * A(0, side * 0.75, 0),
				{
					state = { alert = 1 },
					team = if side > 0 then 0.55 else 0.8,
					brow = if side > 0 then 0.48 else -0.42,
					browUp = if side > 0 then 0.62 else 0.9,
					pupil = if side > 0 then 1 else 0.6,
					eye = 1.6,
					mouth = if side > 0 then "grit" else "gasp",
					big = if side > 0 then 1.4 else 1.2,
					part = if side > 0 then 0.24 else 0.42,
					feel = if side > 0 then -0.05 else -0.3,
					turn = 0.6,
					aim = V(side * 6, 12, -50),
				}
			)
			for i = 0, 17 do
				ant(
					"army",
					"soldier",
					color,
					2,
					C(side * (6 + (i % 6) * 7), 0, 26 + (i // 6) * 9) * A(0, side * 0.9, 0),
					{
						state = { moving = 1, gait = i * 0.3, alert = 1 },
						team = 0.5,
						brow = 0.4,
						eye = 1.5,
						aim = V(0, 6, -40),
					}
				)
			end
		end
	elseif set == "fall" then
		-- round 5: rich to poor. The crown at the top of golden stairs, and the same ant below, with nothing
		for i = 0, 4 do
			local y = -0.5 - i * 2.2
			Kit.block(
				group("gold"),
				C(25 - i * 2.5, y - 10, 0 - i * 3.4),
				V(36, 20, 14),
				flat(
					if i % 2 == 0 then rgb(240, 150, 10) else rgb(255, 184, 30),
					{ material = g.Enum.Material.SmoothPlastic }
				)
			)
		end
		for i = 1, 46 do
			local size = rng:NextNumber(1.6, 3)
			Kit.block(
				group("gold"),
				C(rng:NextNumber(11, 42), rng:NextNumber(-0.6, 1), rng:NextNumber(-5, 6))
					* A(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0),
				V(size, size * 1.15, size),
				flat(
					if i % 3 == 0 then rgb(255, 255, 255) else rgb(255, 150, 20),
					{ material = g.Enum.Material.SmoothPlastic }
				)
			)
		end
		ant(
			"hero",
			"worker",
			RED,
			6.4,
			C(19, -2.6, -6) * A(0, -0.1, 0),
			mood(GLAD, {
				state = { cheer = 0.17 },
				t = 0.1,
				crown = 0.85,
				feel = 0.5,
				aim = V(6, 18, -80),
			})
		)
		for i = 0, 5 do
			for j = 0, 3 do
				Kit.block(
					group("stone"),
					C(-5 - i * 8 + (j % 2) * 2, -3 - rng:NextNumber(0, 1), -30 + j * 9)
						* A(0, rng:NextNumber(-0.1, 0.1), rng:NextNumber(-0.06, 0.06)),
					V(7.4, 4, 8.4),
					flat(
						Kit.shade(rgb(104, 110, 124), rng:NextNumber(-0.2, 0.1)),
						{ material = g.Enum.Material.Slate }
					)
				)
			end
		end
		ant(
			"poor",
			"worker",
			RED,
			5.4,
			C(-20, -1.2, -14) * A(0, 0.2, 0),
			mood(SAD, {
				state = { crouch = 0.35 },
				dull = 0.55,
				feel = 0.1,
				nod = 0.5,
				aim = V(-8, 2, -70),
			})
		)
		drawCrown(group("poor"), C(-7.4, 1.6, -26) * A(0.3, 0.5, 1.2), 5, 0.25)
	elseif set == "noob" then
		-- round 5: noob, pro, hacker. A worker, a banner major with a crown, and a venom adept with glowing eyes
		ant(
			"noob",
			"worker",
			RED,
			5.4,
			C(24, 0, -10) * A(0, -0.3, 0),
			mood(GLAD, {
				state = {},
				brow = -0.4,
				browUp = 0.95,
				pupil = 0.7,
				cross = 1.1,
				tilt = 0.16,
				feel = 0.2,
				aim = V(6, 13, -70),
			})
		)
		ant("pro", "major", RED, 5, C(0, 0, -10), {
			state = { alert = 1 },
			brow = 0.32,
			browUp = 0.7,
			mouth = "grin",
			eye = 1.6,
			big = 1.3,
			part = 0.3,
			turn = 0.8,
			aim = V(0, 14, -60),
		})
		for i, color in { rgb(20, 110, 220), rgb(232, 120, 0), rgb(6, 22, 10) } do
			Kit.block(
				group("base"),
				C(50 - i * 25, -10.2, -8),
				V(23, 20, 26),
				flat(color, { material = g.Enum.Material.SmoothPlastic })
			)
			Kit.block(
				group("base"),
				C(50 - i * 25, -0.6, -8),
				V(24, 1.2, 27),
				flat(Kit.shade(color, 0.3), { material = g.Enum.Material.SmoothPlastic })
			)
		end
		ant("hacker", "venom_adept", GREEN, 6.3, C(-23.6, 0, -10) * A(0, 0.3, 0), {
			state = { alert = 1 },
			brow = 0.5,
			browUp = 0.62,
			glare = rgb(60, 255, 70),
			mouth = "grit",
			eye = 1.6,
			big = 1.35,
			part = 0.3,
			turn = 0.8,
			aim = V(-6, 11, -70),
		})
	elseif set == "pov" then
		-- round 5: through the player's own eyes. The Picnic's sandwich in your hands, and its guards have seen it
		lawn(rgb(98, 186, 56))
		for i = -14, 14 do
			for j = -6, 12 do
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
		local food = Kit.model("food")
		sandwich(food, C())
		food:ScaleTo(0.105)
		food:PivotTo(C(1, 7, -58) * A(-0.15, 0.4, 0))
		food.Parent = group("food")
		for side = -1, 1, 2 do
			local at = C(1 + side * 4.6, 7.6, -58) * A(-0.5, -side * 0.75, 0)
			Kit.block(group("hands"), at * C(0, 0, 0), V(2.6, 2.6, 3.4), flat(rgb(255, 206, 60)))
			Kit.block(group("hands"), at * C(0, 0, -6), V(2.9, 2.9, 9), flat(rgb(30, 110, 235)))
		end
		ant("boss", "bullet", RED, 9.5, C(-9, 3, -4), {
			state = { alert = 1 },
			brow = 0.48,
			browUp = 0.62,
			mouth = "grit",
			eye = 1.65,
			big = 1.35,
			part = 0.3,
			turn = 0.8,
			aim = V(0, 10, -60),
		})
		for i = 0, 15 do
			ant("army", "bullet", RED, 3.6, C(-42 + (i % 8) * 12, 0, 22 + (i // 8) * 14), {
				state = { alert = 1, moving = 1, gait = i * 0.3 },
				brow = 0.45,
				eye = 1.6,
				big = 1.2,
				aim = V(0, 12, -60),
			})
		end
		-- the rest of the picnic behind them, and trees around the lawn
		local function box(at: CFrame, size: Vector3, color: Color3)
			Kit.block(group("back"), at, size, flat(color))
		end
		local WICKER, DARK = rgb(214, 142, 62), rgb(160, 92, 34)
		local basket = C(72, 0, 84) * A(0, 0.3, 0)
		box(basket * C(0, 15, 0), V(58, 30, 38), WICKER)
		for i = 0, 2 do
			for j = 0, 5 do
				box(basket * C(-24 + j * 9.6 + (i % 2) * 2, 6 + i * 9, -19.4), V(6, 5, 1.6), DARK)
			end
		end
		box(basket * C(0, 31, 0), V(63, 5, 43), DARK)
		for side = -1, 1, 2 do
			box(basket * C(side * 26, 45, 0), V(5, 26, 6), DARK)
		end
		box(basket * C(0, 59, 0), V(57, 5, 6), DARK)
		box(basket * C(-9, 36, 4) * A(0, 0, 0.25), V(9, 26, 9), rgb(255, 196, 84)) -- bread
		for i, at in { V(3, 36, -8), V(12, 36, -8), V(20, 36, -7), V(8, 43, -7), V(16, 43, -6) } do -- grapes
			box(basket * C(at) * A(0, i, 0), V(8, 8, 8), Kit.shade(rgb(150, 70, 210), i % 3 * 0.12))
		end
		-- an apple with a bite taken out
		local apple = C(27, 0, 74) * A(0, 0.5, 0)
		box(apple * C(0, 9, 0), V(18, 17, 18), rgb(226, 40, 44))
		box(apple * C(0, 19.5, 0), V(2.4, 7, 2.4), rgb(104, 62, 30))
		box(apple * C(4, 21, 0) * A(0, 0, 0.4), V(8, 1.8, 5), rgb(90, 200, 60))
		-- a carton of juice with a straw
		local juice = C(-92, 0, 72) * A(0, -0.35, 0)
		box(juice * C(0, 24, 0), V(30, 48, 22), rgb(255, 150, 20))
		box(juice * C(0, 24, -11.4), V(21, 24, 1.4), rgb(255, 246, 226))
		box(juice * C(0, 24, -12.4), V(12, 12, 1.4), rgb(255, 176, 30))
		box(juice * C(0, 50, 0), V(31, 5, 23), rgb(255, 246, 226))
		box(juice * C(7, 62, 0), V(3, 22, 3), rgb(240, 50, 60))
		box(juice * C(1.5, 72, 0), V(14, 3, 3), rgb(240, 50, 60))
		for i, x in { 200, 158, 104, 48, -36, -96, -140, -192 } do
			local tree = C(x, 0, 215 + i % 3 * 22) * A(0, i * 0.7, 0)
			local tall = 1 + i * 5 % 4 * 0.12
			local leaf = if i % 2 == 0 then rgb(74, 186, 62) else rgb(46, 156, 70)
			box(tree * C(0, 20, 0), V(10, 40, 10), rgb(126, 78, 42))
			box(tree * C(0, 46 * tall, 0), V(46, 28, 46), leaf)
			box(tree * C(0, 68 * tall, 0), V(32, 20, 32), Kit.shade(leaf, 0.18))
		end
	elseif set == "legion" then
		-- round 6: rows of soldiers to the horizon, and the one who leads them
		lawn(rgb(112, 190, 62))
		for row = 0, 19 do
			for i = -9 - row, 7 + row do
				local x, z = i * 7 + (row % 2) * 3.5, 6 + row * 10
				ant("army", "soldier", RED, 2.3, C(x, 0, z) * A(0, 0.1, 0), {
					state = { moving = 1, gait = (row % 2) * 0.5 + 0.2, alert = 1 },
					brow = 0.4,
					eye = 1.6,
					big = 1.25,
					aim = V(4, 9, -90),
					lod = if row > 3 then 3 else 1,
				})
			end
		end
		ant("hero", "soldier", RED, 6.6, C(-15, -1.5, -20) * A(0, 0.12, 0), {
			state = { alert = 1 },
			brow = 0.36,
			browUp = 0.7,
			mouth = "grin",
			eye = 1.65,
			big = 1.35,
			part = 0.35,
			chin = 0.2,
			turn = 0.85,
			tilt = -0.08,
			aim = V(8, 12, -80),
		})
	elseif set == "tiny" then
		-- round 6: one ant and one crumb in a very large, dark field
		lawn(rgb(52, 84, 66))
		ant(
			"hero",
			"worker",
			RED,
			2.1,
			C(0, 0, 0) * A(0, 0.2, 0),
			mood(SAD, { state = { crouch = 0.3 }, big = 1.45, feel = 0.35, aim = V(-8, 5, -40) })
		)
		crumb("hero", C(3.4, 0.7, -4) * A(0.05, 0.6, 0), 1.6)
	elseif set == "towers" then
		-- round 6: the same ant in front of everything it built
		lawn(rgb(112, 190, 62))
		for _, b in
			{
				{ "royal", "royal_hive", GOLD, -21, 26, 1.9, 0.1 },
				{ "back", "elder_root", GREEN, 12, 50, 1.5, 0.1 },
				{ "back", "stormglass_spire", BLUE, -58, 50, 1.6, 0 },
				{ "back", "dream_hollow", PURPLE, -44, 8, 1.1, -0.2 },
			}
		do
			local m = Buildings.build(b[2], b[3])
			m:ScaleTo(b[6])
			m:PivotTo(C(b[4], 0, b[5]) * A(0, b[7], 0))
			m.Parent = group(b[1])
		end
		for row = 0, 1 do
			for i = 0, 18 do
				ant(
					"army",
					if (i + row) % 3 == 1 then "worker_leaf" else "worker_crumb",
					RED,
					1.7,
					C(28 - i * 6 - row * 3, 0, -6 - row * 8) * A(0, 1.2, 0),
					{ moving = 1, gait = i * 0.27 + row * 0.4, eye = 1.6, big = 1.2, aim = V(0, 6, -60) }
				)
			end
		end
		ant(
			"hero",
			"worker",
			RED,
			4.9,
			C(9.5, -2, -32) * A(0, -0.05, 0),
			mood(GLAD, { state = { cheer = 0.17 }, t = 0.1, crown = 0.85, feel = 0.45, aim = V(2, 14, -80) })
		)
	elseif set == "ladder" then
		-- round 6: a guard, a wasp, the Giant Centipede, over the prices of the barracks they come from
		ant(
			"one",
			"soldier",
			RED,
			4.6,
			C(29, -3, -10) * A(0, -0.1, 0),
			mood(GLAD, { state = {}, brow = -0.35, browUp = 0.9, eye = 1.7, aim = V(10, 12, -70) })
		)
		ant("two", "wasp", RED, 5.2, C(6.3, -1, -10) * A(0, 0.1, 0), {
			state = { moving = 0, fly = true },
			brow = 0.35,
			mouth = "grin",
			eye = 1.6,
			big = 1.35,
			turn = 0.7,
			aim = V(4, 13, -70),
		})
		ant("three", "centipede", RED, 7, C(-22, -8.5, 6) * A(0, 0.2, 0), {
			state = { attack = 0.28 },
			brow = 0.4,
			mouth = "grit",
			eye = 1.55,
			pupil = 0.8,
			big = 1.3,
			turn = 0.6,
			aim = V(4, 14, -70),
		})
	elseif set == "first" then
		-- round 6: Primordia, the only Titan among the queens
		ant("hero", "primordia", RED, 6, C(-13, -6, 0) * A(0, -0.12, 0), {
			queen = 0.8,
			brow = 0.3,
			browUp = 0.72,
			eye = 1.5,
			mouth = "grin",
			big = 1.3,
			turn = 0.85,
			aim = V(8, 16, -80),
		})
	elseif set == "iconbroke" or set == "iconking" then
		-- one face, made twice: the two halves meet in the picture
		local king = set == "iconking"
		ant(
			"hero",
			"worker",
			RED,
			1,
			C(),
			mood(if king then GLAD else SAD, {
				state = {},
				gild = if king then 0.75 else nil,
				dull = if king then nil else 0.75,
				crown = if king then 0.95 else nil,
				brow = if king then -0.1 else -0.42,
				big = 1.3,
				turn = 1,
				feel = 0.35,
				cross = 0,
				aim = V(0, 2.2, -14),
			})
		)
	elseif set == "iconscream" then
		ant(
			"hero",
			"worker",
			RED,
			1,
			C() * A(0, 0.12, 0),
			mood(SAD, {
				state = {},
				brow = -0.45,
				browUp = 0.95,
				mouth = "gasp",
				wide = 0.58,
				drop = 0.27,
				eye = 1.85,
				pupil = 0.5,
				part = 0.42,
				feel = 0.3,
				tilt = 0.12,
				aim = V(0, 2.2, -14),
			})
		)
	elseif set == "iconqueen" then
		local rig = ant("hero", "tempest", RED, 1, C() * A(0, 0.1, 0), {
			queen = 0.8,
			brow = 0.36,
			browUp = 0.7,
			eye = 1.55,
			mouth = "grin",
			big = 1.35,
			turn = 0.9,
			aim = V(0, 3.6, -14),
		})
		for _, part in rig.parts do -- no spark across her face
			if
				part.Color.R < 0.75
				and part.Color.B > 0.9
				and math.abs(part.Position.X) < 1.3
				and part.Position.Z < -0.8
				and part.Material == g.Enum.Material.Neon
			then
				part.Parent = nil
			end
		end
	elseif set == "iconvenom" then
		ant("hero", "venom_adept", GREEN, 1, C() * A(0, -0.1, 0), {
			state = {},
			brow = 0.5,
			browUp = 0.62,
			glare = rgb(60, 255, 70),
			mouth = "grit",
			eye = 1.7,
			big = 1.35,
			part = 0.3,
			turn = 0.9,
			aim = V(0, 2, -14),
		})
	elseif set == "facepoor" or set == "facerich" then
		-- icons, round 1: the split face again, further apart. icons.mjs puts the halves together
		local rich = set == "facerich"
		ant(
			"hero",
			"worker",
			RED,
			1,
			C(),
			mood(if rich then GLAD else SAD, {
				state = {},
				gild = if rich then 0.85 else nil,
				dull = if rich then nil else 0.55,
				crown = if rich then 1.02 else nil,
				brow = if rich then -0.22 else -0.55,
				browUp = if rich then 0.86 else 0.8,
				wide = if rich then 0.62 else 0.5,
				eye = 1.8,
				pupil = if rich then 1.02 else 1.12,
				big = 1.35,
				turn = 1,
				feel = if rich then 0.3 else 0.62,
				cross = if rich then 0 else 0.3,
				aim = if rich then V(0, 2.6, -14) else V(0, 2.6, -14),
			})
		)
	elseif set == "lunch" then
		-- icons, round 1: one worker, one stolen sandwich many times its size
		ant(
			"hero",
			"worker",
			RED,
			1,
			C() * A(0, 0.12, 0),
			mood(GLAD, {
				state = { cheer = 0.17 },
				t = 0.1,
				brow = -0.3,
				browUp = 0.76,
				eye = 1.8,
				wide = 0.6,
				pupil = 0.95,
				big = 1.35,
				turn = 0.95,
				feel = 0.9,
				aim = V(0, 3.4, -14),
			})
		)
		local food = Kit.model("lunch")
		sandwich(food, C())
		local layers = {}
		for _, part in food:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(layers, part)
			end
		end
		table.sort(layers, function(p, q)
			return p.Position.Y < q.Position.Y
		end)
		for i, part in layers do -- the upper half only, fewer and thicker layers; the slices of tomato cut square
			if i <= 10 then
				part.Parent = nil
			elseif part.Shape == g.Enum.PartType.Cylinder then
				part.Shape = g.Enum.PartType.Block
			end
		end
		food:ScaleTo(0.083)
		food:PivotTo(C(0, 1.78, 0.2) * A(-0.02, 0.35, 0.05))
		food.Parent = group("food")
	elseif set == "burst" then
		-- icons, round 1: a guard far too big for the mound breaks out of its top
		local m = Kit.model("m")
		find("Models/World/Ground").mound(m, m, C(), g.Random.new(3))
		for _, part in m:GetDescendants() do
			if part:IsA("BasePart") then
				part.Parent = group("mound")
			end
		end
		ant("hero", "soldier", rgb(255, 40, 24), 16.5, C(0, 18, 14) * A(0, 0.1, 0), {
			state = { attack = 0.2, alert = 1 },
			team = 0.72,
			brow = 0.45,
			browUp = 0.66,
			mouth = "roar",
			drop = 0.34,
			wide = 0.66,
			eye = 1.7,
			pupil = 0.8,
			big = 1.35,
			part = 0.24,
			jaw = 0.5,
			chin = 0.15,
			turn = 0.95,
			tilt = 0.06,
			feel = 0.3,
			aim = V(0, 46, -170),
		})
		for i, at in { V(42, 62, 0), V(-42, 64, 0), V(14, 90, 0), V(-15, 86, 0) } do
			local size = 7.5 + i % 2 * 2
			Kit.block(group("clods"), C(at) * A(i, i * 2, 0.6), V(size, size, size), flat(rgb(176, 116, 70)))
		end
	elseif set == "haul" then
		-- icons, round 2: the whole ant from the side, so that nobody takes it for anything else, under a huge Amber (drawn by icons.mjs)
		ant(
			"hero",
			"worker",
			RED,
			1.4,
			C(0.9, 0, 0) * A(0, -1.05, 0),
			mood(GLAD, {
				state = {},
				team = 0.45,
				brow = -0.3,
				browUp = 0.78,
				wide = 0.6,
				eye = 1.75,
				big = 1.3,
				tail = 1.45,
				lifted = 0.12,
				turn = 0.85,
				feel = 0.5,
				nod = 0.7,
				aim = V(0.6, 4.6, -16),
			})
		)
	elseif set == "real" then
		-- icons, round 3: the same picture with the worker as it is in the game: no drawn face, its own proportions and colours
		ant("hero", "worker", RED, 1.4, C(0.25, 0, 0) * A(0, -0.76, 0), {
			real = true,
			state = { alert = 1 },
			turn = 1,
			aim = V(4.5, 7, -16),
		})
	elseif set == "column" then
		-- icons, round 2: a leader and the colony behind it
		for i, at in { { 3.7, 5 }, { -3.5, 5 }, { 0.2, 9 } } do
			ant(
				"army",
				"worker",
				RED,
				1,
				C(at[1], at[2] * 0.34, at[2]) * A(0, if i % 2 == 0 then 0.5 else -0.5, 0),
				{
					state = { moving = 1, gait = i * 0.3, alert = 1 },
					team = 0.6,
					brow = 0.3,
					eye = 1.7,
					big = 1.3,
					turn = 0.8,
					feel = 0.2,
					aim = V(at[1] * 0.5, 3, -30),
				}
			)
		end
		ant(
			"hero",
			"worker",
			RED,
			1.3,
			C(0.75, -0.3, -1) * A(0, -0.8, 0),
			mood(GLAD, {
				state = { moving = 1, gait = 0.2 },
				team = 0.6,
				brow = 0.28,
				browUp = 0.7,
				wide = 0.6,
				eye = 1.7,
				big = 1.2,
				tail = 1.35,
				lifted = 0.2,
				turn = 0.85,
				feel = 0.3,
				nod = 0.45,
				aim = V(0, 3, -16),
			})
		)
	elseif set == "giant" then
		-- icons, round 2: tiny next to huge
		ant(
			"giant",
			"worker",
			RED,
			2,
			C(-0.4, 1.35, 3) * A(0, -0.95, 0),
			mood(GLAD, {
				state = {},
				team = 0.6,
				brow = 0.2,
				browUp = 0.72,
				wide = 0.6,
				eye = 1.7,
				big = 1.15,
				tail = 1.4,
				lifted = 0.15,
				turn = 0.8,
				feel = 0.3,
				nod = 0.6,
				aim = V(2.6, 1.5, -9),
			})
		)
		ant(
			"tiny",
			"worker",
			RED,
			0.62,
			C(1.9, -0.55, -3) * A(0, 1.1, 0),
			mood(SAD, {
				state = {},
				eye = 1.9,
				big = 1.4,
				tail = 1.3,
				mouth = "gasp",
				turn = 0.75,
				feel = 0.3,
				aim = V(0.5, 4, -9),
			})
		)
	elseif set == "city" then
		-- round 7: the whole plot from above its front edge, and the worker who shows it to you
		lawn(rgb(104, 168, 62))
		Kit.block(
			group("ground"),
			C(0, 0.1, 62),
			V(212, 0.8, 172),
			flat(rgb(150, 96, 58), { material = g.Enum.Material.Ground })
		)
		for i = 0, 3 do -- the lanes the workers walk
			Kit.block(
				group("ground"),
				C(0, 0.4, ({ -14, 29, 72, 115 })[i + 1]),
				V(208, 0.8, 13),
				flat(rgb(222, 176, 112), { material = g.Enum.Material.Ground })
			)
		end
		local rows = {
			-- z, size, { building, x, colour }
			{ 8, 1.35, { "berry_patch", 78 }, { "honeypot_vault", 54 }, { "queens_court", 0 } },
			{ 8, 1.35, { "mushroom_block", -27 }, { "war_table", -53 }, { "crumb_pile", -80 } },
			{ 50, 1.5, { "toadstool", 88 }, { "spiral_mound", 61 }, { "rainbow_falls", 32 } },
			{ 50, 1.5, { "crystal_grotto", -36 }, { "pinecone_spire", -64 }, { "soldier_den", -92 } },
			{ 92, 1.7, { "wasp_nest", 92 }, { "sunstone_forge", 62 }, { "elder_root", 27, GREEN } },
			{ 92, 1.7, { "stormglass_spire", -30, BLUE }, { "dream_hollow", -62, PURPLE } },
			{ 92, 1.7, { "pollen_hive", -94 } },
		}
		for _, row in rows do
			for i = 3, #row do
				local m = Buildings.build(row[i][1], row[i][3] or RED)
				m:ScaleTo(row[2])
				m:PivotTo(C(row[i][2], 0.5, row[1]) * A(0, (row[i][2] % 5) * 0.06 - 0.12, 0))
				m.Parent = group("back")
			end
		end
		local hive = Buildings.build("royal_hive", GOLD)
		hive:ScaleTo(1.75)
		hive:PivotTo(C(-1, 0.5, 50))
		hive.Parent = group("royal")
		for lane, z in { -14, 29, 72 } do
			local way = if lane % 2 == 0 then -1 else 1
			for i = 0, 17 do
				ant(
					"army",
					if (i + lane) % 3 == 1 then "worker_leaf" else "worker_crumb",
					RED,
					2.1,
					C(98 - i * 11.6 + (i * 7 % 5) * 0.6, 0.8, z + math.sin(i * 1.9) * 1.6)
						* A(0, way * 1.05, 0),
					{
						moving = 1,
						gait = i * 0.27 + lane * 0.4,
						eye = 1.6,
						big = 1.25,
						turn = 0.4,
						aim = V(0, 50, -120),
						lod = 3,
					}
				)
			end
		end
		ant(
			"hero",
			"worker",
			RED,
			7.2,
			C(27, 17, -62) * A(-0.05, -0.18, 0),
			mood(GLAD, {
				state = { cheer = 0.17 },
				t = 0.1,
				feel = 0.5,
				aim = V(8, 46, -130),
			})
		)
	elseif set == "siege" then
		-- round 7: Acorn Camp as the overhead view shows it. The blue colony (the player's: blue discs and a gem) breaks in
		local World, Flag = find("Models/World"), find("Models/Flag")
		local Territories = find("Config/Territories")
		local def = Territories.byId.twig_1
		-- the yard round the camp, turned so that the path from the player's mound comes in from the left
		local yard = g.Instance.new("Folder")
		World.build(yard)
		local camp = C(-25, 0, 2)
		local place = camp * A(0, math.pi / 2 + 0.24, 0) * World.Layout.frame(def):Inverse()
		for _, part in yard:GetDescendants() do
			if part:IsA("BasePart") and part.Transparency < 1 then
				local reach = if part.Size.Magnitude > 400 then 1e9 else 190
				if
					((part.Position - def.position) * V(1, 0, 1)).Magnitude
					< reach + part.Size.Magnitude / 2
				then
					local top = part.Parent
					while top.Parent ~= yard do
						top = top.Parent
					end
					part.CFrame = place * part.CFrame
					part.Parent =
						group(if top.Name == "Lawn" or top.Name == "Lanes" then "ground" else "place")
				end
			end
		end
		local eye = V(0, 92, -58) -- as in shots.mjs
		local tones = { mine = rgb(20, 110, 255), foe = rgb(235, 24, 24) } -- World/Sides
		local function glow(color)
			return flat(color, { material = g.Enum.Material.Neon, shadow = false })
		end
		-- the ring that fills as the camp changes hands
		Kit.ring(camp * C(0, 0.75, 0), 24, def.radius, function(i, spot)
			local w = 2 * math.pi * def.radius / 24 * 0.86
			Kit.block(group("ring"), spot, V(w, 0.3, 2.6), glow(if i > 13 then tones.mine else tones.foe))
		end)
		local flag = Flag.build(RED, "mandible", 34)
		flag.setRaised(0.72)
		flag.model:PivotTo(camp * C(-2, 0, 11) * A(0, -0.1, 0))
		flag.model.Parent = group("flag")

		-- one soldier with its disc, its health and, on the player's side, the gem. turn > 0 faces right
		local function fighter(side, key, scale, x, z, turn, hp, o)
			o = o or {}
			local mine = side == "mine"
			local up = o.up or 0
			local root = C(x, 0.8 + up, z) * A(0, turn, 0) * (o.lean or g.CFrame.identity)
			o.brow = o.brow or 0.38
			o.browUp = o.browUp or 0.72
			o.eye = o.eye or 1.65
			o.big = o.big or 1.4
			o.turn = o.turn or 0.55
			o.team = o.team or (if mine then 0.64 else 0.3)
			o.aim = o.aim or V(x - math.sign(turn) * 26, 46, -74)
			local rig = ant(o.group or side, key, if mine then BLUE else RED, scale, root, o)
			local wide = 4.6 * scale
			Kit.cylinder(
				group("discs"),
				C(x, 0.7, z),
				0.12,
				wide,
				flat(tones[side], { transparency = 0.3, shadow = false })
			)
			local head = V(x, rig.height + 0.8 + up, z)
			local to = eye.Unit
			local board = g.CFrame.lookAt(head + V(0, scale * 0.9, 0), head + V(0, scale * 0.9, 0) + to)
			if hp then
				local w, h = 2.7 * scale ^ 0.9, 0.55 * scale ^ 0.9
				Kit.block(
					group("bars"),
					board,
					V(w + 0.24 * scale, h + 0.24 * scale, 0.05),
					glow(rgb(20, 14, 18))
				)
				Kit.block(
					group("bars"),
					board * C(w * (1 - hp) / 2, 0, -0.1),
					V(w * hp, h, 0.05),
					glow(tones[side])
				)
			end
			if mine then
				local gem = 0.75 * scale ^ 0.85
				Kit.block(
					group("bars"),
					board * C(0, 0.95 * scale, 0) * A(0, 0, math.pi / 4),
					V(gem, gem, gem * 0.4),
					flat(rgb(70, 160, 255))
				)
			end
			return rig
		end
		-- the two who meet in the middle
		fighter("mine", "soldier", 5.4, 1, -9, 0.9, 0.8, {
			state = { attack = 0.3, alert = 1 },
			mouth = "grin",
			part = 0.35,
			chin = 0.2,
			turn = 0.7,
			group = "lead",
		})
		fighter("foe", "soldier", 5, -27, -9, -0.9, 0.35, {
			state = { attack = 0.1, alert = 1 },
			mouth = "gasp",
			brow = -0.3,
			browUp = 0.85,
			pupil = 0.7,
			part = 0.4,
			turn = 0.7,
			group = "lead",
		})
		-- the others who fight
		local rows = {
			{ "mine", "soldier", 3, 2, 14, 1.1, 0.7 },
			{ "foe", "ant", 3.2, -9, 19, -1, 0.4 },
			{ "mine", "soldier", 3, -9, -27, 1, 0.6 },
			{ "foe", "ant", 3.2, -24, -30, -0.9, 0.3 },
			{ "foe", "soldier", 3, -43, 12, -0.9, 0.9 },
			{ "foe", "ant", 3.2, -51, -8, -0.9, 0.75 },
		}
		for i, r in rows do
			fighter(
				r[1],
				r[2],
				r[3],
				r[4],
				r[5],
				r[6],
				r[7],
				{ state = { attack = 0.12 * (i % 3 + 1), alert = 1 } }
			)
		end
		-- the column on the path
		for i = 0, 11 do
			local along, side = 21 + math.floor(i / 2) * 11.5, if i % 2 == 0 then 1 else -1
			fighter(
				"mine",
				if i == 6 then "beetle" else "soldier",
				if i == 6 then 3 else 2.7,
				along + (i * 5 % 3) * 0.6,
				-2.5 - (along - 14) * 0.24 + side * 4.8,
				1.15,
				nil,
				{ state = { moving = 1, gait = i * 0.37, alert = 1 } }
			)
		end
	elseif set == "stampede" then
		-- round 8: every kind of fighter there is, running at the camera: small ones in front, giants behind, fliers above
		lawn(rgb(112, 190, 62))
		local function one(name, key, scale, x, y, z, o)
			local turn = -x * 0.006
			o = o or {}
			o.state = o.state or { moving = 1, gait = (x * 0.137 + z * 0.071) % 1, alert = 1, fly = o.fly }
			o.brow, o.browUp = o.brow or 0.36, o.browUp or 0.7
			o.eye, o.big, o.turn = o.eye or 1.6, o.big or 1.3, o.turn or 0.7
			o.aim = o.aim or V(x * 0.5, y + 10, -100)
			ant(name, key, o.color or RED, scale, C(x, y, z) * A(o.pitch or 0, turn, 0), o)
		end
		local front = {
			-- key, scale, x, z, mouth, colour
			{ "spitter", 3.9, 33, -16, "grin", GREEN },
			{ "bullet", 3.7, 19, -20, "grit", RED },
			{ "soldier", 4.8, 0, -25, "grin", RED },
			{ "velvet", 3.7, -19, -20, "grit", RED },
			{ "medic", 3.9, -33, -16, "grin", BLUE },
		}
		for _, f in front do
			one(
				"hero",
				f[1],
				f[2],
				f[3],
				if f[3] == 0 then 2.5 else 0,
				f[4],
				{ mouth = f[5], color = f[6], part = 0.3, chin = 0.2 }
			)
		end
		local crowd = {
			{ "ant", 3, RED },
			{ "drummer", 3, GOLD },
			{ "beetle", 2.7, BLUE },
			{ "soldier", 3, RED },
			{ "ladybird", 2.7, RED },
			{ "spitter", 3, GREEN },
			{ "cricket", 2.6, GREEN },
			{ "bullet", 2.8, RED },
			{ "weevil", 2.7, PURPLE },
			{ "medic", 3, BLUE },
			{ "bombardier", 2.7, GOLD },
			{ "velvet", 2.7, RED },
			{ "termite", 2.9, GOLD },
		}
		for row = 0, 19 do
			for i = -7 - row, 7 + row do
				local x = i * 8.6 + (row % 2) * 4.3 + rng:NextNumber(-0.7, 0.7)
				local c = crowd[(i * 5 + row * 3) % #crowd + 1]
				one(
					"army",
					c[1],
					c[2],
					x,
					0,
					row * 11 + math.max(0, row - 9) * 7,
					{ color = c[3], lod = if row > 6 then 3 else 1 }
				)
			end
		end
		local giants = {
			{ "stag", 9, 60, 62, 8 },
			{ "mantis", 7.5, 31, 66, 1 },
			{ "centipede", 9, 0, 74, 3 },
			{ "hercules", 8.5, -32, 64, 8 },
			{ "spider", 8, -63, 62, 8 },
		}
		for _, b in giants do
			one(
				"giants",
				b[1],
				b[2],
				b[3],
				b[5],
				b[4],
				{ eye = 1.45, big = 1.2, state = { attack = 0.25, moving = 1, gait = 0.2 }, mouth = "grit" }
			)
		end
		local fliers = {
			{ "wasp", 2.9, 55, 43.5, 10, GOLD },
			{ "alate", 3, 54, 33, 24, RED },
			{ "bumblebee", 2.9, -52, 36, 24, GOLD },
			{ "dragonfly", 2.9, -56, 44, 10, BLUE },
		}
		for _, f in fliers do
			one("fliers", f[1], f[2], f[3], f[4], f[5], { color = f[6], fly = true, pitch = 0.1 })
		end
	elseif set == "clash" then
		-- round 8: two hordes run into each other. +X is the left of the picture
		lawn(rgb(112, 190, 62))
		dirt("ground", 0, 20, 34, rgb(196, 146, 90))
		local function one(group, key, side, scale, at, o)
			o.team = if side > 0 then 0.62 else 0.35
			o.brow, o.browUp, o.eye, o.big = o.brow or 0.4, 0.7, 1.65, o.big or 1.35
			o.aim = o.aim or V(at.X - side * 40, 12, -60)
			o.turn = o.turn or 0.6
			ant(group, key, if side > 0 then BLUE else RED, scale, at, o)
		end
		for row = 0, 15 do
			for i = 0, 13 + math.floor(row / 2) do
				for side = -1, 1, 2 do
					local x = side * (9 + i * 6.8 + (row % 2) * 3) + rng:NextNumber(-0.8, 0.8)
					local z = -14 + row * 8.5
					if row < 3 and i < 4 - row then
						continue -- room for the two who lead
					end
					one(
						"army",
						if (i + row) % 9 == 4 then "beetle" else "soldier",
						side,
						2.4,
						C(x, 0, z) * A(0, side * 0.95, 0),
						{
							state = { moving = 1, gait = i * 0.37 + row * 0.21, alert = 1 },
							lod = if row > 6 then 3 else 1,
						}
					)
				end
			end
		end
		-- thrown up where they meet
		for i, f in
			{
				{ 4, 19, 10, 1 },
				{ -7, 23, 16, -1 },
				{ 13, 24, 24, -1 },
				{ -19, 20, 20, 1 },
				{ -31, 17, 30, 1 },
				{ 27, 18, 24, -1 },
			}
		do
			one("flung", "soldier", f[4], 2.7, C(f[1], f[2], f[3]) * A(i * 0.5, i * 1.3, f[1] * 0.12), {
				state = { moving = 1, gait = i * 0.4 },
				mouth = "gasp",
				brow = -0.4,
				turn = 0.5,
				aim = V(f[1], 10, -70),
			})
		end
		one("lead", "soldier", 1, 6, C(16, -1, -22) * A(0, 0.75, 0), {
			state = { attack = 0.3, alert = 1 },
			mouth = "grin",
			part = 0.35,
			chin = 0.2,
			turn = 0.75,
			aim = V(-14, 14, -66),
		})
		one("lead", "soldier", -1, 6, C(-16, -1, -22) * A(0, -0.75, 0), {
			state = { attack = 0.3, alert = 1 },
			mouth = "grit",
			part = 0.35,
			chin = 0.2,
			turn = 0.75,
			aim = V(14, 14, -66),
		})
	elseif set == "pour" then
		-- round 8: the colony pours over its hill and down to the camera
		lawn(rgb(112, 190, 62))
		local function height(x, z)
			local far = math.sqrt((x / 1.25) ^ 2 + (z - 70) ^ 2)
			return math.max(0, 42 * (1 - far / 78))
		end
		for i = 0, 24 do
			local r = 78 * (1 - i / 25)
			Kit.block(
				group("hill"),
				C(0, i * 1.68 - 1.4, 70) * A(0, i * 0.4, 0),
				V(r * 1.7, 2, r * 1.4),
				flat(
					if i % 2 == 0 then rgb(170, 104, 58) else rgb(150, 88, 48),
					{ material = g.Enum.Material.Ground }
				)
			)
		end
		for row = 0, 21 do
			local z = -20 + row * 5
			for i = -15, 15 do
				local x = i * 5.6 + (row % 2) * 2.8 + rng:NextNumber(-0.8, 0.8)
				local y = height(x, z)
				ant(
					"army",
					if (i * 3 + row) % 8 == 0 then "soldier" else "worker",
					RED,
					2,
					C(x, y + 0.6, z) * A(if y > 0 then -0.35 else 0, x * 0.012, 0),
					{
						state = { moving = 1, gait = i * 0.29 + row * 0.43, alert = 1 },
						brow = -0.1,
						mouth = if row < 6 then "grin" else nil,
						eye = 1.7,
						big = 1.35,
						team = 0.3,
						turn = 0.7,
						aim = V(x * 0.5, 14, -90),
						lod = if row > 9 then 3 else 1,
					}
				)
			end
		end
		ant(
			"hero",
			"worker",
			RED,
			5.2,
			C(-6, 1.5, -34) * A(0, 0.15, 0),
			mood(GLAD, {
				state = {},
				team = 0.3,
				crown = 0.9,
				wide = 0.6,
				aim = V(3, 12, -84),
			})
		)
	elseif set == "bossreal" then
		-- round 9: one worker, seen from behind, in front of The Old Mantis
		lawn(rgb(120, 62, 52))
		ant("boss", "boss_mantis", PURPLE, 9.6, C(-15, -4, 14) * A(0, 0.2, 0), {
			state = { attack = 0.25, alert = 1 },
			turn = 0.6,
			aim = V(14, 4, -40),
		})
		ant("hero", "soldier", RED, 4.2, C(19.5, 0, -24) * A(0, 1.95, 0), { state = { alert = 1 } })
	elseif set == "duelreal" then
		-- round 9: a Hercules Beetle against a Tarantula
		lawn(rgb(112, 190, 62))
		ant("left", "hercules", RED, 7.2, C(25, 0, 2) * A(0, 0.85, 0), {
			state = { attack = 0.3, alert = 1 },
		})
		ant("right", "spider", BLUE, 5.8, C(-25, 0, 2) * A(0, -0.45, 0), { state = { alert = 1 } })
		for i = 0, 23 do
			local side = if i % 2 == 0 then 1 else -1
			ant(
				"army",
				if i % 3 == 0 then "soldier" else "ant",
				if side > 0 then RED else BLUE,
				2.2,
				C(side * (5 + (i // 2 % 6) * 8.6), 0, 34 + (i // 12) * 9) * A(0, -side * 0.4, 0),
				{ state = { alert = 1, cheer = (i * 0.17) % 1 }, t = i, turn = 0.5, aim = V(0, 8, -40) }
			)
		end
	elseif set == "heistreal" then
		-- round 9: the Picnic's sandwich walks off on the backs of the colony, across the picture
		lawn(rgb(112, 190, 62))
		local food = Kit.model("food")
		sandwich(food, C())
		food:ScaleTo(0.72)
		food:PivotTo(C(-18, 9.4, 18) * A(0.02, 0.5, -0.06))
		food.Parent = group("prize")
		for row = 0, 1 do
			for i = 0, 7 do
				ant(
					"army",
					"worker",
					RED,
					3.1,
					C(17 - i * 8.2 - row * 3, 0, 8 + row * 13) * A(0, -1.1, 0),
					{ state = { moving = 1, gait = i * 0.27 + row * 0.4 } }
				)
			end
		end
		ant("hero", "worker_crumb", RED, 6, C(23, 0, -18) * A(0, -0.72, 0), {
			state = { moving = 1, gait = 0.2, alert = 1 },
			turn = 1,
			aim = V(14, 12, -78),
		})
	elseif set == "rainreal" then
		-- round 9: the Amber Rain. The Amber itself is drawn by compose.mjs
		for i, p in { { 25, 0, 5.2, -0.75, 10 }, { 0, -10, 6.4, -0.25, 0 }, { -25, 0, 5.2, 0.7, -10 } } do
			ant(if i == 2 then "hero" else "army", "worker", RED, p[3], C(p[1], 0, p[2]) * A(0, p[4], 0), {
				state = { alert = 1, moving = if i == 2 then 0 else 1, gait = i * 0.3 },
				turn = 1,
				aim = V(p[5], 30, -70),
			})
		end
	elseif set == "marketreal" then
		-- round 9: what only the Night Market sells
		ant("hero", "vampire", RED, 7, C(0, 12, 8) * A(-0.42, 0, 0), {
			state = { fly = true, alert = 1 },
			t = 0.35,
		})
		ant("left", "roller", BLUE, 4.6, C(25, 0, -2) * A(0, -0.5, 0), { state = { alert = 1 } })
		ant(
			"right",
			"jewel",
			GREEN,
			5.4,
			C(-25, 1, -10) * A(0.05, 0.55, 0),
			{ state = { fly = true }, t = 0.2 }
		)
	elseif set == "titanreal" then
		-- round 9: a Giant Centipede and the crowd at its feet
		lawn(rgb(112, 190, 62))
		ant("titan", "centipede", RED, 8, C(-16, 2, 2) * A(0, 0.3, 0) * A(0.2, 0, 0), {
			state = { attack = 0.28, alert = 1 },
			turn = 0.5,
			aim = V(2, 10, -78),
		})
		for i = 0, 25 do
			ant(
				"army",
				if i % 4 == 0 then "soldier" else "worker",
				RED,
				1.7,
				C(43 - (i % 13) * 7, 0, -26 - (i // 13) * 6 + (i % 2) * 1.5)
					* A(0, math.pi + (i % 5) * 0.3 - 0.6, 0),
				{
					state = { alert = 1, cheer = (i * 0.19) % 1 },
					t = i * 0.3,
				}
			)
		end
	elseif set == "queensreal" then
		-- round 9: three queens of the Queen's Court, each in a field of her own
		ant("one", "thorn", RED, 5.6, C(30.5, -6, 0) * A(0, -0.45, 0), { queen = 0.9 })
		ant("two", "tempest", BLUE, 5.6, C(0, -6, 0) * A(0, -0.4, 0), { queen = 0.9 })
		ant("three", "aurora", PURPLE, 5.6, C(-29.5, -6, 0) * A(0, 0.35, 0), { queen = 0.9 })
	elseif set == "phoenixreal" then
		-- round 9: the Phoenix Ant, which prestige hatches, out of the ashes
		ant("hero", "phoenix", RED, 8.4, C(0, 0, 0) * A(-0.5, 0.1, 0.04), {
			state = { fly = true, alert = 1 },
			t = 0.3,
		})
		for i = 1, 60 do -- embers and ash
			local size = rng:NextNumber(0.5, 1.7)
			Kit.block(
				group("embers"),
				C(rng:NextNumber(-48, 48), rng:NextNumber(-6, 40), rng:NextNumber(4, 20)) * A(i, i * 2, 0.5),
				V(size, size, size),
				flat(
					if i % 3 == 0 then rgb(255, 226, 120) else rgb(255, 128, 32),
					{ material = g.Enum.Material.Neon, shadow = false }
				)
			)
		end
	elseif set == "swarmreal" then
		-- round 9: the fliers dive at the camera
		for i, f in
			{
				-- key, scale, x, y, z, turn, colour
				{ "bumblebee", 5.6, 1, 0, -22, 0.1, GOLD },
				{ "dragonfly", 5.6, 29, 11, -4, -0.35, BLUE },
				{ "wasp", 5.6, -29, 9, -6, 0.35, RED },
				{ "wasp", 3.4, 13, 22, 24, -0.2, RED },
				{ "dragonfly", 3.6, -13, 22, 24, 0.25, BLUE },
				{ "bumblebee", 3.4, 44, 8, 20, -0.5, GOLD },
				{ "moth", 3.6, -45, 7, 20, 0.5, RED },
				{ "wasp", 2.4, 36, 38, 50, -0.3, RED },
				{ "bumblebee", 2.4, -38, 39, 50, 0.3, GOLD },
				{ "wasp", 2.2, 1, 40, 56, 0, RED },
			}
		do
			ant(
				if i <= 3 then "hero" else "army",
				f[1],
				f[7],
				f[2],
				C(f[3], f[4], f[5]) * A(-0.1, f[6], -f[3] * 0.008),
				{
					state = { fly = true, moving = 1, alert = 1 },
					t = i * 0.37,
				}
			)
		end
	elseif set == "eggreal" then
		-- round 9: the three queen eggs, and a worker in front of them
		local Eggs = find("Models/Eggs")
		for _, e in { { "silver", 29, 6.2, 6 }, { "golden", 0, 7, 0 }, { "diamond", -29, 6.8, 6 } } do
			local egg = Eggs.build(e[1])
			egg:ScaleTo(e[3])
			egg:PivotTo(C(e[2], 0, e[4]) * A(0, 0.25, 0))
			Eggs.pose(egg, 3.4, 0)
			egg.Parent = group(e[1])
		end
		for side = -1, 1, 2 do
			ant(
				"hero",
				"worker",
				RED,
				2.7,
				C(side * 17, 0, -18) * A(0, side * 0.75, 0),
				{ state = { alert = 1 } }
			)
		end
	end
	return out
end
