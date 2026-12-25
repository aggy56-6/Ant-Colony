-- Runs every test of the scanner that applies to a scene and words the findings.
local Scan = require("./scan")
local Shapes = require("./shapes")

local Check = {}
local TOUCH = 0.03 -- studs; a gap this narrow can't be seen
local SPILL = 0.05

-- A cluster with one of these in it is meant to float: the client bobs it, or it is an effect. So is anything
-- see-through: drops, smoke, bubbles.
local AFLOAT = {
	Bob = true,
	Orbit = true,
	Float = true,
	Bead = true,
	Drip = true,
	Ring = true,
	Shield = true,
	Cloud = true,
}

local function describe(s)
	local c = s.color
	return string.format(
		"%s%s #%02x%02x%02x%s",
		if s.part.Name ~= "Part" and s.part.Name ~= "Wedge" then s.part.Name .. " " else "",
		s.material,
		math.round(c.R * 255),
		math.round(c.G * 255),
		math.round(c.B * 255),
		if s.clear > 0 then string.format(" t%.2f", s.clear) else ""
	)
end
local function spot(p)
	return string.format("(%.2f, %.2f, %.2f)", p.x, p.y, p.z)
end

-- `skip(finding)` may excuse one. Returns { parts, findings = { { class, where, text, weight, a, b, at, n } } }.
function Check.scene(scene, made)
	local roots = scene.build()
	local shapes, group = {}, {}
	for i, root in roots do
		for _, s in Scan.shapes(root) do
			group[s] = i
			table.insert(shapes, s)
		end
	end
	local space = Scan.space(shapes)
	local findings = {}
	local function site(s)
		return made[s.part] or s.part.Name
	end
	local function add(class, text, weight, a, b, at, n)
		local where = site(a)
		if b then
			local other = site(b)
			where = if where < other then `{where} | {other}` else `{other} | {where}`
		end
		table.insert(
			findings,
			{ class = class, where = where, text = text, weight = weight, a = a, b = b, at = at, n = n }
		)
	end
	local function model(s)
		return s.part:FindFirstAncestorWhichIsA("Model")
	end

	for _, f in Scan.fights(space, { limit = scene.limit, area = scene.area }) do
		if not scene.between or model(f.a) ~= model(f.b) then
			add(
				f.class,
				string.format(
					"gap %.4f, needs %.3f, over %.2f sq studs at %s facing %s: %s / %s",
					f.gap,
					f.need,
					f.area,
					spot(f.at),
					spot(f.n),
					describe(f.a),
					describe(f.b)
				),
				f.area * (1 - f.gap / f.need),
				f.a,
				f.b,
				f.at,
				f.n
			)
		end
	end
	for _, f in Scan.screens(space) do
		add(
			"screen",
			string.format("%.0f%% of the writing is covered", f.share * 100),
			f.share,
			f.a,
			f.b,
			f.a.at
		)
	end
	if scene.loose then
		local ground = scene.ground
		if not ground then -- the largest part stands in for the ground: is everything in one piece?
			for _, s in shapes do
				if not ground or s.size > ground.size then
					ground = s
				end
			end
		end
		local function grounded(s)
			if type(ground) == "function" then
				return ground(s)
			end
			return s == ground or group[s] == ground
		end
		for _, f in Scan.loose(space, TOUCH, grounded) do
			local s = f.shapes[1]
			local meant = false
			for _, piece in f.shapes do
				meant = meant or AFLOAT[piece.part.Name] or piece.clear > 0
			end
			if meant then
				continue
			end
			add(
				"loose",
				string.format(
					"%d part(s) hang %s from anything, at %s: %s",
					#f.shapes,
					if f.gap == math.huge then "over 12 studs" else string.format("%.3f", f.gap),
					spot(s.at),
					describe(s)
				),
				math.min(f.gap, 20),
				s,
				f.near,
				s.at
			)
		end
	end
	if scene.buried then
		for _, s in Scan.buried(space) do
			add("buried", string.format("%s at %s", describe(s), spot(s.at)), s.size, s, nil, s.at)
		end
	end
	if scene.footprint then
		local w, d = scene.footprint[1], scene.footprint[2]
		for _, s in shapes do
			if group[s] ~= 1 then
				local over = math.max(-s.lo.x - w, s.hi.x - w, -s.lo.z - d, s.hi.z - d)
				local low = s.lo.y
				-- low parts would meet the neighbour; overhead a little eave is part of the look
				if over > (if low < 4 then SPILL else 1.5) then
					add(
						"footprint",
						string.format(
							"%.2f studs over the edge from y %.1f to %.1f: %s",
							over,
							low,
							s.hi.y,
							describe(s)
						),
						over,
						s,
						nil,
						s.at
					)
				end
			end
		end
	end
	return { parts = #shapes, findings = findings, space = space }
end

Check.Shapes = Shapes
Check.Scan = Scan
return Check
