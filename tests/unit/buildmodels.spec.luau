-- Every forager and chamber model builds, respects its part budget and stays on its own land.
local Harness = require("../harness")
local h = Harness.new({ project = true })
local client = h:env("client", h:join("Artist", 1))
local BuildingModels = h:shared("Models/Buildings", client)
local Buildings = h:shared("Config/Buildings", client)
local Game = h:shared("Config/Game", client)
local colony = h:shared("Config/Palette", client).colony[2]

local BUDGET = {
	Common = 28,
	Uncommon = 28,
	Rare = 45,
	Epic = 45,
	Legendary = 60,
	Mythic = 60,
	Secret = 85,
	Divine = 85,
	Titan = 85,
}

local AFLOAT = { Bob = true, Orbit = true, Float = true } -- the client keeps these in the air

-- Half-extents of a part along the world axes, exact for its shape.
local function extents(part)
	local cf, half = part.CFrame, part.Size / 2
	local r, u, l = cf.RightVector * half.X, cf.UpVector * half.Y, cf.LookVector * half.Z
	local function along(axis)
		local x, y, z = math.abs(r[axis]), math.abs(u[axis]), math.abs(l[axis])
		if part.ClassName == "WedgePart" then
			return x + y + z
		elseif part:FindFirstChildWhichIsA("SpecialMesh") or part.Shape.Name == "Ball" then
			return math.sqrt(x * x + y * y + z * z)
		elseif part.Shape.Name == "Cylinder" then
			return x + math.sqrt(y * y + z * z)
		end
		return x + y + z
	end
	return { X = along("X"), Y = along("Y"), Z = along("Z") }
end

local function check(t, def)
	local model = BuildingModels.build(def.id, colony)
	local parts, colonyParts = {}, 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, { part = part, p = part.Position, e = extents(part) })
			colonyParts += if part.Color == colony then 1 else 0
		end
	end
	local budget = BUDGET[def.rarity]
	t.ok(#parts > 10 and #parts <= budget, `{def.id}: {#parts} parts, budget {budget}`)
	t.ok(colonyParts > 0, def.id .. " has no colony colour")

	local w, d = def.size[1] * Game.TILE / 2, def.size[2] * Game.TILE / 2
	local settled, queue = {}, {}
	for i, a in parts do
		local low = a.p.Y - a.e.Y
		t.ok(low >= -1.01, `{def.id}: {a.part.Name} #{i} reaches y={low}`)
		if low < 2 then
			local x, z = math.abs(a.p.X) + a.e.X, math.abs(a.p.Z) + a.e.Z
			t.ok(x <= w + 0.01 and z <= d + 0.01, `{def.id}: #{i} at {a.p} leaves the footprint ({x}, {z})`)
		end
		if low < 0.6 then
			settled[i] = true
			table.insert(queue, a)
		end
	end
	-- everything else must touch something that stands on the ground
	while #queue > 0 do
		local a = table.remove(queue)
		for i, b in parts do
			if
				not settled[i]
				and math.abs(a.p.X - b.p.X) <= a.e.X + b.e.X + 0.3
				and math.abs(a.p.Y - b.p.Y) <= a.e.Y + b.e.Y + 0.3
				and math.abs(a.p.Z - b.p.Z) <= a.e.Z + b.e.Z + 0.3
			then
				settled[i] = true
				table.insert(queue, b)
			end
		end
	end
	for i, a in parts do
		t.ok(settled[i] or AFLOAT[a.part.Name], `{def.id}: {a.part.Name} #{i} floats at {a.p}`)
	end
end

local tests = {}
for _, def in Buildings.list do
	if def.kind == "forager" or def.kind == "chamber" or def.material then
		tests["building model " .. def.id] = function(t)
			t.ok(BuildingModels.has(def.id), "no builder")
			check(t, def)
		end
	end
end
return tests
