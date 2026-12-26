-- The minigames on the player's device: they start, listen to every way of playing, end, and leave nothing behind.
local roblox = require("@lune/roblox")
local Gamers = require("../support/gamers")
local Harness = require("../harness")
local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"
local IDS = { "ant_race", "leaf_catch", "tunnel_dash" }

local function setup(id, viewport)
	local h = Harness.new({ bots = false, viewport = viewport })
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Ann", 101)
	h:runScripts("client", p)
	h:advance(2)
	local env = h:env("client", p)
	local w = { h = h, env = env, p = p, bytes = {}, paused = false }
	local game = h:find(CLIENT .. "Games/" .. id, env)
	w.count = function()
		return #h:service("Workspace"):GetChildren(), #p.PlayerGui:GetChildren()
	end
	w.world, w.guis = w.count()
	w.start = function()
		env.spawn(function()
			w.playing = game.start({ id = "x", seed = 7 }, {
				input = function(byte)
					table.insert(w.bytes, byte)
				end,
				halted = function()
					return w.paused
				end,
				over = function(score)
					w.score = score
				end,
			})
		end)
		h:advance(3.2, 1 / 30) -- 3, 2, 1
	end
	return w
end

local spec = {}
for _, id in IDS do
	spec[id .. ": from the countdown to the end, and nothing stays"] = function(t)
		local w = setup(id)
		w.start()
		t.ok(w.h:service("Workspace"):FindFirstChild("MiniGame"))
		t.ok(#w.bytes > 5 and #w.bytes < 45, "the countdown is no part of the game")
		w.paused = true
		w.h:advance(0.2, 1 / 30)
		local before = #w.bytes
		w.h:advance(2, 1 / 30)
		t.eq(#w.bytes, before)
		w.paused = false
		w.h:advance(100, 1 / 15)
		local Logic = w.h:shared("Logic/Games/" .. id)
		local s = Logic.new(7)
		for _, byte in w.bytes do
			t.ok(Logic.step(s, byte))
		end
		t.ok(Logic.done(s))
		t.eq(w.score, Logic.score(s))
		w.playing.stop()
		w.h:advance(0.5)
		local world, guis = w.count()
		t.eq(world, w.world)
		t.eq(guis, w.guis)
		w.h:assertClean()
	end
	spec[id .. ": stopping in the middle, and starting again"] = function(t)
		local w = setup(id)
		for _ = 1, 2 do
			w.start()
			w.h:advance(3, 1 / 30)
			w.playing.stop()
			w.h:advance(0.5)
			local world, guis = w.count()
			t.eq(world, w.world)
			t.eq(guis, w.guis)
		end
		local before = #w.bytes
		w.h:advance(2, 1 / 30)
		t.eq(#w.bytes, before)
		w.h:assertClean()
	end
end

-- Tunnel Dash played by a script: on every shape of screen, whatever goes is out of the picture first. Only what is at her
-- jaws or under her feet may change: earth she bites off, a rock that breaks, a seed that has reached her.
for name, size in
	{ wide = { 1280, 720 }, phone = { 844, 390 }, tablet = { 1024, 768 }, upright = { 390, 844 } }
do
	spec["tunnel_dash: nothing leaves while it is in the picture, " .. name] = function(t)
		local w = setup("tunnel_dash", roblox.Vector2.new(size[1], size[2]))
		local Logic = w.h:shared("Logic/Games/tunnel_dash", w.env)
		local think = Gamers.new("tunnel_dash", Logic, Gamers.skill("average"), 5)
		local step, truth = Logic.step, nil
		Logic.step = function(s, _, listen)
			truth = s
			return step(s, think(s), listen)
		end
		w.start()
		local folder = w.h:service("Workspace").MiniGame
		local camera = w.h:service("Workspace").CurrentCamera
		local ant = folder.soldier
		local high = math.tan(math.rad(camera.FieldOfView) / 2)
		local wide = high * size[1] / size[2]
		local function inside(at)
			local p = camera.CFrame:PointToObjectSpace(at)
			return p.Z < 0 and math.abs(p.X) < -p.Z * wide and math.abs(p.Y) < -p.Z * high
		end
		local was, gone, most, early = {}, {}, 0, 0
		for frame = 1, 900 do
			w.h:advance(1 / 30, 1 / 30)
			local her = ant:FindFirstChildWhichIsA("BasePart").Position
			local now, count = {}, 0
			for _, part in folder:GetDescendants() do
				if part:IsA("BasePart") then
					count += 1
					if part.Transparency < 1 and part.Parent.Name ~= "You" and part.Name ~= "Fx" then
						now[part] = part.Position
					end
				end
			end
			for part, at in was do
				local new = now[part]
				local left = not new or (new - at).Magnitude > 60 or new.Y < -5 and at.Y > -1
				if left and at.Y > -1 and inside(at) and (at - her).Magnitude > 10 then
					gone[part.Parent.Name] = (gone[part.Parent.Name] or 0) + 1
				end
			end
			was, most = now, math.max(most, count)
			early = if frame == 450 then count else early
			if Logic.done(truth) then
				break
			end
		end
		t.eq(next(gone), nil)
		t.ok(truth.tick > 850, "played on")
		t.ok(most < (if size[1] > size[2] then 700 else 900), `{most} parts`)
		t.ok(most < early * 1.25, "the parts are used again")
		w.playing.stop()
		w.h:assertClean()
	end
end

spec["tunnel_dash: the yard has its own light back"] = function(t)
	local w = setup("tunnel_dash")
	w.h:advance(1)
	local Lighting = w.h:service("Lighting")
	local function light()
		return `{Lighting.Ambient} {Lighting.Brightness} {Lighting.ClockTime} {Lighting.FogEnd} {#Lighting:GetChildren()}`
	end
	local before = light()
	w.start()
	t.ok(Lighting.FogEnd < 1000)
	t.eq(Lighting:FindFirstChildWhichIsA("Atmosphere"), nil)
	-- the weather changes meanwhile: it waits outside
	local Weather = w.h:find(CLIENT .. "World/Weather", w.env)
	w.env.spawn(function()
		Weather.set("rain")
	end)
	w.h:advance(1, 1 / 30)
	t.ok(Lighting.FogEnd < 1000)
	w.env.spawn(function()
		Weather.set(nil)
	end)
	w.playing.stop()
	w.h:advance(8)
	t.eq(light(), before)
	w.h:assertClean()
end

spec["Keys and a short tap reach the game"] = function(t)
	local w = setup("ant_race")
	w.start()
	local Enum = w.env.genv.Enum
	table.clear(w.bytes)
	w.h:input(Enum.KeyCode.Space, "Begin")
	w.h:input(Enum.KeyCode.Space, "End")
	w.h:advance(0.3, 1 / 30)
	local presses = 0
	for _, byte in w.bytes do
		presses += if byte == 4 then 1 else 0
	end
	t.eq(presses, 1)
	w.playing.stop()
	w.h:assertClean()
end
return spec
