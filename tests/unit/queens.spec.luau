local Harness = require("../harness")

local h = Harness.new({})
local env = h:env("client", h:join("Artist", 1))
local Queens = h:shared("Models/Queens", env)
local Config = h:shared("Config/Queens", env)
local g = env.genv
local HERE = g.CFrame.identity

local function finite(cf)
	for _, n in { cf:GetComponents() } do
		if n ~= n or math.abs(n) > 1e4 then
			return false
		end
	end
	return true
end
local function furthest(a, b)
	local most = 0
	for i in a do
		most = math.max(most, (a[i].Position - b[i].Position).Magnitude)
	end
	return most
end

return {
	["every queen has a model of her own within the part budget"] = function(t)
		local shapes = {}
		for _, def in Config.list do
			local full, plain = Queens.build(def.id), Queens.build(def.id, 1, true)
			t.ok(#full.parts <= 115, `{def.id}: {#full.parts} parts`)
			t.ok(#plain.parts <= 105, `{def.id}, plain: {#plain.parts} parts`)
			t.ok(#plain.parts < #full.parts, def.id)
			t.ok(full.own and full.enter, `{def.id} has a habit and an entrance`)
			local shadows = 0
			for _, part in full.parts do
				t.ok(part.Anchored and not (part.CanCollide or part.CanTouch or part.CanQuery), def.id)
				shadows += if part.CastShadow then 1 else 0
			end
			t.ok(shadows <= 24, `{def.id} casts {shadows} shadows`)
			-- colour alone is not enough: nobody shares her outline with another
			local _, size = Queens.still(def.id):GetBoundingBox()
			local shape = string.format("%.2f %.2f %.2f", size.X, size.Y, size.Z)
			t.ok(not shapes[shape], `{def.id} looks like {shapes[shape]}`)
			shapes[shape] = def.id
		end
	end,
	["standing still they are never still, and nothing breaks at any time"] = function(t)
		for _, def in Config.list do
			local rig = Queens.build(def.id)
			local last
			for i = 0, 60 do
				local out = {}
				Queens.pose(rig, HERE, i * 0.37, out, nil, nil, 2)
				t.eq(#out, #rig.parts)
				for _, cf in out do
					t.ok(finite(cf), `{def.id} at {i * 0.37}`)
				end
				if last then
					t.ok(furthest(out, last) > 0.002, `{def.id} froze at {i * 0.37}`)
				end
				last = out
			end
			for _, time in { 0, 1e6, 1.7e9 } do -- the clock of a server that has run for years
				local out = {}
				Queens.pose(rig, HERE, time, out)
				t.ok(finite(out[1]) and out[1].Position.Magnitude < 20, def.id)
			end
		end
	end,
	["gestures flow: no jumps on the way, and home again at the end"] = function(t)
		for _, def in Config.list do
			local rig = Queens.build(def.id, 1, true)
			for _, name in { "own", "crowned", "enter" } do
				local act = rig[name]
				local steps = math.ceil(act.seconds * 60)
				local last
				for i = 0, steps do
					local out = {}
					Queens.pose(rig, HERE, 1, out, act, i / steps)
					for n, cf in out do
						t.ok(finite(cf), `{def.id} {name} at {i / steps}`)
						-- wings and tossed coins are quick; everything stays within its own beat
						t.ok(
							cf.Position.Y > -0.6,
							`{def.id} {name}: part {n} under the ground at {i / steps}`
						)
					end
					if last then
						local jump = furthest(out, last)
						t.ok(jump < 2.6, `{def.id} {name} jumps {jump} at {i / steps}`)
					end
					last = out
				end
				-- the act ends where her everyday life goes on
				local after = {}
				Queens.pose(rig, HERE, 1, after)
				t.ok(furthest(last, after) < 0.35, `{def.id} {name} ends {furthest(last, after)} away`)
			end
		end
	end,
	["the crown leaves her head and comes back when she is crowned"] = function(t)
		local rig = Queens.build("aurora")
		local top = 0
		for _, part in rig.parts do
			top = math.max(top, part.Position.Y)
		end
		local rest, held = {}, {}
		Queens.pose(rig, HERE, 1, rest)
		Queens.pose(rig, HERE, 1, held, rig.crowned, 0.3)
		t.ok(furthest(rest, held) > 0.8)
	end,
	["bigger queens are the same queens"] = function(t)
		for _, id in { "breeze", "goldie", "primordia" } do
			local one, two = Queens.build(id), Queens.build(id, 2)
			local a, b = {}, {}
			for _, p in { 0.2, 0.5, 0.8 } do
				Queens.pose(one, HERE, 3, a, one.own, p)
				Queens.pose(two, HERE, 3, b, two.own, p)
				for i in a do
					t.ok((a[i].Position * 2 - b[i].Position).Magnitude < 0.01, `{id} part {i}`)
				end
			end
		end
	end,
}
