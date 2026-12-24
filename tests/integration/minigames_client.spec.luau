-- The minigames on the player's device: they start, listen to every way of playing, end, and leave nothing behind.
local Harness = require("../harness")
local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"
local IDS = { "ant_race", "leaf_catch", "tunnel_dash" }

local function setup(id)
	local h = Harness.new({ bots = false })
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
