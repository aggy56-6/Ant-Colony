-- A whole visit to Last Ant Standing on the player's side: in, fight, choose, fall, result, again, out, with the real
-- server at the other end.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local Contender = require("../support/contender")
local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"

local function setup(options)
	local h = Harness.new({ bots = false, seed = 4, viewport = options and options.viewport })
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Ann", 101)
	h:advance(1)
	local colony = h:serverModule("Services/ColonyService").get(p)
	h:settle(p)
	colony:set({ "settings", "tutorial" }, 100)
	colony:set({ "queens", "owned" }, { nettle = 1, tempest = 1 })
	p.Character:PivotTo(p.Character:GetPivot().Rotation + h:shared("Config/Territories").MOUND.Position)
	h:runScripts("client", p)
	h:advance(2)
	local env = h:env("client", p)
	local w = { h = h, p = p, colony = colony, env = env }
	w.Service = h:serverModule("Services/TrialService")
	w.Controller = h:find(CLIENT .. "Controllers/TrialController", env)
	w.Bridge = h:find(CLIENT .. "Bridge", env)
	w.Trial, w.Config = h:shared("Logic/Trial"), h:shared("Config/Trial")
	w.gui = function()
		return p.PlayerGui:FindFirstChild("Trial")
	end
	w.door = function()
		return p.PlayerGui:FindFirstChild("TrialDoor")
	end
	w.enter = function()
		env.spawn(w.Controller.enter)
		h:advance(0.5, 1 / 30)
		w.press("Glint", w.door())
		h:advance(1, 1 / 30)
	end
	w.press = function(name, gui)
		for _, d in (gui or w.gui()):GetDescendants() do
			if d:IsA("TextButton") and d.Name == name then
				h:fire(d, "Activated")
				return
			end
			if d:IsA("TextLabel") and d.Text == name then
				h:fire(d:FindFirstAncestorWhichIsA("TextButton"), "Activated")
				return
			end
		end
		error("no button " .. name)
	end
	-- A contender at the controls: it sees the server's fight, which is half a second old, and that shows.
	w.steer = function(skill)
		local think = Contender.new(w.Trial, w.Config, Contender.skill(skill), 9)
		w.Controller.push = function()
			local s = w.Service.peek(colony)
			if not s or s.phase == "choose" or s.phase == "over" then
				return 0, 0
			end
			return w.Trial.direction(think(s) % w.Trial.DASH)
		end
	end
	return w
end

return {
	["The door: closed, without a queen, choosing one, and used up"] = function(t)
		local w = setup()
		local function headline()
			w.h:advance(1, 1 / 30)
			return w.door():FindFirstChild("Headline", true).Text
		end
		w.Service.set(false)
		w.h:advance(1)
		w.env.spawn(w.Controller.enter)
		t.eq(headline(), "The mound is closed")
		w.colony:set({ "queens", "owned" }, {})
		w.Service.set(true)
		t.eq(headline(), "You need a queen to enter")
		local opened
		w.Bridge.open:Connect(function(name)
			opened = name
		end)
		w.press("Queens", w.door())
		w.h:advance(0.5)
		t.eq(opened, "queens")
		t.eq(w.door(), nil)
		w.colony:set({ "queens", "owned" }, { nettle = 1, tempest = 1 })
		w.colony:set({ "queens", "equipped" }, { "nettle" })
		w.h:advance(1)
		w.env.spawn(w.Controller.enter)
		w.h:advance(0.5)
		t.eq(w.door():FindFirstChild("Ability", true).Text, "Sting Burst") -- the crowned one before a rarer one
		w.press("tempest", w.door())
		w.h:advance(0.2)
		t.eq(w.door():FindFirstChild("Ability", true).Text, "Thunderhead")
		w.press("Glint", w.door())
		w.h:advance(2, 1 / 30)
		t.eq(w.Service.peek(w.colony).entry.queen, "tempest")
		w.h:assertClean()
	end,

	["In, a fight with choices, the end, and out"] = function(t)
		local w = setup()
		w.Service.set(true)
		w.h:advance(1)
		local camera = w.h:service("Workspace").CurrentCamera
		local seen = camera.CFrame
		w.steer("average")
		w.enter()
		t.ok(w.gui(), "inside")
		t.eq(w.p.PlayerGui.Hud.Enabled, false)
		t.eq(w.p.Character.HumanoidRootPart.Anchored, true)
		local chosen = 0
		for _ = 1, 4000 do
			w.h:advance(0.1, 1 / 30)
			if w.gui():FindFirstChild("Card2", true) then
				w.h:advance(0.5, 1 / 30)
				w.press("Card2")
				chosen += 1
			elseif w.gui():FindFirstChild("Records", true) then
				break
			end
		end
		t.ok(chosen >= 1, "no wave was cleared")
		local mine = w.colony.data.trial
		t.ok(mine.score > 0)
		t.eq(mine.lastAmber, w.Config.amber(mine.lastWave, 1))
		t.eq(w.h.unimplemented["RemoteFunction:InvokeServer"], nil)
		w.press("Leave")
		w.h:advance(2, 1 / 30)
		t.eq(w.gui(), nil)
		t.eq(w.p.PlayerGui.Hud.Enabled, true)
		t.eq(w.h:service("Workspace"):FindFirstChild("Trial"), nil)
		t.eq(w.p.Character.HumanoidRootPart.Anchored, false)
		t.near((camera.CFrame.Position - seen.Position).Magnitude, 0, 0.1)
		t.eq(w.Controller.playing(), false)
		w.env.spawn(w.Controller.enter)
		w.h:advance(1)
		t.ok(string.find(w.door():FindFirstChild("Headline", true).Text, "You reached wave", 1, true))
		w.h:assertClean()
	end,

	["Pause, and leaving in the middle; leaving at once costs nothing"] = function(t)
		local w = setup()
		w.Service.set(true)
		w.enter()
		w.press("Pause")
		w.h:advance(0.5, 1 / 30)
		w.press("Leave")
		w.h:advance(2, 1 / 30)
		t.eq(w.gui(), nil)
		t.eq(w.colony.data.trial.opening, 0)
		w.enter()
		w.h:advance(4, 1 / 30)
		w.press("Pause")
		w.h:advance(0.5, 1 / 30)
		local tick = w.Service.peek(w.colony).tick
		w.h:advance(5, 1 / 30)
		t.near(w.Service.peek(w.colony).tick, tick, 16)
		w.press("Leave")
		w.h:advance(2, 1 / 30)
		t.eq(w.Service.peek(w.colony), nil)
		t.ok(w.gui():FindFirstChild("Records", true))
		w.press("Leave")
		w.h:advance(2, 1 / 30)
		t.eq(w.gui(), nil)
		w.h:assertClean()
	end,

	["A device that calculates differently is corrected and plays on"] = function(t)
		local w = setup()
		w.Service.set(true)
		w.steer("good")
		w.enter()
		w.h:advance(4, 1 / 30)
		local s = w.Service.peek(w.colony)
		s.foes[1].hp += 5 -- as if another processor had rounded otherwise
		s.hero.hp -= 1
		w.h:advance(4, 1 / 30)
		local answers = 0
		local Net = w.h:shared("Net", w.env)
		local request = Net.request
		Net.request = function(name, ...)
			local ok, answer = request(name, ...)
			if name == "TrialMoves" and ok then
				answers += 1
				assert(not answer.state, "still different")
			end
			return ok, answer
		end
		w.h:advance(3, 1 / 30)
		t.ok(answers >= 4)
		w.h:assertClean()
	end,

	["A reset in the middle ends in the result, and the yard comes back"] = function(t)
		local w = setup({ viewport = roblox.Vector2.new(812, 375) })
		w.Service.set(true)
		w.steer("good")
		w.enter()
		w.h:advance(6, 1 / 30)
		w.p.Character.Humanoid:TakeDamage(1000)
		w.h:advance(6, 1 / 30)
		t.ok(w.gui():FindFirstChild("Records", true))
		w.press("Leave")
		w.h:advance(2, 1 / 30)
		t.eq(w.gui(), nil)
		t.eq(w.p.PlayerGui.Hud.Enabled, true)
		w.h:assertClean()
	end,

	["The yard's keys and notices keep quiet during a run"] = function(t)
		local w = setup()
		w.Service.set(true)
		w.enter()
		local opened = {}
		w.Bridge.open:Connect(function(name)
			table.insert(opened, name)
		end)
		w.h:input(w.env.genv.Enum.KeyCode.B, "Begin")
		w.h:input(w.env.genv.Enum.KeyCode.M, "Begin")
		t.eq(#opened, 0)
		w.Bridge.toast:Fire("bad", "Your Twig Camp is under attack!")
		w.h:advance(0.1, 1 / 30)
		t.eq(w.gui():FindFirstChild("News", true).Text, "Your Twig Camp is under attack!")
		w.h:input(w.env.genv.Enum.KeyCode.Space, "Begin")
		w.h:advance(1, 1 / 30)
		t.ok(w.Service.peek(w.colony).hero.dashAt > 0, "Space dashes")
		w.h:input(w.env.genv.Enum.KeyCode.E, "Begin")
		w.h:advance(1, 1 / 30)
		t.ok(w.Service.peek(w.colony).hero.castAt > 0, "E casts")
		w.h:assertClean()
	end,
}
