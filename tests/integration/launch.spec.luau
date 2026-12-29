-- What the owner sees after the release: funnels, events and money in Analytics, and badges. Also that everything sold for
-- Robux delivers.
local roblox = require("@lune/roblox")
local Harness = require("../harness")

local function boot(options)
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	return h, h:serverModule("Services/ColonyService")
end
local function join(h, name, id, device)
	local p = h:join(name, id)
	h:advance(1.5)
	h:request(p, "Ready")
	h:request(p, "Track", "device", device or "phone")
	h:advance(1.5)
	return p, h:serverModule("Services/ColonyService").get(p)
end
-- Past the first minutes, in which badges only wait.
local function grown(c)
	c.data.settings.tutorial, c.data.stats.play = 100, 3600
end
local function again(h, options)
	options = options or {}
	options.stores = h.stores
	options.epoch = h.epoch + h.time + (options.gap or 60)
	local h2, Colonies = boot(options)
	h2.badges = h.badges
	return h2, Colonies
end
-- The steps of a funnel in the order they were sent.
local function steps(h, funnel)
	local names = {}
	for _, e in h.analytics do
		if e.funnel == funnel then
			table.insert(names, `{e.step} {e.name}`)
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
local function flows(h, sku)
	local found = {}
	for _, e in h.analytics do
		if e.sku == sku then
			table.insert(found, e)
		end
	end
	return found
end

return {
	["the lists cover every screen, tutorial step and service, and stay inside Roblox's limits"] = function(
		t
	)
		local h = Harness.new()
		local Tracking = h:shared("Config/Tracking")
		local fs = require("@lune/fs")
		for _, file in fs.readDir("src/client/UI/Screens") do
			local name = file:match("^(.+)%.luau$")
			t.ok(
				name == nil or table.find(Tracking.doing, name),
				`screen {name} is missing in Tracking.doing`
			)
		end
		local known = table.clone(Tracking.tutorial)
		for key in Tracking.alias do
			table.insert(known, key)
		end
		local facts = fs.readFile("src/client/UI/Facts.luau")
		for key in facts:gmatch('key = "([%w_]+)"') do
			if key ~= "learn_" then
				t.ok(table.find(known, key), `tutorial step {key} is missing in Tracking.tutorial`)
			end
		end
		for about in facts:gmatch('return lesson%([^"]-"[^"]*", "(%w+)"') do
			t.ok(table.find(known, "learn_" .. about), `lesson {about} is missing in Tracking.tutorial`)
		end
		local funnels = 4 -- onboarding, the tutorial, the shop and the cards that suggest a pass
		for _ in Tracking.funnels do
			funnels += 1
		end
		t.ok(funnels <= 10, funnels .. " funnels")
		for _, flow in { Tracking.sources, Tracking.sinks } do
			for service in flow do
				t.ok(
					not service:find("Service") or fs.isFile(`src/server/Services/{service}.luau`),
					service .. " does not exist"
				)
			end
		end
	end,
	["the tutorial funnel names each step once and carries the device"] = function(t)
		local h = boot()
		local p = join(h, "A", 1)
		t.eq(steps(h, "FirstMinutes"), { "1 arrived", "2 game_ready" })
		t.eq(h.analytics[1].fields.CustomField01, "phone")
		h:request(p, "Track", "doing", "tutorial_place")
		h:request(p, "Track", "doing", "tutorial_buyForager")
		h:request(p, "Track", "doing", "tutorial_dig")
		h:advance(1)
		h:request(p, "Track", "doing", "tutorial_place")
		t.eq(steps(h, "FirstMinutes"), { "1 arrived", "2 game_ready", "3 place", "4 dig" })
		t.ok(not h:request(p, "Track", "doing", "tutorial_hack"))
		t.ok(not h:request(p, "Track", "offer", "free_robux"))
		-- skipped here
		h:advance(1)
		h:request(p, "SetSetting", "tutorial", 100)
		h:advance(6)
		t.eq(#steps(h, "FirstMinutes"), 4)
		local skipped = events(h, "TutorialSkipped")
		t.eq(#skipped, 1)
		t.eq(skipped[1].fields.CustomField01, "dig")
		h:leave(p)
		h:advance(2)

		local h2 = again(h)
		join(h2, "A", 1)
		h2:advance(10)
		t.eq(steps(h2, "FirstMinutes"), {}, "never twice")
		t.eq(#events(h2, "TutorialSkipped"), 0)
		h:assertClean()
		h2:assertClean()
	end,
	["the onboarding funnel carries the device from its first step on, also for who leaves at once"] = function(
		t
	)
		local h = boot()
		h.funnel = {}
		local p = join(h, "A", 1, "tablet")
		h:advance(2)
		t.eq(h.funnel, { "1 joined" })
		t.eq(h.funnelDevice, "tablet")
		h:leave(p)
		h:advance(1)
		t.eq(h.funnel, { "1 joined" }, "once")
		local q = h:join("B", 2) -- never says what it runs on
		h:advance(0.5)
		h:leave(q)
		h:advance(1)
		t.eq(h.funnel, { "1 joined", "1 joined" })
		t.eq(h.funnelDevice, "unknown")
		h:assertClean()
	end,
	["a tutorial played to the end is finished, not skipped"] = function(t)
		local h, Colonies = boot()
		local p = join(h, "A", 1)
		h:request(p, "Track", "doing", "tutorial_done")
		h:request(p, "SetSetting", "tutorial", 100)
		h:advance(6)
		local Tracking = h:shared("Config/Tracking")
		t.eq(#steps(h, "FirstMinutes"), #Tracking.tutorial)
		t.eq(#events(h, "TutorialSkipped"), 0)
		t.ok(Colonies.get(p))
	end,
	["a visit to the Robux shop is one run, up to the purchase"] = function(t)
		local h, Colonies = boot()
		local Shop = h:shared("Config/Shop")
		for i, product in Shop.products do
			product.id = 1000 + i
		end
		local p = join(h, "A", 1)
		h:request(p, "Track", "doing", "premium")
		h:advance(1)
		t.eq(steps(h, "RobuxShop"), { "1 opened" }, "a glance is not a look")
		h:advance(4)
		h:request(p, "Track", "offer", Shop.products[1].key)
		h:advance(0.5)
		t.eq(steps(h, "RobuxShop"), { "1 opened", "2 looked", "3 prompt" })
		h:serverModule("Bus").purchased:Fire(Colonies.get(p), Shop.products[1].key, 7)
		h:advance(0.5)
		t.eq(steps(h, "RobuxShop"), { "1 opened", "2 looked", "3 prompt", "4 bought" })
		local bought = events(h, "OfferBought")[1]
		t.eq(bought.value, 7, "what was really paid")
		t.eq(bought.fields.CustomField01, Shop.products[1].key)
		t.eq(events(h, "OfferShown")[1].value, Shop.products[1].robux)
		h:request(p, "Track", "doing", "walking")
		h:request(p, "Track", "doing", "premium")
		h:advance(1)
		local runs = {}
		for _, e in h.analytics do
			if e.funnel == "RobuxShop" then
				runs[e.session] = true
			end
		end
		local n = 0
		for _ in runs do
			n += 1
		end
		t.eq(n, 2, "a run for each visit")
		h:assertClean()
	end,
	["funnels follow the colony, and a save from before gets its steps at once"] = function(t)
		local h, Colonies = boot()
		local p = join(h, "A", 1)
		local c = Colonies.get(p)
		local Bus = h:serverModule("Bus")
		Bus.metric:Fire(c, "build", 1, "barracks")
		Bus.metric:Fire(c, "capture", 1, "TwigCamp")
		h:advance(6)
		t.eq(steps(h, "FirstWar"), { "1 built_barracks", "2 sent_army", "3 took_a_place" })
		Bus.metric:Fire(c, "capture", 1, "Picnic")
		h:advance(6)
		t.eq(steps(h, "FirstWar")[6], "6 took_the_picnic")
		t.eq(#steps(h, "FirstWar"), 6)
		c:set({ "research", "done", "royal_court" }, true)
		c:set({ "challenges", "best", "days" }, 7)
		h:advance(6)
		t.eq(steps(h, "Queens"), { "1 learned_the_court" })
		t.eq(steps(h, "ComeBack"), { "1 day_1", "2 day_2", "3 day_3", "4 day_7" })
	end,
	["only an Amber building counts as bought at the Night Market"] = function(t)
		local h, Colonies = boot()
		local c = Colonies.get((join(h, "A", 1)))
		local Bus = h:serverModule("Bus")
		Bus.metric:Fire(c, "buy", 1, "crumb_pile")
		h:advance(0.1)
		t.eq(c.data.stats.night, nil)
		Bus.metric:Fire(c, "buy", 1, "amber_seep")
		h:advance(0.1)
		t.eq(c.data.stats.night, 1)
	end,
	["leaving says where, how far and for how long"] = function(t)
		local h = boot()
		local p = join(h, "A", 1)
		h:request(p, "Track", "doing", "research")
		h:advance(180, 1)
		h:leave(p)
		h:advance(1)
		local quit = events(h, "SessionEnd")
		t.eq(#quit, 1)
		t.near(quit[1].value, 3, 0.3)
		t.eq(quit[1].fields.CustomField01, "research")
		t.eq(quit[1].fields.CustomField02, "1 new")
		t.eq(quit[1].fields.CustomField03, "2 1 to 5 min")
		t.eq(#events(h, "Visit"), 1)
		-- someone whose game never finished loading
		local q = h:join("B", 2)
		h:advance(3)
		h:leave(q)
		h:advance(1)
		t.eq(events(h, "SessionEnd")[2].fields.CustomField01, "loading")
		h:assertClean()
	end,
	["money is added up by what it was for"] = function(t)
		local h, Colonies = boot()
		local p = join(h, "A", 1)
		local c = Colonies.get(p)
		h.analytics = {}
		for _ = 1, 200 do
			c:give("amber", 2, "robux")
		end
		c:give("sugar", 1e6, "welcome")
		h:request(p, "BuyLand", 2, 2)
		h:advance(10)
		t.eq(#flows(h, "robux"), 0, "not one by one")
		h:advance(320, 1)
		local amber = flows(h, "robux")
		t.eq(#amber, 1)
		t.eq(
			{ amber[1].amount, amber[1].currency, amber[1].flow, amber[1].kind },
			{ 400, "Amber", "Source", "IAP" }
		)
		t.eq(#flows(h, "welcome_gift"), 1)
		c:spend("amber", 5)
		h:leave(p) -- what is left goes out with the player
		h:advance(1)
		t.eq(#flows(h, "other"), 1)
		t.eq(flows(h, "other")[1].flow, "Sink")
	end,
	["money knows the service it came through"] = function(t)
		local h, Colonies = boot()
		local p = join(h, "A", 1)
		local c = Colonies.get(p)
		local heard = {}
		h:serverModule("Bus").wallet:Connect(function(_, currency, amount, why)
			heard[`{why} {currency} {if amount > 0 then "in" else "out"}`] = true
		end)
		c:set({ "materials", "crumbs" }, 20)
		c.player.Character:PivotTo(h:shared("Config/Territories").MARKET)
		h:advance(1)
		local ok = h:request(p, "Sell")
		t.ok(ok)
		t.ok(heard["MarketService sugar in"], "selling")
		c:give("sugar", 1e6, "welcome")
		t.ok(h:request(p, "BuyItem", "crumb_pile", 1))
		t.ok(heard["ShopService sugar out"], "buying")
	end,
	["events stay far below Roblox's limit, and what does not fit is not lost"] = function(t)
		local h, Colonies = boot()
		local players = {}
		for i = 1, 6 do
			local p = join(h, "P" .. i, i)
			table.insert(players, Colonies.get(p))
		end
		h.analytics = {}
		local from = h.time
		local Bus = h:serverModule("Bus")
		for _ = 1, 100 do
			for _, c in players do
				Bus.purchased:Fire(c, "amber_15", 5)
				c:give("amber", 1, "robux")
			end
			h:advance(0.6)
		end
		-- Roblox: 120 a minute and 20 for each player
		t.ok(h.time - from >= 59)
		t.ok(#h.analytics <= 120 + 20 * 6, #h.analytics .. " in a minute")
		t.ok(#h.analytics > 100, "but plenty")
		h:advance(700, 1)
		local total = 0
		for _, e in flows(h, "robux") do
			total += e.amount
		end
		t.eq(total, 600)
		h:assertClean()
	end,
	["wild colonies and Studio send nothing, and a failure harms nobody"] = function(t)
		local h = boot()
		join(h, "A", 1)
		h:advance(400, 1)
		for _, e in h.analytics do
			t.eq(e.user, 1)
		end
		local s = Harness.new()
		s.studio = true
		s:runScripts("server")
		s:advance(0.1)
		join(s, "A", 1)
		s:advance(30, 1)
		t.eq(#s.analytics, 0)
		s:assertClean()
		local f = Harness.new()
		f.analyticsFail = true
		f:runScripts("server")
		f:advance(0.1)
		local p = join(f, "A", 1)
		f:advance(30, 1)
		f:leave(p)
		f:advance(1)
		f:assertClean()
	end,
	["every purchase delivers something to a new and to a rich colony"] = function(t)
		for _, rich in { false, true } do
			local h, Colonies = boot()
			local Shop = h:shared("Config/Shop")
			local Buildings = h:shared("Config/Buildings")
			local p = join(h, "A", 1)
			local c = Colonies.get(p)
			if rich then
				c:give("sugar", 1e12)
				for _, r in h:shared("Config/Research").list do
					c:set({ "research", "done", r.id }, true)
				end
			end
			for i, product in Shop.products do
				product.id = 1000 + i
			end
			for i, product in Shop.products do
				h:request(p, "Ready")
				local rarity = product.key:match("^building_(.+)$")
				for _, def in Buildings.list do
					if rarity and def.shop and def.rarity:lower() == rarity and def.tag ~= "mutate" then
						h:request(p, "WishBuilding", def.id)
						break
					end
				end
				h:advance(1)
				local money = c.data.sugar + c.data.amber
				local held = 0
				for _, n in c.data.inventory do
					held += n
				end
				local boosts = 0
				for _, till in c.data.boosts do
					boosts += till
				end
				local decision
				h:env("server").spawn(function()
					decision = h:service("MarketplaceService").ProcessReceipt({
						PurchaseId = "r" .. i,
						ProductId = product.id,
						PlayerId = 1,
						CurrencySpent = product.robux,
					}).Name
				end)
				h:advance(1)
				t.eq(decision, "PurchaseGranted", product.key)
				local heldNow, boostsNow = 0, 0
				for _, n in c.data.inventory do
					heldNow += n
				end
				for _, till in c.data.boosts do
					boostsNow += till
				end
				t.ok(
					c.data.sugar + c.data.amber > money or heldNow > held or boostsNow > boosts,
					`{product.key} gave nothing (rich: {rich})`
				)
			end
			h:assertClean()
		end
	end,
	["the Mutation Pool can't be bought with Robux where chance may not be sold"] = function(t)
		local h, Colonies = boot()
		for _, product in h:shared("Config/Shop").products do
			product.id = 77
		end
		local p = join(h, "A", 1)
		h.policy.ArePaidRandomItemsRestricted = true
		local ok, why = h:request(p, "WishBuilding", "mutation_pool")
		t.ok(not ok and why:find("region"), tostring(why))
		h.policy.ArePaidRandomItemsRestricted = false
		h:advance(1)
		t.eq((h:request(p, "WishBuilding", "mutation_pool")), true)
	end,

	---------------------------------------------------------------- badges
	["badges wait for the end of the first minutes, come one by one, and are not lost by leaving"] = function(t)
		local h, Colonies = boot()
		for i, badge in h:shared("Config/Badges") do
			badge.id = 500 + i
		end
		local p = join(h, "A", 1)
		local c = Colonies.get(p)
		for _, metric in { "collect", "earn", "capture" } do
			h:serverModule("Bus").metric:Fire(c, metric, 1)
		end
		h:advance(60, 1)
		t.eq(h.badgeCalls, 0, "Roblox's notice would lie over the buttons")
		h:leave(p)
		h:advance(2)
		local h2, Colonies2 = again(h)
		for i, badge in h2:shared("Config/Badges") do
			badge.id = 500 + i
		end
		local p2 = join(h2, "A", 1)
		local c2 = Colonies2.get(p2)
		h2:advance(30, 1)
		t.eq(h2.badgeCalls, 0, "still learning")
		t.ok(h2:request(p2, "SetSetting", "tutorial", 100))
		h2:advance(20, 1)
		t.eq(h2.badgeCalls, 0, "the first skill lesson")
		c2:set({ "settings", "walksLater" }, "b") -- put off
		local calls, last = 0, -math.huge
		for _ = 1, 60 do
			h2:advance(0.5)
			if h2.badgeCalls > calls then
				t.eq(h2.badgeCalls, calls + 1)
				t.ok(h2.time - last > 5, `{h2.time - last} s apart`)
				calls, last = h2.badgeCalls, h2.time
			end
		end
		t.eq(c2.data.badges, { first_forager = true, first_sale = true, first_camp = true })
		h:assertClean()
		h2:assertClean()
	end,
	["a badge is awarded once, remembered, and given to older saves"] = function(t)
		local h, Colonies = boot()
		for i, badge in h:shared("Config/Badges") do
			badge.id = if badge.key == "millionaire" then 0 else 500 + i
		end
		local p = join(h, "A", 1)
		local c = Colonies.get(p)
		grown(c)
		h:advance(10)
		t.eq(h.badgeCalls, 0, "nothing earned yet")
		h:serverModule("Bus").metric:Fire(c, "earn", 2e6)
		h:advance(10)
		t.eq(c.data.badges, { first_sale = true })
		t.eq(h.badgeCalls, 1)
		h:advance(60, 1)
		t.eq(h.badgeCalls, 1, "asked once")
		h:leave(p)
		h:advance(2)

		local h2, Colonies2 = again(h)
		for i, badge in h2:shared("Config/Badges") do
			badge.id = 500 + i
		end
		local p2 = join(h2, "A", 1)
		h2:advance(10)
		t.ok(Colonies2.get(p2).data.badges.millionaire, "its id came later")
		h:assertClean()
		h2:assertClean()
	end,
	["a failed award is tried again, not at once, and one Roblox already gave is noted"] = function(t)
		local h, Colonies = boot()
		for i, badge in h:shared("Config/Badges") do
			badge.id = if badge.key == "first_sale" or badge.key == "first_queen" then 500 + i else 0
		end
		h.badges["1:502"] = true -- first_sale, from a save that was lost
		h.badgesFail = true
		local p = join(h, "A", 1)
		local c = Colonies.get(p)
		grown(c)
		h:serverModule("Bus").metric:Fire(c, "earn", 5)
		h:advance(60, 1)
		t.eq(h.badgeCalls, 1)
		t.eq(next(c.data.badges), nil)
		h.badgesFail = false
		h:advance(120, 1)
		t.eq(c.data.badges, { first_sale = true })
		h:assertClean()
	end,
	["every badge can be earned, the secret one by finding the gnome"] = function(t)
		local h, Colonies = boot()
		local list = h:shared("Config/Badges")
		local Ids, n = h:shared("Config/BadgeIds"), 0
		for _ in Ids do
			n += 1
		end
		t.eq(#list, n)
		for i, badge in list do
			badge.id = 500 + i
			t.ok(#badge.name <= 50 and #badge.desc <= 200)
		end
		local p, c = join(h, "A", 1)
		grown(c)
		local Buildings = h:shared("Config/Buildings")
		for _, def in Buildings.list do
			c:set({ "index", def.id }, true)
		end
		for _, def in h:shared("Config/Research").list do
			c:set({ "research", "done", def.id }, true)
		end
		for _, q in h:shared("Config/Queens").list do
			c:set({ "queens", "met", q.id }, true)
		end
		for name, value in
			{
				collect = 1,
				earn = 1e12,
				capture = 1,
				research = 1,
				night = 1,
				boss = 3,
				["capture:Picnic"] = 1,
			}
		do
			c:set({ "stats", name }, value)
		end
		for _, e in h:shared("Config/Events").list do
			if e.boss then
				c:set({ "stats", "boss:" .. e.boss }, 1)
			end
		end
		c:set({ "challenges", "best" }, { days = 7, kill = 10000 })
		h:advance(120, 1)
		for _, badge in list do
			local shown = c.data.badges[badge.key]
			if badge.key == "secret" or badge.key == "together" or badge.key == "supercolony" then
				t.eq(shown, nil, badge.key)
			else
				t.ok(shown, badge.key)
			end
		end
		p.Character:PivotTo(roblox.CFrame.new(345, 5, -597.6))
		h:advance(10)
		t.ok(c.data.badges.secret, "found him")
		h:assertClean()
	end,
	["nothing is awarded in Studio or without ids"] = function(t)
		local h, Colonies = boot()
		local c = Colonies.get((join(h, "A", 1)))
		h:serverModule("Bus").metric:Fire(c, "earn", 5)
		h:advance(10)
		t.eq(h.badgeCalls, 0)
	end,
	["the launch check names what is missing outside the code"] = function(t)
		local h = boot()
		local Shop = h:shared("Config/Shop")
		Shop.passes[1].id, Shop.passes[2].id, Shop.products[1].id = 11, 11, 12
		h.robux = { [11] = Shop.passes[1].robux, [12] = 999 }
		local lines
		h:env("server").spawn(function()
			lines = h:serverModule("LaunchCheck").report()
		end)
		h:advance(1)
		local all = table.concat(lines, "\n")
		t.ok(all:find("OK  pass swift", 1, true), all)
		t.ok(all:find("has the same id as swift", 1, true))
		t.ok(all:find("costs 999 on Roblox", 1, true))
		t.ok(all:find("LATER  badge secret has no id yet", 1, true))
		h:assertClean()
	end,
	["the client tells what it is busy with"] = function(t)
		local h = Harness.new()
		h:runScripts("server")
		h:advance(0.1)
		local p = h:join("A", 1)
		h:advance(0.5)
		h:runScripts("client", p)
		h:advance(5)
		t.eq(events(h, "Visit")[1].fields.CustomField01, "computer")
		t.eq(steps(h, "FirstMinutes")[3], "3 place")
		h:request(p, "SetSetting", "tutorial", 100)
		h:advance(2)
		local Bridge = h:find("StarterPlayer/StarterPlayerScripts/Client/Bridge", h:env("client", p))
		Bridge.open:Fire("premium")
		h:advance(6)
		t.eq(steps(h, "RobuxShop"), { "1 opened", "2 looked" })
		Bridge.open:Fire(nil)
		h:advance(2)
		h:leave(p)
		h:advance(1)
		t.eq(events(h, "SessionEnd")[1].fields.CustomField01, "at home")
		h:assertClean()
	end,
}
