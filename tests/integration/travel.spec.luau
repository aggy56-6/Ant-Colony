-- "Go there" on the war map: where the server puts an avatar, when it refuses, and what the player sees of it.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local V = roblox.Vector3.new

local function boot(options)
	local h = Harness.new(options)
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Maple", 7)
	h:advance(0.5)
	local colony = h:serverModule("Services/ColonyService").get(p)
	return h, p, colony, h:serverModule("Services/CharacterService")
end
local function at(p)
	return p.Character:GetPivot().Position
end

return {
	["every place, base and outpost has a free spot outside its ring, facing it"] = function(t)
		local h = Harness.new({ world = true })
		h:shared("Models/World").build(h.services.Workspace)
		local Characters = h:serverModule("Services/CharacterService")
		local World = h:serverModule("World")
		local Territories, Events = h:shared("Config/Territories"), h:shared("Config/Events")
		local outposts, places = {}, {}
		for sector = 1, 6 do
			local a = math.rad((sector + Events.outpost.angle - 1) * 60)
			outposts["outpost_" .. sector] = {
				x = math.sin(a) * Events.outpost.distance,
				z = -math.cos(a) * Events.outpost.distance,
				radius = Events.outpost.radius,
			}
		end
		World.root.event.outposts = outposts
		local parts = {}
		for _, d in h.services.Workspace:GetDescendants() do
			if d:IsA("BasePart") and d.ClassName ~= "Terrain" and d.Transparency < 1 then
				local p = d.CFrame.Position
				table.insert(parts, { d, p.X, p.Z, d.Size.Magnitude / 2, d.CFrame:Inverse(), d.Size / 2 })
			end
		end
		t.ok(#parts > 5000, "the yard stands")
		-- the first thing that reaches into the room an avatar needs, from knee to head
		local function blocked(spot)
			for _, part in parts do
				local x, z, r = part[2], part[3], part[4] + 4
				if math.abs(x - spot.X) < r and math.abs(z - spot.Z) < r then
					for dx = -2.5, 2.5 do
						for dz = -2.5, 2.5 do
							for y = 1, 7 do
								local q, s = part[5] * V(spot.X + dx, y, spot.Z + dz), part[6]
								if math.abs(q.X) <= s.X and math.abs(q.Y) <= s.Y and math.abs(q.Z) <= s.Z then
									return part[1].Name
								end
							end
						end
					end
				end
			end
			return nil
		end
		local function check(id, slot, middle, radius)
			local cf = Characters.arrival(id, slot)
			local spot = cf.Position
			local way = middle - V(spot.X, 0, spot.Z)
			t.eq(blocked(spot), nil, `{id} from plot {slot}`)
			t.ok(way.Magnitude > radius and way.Magnitude < radius + 65, id .. " is near")
			t.ok(cf.LookVector:Dot(way.Unit) > 0.99, id .. " is looked at")
			t.eq(math.round(cf.LookVector.Y * 100), 0, "level")
			local key = id:gsub("_%d", "")
			places[key] = places[key] or way.Magnitude
			t.near(way.Magnitude, places[key], 0.01, id .. " like in the other sectors")
		end
		for _, def in Territories.list do
			for slot = 1, if def.kind == "Picnic" then 6 else 1 do
				check(def.id, tostring(slot), def.position, def.radius)
			end
		end
		for id, o in outposts do
			check(id, "1", V(o.x, 0, o.z), o.radius)
		end
		t.eq(Characters.arrival("nowhere", "1"), nil)
	end,

	["visits: not in the tutorial, not twice in a moment, not during a run, and only to places"] = function(
		t
	)
		local h, p, colony, Characters = boot()
		local home = at(p)
		local other = if colony.slot == "4" then "5" else "4"
		t.eq(h:request(p, "Visit", "picnic"), false, "still learning")
		t.eq(at(p), home)
		h:settle(p)
		h:advance(3)
		for _, bad in { "nowhere", "", V(0, 0, 0), 5 } do
			t.eq(h:request(p, "Visit", bad), false)
			h:advance(1)
		end
		t.eq(at(p), home)
		local ok, spot = h:request(p, "Visit", "home_" .. other)
		t.ok(ok)
		t.ok((at(p) - Characters.arrival("home_" .. other, colony.slot).Position).Magnitude < 5)
		t.ok((at(p) - spot).Magnitude < 5, "the answer says where")
		h:advance(1.1)
		local ok2, why = h:request(p, "Visit", "picnic")
		t.eq(ok2, false)
		t.eq(why, "Catch your breath first")
		h:advance(h:shared("Config/Game").TRAVEL.COOLDOWN)
		p.Character.HumanoidRootPart.Anchored = true -- as in a run of Last Ant Standing
		t.eq(h:request(p, "Visit", "picnic"), false)
		h:advance(1.1)
		t.eq(h:request(p, "Teleport", "home"), false)
		p.Character.HumanoidRootPart.Anchored = false
		h:advance(1.1)
		t.ok(h:request(p, "Visit", "picnic"), "a refusal costs no time")
		h:advance(1.1)
		t.ok(h:request(p, "Teleport", "home"), "the way home is always open")
		t.ok((at(p) - home).Magnitude < 5)
		h:assertClean()
	end,

	["Go there: the window closes, the avatar stands there and the camera looks at the place"] = function(t)
		for _, still in { false, true } do
			local h, p, colony = boot()
			h.services.GuiService.ReducedMotionEnabled = still
			h:runScripts("client", p)
			h:advance(20) -- past the loading screen and the opening film
			local env = h:env("client", p)
			local function client(path)
				return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
			end
			local Bridge, camera = client("Bridge"), h.services.Workspace.CurrentCamera
			local windows = p.PlayerGui.Windows
			local function go()
				return windows:FindFirstChild("GoThere", true)
			end
			Bridge.open:Fire("colony", "twig_" .. colony.slot)
			h:advance(0.4)
			t.eq(go(), nil, "not before the tutorial is over")
			Bridge.open:Fire(nil)
			h:settle(p)
			colony:touch({ "settings", "tutorial" })
			h:advance(0.5)
			local id = "stump_" .. colony.slot
			local place = h:shared("Config/Territories").byId[id].position
			-- from the overhead view, which lets go at once
			Bridge.warCamera:Fire(true)
			h:advance(1)
			t.ok(client("Controllers/CameraController").isOverhead())
			Bridge.territoryTapped:Fire(id)
			h:advance(0.4)
			h:fire(go(), "Activated")
			h:advance(0.1)
			t.eq(p.PlayerGui:FindFirstChild("Travel") ~= nil, not still, "no dark flash with reduced motion")
			h:advance(1)
			t.eq(p.PlayerGui:FindFirstChild("Travel"), nil, "the sheet is gone")
			t.eq(windows.Root:FindFirstChild("Panel"), nil, "the window is closed")
			t.ok((at(p) - place).Magnitude < 55, "there")
			t.eq(client("Controllers/CameraController").isOverhead(), false)
			t.eq(p.Character.HumanoidRootPart.Anchored, false)
			local eye = camera.CFrame
			t.ok((eye.Position - at(p)).Magnitude < 40, "behind the avatar")
			t.ok(eye.LookVector:Dot((place - eye.Position).Unit) > 0.9, "looking at the place")
			-- a second one right away is refused kindly and moves nobody; the own base brings one home
			local stood = at(p)
			Bridge.open:Fire("colony", "home_" .. colony.slot)
			h:advance(0.4)
			h:fire(go(), "Activated")
			h:advance(0.5)
			t.eq(at(p), stood)
			t.ok(windows.Root:FindFirstChild("Panel"), "the map stays open")
			h:advance(3)
			h:fire(go(), "Activated")
			h:advance(1)
			t.ok(
				(at(p) - h:shared("Config/Territories").plotCFrame(tonumber(colony.slot)).Position).Magnitude
					< 120
			)
			h:assertClean()
		end
	end,
}
