-- The real interface on a live headless server: every screen, the main buttons, and nothing left behind.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local deaf = require("../support/deaf")
local stall = require("../support/stall")

local arrange = require("../support/layout")
local PHONE = roblox.Vector2.new(812, 375)

local function boot(options)
	local h = Harness.new(options)
	if options and options.touch then
		local own = h:service("UserInputService")._props
		own.TouchEnabled, own.MouseEnabled, own.KeyboardEnabled = true, false, false
	end
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Maple", 7)
	h:advance(0.5)
	h:settle(p)
	h:runScripts("client", p)
	h:advance(1)
	local env = h:env("client", p)
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	local w = {
		h = h,
		player = p,
		env = env,
		client = client,
		State = client("State"),
		Bridge = client("Bridge"),
		gui = p.PlayerGui,
		Colonies = h:serverModule("Services/ColonyService"),
		sent = {}, -- requests made since the last look
		toasts = {},
	}
	w.colony = w.Colonies.get(p)
	local Net = h:shared("Net", env)
	local request = Net.request
	Net.request = function(name, ...)
		table.insert(w.sent, { name, ... })
		return request(name, ...)
	end
	w.Bridge.toast:Connect(function(kind, text)
		table.insert(w.toasts, `{kind}: {text}`)
	end)

	local function shown(inst)
		while inst and inst ~= w.gui do
			if inst:IsA("GuiObject") and not inst.Visible then
				return false
			end
			inst = inst.Parent
		end
		return true
	end
	-- the first visible button in a layer (or part of it) that has this name or text
	function w.button(layer, text, part)
		for _, d in (part or w.gui[layer]):GetDescendants() do
			if d:IsA("TextButton") and d.Name == text and shown(d) then
				return d
			elseif d:IsA("TextLabel") and d.Text == text and shown(d) then
				return d:FindFirstAncestorWhichIsA("TextButton")
			end
		end
		error(`no button "{text}" in {layer}`, 2)
	end
	function w.press(layer, text)
		h:fire(w.button(layer, text), "Activated")
		h:advance(0.3)
	end
	function w.has(layer, text)
		for _, d in w.gui[layer]:GetDescendants() do
			local says = if d:IsA("TextLabel")
				then d.Text
				elseif d.Name == "Name" or d.Name == "Letters" then d:GetAttribute("Text")
				else nil
			if says and says:find(text, 1, true) and shown(d) then
				return true
			end
		end
		return false
	end
	function w.open(name, detail)
		w.Bridge.open:Fire(name, detail)
		h:advance(0.15)
	end
	function w.stall() -- presses the prompt they stand at
		local id = stall(h, env, p)
		h:advance(0.3)
		return id
	end
	function w.panel()
		return w.gui.Windows.Root:FindFirstChild("Panel")
	end
	-- the last request with this name, and forgets the rest
	function w.last(name)
		local found
		for _, r in w.sent do
			if r[1] == name then
				found = r
			end
		end
		table.clear(w.sent)
		return found or error("no request " .. name, 2)
	end
	return w
end

-- As if the player had just come back with this to be told.
local function welcome(w, summary)
	summary.goods = summary.goods or {}
	w.client("Controllers/UIController").welcome(summary)
	w.h:advance(0.4)
end

local function screens(w)
	local out = {}
	for _, module in w.h:service("StarterPlayer").StarterPlayerScripts.Client.UI.Screens:GetChildren() do
		out[module.Name] = w.client("UI/Screens/" .. module.Name)
	end
	return out
end

local function tour(t, w)
	local n = 0
	for name, screen in screens(w) do
		n += 1
		w.open(name)
		t.ok(w.panel(), name .. " did not open")
		for _, tab in screen.tabs or {} do
			w.open(name, tab.id)
			t.ok(w.panel(), `{name}/{tab.id} did not open`)
			t.ok(#w.panel().Paper.Content:GetDescendants() > 0, `{name}/{tab.id} is empty`)
			w.h:advance(0.15)
			t.eq(table.concat(deaf(w.gui), "\n"), "", "buttons a finger cannot press")
		end
		w.press("Windows", "Close")
		t.eq(w.panel(), nil, name .. " did not close")
		w.h:assertClean()
	end
	t.eq(n, #w.h:service("StarterPlayer").StarterPlayerScripts.Client.UI.Screens:GetChildren(), "screens")
end

return {
	["windows leave the strip and the ground in sight, and fill a phone"] = function(t)
		for _, size in
			{
				PHONE,
				roblox.Vector2.new(932, 430),
				roblox.Vector2.new(1920, 1080),
				roblox.Vector2.new(1366, 768),
				roblox.Vector2.new(375, 667),
			}
		do
			local w = boot({ viewport = size })
			local View = w.client("UI/View")
			local share = View.windowWidth / View.width
			if View.compact then
				t.ok(share > 0.75, `{size}: {share} of the width`)
			else
				t.ok(share > 0.5 and share < 0.7, `{size}: {share} of the width`)
			end
			local top = View.windowY - View.windowHeight / 2
			local bottom = View.windowY + View.windowHeight / 2
			t.ok(View.compact or top >= 74, `{size}: clear of the top buttons, {top}`)
			t.ok(View.compact or bottom <= View.height - 100, `{size}: clear of the hotbar, {bottom}`)
			w.Bridge.open:Fire("shop")
			w.h:advance(1)
			local panel = w.gui.Windows.Root.Panel
			local zoom = panel:FindFirstChildOfClass("UIScale").Scale
			t.near(panel.Size.X.Offset * zoom, View.windowWidth, 1)
			w.h:assertClean()
		end
	end,
	["every screen and tab opens and closes"] = function(t)
		tour(t, boot())
	end,
	["and on a phone held upright"] = function(t)
		tour(t, boot({ viewport = roblox.Vector2.new(375, 667) }))
	end,
	["a phone that is turned keeps its window, the tab and the place in the list"] = function(t)
		local size = roblox.Vector2.new(812, 375)
		local w = boot({ viewport = size })
		w.open("shop", "barracks")
		w.h:advance(1)
		local function list()
			arrange(w.h, w.player) -- as Roblox does before every picture
			local best, most = nil, 0
			for _, d in w.gui.Windows:GetDescendants() do
				if d:IsA("ScrollingFrame") then
					local more = d.AbsoluteCanvasSize.Y - d.AbsoluteWindowSize.Y
					if more > most then
						best, most = d, more
					end
				end
			end
			return t.ok(best, "a list"), most
		end
		local before, most = list()
		before.CanvasPosition = roblox.Vector2.new(0, most / 2)
		local place = nil
		place = w.h:service("RunService").Heartbeat:Connect(function()
			arrange(w.h, w.player)
		end)
		for _, turned in { roblox.Vector2.new(size.Y, size.X), size } do
			w.h.viewport = turned
			w.h:fire(w.gui.Hud, "#AbsoluteSize")
			w.h:advance(1)
			t.eq(w.client("UI/View").upright, turned.Y > turned.X)
			t.ok(w.panel(), "the window is still there")
			local now, room = list()
			t.ok(now ~= before, "drawn anew")
			t.near(now.CanvasPosition.Y / room, 0.5, 0.1)
		end
		place:Disconnect()
		w.h:assertClean()
	end,
	["animation ends with the screen it belongs to, and LB and RB change tabs"] = function(t)
		local w = boot({ motion = true })
		local Motion = w.client("UI/Motion")
		w.h:advance(1)
		local before = Motion.count()
		t.ok(before > 10, `the HUD moves: {before}`)
		for _ = 1, 3 do
			w.open("shop")
			w.h:input(roblox.Enum.KeyCode.ButtonR1, "Begin")
			w.h:advance(0.2)
			t.ok(Motion.count() > before, "nothing of the HUD has gone")
			w.press("Windows", "Close")
		end
		w.h:advance(0.5)
		t.eq(Motion.count(), before)
		w.h:assertClean()
	end,

	["springs settle where they are sent, and a new target bends them"] = function(t)
		local w = boot({ motion = true })
		local Motion = w.client("UI/Motion")
		local value, highest = 0, 0
		local spring = Motion.spring(w.gui.Hud, 0, 3, 0.4, function(x)
			value = x
			highest = math.max(highest, x)
		end)
		spring.to(1)
		w.h:advance(0.05, 1 / 60)
		t.ok(value > 0 and value < 1, "on its way")
		w.h:advance(2, 1 / 60)
		t.eq(value, 1)
		t.ok(highest > 1.02, "overshoots")
		spring.kick(5)
		w.h:advance(2, 1 / 60)
		t.eq(value, 1, "comes back")
		w.h:advance(1, 0.5) -- a terrible frame rate
		spring.to(0)
		w.h:advance(5, 0.25)
		t.eq(value, 0, "never blows up")
	end,
	["hovering, pressing and closing leave nothing behind"] = function(t)
		local w = boot({ motion = true })
		local Motion = w.client("UI/Motion")
		w.h:advance(1)
		local function parts() -- a message of the game's own may come in meanwhile
			return #w.gui:GetDescendants() - #w.gui.Overlay.Root.Toasts:GetDescendants()
		end
		local count, before = Motion.count(), parts()
		for _ = 1, 3 do
			local shop = w.button("Hud", "Shop")
			w.h:fire(shop, "MouseEnter")
			w.h:fire(shop, "MouseMoved", 5, 5)
			w.h:fire(shop, "MouseButton1Down")
			w.h:fire(shop, "MouseButton1Up")
			w.press("Hud", "Shop")
			t.ok(w.panel(), "opens")
			w.h:fire(shop, "MouseLeave")
			w.Bridge.open:Fire(nil)
			t.eq(w.panel(), nil, "closed at once for the game")
			t.ok(w.gui.Windows.Root:FindFirstChild("Leaving"), "still dropping away on screen")
			w.h:advance(1)
			t.eq(w.gui.Windows.Root:FindFirstChild("Leaving"), nil)
		end
		w.h:advance(1)
		t.eq(Motion.count(), count)
		t.eq(parts(), before)
		w.h:assertClean()
	end,
	["Robux: a building of your choice, real prices, and a running boost on the HUD"] = function(t)
		local w = boot()
		w.open("shop", "barracks")
		local sign = utf8.char(0xE002)
		t.ok(not w.has("Windows", sign), "nothing is for sale before the products exist")
		w.open(nil)
		for _, env in { w.env, w.h:env("server") } do
			for i, product in w.h:shared("Config/Shop", env).products do
				product.id = 500 + i
			end
		end
		local product = w.client("UI/Store").product("building_common")
		w.h.robux = { [product.id] = 4 } -- on sale
		w.open("shop", "barracks")
		w.h:advance(0.3)
		w.press("Windows", sign .. "4")
		t.ok(w.last("WishBuilding"))
		t.eq(w.h.prompts[#w.h.prompts].product, product.id)
		for _, wish in w.colony.data.wishes do
			t.eq(w.h:shared("Config/Buildings").byId[wish].rarity, "Common")
		end
		w.open("premium", "boosts")
		w.press("Windows", "15 min   " .. sign .. "5")
		t.ok(w.h.prompts[#w.h.prompts].product ~= product.id)
		w.open(nil)
		w.colony:set({ "boosts", "sugar" }, w.h.epoch + w.h.time + 595)
		w.h:advance(0.6)
		t.ok(w.has("Hud", "9:5"), "time left")
		w.h:assertClean()
	end,
	["a pack only claims a saving that Roblox prices bear out"] = function(t)
		local w = boot()
		local Store, Shop = w.client("UI/Store"), w.h:shared("Config/Shop", w.env)
		local Economy = w.h:shared("Logic/Economy", w.env)
		for _, product in Shop.products do
			if product.group == "bundle" then
				local sugar, amber = 0, 0
				for _, part in Store.parts(product) do
					sugar += Economy.packSugar(w.State.me, part.grant.sugar, part.grant.hours)
					amber += part.grant.amber or 0
				end
				local held = Economy.packSugar(w.State.me, product.grant.sugar, product.grant.hours)
				t.ok(sugar <= held, `{product.key} counts {sugar} of {held} Sugar`)
				t.ok(amber <= (product.grant.amber or 0), product.key .. " Amber")
			end
		end
		w.open("premium", "deals")
		t.ok(not w.has("Windows", "SAVE"), "no claim before anything is for sale")
		w.open(nil)
		w.h.robux = {}
		for i, product in Shop.products do
			product.id = 500 + i
			w.h.robux[product.id] = product.robux
		end
		local part = Store.product("boost_speed_60")
		w.h.robux[part.id] = nil -- Roblox does not know this one
		w.open("premium", "deals")
		w.h:advance(0.3)
		t.ok(not w.has("Windows", "SAVE 75%"), "one price is missing")
		w.open(nil)
		w.h.robux[part.id] = part.robux
		w.open("premium", "deals")
		w.h:advance(0.3)
		t.ok(w.has("Windows", "SAVE 75%"), "19 instead of 49 + 9 + 9 + 9")
		w.h:assertClean()
	end,
	["every screen works at phone size on a developed colony"] = function(t)
		local w = boot({ viewport = PHONE })
		t.ok(w.client("UI/View").compact, "phone layout")
		local colony = w.colony
		colony:set({ "sugar" }, 1e7)
		colony:set({ "amber" }, 5000)
		for id, n in { crumb_pile = 3, seed_cache = 2, soldier_den = 2, toadstool = 4 } do
			colony:set({ "inventory", id }, n)
		end
		for _, id in { "crumbs", "honey", "berry" } do
			colony:set({ "materials", id }, 900)
		end
		w.h:advance(0.5)
		tour(t, w)
	end,

	["twenty opens leave no connection, observer, timer or instance behind"] = function(t)
		local w = boot()
		local State, h = w.State, w.h
		local observers = 0
		local observe = State.observe
		State.observe = function(...)
			local stop = observe(...)
			observers += 1
			return function()
				observers -= 1
				stop()
			end
		end
		local function measure()
			h:advance(2)
			local handlers = 0
			local function count(inst)
				for _, signal in rawget(inst, "_signals") or {} do
					handlers += #signal.handlers
				end
			end
			for _, service in h.services do
				count(service)
			end
			for _, d in w.gui:GetDescendants() do
				count(d)
			end
			return {
				observers = observers,
				handlers = handlers,
				timers = #h.timers,
				instances = #w.gui:GetDescendants(),
			}
		end
		local names = {}
		for name in screens(w) do
			table.insert(names, name)
		end
		table.sort(names)
		for _, name in names do -- warm caches first
			w.open(name)
		end
		w.open(nil)
		local before = measure()
		for i = 1, 20 do
			w.open(names[i % #names + 1])
			w.Bridge.selected:Fire("1")
			h:advance(0.1)
			w.Bridge.selected:Fire(nil)
			w.open(nil)
		end
		local after = measure()
		for key, value in before do
			t.ok(after[key] <= value + 2, `{key} grew from {value} to {after[key]}`)
		end
		h:assertClean()
	end,

	["buying from the shop, placing from the hotbar and pinning"] = function(t)
		local w = boot()
		local sugar = w.State.me.sugar
		w.press("Hud", "Buy")
		w.h:advance(0.5)
		t.eq(w.panel(), nil, "the button only leads to the stall")
		t.eq(w.stall(), "shop")
		t.ok(w.has("Windows", "Crumb Pile"), "shop lists the Crumb Pile")
		w.press("Windows", "150")
		t.eq(w.last("BuyItem")[2], "crumb_pile")
		t.eq(w.State.me.inventory.crumb_pile, 3)
		t.eq(w.State.me.sugar, sugar - 150)

		local placing
		w.Bridge.place:Connect(function(id)
			placing = id
		end)
		w.press("Hud", "Crumb Pile")
		t.eq(placing, "crumb_pile")
		t.eq(w.panel(), nil, "placing closes the window")

		w.Bridge.cancel:Fire()
		w.press("Hud", "Stash")
		w.press("Windows", "Pin")
		t.eq(w.last("SetSetting")[2], "pin4")
		t.eq(w.client("UI/Facts").hotbar(w.State.me, 5)[1], w.State.me.settings.pin4)
		w.h:assertClean()
	end,

	["selling, and a refused request shows why"] = function(t)
		local w = boot()
		w.colony:set({ "materials", "crumbs" }, 100)
		w.h:advance(0.3)
		local sugar = w.State.me.sugar
		w.press("Hud", "Auto Sell") -- a way into the window without going anywhere
		w.open("sell", "sell")
		w.press("Windows", "Sell")
		t.eq(w.State.me.materials.crumbs, 100, "not from home")
		w.press("Windows", "Go to the Market Log to sell")
		t.eq(w.last("Teleport")[2], "sell")
		w.h:advance(0.5)
		t.eq(w.panel(), nil, "there the merchant is asked")
		w.stall()
		w.press("Windows", "Sell")
		t.eq(w.last("Sell")[2], "crumbs")
		t.eq(w.State.me.materials.crumbs or 0, 0)
		t.ok(w.State.me.sugar > sugar, "sold")

		w.open("shop", "codes")
		local box = w.panel():FindFirstChildWhichIsA("TextBox", true)
		box.Text = "NOPE"
		w.press("Windows", "Redeem")
		t.eq(w.last("RedeemCode")[2], "NOPE")
		t.ok(w.toasts[#w.toasts]:find("^bad: "), "refusal toast")
		t.ok(w.gui.Overlay.Root.Toasts:FindFirstChildWhichIsA("GuiObject"), "toast is drawn")
		w.h:assertClean()
	end,

	["Send army 1 here, then recall it"] = function(t)
		local w = boot()
		local slot = w.client("UI/Facts").slotOf(w.State.world, "7")
		w.Bridge.territoryTapped:Fire("twig_" .. slot)
		w.h:advance(0.4)
		w.press("Windows", "Send Army 1")
		t.ok(w.has("Overlay", "Attack anyway"), "far too strong: asks first")
		for _, r in w.sent do
			t.ok(r[1] ~= "SendArmy", "and waits for the answer")
		end
		w.press("Overlay", "Attack anyway")
		local sent = w.last("SendArmy")
		t.eq(tostring(sent[2]), "1")
		t.eq(sent[3], "twig_" .. slot)
		t.eq(w.State.me.armies["1"].target, "twig_" .. slot)
		w.press("Windows", "Recall Army 1")
		t.eq(w.State.me.armies["1"].target, nil)
		w.h:assertClean()
	end,

	["the building card asks before selling"] = function(t)
		local w = boot()
		local uid
		for id in w.State.me.buildings do
			uid = id
		end
		w.Bridge.selected:Fire(uid)
		w.h:advance(0.3)
		t.ok(w.has("Hud", "Egg Chamber"), "card")
		w.press("Hud", "Move [F]")
		w.Bridge.cancel:Fire()
		w.Bridge.selected:Fire(uid)
		w.h:advance(0.3)
		w.h:fire(w.button("Hud", "Remove +15 [X]", w.gui.Hud.Root.Building), "Activated")
		w.h:advance(0.4)
		t.ok(w.State.me.buildings[uid], "not sold before the answer")
		t.ok(w.gui.Overlay.Root:FindFirstChild("Dialog", true), "asks first")
		w.press("Overlay", "Remove")
		t.eq(w.State.me.buildings[uid], nil, "sold")
		t.eq(w.gui.Hud.Root:FindFirstChild("Building"), nil, "card closes with its building")
		w.h:assertClean()
	end,

	["the Stash: a shelf for each kind, details on a tap, and one tap to place"] = function(t)
		local w = boot()
		w.colony:set({ "settings", "tutorial" }, 100)
		w.colony:set({ "inventory" }, { crumb_pile = 3, seed_cache = 1, egg_chamber = 1, wasp_nest = 1 })
		w.colony:set({ "dug", "crumb_pile" }, 2)
		local standing = 0
		for _, b in w.colony.data.buildings do
			standing += if b.id == "egg_chamber" and b.built then 1 else 0
		end
		w.colony:set({ "dug", "egg_chamber" }, standing + 1)
		w.open("inventory")
		w.h:advance(1)
		local function named(name)
			return w.gui.Windows:FindFirstChild(name, true)
		end
		for kind, ids in
			{
				forager = { "crumb_pile", "seed_cache" },
				chamber = { "egg_chamber" },
				barracks = { "wasp_nest" },
			}
		do
			local shelf = t.ok(named("Shelf_" .. kind), kind)
			for _, id in ids do
				t.ok(shelf:FindFirstChild("Tile_" .. id, true), `{id} is on {kind}`)
			end
		end
		t.eq(named("Shelf_decor"), nil, "nothing for what is not there")
		t.eq(named("Filter_all"), nil, "no filters for a handful")
		local function pick(id)
			w.h:fire(named("Tile_" .. id).Pick, "Activated")
			w.h:advance(0.3)
		end
		pick("crumb_pile")
		t.ok(w.has("Windows", "2 of 3 stand at once"))
		pick("egg_chamber")
		t.ok(w.has("Windows", "Stands at once"))
		pick("wasp_nest")
		t.ok(w.has("Windows", "First dig: "))
		w.press("Windows", "Pin")
		t.ok(w.has("Windows", "Pinned"))

		w.colony:set({ "inventory", "toadstool" }, 2)
		w.colony:set({ "inventory", "seed_cache" }, nil)
		w.h:advance(0.3)
		t.ok(named("Shelf_decor") and not named("Tile_seed_cache"))

		local placed
		w.Bridge.place:Connect(function(id)
			placed = id
		end)
		w.h:fire(w.button("Windows", "Place", named("Tile_toadstool")), "Activated")
		t.eq(placed, "toadstool")
		w.h:assertClean()
	end,

	["the Stash of an old colony can be looked through by kind"] = function(t)
		local w = boot()
		local all, storage = {}, 0
		local Kinds = w.client("UI/Kinds")
		for _, def in w.h:shared("Config/Buildings").list do
			all[def.id] = 2
			storage += if Kinds.of(def).id == "storage" then 1 else 0
		end
		w.colony:set({ "inventory" }, all)
		w.open("inventory")
		w.h:advance(3)
		local shelves = w.gui.Windows:FindFirstChild("Shelves", true)
		local function tiles()
			local n = 0
			for _, shelf in shelves:GetChildren() do
				if shelf.Name:find("^Shelf_") and shelf.Visible then
					for _, d in shelf:GetDescendants() do
						n += if d.Name:find("^Tile_") then 1 else 0
					end
				end
			end
			return n
		end
		local total = 0
		for _ in all do
			total += 1
		end
		t.eq(tiles(), total)
		w.press("Windows", "Filter_storage")
		t.eq(tiles(), storage)
		w.press("Windows", "Filter_all")
		t.eq(tiles(), total)
		w.h:assertClean()
	end,

	["dear buildings ask before they are sold, until the box is ticked"] = function(t)
		local w = boot()
		w.colony:set({ "settings", "tutorial" }, 100)
		w.colony:set({ "inventory" }, { crumb_pile = 3, elder_root = 5, wasp_nest = 1 })
		w.colony:set({ "kept", "elder_root" }, 1)
		w.open("inventory")
		w.h:advance(1)
		local function have(id)
			return w.colony.data.inventory[id] or 0
		end
		local function asked()
			return w.gui.Overlay.Root:FindFirstChild("Dialog", true) ~= nil
		end
		local function sell(id)
			w.h:fire(w.gui.Windows:FindFirstChild("Tile_" .. id, true).Pick, "Activated")
			w.h:advance(0.2)
			w.press("Windows", "Remove")
			w.h:advance(0.5)
		end
		w.colony.data.derived.output = {}
		sell("elder_root")
		t.ok(asked() and w.has("Overlay", "You lose your Elder Root"))
		w.press("Overlay", "Keep it")
		t.ok(not asked())
		t.eq(have("elder_root"), 5)
		sell("elder_root")
		w.press("Overlay", "Remove")
		t.eq(have("elder_root"), 4)
		sell("elder_root")
		w.press("Overlay", "Check")
		w.press("Overlay", "Keep it")
		sell("elder_root")
		t.ok(asked(), "a no with the box ticked changes nothing")
		w.press("Overlay", "Check")
		w.press("Overlay", "Remove")
		t.eq(have("elder_root"), 3)
		sell("elder_root")
		sell("elder_root")
		t.eq(have("elder_root"), 1, "no question any more")
		sell("elder_root")
		t.ok(asked() and w.has("Overlay", "permanent"), "the permanent one still asks")
		t.eq(w.gui.Overlay.Root:FindFirstChild("Check", true), nil, "and cannot be silenced")
		w.press("Overlay", "Keep it")
		w.h:advance(w.h:shared("Config/Game").SELL_ASK.QUIET + 1, 5)
		w.colony:set({ "inventory", "elder_root" }, 2)
		w.h:advance(0.3)
		sell("elder_root")
		t.ok(asked(), "asks again after half an hour")
		w.h:assertClean()
	end,

	["what is dear: rare enough, or many minutes of income"] = function(t)
		local w = boot()
		local Facts, Buildings = w.client("UI/Facts"), w.h:shared("Config/Buildings")
		local me = w.h:shared("Net/Patch").clone(w.State.me)
		me.kept = {}
		me.buildings = { ["1"] = { id = "berry_patch", built = true } }
		local function earn(sugarPerMinute)
			me.derived.incomeMult = 1
			me.derived.output = { ["1"] = { rate = 1, cap = 1 } }
			local one = w.h:shared("Logic/Economy").hourly(me, {}) / 60
			me.derived.output["1"].rate = sugarPerMinute / one
		end
		local nest = Buildings.get("wasp_nest")
		me.inventory = { wasp_nest = 3, elder_root = 1 }
		earn(nest.cost / 5)
		t.ok(not Facts.dear(me, nest, 1), "five minutes")
		t.ok(Facts.dear(me, nest, 3), "fifteen")
		earn(nest.cost / 20)
		t.ok(Facts.dear(me, nest, 1))
		earn(1e18)
		t.ok(not Facts.dear(me, nest, 3) and Facts.dear(me, Buildings.get("elder_root"), 1))
		me.kept.wasp_nest = 1
		t.ok(Facts.dear(me, nest, 3) and not Facts.dear(me, nest, 2), "a permanent one is always dear")
	end,

	["offline earnings, a queen and an ally request pop up"] = function(t)
		local w = boot()
		local Net = w.h:shared("Net")
		w.colony:set({ "materials", "crumbs" }, 40)
		w.h:advance(0.3)
		welcome(w, { seconds = 5400, goods = { crumbs = 1200 }, amber = 2 })
		w.h:advance(0.5)
		t.ok(w.has("Overlay", "Welcome back!"), "offline popup")
		t.ok(w.has("Overlay", "+1.2K"), "amount")
		w.press("Overlay", "Claim!")
		w.press("Overlay", "Go and sell!")
		w.h:advance(0.5)
		t.ok(not w.has("Overlay", "Welcome back!"), "closed")
		t.eq(w.last("Teleport")[2], "sell")
		t.eq(w.State.me.materials.crumbs, 40, "nothing is sold from afar")
		t.eq(w.stall(), "sell")
		t.ok(w.panel(), "the merchant's window")
		w.press("Windows", "Close")
		Net.fire(
			w.player,
			"Effect",
			"queenRoll",
			{ id = "clove", duplicate = false, level = 1, amber = 0, full = false }
		)
		w.h:advance(6)
		t.ok(w.has("Overlay", "Clove"), "queen shown")
		w.press("Overlay", "Lovely!")
		w.h:assertClean()
	end,

	["a queen who comes again: keep or refund in her reveal or in the court, also with a controller"] = function(
		t
	)
		local w = boot()
		local Gui = w.h:service("GuiService")
		local queens = w.colony.data.queens
		local function comes(duplicate)
			w.colony:set({ "queens" }, {
				owned = { clove = 1 },
				met = { clove = true },
				equipped = {},
				rolls = 9,
				freeRollUsed = true,
				pending = if duplicate then { id = "clove", refund = 62 } else nil,
			})
			queens = w.colony.data.queens
			w.h:shared("Net").fire(
				w.player,
				"Effect",
				"queenRoll",
				{ id = "clove", duplicate = duplicate, level = 2, amber = 62, full = false }
			)
		end
		w.open("queens")
		w.h.lastInputType = roblox.Enum.UserInputType.Gamepad1
		local invite = w.gui.Windows:FindFirstChild("Glint", true)
		Gui.SelectedObject = invite
		comes(true)
		w.h:advance(1)
		t.ok(Gui.SelectedObject ~= invite, "A must not invite another one behind the reveal")
		t.ok(not w.has("Windows", "came again"), "the court gives nothing away")
		w.h:advance(5)
		t.ok(Gui.SelectedObject:IsDescendantOf(w.gui.Overlay))
		w.press("Overlay", "Keep her")
		w.h:advance(0.5)
		t.eq(queens.owned.clove, 2)
		t.eq(queens.pending, nil)
		t.ok(not w.has("Overlay", "Clove"), "closed")
		t.ok(Gui.SelectedObject == invite, "back where it was")
		-- the same question without the reveal, as after a lost connection
		w.colony:set({ "queens", "pending" }, { id = "clove", refund = 62 })
		w.h:advance(0.6)
		t.ok(w.has("Windows", "Clove came again"))
		w.press("Windows", "Refund 62")
		t.eq(w.colony.data.amber, 62)
		t.eq(queens.owned.clove, 2)
		t.ok(not w.has("Windows", "came again"))
		t.ok(w.has("Windows", "Invite: 125"))
		w.h:assertClean()
	end,

	["queens are sold in their menu: a rare or last one asks first"] = function(t)
		local w = boot()
		w.colony:set({ "queens", "owned" }, { clove = 2, umbra = 1 })
		w.colony:set({ "queens", "met" }, { clove = true, umbra = true })
		w.open("queens", "queens")
		w.press("Windows", "Sell 20")
		t.eq(w.colony.data.queens.owned.clove, 1, "a spare one goes at once")
		t.eq(w.colony.data.amber, 20)
		w.press("Windows", "Sell 20")
		t.eq(w.colony.data.queens.owned.clove, 1)
		t.ok(w.has("Overlay", "Sell Clove?"))
		w.press("Overlay", "Sell")
		t.eq(w.colony.data.queens.owned.clove, nil)
		w.h:advance(0.3)
		t.ok(w.has("Windows", "Not here now"))
		w.press("Windows", "Sell 40")
		w.press("Overlay", "Keep her")
		t.eq(w.colony.data.queens.owned.umbra, 1)
		w.h:assertClean()
	end,

	["the welcome window: every kind of news, on a turned phone, with a controller"] = function(t)
		local w = boot()
		local Gui = w.h:service("GuiService")
		w.colony:set({ "materials" }, {})
		w.colony:set({ "daily" }, { day = 1e9, claimed = 1 })
		w.h:advance(0.3)
		welcome(w, {
			seconds = 5,
			goods = {},
			built = {},
			research = {},
			sugar = 0,
			starting = 0,
			amber = 0,
			quests = 0,
		})
		t.ok(w.has("Overlay", "Good to see you again, Maple"), "even after a moment")
		t.ok(w.has("Overlay", "Foragers keep working while you are away"), "how to earn more")
		w.press("Overlay", "Great!")
		welcome(w, {
			seconds = 40000,
			sugar = 5000,
			built = { mud_kiln = 1, nursery = 2 },
			starting = 3,
			research = { "crowd_1" },
			quests = 6,
		})
		for _, text in { "+5K", "Mud Kiln", "2x Nursery", "Cosier Chambers", "+6 Amber", "3 more buildings" } do
			t.ok(w.has("Overlay", text), text)
		end
		w.h.viewport = PHONE
		w.h:fire(w.gui.Hud, "#AbsoluteSize")
		w.h:advance(0.5)
		t.ok(w.has("Overlay", "Mud Kiln"), "still there after turning the phone")
		Gui.SelectedObject = nil
		w.h.lastInputType = roblox.Enum.UserInputType.Gamepad1
		w.h:fire(w.h:service("UserInputService"), "LastInputTypeChanged", w.h.lastInputType)
		t.ok(
			Gui.SelectedObject and Gui.SelectedObject:IsDescendantOf(w.gui.Overlay),
			"a controller can press it"
		)
		w.h:input(roblox.Enum.KeyCode.ButtonB, "Begin")
		w.h:advance(0.3)
		t.ok(not w.has("Overlay", "Welcome back!"), "B closes it")
		w.h.viewport = roblox.Vector2.new(1920, 1080)
		w.h:fire(w.gui.Hud, "#AbsoluteSize")
		w.h:advance(0.5)
		t.ok(not w.has("Overlay", "Welcome back!"), "and it stays closed")
		-- the daily reward is a press away
		w.colony:set({ "daily" }, { day = 0, claimed = 1 })
		w.h:advance(0.3)
		welcome(w, { seconds = 90 })
		t.ok(w.has("Overlay", "Today's daily reward: Peacock Stage, number 1 of 3!"), "worth opening")
		w.press("Overlay", "Get Peacock Stage!")
		w.h:advance(0.3)
		t.ok(w.has("Windows", "Daily Rewards"))
		-- an ordinary day names the next star
		w.colony:set({ "daily" }, { day = 0, claimed = 2 })
		w.h:advance(0.3)
		welcome(w, { seconds = 90 })
		t.ok(w.has("Overlay", "Tomorrow: Rainbow Falls, number 1 of 3!"), "and what is next")
		w.press("Overlay", "Daily reward")
		w.open(nil)
		-- with the set complete it is Amber
		w.colony:set({ "inventory", "rainbow_falls" }, 3)
		w.h:advance(0.3)
		welcome(w, { seconds = 90 })
		t.ok(w.has("Overlay", "Tomorrow: +80 Amber! You have all 3 of the Rainbow Falls"))
		w.press("Overlay", "Later")
		w.colony:set({ "daily" }, { day = 0, claimed = 3 })
		w.h:advance(0.3)
		welcome(w, { seconds = 90 })
		w.press("Overlay", "Get 80 Amber!")
		w.h:assertClean()
	end,
	["a star day says how much of the set one has, and shows the Amber once it is complete"] = function(t)
		for _, size in { roblox.Vector2.new(1920, 1080), PHONE } do
			local w = boot({ viewport = size })
			w.colony:set({ "inventory", "peacock_stage" }, 3)
			w.colony:set({ "inventory", "rainbow_falls" }, 2)
			w.open("daily")
			w.h:advance(0.3)
			for _, text in { "+60 Amber", "3 of 3", "You have all 3!", "Rainbow Falls", "2 of 3" } do
				t.ok(w.has("Windows", text), text)
			end
			w.press("Windows", "CLAIM") -- day 1
			w.h:advance(0.5)
			t.ok(w.has("Overlay", "+60 Amber") and w.has("Overlay", "Peacock Stage: you have all 3!"))
			w.press("Overlay", "Great!")
			w.colony:set({ "daily", "day" }, 0)
			w.h:advance(1.2)
			w.press("Windows", "CLAIM") -- day 2: Amber
			w.h:advance(0.5)
			t.ok(w.has("Overlay", "You have all 3 of the Peacock Stage, so here is Amber!"))
			t.ok(w.has("Overlay", "+60 Amber"))
			w.press("Overlay", "Great!")
			w.colony:set({ "daily" }, { day = 0, claimed = 3 })
			w.h:advance(1.2)
			w.press("Windows", "CLAIM") -- day 4: the last of the set
			w.h:advance(0.5)
			t.ok(w.has("Overlay", "That makes all 3!"))
			t.ok(w.has("Overlay", "+20K Sugar"), "day 5 tomorrow")
			w.h:assertClean()
		end
	end,
	["daily rewards show the stars from the first day, and a claim shows what tomorrow brings"] = function(t)
		for _, size in { roblox.Vector2.new(1920, 1080), PHONE } do
			local w = boot({ viewport = size })
			w.open("daily")
			w.h:advance(0.3)
			for _, text in { "Peacock Stage", "Rainbow Falls", "Legendary", "Mythic", "TODAY", "TOMORROW" } do
				t.ok(w.has("Windows", text), text)
			end
			w.press("Windows", "CLAIM")
			w.h:advance(0.5)
			t.ok(w.has("Overlay", "Come back tomorrow for THIS"), "the star of day 2")
			t.ok(w.has("Overlay", "Peacock Stage"))
			w.press("Overlay", "Great!")
			t.ok(w.has("Windows", "Peacock Stage in"), "counting down")
			w.colony:set({ "daily", "day" }, 0) -- a night has passed
			w.h:advance(1.2)
			w.press("Windows", "CLAIM")
			w.h:advance(0.5)
			t.ok(w.has("Overlay", "And the day after: the Rainbow Falls!"))
			local placing
			w.Bridge.place:Connect(function(id)
				placing = id
			end)
			w.press("Overlay", "Place it!")
			t.eq(placing, "peacock_stage", "straight into the ground")
			t.ok(not w.has("Overlay", "Day 2!"), "closed")
			w.h:assertClean()
		end
	end,
	["every pack shows its buildings before and after it is bought"] = function(t)
		local w = boot()
		local Shop, Buildings = w.h:shared("Config/Shop", w.env), w.h:shared("Config/Buildings", w.env)
		local Net = w.h:shared("Net")
		w.open("premium", "deals")
		w.h:advance(1)
		local card = {}
		for _, d in w.gui.Windows:GetDescendants() do
			card[d.Name] = d
		end
		for _, product in Shop.products do
			if product.group ~= "bundle" then
				continue
			end
			local texts = {}
			for _, d in card[product.key]:GetDescendants() do
				if d:IsA("TextLabel") then
					texts[d.Text] = true
				end
			end
			Net.fire(w.player, "Effect", "purchase", product.key)
			w.h:advance(0.5)
			t.ok(w.has("Overlay", "All yours!"), product.key)
			for id, count in product.grant.buildings do
				local def = Buildings.get(id)
				t.ok(texts[def.name] and texts[def.rarity], `{def.name} on the card of {product.key}`)
				t.ok(count == 1 or texts["x" .. count], `how many {def.name}`)
				t.ok(
					w.has("Overlay", def.name) and w.has("Overlay", def.rarity),
					def.name .. " in the window"
				)
			end
			w.press("Overlay", "Later")
			t.ok(not w.has("Overlay", "All yours!"), "closed")
		end
		w.h:assertClean()
	end,
	["turning the device rebuilds the interface and keeps the screen open"] = function(t)
		local w = boot()
		w.open("sell", "auto")
		w.h.viewport = PHONE
		w.h:fire(w.gui.Hud, "#AbsoluteSize")
		w.h:advance(1)
		t.ok(w.client("UI/View").compact, "phone layout")
		t.ok(w.panel(), "still open")
		t.ok(w.has("Windows", "Auto Sell"), "same tab")
		w.h:assertClean()
	end,
	["the goal folds into a pill that keeps count, unfolds to be claimed, and stays as it was left"] = function(
		t
	)
		for _, size in { PHONE, roblox.Vector2.new(1920, 1080) } do
			local w = boot({ viewport = size })
			local h, View = w.h, w.client("UI/View")
			local goal = w.gui.Hud.Root.Hud.Goal
			local first = h:shared("Config/Goals").byId.foragers_4 -- one that counts
			w.colony:set({ "stats", "power" }, 150) -- the next one is still to be reached
			w.colony:set({ "claims", "goal_learn_1" }, true)
			w.colony:set({ "claims", "goal_capture_2" }, true)
			h:advance(0.5)
			local function pile(i)
				w.colony:set({ "buildings", "g" .. i }, {
					id = "crumb_pile",
					x = 16 + i * 5,
					z = 16,
					rot = 0,
					built = true,
					stored = 0,
					lastTick = 0,
					worker = false,
				})
				h:advance(0.5)
			end
			local wide = goal.Size.X.Offset
			t.ok(w.has("Hud", first.text) and w.has("Hud", "0/4"))
			w.press("Hud", "GoalSize")
			h:advance(1)
			t.ok(goal.Visible and goal.Size.X.Offset < wide / 2, "a slim pill")
			t.ok(goal.Size.Y.Offset * View.scale >= 43.5, "still easy to tap")
			t.ok(goal:FindFirstChild("GoalSize", true).Size.X.Offset * View.scale >= 43.5)
			t.ok(w.has("Hud", "0/4") and not w.has("Hud", first.text), "count without words")
			t.eq(w.colony.data.settings.goalSmall, true, "saved")
			pile(1)
			t.ok(w.has("Hud", "1/4"), "keeps counting")
			-- a phone that is turned builds everything anew
			h.viewport = roblox.Vector2.new(size.X + 100, size.Y)
			h:fire(w.gui.Hud, "#AbsoluteSize")
			h:advance(1)
			goal = w.gui.Hud.Root.Hud.Goal
			t.ok(goal.Size.X.Offset < wide / 2, "remembered")

			w.press("Hud", "Goal")
			t.eq(w.panel(), nil, "a tap on the pill only opens it again")
			t.ok(w.has("Hud", first.text))
			t.eq(w.colony.data.settings.goalSmall, false)
			w.press("Hud", "GoalSize")

			for i = 2, 4 do
				pile(i)
			end
			t.ok(w.has("Hud", `Done! +{first.amber} Amber`), "says so without being opened")
			local before = w.colony.data.amber
			if size.X > 1000 then
				w.press("Hud", "Goal")
				t.eq(w.colony.data.amber, before + first.amber, "one tap claims")
			else
				h:advance(2)
				t.eq(w.colony.data.amber, before + first.amber, "it comes by itself, once")
			end
			h:advance(0.5)
			t.ok(w.has("Hud", h:shared("Config/Goals").byId.queen_1.text), "a look at the next one")
			h:advance(5)
			t.ok(not w.has("Hud", h:shared("Config/Goals").byId.queen_1.text), "then small again")
			t.ok(goal.Visible and w.colony.data.settings.goalSmall)
			h:assertClean()
		end
	end,
	["a folded goal makes room for the tutorial like an open one"] = function(t)
		local w = boot()
		w.colony:set({ "settings", "goalSmall" }, true)
		w.colony:set({ "settings", "tutorial" }, 0)
		w.h:advance(0.5)
		local hud = w.gui.Hud.Root.Hud
		t.eq(hud.Goal.Visible, false)
		w.colony:set({ "settings", "tutorial" }, 100)
		w.h:advance(0.5)
		t.ok(hud.Goal.Visible)
	end,
	["the Buy button rings once for a delivery, and only when that is news"] = function(t)
		local w = boot({ motion = true })
		local h = w.h
		local rung = {}
		w.Bridge.sound:Connect(function(name)
			if name == "restock" or name == "notify" then
				table.insert(rung, name)
			end
		end)
		local body = w.button("Hud", "Buy"):FindFirstChild("Body")
		local shop = w.button("Hud", "Shop")
		local function deliver()
			table.clear(rung)
			w.colony:set({ "shop", "restockAt" }, w.colony.data.shop.restockAt + 300)
			local most = 0
			for _ = 1, 20 do
				h:advance(1 / 30, 1 / 60)
				most = math.max(most, math.abs(body.Rotation))
			end
			return most
		end
		local function badge()
			for _, d in shop:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == "!" then
					return d.Parent.Visible
				end
			end
			return false
		end
		t.ok(deliver() < 0.1, "not while joining")
		t.eq(#rung, 0)
		h:advance(12)
		local swing = deliver()
		t.ok(swing > 2 and swing < 8, `swings {swing} degrees`)
		t.eq(rung, { "restock" })
		t.ok(badge())
		h:advance(3)
		t.ok(math.abs(body.Rotation) < 0.1, "at rest again")
		t.ok(badge(), "until the shop is opened")
		w.open("shop")
		t.ok(not badge())
		t.ok(deliver() < 0.1, "nothing while they look at the shelves")
		t.eq(#rung, 0)
		t.ok(not badge())
		w.press("Windows", "Close")
		h:service("GuiService")._props.ReducedMotionEnabled = true
		t.ok(deliver() < 0.1, "no wiggle with reduced motion")
		t.eq(rung, { "restock" }, "but it still sounds")
		h:service("GuiService")._props.ReducedMotionEnabled = false
		w.colony:set({ "settings", "tutorial" }, 0)
		h:advance(0.5)
		t.ok(deliver() < 0.1, "never in the tutorial")
		t.eq(#rung, 0)
		w.colony:set({ "settings", "tutorial" }, 100)
		h:advance(0.5)
		-- the message about it leaves the sound to the button
		table.clear(rung)
		w.client("Bridge").toast:Fire("quiet", "Shop has restocked!")
		h:advance(0.2)
		t.ok(w.has("Overlay", "Shop has restocked!"))
		t.eq(#rung, 0)
		h:assertClean()
	end,
	["phones show images instead of live models once they are uploaded, computers never do"] = function(t)
		local Desktop = roblox.Vector2.new(1920, 1080)
		for _, case in { { PHONE, true }, { PHONE, false }, { Desktop, true } } do
			local w = boot({ viewport = case[1] })
			local Pictures = w.h:shared("Config/Pictures", w.env)
			for i in Pictures.sheets do
				Pictures.sheets[i] = if case[2] then 1000 + i else 0
			end
			w.Bridge.open:Fire("index")
			w.h:advance(2)
			local images, live = 0, 0
			for _, d in w.gui.Windows:GetDescendants() do
				if d:FindFirstAncestor("Kind") then
					continue -- tiny ones are images everywhere
				elseif d:IsA("ImageLabel") and d.Image:find("^rbxassetid://100%d$") then
					images += 1
					t.eq(d.ImageRectSize.X, Pictures.CELL)
				elseif d:IsA("ViewportFrame") then
					live += 1
				end
			end
			if case[2] and case[1] == PHONE then
				t.ok(images > 10, `{images} images`)
			else
				t.eq(images, 0)
				t.ok(live > 10, `{live} models`)
			end
			w.h:assertClean()
		end
	end,
	["every icon, building and queen has its place on a picture sheet"] = function(t)
		local w = boot()
		local Pictures = w.h:shared("Config/Pictures", w.env)
		-- what is on a sheet that waits to be uploaded is drawn live, and every picture has a sheet
		local names = w.h:shared("Config/PictureNames", w.env)
		local each = Pictures.PER_ROW * Pictures.PER_ROW
		t.eq(#Pictures.sheets, math.ceil(#names / each), "sheets")
		for i, name in names do
			t.eq(Pictures.find(name) ~= nil, Pictures.sheets[(i - 1) // each + 1] > 0, name)
		end
		for i in Pictures.sheets do
			Pictures.sheets[i] = i
		end
		local taken = {}
		local function check(key)
			if Pictures.live[key:gsub(":%x%x%x%x%x%x$", "")] then
				return
			end
			local cell = t.ok(Pictures.find(key), `{key}: run tools/pictures, see docs/PICTURES.md`)
			local place = `{cell.sheet} {cell.x} {cell.y}`
			t.ok(not taken[place], key)
			t.ok(cell.x + Pictures.CELL <= 1024 and cell.y + Pictures.CELL <= 1024, key)
			taken[place] = true
		end
		for _, name in w.client("UI/Icons").names() do
			check(`icon:{name}:e63e38`)
		end
		for _, def in w.h:shared("Config/Buildings").list do
			check(`building:{def.id}:0011ff`)
		end
		for _, queen in w.h:shared("Config/Queens").list do
			check(`queen:{queen.id}`)
		end
		t.eq(Pictures.find("nest:Swarm:1:2"), nil)
	end,
	["the stores show at the edge how full they are, and nothing there sells"] = function(t)
		local w = boot()
		local function bar()
			return w.gui.Hud.Root.Hud.Goods
		end
		t.eq(bar().Visible, false, "nothing to sell")
		w.colony:set({ "materials", "crumbs" }, 40)
		w.colony:set({ "materials", "honey" }, 2)
		w.h:advance(1)
		t.ok(bar().Visible)
		w.Bridge.mode:Fire("place")
		w.h:advance(0.5)
		t.eq(bar().Visible, false, "out of the way while building")
		w.Bridge.mode:Fire(nil)
		w.h:advance(0.5)
		local worth = w.client("UI/Facts").stockValue(w.State.me, w.State.world.market.prices)
		local Format = w.h:shared("Util/Format", w.env)
		t.eq(
			bar():FindFirstChild("Worth", true).Text,
			`{if w.client("UI/View").compact then "Worth" else "Goods worth"} {Format.short(worth)}`
		)
		t.eq(bar():FindFirstChild("crumbs", true).Count.Text, "40", "a tile for each")
		t.eq(bar():FindFirstChild("honey", true).Count.Text, "2")
		local held = bar():FindFirstChild("Held", true)
		t.eq(held.Text, "42/200")
		-- a tap on a forager says why nothing comes
		w.colony:set({ "inventory", "crumb_pile" }, 1)
		local _, uid = w.h:request(w.player, "Place", "crumb_pile", 28, 4, 0)
		w.h:serverModule("Services/BuildingService").finishDigging(w.colony)
		w.colony:set({ "materials", "honey" }, 10)
		w.colony:set({ "materials", "crumbs" }, 720)
		w.h:advance(10, 0.5)
		t.eq(held.Text, "Crumbs full!")
		for _ = 1, 2 do -- the first tap brings what was made before the crumbs above were put there
			w.client("World/Stores").collect(w.client("Controllers/BuildingRenderer").view(uid))
			w.h:advance(2)
		end
		t.ok(w.toasts[#w.toasts]:find("No room for more Crumbs", 1, true), w.toasts[#w.toasts])
		w.colony:set({ "materials", "crumbs" }, 40)
		w.h:advance(0.5)
		table.clear(w.sent)
		for _, d in bar():GetDescendants() do
			t.ok(not d:IsA("TextButton"), "one thing to tap, and it only talks")
		end
		w.h:fire(bar(), "Activated")
		w.h:advance(1)
		t.eq(#w.sent, 0, "sells nothing, goes nowhere")
		t.eq(w.panel(), nil)
		t.ok(w.toasts[#w.toasts]:find("Market Log", 1, true), w.toasts[#w.toasts])
		local before = w.colony.data.sugar
		t.ok(w.h:request(w.player, "Sell"))
		w.h:advance(1)
		t.ok(w.colony.data.sugar > before)
		t.eq(bar().Visible, false, "sold")
		w.Bridge.open:Fire("inventory", "goods")
		w.h:advance(1)
		w.h:assertClean()
	end,
	["nothing lies under Roblox's own buttons, whenever it says how wide they are"] = function(t)
		for _, size in { PHONE, roblox.Vector2.new(844, 390), roblox.Vector2.new(1920, 1080) } do
			local w = boot({ viewport = size }) -- the harness says 0, as Roblox does at the start
			w.colony:set({ "stats", "play" }, 2000)
			local function clear(bar)
				w.h:advance(2)
				local View = w.client("UI/View")
				for _, name in { "Wallet", "Travel", "Goal", "Chips" } do
					local part = w.gui.Hud.Root.Hud:FindFirstChild(name)
					local x = (part.Position.X.Offset - part.AnchorPoint.X * part.Size.X.Offset) * View.scale
					local y = part.Position.Y.Offset * View.scale
					t.ok(x >= bar or y >= 48, `{name} at {x}, {y} on {size}, the buttons end at {bar}`)
				end
			end
			clear(160)
			w.h:service("GuiService").TopbarInset = roblox.Rect.new(212, 0, size.X, 58)
			clear(212)
			w.h:assertClean()
		end
	end,
	["a finger reaches every button of the main screen, and each does its thing"] = function(t)
		local Pointer = require("../support/pointer")
		local V2, Touch = roblox.Vector2, roblox.Enum.UserInputType.Touch
		for _, size in
			{ V2.new(667, 375), V2.new(844, 390), V2.new(1024, 768), V2.new(375, 667), V2.new(390, 844) }
		do
			local w = boot({ viewport = size, touch = true })
			w.colony:set({ "stats", "play" }, 2000)
			w.colony:set({ "settings", "tips" }, false) -- no lesson darkens the screen meanwhile
			w.colony:set({ "inventory" }, { crumb_pile = 1, egg_chamber = 1, soldier_den = 1 })
			w.h:advance(2)
			local hud = w.gui.Hud.Root.Hud
			local pointer = Pointer.new(w.h, w.player)
			local function shown(inst)
				while inst and inst ~= hud do
					if not inst.Visible then
						return false
					end
					inst = inst.Parent
				end
				return true
			end
			local IDS = {
				["Crumb Pile"] = "crumb_pile",
				["Egg Chamber"] = "egg_chamber",
				["Soldier Den"] = "soldier_den",
			}
			local n = 0
			for _, button in hud:GetDescendants() do
				if not button:IsA("GuiButton") or not shown(button) then
					continue
				end
				n += 1
				local at, room = button.AbsolutePosition, button.AbsoluteSize
				local x, y = at.X + room.X / 2, at.Y + room.Y / 2
				local name = `{button:GetFullName()} on {size}`
				t.ok(x > 0 and y > 0 and x < size.X and y < size.Y, name .. " is on the screen")
				local hit = pointer.at(x, y, true)
				t.ok(hit == button, `{name}: a finger hits {if hit then hit:GetFullName() else "nothing"}`)
			end
			t.ok(n >= 15, `{n} buttons on {size}`)
			local function tap(button)
				pointer.look()
				local at, room = button.AbsolutePosition, button.AbsoluteSize
				local got = pointer.press(V2.new(at.X + room.X / 2, at.Y + room.Y / 2), nil, Touch)
				t.ok(got == button, `{button:GetFullName()} on {size}`)
				w.h:advance(1)
			end
			t.eq(table.concat(deaf(w.gui), "\n"), "", "buttons a finger cannot press")
			-- every one of them acts at one tap: quick, slow, and with a finger that slips a little
			local acted = {}
			for _, signal in { "place", "hammer", "sprint", "buyLand", "toast", "open" } do
				w.Bridge[signal]:Connect(function(value)
					table.insert(acted, `{signal} {value}`)
				end)
			end
			local function acts(button, wanted)
				for _, how in { "quick", "slow", "slips" } do
					table.clear(acted)
					w.h:advance(1)
					pointer.look()
					local at, room = button.AbsolutePosition, button.AbsoluteSize
					local from = V2.new(at.X + room.X / 2, at.Y + room.Y / 2)
					local to = if how == "slips" then from + V2.new(4, 5) else from
					pointer.press(from, to, Touch, if how == "slow" then 0.7 else nil)
					t.ok(
						table.find(acted, wanted),
						`{button:GetFullName()} on {size}, {how}: wanted {wanted}, got {table.concat(
							acted,
							", "
						)}`
					)
					w.Bridge.cancel:Fire()
					w.Bridge.open:Fire(nil)
					w.h:advance(1)
				end
			end
			acts(hud.Hotbar.Stash, "open inventory")
			acts(hud.Hotbar.Move, "hammer true")
			acts(hud.Hotbar.Army, "open colony")
			acts(hud.Run, "sprint nil")
			acts(hud.Helpers.MoreLand, "buyLand nil")
			acts(hud.Helpers.AutoSell, "open sell")
			acts(hud.Helpers.AutoCollect, "open shop")
			for _, button in hud.Gifts:GetChildren() do
				if button:IsA("GuiButton") and button.Visible then
					table.clear(w.sent)
					table.clear(acted)
					pointer.look()
					local middle = button.AbsolutePosition + button.AbsoluteSize / 2
					pointer.press(middle, nil, Touch)
					w.h:advance(0.3)
					t.ok(#w.sent + #acted > 0, `{button:GetFullName()} on {size} does nothing`)
					for _, prize in w.gui.Overlay.Root:GetChildren() do
						if prize.Name ~= "Toasts" then
							prize:Destroy()
						end
					end
					break
				end
			end
			for _, button in hud.Hotbar:GetChildren() do
				if button:IsA("GuiButton") and not table.find({ "Stash", "Move", "Army" }, button.Name) then
					acts(button, "place " .. IDS[button.Name])
				end
			end
			for _, name in { "Shop", "Quests", "Skills", "Prestige" } do
				if hud.Wall[name].Visible then
					tap(hud.Wall[name])
				else -- a phone on its side has no room for all of them
					t.eq(name, "Quests")
					tap(hud.Wall.MoreButton)
					tap(hud.MoreLayer:FindFirstChild(name, true))
				end
				local panel = t.ok(w.gui.Windows.Root:FindFirstChild("Panel"), `{name} opens on {size}`)
				tap(panel.Close)
				t.ok(not w.gui.Windows.Root:FindFirstChild("Panel"), `{name} closes on {size}`)
			end
			for _, open in { true, false } do
				tap(hud.Wall.MoreButton)
				tap(hud.MoreLayer:FindFirstChild("Rank", true))
				t.eq(hud.Ranking.Panel.Visible, open, `the leaderboard on {size}`)
			end
			tap(hud.Wall.MoreButton)
			t.ok(hud.MoreLayer.Visible, `More on {size}`)
			w.h:assertClean()
		end
	end,
	["a phone's main screen leaves the middle, the thumbs and Roblox's buttons alone"] = function(t)
		local V2 = roblox.Vector2
		for _, size in
			{
				V2.new(667, 375),
				V2.new(812, 375),
				V2.new(874, 402),
				V2.new(360, 640),
				V2.new(375, 667),
				V2.new(390, 844),
			}
		do
			for _, bar in { 164, if size.X > size.Y then 202 else 190 } do
				local w = boot({ viewport = size, touch = true })
				w.h:service("GuiService").TopbarInset = roblox.Rect.new(bar, 0, size.X, 58)
				w.colony:set({ "stats", "play" }, 5000)
				w.colony:set({ "sugar" }, 999e15)
				w.colony:set({ "amber" }, 99999)
				w.colony:set({ "materials", "honey" }, 20)
				w.colony:set({ "inventory" }, { crumb_pile = 1, egg_chamber = 1, soldier_den = 1 })
				w.h:advance(3)
				arrange(w.h, w.player)
				local free = { -- left, top, right, bottom
					["the middle"] = { size.X * 0.25, size.Y * 0.34, size.X * 0.75, size.Y * 0.7 },
					["the thumbstick"] = { 60, size.Y - 126, 126, size.Y - 36 },
					["the jump button"] = { size.X - 105, size.Y - 91, size.X - 35, size.Y - 21 },
					["Roblox's buttons"] = { 0, 0, bar, 52 },
				}
				local n = 0
				local function look(inst)
					if not inst:IsA("GuiObject") or not inst.Visible then
						return
					end
					if inst:IsA("GuiButton") then
						n += 1
						local at, room = inst.AbsolutePosition, inst.AbsoluteSize
						local name = `{inst:GetFullName()} on {size}, bar {bar}`
						t.ok(at.X >= -1 and at.X + room.X <= size.X + 1, name .. " is on the screen")
						for what, box in free do
							t.ok(
								at.X + room.X <= box[1] + 1
									or at.X >= box[3] - 1
									or at.Y + room.Y <= box[2] + 1
									or at.Y >= box[4] - 1,
								`{name} lies over {what}`
							)
						end
						return
					end
					for _, child in inst:GetChildren() do
						look(child)
					end
				end
				for _, child in w.gui.Hud.Root.Hud:GetChildren() do
					look(child)
				end
				t.ok(n >= 14, `{n} buttons`)
				w.h:assertClean()
			end
		end
	end,
	["turning the phone moves the main screen to its other layout and back"] = function(t)
		local V2 = roblox.Vector2
		local w = boot({ viewport = V2.new(844, 390), touch = true })
		w.colony:set({ "stats", "play" }, 5000)
		w.colony:set({ "inventory" }, { crumb_pile = 1 })
		w.h:advance(3)
		local View = w.client("UI/View")
		for _, size in { V2.new(844, 390), V2.new(390, 844), V2.new(844, 390) } do
			w.h.viewport = size
			w.gui.Hud._props.AbsoluteSize = nil -- what arrange measured before
			w.h:service("GuiService").TopbarInset = roblox.Rect.new(164, 0, size.X, 58)
			w.h:fire(w.gui.Hud, "#AbsoluteSize")
			w.h:advance(2)
			arrange(w.h, w.player)
			local layers = 0
			for _, child in w.gui.Hud.Root:GetChildren() do
				layers += if child.Name == "Hud" then 1 else 0
			end
			t.eq(layers, 1, `one main screen on {size}`)
			local hud = w.gui.Hud.Root.Hud
			t.eq(View.upright, size.Y > size.X)
			t.eq(hud.Wall.Quests.Visible, View.upright, "there is room for one more menu upright")
			local run, stash = hud.Run, hud.Hotbar.Stash
			t.eq(
				run.AbsolutePosition.Y < size.Y - 126,
				View.upright,
				`Run is over the thumbs upright, {run.AbsolutePosition} on {size}`
			)
			t.eq(stash.AbsolutePosition.Y < size.Y - 126, View.upright, "and so are the tools")
		end
		w.h:assertClean()
	end,
	["a tap that arrives twice still counts once, and a real second tap counts"] = function(t)
		local Pointer = require("../support/pointer")
		local V2, V3, Kind = roblox.Vector2, roblox.Vector3, roblox.Enum.UserInputType
		for _, echo in { "press", "click" } do
			for _, size in { V2.new(667, 375), V2.new(1024, 768) } do
				local w = boot({ viewport = size, touch = true })
				w.colony:set({ "stats", "play" }, 2000)
				w.h:advance(2)
				local hud, h = w.gui.Hud.Root.Hud, w.h
				local env = h:env("client", w.player)
				local Placement =
					h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/PlacementController", env)
				local pointer = Pointer.new(h, w.player)
				local running, ran = false, 0
				w.Bridge.sprinting:Connect(function(on)
					running, ran = on, ran + 1
				end)
				local function tap(button, once)
					pointer.look()
					local at, room = button.AbsolutePosition, button.AbsoluteSize
					local spot = V2.new(at.X + room.X / 2, at.Y + room.Y / 2)
					t.ok(pointer.press(spot, nil, Kind.Touch) == button, button:GetFullName())
					if once then
						return
					end
					h:advance(if echo == "click" then 0.3 else 0)
					if echo == "press" and button.Parent then
						h:fire(button, "Activated", h:input(Kind.Touch, "End", V3.new(spot.X, spot.Y, 0)), 1)
					elseif echo == "click" then
						pointer.look()
						pointer.press(spot, nil, Kind.MouseButton1) -- on whatever lies there now
					end
					h:advance(1)
				end
				local function panel()
					return w.gui.Windows.Root:FindFirstChild("Panel")
				end
				local name = `{echo} on {size}`
				for _, tool in { "Stash", "Army" } do
					tap(hud.Hotbar[tool])
					tap(t.ok(panel(), `{tool} stays open, {name}`).Close)
					t.eq(panel(), nil, `{tool} closes, {name}`)
				end
				tap(hud.Hotbar.Move)
				t.eq(Placement.mode(), "hammer", name)
				w.Bridge.cancel:Fire()
				h:advance(1)
				tap(hud.Wall.MoreButton)
				t.ok(hud:FindFirstChild("MoreLayer"), `More stays open, {name}`)
				pointer.look() -- the panel itself lies over its middle
				t.eq(pointer.press(V2.new(size.X * 0.6, size.Y - 6), nil, Kind.Touch).Name, "Beside", name)
				h:advance(1)
				tap(t.ok(hud:FindFirstChild("Run"), "Run"))
				t.eq(running, true, `runs, {name}`)
				t.eq(ran, 1)
				tap(hud.Run, true)
				h:advance(0.15)
				tap(hud.Run, true) -- two quick taps of a real finger
				t.eq(ran, 3, name)
				h:assertClean()
			end
		end
	end,
	["the wallet and the chat end where the three places begin, on every screen"] = function(t)
		for _, size in
			{
				PHONE,
				roblox.Vector2.new(667, 375),
				roblox.Vector2.new(375, 667),
				roblox.Vector2.new(1180, 820),
				roblox.Vector2.new(1366, 1024),
			}
		do
			local w = boot({ viewport = size })
			w.colony:set({ "stats", "play" }, 2000)
			w.colony:set({ "sugar" }, 999e15)
			w.colony:set({ "amber" }, 99999)
			w.h:advance(3)
			local hud, View = w.gui.Hud.Root.Hud, w.client("UI/View")
			local purse, travel = hud.Wallet, hud.Travel
			local begins = travel.Position.X.Offset - travel.Size.X.Offset / 2
			local over = begins + travel.Size.X.Offset
			local scale = purse:FindFirstChildOfClass("UIScale").Scale
			local from = purse.Position.X.Offset
			local ends = from + purse.Size.X.Offset * scale
			if View.upright then
				t.ok(purse.Position.Y.Offset + purse.Size.Y.Offset * scale <= travel.Position.Y.Offset)
			elseif View.compact then -- at the other end of the row
				t.ok(from >= over, `the wallet begins at {from}, they end at {over} on {size}`)
			else
				t.ok(ends <= begins, `the wallet ends at {ends}, they begin at {begins} on {size}`)
			end
			t.ok(
				from >= 0 and ends <= View.width,
				`the wallet lies on the screen, {from} to {ends} on {size}`
			)
			t.ok(scale > 0.7, `still easy to read, {scale} on {size}`)
			local config = w.h:instance("ChatWindowConfiguration", w.h:service("TextChatService"))
			w.h:service("StarterGui"):SetCore("ChatActive", true)
			w.h:advance(1)
			local chat = 8 + math.min(size.X * 0.4, 475) * config.WidthScale
			local top = travel.Position.Y.Offset * View.scale
			t.ok(
				chat <= begins * View.scale or top + travel.Size.Y.Offset * View.scale <= 62 or View.upright,
				`the chat ends at {chat} on {size}`
			)
			w.h:assertClean()
		end
	end,
	["what stands at the top left makes room for Roblox's chat and comes back"] = function(t)
		for _, size in { PHONE, roblox.Vector2.new(1366, 768), roblox.Vector2.new(1920, 1080) } do
			local w = boot({ viewport = size })
			w.colony:set({ "stats", "play" }, 2000)
			w.h:advance(2)
			local View, Chat, hud = w.client("UI/View"), w.client("UI/Chat"), w.gui.Hud.Root.Hud
			local function stands()
				local out = {}
				for _, name in { "Wallet", "Wall", "Chips" } do
					local at = hud[name].Position
					out[name] = { at.X.Offset, at.Y.Offset, hud[name].Visible }
				end
				return out
			end
			local before = stands()
			w.h:service("StarterGui"):SetCore("ChatActive", true)
			w.h:advance(1)
			local bottom = t.ok(Chat.bottom())
			local purse = hud.Wallet
			local foot = purse.Position.Y.Offset
				+ purse.Size.Y.Offset * purse:FindFirstChildOfClass("UIScale").Scale
			t.ok(foot * View.scale <= 62, `the wallet ends at {foot * View.scale} on {size}`)
			t.ok(purse.Position.X.Offset >= View.bar, "right of Roblox's buttons")
			for _, name in { "Wall", "Chips" } do
				t.ok(not hud[name].Visible or hud[name].Position.Y.Offset >= bottom, `{name} on {size}`)
			end
			if size ~= PHONE then
				t.ok(hud.Wall.Visible, "there is room for the menus under it")
			end
			w.h:service("StarterGui"):SetCore("ChatActive", false)
			w.h:advance(1)
			t.eq(stands(), before)
			w.h:assertClean()
		end
	end,
	["the hotbar says what kind of building each one is"] = function(t)
		local w = boot({ viewport = roblox.Vector2.new(1920, 1080) })
		w.colony:set({ "inventory" }, { crumb_pile = 1, egg_chamber = 1, soldier_den = 1 })
		w.h:advance(1)
		local Buildings = w.h:shared("Config/Buildings", w.env)
		for id, kind in { crumb_pile = "Forager", egg_chamber = "Chamber", soldier_den = "Barracks" } do
			local slot = t.ok(w.gui.Hud.Root.Hud.Hotbar:FindFirstChild(Buildings.byId[id].name), id)
			local tag = t.ok(slot:FindFirstChild("Kind", true), id)
			t.eq(tag:FindFirstChildWhichIsA("TextLabel", true).Text, kind)
		end
		w.h:assertClean()
	end,
	["the leaderboard ranks people by Sugar, marks wild colonies and folds away"] = function(t)
		for _, size in { PHONE, roblox.Vector2.new(1920, 1080) } do
			local w = boot({ viewport = size })
			local h = w.h
			local phone = size == PHONE
			local other = h:join("Rowan", 8)
			h:advance(1)
			w.Colonies.get(other):set({ "sugar" }, 5e6)
			h:advance(3)
			local board = w.gui.Hud.Root.Hud.Ranking
			t.eq(board.Panel.Rows.Visible and board.Panel.Visible, not phone, "a phone starts with it closed")
			if phone then
				for _, open in { true, false, true } do
					h:fire(w.gui.Hud.Root.Hud.Wall.MoreButton, "Activated")
					h:advance(0.5)
					local rank = t.ok(w.gui.Hud.Root.Hud.MoreLayer:FindFirstChild("Rank", true))
					t.eq(rank:FindFirstChild("Word", true).Text, "Rank #2", "the own place")
					h:fire(rank, "Activated")
					h:advance(0.5)
					t.eq(board.Panel.Visible and board.Panel.Rows.Visible, open)
				end
				local hud = w.gui.Hud.Root.Hud
				t.ok(not hud.Helpers.Visible and not hud.Gifts.Visible, "what is at the right makes room")
				arrange(h, w.player)
				local menus, panel = hud.Wall, board.Panel
				t.ok(
					menus.AbsolutePosition.X + menus.AbsoluteSize.X <= panel.AbsolutePosition.X,
					"the menus lie clear of it"
				)
			end
			local function text(row)
				local out = ""
				for _, d in board.Panel.Rows["Row" .. row]:GetDescendants() do
					out ..= if d:IsA("TextLabel") then d.Text .. "|" else ""
				end
				return out
			end
			t.ok(text(1):find("Rowan", 1, true) and text(1):find("5M", 1, true), text(1))
			t.ok(text(2):find("Maple", 1, true), text(2))
			local wild = 0
			for _, plot in w.State.world.plots do
				wild += if plot.wild then 1 else 0
			end
			local marked = 0
			for i = 3, 2 + wild do
				marked += if text(i):find("Wild", 1, true) then 1 else 0
			end
			t.eq(marked, wild, "wild ones after the people")
			w.colony:set({ "sugar" }, 9e6)
			h:advance(1)
			t.ok(text(1):find("Maple", 1, true), "takes the lead: " .. text(1))
			h:fire(board:FindFirstChild("RankingButton", true), "Activated")
			h:advance(0.5)
			t.eq(board.Panel.Rows.Visible and board.Panel.Visible, false, "folded")
			t.ok(w.gui.Hud.Root.Hud.Wall.Visible)
			h:assertClean()
		end
	end,

	["the Swarm button and its key open the yard"] = function(t)
		local w = boot()
		local seen = {}
		w.Bridge.open:Connect(function(name, tab)
			table.insert(seen, `{name}/{tab}`)
		end)
		w.open("colony", "armies")
		w.h:fire(w.button("Hud", "Army", w.gui.Hud.Root.Hud.Hotbar), "Activated")
		w.h:advance(0.3)
		w.h:input(roblox.Enum.KeyCode.Three, "Begin")
		w.h:advance(0.3)
		t.eq(seen, { "colony/armies", "colony/map", "colony/map" })
		w.h:assertClean()
	end,

	["a forager's card explains its workers and leads to chambers"] = function(t)
		local w = boot()
		w.colony:set({ "buildings", "50" }, {
			id = "berry_patch",
			x = 28,
			z = 4,
			rot = 0,
			built = true,
			stored = 5,
			lastTick = w.h.epoch + w.h.time,
			worker = true,
		})
		w.h:advance(0.3)
		-- the server's word on it, whatever this colony houses
		local function staff(crew)
			w.colony.data.derived.output["50"] = { rate = crew, cap = 600 * crew, crew = crew, jobs = 4 }
			w.colony:touch({ "derived", "output", "50" })
			w.h:advance(0.4)
		end
		w.Bridge.selected:Fire("50")
		staff(0)
		t.ok(w.has("Hud", "0/4 workers"))
		t.ok(w.has("Hud", "Needs 4 workers. Build a chamber!"))
		staff(2)
		t.ok(w.has("Hud", "Needs 2 more workers. Build a chamber!"))
		staff(4)
		t.ok(not w.has("Hud", "Get Chambers"), "nothing to fix")
		staff(1)
		w.press("Hud", "Get Chambers")
		w.h:advance(0.5)
		t.eq(w.stall(), "shop")
		t.ok(w.has("Windows", "Egg Chamber"), "the chambers tab")
		w.h:assertClean()
	end,

	["all diggers on one building, by button and by key"] = function(t)
		local w = boot()
		w.colony:set({ "buildings", "50" }, {
			id = "mantis_shrine",
			x = 28,
			z = 4,
			rot = 0,
			built = false,
			queued = true,
			stored = 0,
			lastTick = w.h.epoch + w.h.time,
			worker = false,
			work = 9000,
		})
		w.h:advance(0.3)
		w.Bridge.selected:Fire("50")
		w.h:advance(0.3)
		w.press("Hud", "All diggers here [T]")
		t.eq(w.last("FocusDig")[2], "50")
		w.colony:set({ "digFocus" }, "50")
		w.h:advance(0.5)
		t.ok(w.has("Hud", "Spread diggers out"))
		t.ok(w.has("Hud", "Dig first"), "the other way is still there")
		w.h:input(roblox.Enum.KeyCode.T, "Begin")
		w.h:advance(0.3)
		t.eq(w.last("FocusDig")[2], "50")
		w.colony:set({ "digFocus" }, nil)
		w.h:advance(0.5)
		t.ok(w.has("Hud", "All diggers here"))
		w.Bridge.selected:Fire(nil)
		w.h:input(roblox.Enum.KeyCode.T, "Begin")
		w.h:advance(0.3)
		for _, r in w.sent do
			t.ok(r[1] ~= "FocusDig", "no card, no request")
		end
		w.h:assertClean()
	end,

	["the light under the pointer never pushes a button's contents aside"] = function(t)
		local w = boot({ motion = true })
		w.colony:set({ "materials" }, { crumbs = 900, berry = 40 })
		w.h:advance(1)
		local hovered, lit, goods = 0, 0, false
		for _, d in w.gui:GetDescendants() do
			if d:IsA("TextButton") then
				w.h:fire(d, "MouseEnter")
				hovered += 1
				goods = goods or d.Name == "Goods"
			end
		end
		for _, d in w.gui:GetDescendants() do
			if d.Name == "Sheen" or d.Name == "Spotlight" then
				lit += 1
				for _, sibling in d.Parent:GetChildren() do
					t.ok(not sibling:IsA("UIListLayout") and not sibling:IsA("UIGridLayout"), d:GetFullName())
				end
			end
		end
		t.ok(goods and hovered > 15 and lit > 15, `{hovered} hovered, {lit} lit`)
	end,
	["a granary lists what waits in it and is emptied by hand"] = function(t)
		local w = boot()
		w.colony:set({ "inventory", "granary" }, 1)
		local ok, uid = w.h:request(w.player, "Place", "granary", 28, 4, 0)
		t.ok(ok, uid)
		local building = w.colony.data.buildings[uid]
		for i = 0, 5 do -- enough piles to carry it all
			w.colony:set({ "buildings", `9{i}` }, {
				id = "crumb_pile",
				x = 60,
				z = 4,
				rot = 0,
				built = true,
				stored = 0,
				lastTick = 1e12,
				worker = false,
			})
		end
		building.work = 0 -- dug at once
		w.h:serverModule("Bus").modifiers:Fire(w.colony)
		w.h:advance(60, 1)
		t.ok(building.built)
		w.colony:set({ "buildings", uid, "goods" }, { crumbs = 1200, berry = 30 })
		w.h:advance(0.5)
		local at = w.client("Controllers/BuildingRenderer").view(uid).cframe.Position
		w.h:service("Workspace").CurrentCamera.CFrame =
			roblox.CFrame.lookAt(at + roblox.Vector3.new(0, 60, 0.01), at)
		w.h:advance(0.5)
		local panel = w.gui:FindFirstChild("GranaryPanel")
		t.eq(t.ok(panel, "a panel over it"):FindFirstChild("Count", true).Text, "1.23K")
		t.eq(panel:FindFirstChild("Crew", true).Visible, false, "nobody works there")
		w.Bridge.selected:Fire(uid)
		w.h:advance(0.3)
		t.ok(w.has("Hud", "1.2K Crumbs") and w.has("Hud", "30 Berry"))
		w.press("Hud", "Collect")
		t.eq(w.last("Collect")[2], uid)
		w.h:advance(2)
		t.eq(building.goods, nil, "the server handed them over")
		t.eq(w.colony.data.materials.crumbs, 1200)

		w.colony:set({ "buildings", uid, "goods" }, { crumbs = 700 })
		w.h:advance(1)
		panel = t.ok(w.gui:FindFirstChild("GranaryPanel"), "back with new goods")
		w.h:fire(panel:FindFirstChild("Collect", true), "Activated")
		w.h:advance(1)
		t.eq(w.colony.data.materials.crumbs, 1900, "a tap on the panel does the same")
		w.colony:set({ "buildings", uid, "goods" }, {})
		w.h:advance(1)
		t.eq(w.gui:FindFirstChild("GranaryPanel"), nil, "nothing left to show")
		t.ok(w.has("Hud", "Nothing gathered yet"))
		w.h:assertClean()
	end,

	["research can be put in line and taken out again"] = function(t)
		local w = boot()
		local me = w.colony.data
		local function set(active, queue, sugar)
			me.research.active, me.research.queue = active, queue
			w.colony:touch({ "research" })
			w.colony:set({ "sugar" }, sugar)
			w.h:advance(0.5)
		end
		local later = w.h.epoch + w.h.time + 9000
		set({ swarm_1 = later }, {}, 1000)
		w.open("research", "swarm_2")
		local strip = w.panel():FindFirstChild("UpNext", true)
		t.eq(strip.Visible, false, "nothing in line")
		w.press("Windows", "Queue")
		local sent = w.last("QueueResearch")
		t.eq(sent[2], "swarm_2")
		t.eq(sent[3], true)
		set({ swarm_1 = later }, { "luck_1", "swarm_2" }, 1000)
		t.ok(strip.Visible)
		t.eq(
			w.panel():FindFirstChild("swarm_2", true):FindFirstChild("Place", true).Visible,
			true,
			"its number"
		)
		w.press("Windows", "Remove from queue")
		sent = w.last("QueueResearch")
		t.eq(sent[2], "swarm_2")
		t.eq(sent[3], false)
		w.h:fire(strip:FindFirstChild("Next_luck_1", true), "Activated")
		w.h:advance(0.5)
		t.ok(w.has("Windows", "Remove from queue"), "a tap leads there, also to another branch")
		w.h:assertClean()
	end,
	["land is given up from the war room: list, card, question, and room for more"] = function(t)
		local w = boot()
		local World = w.h:serverModule("World")
		local slot = w.colony.slot
		local mine = { "stump_" .. slot, "twig_" .. slot, "dew_" .. slot }
		w.open("colony", "land")
		t.ok(w.has("Windows", "You hold no land yet"))
		for _, id in mine do
			World.set({ "territories", id, "owner" }, "7")
			World.set({ "territories", id, "progress" }, 1)
		end
		w.colony:derive("conquered", 3)
		w.h:advance(0.5)
		t.ok(w.has("Windows", "3 of 7 places held"))
		t.eq(w.client("UI/Facts").held(w.State.world, "7"), { mine[2], mine[3], mine[1] }, "weakest first")
		local listing = w.button("Windows", "GiveUp").Parent.Parent
		t.eq(listing:FindFirstChild(mine[2]).LayoutOrder, 1)
		w.h:fire(w.button("Windows", "GiveUp", listing:FindFirstChild(mine[2])), "Activated")
		w.h:advance(0.3)
		for _, r in w.sent do
			t.ok(r[1] ~= "GiveUpTerritory", "asks first")
		end
		t.ok(w.has("Overlay", "You lose 10 workers and 5% income"))
		w.press("Overlay", "Cancel")
		t.eq(w.State.world.territories[mine[2]].owner, "7")
		w.h:fire(w.button("Windows", "GiveUp", listing:FindFirstChild(mine[2])), "Activated")
		w.h:advance(0.3)
		w.press("Overlay", "Give up")
		t.eq(w.last("GiveUpTerritory")[2], mine[2])
		w.h:advance(0.5)
		t.eq(w.State.world.territories[mine[2]].owner, nil)
		t.eq(listing:FindFirstChild(mine[2]), nil)
		t.ok(w.has("Windows", "2 of 7 places held"))
		-- its card on the map, as when its flag is tapped in the yard
		w.Bridge.territoryTapped:Fire(mine[2])
		w.h:advance(0.4)
		t.ok(w.has("Windows", "You gave this up. Back in"))
		w.Bridge.territoryTapped:Fire(mine[3])
		w.h:advance(0.4)
		w.press("Windows", "GiveUp")
		w.press("Overlay", "Give up")
		t.eq(w.State.world.territories[mine[3]].owner, nil)
		-- full: someone else's land leads to the list
		w.colony:setSource("test", { { stat = "conquer.cap", op = "add", value = -6 } })
		w.Bridge.territoryTapped:Fire("pebble_" .. slot)
		w.h:advance(0.5)
		w.press("Windows", "MakeRoom")
		t.ok(w.has("Windows", "All full!"))
		w.h:assertClean()
	end,

	["a building under way can be stashed from its card, with a question once much is dug"] = function(t)
		local w = boot()
		local function site(uid, work)
			w.colony:set({ "buildings", uid }, {
				id = "mantis_shrine",
				x = 28,
				z = 4,
				rot = 0,
				built = false,
				queued = true,
				stored = 0,
				lastTick = w.h.epoch + w.h.time,
				worker = false,
				work = work,
			})
			w.h:advance(0.3)
			w.Bridge.selected:Fire(uid)
			w.h:advance(0.3)
		end
		local full = w.h:shared("Config/Buildings").get("mantis_shrine").buildTime
		site("50", full)
		w.h:fire(w.button("Hud", "Stash [C]", w.gui.Hud.Root.Building), "Activated")
		w.h:advance(0.5)
		t.eq(w.State.me.buildings["50"], nil, "just placed: no question")
		t.eq(w.State.me.inventory.mantis_shrine, 1)
		t.ok(w.toasts[#w.toasts]:find("Digging starts over", 1, true), w.toasts[#w.toasts])
		t.eq(w.gui.Hud.Root:FindFirstChild("Building"), nil, "the card closes")

		site("51", full / 2)
		w.h:fire(w.button("Hud", "Stash [C]", w.gui.Hud.Root.Building), "Activated")
		w.h:advance(0.4)
		t.ok(w.State.me.buildings["51"], "asks first")
		w.press("Overlay", "Stash")
		t.eq(w.State.me.buildings["51"], nil)

		site("52", full / 2)
		w.h:input(roblox.Enum.KeyCode.C, "Begin")
		w.h:advance(0.3)
		t.ok(w.State.me.buildings["52"], "the key wants a second press")
		t.ok(w.toasts[#w.toasts]:find("Press C again", 1, true), w.toasts[#w.toasts])
		w.h:input(roblox.Enum.KeyCode.X, "Begin")
		w.h:advance(0.3)
		t.ok(w.State.me.buildings["52"], "and X after C does not sell")
		w.press("Overlay", "Keep it") -- a dear one: X asks with the picture
		w.h:input(roblox.Enum.KeyCode.X, "Begin")
		w.h:advance(0.3)
		t.ok(w.has("Overlay", "You lose your Mantis Shrine"), "every time")
		w.press("Overlay", "Keep it")
		w.h:input(roblox.Enum.KeyCode.C, "Begin")
		w.h:input(roblox.Enum.KeyCode.C, "Begin")
		w.h:advance(0.5)
		t.eq(w.State.me.buildings["52"], nil)
		t.eq(w.State.me.inventory.mantis_shrine, 3)
		w.h:assertClean()
	end,
}
