-- The whole game at once: real server, real clients with every controller, a new player's first session.
local Harness = require("../harness")

return {
	["a new colony forages, sells, builds, fights and leaves the yard as it found it"] = function(t)
		local h = Harness.new({ seed = 5 })
		h:runScripts("server")
		h:advance(0.2)
		local players = {}
		for i, name in { "Ada", "Bo" } do
			players[i] = h:join(name, 100 + i)
			h:advance(0.5)
			h:runScripts("client", players[i])
			h:advance(1)
		end
		local Colonies = h:serverModule("Services/ColonyService")
		local ada = players[1]
		local colony = t.ok(Colonies.get(ada))
		local function ask(name, ...)
			local ok, result = h:request(ada, name, ...)
			t.ok(ok, `{name}: {tostring(result)}`)
			h:advance(0.2)
			return result
		end
		local function built(id)
			local n = 0
			for _, b in colony.data.buildings do
				if b.id == id and b.built then
					n += 1
				end
			end
			return n
		end

		ask("Place", "crumb_pile", 30, 24, 0)
		ask("Place", "crumb_pile", 36, 24, 0)
		ask("Place", "sentry_mound", 36, 2, 0)
		h:advance(12, 0.1)
		t.eq(built("crumb_pile"), 2)
		t.eq(built("sentry_mound"), 1)
		h:advance(60, 0.2)
		ask("CollectAll")
		local before = colony.data.sugar
		ask("Sell")
		t.ok(colony.data.sugar > before, "selling pays")

		colony:give("sugar", 1500) -- stands in for the next few minutes of foraging
		ask("BuyItem", "soldier_den", 2)
		ask("Place", "soldier_den", 28, 2, 0)
		ask("Place", "soldier_den", 44, 2, 0)
		h:advance(60, 0.2)
		t.eq(built("soldier_den"), 2)
		t.ok(colony.data.derived.soldiers >= 4, "soldiers hatched")

		ask("SendArmy", "1", "twig_1")
		h:advance(90, 0.1)
		local bo = h:env("client", players[2])
		local BoState = h:find("StarterPlayer/StarterPlayerScripts/Client/State", bo)
		t.eq(BoState.world.territories.twig_1.owner, colony.id, "everyone sees the new flag")
		t.eq(colony.data.derived.conquered, 1)
		t.ok(colony.data.derived.incomeMult > 1, "holding land raises income")

		-- every client drew Ada's army
		local units = h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/UnitRenderer", bo)
		t.ok(units.count() >= 4, "units reached the other clients")

		h:leave(ada)
		h:advance(3)
		t.eq(BoState.world.territories.twig_1.owner, nil, "territory released")
		t.eq(BoState.world.plots["1"].owner, nil)
		h:shutdown()
		h:assertClean()
		local missing = {}
		for name in h.unimplemented do
			table.insert(missing, name)
		end
		print("  engine calls the harness only stubs: " .. table.concat(missing, ", "))
	end,
}
