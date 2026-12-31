-- Budgets for what the game asks of the engine. They count, so they are the same on every machine; `lune run tools/perf`
-- prints today's numbers. A budget that breaks means the game got heavier: find out why before raising it.
local Meter = require("../support/meter")
local Yard = require("../support/yard")
local layout = require("../support/layout")
local roblox = require("@lune/roblox")

local function screens(y)
	local names = {}
	for _, module in y.h:service("StarterPlayer").StarterPlayerScripts.Client.UI.Screens:GetChildren() do
		table.insert(names, module.Name)
	end
	table.sort(names)
	return names
end

return {
	["six grown colonies at war stay within what a frame may cost"] = function(t)
		local y = Yard.new({ world = true })
		Yard.client(y)
		Yard.brawl(y, 130)
		local meter = Meter.new(y.h)
		local function at(where)
			Yard.look(y, where)
			y.h:advance(4, 1 / 30)
			return meter:record(2, 60)
		end
		local home, away, battle = at("home"), at("away"), at("battle")
		t.ok(home.moved < 1000, `home moves {home.moved} parts`)
		t.ok(battle.moved < 2100, `battle moves {battle.moved} parts`)
		for name, r in { home = home, away = away, battle = battle } do
			t.ok(r.changed < 30, `{name}: {r.changed} property changes`)
			t.ok(r.created < 4, `{name}: {r.created} new instances`)
		end
		-- with the back to everything only the butterflies are left
		t.ok(away.moved < 40, `away moves {away.moved} parts`)
		t.eq(#y.h.errors, 0)

		local casts = 0
		for _, d in y.h:service("Workspace").World:GetDescendants() do
			if d:IsA("BasePart") then
				casts += if d.CastShadow and d.Transparency < 1 then 1 else 0
				t.ok(d.Anchored and not d.CanTouch, d:GetFullName())
			end
		end
		t.ok(casts < 4800, `{casts} parts of the yard cast shadows`)
		local Ants, Units = y.h:shared("Models/Ants", y.env), y.h:shared("Config/Units", y.env)
		for _, def in Units.list do
			for lod, most in { 24, 0, 24 } do
				local n = 0
				for _, part in Ants.build(Ants.keyFor(def), roblox.Color3.new(1, 0, 0), 1, lod).parts do
					t.ok(not (part.CanCollide or part.CanTouch or part.CanQuery), def.id)
					n += if part.CastShadow then 1 else 0
				end
				t.ok(n <= most, `{def.id} version {lod} casts {n} shadows`)
			end
		end
	end,
	["whoever turns round quickly finds everybody in place"] = function(t)
		local y = Yard.new({ warm = 5, players = 2 })
		Yard.client(y)
		-- every walker is either put away or on a plot, never in the middle of the world
		local plotCFrame = y.h:shared("Config/Territories", y.env).plotCFrame
		local function strays()
			local n = 0
			for _, d in y.h:service("Workspace").Ambient.Walkers:GetDescendants() do
				if d:IsA("BasePart") then
					local lost = d.Position.Y < 5000
					for slot = 1, 6 do
						local p = plotCFrame(slot):PointToObjectSpace(d.Position)
						lost = lost and math.max(math.abs(p.X), math.abs(p.Z)) > 110
					end
					n += if lost then 1 else 0
				end
			end
			return n
		end
		for i, where in { "away", "home", "away", "home" } do
			Yard.look(y, where)
			y.h:advance(2 / 60, 1 / 60) -- two, because new walkers join after a frame is drawn
			t.eq(strays(), 0, `turn {i}`)
			y.h:advance(3, 1 / 30)
			t.eq(strays(), 0, `after turn {i}`)
		end
		y.h:assertClean()
	end,
	["every window stays within its budget and leaves nothing behind"] = function(t)
		local y = Yard.new({ warm = 2, players = 1 })
		-- somebody who knows skills, or the first lesson comes before all news
		y.h:serverModule("Services/ColonyService").get(y.player):set({ "research", "done", "forage_1" }, true)
		Yard.client(y)
		local h, gui = y.h, y.player.PlayerGui
		local Bridge = y.client("Bridge")
		h:advance(6, 1 / 10)
		t.eq(gui:FindFirstChild("Loading"), nil, "the loading picture has gone")
		local rest = Meter.holds(h, gui)
		t.ok(rest.instances < 3500, `the game's own interface has {rest.instances} objects`)
		t.ok(rest.viewports < 70, `and {rest.viewports} pictures`)
		-- when all games are ready again, once its news has come and gone
		local colony = h:serverModule("Services/ColonyService").get(y.player)
		colony:set({ "stats", "play" }, 4000)
		colony:set({ "settings", "tips" }, false) -- one on the screen listens to things too
		colony:set({ "playGifts", "seconds" }, 200) -- the first gift is ready all along, or it would come up in between
		h:advance(1, 1 / 30)
		t.ok(gui:FindFirstChild("Notice"))
		h:advance(28, 1 / 10)
		t.eq(gui:FindFirstChild("Notice"), nil)
		local ready = Meter.holds(h, gui).instances
		t.ok(ready < 3500, `{ready} objects while games are ready`)
		local function around()
			for _, name in screens(y) do
				for _, tab in y.client("UI/Screens/" .. name).tabs or { { id = nil } } do
					Bridge.open:Fire(name, tab.id)
					local first = #gui.Windows:GetDescendants()
					h:advance(1.5, 1 / 10)
					local r = Meter.holds(h, gui.Windows)
					local label = `{name} {tab.id or ""}`
					t.ok(first < 3400, `{label} makes {first} objects in one frame`)
					t.ok(
						r.instances < (if name == "shop" then 5200 else 4000),
						`{label}: {r.instances} objects`
					)
				end
			end
			Bridge.open:Fire(nil)
			h:advance(2, 1 / 10)
			for _ = 1, 15 do -- news of the yard may come up at any moment, and goes by itself
				if not gui.Overlay:FindFirstChildWhichIsA("TextLabel", true) then
					break
				end
				h:advance(1, 1 / 10)
			end
		end
		around()
		local once = { Meter.holds(h, gui.Hud), Meter.holds(h, gui.Overlay) }
		around()
		for i, layer in { gui.Hud, gui.Overlay } do
			local twice = Meter.holds(h, layer)
			t.eq(twice.instances, once[i].instances)
			t.eq(twice.handlers, once[i].handlers)
			t.ok(twice.timers <= once[i].timers, `{twice.timers} timers after {once[i].timers}`) -- one may have run out
		end
		t.eq(#gui.Windows:GetDescendants(), 2)
		t.eq(#h.errors, 0)
	end,
	["decoration rests while hidden, scrolled away or behind nothing, and wakes at once"] = function(t)
		local y = Yard.new({ warm = 1, players = 1 })
		Yard.client(y)
		local h, g = y.h, y.env.genv
		local Motion = y.client("UI/Motion")
		local gui = g.Instance.new("ScreenGui")
		gui.Parent = y.player.PlayerGui
		local list = g.Instance.new("ScrollingFrame")
		list.Parent = gui
		list._props.AbsoluteSize, list._props.AbsolutePosition =
			roblox.Vector2.new(400, 300), roblox.Vector2.zero
		local f = g.Instance.new("Frame")
		f.Parent = list
		f._props.AbsoluteSize, f._props.AbsolutePosition = roblox.Vector2.new(100, 100), roblox.Vector2.zero
		local runs = 0
		Motion.add(f, function()
			runs += 1
		end)
		local function count(expected, why)
			h:advance(0.2, 1 / 60)
			runs = 0
			h:advance(1, 1 / 60)
			t.ok(if expected then runs >= 28 else runs == 0, `{why}: {runs} runs`)
		end
		count(true, "in view")
		f._props.AbsolutePosition = roblox.Vector2.new(0, 900)
		count(false, "far down the list")
		f._props.AbsolutePosition = roblox.Vector2.new(0, 350)
		count(true, "about to scroll in")
		list.Visible = false
		count(false, "hidden")
		list.Visible = true
		count(true, "shown again")
		gui.Enabled = false
		count(false, "interface switched off")
		gui:Destroy()
		-- the real thing: nothing in a hidden part of the interface is written to
		layout(h, y.player)
		h:advance(0.5, 1 / 60)
		local r = Meter.new(h):record(2, 60)
		t.ok(r.loops.Motion.gui < 9, `{r.loops.Motion.gui} changes a frame at rest`)
	end,
	["a slow device gets help step by step, a good or capped one never does"] = function(t)
		local y = Yard.new({ warm = 1, players = 1 })
		Yard.client(y)
		local Pace, Motion = y.client("Pace"), y.client("UI/Motion")
		local function run(fps, seconds)
			for _ = 1, seconds * fps do
				Pace.step(1 / fps)
			end
		end
		for _, fps in { 60, 144, 30, 29.5 } do
			run(fps, 60)
			t.eq(Pace.level, 1, `{fps} frames a second`)
		end
		run(60, 4)
		Pace.step(3) -- loading
		run(20, 3)
		run(60, 10)
		t.eq(Pace.level, 1, "a hiccup is not a slow device")
		run(20, 7)
		t.eq(Pace.level, 2)
		t.ok(Pace.smooth < 110 and Pace.crowd < 1 and Motion.slower > 1)
		run(20, 30)
		t.eq(Pace.level, 3, "and no further")
		-- helped just enough: back and forth, but ever more rarely
		local changes, last = 0, Pace.level
		for _ = 1, 3600 / 2 do
			run(if Pace.level == 1 then 24 else 40, 2)
			changes += if Pace.level ~= last then 1 else 0
			last = Pace.level
		end
		t.ok(changes <= 12, `{changes} changes in an hour`)
		run(60, 3000)
		t.eq(Pace.level, 1, "a device that recovers gets everything back")
		t.eq(Motion.slower, 1)
	end,
	["a long session does not pile anything up"] = function(t)
		local y = Yard.new({ warm = 2, players = 3 })
		Yard.client(y)
		local h = y.h
		local Bridge = y.client("Bridge")
		local seen = {}
		for minute = 1, 12 do
			local guest = h:join("Guest" .. minute, 5000 + minute)
			Bridge.open:Fire(({ "shop", "premium", "research", "colony", "sell", "index" })[minute % 6 + 1])
			h:advance(20, 0.25)
			Bridge.open:Fire(nil)
			Yard.look(y, if minute % 2 == 0 then "home" else "battle")
			Yard.brawl(y, 10)
			h:advance(20, 0.25)
			h:leave(guest)
			h:advance(20, 0.25)
			local held = Meter.holds(h, y.player.PlayerGui)
			held.world = #h:service("Workspace"):GetDescendants()
			seen[minute] = held
		end
		for _, kind in { "instances", "handlers", "timers", "world" } do
			local early, late =
				math.max(seen[5][kind], seen[6][kind]), math.max(seen[11][kind], seen[12][kind])
			t.ok(late <= early * 1.15 + 4, `{kind}: {early} after 6 minutes, {late} after 12`)
		end
		t.eq(#h.errors, 0)
	end,
}
