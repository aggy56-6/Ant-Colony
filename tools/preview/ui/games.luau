-- lune run tools/preview/ui/games <out dir> <WxH[t]> <game id> <seconds, comma separated> [skill] [seed]
-- A minigame as the player's device draws it, played by a scripted player; 0 seconds is the countdown.
-- tools/preview/ui/games.sh turns it into pictures.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Harness = require("../../../tests/harness")
local arrange = require("../../../tests/support/layout")
local Gamers = require("../../../tests/support/gamers")
local visit = require("./tree")(Harness)

local out, size, id, moments = table.unpack(process.args)
local wide, high, touch = size:match("(%d+)x(%d+)(t?)")
wide, high, touch = tonumber(wide), tonumber(high), touch == "t"
fs.writeDir(out)
local h = Harness.new({ motion = true, viewport = roblox.Vector2.new(wide, high) })
local input = h:service("UserInputService")._props
input.TouchEnabled, input.MouseEnabled, input.KeyboardEnabled = touch, not touch, not touch
local p = h:join("Maple", 7)
local env = h:env("client", p)
local function client(path)
	return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
end
local sheets = h:shared("Config/Pictures", env).sheets
for i in sheets do
	sheets[i] = i -- as if they were uploaded
end
local State = client("State")
State.me = { settings = {}, identity = { color = 2 } }
client("UI/View").update(roblox.Vector2.new(wide, high))
local fx = env.genv.Instance.new("Folder")
fx.Parent = env.genv.workspace
local Movers = client("Effects/Movers")
Movers.Init(fx)
client("Effects/Particles").Init(fx)
client("World/Weather").Start(fx)
local take = require("./live")(visit, h, p, env, out, wide, high, touch, { "MiniGame" })

local Logic = h:shared("Logic/Games/" .. id, env)
local think = Gamers.new(id, Logic, Gamers.skill(process.args[5] or "average"), 5)
local ticks, playing = 0, nil
local truth = Logic.new(tonumber(process.args[6]) or 7)
local step = Logic.step
Logic.step = function(s, _, listen) -- the scripted player has the controls
	truth = s
	return step(s, think(s), listen)
end
env.spawn(function()
	playing = client("Games/" .. id).start({ id = "x", seed = tonumber(process.args[6]) or 7 }, {
		input = function()
			ticks += 1
		end,
		halted = function()
			return false
		end,
		over = function(score)
			print("over with", score)
		end,
	})
end)
for moment in string.gmatch(moments, "[%d%.]+") do
	local wanted = tonumber(moment)
	while (if wanted == 0 then h.time < 1.3 else ticks / 30 < wanted) and not Logic.done(truth) do
		h:advance(1 / 30, 1 / 30)
		Movers.step()
	end
	arrange(h, p)
	h:advance(1 / 30, 1 / 30)
	take(`{id}_{moment}`)
end
playing.stop()
for _, e in h.errors do
	print(e)
end
