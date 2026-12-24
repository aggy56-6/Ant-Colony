-- The trailer's director: absent from the real game, and in the filming place a film that ends and tidies up.
local Harness = require("../harness")

local function boot(studio, marked)
	local h = Harness.new({ motion = true })
	h.studio = studio
	local yard = h:service("Workspace")
	if marked then
		yard:SetAttribute("Trailer", true)
	end
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Star", 7)
	h:advance(0.5)
	h:runScripts("client", p)
	h:advance(0.5)
	return h, p, yard
end
local function shots(h, p)
	return h:find("StarterPlayer/StarterPlayerScripts/Client/World/Trailer/Shots", h:env("client", p))
end

return {
	["it never runs in the live game or in an unmarked place"] = function(t)
		for _, case in { { false, true }, { true, false }, { false, false } } do
			local h, p, yard = boot(case[1], case[2])
			local data = h:serverModule("Services/ColonyService").get(p).data
			t.ok(data.settings.tutorial ~= 100, "the tutorial is left alone")
			t.eq(yard:FindFirstChild("TrailerFocus"), nil)
			yard:SetAttribute("TrailerScene", "all")
			h:advance(1, 1 / 30)
			t.eq(p.PlayerGui:FindFirstChild("Trailer"), nil, "nothing is filmed")
			h:assertClean()
		end
	end,

	["the whole film plays, then the game is back as it was"] = function(t)
		local h, p, yard = boot(true, true)
		local hud, camera = p.PlayerGui.Hud, yard.CurrentCamera
		t.eq(p.PlayerGui:FindFirstChild("Cutscene"), nil, "no opening film")
		t.eq(hud.Enabled, true)
		yard:SetAttribute("TrailerScene", "all")
		h:advance(1, 1 / 30)
		t.ok(p.PlayerGui:FindFirstChild("Trailer"), "filming")
		t.eq(hud.Enabled, false)
		local from = camera.CFrame.Position
		h:advance(8, 1 / 30)
		t.ok((camera.CFrame.Position - from).Magnitude > 50, "the camera travels")
		h:advance(29, 1 / 30)
		t.eq(p.PlayerGui:FindFirstChild("Trailer"), nil, "over")
		t.eq(yard:FindFirstChild("Trailer"), nil, "its ants are gone")
		t.eq(yard:GetAttribute("TrailerScene"), nil)
		t.eq(hud.Enabled, true)
		h:assertClean()
	end,

	["the takes follow each other without gaps and have an order"] = function(t)
		local h, p = boot(true, true)
		local Shots = shots(h, p)
		local at = 0
		for _, take in Shots.takes do
			t.eq(take.keys[1].t, 0, take.scene)
			t.eq(take.start, at, take.scene .. " starts where the last one ended")
			for i = 2, #take.keys do
				t.ok(take.keys[i].t > take.keys[i - 1].t, take.scene .. " keys are in order")
			end
			at += take.keys[#take.keys].t
		end
		t.eq(at, Shots.LENGTH)
	end,

	["the camera never jumps inside a take, stays above the ground and ends still"] = function(t)
		local h, p = boot(true, true)
		local Shots = shots(h, p)
		local all = table.clone(Shots.takes)
		table.move(Shots.openings, 1, #Shots.openings, #all + 1, all)
		table.move(Shots.more, 1, #Shots.more, #all + 1, all)
		for _, take in all do
			local first, last = 0, take.keys[#take.keys].t
			local before, speed = nil, nil
			for i = 0, math.floor((last - first) * 60) do
				local view, fov = Shots.view(take, 1, first + i / 60)
				t.ok(view.Position.Y > 1, `{take.scene} is above the ground at {i / 60} s`)
				t.ok(fov > 30 and fov < 100, `{take.scene} has a usable lens`)
				if before then
					local now = (view.Position - before).Magnitude
					if speed then
						t.ok(math.abs(now - speed) < 1.5, `{take.scene} moves smoothly at {i / 60} s`)
					end
					speed = now
				end
				before = view.Position
			end
		end
		local take = Shots.takes[#Shots.takes]
		t.eq((Shots.view(take, 1, 2.6).Position - Shots.view(take, 1, 3).Position).Magnitude, 0)
	end,

	["the recorded runs of the Ant Games go well"] = function(t)
		local h, p = boot(true, true)
		local env = h:env("client", p)
		local Games = h:find("StarterPlayer/StarterPlayerScripts/Client/World/Trailer/Games", env)
		for id, run in Games.runs do
			local Logic = h:shared("Logic/Games/" .. id, env)
			local s, wins = Logic.new(run.seed), 0
			for tick = 1, #run.presses do
				Logic.step(s, tonumber(string.sub(run.presses, tick, tick)), function(what)
					t.ok(
						what ~= "wet" or tick < run.from or tick > run.from + 48,
						"she stays dry in the take"
					)
					wins += if tick >= run.from and (what == "sugar" or what == "catch" or what == "gem")
						then 1
						else 0
				end)
			end
			t.ok(wins > 0, id .. " wins something in the take")
		end
	end,
}
