-- Where avatars appear, and how fast they get around.
local Harness = require("../harness")

local function boot()
	local h = Harness.new({ world = true })
	h:runScripts("server")
	h:advance(0.1)
	return h
end
local function fromHome(h, p)
	local Territories = h:shared("Config/Territories")
	local colony = h:find("ServerScriptService/Server/Services/ColonyService", h:env("server")).get(p)
	local slot = tonumber(colony.slot)
	local at = Territories.plotCFrame(slot):PointToObjectSpace(p.Character:GetPivot().Position)
	return at, slot
end

return {
	["everyone appears at the gate of their own mound, also after a reset"] = function(t)
		local h = boot()
		local seen = {}
		for i = 1, 3 do
			local p = h:join("Player" .. i, i)
			h:advance(1)
			for _ = 1, 2 do
				local at, slot = fromHome(h, p)
				t.ok(math.abs(at.X) < 12 and at.Z < -40 and at.Z > -130, `{at} from plot {slot}`)
				seen[slot] = true
				p.Character.Humanoid:TakeDamage(1000)
				h:advance(5)
			end
		end
		t.ok(seen[1] and seen[2] and seen[3], "three different mounds")
		h:assertClean()
	end,
	["running: held, latched, and never faster than the limit"] = function(t)
		local h = boot()
		local p = h:join("Maple", 7)
		h:advance(0.5)
		h:settle(p)
		h:runScripts("client", p)
		h:advance(2)
		local Enum = h:env("client", p).genv.Enum
		local human = p.Character.Humanoid
		local camera = h:service("Workspace").CurrentCamera
		camera.CameraType = Enum.CameraType.Custom
		local function near(want, label)
			t.ok(math.abs(human.WalkSpeed - want) < 0.05, `{label}: {human.WalkSpeed}, not {want}`)
		end
		local function walk(on)
			human.MoveDirection = h:env("client", p).genv.Vector3.new(if on then 1 else 0, 0, 0)
		end
		near(20, "walking")
		h:input(Enum.KeyCode.LeftShift, "Begin")
		h:advance(0.5)
		near(20, "standing with Shift down")
		walk(true)
		h:advance(0.5)
		near(44, "running")
		h:input(Enum.KeyCode.LeftShift, "End")
		h:advance(0.5)
		near(20, "let go")

		h:input(Enum.KeyCode.ButtonL3, "Begin")
		h:advance(0.5)
		near(44, "stick clicked")
		walk(false)
		h:advance(1)
		walk(true)
		h:advance(0.5)
		near(20, "a stick run ends with a stop")

		local Bridge = h:find("StarterPlayer/StarterPlayerScripts/Client/Bridge", h:env("client", p))
		Bridge.sprint:Fire()
		walk(false)
		h:advance(1)
		walk(true)
		h:advance(0.5)
		near(44, "the button stays on")
		Bridge.sprint:Fire()
		h:advance(0.5)
		near(20, "and off")

		-- research while running
		h:input(Enum.KeyCode.LeftShift, "Begin")
		human:SetAttribute("Walk", 30)
		h:advance(0.5)
		near(66, "faster legs")
		human:SetAttribute("Walk", 51)
		h:advance(0.5)
		near(90, "the limit")
		h:assertClean()
	end,
	["a sign over every player's base, and your own says so"] = function(t)
		local h = boot()
		h:shared("Config/Bots").MAX = 0
		local maple, birch = h:join("Maple", 7), nil
		h:advance(0.5)
		h:settle(maple)
		h:runScripts("client", maple)
		h:advance(3)
		local function signs()
			local list = {}
			for _, gui in maple.PlayerGui:GetChildren() do
				if gui.Name == "HomeSign" then
					local texts = {}
					for _, d in gui:GetDescendants() do
						if d:IsA("TextLabel") then
							texts[d.Text] = true
						end
					end
					table.insert(
						list,
						{ gui = gui, texts = texts, image = gui:FindFirstChild("Avatar", true).Image }
					)
				end
			end
			return list
		end
		local mine = signs()
		t.eq(#mine, 1, "nobody else is here")
		t.ok(mine[1].texts.Maple and mine[1].texts["YOUR BASE"])
		t.ok(mine[1].image:find("id=7&", 1, true), mine[1].image)

		birch = h:join("Birch", 12)
		birch._props.DisplayName = "Birchy"
		h:advance(3)
		local both = signs()
		t.eq(#both, 2)
		local other = if both[1].texts["YOUR BASE"] then both[2] else both[1]
		t.ok(not other.texts["YOUR BASE"] and other.image:find("id=12&", 1, true))

		-- seen across the yard, out of the way inside the base
		local Signs =
			h:find("StarterPlayer/StarterPlayerScripts/Client/World/HomeSigns", h:env("client", maple))
		local camera = h:service("Workspace").CurrentCamera
		local V = h:env("client", maple).genv
		local at = mine[1].gui.Adornee.Position
		camera.CFrame = V.CFrame.new(at + V.Vector3.new(0, 20, 0))
		h:advance(0.2)
		t.eq(mine[1].gui.Enabled, false, "hidden inside")
		camera.CFrame = V.CFrame.new(-at + V.Vector3.new(0, 20, 0))
		h:advance(0.2)
		t.eq(mine[1].gui.Enabled, true, "shown from the far side")
		local near, far = Signs.pose(133), Signs.pose(1200)
		t.ok(near < 10 and far > 50)
		camera.CFrame = V.CFrame.new(other.gui.Adornee.Position + V.Vector3.new(1300, 20, 0))
		h:advance(0.2)
		t.eq(other.gui.Enabled, true, "other people's too")
		t.ok(Signs.size(1300, 0.6) >= 80 and Signs.size(1300, 1.5) <= 160, "at a readable size")

		h:leave(birch)
		h:advance(3)
		t.eq(#signs(), 1, "gone with its player")
		h:assertClean()
	end,
}
