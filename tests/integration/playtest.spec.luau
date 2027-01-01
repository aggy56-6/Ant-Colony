-- What six young testers stumbled over (December 2026), each as they met it.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local arrange = require("../support/layout")
local V2 = roblox.Vector2

local function boot(options)
	options = options or {}
	local h = Harness.new({ viewport = options.size })
	if options.touch then
		local own = h:service("UserInputService")._props
		own.TouchEnabled, own.MouseEnabled, own.KeyboardEnabled = true, false, false
	end
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Maple", 7)
	h:advance(0.5)
	h:settle(p)
	local colony = h:serverModule("Services/ColonyService").get(p)
	colony.data.stats.play = 6000
	if options.before then
		options.before(h, p, colony)
	end
	h:runScripts("client", p)
	h:advance(1)
	local env = h:env("client", p)
	local w = { h = h, player = p, colony = colony, gui = p.PlayerGui, sent = {}, toasts = {} }
	function w.client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	w.State, w.Bridge = w.client("State"), w.client("Bridge")
	local Net = h:shared("Net", env)
	local request = Net.request
	Net.request = function(name, ...)
		w.sent[name] = (w.sent[name] or 0) + 1
		return request(name, ...)
	end
	w.Bridge.toast:Connect(function(_, text)
		table.insert(w.toasts, text)
	end)
	function w.find(text, layer)
		for _, d in w.gui[layer or "Overlay"]:GetDescendants() do
			if d:IsA("TextLabel") and d.Text:find(text, 1, true) then
				local at = d
				while at and (not at:IsA("GuiObject") or at.Visible) do
					at = at.Parent
				end
				if not at or at == w.gui or not at:IsA("GuiObject") then
					return d
				end
			end
		end
		return nil
	end
	function w.press(text, layer)
		local label = assert(w.find(text, layer), "nothing says " .. text)
		h:fire(label:FindFirstAncestorWhichIsA("TextButton"), "Activated")
		h:advance(0.5)
	end
	return w
end
local function place(h, p, colony, id, x)
	colony:set({ "inventory", id }, 1)
	assert(h:request(p, "Place", id, x, 4, 0))
	for uid, b in colony.data.buildings do
		if b.doneAt then
			colony:set({ "buildings", uid, "doneAt" }, h.epoch + h.time)
		end
	end
	h:advance(2)
end

return {
	["nothing to sell: it says that the goods wait in the foragers and points to the fullest"] = function(t)
		local w = boot({
			before = function(h, p, colony)
				place(h, p, colony, "egg_chamber", 40)
				place(h, p, colony, "crumb_pile", 28)
				h:advance(60)
				colony:set({ "materials" }, {})
			end,
		})
		w.Bridge.open:Fire("sell")
		w.h:advance(0.5)
		t.ok(w.find("Your goods are still in your foragers!", "Windows"))
		w.press("Show me my goods", "Windows")
		w.h:advance(1)
		t.eq(w.gui.Windows.Root:FindFirstChild("Panel"), nil, "out of the way")
		t.ok(w.client("World/Fetch").fullest(), "the forager it leads to")
		w.h:assertClean()
	end,
	["cards that come by themselves wait for each other and for the window"] = function(t)
		local w = boot()
		local Net = w.h:shared("Net", w.h:env("server"))
		local function boss()
			Net.fire(
				w.player,
				"Effect",
				"bossDefeated",
				{ unit = "mantis", sugar = 10, amber = 5, share = 1 }
			)
			w.h:advance(0.6)
		end
		w.Bridge.open:Fire("shop")
		w.h:advance(0.5)
		boss()
		t.eq(w.find("Boss down!"), nil, "not over a window")
		w.Bridge.ask:Fire({ title = "First?", icon = "no", text = "?", yes = "Yes", onYes = function() end })
		w.Bridge.open:Fire(nil)
		w.h:advance(1)
		t.eq(w.find("Boss down!"), nil, "nor over a question")
		w.press("Yes")
		w.h:advance(1)
		t.ok(w.find("Boss down!"), "then it comes")
		w.h:assertClean()
	end,
	["Amber and Sugar say what they are for when their counter is pressed"] = function(t)
		local w = boot()
		local purse = w.gui.Hud.Root.Hud.Wallet
		w.h:fire(purse.amber.About, "Activated")
		t.ok(w.toasts[#w.toasts]:find("Amber invites queens", 1, true), w.toasts[#w.toasts])
		w.h:fire(purse.sugar.About, "Activated")
		t.ok(w.toasts[#w.toasts]:find("Sugar buys buildings", 1, true), w.toasts[#w.toasts])
		-- and once by itself, with the first of it
		local Tips = w.h:shared("Config/Tips", w.h:env("client", w.player))
		local tip
		for _, other in Tips.list do
			tip = if other.id == "amber" then other else tip
		end
		t.eq(tip.ready(w.State.me, {}), w.State.me.amber > 0)
		w.colony:set({ "amber" }, 10)
		w.h:advance(0.3)
		t.eq(tip.ready(w.State.me, {}), true)
		w.h:assertClean()
	end,
	["a boost stands in the sum of a sale, which comes out right, and on the main screen"] = function(t)
		local w = boot()
		w.colony:set({ "materials" }, { crumbs = 100 })
		w.colony:set({ "boosts", "sugar" }, w.h.epoch + w.h.time + 600)
		w.h:advance(6)
		w.Bridge.open:Fire("sell")
		w.h:advance(0.5)
		local sum = t.ok(w.find("x2 boost", "Windows")).Text
		local have, each = sum:match("(%d+)[/%d%.K]* x ([%d%.]+) x2 boost$")
		t.ok(have and each, sum)
		local worth = w.h
			:shared("Logic/Economy")
			.saleValue("crumbs", 100, w.State.world.market.prices.crumbs or 1, w.State.me.derived.incomeMult)
		t.ok(math.abs(tonumber(have) * tonumber(each) * 2 - worth) < 3, `{sum} = {worth}`)
		t.ok(w.find("2x Sugar 9:", "Windows"), "how long it runs")
		w.Bridge.open:Fire(nil)
		w.h:advance(0.5)
		t.ok(w.find("2x Sugar 9:", "Hud"))
		w.h:assertClean()
	end,
	["the buttons of the welcome stay on its card, on an upright phone too"] = function(t)
		for _, size in { V2.new(390, 844), V2.new(360, 800), V2.new(812, 375) } do
			local w = boot({ size = size, touch = true })
			w.colony:set({ "daily" }, { day = 0, claimed = 1 })
			w.colony:set({ "materials" }, { crumbs = 12 })
			w.h:advance(0.3)
			w.client("Controllers/UIController").welcome({ seconds = 40000, goods = {}, sugar = 12 })
			w.h:advance(0.6)
			arrange(w.h, w.player)
			local sheet = t.ok(w.gui.Overlay.Root:FindFirstChild("Dialog", true))
			local left, right = sheet.AbsolutePosition.X, sheet.AbsolutePosition.X + sheet.AbsoluteSize.X
			for _, words in { "Later", "Daily reward", "Go and sell!" } do
				local label = w.find(words)
				if label then
					local button = label:FindFirstAncestorWhichIsA("TextButton")
					local x, wide = button.AbsolutePosition.X, button.AbsoluteSize.X
					t.ok(
						x >= left - 1 and x + wide <= right + 1,
						`{words} runs off at {size}: {x} {wide}, {left} {right}`
					)
				end
			end
			w.h:assertClean()
		end
	end,
	["the welcome shows Amber first, where a phone has room for it"] = function(t)
		local w = boot({ size = V2.new(667, 375), touch = true })
		w.client("Controllers/UIController").welcome({
			seconds = 40000,
			amber = 16,
			goods = { crumbs = 40, seeds = 40, clay = 40, bread = 40, pebbles = 40 },
		})
		w.h:advance(0.6)
		local tile = t.ok(w.find("+16")):FindFirstAncestorWhichIsA("ScrollingFrame")
		local first
		for _, d in tile:GetDescendants() do
			if d:IsA("TextLabel") and d.Text == "+16" then
				first = d
			end
		end
		while first.Parent ~= tile do
			first = first.Parent
		end
		t.eq(first.LayoutOrder, 1)
		w.h:assertClean()
	end,
	["a place far too strong is asked about once, and the Picnic with a boss never"] = function(t)
		local w = boot()
		local March = w.client("UI/March")
		local sent = 0
		local function go(place)
			March.on({ place }, function()
				sent += 1
			end)
			w.h:advance(0.5)
		end
		local camp = "twig_" .. w.colony.slot
		go(camp)
		t.eq(sent, 0)
		t.ok(w.find("Your ants will not win there yet"))
		w.press("Stay home")
		t.eq(sent, 0)
		w.client("Calm").guided = true
		go(camp)
		t.eq(sent, 1, "a lesson that leads there is not held up")
		w.client("Calm").guided, sent = false, 0
		go(camp)
		w.press("Attack anyway")
		t.eq(sent, 1)
		go(camp)
		t.eq(sent, 2, "once is enough")
		w.h:serverModule("Services/EventService").begin("mantis")
		w.h:advance(1)
		go("picnic")
		t.eq(sent, 3)
		w.h:assertClean()
	end,
	["a forager without workers is asked about before it is bought, and a chamber is offered"] = function(t)
		local w = boot({
			before = function(h, p, colony)
				place(h, p, colony, "crumb_pile", 28)
			end,
		})
		local Crew = w.client("UI/Crew")
		local Buildings = w.h:shared("Config/Buildings", w.h:env("client", w.player))
		local went = 0
		local function ask(id)
			Crew.ask(Buildings.get(id), 1, "Buy anyway", function()
				went += 1
			end)
			w.h:advance(0.5)
		end
		ask("egg_chamber")
		t.eq(went, 1, "a chamber needs nobody")
		w.colony:derive("workers", 100)
		w.h:advance(0.3)
		ask("crumb_pile")
		t.eq(went, 2, "enough workers")
		w.colony:derive("workers", 1)
		w.h:advance(0.3)
		ask("crumb_pile")
		t.eq(went, 2)
		t.ok(w.find("Not enough workers!"))
		t.ok(w.find("Get a chamber"))
		w.press("Buy anyway")
		t.eq(went, 3)
		ask("crumb_pile")
		t.eq(went, 4, "not again for a while")
		w.h:assertClean()
	end,
}
