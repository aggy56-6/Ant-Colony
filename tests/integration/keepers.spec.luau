-- The keepers of the Market Log: idle habits, greetings, the moth's flight and the Night Market's timer.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local C, V = roblox.CFrame, roblox.Vector3
local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"

local function boot(before)
	local h = Harness.new({ world = true, motion = true })
	h:runScripts("server")
	h:advance(0.1)
	local World = h:serverModule("World")
	local market = h:service("Workspace").World.Market
	if before then
		before(market, World, h)
	end
	local p = h:join("Watcher", 42)
	h:advance(0.5)
	h:settle(p)
	h:runScripts("client", p)
	h:advance(1)
	local w =
		{ h = h, player = p, market = market, World = World, camera = h:service("Workspace").CurrentCamera }
	w.prompt = market.Stall_nightMarket.ProximityPrompt
	-- the server's own switch, as ShopService sets it
	function w.night(open)
		World.set({ "nightMarket" }, {
			open = open,
			changesAt = h.epoch + h.time + (if open then 1200 else 2400),
			items = {},
		})
		h:advance(0.2, 1 / 30)
	end
	function w.keeper(name)
		return if name == "Mantis" then market.Parent.Passes.Mantis else market[name]
	end
	function w.look(name, distance)
		local at = w.keeper(name):GetPivot()
		w.camera.CFrame = C.lookAt(at * V.new(0, 14, -(distance or 45)), at * V.new(0, 9, 0))
	end
	function w.sign()
		local gui = p.PlayerGui.NightMarketSign
		return gui.Plate:FindFirstChild("Time", true).Text, gui
	end
	return w
end

local function parts(model)
	local list = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end
local function snapshot(model)
	local all = {}
	for i, part in parts(model) do
		all[i] = part.CFrame
	end
	return all
end
local function moved(model, before)
	local most = 0
	for i, part in parts(model) do
		most = math.max(most, (part.Position - before[i].Position).Magnitude)
	end
	return most
end
local function hidden(model, by)
	for _, part in parts(model) do
		if part.LocalTransparencyModifier ~= by then
			return false
		end
	end
	return true
end
local function lit(market)
	local n = 0
	for _, child in market:GetChildren() do
		if child.Name == "NightLantern" and child:FindFirstChildWhichIsA("Light").Enabled then
			n += 1
		end
	end
	return n
end

return {
	["every keeper moves while somebody looks, and only then"] = function(t)
		local w = boot()
		w.night(true)
		w.h:advance(7, 1 / 30)
		for _, name in { "Snail", "Beetle", "Queen", "Moth", "Mantis" } do
			local model = w.keeper(name)
			w.look(name)
			w.h:advance(0.2, 1 / 30)
			local before = snapshot(model)
			w.h:advance(0.4, 1 / 30)
			local far = moved(model, before)
			t.ok(far > 0.05 and far < 8, `{name} moves {far}`)
			w.camera.CFrame *= C.Angles(0, math.pi, 0)
			w.h:advance(0.1, 1 / 30)
			before = snapshot(model)
			w.h:advance(1, 1 / 30)
			t.eq(moved(model, before), 0, name .. " rests behind the camera")
			w.look(name, 400)
			w.h:advance(1, 1 / 30)
			t.eq(moved(model, before), 0, name .. " rests far away")
		end
		w.h:assertClean()
	end,
	["the moth flies in, lands, trades and flies off"] = function(t)
		local w = boot()
		local moth = w.market.Moth
		local built = snapshot(moth)
		w.look("Moth", 90)
		t.ok(hidden(moth, 1))
		t.eq(lit(w.market), 0)
		w.night(true)
		w.h:advance(0.8, 1 / 30)
		t.ok(hidden(moth, 0))
		t.ok(moved(moth, built) > 50, "it comes from high up")
		t.eq(w.prompt.Enabled, false)
		t.eq(w.camera.MothDust:FindFirstChildWhichIsA("ParticleEmitter").Enabled, true)
		w.h:advance(3, 1 / 30)
		t.eq(lit(w.market), 2)
		t.eq(w.prompt.Enabled, false, "still in the air")
		w.h:advance(1, 1 / 30)
		t.eq(w.prompt.Enabled, true, "landed")
		w.h:advance(2, 1 / 30)
		t.ok((parts(moth)[1].Position - built[1].Position).Magnitude < 1.5, "sits on its pad")
		t.eq(w.camera.MothDust:FindFirstChildWhichIsA("ParticleEmitter").Enabled, false)

		w.night(false)
		t.eq(w.prompt.Enabled, false, "closed at once")
		t.ok(hidden(moth, 0))
		w.h:advance(3.8, 1 / 30)
		t.ok(moved(moth, built) > 40)
		t.eq(lit(w.market), 0)
		w.h:advance(2, 1 / 30)
		t.ok(hidden(moth, 1))
		t.near(moved(moth, built), 0, 1e-3, "back where it was built, for the next time")
		w.h:assertClean()
	end,
	["called back halfway it turns round without a jump and leaves nothing behind"] = function(t)
		local w = boot()
		local moth = w.market.Moth
		local built = snapshot(moth)
		w.look("Moth", 380) -- the whole way in view
		local function held()
			return #w.market:GetDescendants() + #w.camera:GetDescendants()
		end
		local count = held()
		local body = parts(moth)[1]
		local open = false
		for i = 1, 9 do
			open = not open
			w.night(open)
			local last = body.Position
			for _ = 1, 20 + i * 11 do
				local unseen = hidden(moth, 1)
				w.h:advance(1 / 60, 1 / 60)
				unseen = unseen or hidden(moth, 1)
				local step = (body.Position - last).Magnitude
				t.ok(step < 7 or unseen, `toggle {i}: {step} studs in a frame`)
				last = body.Position
			end
		end
		w.night(false)
		w.h:advance(8, 1 / 30)
		t.ok(hidden(moth, 1))
		t.near(moved(moth, built), 0, 1e-3)
		t.eq(lit(w.market), 0)
		t.eq(w.prompt.Enabled, false)
		t.eq(held(), count)
		w.h:assertClean()
	end,
	["nobody has to watch: the flight ends on time behind your back"] = function(t)
		local w = boot()
		w.camera.CFrame = C.new(0, 40, 900)
		w.night(true)
		w.h:advance(7, 1 / 30)
		t.eq(w.prompt.Enabled, true)
		t.eq(lit(w.market), 2)
		t.ok(hidden(w.market.Moth, 0))
	end,
	["who joins an open market finds the moth sitting there"] = function(t)
		local w = boot(function(_, World)
			World.set({ "nightMarket", "open" }, true)
		end)
		t.eq(w.prompt.Enabled, true)
		t.ok(hidden(w.market.Moth, 0))
		t.eq(lit(w.market), 2)
	end,
	["reduced motion: no flight, no fidgeting"] = function(t)
		local w = boot()
		w.h:service("GuiService").ReducedMotionEnabled = true
		w.look("Moth")
		local before = snapshot(w.market)
		w.night(true)
		t.eq(w.prompt.Enabled, true)
		t.ok(hidden(w.market.Moth, 0))
		w.h:advance(3, 1 / 30)
		t.near(moved(w.market, before), 0, 1e-3)
		w.night(false)
		t.ok(hidden(w.market.Moth, 1))
	end,
	["a map saved before the keepers could move still opens"] = function(t)
		local w = boot(function(market, _, h)
			for _, name in { "Snail", "Beetle", "Queen", "Moth" } do
				market[name]:Destroy()
			end
			for _, child in market:GetChildren() do
				if child.Name == "NightLantern" then
					child.Name = "Lantern"
				end
			end
			local old = h:instance("Model", market, "Moth")
			h:instance("Part", old)
		end)
		w.look("Moth")
		w.night(true)
		t.eq(w.prompt.Enabled, true)
		t.ok(hidden(w.market.Moth, 0))
		w.night(false)
		t.ok(hidden(w.market.Moth, 1))
		w.h:assertClean()
	end,
	["the sign counts down, and says when the market is back"] = function(t)
		local w = boot()
		w.look("Moth", 80)
		w.night(true)
		w.h:advance(1, 1 / 30)
		local text, gui = w.sign()
		t.ok(text:match("^Leaves in 19:5[789]$"), text)
		t.eq(gui.Enabled, true)
		local label = gui.Plate:FindFirstChild("Time", true)
		local usual = label.TextColor3
		w.World.set({ "nightMarket", "changesAt" }, w.h.epoch + w.h.time + 40)
		w.h:advance(1, 1 / 30)
		t.ok(w.sign():match("^Leaves in 3%ds$"), w.sign())
		t.ok(label.TextColor3 ~= usual, "the last minute stands out")
		w.night(false)
		w.h:advance(1, 1 / 30)
		t.ok(w.sign():match("^Back in 39:5%d$"), w.sign())
		w.camera.CFrame = C.new(0, 40, 900)
		w.h:advance(1, 1 / 30)
		text = w.sign()
		t.eq(gui.Enabled, false)
		w.h:advance(3, 1 / 30)
		t.eq(w.sign(), text, "not rewritten when nobody can read it")
	end,
	["the way in and out is smooth and clear of the pad's sign"] = function(t)
		local w = boot()
		local env = w.h:env("client", w.player)
		local base = CLIENT .. "World/Keepers"
		local Keepers, Rig, Poses =
			w.h:find(base, env), w.h:find(base .. "/Rig", env), w.h:find(base .. "/Poses", env)
		local moth = w.market.Moth
		local rig = Rig.new(moth)
		local solid = {}
		for _, child in w.market:GetChildren() do
			local near = child:IsA("BasePart") and (child.Position - rig.base.Position).Magnitude < 60
			if near and child.Transparency < 1 then
				table.insert(solid, child)
			end
		end
		t.ok(#solid > 10)
		for _, phase in { "in", "out" } do
			local last
			for i = 0, Keepers[phase == "in" and "IN" or "OUT"] * 30 do
				local root, flight, s = Keepers.flight(phase, i / 30)
				local top = root * V.new(0, 12, 0)
				t.ok(not last or (top - last).Magnitude < 8, `{phase} {i}: jumps`)
				last = top
				if s > 0.02 then
					Rig.place(rig, root * Poses.Moth(rig, i / 30, { yaw = 0 }, flight))
					for _, part in rig.parts do
						for _, corner in
							{ V.new(1, 1, 0), V.new(-1, 1, 0), V.new(1, -1, 0), V.new(-1, -1, 0) }
						do
							local at = part.CFrame * (corner * part.Size / 2)
							for _, other in solid do
								local p, half = other.CFrame:PointToObjectSpace(at), other.Size / 2
								local inside = math.abs(p.X) < half.X
									and math.abs(p.Y) < half.Y
									and math.abs(p.Z) < half.Z
								t.ok(
									not inside,
									`{phase} {i}: a wing through {other.Name} at {other.Position}`
								)
							end
						end
					end
				end
			end
		end
	end,
	["hands reach what they aim for, at any angle"] = function(t)
		local w = boot()
		local base = CLIENT .. "World/Keepers"
		local env = w.h:env("client", w.player)
		local Rig, Poses = w.h:find(base .. "/Rig", env), w.h:find(base .. "/Poses", env)
		local rig = Rig.new(w.market.Beetle)
		local target = V.new(1.2, 9, -4.5)
		Rig.reach(rig, "R", target, V.new(1, -1, 0))
		Rig.place(rig, C.identity)
		local hand = rig.hinges[rig.index.HandR]
		t.near((rig.base:PointToObjectSpace(hand.Position) - target).Magnitude, 0, 0.01)
		-- no pose ever breaks down
		for _, name in { "Snail", "Beetle", "Queen", "Moth", "Mantis" } do
			rig = Rig.new(w.keeper(name))
			for i = 0, 400 do
				local hello = if i % 3 == 0 then i % 100 / 100 else nil
				Rig.place(rig, Poses[name](rig, i * 0.37, { yaw = math.sin(i), hello = hello }))
				for _, at in rig.frames do
					t.ok(
						(at.Position - rig.base.Position).Magnitude < (if name == "Mantis" then 45 else 30),
						`{name} at {i}`
					)
				end
			end
		end
	end,
}
