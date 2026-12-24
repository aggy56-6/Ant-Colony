-- Two real clients run a supercolony through its screen alone.
local Harness = require("../harness")

local function boot()
	local h = Harness.new({ seed = 5 })
	h:runScripts("server")
	h:advance(0.2)
	local Colonies = h:serverModule("Services/ColonyService")
	local function seat(name, id)
		local p = h:join(name, id)
		h:advance(0.5)
		h:runScripts("client", p)
		h:advance(1)
		local env = h:env("client", p)
		local w = { player = p, colony = Colonies.get(p) }
		w.colony.data.protection = 0 -- new players win no trophies
		w.colony:set({ "settings", "tutorial" }, 100) -- until it is over good news is held back
		local Bridge = h:find("StarterPlayer/StarterPlayerScripts/Client/Bridge", env)
		function w.open(tab)
			Bridge.open:Fire("supercolony", tab)
			h:advance(0.5)
		end
		local function live(class, match)
			for _, d in p.PlayerGui.Windows:GetDescendants() do
				if d:IsA(class) and match(d) then
					return d
				end
			end
			return nil
		end
		function w.shows(text)
			return live("TextLabel", function(d)
				return d.Text:find(text, 1, true)
			end) ~= nil
		end
		function w.press(text)
			local label = live("TextLabel", function(d)
				return d.Text == text and d:FindFirstAncestorWhichIsA("TextButton")
			end) or error(`no button "{text}"`, 2)
			h:fire(label:FindFirstAncestorWhichIsA("TextButton"), "Activated")
			h:advance(1.1)
		end
		function w.type(placeholder, text)
			live("TextBox", function(d)
				return d.PlaceholderText == placeholder
			end).Text = text
		end
		return w
	end
	return h, seat
end

return {
	["found, invite, join, donate, learn, crown and part"] = function(t)
		local h, seat = boot()
		local ada, bo = seat("Ada", 101), seat("Bo", 102)
		ada.open("members")
		t.ok(ada.shows("Find a supercolony"))
		ada.colony:give("amber", 600)
		ada.colony:give("sugar", 1e6)
		ada.colony:set({ "buildings", "900" }, {
			id = "council_hill",
			x = 30,
			z = 0,
			rot = 0,
			built = true,
			stored = 0,
			lastTick = 0,
			worker = false,
		})
		h:advance(0.3)
		ada.open("home")
		ada.press("500")
		t.eq(ada.colony.data.supercolony.id, nil, "needs a name first")
		ada.type("Name", "Order of the Oak")
		ada.type("Tag", "oak")
		ada.press("500")
		t.ok(ada.shows("[OAK] Order of the Oak"))

		ada.open("members")
		ada.press("Invite")
		bo.open("home")
		t.ok(bo.shows("invites you"))
		bo.press("Join [OAK] Order of the Oak")
		t.eq(bo.colony.data.supercolony.id, ada.colony.data.supercolony.id)
		t.ok(ada.shows("Bo"), "the open list follows")

		ada.open("home")
		local sugar = ada.colony.data.sugar
		ada.press("Give 500K")
		t.eq(sugar - ada.colony.data.sugar, math.floor(sugar / 2))
		t.ok(ada.shows("on its way"))
		ada.open("perks")
		ada.press("100K")
		t.near(bo.colony:stat("build.speed"), 1.05, 1e-6)
		bo.open("perks")
		t.ok(bo.shows("The council decides"))

		ada.open("members")
		ada.press("Crown")
		t.eq(bo.colony.data.derived.supercolony.members["102"].role, "member", "one press is not enough")
		ada.press("Sure?")
		t.eq(bo.colony.data.derived.supercolony.members["102"].role, "matriarch")
		bo.open("find")
		t.ok(bo.shows("Yours"))
		ada.open("home")
		ada.press("Leave")
		ada.press("Sure?")
		t.ok(ada.shows("Found your own"))
		h:assertClean()
	end,
	["the Trophies tab says how, what is left today and where, and what was won is told in one line"] = function(
		t
	)
		local h, seat = boot()
		local ada, bo = seat("Ada", 101), seat("Bo", 102)
		local function found(w, tag, emblem)
			w.colony:give("amber", 600)
			w.colony:set({ "buildings", "900" }, {
				id = "council_hill",
				x = 30,
				z = 0,
				rot = 0,
				built = true,
				stored = 0,
				lastTick = 0,
				worker = false,
			})
			t.ok(h:request(w.player, "FoundSupercolony", "Order of " .. tag, tag, 2, emblem))
		end
		local World, Bus = h:serverModule("World"), h:serverModule("Bus")
		local function toasts()
			local out = {}
			for _, d in ada.player.PlayerGui.Overlay:GetDescendants() do
				if d:IsA("TextLabel") and d:FindFirstAncestor("Toasts") then
					table.insert(out, d.Text)
				end
			end
			return table.concat(out, "|")
		end
		ada.open("trophies")
		t.ok(ada.shows("Find a supercolony"))
		found(ada, "OAK", "acorn")
		h:advance(1)
		ada.open("home")
		ada.press("0 trophies  >")
		t.ok(ada.shows("Beat rival soldiers"), "the counter leads there")
		t.ok(ada.shows("No rivals in this yard right now"))
		t.ok(ada.shows("12 left today"), "and land still pays")
		t.ok(ada.shows("No boss right now"))

		found(bo, "BEE", "crown")
		h:advance(1)
		t.eq(World.root.plots[bo.colony.slot].crest, { name = "Order of BEE", color = 2, emblem = "crown" })
		t.ok(ada.shows("[BEE] Bo"), "the open list follows")
		t.eq(ada.player.PlayerGui.Windows:FindFirstChild("Quiet", true).Visible, false)
		t.ok(ada.shows("No soldiers right now"))
		bo.colony:derive("soldiers", 3)
		h:advance(4)
		for _ = 1, 7 do
			Bus.unitKilled:Fire(ada.colony, "102")
		end
		h:advance(0.5)
		t.ok(ada.shows("8 left today"))
		t.ok(ada.shows("+7 of yours on the way"))
		t.ok(not toasts():find("troph"), "waits for more")
		h:advance(2)
		t.ok(toasts():find("+7 trophies for [OAK]!", 1, true), toasts())
		for _ = 1, 60 do
			Bus.unitKilled:Fire(ada.colony, "102")
		end
		h:advance(6)
		t.ok(not toasts():find("troph"), "not again so soon")
		t.ok(ada.shows("All won for today"))
		h:advance(15)
		t.ok(toasts():find("+8 trophies for [OAK]!", 1, true), toasts())
		t.ok(toasts():find("That's all from Bo today", 1, true))

		-- a new day, and the button opens their mound on the war map
		h:advance(86400, 60)
		ada.open("members")
		ada.open("trophies")
		t.ok(ada.shows("3 left today"), "some come back every day")
		ada.press("Attack")
		h:advance(0.5)
		t.ok(ada.shows("1 trophy per soldier, 3 left today"))
		local node = ada.player.PlayerGui.Windows:FindFirstChild("home_" .. bo.colony.slot, true)
		t.eq(node:FindFirstChild("Prize", true).Visible, true)
		World.set({ "allies" }, { ["101"] = { ["102"] = true }, ["102"] = { ["101"] = true } })
		h:advance(0.6)
		t.eq(node:FindFirstChild("Prize", true).Visible, false, "allies don't fight")
		World.set({ "allies" }, {})

		-- what a place would bring
		local Hunt =
			h:find("StarterPlayer/StarterPlayerScripts/Client/UI/TrophyHunt", h:env("client", ada.player))
		local function land(id)
			return { Hunt.land(id) }
		end
		h:advance(0.6)
		t.eq(land("stump_4"), { 4, false }, "wild")
		t.eq(land("home_" .. bo.colony.slot), { 2, true }, "only if Bo defends it")
		World.set({ "territories", "stump_4", "owner" }, "102")
		World.set({ "territories", "dew_4", "bare" }, true)
		h:advance(0.6)
		t.eq(land("stump_4"), { 3, true }, "no more than Bo still has to give")
		t.eq(land("dew_4"), { 0, false }, "just left behind")
		ada.colony:derive("parted", { ["102"] = true })
		h:advance(0.6)
		t.eq(land("stump_4"), { 0, false })
		t.eq(Hunt.worth(), {})
		ada.open("trophies")
		t.ok(ada.shows("Lately in your group"))
		h:assertClean()
	end,
}
