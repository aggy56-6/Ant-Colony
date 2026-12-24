-- Queens' spells: worth a share of an army and no more, fair to everybody, and the view always comes back.
local Harness = require("../harness")

local function boot(count)
	local h = Harness.new({ bots = false })
	h:runScripts("server")
	h:advance(0.1)
	local g = {
		h = h,
		Colonies = h:serverModule("Services/ColonyService"),
		Units = h:serverModule("Services/UnitService"),
		World = h:serverModule("World"),
		Spells = h:shared("Config/Spells"),
		Config = h:shared("Config/Units"),
		players = {},
		colonies = {},
	}
	for i = 1, count do
		local p = h:join("P" .. i, i)
		h:advance(0.5)
		h:settle(p)
		h:request(p, "Ready")
		g.players[i], g.colonies[i] = p, g.Colonies.get(p)
		local toast = g.colonies[i].toast
		g.colonies[i].heard = {}
		g.colonies[i].toast = function(self, kind, text)
			table.insert(self.heard, text)
			toast(self, kind, text)
		end
		g.colonies[i].data.protection = 0
	end
	h:advance(1.5)
	function g.crown(i, id)
		local colony = g.colonies[i]
		colony:set({ "queens", "owned" }, { [id] = 1 })
		colony:set({ "queens", "equipped" }, { id })
		colony:set({ "spells", "readyAt" }, 0)
	end
	-- a soldier that belongs to nobody's barracks and stands still
	function g.dummy(owner, x, z, unit)
		local colony = g.Colonies.byId(owner)
		return g.Units.sim:spawn({
			nid = 60000 + #g.Units.sim.units,
			owner = owner,
			player = colony ~= nil,
			slot = 0,
			def = g.Config.byId[unit or "soldier"],
			stats = { hp = 1e6, damage = 0, range = 1, speed = 0 },
			x = x,
			z = z,
			master = { alive = false, raised = 9 },
			fadesAt = math.huge,
		})
	end
	function g.cast(i, id, x, z, defy)
		h:advance(1) -- no faster than the rate limit
		return h:request(g.players[i], "CastSpell", id, x, z, defy)
	end
	return g
end
-- nobody's land
local X, Z = 70, 330

return {
	["every queen has a spell of her own that fits the rules"] = function(t)
		local h = Harness.new({})
		local Spells, Units = h:shared("Config/Spells"), h:shared("Config/Units")
		local names = {}
		for _, queen in h:shared("Config/Queens").list do
			local spell = t.ok(Spells.byQueen[queen.id], queen.id)
			t.ok(not names[spell.name], spell.name)
			names[spell.name] = true
			t.ok(#spell.text <= 64, spell.text)
			t.ok(Spells.rest(queen.id) >= 180, queen.id)
			local worth = 0
			for _, part in spell.parts do
				worth += part.damage or 0
				if part.act == "call" then
					t.ok(Units.byId[part.unit].tier <= 4)
				end
			end
			t.ok(worth * Spells.might(5) <= 0.25, `{queen.id} hits for {worth}`)
			-- alone it stays below what a boss pays its smallest reward for: 60 s of the yard's damage
			t.ok(worth * Spells.might(5) * Spells.BOSS * Spells.TOUGH ^ 2 / 60 < 0.02, queen.id)
		end
	end,

	["does its share of damage, once, and the wait goes on while away"] = function(t)
		local g = boot(1)
		local me = g.colonies[1]
		t.eq(g.cast(1, "ember", X, Z), false, "no queen")
		g.crown(1, "ember")
		t.eq(g.cast(1, "nettle", X, Z), false, "not her")
		t.eq(g.cast(1, "ember", 760, 400), false, "outside")
		t.eq(g.cast(1, "ember", 0 / 0, Z), false)
		local foes, far = {}, g.dummy("neutral", X + 60, Z)
		for i = 1, 5 do
			foes[i] = g.dummy("neutral", X + i, Z)
		end
		local own = g.dummy(me.id, X, Z + 3)
		t.ok(g.cast(1, "ember", X, Z))
		g.h:advance(1)
		t.eq(foes[1].hp, 1e6, "first the warning")
		g.h:advance(8)
		local lost = 0
		for _, u in foes do
			lost += 1e6 - u.hp
		end
		t.near(lost, 0.17 * g.Spells.LEAST * g.Spells.TOUGH, 2)
		t.eq(far.hp, 1e6)
		t.eq(own.hp, 1e6)
		t.eq(me.heard[#me.heard], "Fire Ring hit 5 enemies, 0 fell")
		local ok, why = g.cast(1, "ember", X, Z)
		t.eq(ok, false)
		t.ok(why:find("ready in"), why)
		local readyAt = me.data.spells.readyAt
		g.h:leave(g.players[1])
		g.h:advance(2)
		local p = g.h:join("P1", 1)
		g.h:advance(1)
		t.eq(g.Colonies.get(p).data.spells.readyAt, readyAt)
		g.h:assertClean()
	end,

	["players: rivals are hit, allies and new ones are not, and one's own protection is asked about"] = function(
		t
	)
		local g = boot(3)
		local sim = g.Units.sim
		local a, b, c = g.colonies[1], g.colonies[2], g.colonies[3]
		g.World.set({ "allies", a.id }, { [c.id] = true })
		g.World.set({ "allies", c.id }, { [a.id] = true })
		local rival, friend = g.dummy(b.id, X, Z), g.dummy(c.id, X + 3, Z)
		g.crown(1, "tempest")
		t.ok(g.cast(1, "tempest", X, Z))
		g.h:advance(6)
		t.ok(rival.hp < 1e6)
		t.eq(friend.hp, 1e6)
		-- a new player
		b.data.protection = 1000
		sim.shielded[b.id] = true
		rival.hp = 1e6
		g.crown(1, "tempest")
		t.ok(g.cast(1, "tempest", X, Z))
		g.h:advance(6)
		t.eq(rival.hp, 1e6)
		b.data.protection = 0
		sim.shielded[b.id] = nil
		-- the other way round
		a.data.protection = 1000
		sim.shielded[a.id] = true
		g.crown(1, "tempest")
		local ok, why = g.cast(1, "tempest", X, Z)
		t.eq(ok, false)
		t.eq(why, "Attacking a player ends your protection")
		t.ok(sim.shielded[a.id])
		t.eq(a.data.spells.readyAt, 0, "nothing was used up")
		t.ok(g.cast(1, "tempest", X, Z, true))
		t.eq(sim.shielded[a.id], nil)
		g.h:advance(6)
		t.ok(rival.hp < 1e6)
		g.h:assertClean()
	end,

	["holds, slows, drags, heals, shields and calls for a while; every spell runs through"] = function(t)
		local g = boot(1)
		local me, sim = g.colonies[1], g.Units.sim
		local foe, own = g.dummy("neutral", X + 9, Z, "flying_ant"), g.dummy(me.id, X, Z + 4)
		local function cast(id, seconds)
			g.crown(1, id)
			t.ok(g.cast(1, id, X, Z))
			g.h:advance(seconds)
		end
		cast("fern", 2)
		t.ok(foe.pinnedTill > sim.time)
		t.eq(foe.air, false)
		cast("sage", 3)
		t.ok(foe.slowTill > sim.time)
		own.hp, own.foughtAt = 5e5, math.huge -- or it would heal by itself
		cast("marigold", 10)
		t.near(own.hp, 5e5 + 0.28e6, 1e4)
		cast("cobble", 2)
		t.near(own.shield, 0.25e6, 1)
		foe.x, foe.z = X + 14, Z
		sim:order(foe, nil)
		cast("obsidian", 2.2)
		t.ok(foe.x < X + 8, tostring(foe.x))
		local before = #sim.units
		cast("sorrel", 3)
		t.eq(#sim.units, before + 4)
		g.h:advance(16)
		t.eq(#sim.units, before, "and they are gone")
		for id in g.Spells.byQueen do
			cast(id, 1)
		end
		g.h:advance(20)
		t.eq(#sim.units, before)
		g.h:assertClean()
	end,

	["aiming: from the window to the view from above, a cast, and everything is given back"] = function(t)
		local g = boot(1)
		local h, p = g.h, g.players[1]
		g.crown(1, "ember")
		h:runScripts("client", p)
		h:advance(9)
		local env = h:env("client", p)
		local function client(path)
			return h:find("StarterPlayer/StarterPlayerScripts/Client/" .. path, env)
		end
		local Bridge, Camera, Guide =
			client("Bridge"), client("Controllers/CameraController"), client("UI/Guide")
		local camera = h:service("Workspace").CurrentCamera
		local hud, kind = p.PlayerGui.Hud, camera.CameraType
		local function open()
			Bridge.open:Fire("colony", "spells")
			h:advance(1)
			h:fire(t.ok(Guide.find("castspell"), "the button"), "Activated")
			h:advance(1.5)
			t.ok(Camera.isOverhead())
			t.eq(hud.Enabled, false)
			t.ok(camera.CFrame.LookVector.Y < -0.95, "straight down")
		end
		local function given()
			h:advance(1.5)
			t.eq(Camera.isOverhead(), false)
			t.eq(hud.Enabled, true)
			t.eq(p.PlayerGui:FindFirstChild("ContextBar"), nil)
			t.eq(h:service("Workspace"):FindFirstChild("SpellMark"), nil)
			t.eq(camera.CameraType, kind)
		end
		open()
		Bridge.cancel:Fire()
		given()
		open()
		Bridge.open:Fire("shop")
		given()
		Bridge.open:Fire(nil)
		open()
		p:LoadCharacter()
		given()
		open()
		local at = Camera.focus()
		Camera.glide(at + at.Unit * 30)
		h:advance(1)
		h:fire(t.ok(Guide.find("spell:cast")), "Activated")
		h:advance(0.5)
		t.eq(g.colonies[1].data.spells.cast, 1)
		h:advance(5)
		given()
		Bridge.aim:Fire("ember")
		h:advance(1)
		t.eq(Camera.isOverhead(), false, "she rests")
		h:assertClean()
	end,
}
