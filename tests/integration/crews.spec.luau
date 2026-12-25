-- The ants one sees in a base: crews at their foragers, strollers on the trails; and what a building's reach and rarity
-- look like while the player points at it or builds.
local roblox = require("@lune/roblox")
local Harness = require("../harness")
local V, C, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum

local function boot(options)
	local h = Harness.new(options or { bots = false })
	h:runScripts("server")
	h:advance(0.1)
	local p = h:join("Foreman", 42)
	h:advance(0.5)
	h:settle(p)
	h:runScripts("client", p)
	h:advance(1)
	local env = h:env("client", p)
	local function client(path)
		return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
	end
	local w = {
		h = h,
		player = p,
		client = client,
		State = client("State"),
		Bridge = client("Bridge"),
		Renderer = client("Controllers/BuildingRenderer"),
		Defs = h:shared("Config/Buildings", env),
		Rarity = h:shared("Config/Rarity", env),
		Game = h:shared("Config/Game", env),
		Grid = h:shared("Logic/Grid", env),
		plotCFrame = h:shared("Config/Territories", env).plotCFrame,
		World = h:serverModule("World"),
		colony = h:serverModule("Services/ColonyService").get(p),
		world = h:service("Workspace"),
		camera = h:service("Workspace").CurrentCamera,
	}
	function w.at(slot, x, z)
		local T, half = w.Game.TILE, w.Grid.HALF
		return (w.plotCFrame(slot) * C.new(x * T - half, 0, z * T - half)).Position
	end
	function w.look(at, high)
		w.camera.CFrame = C.lookAt(at + V.new(0, high or 45, 0.01), at)
	end
	-- what everybody sees standing on a plot
	function w.stand(slot, buildings)
		w.World.set({ "plots", tostring(slot), "buildings" }, buildings)
		h:advance(0.5)
	end
	function w.crew()
		return w.world.Crews:GetChildren()
	end
	return w
end

local function placed(id, x, z, crew, rot)
	return { id = id, x = x, z = z, rot = rot or 0, built = true, crew = crew }
end

return {
	["every forager shows its share of the ants employed there, inside its own footprint"] = function(t)
		local w = boot()
		local WorkSpots = w.client("World/WorkSpots")
		local seen = 0
		for i, def in w.Defs.list do
			if def.jobs then
				local most = WorkSpots.places(def.jobs)
				t.ok(most <= 10 and most >= math.min(def.jobs, 3), def.id)
				seen += 1
				local rot = i % 4
				w.look(w.at(1, 40, 40), 50)
				w.stand(1, { ["900"] = placed(def.id, 34, 34, def.jobs, rot) })
				local ants = w.crew()
				t.eq(#ants, most, def.id)
				w.h:advance(6, 1 / 10)
				local ground = w.plotCFrame(1) * w.Grid.localCFrame(def, 34, 34, rot)
				for _, ant in ants do
					local sum, n = V.zero, 0
					for _, part in ant:GetDescendants() do
						if part:IsA("BasePart") then
							sum += part.Position
							n += 1
							t.ok(not (part.CanCollide or part.CanQuery or part.CanTouch))
						end
					end
					local at = ground:PointToObjectSpace(sum / n)
					local half = V.new(def.size[1], 0, def.size[2]) * w.Game.TILE / 2
					t.ok(
						math.abs(at.X) < half.X and math.abs(at.Z) < half.Z and at.Y > 0 and at.Y < 3,
						`{def.id}: an ant at {at}`
					)
				end
				w.World.set({ "plots", "1", "buildings", "900", "crew" }, def.jobs - 1)
				w.h:advance(0.5)
				t.eq(#w.crew(), most - 1, `{def.id}, one gone`)
				w.World.set({ "plots", "1", "buildings", "900", "crew" }, 1)
				w.h:advance(0.5)
				t.eq(#w.crew(), 1, `{def.id}, one there`)
				w.World.set({ "plots", "1", "buildings", "900", "crew" }, 0)
				w.h:advance(0.5)
				t.eq(#w.crew(), 0, `{def.id}, nobody there`)
			end
		end
		t.eq(seen, 31)
		w.h:assertClean()
	end,
	["crews work, in every colony, and everything about an empty forager stands still"] = function(t)
		local w = boot({ bots = false, motion = true })
		w.look(w.at(2, 40, 40))
		w.stand(2, {
			["1"] = placed("mud_kiln", 34, 34, w.Defs.byId.mud_kiln.jobs),
			["2"] = placed("crumb_pile", 44, 34, 2),
		})
		w.World.set({ "plots", "2", "owner" }, "wild_1")
		w.h:advance(0.5)
		t.eq(#w.crew(), 6, "neighbours too")
		local function places()
			local out = {}
			for _, d in w.world.Crews:GetDescendants() do
				if d:IsA("BasePart") then
					out[d] = d.CFrame
				end
			end
			return out
		end
		local before, moved, all = places(), {}, 0
		w.h:advance(5, 1 / 30)
		for part, cf in before do
			if part.CFrame ~= cf then
				moved[part.Parent] = true
			end
		end
		for _ in moved do
			all += 1
		end
		t.eq(all, 6, "all of them are busy")
		local kiln = w.world.Plots.Plot2:FindFirstChild("mud_kiln")
		local puff = kiln:FindFirstChild("Bob", true)
		local light = kiln:FindFirstChildWhichIsA("PointLight", true)
		t.ok(light.Enabled)
		local at = puff.CFrame
		w.h:advance(0.5, 1 / 30)
		t.ok(puff.CFrame ~= at, "it smokes")
		w.World.set({ "plots", "2", "buildings", "1", "crew" }, 0)
		w.h:advance(0.5, 1 / 30)
		at = puff.CFrame
		w.h:advance(2, 1 / 30)
		t.eq(puff.CFrame, at)
		t.eq(puff.Transparency, 1, "no smoke")
		t.eq(light.Enabled, false)
		t.eq(#w.crew(), 2)
		w.World.set({ "plots", "2", "buildings", "1", "crew" }, math.ceil(w.Defs.byId.mud_kiln.jobs * 0.75))
		w.h:advance(0.5, 1 / 30)
		t.ok(puff.Transparency < 1 and light.Enabled, "and back to work")
		t.eq(#w.crew(), 5)
		-- unbuilt, picked up, or far away: nobody there
		w.stand(2, { ["2"] = { id = "crumb_pile", x = 44, z = 34, rot = 0, built = false } })
		t.eq(#w.crew(), 0)
		w.stand(2, { ["2"] = placed("crumb_pile", 44, 34, 2) })
		t.eq(#w.crew(), 2)
		w.look(V.new(0, 0, 0))
		w.h:advance(0.5)
		t.eq(#w.crew(), 0)
		w.h:assertClean()
	end,
	["strollers go round the buildings, reach the mound, and are gone with the base"] = function(t)
		local w = boot()
		local Walkers = w.client("World/Walkers")
		local buildings, n = {}, 0
		for x = 20, 68, 8 do
			for z = 60, 84, 8 do
				n += 1
				local id = ({ "crumb_pile", "egg_chamber", "berry_patch", "granary" })[n % 4 + 1]
				buildings[tostring(n)] = placed(id, x, z, 0, n % 4)
			end
		end
		w.look(w.at(1, 46, 76), 90)
		w.stand(1, buildings)
		local folder = w.world.Ambient.Walkers
		t.eq(#folder:GetChildren(), Walkers.count(buildings))
		t.ok(#folder:GetChildren() >= 8)
		local _, boxes = Walkers.layout(buildings)
		local plot = w.plotCFrame(1)
		local home, checks = false, 0
		for _ = 1, 240 do
			w.h:advance(0.5, 1 / 10)
			for _, ant in folder:GetChildren() do
				local lo, hi = V.one * 1e9, V.one * -1e9
				for _, part in ant:GetDescendants() do
					if part:IsA("BasePart") then
						local at = plot:PointToObjectSpace(part.Position)
						lo, hi = lo:Min(at), hi:Max(at)
					end
				end
				local x, z = (lo.X + hi.X) / 2, (lo.Z + hi.Z) / 2
				if hi.Y < 100 then -- not put away
					checks += 1
					home = home or (z > w.Grid.HALF - 9 and math.abs(x) < 2)
					for _, box in boxes do
						t.ok(
							x < box.x0 or x > box.x1 or z < box.z0 or z > box.z1,
							`an ant at {x}, {z} is in a building`
						)
					end
				end
			end
		end
		t.ok(checks > 500)
		t.ok(home, "somebody went to the mound")
		w.stand(1, {})
		w.h:advance(1)
		t.eq(#folder:GetChildren(), 0)
		w.h:assertClean()
	end,
	["a way is found through a gap one tile wide, and none out of a closed yard"] = function(t)
		local w = boot()
		local Walkers = w.client("World/Walkers")
		local T, half = w.Game.TILE, w.Grid.HALF
		local function at(x, z)
			return x * T - half, z * T - half
		end
		local wall = {}
		for i = 0, 23 do
			if i ~= 12 then -- crumb piles are 4 x 4
				wall[tostring(i)] = placed("crumb_pile", i * 4, 40)
			end
		end
		wall["12"] = placed("clover", 48, 40)
		local ax, az = at(60.5, 30.5)
		local bx, bz = at(60.5, 60.5)
		local _, boxes, taken = Walkers.layout(wall)
		local path = Walkers.route(ax, az, bx, bz, boxes, taken)
		t.ok(path and #path >= 2, "through the gap")
		local x, z = ax, az
		for _, corner in path do
			t.ok(Walkers.open(x, z, corner.x, corner.z, boxes))
			x, z = corner.x, corner.z
		end
		t.eq({ x, z }, { bx, bz })
		local ring = {}
		for i, p in
			{ { 56, 26 }, { 60, 26 }, { 64, 26 }, { 56, 30 }, { 64, 30 }, { 56, 34 }, { 60, 34 }, { 64, 34 } }
		do
			ring[tostring(i)] = placed("crumb_pile", p[1], p[2])
		end
		_, boxes, taken = Walkers.layout(ring)
		t.eq(Walkers.route(ax, az, bx, bz, boxes, taken), nil)
	end,
	["pointing at a granary shows its square and the foragers in it, and nothing stays behind"] = function(t)
		local w = boot()
		local now = w.h.epoch + w.h.time
		local own, public = {}, {}
		local function put(uid, id, x, z)
			own[uid] = {
				id = id,
				x = x,
				z = z,
				rot = 0,
				built = true,
				stored = 0,
				lastTick = now,
				worker = false,
			}
			public[uid] = placed(id, x, z, 0)
		end
		put("901", "granary", 40, 10)
		put("902", "crumb_pile", 28, 1) -- in a corner of the square, outside a circle
		put("903", "crumb_pile", 60, 10)
		put("904", "egg_chamber", 40, 20)
		local function sync()
			w.colony:set({ "buildings" }, own)
			w.World.set({ "plots", "1", "buildings" }, public)
			w.h:advance(0.5)
		end
		sync()
		local function reach()
			local folder = w.world:FindFirstChild("Reach")
			if not folder then
				return nil
			end
			local frames, glows = 0, {}
			for _, d in folder:GetChildren() do
				frames += if d.Name == "InReach" then 1 else 0
				if d:IsA("Highlight") then
					table.insert(glows, d.Adornee)
				end
			end
			return folder:FindFirstChild("Aura"), frames / 4, glows
		end
		local granary = w.Defs.get("granary")
		local gx, gz = 40 + granary.size[1] / 2, 10 + granary.size[2] / 2
		w.look(w.at(1, 80, 60))
		w.h:advance(0.3)
		t.eq(reach(), nil)
		w.look(w.at(1, gx, gz))
		w.h:advance(0.3)
		local floor, frames, glows = reach()
		t.ok(floor, "shown on hover")
		t.near(floor.Size.X, 2 * granary.aura.radius * w.Game.TILE, 1e-3)
		t.near(floor.Size.Z, floor.Size.X, 1e-3, "a square")
		t.near((floor.Position - w.at(1, gx, gz)).Magnitude, 0, 1)
		t.eq(frames, 1)
		t.eq(#glows, 1)
		t.ok(glows[1] == w.Renderer.view("902").model)
		-- a window in front of it
		w.Bridge.open:Fire("shop")
		w.h:advance(0.5)
		t.eq(reach(), nil, "not behind a window")
		w.Bridge.open:Fire(nil)
		w.h:advance(1)
		t.ok(reach(), "back again")
		w.look(w.at(1, 80, 60))
		w.h:advance(0.3)
		t.eq(reach(), nil, "gone with the mouse")
		w.Bridge.selected:Fire("901")
		w.h:advance(0.3)
		t.ok(reach(), "and while it is selected")
		w.Bridge.selected:Fire(nil)
		w.h:advance(0.3)
		t.eq(reach(), nil)
		-- moving it takes the square along
		w.Bridge.move:Fire("901")
		w.look(w.at(1, 60, 12))
		w.h:advance(0.4)
		floor, frames, glows = reach()
		t.ok(floor)
		t.eq(frames, 1)
		t.eq(glows, {}, "the outlines are the rarities' here")
		t.near((floor.Position - w.at(1, 60, 12)).Magnitude, 0, 2.5)
		w.h:input(Enum.KeyCode.Q, "Begin")
		w.look(w.at(1, 80, 60))
		w.h:advance(0.5)
		t.eq(reach(), nil)
		w.h:assertClean()
	end,
	["while building, every building stands on a tile in its rarity's colour"] = function(t)
		local w = boot()
		w.Bridge.move:Fire("1")
		w.h:advance(0.5)
		local folder = w.world:FindFirstChild("RarityTiles")
		local shown = 0
		for uid, v in w.Renderer.mine() do
			local face
			for _, tile in folder:GetChildren() do
				local p = v.cframe:PointToObjectSpace(tile.Position)
				if tile.Name ~= "Rim" and math.abs(p.X) + math.abs(p.Z) < 0.01 then
					face = tile
				end
			end
			if uid == "1" then
				t.eq(face, nil, "not under the one in hand")
			else
				shown += 1
				t.eq(face.Name, v.def.rarity)
				t.ok(face.Color == w.Rarity.color[v.def.rarity])
			end
		end
		t.ok(shown >= 1)
		for _, highlight in w.world.RarityOutlines:GetChildren() do
			t.eq(highlight.OutlineTransparency, 0)
			t.ok(highlight.FillTransparency < 0.8)
		end
		w.h:input(Enum.KeyCode.Q, "Begin")
		w.h:advance(0.2)
		t.eq(w.world:FindFirstChild("RarityTiles"), nil)
		t.eq(w.world:FindFirstChild("RarityOutlines"), nil)
		w.h:assertClean()
	end,
}
