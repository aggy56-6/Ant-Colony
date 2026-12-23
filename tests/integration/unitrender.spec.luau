local Harness = require("../harness")

-- A real client fed by a stand-in server, so timing and packet loss are under the test's control.
local function boot()
	local h = Harness.new()
	local p = h:join("Alice", 1001)
	local world = {
		plots = { ["1"] = { owner = "1001", color = 2, land = {}, buildings = {} } },
		territories = { picnic = { progress = 0, contested = false, defenders = 0 } },
	}
	h:_spawn(function()
		local Net = h:shared("Net")
		Net.handle("Ready", function(player)
			Net.fire(player, "State", "snapshot", { buildings = {}, settings = {} }, world)
			return true
		end)
	end)
	local env = h:env("client", p)
	local root = "StarterPlayer/StarterPlayerScripts/Client/"
	local R = h:find(root .. "Controllers/UnitRenderer", env)
	local State = h:find(root .. "State", env)
	local Effects = h:find(root .. "Controllers/EffectsController", env)
	local Movers = h:find(root .. "Effects/Movers", env)
	h:_spawn(function()
		R.Init()
		Effects.Init()
		State.Init()
		State.wait()
		R.Start()
		Effects.Start()
	end)
	h:advance(3)
	local camera = h:service("Workspace").CurrentCamera
	local g = env.genv
	camera.CFrame = g.CFrame.lookAt(g.Vector3.new(0, 40, 60), g.Vector3.zero)
	local Codec = h:shared("Net/UnitCodec")
	local Units = h:shared("Config/Units")
	local remotes = h:service("ReplicatedStorage"):FindFirstChild("Remotes")
	local c = { h = h, p = p, R = R, Movers = Movers, g = g, camera = camera, Units = Units, State = State }
	function c.spawn(nid, id, x, z, slot, hp)
		remotes.Units:FireClient(
			p,
			Codec.encodeSpawns({
				{
					nid = nid,
					def = Units.index[id],
					slot = slot or 1,
					army = 1,
					x = x,
					z = z,
					hp = hp or 1,
					flags = 0,
				},
			})
		)
	end
	function c.move(seq, nid, x, z, hp)
		remotes.UnitMoves:FireClient(
			p,
			Codec.encodeMoves(seq, { { nid = nid, x = x, z = z, hp = hp or 1, yaw = 0 } })
		)
	end
	function c.kill(nid)
		remotes.Units:FireClient(p, nil, Codec.encodeDeaths({ nid }))
	end
	function c.shoot(from, to)
		remotes.UnitShots:FireClient(p, Codec.encodeShots({ { from = from, to = to } }))
	end
	function c.folder()
		return h:service("Workspace"):FindFirstChild("Units")
	end
	-- models with at least one part standing near the origin (pooled ones are parked far away)
	function c.drawn()
		local n = 0
		for _, m in c.folder():GetChildren() do
			if m:IsA("Model") and m:GetChildren()[1].Position.Magnitude < 2000 then
				n += 1
			end
		end
		return n
	end
	return c
end

return {
	["units glide between snapshots and stale packets are dropped"] = function(t)
		local c = boot()
		local h, R = c.h, c.R
		c.spawn(5, "soldier", 0, 0)
		h:advance(0.5)
		t.eq(R.count(), 1)
		t.near(R.position(5).X, 0, 0.01)
		for i = 1, 5 do
			c.move(65533 + i, 5, i * 2.8, 0) -- crosses the sequence wraparound
			h:advance(0.2)
		end
		local x = R.position(5).X
		t.ok(x > 9 and x < 14, "runs a little behind the newest snapshot, got " .. x)
		c.move(65530, 5, -50, 0) -- late packet
		h:advance(1)
		t.near(R.position(5).X, 14, 0.01)
		t.eq(#R.near(c.g.Vector3.new(14, 0, 0), 3), 1)
		t.eq(#R.near(c.g.Vector3.new(14, 0, 30), 3), 0)
		h:assertClean()
	end,
	["rigs are pooled, recoloured and culled"] = function(t)
		local c = boot()
		local h = c.h
		for i = 1, 6 do
			c.spawn(i, "soldier", i * 3, 0)
		end
		h:advance(0.5)
		t.eq(c.drawn(), 6)
		for i = 1, 6 do
			c.kill(i)
		end
		h:advance(2)
		t.eq(c.R.count(), 0)
		t.eq(c.drawn(), 0)
		local built = #c.folder():GetChildren()
		for i = 11, 16 do
			c.spawn(i, "soldier", i, 0)
		end
		h:advance(0.5)
		t.eq(c.drawn(), 6)
		t.eq(#c.folder():GetChildren(), built, "reused the pooled rigs")
		-- look away: nothing on screen keeps a rig
		c.camera.CFrame = c.g.CFrame.lookAt(c.g.Vector3.new(0, 40, 60), c.g.Vector3.new(0, 40, 200))
		h:advance(3)
		t.eq(c.drawn(), 0)
		t.eq(c.R.count(), 6)
		h:assertClean()
	end,
	["a reused network id replaces the old unit"] = function(t)
		local c = boot()
		c.spawn(9, "soldier", 0, 0)
		c.h:advance(0.3)
		c.spawn(9, "wasp", 5, 0)
		c.h:advance(0.3)
		t.eq(c.R.count(), 1)
		t.eq(c.R.get(9).def.id, "wasp")
		t.eq(c.drawn(), 1)
		t.ok(c.R.position(9).Y > 5, "fliers hover")
		c.kill(9)
		c.kill(9)
		c.h:advance(2)
		t.eq(c.R.count(), 0)
		c.h:assertClean()
	end,
	["health bars only on damaged units, and are handed back"] = function(t)
		local c = boot()
		c.spawn(1, "ground_beetle", 0, 0)
		c.spawn(2, "ground_beetle", 6, 0, 1, 0.5)
		c.h:advance(0.5)
		local function shown()
			local n = 0
			for _, d in c.folder():GetChildren() do
				if d:IsA("BillboardGui") and d.Enabled then
					n += 1
				end
			end
			return n
		end
		t.eq(shown(), 1)
		c.move(1, 2, 6, 0, 1)
		c.h:advance(0.3)
		t.eq(shown(), 0)
		c.h:assertClean()
	end,
	["every kind of shot plays and cleans up after itself"] = function(t)
		local c = boot()
		for i, def in c.Units.list do
			c.spawn(i, def.id, (i % 7) * 4 - 12, (i // 7) * 5 - 10, i % 2 + 1)
		end
		c.h:advance(0.5)
		t.eq(c.R.count(), #c.Units.list)
		local busy = 0
		for i = 1, #c.Units.list do
			c.shoot(i, i % #c.Units.list + 1)
			busy = math.max(busy, c.Movers.count())
		end
		t.ok(busy > 10, "projectiles in flight")
		c.shoot(1, 999) -- target already gone
		c.h:advance(6) -- acid clouds lie there for four seconds
		t.eq(c.Movers.count(), 0)
		c.h:assertClean()
	end,
	["powers show: webs ground fliers, hidden enemies are a shimmer, shields and the raised wear theirs"] = function(
		t
	)
		local c = boot()
		local h = c.h
		local Codec = h:shared("Net/UnitCodec")
		local units = h:service("ReplicatedStorage").Remotes.Units
		local STATUS = Codec.STATUS
		local function mark(nid, status)
			units:FireClient(c.p, nil, nil, Codec.encodeMarks({ { nid = nid, status = status } }))
			h:advance(0.6)
		end
		-- parts of one name in sight, and how clear the rigs are
		local function worn(name)
			local n = 0
			for _, part in c.folder():GetChildren() do
				n += if part.Name == name and part:IsA("BasePart") and part.Position.Y < 2000 then 1 else 0
			end
			return n
		end
		local function clear()
			local most, least = 0, 1
			for _, m in c.folder():GetChildren() do
				if m:IsA("Model") and m:GetChildren()[1].Position.Y < 2000 then
					for _, part in m:GetChildren() do
						most = math.max(most, part.LocalTransparencyModifier or 0)
						least = math.min(least, part.LocalTransparencyModifier or 0)
					end
				end
			end
			return most, least
		end
		c.spawn(1, "wasp", 0, 0, 2)
		h:advance(2)
		t.ok(c.R.position(1).Y > 5)
		mark(1, STATUS.pinned)
		t.ok(c.R.position(1).Y < 0.5, "down")
		t.ok(worn("Spell") > 0, "a web")
		mark(1, 0)
		t.ok(c.R.position(1).Y > 5, "up again")
		t.eq(worn("Spell"), 0)
		mark(1, STATUS.shield)
		t.eq(worn("Spell"), 1, "one bubble")
		mark(1, STATUS.raised + STATUS.shield)
		t.ok(worn("Spell") > 1, "both at once")
		c.kill(1)
		h:advance(3)
		t.eq(worn("Spell"), 0, "handed back")

		c.spawn(2, "assassin_bug", 0, 0, 2)
		h:advance(2)
		t.eq(clear(), 0)
		t.eq(worn("Side"), 1)
		mark(2, STATUS.hidden)
		local most, least = clear()
		t.ok(most == least and most > 0.8, "hardly there")
		t.eq(worn("Side"), 0, "and nothing points at it")
		c.spawn(3, "stag_beetle", 5, 0, 1)
		h:advance(0.5)
		units:FireClient(c.p, nil, nil, Codec.encodeMarks({ { nid = 2, status = 0 } }))
		h:service("ReplicatedStorage").Remotes.UnitShots
			:FireClient(c.p, Codec.encodeShots({ { from = 2, to = 2 }, { from = 2, to = 3 } }))
		h:advance(0.2)
		t.eq(clear(), 0, "out it comes")
		-- one that dies hidden leaves a rig anybody may wear
		mark(2, STATUS.hidden)
		c.kill(2)
		h:advance(3)
		c.spawn(4, "assassin_bug", 0, 0, 2)
		h:advance(0.5)
		t.eq(clear(), 0)
		h:assertClean()
	end,
	["captures, sales and unknown effects are safe"] = function(t)
		local c = boot()
		local remotes = c.h:service("ReplicatedStorage"):FindFirstChild("Remotes")
		local remote = remotes.Effect
		remotes.State:FireClient(
			c.p,
			"patch",
			nil,
			{ { p = { "territories", "picnic", "owner" }, v = "1001" } }
		)
		c.h:advance(0.3)
		t.ok(c.Movers.count() > 2, "shockwave")
		remote:FireClient(c.p, "sale", { total = 5000, tribute = 0, items = { crumb = 5 }, auto = false })
		remote:FireClient(c.p, "bossDefeated", { unit = "boss_mantis", share = 1, amber = 5 })
		remote:FireClient(c.p, "mutation", { uid = "nope", mutation = "x" })
		remote:FireClient(c.p, "thornShots", { { slot = "3", uid = "zz", target = 4 } })
		remote:FireClient(c.p, "somethingNew", nil)
		c.h:advance(4)
		t.eq(c.Movers.count(), 0)
		c.h:assertClean()
	end,
	["the live server's units all reach the screen"] = function(t)
		local h = Harness.new()
		h:runScripts("server")
		h:advance(0.1)
		local p = h:join("Alice", 1001)
		h:advance(1)
		h:runScripts("client", p)
		h:advance(4)
		local R =
			h:find("StarterPlayer/StarterPlayerScripts/Client/Controllers/UnitRenderer", h:env("client", p))
		local sim = h:serverModule("Services/UnitService").sim
		t.ok(R.count() > 0)
		t.near(R.count(), #sim.units, 5)
	end,
	["a crowd keeps full rigs under the cap, and health bars can be switched off"] = function(t)
		local c = boot()
		local h = c.h
		for i = 1, 200 do
			c.spawn(i, "soldier", i % 20 * 3 - 30, math.floor(i / 20) * 4 - 20, 1, 0.5)
		end
		h:advance(12)
		local parts, bars = 0, 0
		for _, m in c.folder():GetChildren() do
			if m:IsA("Model") and m:GetChildren()[1].Position.Magnitude < 2000 then
				parts += #m:GetChildren()
			elseif m.Name == "HealthBar" and m.Enabled then
				bars += 1
			end
		end
		t.eq(c.drawn(), 200, "everyone is still there")
		t.ok(parts < 200 * 24 * 0.6, parts .. " parts for 200 soldiers")
		t.ok(bars > 0, "wounded show bars")
		h:service("ReplicatedStorage").Remotes.State
			:FireClient(c.p, "patch", { { p = { "settings", "showHealth" }, v = false } })
		h:advance(1)
		for _, m in c.folder():GetChildren() do
			t.ok(m.Name ~= "HealthBar" or not m.Enabled, "bars off")
		end
		h:assertClean()
	end,
}
