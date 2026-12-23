local Harness = require("../harness")

local function boot(options)
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	return h, h:serverModule("Services/ColonyService")
end

return {
	["join, snapshot, patches, leave"] = function(t)
		local h, Colonies = boot()
		local p = h:join("Alice", 1001)
		h:advance(1)
		local colony = t.ok(Colonies.get(p), "colony loaded")
		t.eq(colony.slot, "1")
		t.ok(p.Character, "character spawned")
		h:runScripts("client", p)
		h:advance(1)
		local State = h:find("StarterPlayer/StarterPlayerScripts/Client/State", h:env("client", p))
		t.ok(State.ready)
		t.eq(State.me.sugar, colony.data.sugar)
		local seen
		State.observe("me.sugar", function(v)
			seen = v
		end)
		colony:give("sugar", 50)
		h:advance(0.3)
		t.eq(seen, colony.data.sugar)
		t.eq(State.world.plots["1"].owner, "1001")
		t.eq(colony:spend("sugar", 1e9), false)
		h:leave(p)
		h:advance(1)
		t.eq(Colonies.byId("1001"), nil)
		h:assertClean()
	end,
	["progress survives a rejoin on another server"] = function(t)
		local h, Colonies = boot()
		local p = h:join("Bob", 7)
		h:advance(1)
		Colonies.get(p):set({ "amber" }, 77)
		h:leave(p)
		h:advance(1)
		local h2, Colonies2 = boot({ stores = h.stores, jobId = "job-2" })
		local p2 = h2:join("Bob", 7)
		h2:advance(1)
		t.eq(Colonies2.get(p2).data.amber, 77)
		h2:assertClean()
	end,
	["a profile locked by a live server is refused"] = function(t)
		local h, Colonies = boot()
		h:join("Cat", 9)
		h:advance(1)
		local h2 = boot({ stores = h.stores, jobId = "job-2" })
		local p2 = h2:join("Cat", 9)
		h2:advance(60)
		t.ok(h2.kicked[p2], "second server kicks")
		t.ok(Colonies.byId("9"), "first server keeps the session")
	end,
	["shutdown saves everyone, and DataStore hiccups are retried"] = function(t)
		local h, Colonies = boot()
		local players = {}
		for i = 1, 6 do
			players[i] = h:join("P" .. i, i)
		end
		h:advance(1)
		for i, p in players do
			Colonies.get(p):set({ "amber" }, i * 10)
		end
		h.dataStoreFails = 3
		h:shutdown()
		local serde = require("@lune/serde")
		local Game = h:shared("Config/Game")
		for i = 1, 6 do
			local record = serde.decode("json", h.stores[Game.DATASTORE]["p_" .. i])
			t.eq(record.data.amber, i * 10)
			t.eq(record.lock, nil)
			t.eq(record.data.derived, nil)
		end
	end,
	["bad and excessive requests are rejected"] = function(t)
		local h = boot()
		local p = h:join("Eve", 5)
		h:advance(1)
		t.eq(h:request(p, "Teleport", "moon"), false)
		t.eq(h:request(p, "Teleport", 0 / 0), false)
		t.eq(h:request(p, "Teleport", "home", "extra"), false)
		t.eq(h:request(p, "Teleport", "home"), false, "rate limited after a burst")
		h:advance(5)
		t.eq(h:request(p, "Teleport", "home"), true)
		h:assertClean()
	end,
}
