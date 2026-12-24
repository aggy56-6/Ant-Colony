-- What everybody sees of Last Ant Standing in the yard: the mound and its host, the news, the countdown, the way there.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local C, V = roblox.CFrame, roblox.Vector3
local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"

local function boot(options)
	options = options or {}
	local h = Harness.new({ world = true, motion = true, viewport = options.viewport })
	h:service("GuiService")._props.ReducedMotionEnabled = options.still == true
	h:runScripts("server")
	h:advance(0.1)
	local Service = h:serverModule("Services/TrialService")
	Service.set(options.open == true) -- it goes by the clock on the wall
	local p = h:join("Watcher", 42)
	h:advance(0.5)
	local colony = h:serverModule("Services/ColonyService").get(p)
	if not options.fresh then
		h:settle(p)
		colony:set({ "settings", "tutorial" }, 100)
	end
	if options.queen ~= false then
		colony:set({ "queens", "owned" }, { ember = 1 })
	end
	h:runScripts("client", p)
	h:advance(1)
	local env = h:env("client", p)
	local mound = h:service("Workspace").World.Mound
	local w = { h = h, player = p, colony = colony, mound = mound, Service = Service }
	w.camera = h:service("Workspace").CurrentCamera
	w.Bridge = h:find(CLIENT .. "Bridge", env)
	w.prompt = mound.Stall_trial.ProximityPrompt
	w.ground = mound:GetPivot()
	-- Puts the camera in front of the mound, `far` studs away.
	function w.look(far)
		w.camera.CFrame = C.lookAt(w.ground * V.new(0, 20, -far), w.ground * V.new(0, 8, 0))
	end
	function w.set(open)
		Service.set(open)
		h:advance(0.2, 1 / 30)
	end
	function w.sign()
		local plate = p.PlayerGui.TrialSign.Plate
		return plate.Title.Text, plate:FindFirstChild("Time", true).Text
	end
	function w.host()
		for _, model in mound:GetDescendants() do
			if model:IsA("Model") and model.Name == "host" then
				return model
			end
		end
	end
	-- How high the middle of him is over the ground of the mound
	function w.height()
		return (w.ground:Inverse() * w.host():GetChildren()[1].Position).Y
	end
	function w.notice()
		local gui = p.PlayerGui:FindFirstChild("Notice")
		return gui and gui:FindFirstChild("TrialNotice", true)
	end
	function w.press(name)
		h:fire(w.notice():FindFirstChild(name, true), "Activated")
	end
	function w.away()
		return (p.Character:GetPivot().Position - w.ground.Position).Magnitude
	end
	w.look(50)
	h:advance(0.3, 1 / 30)
	return w
end

return {
	["the host pops out when it opens, waits on his stage and goes back to bed"] = function(t)
		local w = boot()
		t.eq(w.prompt.Enabled, false)
		t.eq(w.host(), nil, "asleep")
		t.eq(w.sign(), "Zzz... zzz...")
		t.ok(select(2, w.sign()):find("^Wakes in "))
		local Mound = w.h:shared("Models/World/Mound")
		local shut = w.mound.Plug:GetChildren()[1].Position
		w.set(true)
		t.eq(w.prompt.Enabled, false, "not before he is out")
		w.h:advance(7, 1 / 30)
		t.eq(w.prompt.Enabled, true)
		t.eq(w.sign(), "Challenge open!")
		t.ok(select(2, w.sign()):find("^Closes in 7:"))
		t.ok((w.mound.Plug:GetChildren()[1].Position - shut).Magnitude > 8, "the plug lies aside")
		local stage = (w.ground * Mound.STAGE).Position
		local at = w.host():GetChildren()[1].Position
		t.ok((at - stage).Magnitude < 10, "on his stage")
		w.set(false)
		t.eq(w.prompt.Enabled, false, "closed at once")
		w.h:advance(5, 1 / 30)
		t.eq(w.host(), nil, "below again")
		t.ok((w.mound.Plug:GetChildren()[1].Position - shut).Magnitude < 1, "and the plug is in")
		w.h:assertClean()
	end,
	["who joins later, or wants less motion, finds him standing there"] = function(t)
		for _, options in { { open = true }, { still = true } } do
			local w = boot(options)
			if options.still then
				w.set(true)
			end
			t.eq(w.prompt.Enabled, true)
			t.ok(w.height() > 0)
			w.h:assertClean()
		end
	end,
	["he rests when nobody looks"] = function(t)
		local w = boot({ open = true })
		local function moves()
			local before = {}
			for i, part in w.host():GetChildren() do
				before[i] = part.Position
			end
			w.h:advance(0.6, 1 / 30)
			local most = 0
			for i, part in w.host():GetChildren() do
				most = math.max(most, (part.Position - before[i]).Magnitude)
			end
			return most
		end
		t.ok(moves() > 0.05)
		w.camera.CFrame *= C.Angles(0, math.pi, 0)
		w.h:advance(0.1, 1 / 30)
		t.eq(moves(), 0, "behind the camera")
		w.look(900)
		w.h:advance(0.1, 1 / 30)
		t.eq(moves(), 0, "far away")
		w.h:assertClean()
	end,
	["the news comes once each time it opens, and brings you there"] = function(t)
		local w = boot()
		t.eq(w.notice(), nil)
		w.set(true)
		w.h:advance(1, 1 / 30)
		local card = w.notice()
		t.ok(card, "told")
		t.eq(card:FindFirstChild("Hint", true).Text, "Bring your queen and swarm!")
		t.ok(card:FindFirstChild("Time", true).Text:find("^Closes in 7:"))
		t.ok(w.away() > 60)
		w.press("Go")
		w.h:advance(1, 1 / 30)
		t.ok(w.away() < 40, `at the mound, {w.away()} studs`)
		t.eq(w.notice(), nil, "gone")
		w.player.Character:PivotTo(C.new(0, 5, 0))
		w.h:advance(3, 1 / 5)
		t.eq(w.notice(), nil, "not twice")
		w.set(false)
		w.set(true)
		w.h:advance(1, 1 / 30)
		t.ok(w.notice(), "but the next time")
		w.press("Close")
		w.h:advance(1, 1 / 30)
		t.eq(w.notice(), nil)
		t.ok(w.away() > 60, "closing does not travel")
		w.h:assertClean()
	end,
	["the news waits for a first queen, and goes by itself"] = function(t)
		local w = boot({ open = true, queen = false })
		w.h:advance(1, 1 / 30)
		t.eq(w.notice(), nil, "nobody gets in without a queen")
		w.colony:set({ "queens", "owned" }, { ember = 1 })
		w.h:advance(1, 1 / 30)
		t.ok(w.notice(), "now she can go")
		w.h:advance(26, 1 / 5)
		t.eq(w.notice(), nil)
		w.h:assertClean()
	end,
	["whoever has had this opening's run is left in peace"] = function(t)
		local w = boot()
		w.set(true)
		w.h:advance(1, 1 / 30)
		t.ok(w.notice() and w.player.PlayerGui.Hud:FindFirstChild("Trial", true))
		w.colony:set({ "trial", "opening" }, w.h:serverModule("World").root.trial.opening)
		w.h:advance(1, 1 / 30)
		t.eq(w.notice(), nil)
		t.eq(w.player.PlayerGui.Hud:FindFirstChild("Trial", true), nil)
		w.h:assertClean()
	end,
	["the news waits for a window, a film and a run, and never comes in the tutorial"] = function(t)
		local w = boot()
		for _, hold in
			{
				{
					function()
						w.Bridge.open:Fire("shop")
					end,
					function()
						w.Bridge.open:Fire(nil)
					end,
				},
				{
					function()
						w.Bridge.cinema:Fire(true)
					end,
					function()
						w.Bridge.cinema:Fire(false)
					end,
				},
				{
					function()
						w.Bridge.play:Fire(true)
					end,
					function()
						w.Bridge.play:Fire(false)
					end,
				},
			}
		do
			w.set(false)
			hold[1]()
			w.set(true)
			w.h:advance(2, 1 / 10)
			t.eq(w.notice(), nil, "waits")
			hold[2]()
			w.h:advance(2, 1 / 10)
			t.ok(w.notice(), "then comes")
		end
		-- a run that starts takes it away
		w.Bridge.play:Fire(true)
		w.h:advance(1, 1 / 10)
		t.eq(w.notice(), nil)
		w.h:assertClean()
		local new = boot({ fresh = true, open = true })
		new.h:advance(4, 1 / 10)
		t.eq(new.notice(), nil, "a beginner has other things to learn")
	end,
	["the countdown beside the Night Market's shows while it is open and brings you there"] = function(t)
		local w = boot()
		local function chip()
			return w.player.PlayerGui.Hud:FindFirstChild("Trial", true)
		end
		t.eq(chip(), nil)
		w.set(true)
		w.h:advance(0.5)
		t.ok(chip())
		t.ok(chip():FindFirstChildWhichIsA("TextLabel", true).Text:find("^[78]:"))
		w.h:fire(chip(), "Activated")
		w.h:advance(1)
		t.ok(w.away() < 40)
		w.set(false)
		w.h:advance(0.5)
		t.eq(chip(), nil)
		w.h:assertClean()
	end,
}
