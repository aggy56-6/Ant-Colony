-- What a new player finds in the first half hour: a first skill, a lucky delivery and a queen's egg.
local Harness = require("../harness")

local function boot()
	local h = Harness.new({ bots = false })
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Newcomer", 77)
	h:advance(0.5)
	local colony = h:serverModule("Services/ColonyService").get(p)
	return h, p, colony, h:serverModule("Bus")
end

return {
	["the end of the tutorial pays for a first skill, once"] = function(t)
		local h, p, colony = boot()
		local cost = h:shared("Config/Research").byId.forage_1.cost
		colony:set({ "sugar" }, 20)
		t.ok(h:request(p, "SetSetting", "tutorial", 100))
		t.ok(colony.data.sugar >= cost and colony.data.sugar < cost + 5, colony.data.sugar)
		colony:set({ "sugar" }, 0)
		h:request(p, "SetSetting", "tutorial", 50)
		h:request(p, "SetSetting", "tutorial", 100)
		t.ok(colony.data.sugar < cost / 2, "only once")
		h:assertClean()
	end,
	["whoever has learned something gets no Sugar for it"] = function(t)
		local h, p, colony = boot()
		colony:set({ "research", "done", "bite_1" }, true)
		colony:set({ "sugar" }, 0)
		h:request(p, "SetSetting", "tutorial", 100)
		t.ok(colony.data.sugar < 100, colony.data.sugar)
		h:assertClean()
	end,
	["the second place brings a queen's egg, once, and none to a court that is full"] = function(t)
		local h, _, colony, Bus = boot()
		local function take()
			Bus.metric:Fire(colony, "capture", 1, "TwigCamp")
			h:advance(0.2)
		end
		take()
		t.eq(colony.data.eggs.silver, nil, "not for the first")
		take()
		t.eq(colony.data.eggs.silver, 1)
		take()
		t.eq(colony.data.eggs.silver, 1, "once")
		colony:set({ "claims", "second_flag" }, nil)
		colony.data.queens.met = { a = true, b = true }
		take()
		t.eq(colony.data.eggs.silver, 1, "an old player has queens")
		h:assertClean()
	end,
	["the first delivery after the tutorial has an Uncommon forager"] = function(t)
		local h, p, colony = boot()
		local Buildings, Game = h:shared("Config/Buildings"), h:shared("Config/Game")
		h:request(p, "SetSetting", "tutorial", 100)
		h:advance(Game.SHOP_RESTOCK + 2, 1)
		t.ok(colony.data.claims.first_find)
		local found = false
		for _, item in colony.data.shop.items do
			local def = Buildings.byId[item.id]
			found = found or def.kind == "forager" and def.rarity == "Uncommon" and item.stock > 0
		end
		t.ok(found, "something to save for")
		h:assertClean()
	end,
	["the goals say what comes next, and skip what is done"] = function(t)
		local h, _, colony = boot()
		local Goals = h:shared("Config/Goals")
		local now = Goals.current(colony.data)
		t.eq(now.id, "learn_1")
		t.eq(Goals.following(colony.data, now).id, "foragers_4")
		colony.data.claims.goal_foragers_4 = true
		t.eq(Goals.following(colony.data, now).id, "capture_2")
	end,
}
