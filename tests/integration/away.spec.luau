-- Coming back: the time away is always greeted, and one press hands over everything that was made.
local roblox = require("@lune/roblox")
local Harness = require("../harness")

local PHONE = roblox.Vector2.new(667, 375)
local HOUR = 3600

local function boot(options)
	options = options or {}
	options.bots = false
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	return h
end
local function colonyOf(h, p)
	return h:serverModule("Services/ColonyService").get(p)
end
local function build(h, p, c, id, x, z)
	c:set({ "inventory", id }, (c.data.inventory[id] or 0) + 1)
	local ok, uid = h:request(p, "Place", id, x, z, 0)
	assert(ok, uid)
	if not c.data.buildings[uid].built then
		h:serverModule("Services/BuildingService").finishDigging(c)
	end
	return uid
end
-- A first visit that ends in the middle of play. `prepare(h, player, colony)`.
local function visit(prepare)
	local h = boot()
	local p = h:join("Maple", 7)
	h:advance(1)
	local c = colonyOf(h, p)
	c:set({ "settings", "tutorial" }, 100)
	c:setSource("test", { { stat = "workers.bonus", op = "add", value = 100 } })
	prepare(h, p, c)
	h:advance(1)
	h:leave(p)
	h:advance(1)
	h:assertClean()
	return h
end
-- Back on another server. As in Roblox the client starts right away, waits for its colony, and hears everything the
-- server says in the same moment at once; `late` lets it start that many seconds after the colony was loaded.
local function back(h, gap, options)
	options = options or {}
	local h2 = boot({
		stores = h.stores,
		epoch = h.epoch + h.time + gap,
		jobId = `job-{h.epoch + h.time}`,
		viewport = options.viewport,
		loading = true, -- the real loading screen, which the greeting has to wait for
	})
	h2:serverModule("Bus").joined:Connect(function(colony)
		colony:setSource("test", {
			{ stat = "workers.bonus", op = "add", value = 100 },
			{ stat = "forage.rate", op = "mult", value = options.speed or 1 },
		})
	end)
	local p = h2:join("Maple", 7)
	if options.late then
		h2:advance(options.late)
	end
	h2:runScripts("client", p)
	h2:advance(options.wait or 7.5) -- the loading screen takes 3 s and fades
	local c = colonyOf(h2, p)
	local w = { h = h2, player = p, colony = c, data = c.data, gui = p.PlayerGui }
	function w.find(text)
		for _, d in w.gui.Overlay:GetDescendants() do
			if d:IsA("TextLabel") and d.Text:find(text, 1, true) then
				return d
			end
		end
		return nil
	end
	function w.press(text)
		h2:fire(assert(w.find(text), text):FindFirstAncestorWhichIsA("TextButton"), "Activated")
		h2:advance(0.5)
	end
	function w.waiting()
		return h2:shared("Logic/Production")
			.waiting(w.data.buildings, w.data.derived.output, h2.epoch + h2.time)
	end
	return w
end
local function pile(h, p, c)
	build(h, p, c, "crumb_pile", 28, 2)
	h:request(p, "CollectAll")
	h:request(p, "Sell")
end

return {
	["Roblox's menu: the words are there in the same frame, tell what the colony makes, and leave at once"] = function(
		t
	)
		local h = Harness.new({ viewport = require("@lune/roblox").Vector2.new(1920, 1080) })
		h:runScripts("server")
		h:advance(0.1)
		local p = h:join("A", 1)
		h:advance(0.5)
		h:runScripts("client", p)
		h:advance(2)
		local gui, menu = t.ok(p.PlayerGui:FindFirstChild("Offline")), h:service("GuiService")
		local function says(text)
			for _, d in gui:GetDescendants() do
				if d:IsA("TextLabel") and d.Text:find(text, 1, true) then
					return true
				end
			end
			return false
		end
		t.eq(gui.Enabled, false)
		h:fire(menu, "MenuOpened")
		t.eq(gui.Enabled, true)
		t.ok(says("YOUR COLONY WORKS OFFLINE"))
		t.ok(says("Come back to a full base!"), "nothing works there yet")
		h:fire(menu, "MenuClosed")
		t.eq(gui.Enabled, false)
		local State = h:find("StarterPlayer/StarterPlayerScripts/Client/State", h:env("client", p))
		State.me.buildings.x =
			{ id = "crumb_pile", built = true, stored = 0, lastTick = 0, x = 0, z = 0, rot = 0 }
		State.me.derived.output.x = { rate = 100, cap = 10, crew = 1, jobs = 1 }
		h:fire(menu, "MenuOpened")
		t.ok(says("Sugar a minute"))
		h:assertClean()
	end,
	["everyone who returns is greeted, however fast or slow their client is"] = function(t)
		for _, late in { 0, 0.5, 5 } do
			local w = back(visit(pile), 5 * HOUR, { late = if late > 0 then late else nil })
			t.ok(w.find("Welcome back!"), `client {late} s after the colony`)
			t.ok(w.find("+720"), "a full pile")
			w.h:assertClean()
		end
	end,
	["also who left in the middle of the tutorial, or whose tutorial was never marked as done"] = function(t)
		for _, tutorial in { 0, 10, 99 } do
			local h = visit(function(h, p, c)
				pile(h, p, c)
				c:set({ "settings", "tutorial" }, if tutorial > 0 then tutorial else nil)
			end)
			local w = back(h, 5 * HOUR)
			t.ok(w.find("Welcome back!"), `tutorial {tutorial}`)
			w.press("Claim!")
			t.ok(not w.find("Welcome back!"), "then the tutorial has the floor again")
			t.eq(w.data.materials.crumbs, 720)
			w.h:assertClean()
		end
	end,
	["not at the first visit, nor after a hop to another yard"] = function(t)
		local h = boot()
		local p = h:join("Maple", 7)
		h:runScripts("client", p)
		h:advance(3)
		t.eq(colonyOf(h, p).data.derived.away, nil)
		h:leave(p)
		h:advance(1)
		local w = back(h, 20)
		t.eq(w.data.derived.away, nil)
		t.ok(not w.find("Welcome back!"))
		w.h:leave(w.player)
		w.h:advance(1)
		w = back(w.h, 120)
		t.ok(w.find("Welcome back!"), "two minutes are enough")
	end,
	["it waits for the loading screen, and a server that crashed is no reason to say nothing"] = function(t)
		local h = boot()
		local p = h:join("Maple", 7)
		h:advance(1)
		local c = colonyOf(h, p)
		c:set({ "settings", "tutorial" }, 100)
		build(h, p, c, "crumb_pile", 28, 2)
		h:advance(130, 1) -- one autosave, and then the server is gone without another word
		local h2 = boot({ stores = h.stores, epoch = h.epoch + h.time + 2 * HOUR, jobId = "job-2" })
		p = h2:join("Maple", 7)
		local loading = h2:env("client", p).genv.Instance.new("ScreenGui")
		loading.Name = "Loading"
		loading.Parent = p.PlayerGui
		h2:runScripts("client", p)
		h2:advance(4)
		local function shown()
			for _, d in p.PlayerGui.Overlay:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == "Welcome back!" then
					return true
				end
			end
			return false
		end
		t.ok(not shown(), "nobody would see it")
		loading:Destroy()
		h2:advance(1)
		t.ok(shown())
		h2:assertClean()
	end,
	["one press brings everything, once, and leaves every forager and granary empty"] = function(t)
		local w = back(
			visit(function(h, p, c)
				pile(h, p, c)
				build(h, p, c, "clay_pit", 36, 10)
				build(h, p, c, "granary", 28, 10)
				h:advance(30, 1)
			end),
			9 * HOUR,
			{ viewport = PHONE }
		)
		local limits = table.clone(w.data.derived.carry)
		t.eq(limits, { crumbs = 4720, clay = 4720 })
		t.eq(w.data.derived.away.goods, limits, "worked until there was no more room")
		t.ok(w.data.derived.away.full)
		t.eq(w.data.materials, {})
		local collected = w.data.stats.collect
		w.press("Claim!")
		t.eq(w.data.materials, limits)
		t.eq(w.data.stats.collect - collected, 9440)
		t.eq({ w.waiting().crumbs, w.waiting().clay }, { 0, 0 })
		t.eq(w.data.derived.away, nil)
		t.ok(w.find("Go and sell!"), "and where to go with them")
		local ok, got = w.h:request(w.player, "ClaimAway")
		t.eq({ ok, got }, { true, {} }, "nothing twice")
		-- one trip sells it all
		t.ok(w.h:request(w.player, "Sell"))
		t.eq(w.data.materials, {})
		w.press("Later")
		t.ok(not w.find("Welcome back!"))
		w.h:assertClean()
	end,
	["closing the card takes what it promised as well"] = function(t)
		local w = back(visit(pile), 5 * HOUR)
		w.h:input(roblox.Enum.KeyCode.ButtonB, "Begin")
		w.h:advance(0.5)
		t.ok(not w.find("Welcome back!"), "closed")
		t.eq(w.data.materials, { crumbs = 720 })
		t.eq(w.data.derived.away, nil)
		w.h:assertClean()
	end,
	["unclaimed goods wait: turned, disconnected and back again"] = function(t)
		local first = back(visit(pile), 5 * HOUR)
		t.eq(first.waiting().crumbs, 720)
		first.h.viewport = roblox.Vector2.new(1920, 1080)
		first.h:fire(first.gui.Hud, "#AbsoluteSize")
		first.h:advance(0.5)
		t.eq(first.waiting().crumbs, 720, "still in the pile")
		first.h:leave(first.player)
		first.h:advance(1)
		local second = back(first.h, HOUR)
		t.eq(second.data.derived.away.goods, { crumbs = 720 }, "offered again")
		second.press("Claim!")
		t.eq(second.data.materials, { crumbs = 720 })
		first.h:assertClean()
		second.h:assertClean()
	end,
	["an older save with more than fits hands it all over, and work goes on once it is sold"] = function(t)
		local w = back(
			visit(function(h, p, c)
				pile(h, p, c)
				local granary = build(h, p, c, "granary", 28, 10)
				c:set({ "buildings", granary, "goods" }, { crumbs = 90000, honey = 40 })
			end),
			HOUR
		)
		w.press("Claim!")
		t.eq(w.data.materials.honey, 40)
		local crumbs = w.data.materials.crumbs
		t.ok(crumbs >= 90000)
		w.h:advance(60, 1)
		t.eq(w.waiting().crumbs, 0, "nothing on top")
		t.ok(w.h:request(w.player, "Sell"))
		w.h:advance(60, 1)
		t.ok(w.waiting().crumbs > 25)
		w.h:assertClean()
	end,
	["Night Shift: everything that limits offline earnings is doubled, room and the time of both Auto passes"] = function(
		t
	)
		local function night(...)
			local passes = { ... }
			local w = back(
				visit(function(h, p, c)
					pile(h, p, c)
					for _, key in passes do
						c.data.passes[key] = true
					end
					c.data.settings.autoSellAt = if table.find(passes, "auto_sell") then 0.1 else nil
					c.data.sugar = 0
				end),
				20 * HOUR
			)
			w.h:assertClean()
			return w
		end
		local w = night("night_shift")
		t.eq(w.data.derived.away.goods, { crumbs = 1440 })
		w.press("Claim!")
		t.eq(w.data.materials, { crumbs = 1440 }, "all of it in one trip")
		w = night("auto_collect")
		t.eq(w.data.materials, { crumbs = 1080 })
		t.eq(w.data.derived.away.goods, { crumbs = 1080 }, "brought already, and still told")
		local price = w.h:serverModule("World").root.market.prices.crumbs * 3
		w = night("auto_collect", "auto_sell")
		t.eq(next(w.data.derived.away.goods), nil)
		t.eq(w.data.derived.away.limit, 2 * HOUR)
		t.ok(w.data.derived.away.sugar > 0.6 * 2 * HOUR * price * 0.6)
		local long = night("auto_collect", "auto_sell", "night_shift")
		t.eq(long.data.derived.away.limit, 4 * HOUR)
		t.ok(long.data.derived.away.sugar > w.data.derived.away.sugar * 1.5)
	end,
	["away, the ants take four hours to fill the room, however much of it there is"] = function(t)
		local function crumbs(seconds, room, pass)
			local w = back(
				visit(function(h, p, c)
					pile(h, p, c)
					if pass then
						c.data.passes.night_shift = true
					end
				end),
				seconds,
				{ speed = 3 }
			)
			t.near(w.data.derived.output[next(w.data.derived.output)].rate, 1.8, 0.01, "three times as fast")
			local got = w.data.derived.away
			t.near(got.goods.crumbs, room, 25, `{seconds / HOUR} h`)
			return got.full
		end
		t.ok(not crumbs(HOUR, 180))
		t.ok(not crumbs(2 * HOUR, 360))
		t.ok(crumbs(4.1 * HOUR, 720))
		t.ok(crumbs(24 * HOUR, 720))
		t.ok(not crumbs(2 * HOUR, 720, true), "the Night Shift pass brings twice as much in the same time")
		t.ok(crumbs(4.1 * HOUR, 1440, true))
	end,
	["a forager that stands still says why"] = function(t)
		local w = back(visit(pile), 5 * HOUR)
		w.press("Claim!")
		w.press("Later")
		local v = w.h:find(
			"StarterPlayer/StarterPlayerScripts/Client/Controllers/BuildingRenderer",
			w.h:env("client", w.player)
		)
		local uid
		for id, b in w.data.buildings do
			uid = if b.id == "crumb_pile" then id else uid
		end
		local at = v.view(uid).cframe.Position
		w.h:service("Workspace").CurrentCamera.CFrame =
			roblox.CFrame.lookAt(at + roblox.Vector3.new(0, 60, 0.01), at)
		w.h:advance(1)
		t.eq(w.gui:FindFirstChild("ForagerPanel"):FindFirstChild("Count", true).Text, "Full: sell Crumbs")
		w.h
			:find("StarterPlayer/StarterPlayerScripts/Client/Bridge", w.h:env("client", w.player)).selected
			:Fire(uid)
		w.h:advance(1)
		local card = false
		for _, d in w.gui.Hud:GetDescendants() do
			card = card or (d:IsA("TextLabel") and d.Text == "Full: sell your Crumbs to go on!")
		end
		t.ok(card, "and on its card")
		w.h:request(w.player, "Sell")
		w.h:advance(5)
		t.ok(w.gui:FindFirstChild("ForagerPanel"):FindFirstChild("Count", true).Text:find("/720"))
		w.h:assertClean()
	end,
}
