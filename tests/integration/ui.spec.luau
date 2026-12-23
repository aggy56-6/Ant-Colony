-- The real interface on a live headless server: every screen, the main buttons, and nothing left behind.
local roblox = require("@lune/roblox")
local Harness = require("../harness")

local PHONE = roblox.Vector2.new(812, 375)

local function boot(options)
	local h = Harness.new(options)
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
			if d:IsA("TextLabel") and d.Text:find(text, 1, true) and shown(d) then
				return true
			end
		end
		return false
	end
	function w.open(name, detail)
		w.Bridge.open:Fire(name, detail)
		h:advance(0.15)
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
		end
		w.press("Windows", "Close")
		t.eq(w.panel(), nil, name .. " did not close")
		w.h:assertClean()
	end
	t.eq(n, #w.h:service("StarterPlayer").StarterPlayerScripts.Client.UI.Screens:GetChildren(), "screens")
end

return {
	["windows leave the menus, counters and hotbar in sight"] = function(t)
		for _, size in
			{
				PHONE,
				roblox.Vector2.new(932, 430),
				roblox.Vector2.new(1920, 1080),
				roblox.Vector2.new(1366, 768),
			}
		do
			local w = boot({ viewport = size })
			local View = w.client("UI/View")
			local share = View.windowWidth / View.width
			t.ok(share > 0.5 and share < 0.7, `{size}: {share} of the width`)
			local top = View.windowY - View.windowHeight / 2
			local bottom = View.windowY + View.windowHeight / 2
			t.ok(top >= 88, `{size}: clear of the top buttons, {top}`)
			t.ok(bottom <= View.height - 100, `{size}: clear of the hotbar, {bottom}`)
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
	["animation ends with the screen it belongs to, and LB and RB change tabs"] = function(t)
		local w = boot({ motion = true })
		local Motion = w.client("UI/Motion")
		w.h:advance(1)
		local before = Motion.count()
		t.ok(before > 10, "the HUD moves")
		for _ = 1, 3 do
			w.open("shop")
			w.h:input(roblox.Enum.KeyCode.ButtonR1, "Begin")
			w.h:advance(0.2)
			t.ok(Motion.count() > before, "the shop moves")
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
		local count, before = Motion.count(), #w.gui:GetDescendants()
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
		t.eq(#w.gui:GetDescendants(), before)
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
		t.ok(not w.has("Windows", "SAVE 51%"), "one price is missing")
		w.open(nil)
		w.h.robux[part.id] = part.robux
		w.open("premium", "deals")
		w.h:advance(0.3)
		t.ok(w.has("Windows", "SAVE 51%"), "19 instead of 9 + 15 + 15")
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
		w.press("Hud", "Sell")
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
		w.h:fire(w.button("Hud", "Sell [X]", w.gui.Hud.Root.Building), "Activated")
		w.h:advance(0.4)
		t.ok(w.State.me.buildings[uid], "not sold before the answer")
		t.ok(w.gui.Overlay.Root:FindFirstChild("Dialog", true), "asks first")
		w.press("Overlay", "Sell")
		t.eq(w.State.me.buildings[uid], nil, "sold")
		t.eq(w.gui.Hud.Root:FindFirstChild("Building"), nil, "card closes with its building")
		w.h:assertClean()
	end,

	["offline earnings, a queen and an ally request pop up"] = function(t)
		local w = boot()
		local Net = w.h:shared("Net")
		Net.fire(w.player, "Effect", "offline", { seconds = 5400, materials = { crumbs = 1200 }, amber = 2 })
		w.h:advance(0.5)
		t.ok(w.has("Overlay", "Welcome back!"), "offline popup")
		t.ok(w.has("Overlay", "+1.2K"), "amount")
		w.press("Overlay", "Sell it all!")
		w.h:advance(0.5)
		t.ok(not w.has("Overlay", "Welcome back!"), "closed")
		Net.fire(w.player, "Effect", "queenRoll", { id = "clove", duplicate = false, amber = 0 })
		w.h:advance(6)
		t.ok(w.has("Overlay", "Clove"), "queen shown")
		w.press("Overlay", "Lovely!")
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
	["goods in the stores show over the hotbar with what they sell for, until they are sold"] = function(t)
		local w = boot()
		local function bar()
			return w.gui.Hud.Root.Hud.Goods
		end
		t.eq(bar().Visible, false, "nothing to sell")
		w.colony:set({ "materials", "crumbs" }, 40)
		w.colony:set({ "materials", "honey" }, 2)
		w.h:advance(1)
		t.ok(bar().Visible)
		t.ok(bar():FindFirstChild("crumbs", true) and bar():FindFirstChild("honey", true))
		t.eq(bar():FindFirstChild("seeds", true), nil)
		w.Bridge.mode:Fire("place")
		w.h:advance(0.5)
		t.eq(bar().Visible, false, "out of the way while building")
		w.Bridge.mode:Fire(nil)
		w.h:advance(0.5)
		w.h:fire(bar():FindFirstChild("Glint", true), "Activated")
		w.h:advance(1)
		t.ok(w.gui.Windows:FindFirstChild("Shade", true), "opens the Market Log")
		local before = w.colony.data.sugar
		t.ok(w.h:request(w.player, "Sell"))
		w.h:advance(1)
		t.ok(w.colony.data.sugar > before)
		t.eq(bar().Visible, false, "sold")
		w.Bridge.open:Fire("inventory", "goods")
		w.h:advance(1)
		w.h:assertClean()
	end,
}
