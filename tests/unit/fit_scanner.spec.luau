-- The fit scanner itself: known flicker is found, known clean pairs stay silent, distances and hiding are right.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local Scan = require("../../tools/fit/scan")
local Shapes = require("../../tools/fit/shapes")
local h = Harness.new()
local Kit = h:shared("Models/Kit")
local V, C, A = roblox.Vector3.new, roblox.CFrame.new, roblox.CFrame.Angles
local RED, BLUE = { color = Kit.rgb(220, 30, 30) }, { color = Kit.rgb(30, 30, 220) }

-- Builds with `fn(model)` and returns what is found, seen from `far` studs, everything turned by `turn`.
local function look(fn, far, turn)
	local m = Kit.model("Case")
	fn(m)
	if turn then
		m:PivotTo(C(200, 30, -90) * turn)
	end
	local space = Scan.space(Scan.shapes(m))
	return Scan.fights(space, {
		limit = function()
			return far or 200
		end,
	}), space
end
local TURN = A(0.4, 1.1, -0.7)

local flicker = {
	["two blocks with one top"] = function(m)
		Kit.block(m, C(0, 0, 0), V(4, 2, 4), RED)
		Kit.block(m, C(1, 0, 1), V(4, 2, 4), BLUE)
	end,
	["a plate a hair above a floor"] = function(m)
		Kit.block(m, C(0, 0, 0), V(20, 2, 20), RED)
		Kit.block(m, C(0, 0.504, 0), V(4, 1, 4), BLUE)
	end,
	["a plate a hair below a floor's top, coplanar at the side"] = function(m)
		Kit.block(m, C(0, 0, 0), V(6, 2, 6), RED)
		Kit.block(m, C(2.001, 0.4, 0), V(2, 1, 2), BLUE)
	end,
	["a block turned about the shared normal"] = function(m)
		Kit.block(m, C(0, 0, 0), V(6, 2, 6), RED)
		Kit.block(m, C(0, 0, 0) * A(0, 0.6, 0), V(5, 2, 5), BLUE)
	end,
	["a slope laid along a wedge"] = function(m)
		Kit.wedge(m, C(0, 0, 0), V(4, 4, 4), RED)
		Kit.wedge(m, C(1, 0, 0), V(4, 4, 4), BLUE)
	end,
	["cylinder caps at one height"] = function(m)
		Kit.cylinder(m, C(0, 0, 0), 2, 6, RED)
		Kit.cylinder(m, C(0, 0, 0), 2, 4, BLUE)
	end,
	["a sleeve as wide as its pole"] = function(m)
		Kit.cylinder(m, C(0, 0, 0), 10, 2, RED)
		Kit.cylinder(m, C(0, 1, 0), 3, 2.004, BLUE)
	end,
	["two eggs of nearly one size"] = function(m)
		Kit.egg(m, C(0, 0, 0), V(4, 3, 4), RED)
		Kit.egg(m, C(0, 0, 0), V(4.004, 3.004, 4), BLUE)
	end,
	["an egg just breaking a wall"] = function(m)
		Kit.block(m, C(0, 0, 0), V(30, 30, 4), RED)
		Kit.egg(m, C(0, 0, -1.5), V(20, 20, 1.004), BLUE)
	end,
	["glass on a wall"] = function(m)
		Kit.block(m, C(0, 0, 0), V(6, 6, 2), RED)
		Kit.block(m, C(0, 0, 0), V(3, 3, 2), { color = Kit.rgb(220, 30, 30), transparency = 0.5 })
	end,
	["same colour, other material"] = function(m)
		Kit.block(m, C(0, 0, 0), V(6, 2, 6), RED)
		Kit.block(
			m,
			C(1, 0, 0),
			V(6, 2, 6),
			{ color = Kit.rgb(220, 30, 30), material = roblox.Enum.Material.Neon }
		)
	end,
}
local clean = {
	["one block on another"] = function(m)
		Kit.block(m, C(0, 0, 0), V(6, 2, 6), RED)
		Kit.block(m, C(0, 2, 0), V(4, 2, 4), BLUE)
	end,
	["side by side"] = function(m)
		Kit.block(m, C(0, 0, 0), V(6, 2, 6), RED)
		Kit.block(m, C(6, 0, 0), V(6, 2, 6), BLUE)
	end,
	["a plate well above a floor"] = function(m)
		Kit.block(m, C(0, 0, 0), V(20, 2, 20), RED)
		Kit.block(m, C(0, 0.55, 0), V(4, 1, 4), BLUE)
	end,
	["shared faces under a cover"] = function(m)
		Kit.block(m, C(0, 0, 0), V(4, 2, 4), RED)
		Kit.block(m, C(1, 0, 0), V(4, 2, 4), BLUE)
		Kit.block(m, C(0, 0, 0), V(8, 3, 8), { color = Kit.rgb(9, 90, 9) })
	end,
	["shared ends inside a closed box"] = function(m)
		Kit.block(m, C(0, 0, 0), V(2, 2, 2), RED)
		Kit.block(m, C(0.5, 0, 0), V(2, 2, 2), BLUE)
		for _, at in { V(4, 0, 0), V(-4, 0, 0), V(0, 4, 0), V(0, -4, 0), V(0, 0, 4), V(0, 0, -4) } do
			local thick = V(1, 1, 1) * 9 - V(math.abs(at.X), math.abs(at.Y), math.abs(at.Z)) * 2
			Kit.block(m, C(at), thick, { color = Kit.rgb(9, 90, 9) })
		end
	end,
	["blocks crossing at an angle"] = function(m)
		Kit.block(m, C(0, 0, 0), V(8, 1, 1), RED)
		Kit.block(m, C(0, 0, 0) * A(0, 0, 0.5), V(8, 1, 0.8), BLUE)
	end,
	["a pole through a disc"] = function(m)
		Kit.cylinder(m, C(0, 0, 0), 10, 1, RED)
		Kit.cylinder(m, C(0, 0, 0), 1, 5, BLUE)
	end,
	["an invisible part"] = function(m)
		Kit.block(m, C(0, 0, 0), V(4, 2, 4), RED)
		Kit.block(m, C(0, 0, 0), V(4, 2, 4), { transparency = 1 })
	end,
}

local tests = {
	["a pair in one look is reported apart"] = function(t)
		local found = look(function(m)
			Kit.block(m, C(0, 0, 0), V(4, 2, 4), RED)
			Kit.block(m, C(1, 0, 0), V(4, 2, 4), RED)
		end)
		t.ok(#found > 0)
		for _, f in found do
			t.eq(f.class, "same")
		end
	end,
	["the gap wanted grows with distance and shrinks for small things"] = function(t)
		t.near(Scan.need(420), 0.026, 0.002)
		t.near(Scan.need(950), 0.134, 0.003)
		local function plates(gap, width)
			return function(m)
				Kit.block(m, C(0, 0, 0), V(40, 2, 40), RED)
				Kit.block(m, C(0, 0.1 + gap / 2, 0), V(width, 1.8 + gap, width), BLUE)
			end
		end
		t.eq(#look(plates(0.05, 20), 200), 0, "near enough")
		t.eq(#look(plates(0.05, 20), 950), 1, "too tight from the air")
		t.eq(#look(plates(0.05, 0.8), 950), 0, "too small to see from there")
	end,
	["pieces that hang free are found, with their gap"] = function(t)
		local _, space = look(function(m)
			Kit.block(m, C(0, -1, 0), V(20, 2, 20), RED)
			Kit.cylinder(m, C(3, 2, 0) * A(0.3, 0.2, 0), 4.6, 1, RED)
			Kit.egg(m, C(-3, 3.25, 0), V(2, 6, 2), RED)
			Kit.egg(m, C(-3, 6, 0), V(2, 2, 2), BLUE)
		end)
		local loose = Scan.loose(space, 0.05, function(s)
			return s.size == 20
		end)
		t.eq(#loose, 1)
		t.eq(#loose[1].shapes, 2)
		t.near(loose[1].gap, 0.25, 0.01)
	end,
	["distance between solids"] = function(t)
		local function gap(fn)
			local m = Kit.model("Case")
			fn(m)
			local s = Scan.shapes(m)
			return Shapes.distance(s[1], s[2])
		end
		t.near(
			gap(function(m)
				Kit.ball(m, C(0, 0, 0), 2, RED)
				Kit.ball(m, C(3, 4, 0), 2, RED)
			end),
			3,
			0.01
		)
		t.near(
			gap(function(m) -- corner towards a face
				Kit.block(m, C(0, 0, 0), V(2, 2, 2), RED)
				Kit.block(m, C(4, 0, 0) * A(0, math.pi / 4, 0), V(2, 2, 2), RED)
			end),
			3 - math.sqrt(2),
			0.01
		)
		t.near(
			gap(function(m)
				Kit.cylinder(m, C(0, 0, 0), 6, 2, RED)
				Kit.wedge(m, C(3, 0, 0), V(2, 2, 2), RED)
			end),
			1,
			0.01
		)
		t.eq(
			gap(function(m) -- thin bars crossing, no corner inside the other
				Kit.block(m, C(0, 0, 0), V(9, 0.2, 0.2), RED)
				Kit.block(m, C(0, 0.1, 0), V(0.2, 0.2, 9), RED)
			end),
			0
		)
	end,
	["parts nobody can see are found"] = function(t)
		local _, space = look(function(m)
			Kit.block(m, C(0, 0, 0), V(6, 6, 6), RED)
			Kit.block(m, C(5, 0, 0), V(6, 6, 6), RED)
			Kit.egg(m, C(2.5, 0, 0), V(5, 3, 3), BLUE) -- hidden by both together
			Kit.egg(m, C(0, 2, 0), V(2, 3, 2), BLUE)
		end)
		local buried = Scan.buried(space)
		t.eq(#buried, 1)
		t.near(buried[1].at.x, 2.5, 1e-3)
	end,
	["something in front of writing is found"] = function(t)
		local function covered(x)
			local _, space = look(function(m)
				local board = Kit.block(m, C(0, 0, 0), V(6, 4, 1), RED)
				local gui = h:env("server").genv.Instance.new("SurfaceGui")
				gui.Face = roblox.Enum.NormalId.Front
				gui.Parent = board
				Kit.block(m, C(x, 0, -0.5), V(1, 1, 0.3), BLUE)
			end)
			return #Scan.screens(space)
		end
		t.eq(covered(0), 1)
		t.eq(covered(4), 0)
	end,
}
for name, fn in flicker do
	tests["found: " .. name] = function(t)
		for _, turn in { false, TURN } do
			local found = look(fn, nil, turn or nil)
			local fights = 0
			for _, f in found do
				fights += if f.class == "fight" then 1 else 0
			end
			t.ok(fights > 0, if turn then "missed when turned" else "missed")
		end
	end
end
for name, fn in clean do
	tests["silent: " .. name] = function(t)
		for _, turn in { false, TURN } do
			for _, f in look(fn, nil, turn or nil) do
				t.ok(f.class ~= "fight", if turn then "finding when turned" else "finding")
			end
		end
	end
end
return tests
