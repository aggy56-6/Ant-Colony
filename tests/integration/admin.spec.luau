-- The owner's console: only for whoever owns the game, checked on the server at every request.
local roblox = require("@lune/roblox")
local Harness = require("../harness")

local function boot(options)
	local h = Harness.new(options)
	h.studio = false
	h.game._props.CreatorId = 1
	h:runScripts("server")
	h:advance(0.5)
	local colonies = h:serverModule("Services/ColonyService")
	local function come(name, id)
		local p = h:join(name, id)
		h:advance(1)
		h:request(p, "Ready")
		h:settle(p)
		return p, colonies.get(p)
	end
	return h, come
end

return {
	["others are refused everything, and are not told of it"] = function(t)
		local h, come = boot()
		local owner, own = come("Boss", 1)
		local guest, theirs = come("Guest", 2)
		t.eq(own.data.derived.admin, true)
		t.eq(theirs.data.derived.admin, nil)
		local sugar, amber = theirs.data.sugar, own.data.amber
		for _, what in { "sugar", "amber", "say", "sayall", "kick", "ban", "event", "fresh", "bring" } do
			for _, id in { "1", "2" } do
				local ok, why = h:request(guest, "Admin", what, id, "500")
				h:advance(1)
				t.eq(ok, false, what)
				t.eq(why, "Only the owner can do that")
			end
		end
		t.eq(theirs.data.sugar, sugar)
		t.eq(own.data.amber, amber)
		t.eq(h.kicked[owner], nil)
		h:assertClean()
	end,
	["the owner gives, starts events, speaks and removes"] = function(t)
		local h, come = boot()
		local owner = come("Boss", 1)
		local guest, theirs = come("Guest", 2)
		local function ask(...)
			local ok, text = h:request(owner, "Admin", ...)
			h:advance(1)
			return ok, text
		end
		local amber = theirs.data.amber
		t.ok(ask("amber", "2", "20"))
		t.eq(theirs.data.amber, amber + 20)
		t.ok(ask("item", "2", "Seed Mill"))
		t.eq(theirs.data.inventory.seed_mill, 1)
		t.eq((ask("item", "2", "No Such Thing")), false)
		t.ok(ask("event", "1", "shower"))
		t.eq(h:serverModule("World").root.event.id, "shower")
		t.ok(ask("say", "1", "Hello all"))
		t.eq((ask("say", "1", "badword")), false, "filtered")
		t.ok(ask("sayall", "1", "Hello all"))
		t.ok(ask("visit", "2"))
		t.eq((ask("nonsense", "2")), false)
		t.eq((ask("fresh", "2")), false, "nobody else's colony")
		t.eq((ask("kick", "1")), false, "not herself")
		t.ok(ask("kick", "2"))
		t.ok(h.kicked[guest])
		t.eq((ask("amber", "2", "20")), false, "gone")
		h:assertClean()
	end,
	["the console opens from Settings for the owner"] = function(t)
		local h, come = boot()
		local owner, own = come("Boss", 1)
		h:runScripts("client", owner)
		h:advance(2)
		local env = h:env("client", owner)
		local Bridge = h:find("StarterPlayer/StarterPlayerScripts/Client/Bridge", env)
		Bridge.open:Fire("settings")
		h:advance(1)
		h:fire(owner.PlayerGui.Windows:FindFirstChild("Owner", true), "Activated")
		h:advance(1)
		h:fire(owner.PlayerGui.Windows:FindFirstChild("land", true), "Activated")
		h:advance(1)
		local n = 0
		for _ in own.data.land do
			n += 1
		end
		t.ok(n > 30, `{n} pieces of land`)
		Bridge.open:Fire("admin", "server")
		h:advance(1)
		h:fire(owner.PlayerGui.Windows:FindFirstChild("lucky", true), "Activated")
		h:advance(1)
		t.eq(h:serverModule("World").root.event.id, "lucky")
		h:assertClean()
	end,
	["the owner of the group has the button on the main screen, even if Roblox answers late"] = function(t)
		local h, come = boot()
		h.game._props.CreatorId = 77
		h.game._props.CreatorType = roblox.Enum.CreatorType.Group
		h.groupRanks = { ["1:77"] = 255, ["2:77"] = 254 }
		h.groupsDown = true
		local owner, own = come("Boss", 1)
		local guest, theirs = come("Guest", 2)
		for _, p in { owner, guest } do
			h:runScripts("client", p)
		end
		h:advance(0.5)
		local function button(p) -- behind "Help & More"
			local hud = p.PlayerGui.Hud
			local open = hud:FindFirstChild("Beside", true)
			if open then
				h:fire(open, "Activated")
			end
			h:fire(hud:FindFirstChild("MoreButton", true), "Activated")
			return hud:FindFirstChild("Owner", true)
		end
		t.eq(button(owner), nil, "not known yet")
		h.groupsDown = false
		h:advance(15)
		t.eq(own.data.derived.admin, true)
		t.eq(theirs.data.derived.admin, nil, "a high rank is not the owner")
		t.ok(button(owner))
		t.eq(button(guest), nil)
		h:fire(button(owner), "Activated")
		h:advance(1)
		t.ok(owner.PlayerGui.Windows:FindFirstChild("land", true), "the console is open")
	end,
}
