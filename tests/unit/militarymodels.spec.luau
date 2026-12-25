local roblox = require("@lune/roblox")
local Harness = require("../harness")
local h = Harness.new()
local Models = h:shared("Models/Buildings")
local Buildings = h:shared("Config/Buildings")
local Palette = h:shared("Config/Palette")
local Game = h:shared("Config/Game")
local Flag = h:shared("Models/Flag")
local Emblems = h:shared("Models/Emblems")
local Kit = h:shared("Models/Kit")
local V, C = roblox.Vector3, roblox.CFrame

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
local foreign = { golden_vault = true, royal_vat = true, grand_archive = true }

local function parts(model)
	local list = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end
-- True half extent along a world axis, following the part's visible shape.
local function reach(part, axis)
	local cf, s = part.CFrame, part.Size / 2
	local x = math.abs(cf.RightVector:Dot(axis)) * s.X
	local y = math.abs(cf.UpVector:Dot(axis)) * s.Y
	local z = math.abs(cf.LookVector:Dot(axis)) * s.Z
	if part:FindFirstChildWhichIsA("SpecialMesh") then
		return math.sqrt(x * x + y * y + z * z)
	elseif part.ClassName == "Part" and part.Shape.Name == "Ball" then
		return s.X
	elseif part.ClassName == "Part" and part.Shape.Name == "Cylinder" then
		return x + math.sqrt(y * y + z * z)
	end
	return x + y + z
end
local function each(fn)
	for _, def in Buildings.list do
		if
			(def.kind == "barracks" or def.kind == "special" or def.kind == "decor") and not foreign[def.id]
		then
			fn(def)
		end
	end
end

return {
	["every barracks, special and decor model fits its budget and footprint"] = function(t)
		local count, problems = 0, {}
		each(function(def)
			count += 1
			t.ok(Models.has(def.id), "no model for " .. def.id)
			local colony = Palette.colony[5]
			local model = Models.build(def.id, colony)
			local list = parts(model)
			local budget = if def.kind == "decor" and not def.prestige then 14 else BUDGET[def.rarity]
			t.ok(#list <= budget, `{def.id}: {#list} parts, budget {budget}`)
			local hw, hd = def.size[1] * Game.TILE / 2, def.size[2] * Game.TILE / 2
			local owned, solid, top = false, false, 0
			for _, p in list do
				t.ok(p.Anchored, def.id .. " has a loose part")
				owned = owned or p.Color == colony
				solid = solid or p.CanCollide
				local base = p.Position.Y - reach(p, V.yAxis)
				top = math.max(top, p.Position.Y + reach(p, V.yAxis))
				local slack = if base < 1 then 0.05 else 4
				for i, half in { hw, hd } do
					local axis = if i == 1 then V.xAxis else V.zAxis
					local far = math.abs(p.Position:Dot(axis)) + reach(p, axis)
					if far > half + slack then
						table.insert(
							problems,
							`{def.id}: part at {p.Position} reaches {far}, limit {half + slack}`
						)
					end
				end
			end
			if def.kind ~= "decor" then
				t.ok(owned, def.id .. " shows no colony colour")
				t.ok(solid, def.id .. " can be walked through")
				t.ok(top <= 52, def.id .. " is too tall")
			end
		end)
		t.ok(#problems == 0, table.concat(problems, "\n"))
		t.eq(count, 72)
		h:assertClean()
	end,
	["emblems stay within eight parts and their size"] = function(t)
		for _, id in Palette.emblems do
			local model = Kit.model(id)
			local list = Emblems.build(model, id, C.new(0, 5, 0), 4, Palette.colony[1])
			t.ok(#list > 0 and #list <= 8, `{id}: {#list} parts`)
			for _, p in list do
				t.ok(math.abs(p.Position.X) + reach(p, V.xAxis) <= 2.3, id .. " is too wide")
				t.ok(math.abs(p.Position.Y - 5) + reach(p, V.yAxis) <= 2.3, id .. " is too tall")
			end
		end
	end,
	["a flag runs up and down its pole, also after being moved"] = function(t)
		local flag = Flag.build(Palette.colony[2], "crown", 14)
		local up = flag.cloth[1].Position.Y
		flag.setRaised(0)
		local down = flag.cloth[1].Position.Y
		t.ok(up - down > 6, "cloth barely moved")
		for _, p in flag.cloth do
			t.ok(p.Position.Y - reach(p, V.yAxis) > 0, "cloth sank into the ground")
		end
		flag.model:PivotTo(C.new(100, 20, -40) * C.Angles(0, math.pi / 2, 0))
		flag.setRaised(1)
		local at = flag.cloth[1].Position
		t.near(at.Y, 20 + up, 0.01)
		t.near(at.X, 100, 1)
		t.ok(at.Z < -40, "cloth did not turn with the pole")
		flag.setRaised(7) -- clamped
		t.near(flag.cloth[1].Position.Y, 20 + up, 0.01)
		local bare = Flag.build(nil, nil, 14)
		t.eq(#bare.cloth, 0)
		bare.setRaised(0.5)
	end,
}
