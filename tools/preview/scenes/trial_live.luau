-- "Last Ant Standing" as the player's device draws it, `seconds` into a fight by a scripted player.
-- lune run tools/preview/export .out/x.json trial_live [seconds] [seed] [skill] [upgrades, comma separated] [queen] [army 1..7]
-- Then render with --single --fov 52 and the --view and --look it prints.
local Contender = require("../../../tests/support/contender")
local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"

return function(h, env, seconds, seed, skill, ups, queen, army)
	local g = env.genv
	local Logic, Config = h:shared("Logic/Trial", env), h:shared("Config/Trial", env)
	local State = h:find(CLIENT .. "State", env)
	State.me = { settings = {} }
	State.world = { trial = { open = true, changesAt = 0 } }
	local fx = g.Instance.new("Folder")
	fx.Parent = g.workspace
	local Movers = h:find(CLIENT .. "Effects/Movers", env)
	Movers.Init(fx)
	h:find(CLIENT .. "Effects/Particles", env).Init(fx)
	local View = h:find(CLIENT .. "Trial/View", env)
	local entry = Contender.entry(h, Contender.ARMIES[tonumber(army) or 4], queen)
	local view = View.new(h:shared("Config/Palette", env).colony[1], entry)
	local s = Logic.new(tonumber(seed) or 7, entry)
	for id in string.gmatch(ups or "", "%a+") do
		s.ups[id] = (s.ups[id] or 0) + 1
	end
	local think = Contender.new(Logic, Config, Contender.skill(skill or "good"), 3)
	while s.tick < (tonumber(seconds) or 40) * Config.TICKS and s.phase ~= "over" do
		local input = think(s)
		view.keep(s)
		Logic.step(s, input, view.listen)
		if s.tick % 2 == 0 or s.tick > (tonumber(seconds) or 40) * Config.TICKS - 60 then
			view.draw(s, 1, 1 / 30)
			h.time += 1 / 30
			Movers.step()
		end
	end
	local folder = g.workspace:FindFirstChild("Trial")
	local out = g.Instance.new("Folder")
	for _, part in { folder, fx } do
		for _, d in part:GetDescendants() do
			if d:IsA("BasePart") then
				local cf = d.CFrame - View.ORIGIN
				if cf.Position.Y > 500 or cf.Position.Magnitude > 400 then
					d.Transparency = 1
				else
					d.CFrame = cf
				end
			end
		end
		part.Parent = out
	end
	local camera = g.workspace.CurrentCamera.CFrame
	local at, to = camera.Position - View.ORIGIN, camera.Position - View.ORIGIN + camera.LookVector * 50
	print(
		string.format(
			"wave %d, %d enemies: --view %.1f,%.1f,%.1f --look %.1f,%.1f,%.1f",
			s.wave,
			#s.foes,
			at.X,
			at.Y,
			at.Z,
			to.X,
			to.Y,
			to.Z
		)
	)
	return { { "fight", out } }
end
