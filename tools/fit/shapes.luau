-- Solid geometry for the fit scanner: every shape Kit can make as a convex solid with flat faces, support points,
-- signed distances and ray hits. Uses Luau's native vectors.
local V = vector.create
local dot, cross, magnitude, normalize = vector.dot, vector.cross, vector.magnitude, vector.normalize
local abs, sqrt, max, min = math.abs, math.sqrt, math.max, math.min

local Shapes = {}
local CAP_SIDES = 20

local function point(s, x, y, z)
	return s.at + s.x * x + s.y * y + s.z * z
end

local function face(s, corners, normal)
	return { n = normal, d = dot(normal, corners[1]), poly = corners }
end

local function flatFaces(s)
	local X, Y, Z = s.hx, s.hy, s.hz
	local function p(x, y, z)
		return point(s, x * X, y * Y, z * Z)
	end
	if s.kind == "block" then
		return {
			face(s, { p(1, -1, -1), p(1, 1, -1), p(1, 1, 1), p(1, -1, 1) }, s.x),
			face(s, { p(-1, -1, -1), p(-1, 1, -1), p(-1, 1, 1), p(-1, -1, 1) }, -s.x),
			face(s, { p(-1, 1, -1), p(1, 1, -1), p(1, 1, 1), p(-1, 1, 1) }, s.y),
			face(s, { p(-1, -1, -1), p(1, -1, -1), p(1, -1, 1), p(-1, -1, 1) }, -s.y),
			face(s, { p(-1, -1, 1), p(1, -1, 1), p(1, 1, 1), p(-1, 1, 1) }, s.z),
			face(s, { p(-1, -1, -1), p(1, -1, -1), p(1, 1, -1), p(-1, 1, -1) }, -s.z),
		}
	elseif s.kind == "wedge" then -- rises from the front (-Z) to a full back (+Z)
		return {
			face(s, { p(-1, -1, -1), p(1, -1, -1), p(1, -1, 1), p(-1, -1, 1) }, -s.y),
			face(s, { p(-1, -1, 1), p(1, -1, 1), p(1, 1, 1), p(-1, 1, 1) }, s.z),
			face(s, { p(1, -1, -1), p(1, -1, 1), p(1, 1, 1) }, s.x),
			face(s, { p(-1, -1, -1), p(-1, -1, 1), p(-1, 1, 1) }, -s.x),
			face(s, { p(-1, -1, -1), p(1, -1, -1), p(1, 1, 1), p(-1, 1, 1) }, normalize(s.y * Z - s.z * Y)),
		}
	elseif s.kind == "cylinder" then -- lies along X; only the ends are flat
		local out = {}
		for side = -1, 1, 2 do
			local rim = {}
			for i = 1, CAP_SIDES do
				local a = i / CAP_SIDES * 2 * math.pi
				rim[i] = point(s, side * X, math.cos(a) * Y, math.sin(a) * Y)
			end
			table.insert(out, face(s, rim, s.x * side))
		end
		return out
	end
	return {}
end

-- part -> shape, or nil for anything invisible.
function Shapes.of(part)
	if part.Transparency >= 0.995 then
		return nil
	end
	local x, y, z, a, b, c, d, e, f, g, h, i = part.CFrame:GetComponents()
	local size = part.Size
	local kind = "block"
	local at = V(x, y, z)
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local right, up, back = V(a, d, g), V(b, e, h), V(c, f, i)
	local mesh = part:FindFirstChildWhichIsA("SpecialMesh")
	if mesh then
		assert(mesh.MeshType.Name == "Sphere", "the scanner knows no " .. mesh.MeshType.Name .. " mesh")
		kind = "egg"
		hx, hy, hz = hx * mesh.Scale.X, hy * mesh.Scale.Y, hz * mesh.Scale.Z
		at += right * mesh.Offset.X + up * mesh.Offset.Y + back * mesh.Offset.Z
	elseif part.ClassName == "WedgePart" then
		kind = "wedge"
	elseif part.ClassName == "Part" then
		local shape = part.Shape.Name
		if shape == "Ball" then
			kind = "egg"
			hx = min(hx, hy, hz)
			hy, hz = hx, hx
		elseif shape == "Cylinder" then
			kind = "cylinder"
			hy = min(hy, hz)
			hz = hy
		else
			assert(shape == "Block", "the scanner knows no " .. shape .. " part")
		end
	else
		error("the scanner knows no " .. part.ClassName)
	end
	local s = {
		part = part,
		kind = kind,
		at = at,
		x = right,
		y = up,
		z = back,
		hx = hx,
		hy = hy,
		hz = hz,
		color = part.Color,
		material = part.Material.Name,
		clear = part.Transparency,
		opaque = part.Transparency <= 0.02
			and part.Material.Name ~= "Glass"
			and part.Material.Name ~= "ForceField",
	}
	s.faces = flatFaces(s)
	local function reach(r, u, k)
		if kind == "egg" then
			return sqrt((r * hx) ^ 2 + (u * hy) ^ 2 + (k * hz) ^ 2)
		elseif kind == "cylinder" then
			return abs(r) * hx + hy * sqrt(max(0, 1 - r * r))
		end
		return abs(r) * hx + abs(u) * hy + abs(k) * hz
	end
	local half = V(reach(a, b, c), reach(d, e, f), reach(g, h, i))
	s.lo, s.hi = at - half, at + half
	s.size = 2 * max(hx, hy, hz)
	return s
end

-- Farthest point of the solid along a direction.
function Shapes.support(s, dir)
	local a, b, c = dot(s.x, dir), dot(s.y, dir), dot(s.z, dir)
	local X, Y, Z = s.hx, s.hy, s.hz
	if s.kind == "egg" then
		local k = sqrt((a * X) ^ 2 + (b * Y) ^ 2 + (c * Z) ^ 2)
		if k < 1e-9 then
			return s.at
		end
		return point(s, a * X * X / k, b * Y * Y / k, c * Z * Z / k)
	elseif s.kind == "cylinder" then
		local k = sqrt(b * b + c * c)
		local end_ = if a >= 0 then X else -X
		return if k < 1e-9 then point(s, end_, 0, 0) else point(s, end_, b / k * Y, c / k * Y)
	elseif s.kind == "wedge" then
		local side = if a >= 0 then X else -X
		local best, top = nil, -math.huge
		for _, q in { { -Y, -Z }, { -Y, Z }, { Y, Z } } do
			local v = b * q[1] + c * q[2]
			if v > top then
				best, top = q, v
			end
		end
		return point(s, side, best[1], best[2])
	end
	return point(s, if a >= 0 then X else -X, if b >= 0 then Y else -Y, if c >= 0 then Z else -Z)
end

-- Signed distance from the surface (negative inside; close to exact near the surface) and the outward normal there.
function Shapes.probe(s, p)
	local q = p - s.at
	local a, b, c = dot(q, s.x), dot(q, s.y), dot(q, s.z)
	if s.kind == "egg" then
		local X, Y, Z = s.hx, s.hy, s.hz
		local f = sqrt((a / X) ^ 2 + (b / Y) ^ 2 + (c / Z) ^ 2)
		if f < 1e-6 then
			return -min(X, Y, Z), V(0, 1, 0)
		end
		local gx, gy, gz = a / (X * X), b / (Y * Y), c / (Z * Z)
		local g = sqrt(gx * gx + gy * gy + gz * gz)
		return f * (f - 1) / g, (s.x * gx + s.y * gy + s.z * gz) / g
	elseif s.kind == "cylinder" then
		local r = sqrt(b * b + c * c)
		local side, cap = r - s.hy, abs(a) - s.hx
		if side > cap and r > 1e-6 then
			return side, (s.y * b + s.z * c) / r
		end
		return cap, if a >= 0 then s.x else -s.x
	end
	local best, normal = -math.huge, V(0, 1, 0)
	for _, f in s.faces do
		local d = dot(f.n, p) - f.d
		if d > best then
			best, normal = d, f.n
		end
	end
	return best, normal
end

function Shapes.contains(s, p, margin)
	local lo, hi = s.lo, s.hi
	if p.x < lo.x or p.y < lo.y or p.z < lo.z or p.x > hi.x or p.y > hi.y or p.z > hi.z then
		return false
	end
	return Shapes.probe(s, p) <= -margin
end

-- Does the ray meet the solid between 0 and `far`?
function Shapes.hit(s, from, dir, far)
	local q = from - s.at
	if s.kind == "egg" then
		local ox, oy, oz = dot(q, s.x) / s.hx, dot(q, s.y) / s.hy, dot(q, s.z) / s.hz
		local dx, dy, dz = dot(dir, s.x) / s.hx, dot(dir, s.y) / s.hy, dot(dir, s.z) / s.hz
		local a, b, c =
			dx * dx + dy * dy + dz * dz, ox * dx + oy * dy + oz * dz, ox * ox + oy * oy + oz * oz - 1
		local k = b * b - a * c
		if k < 0 then
			return false
		end
		local root = sqrt(k)
		return (-b + root) / a >= 0 and (-b - root) / a <= far
	end
	local t0, t1 = 0, far
	if s.kind == "cylinder" then
		local oy, oz, dy, dz = dot(q, s.y), dot(q, s.z), dot(dir, s.y), dot(dir, s.z)
		local a, b, c = dy * dy + dz * dz, oy * dy + oz * dz, oy * oy + oz * oz - s.hy * s.hy
		if a < 1e-9 then
			if c > 0 then
				return false
			end
		else
			local k = b * b - a * c
			if k < 0 then
				return false
			end
			local root = sqrt(k)
			t0, t1 = max(t0, (-b - root) / a), min(t1, (-b + root) / a)
		end
	end
	for _, f in s.faces do
		local slope, gap = dot(f.n, dir), f.d - dot(f.n, from)
		if abs(slope) < 1e-9 then
			if gap < 0 then
				return false
			end
		elseif slope > 0 then
			t1 = min(t1, gap / slope)
		else
			t0 = max(t0, gap / slope)
		end
		if t0 > t1 then
			return false
		end
	end
	return t0 <= t1
end

-- Points spread over the surface as { p, n, area }.
function Shapes.samples(s, dense)
	local out = {}
	local function add(p, n, area)
		table.insert(out, { p = p, n = n, area = area })
	end
	if s.kind == "egg" then
		local n = if dense then 220 else 60
		local X, Y, Z = s.hx, s.hy, s.hz
		for i = 0, n - 1 do
			local h = 1 - (2 * i + 1) / n
			local r, a = sqrt(1 - h * h), i * 2.399963
			local ux, uy, uz = math.cos(a) * r, h, math.sin(a) * r
			local gx, gy, gz = ux / X, uy / Y, uz / Z
			local g = sqrt(gx * gx + gy * gy + gz * gz)
			add(
				point(s, ux * X, uy * Y, uz * Z),
				(s.x * gx + s.y * gy + s.z * gz) / g,
				4 * math.pi / n * X * Y * Z * g
			)
		end
		return out
	end
	if s.kind == "cylinder" then
		local around, along = 24, if dense then 8 else 3
		for i = 0, around - 1 do
			local a = i / around * 2 * math.pi
			local n = s.y * math.cos(a) + s.z * math.sin(a)
			for j = 1, along do
				local x = ((j - 0.5) / along * 2 - 1) * s.hx
				add(s.at + s.x * x + n * s.hy, n, 4 * math.pi * s.hy * s.hx / around / along)
			end
		end
	end
	for _, f in s.faces do
		local middle = V(0, 0, 0)
		for _, p in f.poly do
			middle += p / #f.poly
		end
		add(middle, f.n, 0)
		for _, p in f.poly do
			for _, k in { 0.5, 0.94 } do
				add(middle + (p - middle) * k, f.n, 0)
			end
		end
	end
	return out
end

---------------------------------------------------------------- distance between two convex solids (GJK)

local function segment(a, b)
	local ab = b - a
	local t = -dot(a, ab) / max(dot(ab, ab), 1e-20)
	if t <= 0 then
		return a, { a }
	elseif t >= 1 then
		return b, { b }
	end
	return a + ab * t, { a, b }
end

local function triangle(a, b, c)
	local n = cross(b - a, c - a)
	local nn = dot(n, n)
	if nn > 1e-14 then
		local inside = dot(cross(b - a, n), a) >= 0
			and dot(cross(c - b, n), b) >= 0
			and dot(cross(a - c, n), c) >= 0
		if inside then
			return n * (dot(a, n) / nn), { a, b, c }
		end
	end
	local best, simplex = segment(a, b)
	for _, e in { { b, c }, { c, a } } do
		local p, s = segment(e[1], e[2])
		if dot(p, p) < dot(best, best) then
			best, simplex = p, s
		end
	end
	return best, simplex
end

local function closest(simplex)
	if #simplex == 1 then
		return simplex[1], simplex
	elseif #simplex == 2 then
		return segment(simplex[1], simplex[2])
	elseif #simplex == 3 then
		return triangle(simplex[1], simplex[2], simplex[3])
	end
	local a, b, c, d = simplex[1], simplex[2], simplex[3], simplex[4]
	local best, kept = nil, nil
	local inside = true
	for _, f in { { a, b, c, d }, { a, c, d, b }, { a, d, b, c }, { b, d, c, a } } do
		local n = cross(f[2] - f[1], f[3] - f[1])
		local here, there = -dot(f[1], n), dot(f[4] - f[1], n)
		if here * there <= 0 then
			inside = false
			local p, s = triangle(f[1], f[2], f[3])
			if not best or dot(p, p) < dot(best, best) then
				best, kept = p, s
			end
		end
	end
	if inside or not best then
		return V(0, 0, 0), simplex
	end
	return best, kept
end

-- 0 when they touch or overlap.
function Shapes.distance(a, b)
	local v = a.at - b.at
	if dot(v, v) < 1e-12 then
		return 0
	end
	local simplex = {}
	for _ = 1, 40 do
		local w = Shapes.support(a, -v) - Shapes.support(b, v)
		if dot(v, v) - dot(v, w) <= 1e-5 * max(1e-3, dot(v, v)) then
			break
		end
		table.insert(simplex, w)
		v, simplex = closest(simplex)
		if #simplex == 4 or dot(v, v) < 1e-8 then
			return 0
		end
	end
	return magnitude(v)
end

return Shapes
