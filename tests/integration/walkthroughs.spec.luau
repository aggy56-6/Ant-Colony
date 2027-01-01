-- Walkthroughs: a player who only does what the light shows gets a queen, and nobody is nagged or stuck.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local stall = require("../support/stall")
local PHONE = roblox.Vector2.new(812, 375)

local function boot(options)
	options = options or {}
	local h = Harness.new({ viewport = options.viewport or PHONE, bots = false })
	local input = h:service("UserInputService")._props
	input.TouchEnabled, input.MouseEnabled, input.KeyboardEnabled = true, false, false
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Wanda", 7)
	h:advance(0.5)
	local colony = h:serverModule("Services/ColonyService").get(p)
	h:settle(p)
	colony.data.settings.tipsShown = "abcdefghijklmnopqrstuvwxyzAB"
	if options.before then
		options.before(colony, h)
	end
	h:runScripts("client", p)
	h:advance(0.5)
	local env = h:env("client", p)
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	return {
		h = h,
		player = p,
		colony = colony,
		data = colony.data,
		gui = p.PlayerGui,
		State = client("State"),
		Bridge = client("Bridge"),
		Guide = client("UI/Guide"),
		Walks = h:shared("Config/Walkthroughs", env),
	}
end
-- What the card says, or nil.
local function card(w)
	local screen = w.gui:FindFirstChild("Guide")
	local hint = screen and screen.Root:FindFirstChild("Hint")
	return if hint and hint.Visible then hint:FindFirstChild("Words", true).Text else nil
end
local function until_(w, seconds, test)
	local from = w.h.time
	while w.h.time - from < seconds do
		local found = test()
		if found then
			return found
		end
		w.h:advance(0.5, 1 / 20)
	end
	return nil
end
local function press(w, target)
	w.h:fire(target, "Activated")
end
local function named(root, name)
	local found = root:FindFirstChild(name, true)
	return if found and found.Visible then found else nil
end
-- One thing an obedient player does.
local function obey(w)
	for _, child in w.gui.Overlay.Root:GetChildren() do
		if child:IsA("TextButton") and child.Modal and child.Visible then
			press(w, named(child, "Glint") or child)
			return
		end
	end
	local action = named(w.gui.Guide.Root, "Action")
	if w.Guide.aimed then
		press(w, w.Guide.find(w.Guide.aimed))
	elseif (card(w) or ""):find("shopkeeper", 1, true) then
		stall(w.h, w.h:env("client", w.player), w.player)
	elseif action then
		press(w, action)
	end
end
-- Follows the lesson to its end; returns every sentence.
local function follow(w, t, seconds)
	local said = {}
	local over = until_(w, seconds, function()
		local text = card(w)
		if text then
			if said[#said] ~= text then
				table.insert(said, text)
			end
		end
		if w.gui:FindFirstChild("Guide") then
			obey(w)
		end
		return w.data.settings.walk == "" and w.data.settings.walksDone ~= ""
	end)
	t.ok(over, "stuck at: " .. tostring(said[#said]))
	return said
end
local function rich(colony)
	colony.data.sugar = 30000
	colony.data.stats.earn = 1e7 -- knows about prices
	colony.data.stats.hourly = 1
	colony.data.stats.trial = 1
	colony.data.research.done.forage_1 = true
end
-- An army that can win a fort.
local function strong(colony, h)
	rich(colony)
	colony.data.stats.capture, colony.data.stats["capture:TwigCamp"] = 1, 1
	for i = 1, 3 do
		colony:set({ "buildings", "70" .. i }, {
			id = "bullet_den",
			x = 16 + i * 8,
			z = 2,
			rot = 0,
			built = true,
			stored = 0,
			lastTick = 0,
			worker = false,
		})
	end
	h:serverModule("Bus").buildingsChanged:Fire(colony)
	h:advance(30)
end

return {
	["a queen: invited by itself, for a little Sugar, with a free court, to her crown"] = function(t)
		local w = boot({ before = rich })
		local h, data = w.h, w.data
		h:advance(50)
		t.eq(card(w), nil, "a moment to look around first")
		local invitation = until_(w, 30, function()
			return card(w)
		end)
		t.ok(invitation and invitation:find("queen"), invitation)
		t.eq(data.settings.walk or "", "", "not begun yet")
		h:advance(12) -- nobody presses anything
		t.ok(data.settings.walk:find("^a"), "it starts by itself")
		local said = follow(w, t, 400)
		print("  " .. table.concat(said, "\n  "))
		t.ok(data.research.done.royal_court)
		t.ok(next(data.queens.owned), "she came")
		t.eq(#data.queens.equipped, 1, "and wears the crown")
		t.eq(
			data.amber,
			h:shared("Config/Goals").byId.learn_1.amber,
			"for free: only the goal of a first skill has paid"
		)
		t.ok(data.claims.queens_court)
		h:advance(200)
		t.eq(card(w), nil, "and then there is peace")
		h:assertClean()
	end,

	["the court comes once, also to who learned it before, and is not for sale"] = function(t)
		local h = Harness.new({ bots = false })
		h:runScripts("server")
		h:advance(0.1)
		local p = h:join("Old", 9)
		h:advance(0.5)
		local service = h:serverModule("Services/ColonyService")
		local data = service.get(p).data
		t.eq(data.inventory.queens_court, nil)
		service.get(p):set({ "research", "done", "royal_court" }, true)
		h:leave(p)
		h:advance(2)
		p = h:join("Old", 9)
		h:advance(1)
		data = service.get(p).data
		t.eq(data.inventory.queens_court, 1, "a gift")
		t.eq(h:request(p, "SellItem", "queens_court", 1), false)
		local ok, uid = h:request(p, "Place", "queens_court", 28, 2, 0)
		t.ok(ok, uid)
		h:advance(1)
		t.eq(h:request(p, "SellBuilding", uid), false)
		h:leave(p)
		h:advance(2)
		p = h:join("Old", 9)
		h:advance(1)
		t.eq(service.get(p).data.inventory.queens_court, nil, "once")
		h:assertClean()
	end,

	["the first time there is no more room: a free Granary, placed and at work in under half a minute, once"] = function(
		t
	)
		for _, why in { "full", "many" } do
			local w = boot({
				before = function(colony, h)
					rich(colony)
					colony.data.sugar = 100
					for i = 1, if why == "many" then 5 else 1 do
						colony:set({ "buildings", "80" .. i }, {
							id = "crumb_pile",
							x = 26 + i * 6,
							z = 2,
							rot = 0,
							built = true,
							stored = if why == "full" then 1e6 else 0,
							lastTick = 0,
							worker = false,
						})
					end
					h:serverModule("Bus").buildingsChanged:Fire(colony)
				end,
			})
			local h, data, p = w.h, w.data, w.player
			t.ok(
				until_(w, 100, function()
					return (card(w) or ""):find("free Granary for you")
				end),
				why
			)
			local began, carry = h.time, data.derived.carry.crumbs
			local said = follow(w, t, 60)
			print("  " .. table.concat(said, "\n  "), h.time - began)
			t.ok(h.time - began < 30, "short, with nobody reading faster than this")
			t.ok(data.settings.walksDone:find("e"))
			local uid
			for id, b in data.buildings do
				uid = if b.id == "granary" then id else uid
			end
			t.eq(data.buildings[uid].built, true, "it stands at once")
			t.ok(said[#said]:find("8,000"), said[#said])
			t.near(data.derived.carry.crumbs, carry + 8000, 1)
			t.eq({ data.kept.granary, data.dug.granary, data.claims.granary }, { 1, 1, true }, "for good")
			t.eq(data.stats.buy, nil)
			t.ok(data.sugar < 1000, "nothing was sold for it")
			-- and never another one
			t.eq(h:request(p, "TakeGranary"), false)
			t.ok(h:request(p, "PickUp", uid))
			t.ok(h:request(p, "SellItem", "granary", 1))
			t.eq(h:request(p, "TakeGranary"), false, "sold, and still no second one")
			w.Bridge.walk:Fire("granary")
			h:advance(4)
			t.ok(card(w), "asked for on the Help page")
			t.ok(not card(w):find("free"), card(w))
			t.eq(data.inventory.granary, nil)
			h:assertClean()
		end
	end,

	["no Granary is offered to who had one or started over, and none is given in the tutorial"] = function(t)
		for _, who in { "owner", "veteran", "beginner" } do
			local w = boot({
				before = function(colony, h)
					rich(colony)
					colony.data.sugar = 100
					colony.data.settings.walksDone = "abcdfghijklmnopqrstuvwxyz"
					colony:set({ "buildings", "801" }, {
						id = "crumb_pile",
						x = 26,
						z = 2,
						rot = 0,
						built = true,
						stored = 1e6,
						lastTick = 0,
						worker = false,
					})
					h:serverModule("Bus").buildingsChanged:Fire(colony)
					if who == "owner" then
						colony.data.index.granary = true
					elseif who == "veteran" then
						colony.data.prestige.level = 1
					else
						colony.data.settings.tutorial = 0
						colony.data.stats.play = 60
					end
				end,
			})
			if who == "beginner" then
				t.eq(w.h:request(w.player, "TakeGranary"), false)
				t.eq(w.data.inventory.granary, nil)
			else
				t.eq(
					until_(w, 200, function()
						local text = card(w)
						return text and text:find("Granary")
					end),
					nil,
					who
				)
				t.eq(
					w.h:request(w.player, "TakeGranary"),
					who == "veteran",
					"who asks on the Help page gets it"
				)
			end
			w.h:assertClean()
		end
	end,

	["Later brings it back once; Help and a new visit take it up again"] = function(t)
		local w = boot({ before = rich })
		local h, data = w.h, w.data
		local function offered(seconds)
			return until_(w, seconds, function()
				return card(w)
			end)
		end
		t.ok(offered(100))
		press(w, named(w.gui.Guide.Root, "Skip"))
		h:advance(2)
		t.eq(card(w), nil)
		t.eq(data.settings.walksLater, "a")
		data.stats.play = 0 -- nothing else to offer meanwhile
		t.eq(offered(400), nil, "not for a while")
		t.ok(offered(900), "once more") -- news of an event may be in its place for a while
		press(w, named(w.gui.Guide.Root, "Skip"))
		h:advance(2)
		t.eq(data.settings.walksDone, "a")
		w.Bridge.walk:Fire("queen")
		h:advance(3)
		t.ok(card(w), "whoever asks is shown")
		t.ok(data.settings.walk:find("^a"))
		press(w, named(w.gui.Guide.Root, "Skip"))
		h:advance(1)
		t.eq(data.settings.walk, "")
		h:assertClean()
	end,

	["a spell: through the Army window to a real cast, also after turning back once"] = function(t)
		local w = boot({
			before = function(colony)
				rich(colony)
				colony.data.queens.owned.nettle = 1
				colony.data.queens.equipped = { "nettle" }
			end,
		})
		local h, data = w.h, w.data
		w.Bridge.walk:Fire("spells")
		t.ok(until_(w, 20, function()
			if w.Guide.aimed == "spell:cast" then
				return true
			elseif w.gui:FindFirstChild("Guide") then
				obey(w)
			end
			return false
		end))
		w.Bridge.cancel:Fire()
		h:advance(2)
		t.ok(w.Guide.aimed, "the way back in")
		local said = follow(w, t, 90)
		print("  " .. table.concat(said, "\n  "))
		t.eq(data.spells.cast, 1)
		t.ok(data.settings.walksDone:find("s"))
		h:assertClean()
	end,

	["a fort: the map is on it and stays on it, whatever was chosen before, up to its own Recall button"] = function(
		t
	)
		for _, screen in { PHONE, roblox.Vector2.new(1280, 720) } do
			local w = boot({ viewport = screen, before = strong })
			local h, data = w.h, w.data
			local fort = "pebble_" .. w.colony.slot
			local other = "pebble_" .. w.colony.slot % 6 + 1
			local at = h:shared("Config/Territories").byId[fort].position
			local named_ = h:shared("Config/Territories").byId[fort].name
			local function map()
				return w.gui.Windows.Root:FindFirstChild("Map", true)
			end
			-- how far a place is from the middle of the map, and how big it is there
			local function off(id)
				local ground = map().Ground
				local node = ground:FindFirstChild(id, true)
				local zoom = ground:FindFirstChildWhichIsA("UIScale").Scale
				local yard = node.Parent.Size.X.Offset / 2
				local x = ground.Position.X.Offset + (node.Position.X.Offset - yard) * zoom
				local y = ground.Position.Y.Offset + (node.Position.Y.Offset - yard) * zoom
				local size = map().Size
				return math.abs(x - size.X.Offset / 2) + math.abs(y - size.Y.Offset / 2), zoom
			end
			local function shown() -- the place the panel is about
				for _, d in w.gui.Windows.Root:GetDescendants() do
					if d.Name == "Owner" and d.Parent and map() and not d:IsDescendantOf(map()) then
						for _, label in d.Parent:GetChildren() do
							if label:IsA("TextLabel") then
								return label.Text
							end
						end
					end
				end
				return nil
			end
			local function stage(words)
				t.ok(
					until_(w, 60, function()
						local text = card(w) or ""
						if text:find(words, 1, true) then
							return true
						elseif text:find("Go on", 1, true) or text:find("Next", 1, true) then
							obey(w)
						end
						return false
					end),
					`{words}: {card(w)}`
				)
			end
			-- Acorn Camp, all of the yard in sight
			w.Bridge.open:Fire("colony", "twig_" .. w.colony.slot)
			h:advance(1)
			w.Bridge.open:Fire(nil)
			h:advance(1)
			w.Bridge.walk:Fire("outpost")
			stage("Open Army!")
			w.Bridge.open:Fire("colony", "map") -- as the key 3 does
			stage("Tap the fort in the light")
			h:advance(2)
			local far, zoom = off(fort)
			t.ok(far < 4, `centred, {far} away`)
			t.ok(zoom >= 1.5, "zoomed in: " .. zoom)
			t.eq(w.Guide.aimed, "place:" .. fort)
			t.eq(map():FindFirstChild("Try", true).Visible, false, "no other advice")
			for _, node in map():GetDescendants() do -- a place is a circle and nothing else
				if node:IsA("TextButton") and node:GetAttribute("Round") then
					for _, d in node:GetDescendants() do
						local plain = d:IsA("Frame") and d.BackgroundTransparency < 1 and d.Name ~= "Serif"
						local line = d:FindFirstChildWhichIsA("UIStroke")
						if (plain or d:IsA("Frame") and line) and d.Name ~= "Serif" then
							t.ok(d:FindFirstChildWhichIsA("UICorner"), `{node.Name}: {d.Name} is not round`)
							t.ok(
								not line or line.LineJoinMode.Name == "Round",
								`{node.Name}: a square outline round {d.Name}`
							)
						end
					end
				end
			end
			press(w, w.Guide.find("place:" .. fort))
			stage("Press the bright button")
			t.eq(shown(), named_)
			press(w, w.Guide.find("place:twig_" .. w.colony.slot))
			h:advance(0.1)
			t.ok(shown() ~= named_, "somewhere else")
			h:advance(4)
			t.eq(shown(), named_, "brought back")
			press(w, w.Guide.find(w.Guide.aimed))
			h:advance(2)
			t.eq(data.armies["1"].target, fort)
			w.h:serverModule("World").set({ "territories", other, "owner" }, w.colony.id) -- another one is theirs too
			w.player.Character:PivotTo(roblox.CFrame.new(at.X, 4, at.Z))
			w.h:serverModule("World").set({ "territories", fort, "owner" }, w.colony.id)
			w.Bridge.open:Fire("colony", "twig_" .. w.colony.slot) -- a look at the camp meanwhile
			h:advance(2)
			w.Bridge.open:Fire(nil)
			stage("The fort is yours!")
			obey(w)
			stage("call your soldiers back")
			w.Bridge.open:Fire("colony", "map")
			stage("red Recall button")
			h:advance(2)
			t.eq(shown(), named_)
			t.eq(w.Guide.aimed, `send:1:{fort}`)
			t.ok(off(fort) < 4)
			local found = nil
			for _, d in w.Guide.find(w.Guide.aimed):GetDescendants() do
				found = found or d:IsA("TextLabel") and d.Text:find("^Recall")
			end
			t.ok(found, "it says Recall")
			press(w, w.Guide.find(w.Guide.aimed))
			h:advance(2)
			t.eq(data.armies["1"].target, nil)
			t.ok(not (card(w) or ""):find("Recall"), card(w))
			h:assertClean()
		end
	end,

	["every lesson can be asked for at any time and never locks anybody in"] = function(t)
		local w = boot({
			before = function(colony)
				colony.data.settings.walksDone = "abcdefghijklmno"
			end,
		})
		for _, walk in w.Walks.list do
			w.Bridge.walk:Fire(walk.id)
			w.h:advance(3)
			for _ = 1, 12 do
				local text = card(w)
				if text then
					t.ok(#text > 0 and #text <= 110, `{walk.id}: {text}`)
					local way = named(w.gui.Guide.Root, "Skip")
					t.ok(way, `{walk.id}: a way out`)
					obey(w)
				end
				w.h:advance(1)
			end
			w.Bridge.cancel:Fire()
			w.Bridge.open:Fire(nil)
			if card(w) then
				press(w, named(w.gui.Guide.Root, "Skip"))
				w.h:advance(1)
			end
			t.eq(card(w), nil, walk.id)
		end
		w.h:assertClean()
	end,

	-- Whoever owns it all already, or can pay for nothing, gets through every lesson: to its end, or to a wait that says so.
	["no lesson is a dead end, for the richest and for the poorest"] = function(t)
		local function wealthy(colony, h)
			local data = colony.data
			data.sugar, data.amber, data.protection = 1e12, 1e4, 0
			for _, def in h:shared("Config/Research").list do
				data.research.done[def.id] = true
			end
			for x = 0, 7 do
				for z = 0, 7 do
					if x < h:shared("Logic/Grid").CHUNKS and z < h:shared("Logic/Grid").CHUNKS then
						data.land[`{x},{z}`] = true
					end
				end
			end
			for i, id in { "queens_court", "tinker_burrow", "granary", "soldier_den" } do
				-- and everybody can see it, or no lesson could point at it
				h:serverModule("World").set(
					{ "plots", colony.slot, "buildings", "900" .. i },
					{ id = id, x = 2 + i * 7, z = 40, rot = 0, built = true }
				)
				colony:set({ "buildings", "900" .. i }, {
					id = id,
					x = 2 + i * 7,
					z = 40,
					rot = 0,
					built = true,
					stored = 0,
					lastTick = 0,
					worker = false,
				})
			end
			data.claims.queens_court = true
			data.queens.freeRollUsed = true
			data.stats.craft, data.stats.capture = 40, 60
			data.shop.items = {} -- and the shelf is empty
		end
		local function broke(colony)
			colony.data.sugar, colony.data.amber = 0, 0
			colony.data.shop.items = {}
		end
		for name, before in { rich = wealthy, poor = broke } do
			local w = boot({
				before = function(colony, h)
					colony.data.settings.walksDone = "abcdefghijklmnopqrstuvwxyz"
					before(colony, h)
				end,
			})
			w.State.me.settings.tips = false -- nothing is offered in between
			for _, walk in w.Walks.list do
				w.Bridge.walk:Fire(walk.id)
				w.h:advance(3)
				t.ok(card(w), `{name} {walk.id}: it begins`)
				local tag = w.gui.Guide.Root:FindFirstChild("Tag", true)
				t.ok(tag.Visible, `{name} {walk.id}: says its goal`)
				local text
				local over = until_(w, 120, function()
					if walk.id == "outpost" then
						local at = w.h:shared("Config/Territories").byId["pebble_" .. w.colony.slot].position
						w.player.Character:PivotTo(roblox.CFrame.new(at.X, 4, at.Z))
						if (card(w) or ""):find("^Run with") then -- they win
							local place = "pebble_" .. w.colony.slot
							w.h:serverModule("World").set({ "territories", place, "owner" }, w.colony.id)
						end
					end
					text = card(w) or text
					if w.gui:FindFirstChild("Guide") then
						obey(w)
					end
					local now = w.data.settings.walk or ""
					return now == "" or now:sub(-1) == "-"
				end)
				t.ok(over, `{name} {walk.id}: stuck at "{text}"`)
				w.Bridge.open:Fire(nil)
				w.Bridge.cancel:Fire()
				w.h:advance(2)
			end
			w.h:assertClean()
		end
	end,

	["a fight, a window and an event leave it on; after a long film it asks first"] = function(t)
		local w = boot({
			before = function(colony)
				rich(colony)
				colony.data.settings.walksDone = "a" -- no queen comes in between
			end,
		})
		w.Bridge.walk:Fire("shield")
		w.h:advance(3)
		local first = t.ok(card(w))
		w.h:serverModule("World").set({ "boss" }, { unit = "boss_mantis", name = "M", hp = 5, maxHp = 5 })
		w.h:serverModule("Services/ColonyService").get(w.player):toast("war", "Somebody attacks!")
		w.h:advance(2)
		t.eq(card(w), first, "a boss is no reason to stop")
		for _, toast in w.gui.Overlay.Root.Toasts:GetDescendants() do
			t.ok(not (toast:IsA("TextLabel") and toast.Text:find("attacks")), "and nobody shouts")
		end
		w.h:serverModule("World").set({ "boss" }, nil)
		w.Bridge.open:Fire("shop")
		w.h:advance(2)
		w.Bridge.open:Fire(nil)
		w.h:advance(2)
		t.eq(card(w), first, "nor is a window")
		w.Bridge.play:Fire(true)
		w.h:advance(5)
		t.eq(card(w), nil, "hidden during a game")
		w.Bridge.play:Fire(false)
		w.h:advance(1)
		t.eq(card(w), first, "a short one")
		w.Bridge.play:Fire(true)
		w.h:advance(80)
		w.Bridge.play:Fire(false)
		w.h:advance(10)
		t.eq(card(w), nil)
		t.ok(w.data.settings.walk:find("-$"), "it sleeps")
		local ask = until_(w, 30, function()
			return card(w)
		end)
		t.ok(ask and ask:find("go on"), ask)
		w.h:advance(12)
		t.eq(card(w), nil, "no answer is an answer")
		t.eq(w.data.settings.walk, "")
		w.h:assertClean()
	end,
}
