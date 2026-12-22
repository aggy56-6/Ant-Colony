-- 3D sets for the mock-up thumbnails. Usage: lune run tools/preview/export .out/t.json ../thumbnails/scene <set>
-- Creatures, buildings, props and the Picnic are the game's own models; faces (brows, mouths, eye shine) are added here.
-- Item names are render groups: "ground", "back", "hero"... render.mjs outlines and cuts them out by name.
return function(h, env, set)
	local g = env.genv
	local V, C, A, rgb = g.Vector3.new, g.CFrame.new, g.CFrame.Angles, g.Color3.fromRGB
	local function find(path)
		return h:find("ReplicatedStorage/Shared/" .. path, env)
	end
	local Ants, Kit, Flag = find("Models/Ants"), find("Models/Kit"), find("Models/Flag")
	local Buildings, World = find("Models/Buildings"), find("Models/World")
	local Props = find("Models/World/Props")
	local Territories, colony = find("Config/Territories"), find("Config/Palette").colony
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
	local INK, WHITE = rgb(24, 20, 26), rgb(255, 255, 255)

	-- o: moving, gait, t, attack, fly, brow (radians, > 0 angry, < 0 worried), mouth "grin"|"grit"|"gasp"|"frown", eye (size), lod
	local function ant(name, key, color, scale, root, o)
		o = o or {}
		local parent = group(name)
		local rig = Ants.build(key, color, scale, o.lod)
		local cf = {}
		Ants.pose(rig, root, o.t or 0, {
			moving = o.moving or 0,
			gait = o.gait or 0,
			attack = o.attack or 0,
			fly = o.fly or false,
		}, cf)
		local eyes = {}
		for i, part in rig.parts do
			part.CFrame = cf[i]
			local c = part.Color
			if c.R > 0.975 and c.G > 0.96 and c.B > 0.92 and c.B < 0.95 then
				table.insert(eyes, i)
			end
		end
		if #eyes == 2 and not o.plain then
			local big = o.eye or 1
			local l, r = rig.parts[eyes[1]], rig.parts[eyes[2]]
			local mid = l.CFrame:Lerp(r.CFrame, 0.5)
			local gap = (l.Position - r.Position).Magnitude
			for n, i in eyes do
				local side = if n == 1 then -1 else 1
				local ball, pupil = rig.parts[i], rig.parts[i + 1]
				local e = ball.Size.Y / 1.08
				ball.Size *= big
				pupil.Size *= big * (o.pupil or 1)
				local look = o.look or V(0, 0, 0)
				local shine
				if o.aim then -- both pupils on the side of the eyeball nearest this world point
					local cam = o.cam or o.aim
					local to = g.CFrame.lookAt(ball.Position, o.aim)
					pupil.CFrame = to * C(V(side * 0.02, 0, -0.27) * e * big)
					shine = g.CFrame.lookAt(pupil.Position, cam)
						* C(V(0.12, 0.15, -0.27) * e * big * (o.pupil or 1))
				else
					pupil.CFrame = ball.CFrame * C(V(side * 0.12, 0.05, -0.27) * e * big + look * e)
					shine = pupil.CFrame * C(V(o.shine or 0.12, 0.16, -0.25) * e * big)
				end
				Kit.ball(
					parent,
					shine,
					e * big * 0.2 * (o.pupil or 1),
					flat(WHITE, { material = g.Enum.Material.Neon, shadow = false })
				)
				if o.brow then
					local at = ball.CFrame
						* C(V(0, o.browUp or 0.52, -0.3) * e * big)
						* A(0, 0, -side * -o.brow)
					Kit.egg(
						parent,
						at,
						V(o.browLen or 1.12, 0.26, 0.36) * e * big,
						flat(INK, { shadow = false })
					)
				end
			end
			if o.mouth then
				local e = l.Size.Y / big / 1.08
				local s = gap -- a little over half a head
				local drop, out_ = o.drop or 0.62, o.out or 0.36
				local at = mid * C(0, -s * drop, -s * out_)
				local dark, pink =
					flat(rgb(92, 20, 28), { shadow = false }), flat(rgb(255, 120, 124), { shadow = false })
				if o.mouth == "grin" then
					Kit.egg(parent, at * A(0.25, 0, 0), V(0.82, 0.52, 0.34) * s, dark)
					Kit.egg(
						parent,
						at * C(0, -s * 0.13, -s * 0.05) * A(0.25, 0, 0),
						V(0.5, 0.24, 0.3) * s,
						pink
					)
					Kit.egg(
						parent,
						at * C(0, s * 0.19, -s * 0.045) * A(0.25, 0, 0),
						V(0.62, 0.15, 0.3) * s,
						flat(WHITE, { shadow = false })
					)
				elseif o.mouth == "gasp" then
					Kit.egg(parent, at * A(0.2, 0, 0), V(0.42, 0.5, 0.3) * s, dark)
					Kit.egg(parent, at * C(0, -s * 0.12, -s * 0.05), V(0.28, 0.2, 0.26) * s, pink)
				elseif o.mouth == "grit" then
					Kit.egg(parent, at * A(0.2, 0, 0), V(0.86, 0.42, 0.3) * s, dark)
					for i = -1, 1 do
						Kit.block(
							parent,
							at * C(i * s * 0.2, 0, -s * (0.13 - math.abs(i) * 0.02)) * A(0.2, -i * 0.25, 0),
							V(0.18, 0.24, 0.05) * s,
							flat(WHITE, { shadow = false })
						)
					end
				elseif o.mouth == "frown" then
					for i = -6, 6 do
						Kit.ball(
							parent,
							at * C(i * s * 0.036, -i * i * s * 0.005, -s * 0.03),
							s * 0.1,
							flat(INK, { shadow = false })
						)
					end
				end
				_ = e
			end
		end
		rig.model.Parent = parent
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
	local function cookie(name, cf, d) -- the Picnic's cookie, turned to face -Z, with chips on both faces
		local m, dough = group(name), rgb(232, 170, 92)
		local c = cf * A(math.pi / 2, 0, 0)
		Kit.cylinder(m, c, d * 0.13, d * 0.97, flat(Kit.shade(dough, -0.12)))
		Kit.egg(m, c, V(d, d * 0.24, d), flat(dough))
		for face = -1, 1, 2 do
			for i = 1, 13 do
				local a, r = i * 2.4, d * (0.09 + 0.0285 * i) * (if i > 10 then 0.93 else 1)
				local y = 0.12 * d * math.sqrt(math.max(0, 1 - (2 * r / d) ^ 2))
				Kit.egg(
					m,
					c * C(math.cos(a) * r, face * y, math.sin(a) * r) * A(0, a, 0),
					V(0.115, 0.075, 0.1) * d * (if i % 3 == 0 then 1.25 else 1),
					flat(rgb(84, 44, 30))
				)
			end
		end
	end

	if set == "start" then
		lawn(rgb(128, 186, 84))
		local m = group("back")
		Kit.egg(
			m,
			C(-3.6, 0, 4),
			V(9, 5.6, 8),
			flat(rgb(166, 118, 78), { material = g.Enum.Material.Ground })
		)
		Kit.egg(
			m,
			C(-3.6, 2.6, 3.4),
			V(3.4, 1.0, 3),
			flat(rgb(196, 146, 100), { material = g.Enum.Material.Ground })
		)
		Kit.egg(m, C(-3.6, 2.9, 3.2), V(2.4, 0.6, 2), flat(rgb(48, 30, 24)))
		Kit.ring(C(-3.6, 0, 4), 9, 5, function(_, at)
			Props.pebble(m, at, rng, rng:NextNumber(0.7, 1.5), rgb(170, 124, 84))
		end)
		ant(
			"hero",
			"worker",
			RED,
			1.5,
			C(0.6, 0, -1.6) * A(0, 0.3, 0),
			{ brow = -0.42, mouth = "frown", eye = 1.3, aim = V(3, 0.2, -9), cam = V(0.5, 4.2, -17) }
		)
		crumb("hero", C(3.4, 0.35, -4.2) * A(0.1, 0.6, 0), 0.8)
		tufts("grass", 60, -30, 30, 9, 40, 5)
		tufts("grass", 26, -14, 16, -4, 9, 1.6, function(x, z)
			return (x + 3) ^ 2 + (z - 2) ^ 2 > 60
		end, 4)
	elseif set == "empire" then
		lawn(rgb(98, 190, 54))
		building("royal", "royal_hive", GOLD, C(0, 0, 0) * A(0, 0.12, 0))
		building("back", "golden_vault", GOLD, C(33, 0, 18) * A(0, -0.2, 0))
		building("back", "sunstone_forge", RED, C(-34, 0, 16) * A(0, 0.3, 0))
		building("back", "crystal_grotto", BLUE, C(56, 0, 44))
		building("back", "mushroom_block", RED, C(28, 0, 56))
		building("back", "elder_root", GREEN, C(-30, 0, 60))
		building("back", "stormglass_spire", BLUE, C(-60, 0, 50))
		for i = 0, 15 do
			local x = 30 - i * 5.2
			ant(
				"army",
				if i % 3 == 1 then "worker_leaf" else "worker_crumb",
				RED,
				1.35,
				C(x, 0, -22.5 + math.sin(i * 0.5) * 1.6) * A(0, 1.35, 0),
				{ moving = 1, gait = i * 0.27, eye = 1.15 }
			)
		end
		ant(
			"hero",
			"worker",
			RED,
			5.4,
			C(-7, 0, -33) * A(0, -0.3, 0),
			{ brow = -0.12, mouth = "grin", eye = 1.3, moving = 0.6, gait = 0.2, aim = V(8, 15, -96) }
		)
		tufts("grass", 90, -90, 90, 34, 110, 9)
		cloud(-120, 95, 300, 30)
		cloud(110, 120, 320, 36)
	elseif set == "boss" then
		lawn(rgb(96, 150, 64))
		-- camera looks along +Z, so +X is screen left
		ant(
			"boss",
			"boss_mantis",
			PURPLE,
			7.2,
			C(-13, 0, 10) * A(0, -0.55, 0) * A(-0.2, 0, 0),
			{ brow = 0.5, eye = 1.15, pupil = 1.05, attack = 0.3, aim = V(9, 2, -34), cam = V(4, 5, -44) }
		)
		ant(
			"hero",
			"worker",
			RED,
			1.9,
			C(8.5, 0, -17) * A(0, 0.75, 0),
			{
				brow = -0.35,
				mouth = "gasp",
				eye = 1.45,
				pupil = 0.8,
				aim = V(-6, 22, -30),
				cam = V(4, 5, -44),
			}
		)
		for row = 0, 8 do
			for i = 0, 9 do
				local x = 21 + i * 5.6 + (row % 2) * 2.8 - row * 0.2
				local z = -9 + row * 8
				local key = if (i + row) % 5 == 0
					then "major"
					elseif (i + row) % 3 == 0 then "guard"
					else "soldier"
				if key == "guard" then
					key = "bullet"
				end
				ant(
					"army",
					key,
					RED,
					1.5,
					C(x, 0, z) * A(0, 0.95, 0),
					{ brow = 0.4, eye = 1.2, moving = 0.6, gait = rng:NextNumber() }
				)
			end
		end
		tufts("grass", 90, -110, 110, 60, 130, 20)
		tufts("grass", 34, -46, 14, -14, 30, 3, function(x, z)
			return (x + 15) ^ 2 + (z - 6) ^ 2 > 190 and (x - 9) ^ 2 + (z + 15) ^ 2 > 60
		end, 5)
	elseif set == "picnic" then
		lawn(rgb(98, 186, 56))
		local def
		for _, d in Territories.list do
			if d.kind == "Picnic" then
				def = d
			end
		end
		local site = World.site(def)
		site:PivotTo(C())
		for _, part in site:GetDescendants() do -- nothing between the camera and the loot
			if
				part:IsA("BasePart")
				and part.Size.X < 150
				and part.Size.Z < 150
				and (part.Size.Y > 1.1 or part.Position.Y > 2)
				and (part.Position.Z < 45 or part.Position.X < -20 or part.Size.X == 2)
			then
				part.Parent = nil
			end
		end
		site.Parent = group("back")
		-- the sandwich stands at 135 degrees, 112 out; the raid's flag flies on top of it
		local a = math.rad(135)
		local s = V(math.sin(a) * 112, 0, -math.cos(a) * 112)
		local flag = Flag.build(BLUE, "mandible", 30)
		flag.model:PivotTo(C(s + V(0, 46, 0)) * A(0, math.rad(tonumber(135) + 180 + 20), 0))
		flag.model.Parent = group("flag")
		-- loot train: out of the sandwich and across the blanket in an S, two abreast
		local pts = {
			V(72, 0, 58),
			V(46, 0, 64),
			V(16, 0, 56),
			V(-6, 0, 40),
			V(4, 0, 20),
			V(28, 0, 8),
			V(34, 0, -10),
			V(14, 0, -22),
			V(-4, 0, -30),
			V(-22, 0, -32),
		}
		local function at(u)
			local k = math.clamp(math.floor(u), 0, #pts - 2)
			local t = u - k
			local p0, p1, p2, p3 = pts[math.max(k, 1)], pts[k + 1], pts[k + 2], pts[math.min(k + 3, #pts)]
			return 0.5
				* (
					(2 * p1)
					+ (p2 - p0) * t
					+ (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
					+ (3 * p1 - p0 - 3 * p2 + p3) * t * t * t
				)
		end
		local walked, last, nextAt, n = 0, at(0), 0, 0
		for k = 0, 1600 do
			local u = k / 1600 * (#pts - 1.001)
			local p = at(u)
			walked += (p - last).Magnitude
			last = p
			if walked >= nextAt then
				nextAt += 8.2
				n += 1
				local dirn = (at(math.min(u + 0.03, #pts - 1.001)) - at(math.max(u - 0.03, 0))).Unit
				local cf = g.CFrame.lookAt(p, p + dirn)
				for side = -1, 1, 2 do
					local key = if (n + side) % 4 == 0
						then "worker_leaf"
						elseif n % 5 == 0 and side == 1 then "major"
						else "worker_crumb"
					if key == "worker_leaf" then
						key = "worker_crumb"
					end
					ant(
						"army",
						key,
						BLUE,
						2.3,
						cf * C(side * 4.2, 0.44, side * 1.6),
						{ moving = 1, gait = n * 0.3 + side * 0.2, eye = 1.25 }
					)
				end
			end
		end
		ant(
			"hero",
			"worker",
			BLUE,
			6.6,
			C(36, 0.44, -24) * A(0, 0.95, 0),
			{ brow = -0.12, mouth = "grin", eye = 1.3, moving = 1, gait = 0.18, aim = V(-22, 28, -84) }
		)
	elseif set == "cookie" then
		lawn(rgb(100, 196, 56))
		ant(
			"hero",
			"worker",
			RED,
			2.5,
			C(0, 0, 0) * A(0.05, 0.16, 0),
			{ brow = -0.4, mouth = "grit", eye = 1.4, moving = 0.5, gait = 0.2, aim = V(1.5, 5, -31) }
		)
		cookie("cookie", C(0, 15.4, 0.6) * A(0.14, 0.12, 0.2), 22)
		for i, p in
			{ { 9.5, -1, -0.9 }, { 15.5, 5, -1.1 }, { -10, -0.5, 0.8 }, { -15.5, 5, 1.0 }, { -21, 0.5, 1.2 } }
		do
			ant(
				"fans",
				"worker",
				if p[1] > 0 then BLUE else GOLD,
				1.3,
				C(p[1] * 1.12, 0, p[2]) * A(0, -p[3] * 0.6, 0),
				{ mouth = "gasp", brow = -0.25, eye = 1.4, aim = V(0, 12, -14), cam = V(2, 2, -31), t = i }
			)
		end
		for i = 1, 9 do
			local x = rng:NextNumber(-6, 6)
			crumb("hero", C(x, 0.3, rng:NextNumber(-5, -2.5)) * A(i, i * 2, 0), rng:NextNumber(0.35, 0.7))
		end
		tufts("grass", 100, -60, 60, 12, 60, 7)
		tufts("grass", 26, -26, 26, -4, 12, 1.6, function(x)
			return math.abs(x) > 6
		end, 4)
		cloud(-62, 34, 160, 13)
		cloud(66, 44, 170, 15)
		cloud(30, 18, 190, 11)
	elseif set == "iconjoy" then
		ant("hero", "worker", RED, 1, C(), {
			brow = -0.32,
			browUp = 0.66,
			browLen = 0.75,
			mouth = "grin",
			eye = 1.42,
			pupil = 1.12,
			drop = 0.72,
			aim = V(0.5, 2.6, -8),
		})
	elseif set == "iconrage" then
		ant(
			"hero",
			"soldier",
			BLUE,
			1,
			C(),
			{ brow = 0.5, browUp = 0.4, mouth = "grit", eye = 1.25, pupil = 0.82, aim = V(-0.3, 1.5, -8) }
		)
	end
	return out
end
