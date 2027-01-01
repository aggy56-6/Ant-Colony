-- Labels over buildings never lie over each other, and every building has a kind to its name.
local Harness = require("../harness")
local function client(path)
	local h = Harness.new()
	return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, h:env("client", h:join("Maple", 7))),
		h
end
local function item(key, x, distance, more)
	local out = {
		key = key,
		x = x,
		y = 0,
		distance = distance,
		wide = 100,
		tall = 50,
		dot = 30,
		urgent = 0,
		first = false,
		whole = true,
	}
	for k, v in more or {} do
		out[k] = v
	end
	return out
end

return {
	["the nearest label wins, its neighbours shrink or give way"] = function(t)
		local arrange = client("World/Crowding").arrange
		t.eq(
			arrange({ item("a", 40, 40), item("b", 70, 20), item("c", 72, 60), item("d", 300, 90) }, 8, 8),
			{ b = "whole", d = "whole" },
			"a and c lie under b"
		)
		t.eq(arrange({ item("a", 0, 20), item("b", 80, 40) }, 8, 8), { a = "whole", b = "dot" })
		t.eq(arrange({ item("a", 0, 20), item("b", 200, 40) }, 1, 8), { a = "whole", b = "dot" }, "one whole")
		t.eq(
			arrange(
				{ item("a", 0, 200, { whole = false }), item("b", 9, 300, { whole = false, urgent = 2 }) },
				8,
				8
			),
			{ b = "dot" },
			"what is full comes before what is near"
		)
		t.eq(
			arrange({ item("a", 0, 22, { was = "whole" }), item("b", 60, 20, { was = "dot" }) }, 8, 8).a,
			"whole",
			"what shows stays while the distances are alike"
		)
	end,
	["labels keep clear of the bars of the interface and shrink at the edge of the screen"] = function(t)
		local arrange = client("World/Crowding").arrange
		local bar = { { x1 = -100, y1 = -30, x2 = 100, y2 = 10 } }
		t.eq(arrange({ item("a", 0, 20, { y = 20 }) }, 8, 8, bar), {}, "right under it")
		t.eq(arrange({ item("a", 0, 20, { y = 45 }) }, 8, 8, bar), { a = "dot" }, "the small one fits below")
		t.eq(arrange({ item("a", 0, 20, { y = 80 }) }, 8, 8, bar), { a = "whole" })
		t.eq(
			arrange({ item("a", 180, 20, { y = 80 }) }, 8, 8, nil, 200),
			{ a = "dot" },
			"half of it would be cut off"
		)
		local kept = { item("a", 0, 20, { y = 60, was = "whole" }) }
		t.eq(arrange(kept, 8, 8, bar)["a"], "dot", "not a bit of it, whatever showed before")
		t.eq(arrange({ item("a", 140, 20, { y = 80 }) }, 8, 8, nil, 200), { a = "whole" })
	end,
	["every building has a kind"] = function(t)
		local Kinds, h = client("UI/Kinds")
		local Buildings = h:shared("Config/Buildings")
		for _, def in Buildings.list do
			t.ok(Kinds.of(def).does, def.id)
		end
		local want = {
			crumb_pile = "Forager",
			golden_vault = "Forager",
			egg_chamber = "Chamber",
			soldier_den = "Barracks",
			granary = "Storage",
			thorn_wall = "Tower",
			digger_den = "Helper",
			war_table = "Special",
			daisy = "Decor",
		}
		for id, name in want do
			t.eq(Kinds.of(Buildings.get(id)).name, name)
		end
	end,
}
