-- Two real clients on a live server, pressing the buttons that only do something in a developed colony.
local Harness = require("../harness")

local function boot()
	local h = Harness.new({ seed = 3 })
	h.studio = true
	h:runScripts("server")
	h:advance(0.2)
	local Dev = h:serverModule("Services/DevService")
	local Colonies = h:serverModule("Services/ColonyService")
	local function seat(name, id)
		local p = h:join(name, id)
		h:advance(0.5)
		h:runScripts("client", p)
		h:advance(1)
		local env = h:env("client", p)
		local function client(path)
			return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
		end
		local w = { player = p, colony = Colonies.get(p), toasts = {}, client = client }
		w.State, w.Bridge = client("State"), client("Bridge")
		w.Bridge.toast:Connect(function(kind, text)
			table.insert(w.toasts, `{kind}: {text}`)
		end)
		function w.dev(...)
			for _, line in { ... } do
				Dev.run(p, line)
			end
			h:advance(0.3)
		end
		-- a finished building, without the hours of digging
		function w.raise(id, x, z)
			w.dev("/item " .. id)
			local ok, why = h:request(p, "Place", id, x, z, 0)
			assert(ok, why)
			local data = w.colony.data
			data.buildings[data.digQueue[#data.digQueue]].work = 1
			w.colony:setSource("test", { { stat = "build.speed", op = "mult", value = 10 } }) -- shares the work out again
			h:advance(1)
			w.colony:setSource("test", {})
		end
		function w.open(name, detail)
			w.Bridge.open:Fire(name, detail)
			h:advance(0.4)
		end
		-- live buttons in the open screen with this text, inside the card that shows `near`
		function w.find(text, near)
			for _, d in p.PlayerGui.Windows:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == text then
					local button = d:FindFirstAncestorWhichIsA("TextButton")
					local card = button and button.Name ~= "Shade" and button.Parent
					while card and card.Name ~= "Content" and near do
						local found = false
						for _, l in card:GetDescendants() do
							found = found or (l:IsA("TextLabel") and l.Text == near)
						end
						if found then
							return button
						end
						card = card.Parent
						if card and card.ClassName == "ScrollingFrame" then
							break
						end
					end
					if button and not near then
						return button
					end
				end
			end
			return nil
		end
		function w.press(text, near)
			local button = w.find(text, near) or error(`no button "{text}" by {near}`, 2)
			h:fire(button, "Activated")
			h:advance(0.5)
		end
		return w
	end
	return h, seat
end

return {
	["the last dig in line can be sent to the front"] = function(t)
		local h, seat = boot()
		local w = seat("Ada", 101)
		local data = w.colony.data
		w.dev("/sugar 1b", "/amber 90000", "/land", "/learn")
		h:advance(1)

		-- digs: the last in line goes first
		w.dev("/item crumb_pile 8")
		for i = 0, 5 do
			h:request(w.player, "Place", "crumb_pile", 4 + i * 4, 50, 0)
			h:advance(0.1)
		end
		w.dev("/item mantis_shrine 4")
		local spots = { 2, 14, 40, 52 }
		for _, x in spots do
			h:request(w.player, "Place", "mantis_shrine", x, 38, 0)
			h:advance(0.1)
		end
		w.open("colony", "digs")
		local queue = data.digQueue
		t.ok(#queue > 1, "something is waiting")
		local last = queue[#queue]
		local content = w.player.PlayerGui.Windows.Root.Panel.Paper.Content
		local first
		for _, d in content:GetDescendants() do -- the row that sorts last
			if d:IsA("TextLabel") and d.Text == "Dig first" then
				local button = d:FindFirstAncestorWhichIsA("TextButton")
				if button.Parent.LayoutOrder == #queue then
					first = button
				end
			end
		end
		h:fire(t.ok(first), "Activated")
		h:advance(0.5)
		t.eq(data.digQueue[1], last, "moved to the front")

		h:assertClean()
	end,

	["tinker burrow, night market, queens and quests answer their buttons"] = function(t)
		local h, seat = boot()
		local w = seat("Ada", 101)
		local data = w.colony.data
		w.dev("/sugar 1b", "/amber 90000", "/land", "/learn")
		w.raise("tinker_burrow", 20, 20)
		w.raise("queens_court", 32, 20)

		-- crafting
		local Recipes = h:shared("Config/Recipes")
		local recipe
		for _, r in Recipes.list do
			recipe = recipe or (r.tier == 1 and r)
		end
		for id, n in recipe.materials do
			w.colony:set({ "materials", id }, n)
		end
		for id, n in recipe.buildings do
			w.dev(`/item {id} {n}`)
		end
		w.open("craft")
		local had = data.inventory[recipe.gives] or 0
		w.press("Make it", recipe.name)
		t.ok(data.crafting["1"], table.concat(w.toasts, "; "))
		w.colony:set({ "crafting", "1", "doneAt" }, h:shared("Util/Clock").now())
		h:advance(0.6)
		w.press("Collect")
		t.eq(data.crafting["1"], nil, table.concat(w.toasts, "; "))
		t.eq(data.inventory[recipe.gives], had + 1)
		w.press(`Unlock tier 2: {h:shared("Util/Format").short(Recipes.tierCost[2])}`)
		t.eq(data.claims.craftTier2, true)

		-- night market
		local World = h:serverModule("World")
		World.set({ "nightMarket" }, {
			open = true,
			changesAt = h:shared("Util/Clock").now() + 600,
			items = { { id = "lost_marble", amber = 40, stock = 2 } },
		})
		w.open("nightMarket")
		local item = World.root.nightMarket.items[1]
		local stock, name = item.stock, h:shared("Config/Buildings").get(item.id).name
		local owned = data.inventory[item.id] or 0
		w.press(tostring(item.amber), name)
		t.eq(data.inventory[item.id], owned + 1, table.concat(w.toasts, "; "))
		t.eq(World.root.nightMarket.items[1].stock, stock - 1)

		-- queens: the free one, then crown and uncrown her
		w.open("queens")
		w.press("First one free!")
		h:advance(8)
		local id = t.ok(next(data.queens.owned), table.concat(w.toasts, "; "))
		h:fire(w.player.PlayerGui.Overlay.Root:GetChildren()[1], "Activated")
		w.open("queens", "queens")
		local crowned = #data.queens.equipped
		if crowned > 0 then
			w.press("Uncrown")
			t.eq(#data.queens.equipped, crowned - 1)
			w.press("Crown")
		else
			w.press("Crown")
			t.eq(data.queens.equipped[1], id)
			w.press("Uncrown")
		end
		t.eq(#data.queens.equipped, crowned)

		-- quests
		local Quests = h:shared("Config/Quests")
		local amber = data.amber
		w.colony:set({ "quests", "slots", 1, "progress" }, Quests.byId[data.quests.slots[1].id].target)
		w.colony:set({ "quests", "slots", 1, "claimed" }, false)
		w.open("quests")
		local text = w.client("UI/Facts").questText(Quests.byId[data.quests.slots[1].id])
		w.press("Claim", text)
		t.eq(data.quests.slots[1].claimed, true)
		t.ok(
			data.amber >= amber + Quests.byId[data.quests.slots[1].id].amber,
			"paid, with any research bonus"
		)
		local claimed = data.quests.tierClaimed
		w.colony:set({ "quests", "completed" }, (claimed + 1) * h:shared("Config/Game").QUEST_TIER_SIZE)
		h:advance(0.5)
		w.press("Claim")
		t.eq(data.quests.tierClaimed, claimed + 1)
		h:assertClean()
	end,

	["progress on a quest does not take a button from under the finger"] = function(t)
		local h, seat = boot()
		local w = seat("Ada", 101)
		local target = h:shared("Config/Quests").byId[w.colony.data.quests.slots[1].id].target
		w.colony:set({ "quests", "slots", 1, "progress" }, 0)
		w.open("quests")
		local before = t.ok(w.find("Not yet"))
		w.colony:set({ "quests", "slots", 1, "progress" }, target / 2)
		h:advance(0.5)
		t.ok(before.Parent, "still the same button")
		w.colony:set({ "quests", "slots", 1, "progress" }, target)
		h:advance(0.5)
		t.ok(
			w.find(
				"Claim",
				w.client("UI/Facts")
					.questText(h:shared("Config/Quests").byId[w.colony.data.quests.slots[1].id])
			)
		)
		h:assertClean()
	end,

	["neighbours ally, trade and part; settings and army names stick"] = function(t)
		local h, seat = boot()
		local a, b = seat("Ada", 101), seat("Bo", 102)
		a.dev("/sugar 1b", "/land")
		a.raise("swap_post", 20, 50)
		a.open("allies")
		a.press("Ask to ally")
		b.open("allies")
		b.press("Accept")
		local World = h:serverModule("World")
		t.ok(World.areAllies("101", "102"), "allied")
		h:advance(0.5)
		a.colony:set({ "materials", "crumbs" }, 100)
		a.press("Send")
		local had = b.colony.data.materials.crumbs or 0
		a.press("50%")
		t.eq(a.colony.data.materials.crumbs, 50, table.concat(a.toasts, "; "))
		t.ok((b.colony.data.materials.crumbs or 0) > had, "arrived")
		a.open("allies", "yard")
		-- the ally is told unless the box is cleared, and every time it starts ticked
		local told, toast = 0, b.colony.toast
		b.colony.toast = function(self, kind, text)
			told += if text:find("ended the alliance") then 1 else 0
			return toast(self, kind, text)
		end
		for round, tell in { true, false, true } do
			a.press("Break")
			t.ok(World.areAllies("101", "102"), "asks first")
			a.press("Keep")
			t.ok(World.areAllies("101", "102"), "kept")
			a.press("Break")
			if not tell then
				a.press("Tell them")
			end
			a.press("End it")
			t.ok(not World.areAllies("101", "102"), "parted")
			h:advance(1)
			t.eq(told, if round == 3 then 2 else 1, "told")
			if round < 3 then
				t.ok(h:request(a.player, "RequestAlly", "102"))
				t.ok(h:request(b.player, "RequestAlly", "101"))
				h:advance(1)
			end
		end

		a.open("settings")
		local settings = a.colony.data.settings
		h:fire(a.player.PlayerGui.Windows:FindFirstChild("Less", true), "Activated")
		h:advance(0.5)
		t.near(settings.music, h:shared("Config/Settings").music.default - 0.1, 1e-6) -- the first row
		for key, title in
			{
				lowDetail = "Low detail",
				showHealth = "Health bars",
				notifications = "News",
				tips = "Show tips",
			}
		do
			local old = settings[key]
			if old == nil then
				old = h:shared("Config/Settings")[key].default
			end
			local toggle
			for _, d in a.player.PlayerGui.Windows:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == title then
					toggle = d.Parent:FindFirstChildWhichIsA("TextButton")
				end
			end
			h:fire(t.ok(toggle, title), "Activated")
			h:advance(0.5)
			t.eq(settings[key], not old, title)
		end

		a.open("colony", "armies")
		local box
		for _, d in a.player.PlayerGui.Windows:GetDescendants() do
			if d:IsA("TextBox") then
				box = d
			end
		end
		t.ok(box).Text = "Night Watch"
		h:fire(box, "FocusLost", true)
		h:advance(0.5)
		t.eq(a.colony.data.armies["1"].name, "Night Watch")
		t.eq(box.Text, "Night Watch")
		h:assertClean()
	end,

	["prestige: the chip, the window, the pick, the held button, and a new mound for everyone to see"] = function(
		t
	)
		local h, seat = boot()
		local w, other = seat("Ann", 1), seat("Ben", 2)
		local data = w.colony.data
		w.dev("/learn", "/item seed_mill")
		h:advance(1)
		w.colony:set({ "settings", "tutorial" }, 100)
		w.raise("egg_chamber", 34, 14)
		local old = tostring(data.nextUid - 1)
		t.ok(other.State.world.plots[w.colony.slot].buildings[old])
		local hud = w.player.PlayerGui.Hud
		h:advance(0.5)
		t.ok(hud:FindFirstChild("Way", true).Text ~= "Ready!", "far off yet")
		w.colony:set({ "stats", "earn" }, h:shared("Logic/Prestige").need(0))
		h:advance(1)
		h:fire(t.ok(hud:FindFirstChild("Prestige", true), "the button"), "Activated")
		h:advance(0.5)
		t.ok(w.player.PlayerGui.Windows:FindFirstChild("Perk1", true), "what for")
		w.press("Prestige!")
		h:fire(t.ok(w.find("Keep nothing"), "the picker"), "Activated")
		h:advance(0.5)
		t.eq(data.prestige.level, 0, "that is asked about too")
		h:fire(
			t.ok(w.player.PlayerGui.Windows:FindFirstChild("egg_chamber", true), "the chamber to keep"),
			"Activated"
		)
		h:advance(0.5)
		h:fire(t.ok(w.find("Keep Egg Chamber"), "the button"), "Activated")
		h:advance(0.5)
		w.press("Back")
		w.press("Prestige!")
		h:fire(w.player.PlayerGui.Windows:FindFirstChild("egg_chamber", true), "Activated")
		h:advance(0.5)
		w.press("Keep Egg Chamber")
		t.eq(data.prestige.level, 0, "and now it wants to be held")
		local hold = t.ok(w.find("Hold to prestige"), "the button")
		h:fire(hold, "MouseButton1Down")
		h:advance(1)
		h:fire(hold, "MouseButton1Up")
		h:advance(1.5)
		t.eq(data.prestige.level, 0, "one second is not enough")
		h:fire(hold, "MouseButton1Down")
		h:advance(2.3)
		h:advance(4)
		t.eq(data.prestige.level, 1, table.concat(w.toasts, "; "))
		t.eq(w.State.me.buildings[old], nil)
		t.eq(w.State.me.prestige.level, 1)
		t.eq(w.State.me.kept.egg_chamber, 1)
		w.open("inventory", "permanent")
		t.ok(w.find("Place"), "it waits in the permanent stash")
		w.Bridge.open:Fire(nil)
		h:advance(0.5)
		t.eq(other.State.world.plots[w.colony.slot].prestige, 1)
		t.eq(other.State.world.plots[w.colony.slot].buildings[old], nil)
		t.eq(w.player.PlayerGui.Hud:FindFirstChild("Way", true).Text, "Prestige", "from the start again")
		local ok, why = h:request(w.player, "Place", "crumb_pile", 34, 14, 0)
		t.ok(ok, why)
		h:advance(10)
		h:assertClean()
	end,
}
