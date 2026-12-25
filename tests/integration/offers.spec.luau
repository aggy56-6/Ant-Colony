-- The passes: a tab of the Shop, and a card that suggests one now and then without getting in the way. Also what
-- analytics hears of them, of the first hour, and of how a visit ended.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"

-- A player whose tutorial, walkthroughs and tips are behind them, with every pass on sale.
local function boot(prepare)
	local h = Harness.new({ bots = false })
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Maple", 7)
	h:advance(0.5)
	h:settle(p)
	local c = h:serverModule("Services/ColonyService").get(p)
	c.data.settings.tips = false
	c.data.stats.play = 5000
	c.data.claims.welcome = true
	local env = h:env("client", p)
	for _, Shop in { h:shared("Config/Shop"), h:shared("Config/Shop", env) } do
		for i, pass in Shop.passes do
			pass.id = 100 + i
		end
	end
	if prepare then
		prepare(c)
	end
	local Cards = h:shared("Config/PassCards", env)
	h:runScripts("client", p)
	h:advance(1)
	local w = { h = h, player = p, colony = c, Cards = Cards, Bridge = h:find(CLIENT .. "Bridge", env) }
	w.Bridge.open:Fire(nil)
	h:find(CLIENT .. "Calm", env).covered = function()
		return w.busy == true
	end
	function w.card()
		local gui = p.PlayerGui:FindFirstChild("Offers")
		return gui and gui.Root:FindFirstChild("Offer")
	end
	function w.sell(times)
		for _ = 1, times do
			w.Bridge.did:Fire("Sell")
			h:advance(21, 0.5)
		end
	end
	return w
end
local function steps(h, funnel)
	local names = {}
	for _, e in h.analytics do
		if e.funnel == funnel then
			table.insert(names, e.name)
		end
	end
	return names
end
local function events(h, name)
	local found = {}
	for _, e in h.analytics do
		if e.event == name then
			table.insert(found, e)
		end
	end
	return found
end

return {
	["a card comes late, fits, leads to its pass, and is counted up to the purchase"] = function(t)
		local w = boot()
		local h = w.h
		w.sell(5)
		t.eq(w.card(), nil, "not in the first quarter of an hour")
		for _ = 1, w.Cards.FIRST * 2 do -- a boss may be there just then
			if not w.card() then
				h:advance(1, 0.5)
			end
		end
		local card = w.card()
		t.ok(card, "no card")
		t.eq(card.Title.Text, "Auto Sell")
		h:advance(5, 0.5)
		t.ok(w.colony.data.settings.passCards:find("^S%x%x$"), w.colony.data.settings.passCards)
		h:fire(h:service("UserInputService"), "InputChanged", { -- a player who is not away
			KeyCode = roblox.Enum.KeyCode.ButtonL3,
			UserInputType = roblox.Enum.UserInputType.MouseMovement,
			Position = roblox.Vector3.new(),
		}, false)
		h:fire(card.See, "Activated")
		h:advance(6, 0.1)
		t.eq(w.card(), nil)
		local panel = w.player.PlayerGui.Windows.Root.Panel
		local plus = panel:FindFirstChild("Plus", true)
		t.ok(plus:FindFirstChild("Body"), "a + that nobody can see")
		local wanted = panel:FindFirstChild("Wanted", true)
		t.ok(wanted, "the shop does not show the pass")
		t.eq(steps(h, "PassCard"), { "shown", "tapped" })
		t.eq(steps(h, "RobuxShop")[1], "opened")
		h:fire(wanted:FindFirstChild("Glint", true), "Activated")
		h:advance(1, 0.1)
		h:serverModule("Bus").purchased:Fire(w.colony, "auto_sell", 49)
		h:advance(1, 0.1)
		t.eq(steps(h, "PassCard"), { "shown", "tapped", "prompt", "bought" })
		t.eq(steps(h, "RobuxShop"), { "opened", "looked", "prompt", "bought" })
		t.eq(events(h, "OfferShown")[1].fields.CustomField01, "card: auto_sell")
		-- the same one stays away for days, and nothing comes for a while
		w.Bridge.open:Fire(nil)
		w.sell(5)
		t.eq(w.card(), nil)
		h:assertClean()
	end,
	["whoever comes back to full stores hears of Night Shift, unless they have it or want no cards"] = function(
		t
	)
		local w = boot()
		w.colony:derive("away", {
			full = true,
			goods = {},
			built = {},
			research = {},
			seconds = 1,
			sugar = 0,
			starting = 0,
			amber = 0,
			quests = 0,
		})
		w.busy = true
		w.h:advance(w.Cards.EARLY + 5, 0.5)
		t.eq(w.card(), nil, "nothing over an open window")
		w.busy = false
		w.h:advance(6, 0.5)
		t.eq(w.card().Title.Text, "Night Shift")
		w.h:fire(w.card().Close, "Activated")
		w.h:advance(1, 0.1)
		t.eq(w.card(), nil)
		t.eq(events(w.h, "OfferClosed")[1].fields.CustomField01, "card: night_shift")
		w.h:assertClean()

		local Cards, me = w.Cards, w.colony.data
		local function on()
			return true
		end
		local now = 1.79e9
		local function pick(saved, sale)
			local card = Cards.pick(me, { away = 1 }, saved, now, true, sale or on)
			return card and card.pass
		end
		t.eq(pick(""), "night_shift")
		t.eq(pick(Cards.note("", "N", now - 4 * 86400)), nil, "four days ago")
		t.eq(pick(Cards.note("", "N", now - 9 * 86400)), "night_shift")
		t.eq(
			pick("", function()
				return false
			end),
			nil,
			"no id"
		)
		me.passes.night_shift = true
		t.eq(pick(""), nil, "has it")
		local all = ""
		for _, card in Cards.list do
			all = Cards.note(all, card.code, now)
		end
		t.ok(#all <= 40, "too long for a setting")

		local off = boot(function(c)
			c.data.settings.offers = false
		end)
		off.sell(5)
		off.h:advance(off.Cards.FIRST, 0.5)
		t.eq(off.card(), nil, "switched off")
	end,
	["the first hour, its moments, and how the visit ended"] = function(t)
		local h = Harness.new({ bots = false })
		h:runScripts("server")
		h:advance(0.1)
		local p = h:join("Maple", 7)
		h:advance(1)
		h:request(p, "Ready")
		h:request(p, "Track", "device", "phone")
		h:advance(2)
		local c = h:serverModule("Services/ColonyService").get(p)
		c:set({ "settings", "tutorial" }, 100)
		c:set({ "stats", "capture" }, 2)
		c:set({ "stats", "play" }, 700)
		h:advance(6)
		t.eq(#steps(h, "FirstHour"), 5, "up to the second place")
		local marks = events(h, "Milestone")
		t.eq(#marks, 1)
		t.eq({ marks[1].value, marks[1].fields.CustomField01 }, { 11, "second place" })
		t.ok(h:request(p, "Track", "walk", "queen offered 0"))
		t.ok(not h:request(p, "Track", "walk", "nonsense offered 0"))
		t.ok(not h:request(p, "Track", "card", "free_robux shown"))
		t.eq(events(h, "Walkthrough")[1].fields.CustomField02, "offered")
		c:set({ "sugar" }, 0)
		h:request(p, "BuyItem", "crumb_pile", 1)
		h:advance(1)
		h:request(p, "BuyItem", "granary", 1)
		h:leave(p)
		h:advance(2)
		t.eq(events(h, "LastMoments")[1].fields.CustomField01, "not enough Sugar")
		local first = events(h, "FirstVisitEnd")
		t.eq(#first, 1)
		t.eq(first[1].fields.CustomField01, "second_place")

		local h2 = Harness.new({ bots = false, stores = h.stores, epoch = h.epoch + h.time + 2 * 86400 })
		h2:runScripts("server")
		h2:advance(0.1)
		p = h2:join("Maple", 7)
		h2:advance(1)
		h2:request(p, "Ready")
		h2:request(p, "Track", "device", "phone")
		h2:advance(3)
		local second = events(h2, "SecondVisit")
		t.eq(#second, 1)
		t.eq({ second[1].value, second[1].fields.CustomField01 }, { 2, "second_place" })
		h2:leave(p)
		h2:advance(2)
		t.eq(#events(h2, "FirstVisitEnd"), 0)
		h:assertClean()
		h2:assertClean()
	end,
	["every pass, product and badge has its own id, and money is not asked of beginners"] = function(t)
		local ids = require("../../src/shared/Config/ProductIds")
		local used = {}
		for key, id in ids.passes do
			t.ok(id > 0 and not used[id], key)
			used[id] = true
		end
		for key, id in ids.products do
			t.ok(id == 0 or not used[id], key) -- 0: not created yet
			used[id] = true
		end
		local h = Harness.new({ bots = false })
		h:runScripts("server")
		h:advance(0.1)
		local p = h:join("New", 8)
		h:advance(0.5)
		h:runScripts("client", p)
		h:advance(3)
		local hud = p.PlayerGui.Hud.Root.Hud
		for _, plus in hud.Wallet:GetDescendants() do
			t.ok(plus.Name ~= "Plus" or plus.Parent.Name == "Body", "a + in the tutorial") -- but the friend boost's
		end
	end,
}
