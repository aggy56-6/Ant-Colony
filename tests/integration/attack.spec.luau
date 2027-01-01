-- The Army tool is taught as soon as an army can win a fort, and walking up to a place is enough to attack it.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local stall = require("../support/stall")

local function boot(options)
	options = options or {}
	local h = Harness.new({ viewport = roblox.Vector2.new(812, 375), bots = false, seed = 3 })
	local input = h:service("UserInputService")._props
	input.TouchEnabled, input.MouseEnabled, input.KeyboardEnabled = true, false, false
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Wanda", 7)
	h:advance(0.5)
	local service = h:serverModule("Services/ColonyService")
	local colony = service.get(p)
	h:settle(p)
	local data = colony.data
	data.settings.tipsShown = "abcdefghijklmnopqrstuvwxyzABCDE"
	data.settings.warCards = "wbb"
	data.settings.walksDone = options.walks or "abcdefghijklmnopqrstuvwxyz"
	data.stats.play, data.claims = 200, { welcome = true }
	data.stats.capture, data.stats["capture:TwigCamp"] = 1, 1
	local w =
		{ h = h, player = p, colony = colony, data = data, gui = p.PlayerGui, id = colony.id, toasts = {} }
	local built = 0
	function w.barracks(ids, wait)
		for _, id in ids do
			built += 1
			colony:set({ "buildings", tostring(700 + built) }, {
				id = id,
				x = 16 + built * 8,
				z = 2,
				rot = 0,
				built = true,
				stored = 0,
				lastTick = 0,
				worker = false,
			})
		end
		h:serverModule("Bus").buildingsChanged:Fire(colony)
		h:advance(wait or 30)
	end
	w.barracks(options.barracks or {})
	if options.before then
		options.before(w)
	end
	h:runScripts("client", p)
	h:advance(1)
	local env = h:env("client", p)
	function w.client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	w.World = h:serverModule("World")
	w.Territories = h:shared("Config/Territories")
	w.client("Bridge").toast:Connect(function(_, text)
		table.insert(w.toasts, text)
	end)
	-- Beside a place, `gap` studs outside its ring
	function w.stand(at, radius, gap)
		p.Character:PivotTo(roblox.CFrame.new(at.X, 4, at.Z + radius + (gap or 10)))
		h:advance(0.6)
	end
	function w.at(id, gap)
		local def = w.Territories.byId[id]
		w.stand(def.position, def.radius, gap)
	end
	-- The prompt, if there is one to press
	function w.prompt()
		for _, d in h:service("Workspace"):GetDescendants() do
			if d.Name == "Attack" and d:IsA("ProximityPrompt") and d.Enabled then
				return d
			end
		end
		return nil
	end
	function w.press()
		h:fire(assert(w.prompt(), "a prompt"), "Triggered", p)
		h:advance(0.6)
	end
	-- Presses the button with these words on a question.
	function w.answer(words)
		for _, d in w.gui.Overlay:GetDescendants() do
			if d:IsA("TextLabel") and d.Text == words then
				h:fire(d:FindFirstAncestorWhichIsA("TextButton"), "Activated")
				h:advance(0.6)
				return
			end
		end
		error("no " .. words, 2)
	end
	return w
end

local function card(w)
	local screen = w.gui:FindFirstChild("Guide")
	local hint = screen and screen.Root:FindFirstChild("Hint")
	return if hint and hint.Visible then hint:FindFirstChild("Words", true).Text else nil
end

return {
	["walking up to a wild place attacks it, tells the odds, and then calls back"] = function(t)
		local w = boot({ barracks = { "bullet_den", "bullet_den" } })
		local fort = "pebble_" .. tonumber(w.colony.slot) % 6 + 1 -- their own is easy, see Territories.first
		w.at(fort, 40)
		t.eq(w.prompt(), nil, "too far off")
		w.at(fort)
		local p = t.ok(w.prompt())
		t.eq(p.ActionText, "Attack!")
		t.eq(p.KeyboardKeyCode or roblox.Enum.KeyCode.E, roblox.Enum.KeyCode.E)
		t.ok(p.ObjectText:find("Garrison: You should win", 1, true), p.ObjectText)
		t.ok((p.Parent.Position - w.player.Character:GetPivot().Position).Magnitude < p.MaxActivationDistance)
		w.press()
		t.eq(w.data.armies["1"].target, fort)
		t.ok(table.find(w.toasts, `Your army attacks {w.Territories.byId[fort].name}!`))
		t.eq(w.prompt(), nil, "no second press by accident")
		w.h:advance(5)
		p = t.ok(w.prompt())
		t.eq(p.ActionText, "Retreat")
		t.ok(p.HoldDuration > 0, "held, not tapped")
		w.press()
		t.eq(w.data.armies["1"].target, nil)
		w.h:assertClean()
	end,

	["an army that guards its camp may go, one that fights may not, and without soldiers it says what to do"] = function(
		t
	)
		local w = boot()
		local fort, camp = "pebble_" .. tonumber(w.colony.slot) % 6 + 1, "twig_" .. w.colony.slot
		w.at(fort)
		t.ok(t.ok(w.prompt()).ObjectText:find("You need soldiers", 1, true))
		w.press()
		t.ok(table.find(w.toasts, "You need soldiers first. Buy barracks in the Shop and build them!"))
		w.barracks({ "soldier_den" })
		t.ok(t.ok(w.prompt()).ObjectText:find("Too strong for you", 1, true), "said, not forbidden")
		w.World.set({ "territories", camp, "owner" }, w.id)
		w.colony:set({ "armies", "1", "target" }, camp)
		w.h:advance(1)
		w.press()
		t.eq(w.data.armies["1"].target, camp, "far too strong: it asks first")
		w.answer("Attack anyway")
		t.eq(w.data.armies["1"].target, fort)
		w.at("dew_" .. w.colony.slot)
		w.h:advance(5)
		w.press()
		t.eq(w.data.armies["1"].target, fort, "it stays in its fight")
		t.ok(table.find(w.toasts, "All your soldiers are fighting. Call them back in Army first!"))
		w.h:assertClean()
	end,

	["no prompt at one's own land, an ally's, a protected one's, or while something else has the floor"] = function(
		t
	)
		local w = boot({ barracks = { "soldier_den" } })
		local slot = tonumber(w.colony.slot)
		local fort, other = "pebble_" .. slot, tostring(slot % 6 + 1)
		w.at("home_" .. slot)
		t.eq(w.prompt(), nil, "home")
		w.at("home_" .. other)
		t.eq(w.prompt(), nil, "nobody lives there")
		w.World.set({ "territories", fort, "owner" }, w.id)
		w.at(fort)
		t.eq(w.prompt(), nil, "their own")
		w.World.set({ "territories", fort, "owner" }, "99")
		w.h:advance(0.6)
		t.ok(w.prompt(), "an enemy's")
		w.World.set({ "allies", w.id }, { ["99"] = true })
		w.h:advance(0.6)
		t.eq(w.prompt(), nil, "an ally's")
		w.World.set({ "allies", w.id }, nil)
		w.World.set({ "territories", fort, "owner" }, nil)
		w.at("twig_" .. other)
		t.ok(w.prompt())
		w.World.set({ "territories", "twig_" .. other, "protectedUntil" }, w.h.epoch + w.h.time + 500)
		w.h:advance(0.6)
		t.eq(w.prompt(), nil, "kept for a new player")
		w.at(fort)
		t.ok(w.prompt())
		w.client("Bridge").open:Fire("shop")
		w.h:advance(0.6)
		t.eq(w.prompt(), nil, "a window")
		w.client("Bridge").open:Fire(nil)
		w.h:advance(1)
		t.ok(w.prompt())
		w.World.set({ "event", "outposts" }, {
			outpost_1 = { name = "Termite Outpost", x = 700, z = 700, radius = 26, defenders = 6 },
		})
		w.stand(roblox.Vector3.new(700, 0, 700), 26)
		t.eq(t.ok(w.prompt()).ObjectText, "Termite Outpost: 6 termites left")
		w.h:assertClean()
	end,

	["attacking a player from under one's own protection asks first"] = function(t)
		local w = boot({ barracks = { "soldier_den" } })
		local b = w.h:join("Bea", 8)
		w.h:advance(1)
		local host = w.h:serverModule("Services/ColonyService").get(b)
		w.h:settle(b)
		host.data.protection = 0
		w.h:advance(2)
		w.colony.data.protection = 900
		w.h:advance(2)
		w.at("home_" .. host.slot)
		local p = t.ok(w.prompt())
		t.ok(p.ObjectText:find("Home of Bea", 1, true), p.ObjectText)
		w.press()
		t.eq(w.data.armies["1"].target, nil, "not yet")
		t.ok(w.gui.Overlay:FindFirstChild("Dialog", true), "the same question as in Army")
		w.h:assertClean()
	end,

	["the Army lesson comes as soon as the army can win, ahead of others, and teaches the tool to the end"] = function(
		t
	)
		local w = boot({
			barracks = { "soldier_den" },
			walks = "",
			before = function(w)
				w.data.sugar = 30000 -- others are ready too: the queen, the workers
				w.data.research.done.forage_1 = true -- the very first lesson is behind them
				w.data.stats.earn = 1e7
			end,
		})
		local h = w.h
		w.at("twig_" .. w.colony.slot, 60)
		h:advance(58)
		local taken = "pebble_" .. w.colony.slot
		w.World.set({ "territories", taken, "owner" }, "99") -- their own fort is somebody else's
		w.barracks({ "bullet_den", "bullet_den" }, 0.5)
		local Guide = w.client("UI/Guide")
		local from, said, invited = h.time, {}, nil
		local target
		while h.time - from < 400 and not (w.data.settings.walksDone or ""):find("l") do
			h:advance(0.5, 1 / 20)
			local text = card(w)
			if text and said[#said] ~= text then
				table.insert(said, text)
			end
			if text and text:find("strong enough to take a fort", 1, true) then
				invited = invited or h.time - from
			end
			target = w.data.armies["1"].target or target
			if target then
				local at = w.Territories.byId[target].position
				w.player.Character:PivotTo(roblox.CFrame.new(at.X, 4, at.Z))
			end
			if Guide.aimed then
				h:fire(Guide.find(Guide.aimed), "Activated")
			end
		end
		print("  " .. table.concat(said, "\n  "))
		t.ok(invited and invited < 35, `invited after {invited} s`)
		t.ok((w.data.settings.walksDone or ""):find("l"), "finished")
		t.ok(target and target:find("^pebble_") and target ~= taken, `another one: {target}`)
		t.eq(w.World.root.territories[target].owner, w.id, "and it is theirs")
		t.eq(w.data.armies["1"].target, nil, "called back by hand")
		local all = table.concat(said, "|")
		for _, words in
			{ "Tap the fort", "Press the bright button", "Run with your soldiers", "red Recall button" }
		do
			t.ok(all:find(words, 1, true), words)
		end
		h:assertClean()
	end,

	["the Attack button sends the army to the best place it can beat, and calls it back"] = function(t)
		local w = boot({ barracks = { "bullet_den", "bullet_den" } })
		local hud = w.gui.Hud.Root.Hud
		local slot = w.colony.slot
		local function says(text)
			for _, d in hud.Attack:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == text then
					return true
				end
			end
			return false
		end
		local function press()
			w.h:fire(hud.Attack, "Activated")
			w.h:advance(0.6)
		end
		w.h:advance(0.6)
		local plan = w.client("UI/March").plan(
			w.client("State").me,
			w.client("State").world,
			w.id,
			w.h.epoch + w.h.time,
			w.Territories.plotCFrame(tonumber(slot)).Position
		)
		t.eq(plan.act, "attack")
		local def = w.Territories.byId[plan.place]
		t.ok(def.kind ~= "Home" and says("Attack!") and says(def.name), plan.place)
		t.eq(hud.Watch.Visible, false)
		local watched = nil
		w.client("Bridge").watch:Connect(function(key)
			watched = key
		end)
		press()
		t.eq(w.data.armies["1"].target, plan.place)
		t.ok(table.find(w.toasts, `Your army attacks {def.name}!`))
		t.ok(says("Retreat") and hud.Watch.Visible)
		t.ok(w.h:service("Workspace"):FindFirstChild("Beacon", true), "the way there is shown")
		press()
		t.eq(w.data.armies["1"].target, plan.place, "a second tap by accident does nothing")
		w.h:fire(hud.Watch, "Activated")
		t.eq(watched, "1")
		w.h:advance(5)
		press()
		t.eq(w.data.armies["1"].target, nil)
		w.h:advance(1)
		t.ok(says("Attack!"))
		t.eq(w.h:service("Workspace"):FindFirstChild("Beacon", true), nil)
		w.h:assertClean()
	end,

	["without a fight to win the Attack button says why and leads to what helps"] = function(t)
		local w = boot()
		local hud = w.gui.Hud.Root.Hud
		local opened = {}
		w.client("Bridge").open:Connect(function(name, tab)
			table.insert(opened, `{name}/{tab}`)
		end)
		local function says(text)
			w.h:advance(0.6)
			for _, d in hud.Attack:GetDescendants() do
				if d:IsA("TextLabel") and d.Text == text then
					return true
				end
			end
			return false
		end
		t.ok(says("Get soldiers"))
		w.h:fire(hud.Attack, "Activated")
		w.h:advance(2)
		t.eq(opened[#opened], "shop/barracks", "it opens there by itself")
		t.eq(stall(w.h, w.h:env("client", w.player), w.player), "shop", "at the stall")
		w.client("Bridge").open:Fire(nil)
		local March, State = w.client("UI/March"), w.client("State")
		local function plan(change)
			local mine = table.clone(State.me)
			mine.derived = table.clone(mine.derived)
			change(mine)
			return March.plan(mine, State.world, w.id, w.h.epoch + w.h.time, roblox.Vector3.zero)
		end
		w.barracks({ "soldier_den" })
		t.eq(
			plan(function(mine)
				mine.derived.soldiers = 0
			end).act,
			"hatching"
		)
		t.eq(
			plan(function(mine)
				mine.derived.power = 1
			end).act,
			"weak"
		)
		w.World.set({ "territories", "twig_" .. w.colony.slot, "owner" }, w.id)
		w.colony:set({ "derived", "conquerCap" }, 0)
		t.eq(
			plan(function(mine)
				mine.derived.conquerCap = mine.derived.conquered
			end).act,
			"full"
		)
		w.h:assertClean()
	end,

	["the Attack button: first the own garrison, then the neighbourhood, then the whole yard"] = function(t)
		local w = boot({ barracks = { "soldier_den" } })
		local March, State, Territories = w.client("UI/March"), w.client("State"), w.Territories
		local slot = w.colony.slot
		local home = Territories.plotCFrame(tonumber(slot)).Position
		local function plan(taken, garrison, power)
			local mine = table.clone(State.me)
			mine.derived, mine.stats = table.clone(mine.derived), table.clone(mine.stats)
			mine.stats.capture, mine.stats["capture:PebbleGarrison"] = taken, garrison
			mine.derived.power, mine.derived.conquerCap = power, 30
			-- the avatar may stand anywhere
			local far = Territories.byId.picnic.position
			return March.plan(mine, State.world, w.id, w.h.epoch + w.h.time, far)
		end
		t.eq(plan(0, 0, 1e6).place, "twig_" .. slot)
		w.World.set({ "territories", "twig_" .. slot, "owner" }, w.id)
		w.h:advance(0.5)
		t.eq(plan(1, 0, 1e6).place, "pebble_" .. slot)
		local weak = plan(1, 0, 1)
		t.eq(weak.act, "weak", "it says so instead of sending them somewhere worse")
		t.eq(weak.place, "pebble_" .. slot)
		w.World.set({ "territories", "pebble_" .. slot, "owner" }, w.id)
		w.h:advance(0.5)
		for taken = 2, 5 do
			local place = plan(taken, 1, 1e6).place
			local off = (Territories.byId[place].position - home).Magnitude
			t.ok(off < 490, `{place} is {off} away`)
		end
		t.eq(plan(20, 1, 1e6).place, "picnic", "later the best one, wherever they stand")
		w.h:assertClean()
	end,

	["the Attack button sends every army, guards too"] = function(t)
		local w = boot({ barracks = { "bullet_den", "bullet_den" } })
		local March, State = w.client("UI/March"), w.client("State")
		local mine = table.clone(State.me)
		mine.derived, mine.stats = table.clone(mine.derived), table.clone(mine.stats)
		mine.derived.power, mine.derived.conquerCap, mine.derived.soldiers = 1e6, 30, 8
		mine.stats.capture, mine.stats["capture:PebbleGarrison"] = 1, 0
		local held = "twig_" .. w.colony.slot
		w.World.set({ "territories", held, "owner" }, w.id)
		w.h:advance(0.5)
		mine.armies, mine.buildings, mine.assign = {}, {}, {}
		for i = 1, 4 do
			local key = tostring(i)
			mine.armies[key] = { name = "Army " .. key, target = if i == 2 then held else nil }
			mine.buildings["b" .. key] = { id = "bullet_den", built = true }
			mine.assign["b" .. key] = key
		end
		local p = March.plan(mine, State.world, w.id, w.h.epoch + w.h.time, roblox.Vector3.zero)
		t.eq(p.act, "attack")
		table.sort(p.keys)
		t.eq(p.keys, { "1", "2", "3", "4" })
	end,

	["another colony's land comes last, homes never, and the question about protection stays"] = function(t)
		local w = boot({ barracks = { "bullet_den", "bullet_den" } })
		local March, State = w.client("UI/March"), w.client("State")
		local other = w.h:join("Ben", 8)
		w.h:advance(1)
		w.h:settle(other)
		w.World.set({ "leaders", "8" }, {
			name = "Ben",
			sugar = 0,
			kills = 0,
			conquered = 1,
			soldiers = 1,
			power = 1,
		})
		local slot = w.h:serverModule("Services/ColonyService").get(other).slot
		local held = "pebble_" .. slot
		w.World.set({ "territories", held, "owner" }, "8")
		w.h:advance(1)
		local function plan()
			return March.plan(
				State.me,
				State.world,
				w.id,
				w.h.epoch + w.h.time,
				w.Territories.byId[held].position
			)
		end
		t.ok(plan().place ~= held, "wild places first, even next to it")
		local left = {}
		for _, def in w.Territories.list do
			if def.id ~= held and def.kind ~= "Home" then
				left[def.id] = 1e12 -- given up a moment ago: nothing there for now
			end
		end
		w.data.derived.leftLand = left
		local mine = table.clone(State.me)
		mine.derived = table.clone(mine.derived)
		mine.derived.leftLand = left
		mine.stats = table.clone(mine.stats)
		mine.stats.capture, mine.stats["capture:PebbleGarrison"] = 20, 1 -- no longer kept near its home
		State.world.territories[held].protectedUntil = nil -- no longer new here
		State.world.leaders["8"].power = 1
		local p = March.plan(mine, State.world, w.id, w.h.epoch + w.h.time, roblox.Vector3.zero)
		t.eq(p.place, held)
		State.me.derived.protectedUntil = w.h.epoch + w.h.time + 500
		local asked = nil
		w.client("Bridge").ask:Connect(function(question)
			asked = question
		end)
		March.order(p.place, p.name, p.keys)
		w.h:advance(0.5)
		t.eq(asked and asked.title, "End your protection?")
		t.eq(w.data.armies["1"].target, nil, "nothing goes before the answer")
	end,
}
