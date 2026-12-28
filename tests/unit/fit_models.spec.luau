-- Every model alone: flicker, floating pieces, pieces over the edge of their tiles.
local guard = require("../../tools/fit/guard")
local SPREAD = { footprint = "wings and horns spread high above the neighbours; every wall is inside" }

return {
	["buildings and dig sites fit together and on their tiles"] = function(t)
		t.ok(guard({ "building", "digsite" }, {
			["building/moth_citadel"] = SPREAD,
			["building/dragonfly_dock"] = SPREAD,
			["building/hercules_forge"] = SPREAD,
		}) > 100)
	end,
	["every creature fits together, at each distance, standing, walking, striking and flying"] = function(t)
		t.ok(guard({ "creature" }) > 500)
	end,
	["every queen fits together, near and far, in every gesture"] = function(t)
		t.eq(guard({ "queen" }), 160)
	end,
	["the arena of the challenge and its fighters fit together"] = function(t)
		t.eq(guard({ "trial" }), 28)
	end,
	["the group's gift and its keeper fit together"] = function(t)
		t.eq(guard({ "gift" }), 4)
	end,
	["the thorns on wild mounds fit together"] = function(t)
		t.eq(guard({ "wild_mound" }), 4)
	end,
	["what a colony builds on its own mound fits together"] = function(t)
		t.eq(guard({ "colony_mound" }), 5)
	end,
	["flags, icons and scenery fit together"] = function(t)
		t.ok(guard({ "flag", "icon", "scenery" }) > 60)
	end,
}
