-- What everybody sees of the Ant Games in the yard: the mound and its host, the news, the chip, the way there, the menu.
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
	local Games = h:serverModule("Services/MinigameService")
	local p = h:join("Watcher", 42)
	h:advance(0.5)
	local colony = h:serverModule("Services/ColonyService").get(p)
	if not options.fresh then
		h:settle(p)
		colony:set({ "settings", "tutorial" }, 100)
	end
	if options.met ~= false then
		colony:set({ "stats", "play" }, 4000)
		colony:set({ "research", "done", "forage_1" }, true) -- past the first lesson
	end
	if options.tired then
		for _, game in h:shared("Config/Minigames").games do
			Games.count(colony, game.id)
		end
	end
	h:runScripts("client", p)
	h:advance(1)
	local env = h:env("client", p)
	local mound = h:service("Workspace").World.Mound
	local w = { h = h, player = p, colony = colony, mound = mound, Games = Games }
	w.camera = h:service("Workspace").CurrentCamera
	w.Bridge = h:find(CLIENT .. "Bridge", env)
	w.prompt = mound.Stall_trial.ProximityPrompt
	w.ground = mound:GetPivot()
	-- Puts the camera in front of the mound, `far` studs away.
	function w.look(far)
		w.camera.CFrame = C.lookAt(w.ground * V.new(0, 20, -far), w.ground * V.new(0, 8, 0))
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
	function w.notice()
		local gui = p.PlayerGui:FindFirstChild("Notice")
		return gui and gui:FindFirstChild("GamesNotice", true)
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
	["the host waits on his stage, the way down is open, and the sign counts for each player"] = function(t)
		local w = boot({ tired = true })
		t.eq(w.prompt.Enabled, true)
		t.eq(w.prompt.ActionText, "Play")
		t.eq(w.mound.Sign:FindFirstChildWhichIsA("TextLabel", true).Text, "Ant Games")
		local Mound = w.h:shared("Models/World/Mound")
		local shaft = (w.ground * Mound.SHAFT).Position
		t.ok((w.mound.Plug:GetChildren()[1].Position - shaft).Magnitude > 8, "the plug lies aside")
		local at = w.host():GetChildren()[1].Position
		t.ok((at - (w.ground * Mound.STAGE).Position).Magnitude < 10, "on his stage")
		local title, line = w.sign()
		t.eq(title, "Ant Games")
		t.ok(line:find("^Next game in 24:"), line)
		w.Games.rest(w.colony)
		w.h:advance(1)
		t.eq(select(2, w.sign()), "Come and play!")
		w.h:assertClean()
	end,
	["he rests when nobody looks"] = function(t)
		local w = boot({ tired = true })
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
	["the news comes when every game is ready, brings you there, and does not come again soon"] = function(t)
		local w = boot({ tired = true })
		w.h:advance(2, 1 / 10)
		t.eq(w.notice(), nil)
		w.Games.rest(w.colony)
		w.h:advance(1, 1 / 30)
		t.ok(w.notice(), "told")
		t.ok(w.away() > 60)
		w.press("Go")
		w.h:advance(1, 1 / 30)
		t.ok(w.away() < 40, `at the mound, {w.away()} studs`)
		t.eq(w.notice(), nil, "gone")
		t.ok(w.player.PlayerGui.Windows:FindFirstChild("tunnel_dash", true), "and the menu is open")
		w.Bridge.open:Fire(nil)
		w.player.Character:PivotTo(C.new(0, 5, 0))
		w.h:advance(3, 1 / 5)
		t.eq(w.notice(), nil, "not twice")
		w.h:assertClean()
	end,
	["the news goes by itself, waits for a window, and never comes to a beginner"] = function(t)
		local w = boot({ tired = true })
		w.Bridge.open:Fire("shop")
		w.Games.rest(w.colony)
		w.h:advance(2, 1 / 10)
		t.eq(w.notice(), nil, "waits")
		w.Bridge.open:Fire(nil)
		w.h:advance(2, 1 / 10)
		t.ok(w.notice(), "then comes")
		w.h:advance(26, 1 / 5)
		t.eq(w.notice(), nil)
		w.h:assertClean()
		local new = boot({ fresh = true, met = false })
		new.h:advance(4, 1 / 10)
		t.eq(new.notice(), nil, "a beginner has other things to learn")
	end,
	["the chip says how many are ready and brings you there"] = function(t)
		local w = boot({ tired = true })
		local function chip()
			return w.player.PlayerGui.Hud:FindFirstChild("Games", true)
		end
		t.eq(chip(), nil)
		local resting = w.colony.data.minigames.ready.last_ant
		w.colony:set({ "queens", "owned" }, { nettle = 1 })
		w.colony:set({ "minigames", "ready" }, { last_ant = resting })
		w.h:advance(0.5)
		t.eq(chip():FindFirstChildWhichIsA("TextLabel", true).Text, "1 ready")
		w.h:fire(chip(), "Activated")
		w.h:advance(1)
		t.ok(w.away() < 40)
		w.Games.count(w.colony, "ant_race")
		w.h:advance(0.5)
		t.eq(chip(), nil)
		w.h:assertClean()
	end,
}
