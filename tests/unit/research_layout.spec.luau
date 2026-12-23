-- The Instinct Tree has to stay readable: every chamber has a place, and nothing is dug through anything else.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local V2 = roblox.Vector2

local GAP = 6 -- free ground around each chamber and name
local TUNNEL = 14 -- half its width

local function setup()
	local h = Harness.new()
	return h:shared("Config/Research"), h:shared("Config/ResearchLayout")
end

-- the chamber as a circle and its name as a box: { center, radius, left, right, top, bottom }
local function shape(Layout, id)
	local p, r = Layout.places[id], Layout.radius(id)
	return {
		id = id or "the heart",
		at = if id then V2.new(p.x, p.y) else V2.zero,
		r = r,
		half = Layout.LABEL_WIDTH / 2,
		top = r,
		bottom = r + Layout.LABEL_BELOW,
	}
end
local function boxDistance(s, point)
	local x = math.max(math.abs(point.X - s.at.X) - s.half, 0)
	local y = math.max(s.at.Y + s.top - point.Y, point.Y - s.at.Y - s.bottom, 0)
	return math.sqrt(x * x + y * y)
end

return {
	["every instinct has a place, and no place is left over"] = function(t)
		local Research, Layout = setup()
		for _, def in Research.list do
			t.ok(Layout.places[def.id], def.id .. " has no place")
		end
		for id in Layout.places do
			t.ok(Research.byId[id], id .. " is no instinct")
		end
	end,
	["chambers and names keep clear of each other"] = function(t)
		local Research, Layout = setup()
		local problems = {}
		for _, branch in { "Foraging", "Swarm", "Colony" } do
			local shapes = { shape(Layout, nil) }
			for _, def in Research.list do
				if def.branch == branch then
					table.insert(shapes, shape(Layout, def.id))
				end
			end
			for i, a in shapes do
				for j, b in shapes do
					local apart = (a.at - b.at).Magnitude
					if i < j and apart < a.r + b.r + 30 then
						table.insert(problems, `{a.id} and {b.id} touch`)
					elseif i ~= j and a.id ~= "the heart" and boxDistance(a, b.at) < b.r + GAP then
						table.insert(problems, `the name of {a.id} runs into {b.id}`)
					elseif
						i < j
						and i > 1
						and math.abs(a.at.X - b.at.X) < a.half + b.half
						and a.at.Y + a.top < b.at.Y + b.bottom
						and b.at.Y + b.top < a.at.Y + a.bottom
					then
						table.insert(problems, `the names of {a.id} and {b.id} overlap`)
					end
				end
			end
		end
		t.eq(#problems, 0, table.concat(problems, "\n  "))
	end,
	["no tunnel runs through a chamber or a name that is not its own"] = function(t)
		local Research, Layout = setup()
		local problems = {}
		for _, def in Research.list do
			local sources = if #def.requires > 0 then def.requires else { "" }
			for _, from in sources do
				local parent = if from ~= "" then from else nil
				if parent and Research.byId[parent].branch ~= def.branch then
					continue
				end
				local points = Layout.tunnel(def.id, parent)
				t.ok(#points > 5, def.id)
				t.ok(
					(points[#points] - V2.new(Layout.places[def.id].x, Layout.places[def.id].y)).Magnitude
						< 30
				)
				for _, other in Research.list do
					if other.branch ~= def.branch or other == def or other.id == parent then
						continue
					end
					local s = shape(Layout, other.id)
					for _, p in points do
						if (p - s.at).Magnitude < s.r + TUNNEL + GAP or boxDistance(s, p) < TUNNEL then
							table.insert(problems, `the tunnel to {def.id} runs into {other.id}`)
							break
						end
					end
				end
				if parent then
					for _, p in points do
						if p.Magnitude < Layout.HEART + TUNNEL + GAP then
							table.insert(problems, `the tunnel to {def.id} runs into the heart`)
							break
						end
					end
				end
			end
		end
		t.eq(#problems, 0, table.concat(problems, "\n  "))
	end,
}
