-- Watching an army from above: the view goes where the soldiers go, spells are cast from there, and whatever ends it gives
-- the camera, the controls and the interface back.
local roblox = require("@lune/roblox")
local Harness = require("../harness")

local Vector3, Enum = roblox.Vector3, roblox.Enum

local function boot(options)
	options = options or {}
	local h = Harness.new({ bots = false })
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Wanda", 7)
	h:advance(0.5)
	h:settle(p)
	local colony = h:serverModule("Services/ColonyService").get(p)
	colony.data.stats.capture = 1
	for i, id in options.barracks or { "soldier_den" } do
		colony:set({ "buildings", tostring(700 + i) }, {
			id = id,
			x = 16 + i * 8,
			z = 2,
			rot = 0,
			built = true,
			stored = 0,
			lastTick = 0,
			worker = false,
		})
		if i > 1 then
			colony:setSource("test", { { stat = "army.slots", op = "add", value = 1 } })
			colony:set({ "assign", tostring(700 + i) }, tostring(i))
		end
	end
	h:serverModule("Bus").buildingsChanged:Fire(colony)
	h:advance(40)
	h:runScripts("client", p)
	h:advance(9)
	local env = h:env("client", p)
	local w =
		{ h = h, player = p, colony = colony, toasts = {}, camera = h:service("Workspace").CurrentCamera }
	function w.client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	w.Bridge, w.Camera = w.client("Bridge"), w.client("Controllers/CameraController")
	w.Guide, w.Units = w.client("UI/Guide"), w.client("Controllers/UnitRenderer")
	w.mode = w.client("Controllers/PlacementController").mode
	w.kind = w.camera.CameraType
	w.place = "pebble_" .. colony.slot
	w.Bridge.toast:Connect(function(_, text)
		table.insert(w.toasts, text)
	end)
	function w.middle(army)
		local sum, n = Vector3.zero, 0
		for _, u in w.Units.own(army or "1") do
			sum += Vector3.new(u.position.X, 0, u.position.Z)
			n += 1
		end
		return sum / n, n
	end
	function w.send(key, place)
		h:advance(1)
		assert(h:request(p, "SendArmy", key, place))
	end
	-- the words over the buttons
	function w.says()
		local bar = p.PlayerGui:FindFirstChild("ContextBar")
		for _, d in if bar then bar:GetDescendants() else {} do
			if
				d:IsA("TextLabel")
				and not d:FindFirstAncestorWhichIsA("TextButton")
				and d.Text ~= ""
				and not d.Text:find("^%d+/%d+$")
			then
				return d.Text
			end
		end
		return nil
	end
	function w.count() -- of the army that is watched
		for _, d in p.PlayerGui.ContextBar:GetDescendants() do
			if d:IsA("TextLabel") and d.Text:find("^%d+/%d+$") then
				return d.Text
			end
		end
		return nil
	end
	return w
end
local function given(t, w, what)
	w.h:advance(1.5)
	t.eq(w.mode(), nil, what)
	t.eq(w.Camera.isOverhead(), false, what)
	t.eq(w.player.PlayerGui.Hud.Enabled, true, what)
	t.eq(w.player.PlayerGui:FindFirstChild("ContextBar"), nil, what)
	t.eq(w.camera.CameraType, w.kind, what)
	t.eq(w.player.Character.HumanoidRootPart.Anchored, false, what)
end
local function crown(w, ids)
	local owned = {}
	for _, id in ids do
		owned[id] = 1
	end
	w.colony:set({ "queens", "owned" }, owned)
	w.colony:set({ "queens", "equipped" }, ids)
	w.colony:set({ "spells", "readyAt" }, 0)
	w.h:advance(0.5)
end

return {
	["follows the soldiers to the fight, lets the player look elsewhere, and home again"] = function(t)
		local w = boot()
		w.send("1", w.place)
		w.Bridge.watch:Fire(nil)
		w.h:advance(2)
		t.eq(w.mode(), "watch")
		t.eq(w.player.PlayerGui.Hud.Enabled, false)
		t.ok(w.camera.CFrame.LookVector.Y < -0.95, "from above")
		t.ok(w.says():find("Marching to", 1, true), w.says())
		t.eq(w.count(), "2/2", "how many they are")
		local from = w.middle()
		for _ = 1, 4 do
			w.h:advance(1.5)
			t.ok((w.Camera.focus() - w.middle()).Magnitude < 25, "it stays with them")
		end
		t.ok((w.middle() - from).Magnitude > 20, "they walked")
		-- a drag shows another place for a while
		local V = Vector3.new
		local mouse = w.h:input(Enum.UserInputType.MouseButton1, "Begin", V(500, 300, 0))
		w.h:input(Enum.UserInputType.MouseMovement, "Change", V(500, 520, 0))
		w.h:input(Enum.UserInputType.MouseButton1, "End", V(500, 520, 0), mouse)
		w.h:advance(1)
		t.ok(
			(w.Camera.focus() - w.middle()).Magnitude > 25,
			tostring((w.Camera.focus() - w.middle()).Magnitude)
		)
		w.h:advance(4)
		t.ok((w.Camera.focus() - w.middle()).Magnitude < 25, "back with them")
		-- the fight, and the way back
		local fought = false
		for _ = 1, 60 do
			w.h:advance(0.5)
			fought = fought or (w.says() or ""):find("Fighting! %d+ bugs? left") ~= nil
			if fought then
				break
			end
		end
		t.ok(fought, w.says())
		w.h:fire(t.ok(w.Guide.find("watch:retreat")), "Activated")
		w.h:advance(1)
		t.eq(w.colony.data.armies["1"].target, nil)
		local last
		for _ = 1, 120 do
			w.h:advance(0.5)
			if w.mode() == nil then
				break
			end
			last = w.says()
		end
		t.ok(last == "Your army is home again" or last == "Your soldiers fell!", last)
		given(t, w, "home")
		w.h:assertClean()
	end,

	["says who is winning, and where the soldiers fell"] = function(t)
		local w = boot({ barracks = { "soldier_den", "soldier_den" } })
		w.send("1", "picnic")
		w.h:advance(1)
		w.Bridge.watch:Fire("1")
		w.h:advance(0.5)
		t.ok(w.says():find("Marching to The Picnic", 1, true), w.says())
		-- two dens against the garrison of the Picnic
		local heard = {}
		for _ = 1, 400 do
			w.h:advance(0.5)
			local text = w.mode() == "watch" and w.says()
			if text then
				heard[text:match("You are %a+!") or text] = true
			elseif w.mode() ~= "watch" then
				break
			end
		end
		t.ok(heard["You are losing!"], "told in the fight")
		t.eq(heard["You are winning!"], nil)
		t.ok(heard["Army 1: Your soldiers fell at The Picnic!"], "and where it ended")
		w.h:assertClean()
	end,
	["every way out gives everything back"] = function(t)
		local w = boot()
		local function start(after)
			w.Bridge.watch:Fire(nil)
			w.h:advance(1)
			t.eq(w.mode(), "watch", `{after}: {w.toasts[#w.toasts]}`)
			t.ok(w.Camera.isOverhead())
			t.eq(w.player.Character.HumanoidRootPart.Anchored, true, "stays where it is")
		end
		local ways = {
			stop = function()
				w.h:fire(t.ok(w.Guide.find("watch:stop")), "Activated")
			end,
			window = function()
				w.Bridge.open:Fire("shop")
			end,
			film = function()
				w.Bridge.cinema:Fire(true)
				w.h:advance(0.5)
				w.Bridge.cinema:Fire(false)
			end,
			game = function()
				w.Bridge.play:Fire(true)
				w.h:advance(0.5)
				w.Bridge.play:Fire(false)
			end,
			["the question of the war"] = function()
				local Calm = w.client("Calm")
				Calm.beaten = true
				w.h:advance(0.3)
				t.eq(w.mode(), nil)
				Calm.beaten = false
			end,
			["a new body"] = function()
				w.player:LoadCharacter()
			end,
			["a teleport"] = function()
				w.Bridge.arrived:Fire(nil)
			end,
		}
		for name, run in ways do
			start(name)
			run()
			given(t, w, name)
			w.Bridge.open:Fire(nil)
			w.h:advance(0.5)
		end
		-- all of them fall
		start()
		local Units = w.h:serverModule("Services/UnitService")
		w.colony:set({ "buildings", "701" }, nil)
		w.h:serverModule("Bus").buildingsChanged:Fire(w.colony)
		w.h:advance(0.2)
		for _, u in table.clone(Units.sim.units) do
			if u.owner == w.colony.id then
				Units.sim:remove(u)
			end
		end
		w.h:advance(1)
		t.eq(w.says(), "Your soldiers fell!")
		w.h:advance(3)
		given(t, w, "fallen")
		w.toasts = {}
		w.Bridge.watch:Fire(nil)
		w.h:advance(0.5)
		t.eq(w.mode(), nil)
		t.ok(w.toasts[1]:find("soldiers", 1, true), w.toasts[1])
		w.h:assertClean()
	end,

	["a spell is aimed where the army is, and the view goes back to it"] = function(t)
		local w = boot()
		w.send("1", w.place)
		w.Bridge.watch:Fire("1")
		w.h:advance(3)
		local function press()
			w.h:fire(t.ok(w.Guide.find("watch:spell")), "Activated")
			w.h:advance(0.5)
		end
		w.toasts = {}
		crown(w, {})
		press()
		t.eq(w.toasts[1], "Crown a queen first. Queens cast spells!")
		t.eq(w.mode(), "watch")
		-- one queen: at once; cancelled
		crown(w, { "ember" })
		press()
		t.eq(w.mode(), "spell")
		t.ok((w.Camera.focus() - w.middle()).Magnitude < 40, "where they are")
		w.h:advance(1)
		local cancel
		for _, d in w.player.PlayerGui.ContextBar:GetDescendants() do
			if d:IsA("TextLabel") and d.Text:find("^Cancel") then
				cancel = d:FindFirstAncestorWhichIsA("TextButton")
			end
		end
		w.h:fire(t.ok(cancel, "Cancel"), "Activated")
		w.h:advance(1)
		t.eq(w.mode(), "watch")
		t.ok(w.Camera.isOverhead())
		-- two: the window lies over the view
		crown(w, { "ember", "marigold" })
		press()
		t.eq(w.mode(), "watch", "still there under the window")
		w.h:fire(t.ok(w.Guide.find("castspell")), "Activated")
		w.h:advance(1)
		t.eq(w.mode(), "spell")
		w.h:fire(t.ok(w.Guide.find("spell:cast")), "Activated")
		w.h:advance(0.5)
		t.eq(w.colony.data.spells.cast, 1)
		w.h:advance(6)
		t.eq(w.mode(), "watch")
		t.ok(w.Camera.isOverhead())
		w.toasts = {}
		press()
		t.ok(w.toasts[1]:find("ready in", 1, true), w.toasts[1])
		t.eq(w.mode(), "watch")
		w.Bridge.cancel:Fire()
		given(t, w, "at the end")
		w.h:assertClean()
	end,

	["with two armies there is a way to the other one, and each is told from the other"] = function(t)
		local w = boot({ barracks = { "soldier_den", "soldier_den" } })
		w.send("2", w.place)
		w.h:advance(8)
		w.Bridge.watch:Fire(nil)
		w.h:advance(2)
		t.ok(w.says():find("Army 2: ", 1, true), w.says())
		local out = w.Camera.focus()
		w.h:fire(t.ok(w.Guide.find("watch:next")), "Activated")
		w.h:advance(2)
		t.ok(w.says():find("At home, waiting for your orders", 1, true), w.says())
		t.ok((w.Camera.focus() - out).Magnitude > 60)
		w.h:advance(6)
		t.eq(w.mode(), "watch", "an army at home may be watched")
		w.h:assertClean()
	end,
}
