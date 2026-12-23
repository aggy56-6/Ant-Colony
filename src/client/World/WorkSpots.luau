--!strict
-- Where ants can work at a building: read off its model once per building id, in the building's own space. Every spot and
-- every way between two of them is ground with nothing standing on it, inside the footprint and away from the others.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Buildings = require(Shared.Config.Buildings)
local Game = require(Shared.Config.Game)

export type Way = {
	path: { Vector3 }, -- from where it works to where it carries things; one point for those that stay
	length: number,
	yaw: number, -- facing the building at the first point
	turn: number, -- and at the last
}

local CELL = 0.5
local HEIGHTS = { 0.75, 1.1, 1.45 } -- an ant's body is in the way of anything found at one of these
local STEP = 0.7 -- what is lower than this is walked over
local GROUND = 0.26
local ROOM = 0.8 -- studs from an ant's middle to anything beside it
local APART = 1.9 -- and to the next ant's way
local BRUSH = 0.6 -- share of that room which will do on the way
local LEAST, MOST = 1.8, 6.5 -- studs a load is carried
local MOST_DRAWN = 10
local TRIES = { 1, 0.85, 0.7, 0.5, 0.3 } -- how strictly room is kept when a crowded building leaves little
local cache: { [string]: { Way } } = {}
local WorkSpots = {}

local function inside(part: BasePart, x: number, y: number, z: number): boolean
	local p, half = part.CFrame:PointToObjectSpace(Vector3.new(x, y, z)), part.Size / 2
	local round = #part:GetChildren() > 0 and part:FindFirstChildWhichIsA("SpecialMesh") :: any ~= nil
	if part:IsA("Part") and not round then
		local shape = (part :: Part).Shape
		if shape == Enum.PartType.Cylinder then
			return math.abs(p.X) < half.X and p.Y * p.Y + p.Z * p.Z < half.Y * half.Y
		end
		round = shape == Enum.PartType.Ball
	end
	if round then
		return (p.X / half.X) ^ 2 + (p.Y / half.Y) ^ 2 + (p.Z / half.Z) ^ 2 < 1
	end
	return math.abs(p.X) < half.X and math.abs(p.Y) < half.Y and math.abs(p.Z) < half.Z
end

type Field = { nx: number, nz: number, room: { number }, floor: { number }, inX: { number }, inZ: { number } }

-- For every cell the distance to the nearest obstacle or edge, where that obstacle is, and how high the ground is.
local function survey(model: Model, w: number, d: number): Field
	local nx, nz = math.round(w / CELL), math.round(d / CELL)
	local solid: { boolean }, floor: { number } = table.create(nx * nz, false), table.create(nx * nz, GROUND)
	for _, item in model:GetDescendants() do
		if not item:IsA("BasePart") or item.Name == "Bob" then
			continue
		end
		local part = item :: BasePart
		local cf, s = part.CFrame, part.Size / 2
		local at = cf.Position
		local function reach(axis: string): number
			return math.abs((cf.RightVector :: any)[axis]) * s.X
				+ math.abs((cf.UpVector :: any)[axis]) * s.Y
				+ math.abs((cf.LookVector :: any)[axis]) * s.Z
		end
		local rx, ry, rz = reach("X"), reach("Y"), reach("Z")
		if at.Y - ry > HEIGHTS[#HEIGHTS] or at.Y + ry < GROUND then
			continue
		end
		local low = at.Y + ry <= STEP
		for ix = math.max(0, (at.X - rx + w / 2) // CELL), math.min(nx - 1, (at.X + rx + w / 2) // CELL) do
			for iz = math.max(0, (at.Z - rz + d / 2) // CELL), math.min(nz - 1, (at.Z + rz + d / 2) // CELL) do
				local x, z = (ix + 0.5) * CELL - w / 2, (iz + 0.5) * CELL - d / 2
				local i = ix * nz + iz + 1
				if low then
					if inside(part, x, at.Y, z) then
						floor[i] = math.max(floor[i], at.Y + ry)
					end
				elseif not solid[i] then
					for _, y in HEIGHTS do
						if inside(part, x, y, z) then
							solid[i] = true
							break
						end
					end
				end
			end
		end
	end
	-- two sweeps that hand on the nearest obstacle from neighbour to neighbour
	local near: { number } = table.create(nx * nz, 0)
	local function ask(ix: number, iz: number, dx: number, dz: number)
		local ox, oz = ix + dx, iz + dz
		if ox < 0 or oz < 0 or ox >= nx or oz >= nz then
			return
		end
		local i, from = ix * nz + iz + 1, near[ox * nz + oz + 1]
		if from == 0 then
			return
		end
		local now = near[i]
		local function far(of: number): number
			return ((of - 1) // nz - ix) ^ 2 + ((of - 1) % nz - iz) ^ 2
		end
		if now == 0 or far(from) < far(now) then
			near[i] = from
		end
	end
	for i, wall in solid do
		near[i] = if wall then i else 0
	end
	for ix = 0, nx - 1 do
		for iz = 0, nz - 1 do
			ask(ix, iz, -1, 0)
			ask(ix, iz, -1, -1)
			ask(ix, iz, -1, 1)
			ask(ix, iz, 0, -1)
		end
		for iz = nz - 1, 0, -1 do
			ask(ix, iz, 0, 1)
		end
	end
	for ix = nx - 1, 0, -1 do
		for iz = nz - 1, 0, -1 do
			ask(ix, iz, 1, 0)
			ask(ix, iz, 1, 1)
			ask(ix, iz, 1, -1)
			ask(ix, iz, 0, 1)
		end
		for iz = 0, nz - 1 do
			ask(ix, iz, 0, -1)
		end
	end
	local field: Field = { nx = nx, nz = nz, room = {}, floor = floor, inX = {}, inZ = {} }
	for ix = 0, nx - 1 do
		for iz = 0, nz - 1 do
			local i = ix * nz + iz + 1
			local edge = (math.min(ix, iz, nx - 1 - ix, nz - 1 - iz) + 0.5) * CELL
			local to = near[i]
			local bx, bz = nx / 2, nz / 2
			if to > 0 then
				bx, bz = (to - 1) // nz, (to - 1) % nz
				edge = math.min(edge, (math.sqrt((bx - ix) ^ 2 + (bz - iz) ^ 2) - 0.5) * CELL)
			end
			field.room[i] = edge
			field.inX[i], field.inZ[i] = (bx + 0.5) * CELL - w / 2, (bz + 0.5) * CELL - d / 2
		end
	end
	return field
end

-- Distance from a point to a way.
local function gap(px: number, pz: number, path: { Vector3 }): number
	local least = math.huge
	for i = 1, math.max(1, #path - 1) do
		local a, b = path[i], path[i + 1] or path[i]
		local dx, dz = b.X - a.X, b.Z - a.Z
		local long = dx * dx + dz * dz
		local k = if long > 0 then math.clamp(((px - a.X) * dx + (pz - a.Z) * dz) / long, 0, 1) else 0
		least = math.min(least, (px - a.X - dx * k) ^ 2 + (pz - a.Z - dz * k) ^ 2)
	end
	return math.sqrt(least)
end

-- `count` ways, the first of them at the front where they are seen first. Every other ant carries.
function WorkSpots.find(model: Model, w: number, d: number, count: number): { Way }
	local f = survey(model, w, d)
	local nx, nz = f.nx, f.nz
	local ways: { Way } = {}
	local alone: { number } = table.create(nx * nz, math.huge) -- distance to the nearest way so far
	local function place(i: number): Vector3
		return Vector3.new(
			((i - 1) // nz + 0.5) * CELL - w / 2,
			f.floor[i],
			((i - 1) % nz + 0.5) * CELL - d / 2
		)
	end
	local function facing(i: number): number
		local at = place(i)
		return math.atan2(at.X - f.inX[i], at.Z - f.inZ[i])
	end
	local function roomy(i: number, strict: number): boolean
		return f.room[i] >= ROOM * strict and alone[i] >= APART * strict
	end
	-- Is the straight line between two cells wide enough?
	local function straight(a: number, b: number, strict: number): boolean
		local ax, az, bx, bz = (a - 1) // nz, (a - 1) % nz, (b - 1) // nz, (b - 1) % nz
		local steps = math.max(math.abs(bx - ax), math.abs(bz - az)) * 2
		for s = 1, steps do
			local i = math.round(ax + (bx - ax) * s / steps) * nz + math.round(az + (bz - az) * s / steps) + 1
			if f.room[i] < ROOM * strict or alone[i] < APART * strict then
				return false
			end
		end
		return true
	end
	-- The furthest roomy cell a load can be walked to, and the corners on the way.
	local function haul(from: number, strict: number): { number }
		local before: { [number]: number } = { [from] = from }
		local list, steps = { from }, { [from] = 0 }
		local best, at = LEAST / CELL, from
		local head = 1
		while list[head] do
			local i = list[head]
			head += 1
			local far = steps[i]
			if far > best and roomy(i, strict) then
				best, at = far, i
			end
			local ix, iz = (i - 1) // nz, (i - 1) % nz
			for _, go in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local ox, oz = ix + go[1], iz + go[2]
				local j = ox * nz + oz + 1
				if
					ox >= 0
					and oz >= 0
					and ox < nx
					and oz < nz
					and not before[j]
					and far < MOST / CELL
					and roomy(j, strict * BRUSH)
				then
					before[j], steps[j] = i, far + 1
					table.insert(list, j)
				end
			end
		end
		local back = { at }
		while back[#back] ~= from do
			local corner = back[#back]
			local nextTo = before[corner]
			while nextTo ~= from and straight(corner, before[nextTo], strict * BRUSH) do
				nextTo = before[nextTo]
			end
			table.insert(back, nextTo)
		end
		local path = {}
		for i = #back, 1, -1 do
			table.insert(path, back[i])
		end
		return path
	end
	for n = 1, count do
		local carries = n % 2 == 1
		local cells: { number }? = nil
		for _, strict in TRIES do
			local best, from = -math.huge, 0
			for i = 1, nx * nz do
				if roomy(i, strict) then
					-- close to the building, away from the others, rather at the front
					local score = math.min(alone[i], 6) * 0.35
						- f.room[i] * 0.8
						- place(i).Z / d * (if n == 1 then 5 else 1)
					if score > best then
						best, from = score, i
					end
				end
			end
			if from > 0 then
				local found = if carries then haul(from, strict) else { from }
				cells = cells or found -- somewhere to stand, should no try give room to walk
				if not carries or #found > 1 then
					cells = found
					break
				end
			end
		end
		if not cells then
			continue
		end
		local way: Way = { path = {}, length = 0, yaw = facing(cells[1]), turn = facing(cells[#cells]) }
		for i, cell in cells do
			way.path[i] = place(cell)
			if i > 1 then
				way.length += (way.path[i] - way.path[i - 1]).Magnitude
			end
		end
		table.insert(ways, way)
		for i in alone do
			local at = place(i)
			alone[i] = math.min(alone[i], gap(at.X, at.Z, way.path))
		end
	end
	return ways
end

-- How many of its workers are ever drawn at a building: everyone at the smallest, and a few more for every rarity
-- after that. The rest are inside; the yard could not show them all.
function WorkSpots.places(jobs: number): number
	return math.min(jobs, 3 + (jobs - 1) // 7, MOST_DRAWN)
end

-- One way for each ant that is drawn there.
function WorkSpots.of(id: string, model: Model): { Way }
	local ways = cache[id]
	if not ways then
		local def = Buildings.get(id)
		ways = WorkSpots.find(
			model,
			def.size[1] * Game.TILE,
			def.size[2] * Game.TILE,
			WorkSpots.places(def.jobs or 0)
		)
		cache[id] = ways
	end
	return ways
end
return WorkSpots
