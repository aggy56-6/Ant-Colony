local Harness = require("../harness")

-- The yard is slow to build and never changes, so every case shares one.
local h = Harness.new()
local env = h:env("server")
local V = env.genv.Vector3
local Yard = h:shared("Models/World")
local Layout = Yard.Layout
local Territories = h:shared("Config/Territories")
local Events = h:shared("Config/Events")
local root = env.genv.Instance.new("Folder")
Yard.build(root)

local function parts(inst)
	local list = {}
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

-- Shortest distance from a point to a part's collision shape.
local function gap(p, point)
	local q = p.CFrame:PointToObjectSpace(point)
	local s = p.Size / 2
	local shape = if p.ClassName == "Part" then p.Shape.Name else "Block"
	if shape == "Ball" then
		return math.max(q.Magnitude - s.X, 0)
	elseif shape == "Cylinder" then
		return V.new(math.max(math.abs(q.X) - s.X, 0), math.max(V.new(0, q.Y, q.Z).Magnitude - s.Y, 0), 0).Magnitude
	end
	return V.new(
		math.max(math.abs(q.X) - s.X, 0),
		math.max(math.abs(q.Y) - s.Y, 0),
		math.max(math.abs(q.Z) - s.Z, 0)
	).Magnitude
end

-- Does the part come within `half` of the walk from a to b, below head height?
local function crosses(p, a, b, half)
	if gap(p, a:Lerp(b, 0.5)) > (b - a).Magnitude / 2 + half + 8 then
		return false
	end
	local steps = math.ceil((b - a).Magnitude / 3)
	for i = 0, steps do
		for _, y in { 1, 5 } do
			if gap(p, a:Lerp(b, i / steps) + V.new(0, y, 0)) < half then
				return true
			end
		end
	end
	return false
end

-- Low, flat ground is there to be stood on: how high its top is, or nil for anything else.
local function stepOf(p)
	local cylinder = p.ClassName == "Part" and p.Shape.Name == "Cylinder"
	local up, tall = p.CFrame.UpVector, p.Size.Y
	if cylinder then
		up, tall = p.CFrame.RightVector, p.Size.X
	end
	local top = p.Position.Y + tall / 2
	return if math.abs(up.Y) > 0.99 and math.abs(top) < 0.7 then top else nil
end

local function colliders()
	local list = {}
	for _, p in parts(root) do
		if p.CanCollide and p.Name ~= "Wall" and not stepOf(p) then
			table.insert(list, p)
		end
	end
	return list
end

return {
	["feet stand on the ground that is seen"] = function(t)
		for _, p in parts(root) do
			local cylinder = p.ClassName == "Part" and p.Shape.Name == "Cylinder"
			local wide = if cylinder then p.Size.Y else math.min(p.Size.X, p.Size.Z)
			-- `Fine` parts are plants to wade through, and vanish in low detail
			if wide >= 14 and stepOf(p) and p.Parent.Name ~= "Fine" then
				local name = `{p.Parent.Name}.{p.Name} {p.Size} at {p.Position}`
				if p.Transparency == 1 then
					t.ok(not p.CanCollide, "an invisible floor: " .. name)
				elseif p.Transparency == 0 and p.Position.Magnitude < 1500 then
					t.ok(p.CanCollide, "nothing to stand on: " .. name)
				end
			end
		end
	end,
	["part budgets hold"] = function(t)
		local total = #parts(root)
		t.ok(total <= 10000, "yard has " .. total .. " parts")
		for _, def in Territories.list do
			if def.kind ~= "Home" then
				local count = #parts(root:FindFirstChild(def.id))
				local most = if def.kind == "Picnic" then 220 else 170
				t.ok(count > 25 and count <= most, `{def.id} has {count} parts`)
			end
		end
	end,
	["what low detail can drop is only decoration"] = function(t)
		local dropped = 0
		for _, layer in root:GetChildren() do
			local fine = layer:FindFirstChild("Fine")
			for _, p in if fine then parts(fine) else {} do
				dropped += 1
				t.ok(
					not p.CanCollide and not p.CanTouch and not p.CanQuery,
					`{layer.Name} fine part at {p.Position}`
				)
			end
		end
		t.ok(dropped > 2000, dropped .. " parts can be dropped")
	end,
	["every part is anchored and within engine limits"] = function(t)
		for _, p in parts(root) do
			t.ok(p.Anchored, p.Name)
			local s = p.Size
			t.ok(math.max(s.X, s.Y, s.Z) <= 2048 and math.min(s.X, s.Y, s.Z) >= 0.05, tostring(s))
		end
	end,
	["lanes, arenas and plots are free of colliders"] = function(t)
		local solid = colliders()
		t.ok(#solid > 200, "there are solid props to check")
		for _, p in solid do
			for _, lane in Layout.lanes do
				t.ok(
					not crosses(p, lane.a, lane.b, 2.5),
					`{p.Parent.Name}.{p.Name} at {p.Position} blocks the lane {lane.a} to {lane.b}`
				)
			end
			local reach = V.new(p.Size.X, 0, p.Size.Z).Magnitude / 2
			if Layout.inPlot(p.Position, reach) then -- near one: go round its edge
				for i = 0, 40 do
					for _, at in { { i / 40, 0 }, { i / 40, 1 }, { 0, i / 40 }, { 1, i / 40 } } do
						local edge = p.CFrame * V.new((at[1] - 0.5) * p.Size.X, 0, (at[2] - 0.5) * p.Size.Z)
						t.ok(
							not Layout.inPlot(edge, 0),
							`{p.Parent.Name} at {p.Position} reaches into a plot`
						)
					end
				end
				t.ok(not Layout.inPlot(p.Position, 0), `{p.Parent.Name} at {p.Position} stands in a plot`)
			end
			for _, def in Territories.list do
				if def.kind ~= "Home" then
					local clear = def.radius * 0.72 -- units take posts within 0.7 of the radius
					t.ok(
						gap(p, def.position + V.new(0, 3, 0)) > clear,
						`{p.Parent.Name} at {p.Position} stands inside {def.id}`
					)
				end
			end
		end
	end,
	["termite camps have room"] = function(t)
		for sector = 1, 6 do
			local at = Layout.polar((sector + Events.outpost.angle - 1) * 60, Events.outpost.distance)
			for _, p in parts(root) do
				local top = p.Position.Y + p.Size.Magnitude / 2
				if top > 2 and p.Size.Magnitude < 600 then
					t.ok((p.Position - at).Magnitude > Events.outpost.radius, `{p.Parent.Name} is in the way`)
				end
			end
		end
	end,
	["there is ground under every place units and players go"] = function(t)
		local ground = {}
		for _, p in parts(root) do
			if p.CanCollide and stepOf(p) then
				table.insert(ground, p)
			end
		end
		local function stand(at, name)
			local top = -math.huge
			for _, p in ground do
				if gap(p, V.new(at.X, p.Position.Y, at.Z)) == 0 then
					top = math.max(top, stepOf(p))
				end
			end
			t.ok(top > -0.5, `{name}: ground at {top}`)
		end
		local edge = Layout.YARD - 20
		for x = -4, 4 do
			for z = -4, 4 do
				stand(V.new(x * edge / 4, 0, z * edge / 4), `{x},{z}`)
			end
		end
		stand(Territories.MARKET.Position, "market")
		for _, def in Territories.list do
			t.ok(math.max(math.abs(def.position.X), math.abs(def.position.Z)) < Layout.YARD - 60, def.id)
			stand(def.position, def.id)
		end
	end,
	["market has its stalls, boards and moth"] = function(t)
		local market = root.Market
		local screens = {}
		for _, d in market:GetDescendants() do
			if d.ClassName == "ProximityPrompt" then
				screens[d:GetAttribute("Screen")] = d.Parent
			end
		end
		for _, name in { "shop", "sell", "nightMarket", "queens" } do
			local anchor = t.ok(screens[name], "prompt for " .. name)
			t.ok((anchor.Position - Territories.MARKET.Position).Magnitude < Layout.MARKET_RADIUS, name)
			t.eq(anchor.Name, "Stall_" .. name)
		end
		t.ok(market:FindFirstChild("Moth"))
		for _, name in { "PriceBoard", "LeaderBoard" } do
			local board = t.ok(market:FindFirstChild(name), name)
			-- the written face looks out at the visitors
			local middle = (Territories.MARKET * h:shared("Config/Kiosks").MIDDLE).Position
			local to = (middle - board.Position) * V.new(1, 0, 1)
			t.ok(board.CFrame.LookVector:Dot(to.Unit) > 0.9, name .. " faces the clearing")
		end
	end,
	["the yard grows the same everywhere"] = function(t)
		local a, b = Yard.market(), Yard.market()
		local pa, pb = parts(a), parts(b)
		t.eq(#pa, #pb)
		for i, p in pa do
			t.ok((p.Position - pb[i].Position).Magnitude < 1e-4 and p.Color == pb[i].Color)
		end
	end,
	["every event has a sky"] = function(t)
		local Sky = h:shared("Models/World/Sky")
		for _, event in Events.list do
			t.ok(Sky[event.sky], event.sky)
		end
	end,
	["territory frames point outward and flags stand near their ring"] = function(t)
		for _, def in Territories.list do
			local frame = Layout.frame(def)
			if def.kind ~= "Picnic" then
				t.ok(frame.LookVector:Dot(def.position.Unit) > 0.999, def.id)
			end
			local foot, height = Layout.flag(def)
			t.ok(height > 10 and (foot.Position - def.position).Magnitude < 125, def.id)
			t.ok(def.kind ~= "Home" or not Layout.inPlot(foot.Position, 3), "home flag clear of buildings")
		end
	end,
}
