local Harness = require("../harness")

local function boot(studio)
	local h = Harness.new()
	h.studio = studio
	h:runScripts("server")
	h:advance(0.5)
	local p = h:join("Dev", 1)
	h:advance(1)
	h:request(p, "Ready")
	return h, p, h:serverModule("Services/ColonyService").get(p)
end

return {
	["Studio commands grant, learn, rush and start events"] = function(t)
		local h, p, colony = boot(true)
		local Dev = h:serverModule("Services/DevService")
		Dev.run(p, "/sugar 5m")
		t.eq(colony.data.sugar, 5000500)
		Dev.run(p, "/item mantis_shrine 2")
		t.eq(colony.data.inventory.mantis_shrine, 2)
		Dev.run(p, "/learn")
		h:advance(1)
		t.ok(colony:has("mantis_pact"))
		Dev.run(p, "/rush")
		Dev.run(p, "/land")
		local ok, why = h:request(p, "Place", "mantis_shrine", 0, 48, 0)
		t.ok(ok, tostring(why))
		h:advance(1)
		local built = false
		for _, b in colony.data.buildings do
			built = built or (b.id == "mantis_shrine" and b.built)
		end
		t.ok(built, "rush finishes a 12 hour dig")
		Dev.run(p, "/event mantis")
		t.eq(h:serverModule("World").root.event.id, "mantis")
		Dev.run(p, "/sugar nonsense")
		Dev.run(p, "/dev")
		h:assertClean()
	end,
	["/fresh makes the next visit a first one"] = function(t)
		local h, p, colony = boot(true)
		colony:give("sugar", 1e6)
		h:settle(p)
		h:serverModule("Services/DevService").run(p, "/fresh")
		t.ok(colony.data.sugar > 1e6, "nothing happens until they leave")
		h:leave(p)
		h:advance(5)
		local again = h:join("Dev", 1)
		h:advance(2)
		local data = h:serverModule("Services/ColonyService").get(again).data
		t.eq(data.sugar, 500)
		t.eq(data.settings.tutorial, nil)
		t.eq(next(data.stats) == nil or (data.stats.build or 0) == 0, true)
	end,
	["commands are not even created outside Studio"] = function(t)
		local h = boot(false)
		t.eq(#h:service("TextChatService"):GetChildren(), 0)
	end,
}
