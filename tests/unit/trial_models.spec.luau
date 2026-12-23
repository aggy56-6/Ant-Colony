-- The fighters of Last Ant Standing, the queens and their swarm in the arena, and what their abilities look like.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local C, RGB = roblox.CFrame, roblox.Color3.fromRGB
local RED, BLUE = RGB(235, 24, 24), RGB(20, 110, 255)

local function finite(model, limit)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local p, s = part.Position, part.Size
			if not (p.Magnitude < limit and s.Magnitude < 200 and s.X > 0 and s.Y > 0 and s.Z > 0) then
				return false, `{part.Name} at {p}, {s}`
			end
		end
	end
	return true
end
local function count(model)
	local n = 0
	for _, d in model:GetDescendants() do
		n += if d:IsA("BasePart") then 1 else 0
	end
	return n
end
-- Every state from start to finish, standing and running, changing abruptly from one to the next.
local function perform(t, Trial, rig, states)
	rig.at = C.new(3, 0, -4)
	for _, state in states do
		for _, speed in { 0, 14 } do
			for i = 0, 8 do
				Trial.pose(rig, state, i / 8 * (rig.time[state] or 1), speed)
				t.ok(finite(rig.model, 60), `{rig.kind} {state} {i} at {speed}`)
			end
		end
	end
end
local COMMON = { "idle", "walk", "attack", "hurt", "cheer", "die", "idle" }

return {
	["every foe has every move, and crowds stay cheap"] = function(t)
		local Trial = Harness.new():shared("Models/Trial")
		for _, kind in { "nipper", "spitter", "brute", "burster", "matriarch" } do
			local rig = Trial.rig(kind, RED)
			perform(t, Trial, rig, COMMON)
			perform(t, Trial, rig, { "windup", "special" })
		end
		t.ok(count(Trial.rig("nipper", RED).model) <= 15)
		perform(t, Trial, Trial.rig("host"), { "idle", "beckon", "wave", "box", "look", "flex", "cheer" })
		local arena = count(Trial.arena())
		t.ok(arena < 720, `the arena has {arena} parts`)
	end,
	["all twenty queens fight, cast and fall, on a ring in their colour that goes out"] = function(t)
		local h = Harness.new()
		local Trial, Queens = h:shared("Models/Trial"), h:shared("Config/Queens")
		for _, def in Queens.list do
			local rig = Trial.queen(def.id, BLUE)
			t.eq(rig.kind, "queen")
			perform(t, Trial, rig, COMMON)
			perform(t, Trial, rig, { "windup", "special", "cast" })
			t.ok(count(rig.model) < 130, `{def.id} has {count(rig.model)} parts`)
			local rings = #rig.parts - #rig.body.parts
			t.eq(rings, 3)
			local ring = rig.parts[#rig.parts]
			Trial.pose(rig, "cast", 0.3, 0)
			t.ok(ring.Position.Y > 0 and (ring.Position - rig.at.Position).Magnitude < 1, "under her")
			-- her hands do something at the strike
			local before = rig.parts[1].CFrame
			Trial.pose(rig, "idle", 0, 0)
			t.ok((before.Position - rig.parts[1].Position).Magnitude > 0.05, `{def.id} casts`)
			Trial.pose(rig, "die", 1, 0)
			t.ok(ring.Position.Y < 0, "out")
		end
	end,
	["a queen in the yard goes on as before while her double fights"] = function(t)
		local h = Harness.new()
		local Trial, Queens = h:shared("Models/Trial"), h:shared("Models/Queens")
		local function frame()
			local rig, out = Queens.build("ember"), {}
			Queens.pose(rig, C.new(), 3.4, out)
			return out
		end
		local before = frame()
		local double = Trial.queen("ember", BLUE)
		Trial.pose(double, "cast", 0.3, 0)
		for i, cf in frame() do
			t.ok((cf.Position - before[i].Position).Magnitude < 1e-4, `part {i}`)
		end
	end,
	["any unit can join the swarm, marked as yours"] = function(t)
		local h = Harness.new()
		local Trial, Units = h:shared("Models/Trial"), h:shared("Config/Units")
		for id, def in Units.byId do
			local rig = Trial.soldier(id, BLUE)
			t.eq(rig.kind, id)
			perform(t, Trial, rig, COMMON)
			t.eq(rig.hover > 0, def.class == "flying")
			local disc = rig.parts[#rig.parts]
			t.ok(math.abs(disc.Position.Y) < 0.3, "its disc stays on the ground")
			t.near(disc.Color.B, BLUE.B, 0.01)
		end
	end,
	["a blow lights up the body, not the disc, and leaves no trace"] = function(t)
		local Trial = Harness.new():shared("Models/Trial")
		local rig = Trial.soldier("soldier", BLUE)
		local first, disc = rig.parts[1], rig.parts[#rig.parts]
		local own = first.Color
		Trial.flash(rig, RGB(255, 255, 255))
		t.near(first.Color.R, 1, 0.01)
		t.near(disc.Color.R, BLUE.R, 0.01)
		Trial.flash(rig, nil)
		t.near(first.Color.R, own.R, 0.01)
	end,
	["warnings and abilities stay where they belong and can be shown again"] = function(t)
		local Trial = Harness.new():shared("Models/Trial")
		local GOLD = RGB(255, 215, 70)
		local pieces = {
			circle = { Trial.circle(9), 10 },
			line = { Trial.line(40, 6), 45 },
			ring = { Trial.ring(16), 18 },
			glob = { Trial.glob(3), 5 },
			spark = { Trial.spark(GOLD), 5 },
			gust = { Trial.gust(28, 22, GOLD), 40 },
			nova = { Trial.nova(13, GOLD), 15 },
			bolt = { Trial.bolt(GOLD), 30 },
			dome = { Trial.dome(5, GOLD), 10 },
			mend = { Trial.mend(13, GOLD), 16 },
			field = { Trial.field(11, GOLD), 14 },
			floor = { Trial.field(58, GOLD), 60 },
			missile = { Trial.missile(1.2, GOLD), 6 },
		}
		for name, one in pieces do
			local piece, reach = one[1], one[2]
			for _ = 1, 2 do
				for i = 0, 20 do
					piece.show(C.new(0, 0, 0), i / 20)
					t.ok(finite(piece.model, reach), `{name} at {i / 20}`)
				end
			end
			t.ok(count(piece.model) <= 50, `{name} has {count(piece.model)} parts`)
			piece.destroy()
			t.eq(piece.model.Parent, nil)
		end
		t.ok(count(Trial.field(4, GOLD).model) <= 6, "eight of these lie there at once")
	end,
}
