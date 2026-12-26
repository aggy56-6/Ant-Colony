local Harness = require("../harness")

local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"
local function buildings()
	local h = Harness.new({ motion = true })
	local env = h:env("client", h:join("Mason", 1))
	local g = env.genv
	local View = h:find(CLIENT .. "World/BuildingView", env)
	local folder = g.Instance.new("Folder")
	folder.Parent = h:service("Workspace")
	local c = { h = h, g = g, View = View, folder = folder }
	function c.view(id, built)
		local b = { id = id, x = 10, z = 12, rot = 0, built = built }
		local v = View.new("u1", "1", true, b, g.CFrame.new(300, 0, -40), g.Color3.new(0.9, 0.2, 0.2))
		View.setTier(v, 3, folder)
		return v
	end
	-- one frame of BuildingRenderer's work
	function c.step(v, now, glow)
		local parts, frames = {}, {}
		View.animate(v, now, glow == true, parts, frames)
		for i, part in parts do
			part.CFrame = frames[i]
		end
		return #parts
	end
	function c.places(v)
		local list = {}
		for _, d in v.model:GetDescendants() do
			if d:IsA("BasePart") then
				list[d] = d.CFrame
			end
		end
		return list
	end
	return c
end
local MOVES = { Spin = true, Bob = true, Wave = true, Hang = true }

local function battlefield()
	local h = Harness.new({ motion = true })
	local p = h:join("Alice", 1001)
	h:_spawn(function()
		local Net = h:shared("Net")
		Net.handle("Ready", function(player)
			Net.fire(player, "State", "snapshot", { buildings = {}, settings = {} }, {
				plots = { ["1"] = { owner = "1001", color = 2, land = {}, buildings = {} } },
				territories = { picnic = { progress = 0, contested = false, defenders = 0 } },
			})
			return true
		end)
	end)
	local env = h:env("client", p)
	local R = h:find(CLIENT .. "Controllers/UnitRenderer", env)
	local State = h:find(CLIENT .. "State", env)
	local Effects = h:find(CLIENT .. "Controllers/EffectsController", env)
	h:_spawn(function()
		R.Init()
		Effects.Init()
		State.Init()
		State.wait()
		R.Start()
		Effects.Start()
	end)
	h:advance(3)
	local g = env.genv
	h:service("Workspace").CurrentCamera.CFrame = g.CFrame.lookAt(g.Vector3.new(0, 30, 40), g.Vector3.zero)
	local Codec, Units = h:shared("Net/UnitCodec"), h:shared("Config/Units")
	local remotes = h:service("ReplicatedStorage").Remotes
	local c = { h = h, env = env, R = R, g = g, Units = Units }
	function c.spawn(nid, id, x, z, slot)
		remotes.Units:FireClient(
			p,
			Codec.encodeSpawns({
				{ nid = nid, def = Units.index[id], slot = slot, army = 1, x = x, z = z, hp = 1, flags = 0 },
			})
		)
	end
	function c.shoot(from, to)
		remotes.UnitShots:FireClient(p, Codec.encodeShots({ { from = from, to = to } }))
	end
	function c.kill(nid)
		remotes.Units:FireClient(p, nil, Codec.encodeDeaths({ nid }))
	end
	function c.patch(path, value)
		remotes.State:FireClient(p, "patch", nil, { { p = path, v = value } })
		h:advance(0.1)
	end
	function c.capture()
		remotes.State:FireClient(
			p,
			"patch",
			nil,
			{ { p = { "territories", "picnic", "owner" }, v = "1001" } }
		)
	end
	-- the drawn model whose first part stands nearest to a spot
	function c.model(x, z)
		local best, gap = nil, 6
		for _, m in h:service("Workspace").Units:GetChildren() do
			if m:IsA("Model") then
				local at = m:GetChildren()[1].Position
				local d = math.sqrt((at.X - x) ^ 2 + (at.Z - z) ^ 2)
				if d < gap and at.Y < 100 then
					best, gap = m, d
				end
			end
		end
		return best
	end
	function c.lit()
		local n = 0
		for _, d in h:service("Workspace").Units:GetChildren() do
			if d:IsA("Highlight") and d.Enabled then
				n += 1
			end
		end
		return n
	end
	return c
end

return {
	["a building springs and comes back to exactly where it stood"] = function(t)
		local c = buildings()
		for _, id in { "sugar_ant_den", "crumb_cart", "soldier_den" } do
			if not c.h:shared("Config/Buildings").byId[id] then
				continue
			end
			local v = c.view(id, true)
			local home = c.places(v)
			for _, kind in { "collect", "boost", "finish" } do
				c.View.spring(v, kind, 100)
				local most = 0
				for i = 1, 70 do
					c.step(v, 100 + i / 60)
					for part, cf in c.places(v) do
						if not MOVES[part.Name] then
							most = math.max(most, (cf.Position - home[part].Position).Magnitude)
						end
					end
				end
				t.ok(most > 0.05 and most < 6, `{id} {kind} moves by {most}`)
				t.eq(v.bounce, nil)
				for part, cf in c.places(v) do
					if not MOVES[part.Name] then
						t.near(
							(cf.Position - home[part].Position).Magnitude,
							0,
							1e-3,
							`{id} {part.Name} after {kind}`
						)
					end
				end
			end
		end
	end,
	["moving or reloading a building in mid-spring leaves nothing bent"] = function(t)
		local c = buildings()
		local id = c.h:shared("Config/Buildings").list[1].id
		local v = c.view(id, true)
		local home = c.places(v)
		c.View.spring(v, "boost", 100)
		c.step(v, 100.1)
		c.View.moveTo(v, v.cframe + c.g.Vector3.new(9, 0, 0))
		for part, cf in c.places(v) do
			t.near(
				(cf.Position - home[part].Position - c.g.Vector3.new(9, 0, 0)).Magnitude,
				0,
				1e-3,
				part.Name
			)
		end
		c.View.spring(v, "boost", 100)
		c.step(v, 100.1)
		c.View.setTier(v, 1, c.folder)
		c.View.setTier(v, 3, c.folder)
		t.eq(v.bounce, nil)
		c.View.spring(v, "drop", 100)
		c.View.unload(v)
		t.eq(c.step(v, 100.1), 0)
	end,
	["every building's moving parts stay close to home"] = function(t)
		local c = buildings()
		local kinds = {}
		for _, def in c.h:shared("Config/Buildings").list do
			local v = c.view(def.id, true)
			for i = 1, 24 do
				c.step(v, 500 + i * 0.37, true)
				for _, m in v.moving do
					kinds[m.kind] = true
					local off = (m.part.Position - m.base.Position).Magnitude
					if m.kind == "Orbit" then
						-- it goes all the way round, so what counts is that the middle of its circle stays put
						local hinge = m.part.PivotOffset
						off = ((m.part.CFrame * hinge).Position - (m.base * hinge).Position).Magnitude
						t.ok(off < 0.5, `{def.id}'s circle strays {off}`)
					end
					t.ok(off < 5, `{def.id} {m.kind} strays {off}`)
					t.ok(m.part.Transparency >= 0 and m.part.Transparency <= 1.001)
				end
			end
			c.View.unload(v)
		end
		for _, kind in { "Spin", "Bob", "Glow", "Puff", "Wave", "Hang" } do
			t.ok(kinds[kind], "nothing uses " .. kind)
		end
	end,
	["flags ripple in the wind but stay on their pole, at any height"] = function(t)
		local c = buildings()
		local env = c.h:env("client", c.h.players and c.h.players[1] or c.h:join("Flagger", 2))
		local g = env.genv
		local TerritoryView = c.h:find(CLIENT .. "World/TerritoryView", env)
		local def = c.h:find("ReplicatedStorage/Shared/Config/Territories", env).byId.stump_2
		local folder = g.Instance.new("Folder")
		folder.Parent = c.h:service("Workspace")
		c.h:service("Workspace").CurrentCamera.CFrame = g.CFrame.new(def.position + g.Vector3.new(0, 30, 60))
		local plots = { ["1"] = { owner = "7", color = 2, land = {}, buildings = {} } }
		local view = TerritoryView.new(def, folder, function() end)
		local pub = { owner = "7", progress = 1, contested = false, defenders = 0 }
		view.update(pub, plots, 0)
		local function cloth()
			local list = {}
			for _, d in folder:GetDescendants() do
				if d.Name == "Cloth" then
					table.insert(list, d.Position)
				end
			end
			return list
		end
		local still = cloth()
		t.ok(#still > 4)
		local most = 0
		for i = 1, 90 do
			view.step(1 / 30, 40 + i / 30, true)
			for n, at in cloth() do
				most = math.max(most, (at - still[n]).Magnitude)
			end
		end
		t.ok(most > 0.3 and most < 6, `cloth moves {most}`)
		pub.progress = 0.3
		view.update(pub, plots, 0)
		for i = 1, 90 do
			view.step(1 / 30, 50 + i / 30, true)
		end
		t.ok(still[1].Y - cloth()[1].Y > 5, "lowered, still waving")
		view.destroy()
	end,
	["a hit lights the target up at contact, not before, and goes out again"] = function(t)
		local c = battlefield()
		c.spawn(1, "soldier", 0, 0, 1)
		c.spawn(2, "soldier", 0, -4, 2)
		c.h:advance(1.5)
		c.shoot(1, 2)
		local delay = c.R.strikeDelay(c.Units.byId.soldier)
		c.h:advance(delay - 0.06)
		t.eq(c.lit(), 0, "still in the wind-up")
		c.h:advance(0.1)
		t.eq(c.lit(), 1)
		c.h:advance(0.3)
		t.eq(c.lit(), 0)
		c.h:assertClean()
	end,
	["discs and gems tell a player's own soldiers from allies and enemies"] = function(t)
		local c = battlefield()
		local Sides = c.h:find(CLIENT .. "World/Sides", c.env)
		c.patch({ "plots", "2" }, { owner = "5", color = 3, land = {}, buildings = {} })
		c.patch({ "plots", "3" }, { owner = "6", color = 4, land = {}, buildings = {} })
		c.patch({ "allies" }, { ["1001"] = { ["5"] = true }, ["5"] = { ["1001"] = true } })
		for slot, nid in { [1] = 1, [2] = 2, [3] = 3, [0] = 4, [7] = 5 } do
			c.spawn(nid, "soldier", nid * 5 - 12, 0, slot)
		end
		c.h:advance(1.5)
		local function shown()
			local n = { mine = 0, ally = 0, enemy = 0, gems = 0 }
			for _, d in c.h:service("Workspace").Units:GetChildren() do
				if d.Name == "Gem" and d.Position.Y < 100 then
					n.gems += 1
				elseif d.Name == "Side" and d.Position.Y < 100 then
					for side, color in Sides.colors do
						n[side] += if d.Color == color then 1 else 0
					end
				end
			end
			return `{n.mine} {n.ally} {n.enemy} {n.gems}`
		end
		t.eq(shown(), "1 1 3 1")
		t.eq(c.R.side(2), "ally")
		c.patch({ "allies" }, {}) -- the alliance ends
		c.h:advance(0.5)
		t.eq(shown(), "1 0 4 1")
		c.kill(1)
		c.kill(3)
		c.h:advance(0.2)
		t.eq(shown(), "0 0 3 0", "the fallen are on nobody's side")
		c.h:assertClean()
	end,
	["the slain wait for the blow, fall in their own time and are gone"] = function(t)
		local c = battlefield()
		c.spawn(1, "boss_termite_king", 0, 0, 7)
		c.spawn(2, "soldier", 0, -12, 1)
		c.spawn(3, "wasp", 12, -12, 1)
		c.h:advance(1.5)
		c.shoot(1, 2)
		c.kill(2)
		c.kill(3)
		c.h:advance(0.5)
		local m = c.model(0, -12)
		t.ok(m, "still standing while the slam comes down")
		c.h:advance(0.9)
		t.ok(c.model(12, -12) and c.model(12, -12):GetChildren()[1].Position.Y < 4, "the wasp has dropped")
		c.h:advance(2)
		t.eq(c.model(0, -12), nil)
		t.eq(c.model(12, -12), nil)
		c.h:assertClean()
	end,
	["whoever took the ground dances on it"] = function(t)
		local c = battlefield()
		local spot = c.h:shared("Config/Territories").byId.picnic.position
		c.spawn(1, "soldier", spot.X, spot.Z, 1)
		c.spawn(2, "soldier", spot.X + 9, spot.Z, 2)
		c.h:advance(1.5)
		local function highest(x, seconds)
			local top = 0
			for _ = 1, seconds * 30 do
				c.h:advance(1 / 30)
				top = math.max(top, c.model(x, spot.Z):GetChildren()[1].Position.Y)
			end
			return top
		end
		local before = highest(spot.X, 1)
		c.capture()
		local mine = highest(spot.X, 3)
		t.ok(mine > before + 0.3, `hops: {before} to {mine}`)
		c.capture()
		t.near(highest(spot.X + 9, 1), before, 0.3, "the others do not")
		c.h:assertClean()
	end,
}
