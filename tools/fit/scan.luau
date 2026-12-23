-- Finds surfaces that will flicker (z-fighting) and pieces that do not meet, in any set of parts.
--
-- How far apart must two surfaces be? A depth buffer stores roughly 1/distance, so its smallest step grows with the
-- square of the distance: step = d^2 / (near * 2^bits). Roblox clips at 0.1 to 0.5 studs depending on the platform and
-- does not document its buffer; this assumes 0.5 and 24 bits (phones), where a step is 0.001 studs at 100, 0.02 at 420
-- and 0.11 at 950. `need(d)` asks for a quarter more than one step.
-- A detail also has to be big enough on screen to be seen flickering: a patch L studs across is under 2 pixels beyond
-- SEEN * L studs, so it is only held to the gap needed there.
local Shapes = require("./shapes")
local V = vector.create
local dot, magnitude, normalize = vector.dot, vector.magnitude, vector.normalize
local abs, max, min, floor, sqrt = math.abs, math.max, math.min, math.floor, math.sqrt

local Scan = {}

local NEAR, BITS, MARGIN = 0.5, 24, 1.25
local FLOOR = 0.006 -- never closer than this, whatever the distance: positions are 32-bit floats
local SEEN = 380
local PARALLEL = 0.9985 -- cosine; beyond about 3 degrees surfaces cross in a clean line
local CELL, BIG = 12, 48
local LEAST = 0.03 -- square studs; a smaller patch is a few pixels even right up close
local OPEN = 14 -- a surface counts as visible when a ray leaves it and travels this far
local SCREEN = 0.05 -- studs a surface with writing on it needs in front of it

function Scan.need(distance)
	return max(FLOOR, MARGIN * distance * distance / (NEAR * 2 ^ BITS))
end

---------------------------------------------------------------- finding neighbours

local Space = {}
Space.__index = Space

function Scan.space(shapes)
	local self = setmetatable({ cells = {}, big = {}, shapes = shapes, mark = {}, stamp = 0 }, Space)
	for i, s in shapes do
		s.index = i
		if magnitude(s.hi - s.lo) > BIG then
			table.insert(self.big, s)
		else
			self:_cells(s.lo, s.hi, function(key)
				local cell = self.cells[key]
				if not cell then
					cell = {}
					self.cells[key] = cell
				end
				table.insert(cell, s)
			end)
		end
	end
	return self
end

function Space:_cells(lo, hi, fn)
	for x = floor(lo.x / CELL), floor(hi.x / CELL) do
		for y = floor(lo.y / CELL), floor(hi.y / CELL) do
			for z = floor(lo.z / CELL), floor(hi.z / CELL) do
				fn((x + 512) * 1048576 + (y + 512) * 1024 + (z + 512))
			end
		end
	end
end

local function apart(lo, hi, s)
	local a, b = s.lo, s.hi
	return a.x > hi.x or b.x < lo.x or a.y > hi.y or b.y < lo.y or a.z > hi.z or b.z < lo.z
end

-- Every shape whose box meets the given one, once each. `fn` may look around itself, so the list is made first.
function Space:near(lo, hi, fn)
	self.stamp += 1
	local stamp, mark, list = self.stamp, self.mark, {}
	for _, s in self.big do
		if not apart(lo, hi, s) then
			table.insert(list, s)
		end
	end
	self:_cells(lo, hi, function(key)
		for _, s in self.cells[key] or {} do
			if mark[s.index] ~= stamp then
				mark[s.index] = stamp
				if not apart(lo, hi, s) then
					table.insert(list, s)
				end
			end
		end
	end)
	for _, s in list do
		fn(s)
	end
end

function Space:pairs(pad, fn)
	local grow = V(pad, pad, pad)
	for i, a in self.shapes do
		self:near(a.lo - grow, a.hi + grow, function(b)
			if b.index > i then
				fn(a, b)
			end
		end)
	end
end

-- Inside something solid other than the two given shapes?
function Space:covered(p, a, b)
	local found = false
	self:near(p, p, function(s)
		if not found and s ~= a and s ~= b and s.opaque and Shapes.contains(s, p, 0) then
			found = true
		end
	end)
	return found
end

local TILTS = { 0, 0.9, 1.35 }
-- Can anybody see this spot on a surface facing `n`? Rays leave it at three slopes; one that gets away is enough.
function Space:visible(p, n)
	local side = normalize(vector.cross(n, if abs(n.y) < 0.9 then V(0, 1, 0) else V(1, 0, 0)))
	local other = vector.cross(n, side)
	local reach = V(OPEN, OPEN, OPEN)
	local list = {}
	local buried = false
	self:near(p - reach, p + reach, function(s)
		if s.opaque and not buried then
			if Shapes.contains(s, p, 0) then
				buried = true
			end
			table.insert(list, s)
		end
	end)
	if buried then
		return false
	end
	for _, tilt in TILTS do
		for i = 0, if tilt == 0 then 0 else 7 do
			local a = i * math.pi / 4
			local dir = n * math.cos(tilt) + (side * math.cos(a) + other * math.sin(a)) * math.sin(tilt)
			if dir.y > -0.8 or tilt == 0 then
				local free = true
				for _, s in list do
					if Shapes.hit(s, p, dir, OPEN) then
						free = false
						break
					end
				end
				if free then
					return true
				end
			end
		end
	end
	return false
end

---------------------------------------------------------------- overlapping faces

-- Keeps the part of a convex polygon where fn(p) >= 0; fn must be linear.
local function clip(poly, fn)
	local out = {}
	local n = #poly
	for i = 1, n do
		local a, b = poly[i], poly[i % n + 1]
		local fa, fb = fn(a), fn(b)
		if fa >= 0 then
			table.insert(out, a)
		end
		if (fa > 0 and fb < 0) or (fa < 0 and fb > 0) then
			table.insert(out, a + (b - a) * (fa / (fa - fb)))
		end
	end
	return out
end

local function area(poly, n)
	local sum = V(0, 0, 0)
	for i = 2, #poly - 1 do
		sum += vector.cross(poly[i] - poly[1], poly[i + 1] - poly[1])
	end
	return abs(dot(sum, n)) / 2
end

local function centre(poly)
	local sum = V(0, 0, 0)
	for _, p in poly do
		sum += p
	end
	return sum / #poly
end

-- The part of face f that lies over face g and closer to its plane than `gap`.
local function overlap(f, g, gap)
	local poly = f.poly
	poly = clip(poly, function(p)
		return gap - (dot(g.n, p) - g.d)
	end)
	if #poly > 2 then
		poly = clip(poly, function(p)
			return gap + (dot(g.n, p) - g.d)
		end)
	end
	local rim = g.poly
	local middle = centre(rim)
	for i = 1, #rim do
		if #poly < 3 then
			return nil
		end
		local a = rim[i]
		local out = vector.cross(rim[i % #rim + 1] - a, g.n)
		if dot(out, middle - a) > 0 then
			out = -out
		end
		poly = clip(poly, function(p)
			return -dot(out, p - a)
		end)
	end
	return if #poly > 2 then poly else nil
end

local function samelook(a, b)
	return abs(a.color.R - b.color.R) < 0.02
		and abs(a.color.G - b.color.G) < 0.02
		and abs(a.color.B - b.color.B) < 0.02
		and a.material == b.material
		and abs(a.clear - b.clear) < 0.03
end

-- "fight" flickers; "same" is two surfaces that look alike; "glass" two see-through ones, which can only swap order.
local function classify(a, b)
	if samelook(a, b) then
		return "same"
	elseif not a.opaque and not b.opaque then
		return "glass"
	end
	return "fight"
end

-- options.limit(shape) = farthest distance it is looked at from. options.area = smallest patch worth reporting.
-- Returns a list of { class, a, b, gap, need, area, at, n }.
function Scan.fights(space, options)
	options = options or {}
	local limit = options.limit or function()
		return 950
	end
	local least = options.area or LEAST
	local found = {}
	local farthest = 0
	for _, s in space.shapes do
		s.limit = limit(s)
		farthest = max(farthest, s.limit)
	end
	local widest = Scan.need(farthest)

	-- The gap this pair needs when `patch` square studs of it can be seen.
	local function enough(a, b, patch)
		return Scan.need(min(a.limit, b.limit, SEEN * sqrt(patch)))
	end
	local function judge(a, b, gap, patch, points, n)
		if patch < least or gap >= enough(a, b, patch) then
			return
		end
		local open = 0
		for _, p in points do
			if not space:covered(p, a, b) and space:visible(p, n) then
				open += 1
			end
		end
		local seen = patch * open / #points
		if open > 0 and seen >= least and gap < enough(a, b, seen) then
			table.insert(found, {
				class = classify(a, b),
				a = a,
				b = b,
				gap = gap,
				need = enough(a, b, seen),
				area = seen,
				at = points[1],
				n = n,
			})
		end
	end

	local function flat(a, b)
		local reach = min(widest, Scan.need(min(a.limit, b.limit)))
		for _, f in a.faces do
			for _, g in b.faces do
				-- only faces looking the same way: of two that touch, each hides behind the other's solid
				if dot(f.n, g.n) > PARALLEL then
					local q = dot(g.n, f.poly[1]) - g.d
					if abs(q) < reach + 0.056 * (a.size + b.size) or dot(f.n, g.n) < 0.999999 then
						local poly = overlap(f, g, reach)
						if poly and dot(f.n, g.n) < 0.999999 then -- tilted: only the strip that is close enough counts
							poly = overlap(f, g, enough(a, b, area(poly, g.n)))
						end
						if poly then
							local patch = area(poly, g.n)
							local middle = centre(poly)
							local gap = abs(dot(g.n, middle) - g.d)
							local points = {}
							local function add(p)
								local above = max(0, -(dot(g.n, p) - g.d)) -- step out to the outer of the two
								table.insert(points, p + g.n * (above + 0.003))
							end
							add(middle)
							for i, p in poly do
								if #poly <= 8 or i % 3 == 0 then
									add(middle + (p - middle) * 0.5)
									add(middle + (p - middle) * 0.92)
								end
							end
							judge(a, b, gap, patch, points, g.n)
						end
					end
				end
			end
		end
	end

	-- Anything round: walk over the surface of the round one and measure how closely the other follows it.
	local function round(a, b)
		if a.kind ~= "egg" and (b.kind == "egg" or a.kind ~= "cylinder") then
			a, b = b, a
		end
		if b.kind == a.kind and b.size < a.size then
			a, b = b, a
		end
		local reach = min(widest, Scan.need(min(a.limit, b.limit)))
		local close, all = {}, 0
		a.points = a.points or Shapes.samples(a, true)
		for _, q in a.points do
			if q.area > 0 then
				local d, n = Shapes.probe(b, q.p)
				if abs(d) < reach and dot(n, q.n) > PARALLEL then
					table.insert(close, { q = q, d = d })
					all += q.area
				end
			end
		end
		if #close == 0 then
			return
		end
		reach = enough(a, b, all)
		local patch, sum, points, normal = 0, 0, {}, nil
		for _, c in close do
			if abs(c.d) < reach then
				patch += c.q.area
				sum += abs(c.d) * c.q.area
				normal = normal or c.q.n
				table.insert(points, c.q.p + c.q.n * (max(0, -c.d) + 0.003))
			end
		end
		if #points > 0 then
			judge(a, b, sum / patch, patch, points, normal)
		end
	end

	space:pairs(widest, function(a, b)
		if #a.faces > 0 and #b.faces > 0 then
			flat(a, b)
		end
		if (a.kind == "egg" or a.kind == "cylinder") or (b.kind == "egg" or b.kind == "cylinder") then
			round(a, b)
		end
	end)
	return found
end

---------------------------------------------------------------- writing on surfaces

local FACE = { Right = 1, Left = 2, Top = 3, Bottom = 4, Back = 5, Front = 6 }
-- Faces with a SurfaceGui, decal or texture that something covers, wholly or in part, within half a stud.
function Scan.screens(space)
	local found = {}
	for _, s in space.shapes do
		for _, child in s.part:GetChildren() do
			if child:IsA("SurfaceGui") or child:IsA("Decal") then
				local f = s.faces[FACE[child.Face.Name]]
				local a, b, d = f.poly[1], f.poly[2], f.poly[4]
				local hidden, by = 0, nil
				for i = 0, 8 do
					for j = 0, 8 do
						local p = a + (b - a) * (0.02 + i * 0.12) + (d - a) * (0.02 + j * 0.12)
						space:near(p - V(1, 1, 1), p + V(1, 1, 1), function(o)
							if o ~= s and Shapes.hit(o, p + f.n * -SCREEN, f.n, SCREEN + 0.5) then
								hidden += 1
								by = o
							end
						end)
					end
				end
				if hidden > 0 then
					table.insert(found, { a = s, b = by, share = hidden / 81 })
				end
			end
		end
	end
	return found
end

---------------------------------------------------------------- pieces that do not meet

-- Groups of parts that touch neither `ground` nor anything standing on it. `slack` is the widest gap that still reads as
-- touching. Returns { { shapes, gap = studs to the nearest thing that does stand, near = that shape } }.
function Scan.loose(space, slack, grounded)
	local shapes = space.shapes
	local settled, queue = {}, {}
	for _, s in shapes do
		if grounded(s) then
			settled[s.index] = true
			table.insert(queue, s)
		end
	end
	local pad = V(slack, slack, slack)
	local function flood(list, seen)
		local group = {}
		while #list > 0 do
			local a = table.remove(list)
			table.insert(group, a)
			space:near(a.lo - pad, a.hi + pad, function(b)
				if not seen[b.index] and Shapes.distance(a, b) <= slack then
					seen[b.index] = true
					table.insert(list, b)
				end
			end)
		end
		return group
	end
	flood(queue, settled)
	local seen, found = table.clone(settled), {}
	for _, s in shapes do
		if not seen[s.index] then
			seen[s.index] = true
			local group = flood({ s }, seen)
			local gap, near = math.huge, nil
			for _, a in group do
				for _, reach in { 1, 4, 12 } do
					local r = V(reach, reach, reach)
					space:near(a.lo - r, a.hi + r, function(b)
						if settled[b.index] then
							local d = Shapes.distance(a, b)
							if d < gap then
								gap, near = d, b
							end
						end
					end)
					if gap < reach then
						break
					end
				end
			end
			table.insert(found, { shapes = group, gap = gap, near = near })
		end
	end
	return found
end

-- Parts nobody can ever see: every point of the surface lies inside other solid parts.
function Scan.buried(space)
	local found = {}
	for _, s in space.shapes do
		local inside = {}
		space:near(s.lo, s.hi, function(o)
			if o ~= s and o.opaque then
				table.insert(inside, o)
			end
		end)
		local hidden = #inside > 0
		for _, q in if hidden then Shapes.samples(s, true) else {} do
			local covered = false
			for _, o in inside do
				if Shapes.contains(o, q.p, 0.001) then
					covered = true
					break
				end
			end
			if not covered then
				hidden = false
				break
			end
		end
		if hidden then
			table.insert(found, s)
		end
	end
	return found
end

function Scan.shapes(...)
	local out = {}
	for _, root in { ... } do
		local function visit(inst)
			if inst:IsA("BasePart") then
				local s = Shapes.of(inst)
				if s then
					table.insert(out, s)
				end
			end
		end
		visit(root)
		for _, d in root:GetDescendants() do
			visit(d)
		end
	end
	return out
end

return Scan
