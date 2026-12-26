-- What each ant of the Night Market and of prestige can do and nobody else.
local Harness = require("../harness")
local h = Harness.new()
local Combat = h:serverModule("Sim/Combat")
local Units = h:shared("Config/Units")
local Codec = h:shared("Net/UnitCodec")
local STATUS = Codec.STATUS

local function setup()
	local sim = Combat.new({ a = { friend = true }, friend = { a = true } })
	local nid = 0
	local g = { sim = sim }
	-- `extra.hp` and `extra.damage` replace the unit's own
	function g.add(owner, unit, x, z, extra)
		nid += 1
		extra = extra or {}
		local def = Units.byId[unit]
		return sim:spawn({
			nid = nid,
			owner = owner,
			player = owner ~= "neutral",
			slot = 1,
			def = def,
			stats = {
				hp = extra.hp or def.hp,
				damage = extra.damage or def.damage,
				range = def.range,
				speed = def.speed,
			},
			x = x,
			z = z,
			seat = nid,
			goal = extra.goal,
			guard = extra.guard,
		})
	end
	function g.run(seconds, each)
		for _ = 1, seconds * 10 do
			sim:step(0.1)
			if each and each() then
				return true
			end
		end
		return false
	end
	-- how often it used its power since the last look, by the shots clients are told about
	function g.uses(u)
		local n = 0
		for _, s in sim.shots do
			n += if s.from == u.nid and s.to == u.nid then 1 else 0
		end
		table.clear(sim.shots)
		return n
	end
	return g
end
local function has(sim, u, bit)
	return bit32.btest(sim:status(u), bit)
end
-- Somebody to hit who does not hit back and lives forever.
local DUMMY = { hp = 1e9, damage = 0 }

return {
	["a web holds its target and takes fliers out of the sky, then lets go for a while"] = function(t)
		local g = setup()
		local spider = g.add("a", "bolas_spider", 0, 0, { damage = 1 })
		local wasp = g.add("b", "wasp", 20, 0, DUMMY)
		t.ok(wasp.air)
		t.ok(
			g.run(6, function()
				return wasp.pinnedTill > 0
			end),
			"caught"
		)
		t.ok(not wasp.air, "on the ground, where everybody can hit it")
		t.ok(has(g.sim, wasp, STATUS.pinned))
		t.ok(g.uses(spider) > 0, "clients are told")
		local x, z, free, held = wasp.x, wasp.z, 0, 0
		g.run(12, function()
			if wasp.pinnedTill > 0 then
				held += 1
				if held < 25 then
					t.near(wasp.x, x, 0.01)
					t.near(wasp.z, z, 0.01)
				end
			else
				free += 1
				t.ok(wasp.air, "flies again")
			end
		end)
		local power = Units.powers.bolas_spider
		local share = power.rest / (power.rest + power.seconds)
		t.ok(free >= 120 * share * 0.7, `never held for good: free {free} of 120`)
	end,
	["two spiders catch two prey, and bosses shrug a web off"] = function(t)
		local g = setup()
		g.add("a", "bolas_spider", 0, 0, { damage = 1 })
		g.add("a", "bolas_spider", 0, 6, { damage = 1 })
		local one, two = g.add("b", "stag_beetle", 18, 0, DUMMY), g.add("b", "stag_beetle", 20, 5, DUMMY)
		t.ok(
			g.run(8, function()
				return one.pinnedTill > 0 and two.pinnedTill > 0
			end),
			"both held at once"
		)

		g = setup()
		for i = 1, 6 do
			g.add("a", "bolas_spider", 0, i * 5 - 17, { damage = 1 })
		end
		local boss
		for _, def in Units.list do
			boss = if def.tier >= Units.BOSS_TIER then g.add("neutral", def.id, 24, 0, DUMMY) else boss
			if boss then
				break
			end
		end
		local held = 0
		g.run(30, function()
			held += if boss.pinnedTill > 0 then 1 else 0
		end)
		t.ok(held > 0 and held < 50, `six spiders hold a boss for {held / 10} of 30 seconds`)
	end,
	["an assassin is out of sight until its first blow, which counts five times"] = function(t)
		local g = setup()
		local bug = g.add("a", "assassin_bug", 0, 0, { damage = 100 })
		t.ok(has(g.sim, bug, STATUS.hidden), "born hidden")
		g.sim.turrets.t = { owner = "b", x = 0, z = 10, damage = 50, range = 60, cooldown = 0.5, readyAt = 0 }
		local prey = g.add("b", "stag_beetle", 26, 0, { hp = 1e6, damage = 1 })
		local before = prey.hp
		t.ok(
			g.run(10, function()
				if prey.hp == before then
					t.eq(prey.target, nil, "saw nothing coming")
					t.eq(bug.hp, bug.maxHp, "thorns see nothing either")
				end
				return prey.hp < before
			end),
			"strikes"
		)
		t.near(before - prey.hp, 500, 1)
		t.ok(not has(g.sim, bug, STATUS.hidden))
		t.eq(g.uses(bug), 1)
		before = prey.hp
		g.run(1.2)
		t.near((before - prey.hp) % 100, 0, 0.01)
		t.ok(before - prey.hp <= 200, "the next ones are ordinary")
		g.run(1)
		t.ok(bug.hp < bug.maxHp, "now they fight back")
		g.sim:remove(prey)
		g.sim.turrets.t = nil
		g.run(Units.powers.assassin_bug.rest + 1)
		t.ok(has(g.sim, bug, STATUS.hidden), "hides again once it is quiet")
	end,
	["a blow meant for another uncovers an assassin"] = function(t)
		local g = setup()
		local bug = g.add("a", "assassin_bug", 40, 3)
		bug.powerAt = math.huge
		g.add("a", "stag_beetle", 40, 0, DUMMY)
		local shooter = g.add("b", "antlion", 0, 0, { damage = 10 })
		t.ok(shooter.def.splash)
		t.ok(
			g.run(10, function()
				return bug.hp < bug.maxHp
			end),
			"hit by the splash"
		)
		t.ok(not bug.hidden)
	end,
	["a vampire drinks half of what it deals and shares when it is full"] = function(t)
		local g = setup()
		local moth = g.add("a", "vampire_moth", 0, 0, { hp = 1000, damage = 100 })
		local friend = g.add("a", "stag_beetle", 6, 3, { hp = 1e5, damage = 0 })
		moth.hp, friend.hp = 900, 5000
		moth.foughtAt, friend.foughtAt = 1e9, 1e9 -- no healing by rest
		g.add("b", "stag_beetle", 8, 0, DUMMY)
		g.run(4, function()
			return moth.hp > 900
		end)
		t.eq(moth.hp, 950, "first itself")
		t.eq(friend.hp, 5000, "not yet")
		local own = friend.hp
		g.run(3)
		t.eq(moth.hp, 1000, "never above full")
		t.ok(friend.hp >= own + 50, "then the most hurt friend nearby")
	end,
	["whoever a jewel wasp slays gets up on its side, for a while"] = function(t)
		local g = setup()
		local rises, deaths = {}, {}
		g.sim.onRise = function(victim, by)
			local u = g.sim:spawn({
				nid = 1000 + #rises,
				owner = by.owner,
				player = true,
				slot = 1,
				def = victim.def,
				stats = {
					hp = victim.maxHp,
					damage = victim.damage,
					range = victim.range,
					speed = victim.speed,
				},
				x = victim.x,
				z = victim.z,
				seat = 1,
				master = by,
				fadesAt = g.sim.time + Units.powers.jewel_wasp.seconds,
			})
			table.insert(rises, u)
			return true
		end
		g.sim.onDeath = function(u, killer)
			table.insert(deaths, { u = u, killer = killer })
		end
		local wasp = g.add("a", "jewel_wasp", 0, 0, { hp = 1e9 })
		for i = 1, 4 do
			g.add("neutral", "soldier", 6 + i, i, { hp = 10, damage = 0 })
		end
		local most = 0
		g.run(8, function()
			most = math.max(most, wasp.raised)
		end)
		t.eq(#rises, 2, "two at once and no more")
		t.eq(most, 2)
		t.eq(#deaths, 4, "each of them really died")
		t.eq(deaths[1].killer, "a")
		for _, u in rises do
			t.eq(u.owner, "a")
			t.ok(u.alive and has(g.sim, u, STATUS.raised))
		end
		g.run(14)
		t.ok(not rises[1].alive and not rises[2].alive, "their time is up")
		t.eq(wasp.raised, 0, "room for the next two")

		-- neither the risen nor a boss can be raised
		local again = g.add("neutral", "soldier", 6, 0, { hp = 10 })
		again.master = wasp
		wasp.raised = 0
		local count = #rises
		g.run(4)
		t.ok(not again.alive)
		t.eq(#rises, count)
	end,
	["an acid cloud burns its enemies for four seconds, never twice at a time"] = function(t)
		local function burnt(scorpions)
			local g = setup()
			for i = 1, scorpions do
				local s = g.add("a", "whip_scorpion", 0, i * 8, { damage = 1000, hp = 1e9 })
				s.readyAt = 0
			end
			local victim = g.add("neutral", "stag_beetle", 30, 8, DUMMY)
			local friend = g.add("friend", "stag_beetle", 31, 12, DUMMY)
			t.ok(
				g.run(5, function()
					return #g.sim.clouds >= scorpions
				end),
				"clouds lie there"
			)
			for _, u in g.sim.units do
				u.readyAt = math.huge -- no more shots
			end
			g.run(0.1)
			local before = victim.hp
			g.run(3)
			local dealt = before - victim.hp
			g.run(3)
			t.eq(#g.sim.clouds, 0)
			local after = victim.hp
			g.run(1)
			t.eq(victim.hp, after, "gone")
			t.eq(friend.hp, friend.maxHp, "friends are safe")
			return dealt
		end
		local one = burnt(1)
		t.near(one, 600, 101) -- 20% of 1000, each of 3 seconds
		t.near(burnt(3), one, 101)
	end,
	["an eclipse shields friends, and only while there is a fight"] = function(t)
		local g = setup()
		local roller = g.add("a", "moon_roller", 0, 0, { damage = 1 })
		local near = g.add("friend", "soldier", 10, 8, { hp = 400, damage = 0 })
		local far = g.add("a", "soldier", 0, 80, { hp = 400, damage = 0 })
		g.run(3)
		t.eq(near.shield, 0, "nobody to fight")
		local foe = g.add("b", "stag_beetle", 16, 0, DUMMY)
		t.ok(
			g.run(4, function()
				return near.shield > 0
			end),
			"up it goes"
		)
		t.eq(near.shield, 100, "a quarter of its health")
		t.eq(roller.shield, roller.maxHp / 4)
		t.eq(far.shield, 0, "out of reach")
		t.eq(foe.shield, 0, "not for enemies")
		t.ok(has(g.sim, near, STATUS.shield))
		g.run(7)
		t.ok(not has(g.sim, near, STATUS.shield), "over")
		local uses = 0
		table.clear(g.sim.shots)
		g.run(30)
		uses = g.uses(roller)
		t.ok(uses >= 2 and uses <= 4, `{uses} times in 30 seconds`)
	end,
	["hot ash burns on after the hit, does not add up, and nobody can heal it"] = function(t)
		local function burnt(wings)
			local g = setup()
			for i = 1, wings do
				g.add("a", "ashwing", 0, i * 5, { damage = 1000, hp = 1e9 })
			end
			local foe = g.add("b", "stag_beetle", 8, 5, { hp = 1e6, damage = 0 })
			g.add("b", "medic", 14, 5, { hp = 1e9 })
			t.ok(
				g.run(4, function()
					return foe.scorchTill > 0
				end),
				"alight"
			)
			for _, u in g.sim.units do
				if u.owner == "a" then
					u.readyAt = math.huge
				end
			end
			g.run(0.6) -- the last blows land
			foe.hp = 5e5
			local before = foe.hp
			g.run(2)
			local dealt = before - foe.hp
			g.run(1)
			local over = foe.hp
			g.run(3)
			t.ok(foe.hp > over, "healed again once it is out")
			return dealt
		end
		local each = 1000 * Units.powers.ashwing.share
		t.near(burnt(1), 2 * each, each * 0.6)
		t.near(burnt(3), 2 * each, each * 0.6, "three do not burn hotter")
	end,
	["a phoenix ant rises from its ashes once, then not for a while"] = function(t)
		local g = setup()
		local deaths = 0
		g.sim.onDeath = function()
			deaths += 1
		end
		local bird = g.add("a", "phoenix_ant", 0, 0, { hp = 1000, damage = 0 })
		local power = Units.powers.phoenix_ant
		g.sim:wound(bird, 5000, "b")
		t.ok(bird.alive)
		t.eq(bird.hp, 1000 * power.share)
		t.eq(deaths, 0)
		t.eq(g.uses(bird), 1, "clients are told")
		g.sim:wound(bird, 5000, "b")
		t.ok(not bird.alive, "not twice in a row")
		t.eq(deaths, 1)
		local later = g.add("a", "phoenix_ant", 0, 0, { hp = 1000, damage = 0 })
		g.sim:wound(later, 5000, "b")
		g.run(power.rest + 1)
		g.sim:wound(later, 5000, "b")
		t.ok(later.alive, "again after a rest")
	end,
	["a dark sun drags every enemy up to the knight, but no friend and no boss"] = function(t)
		local g = setup()
		local knight = g.add("a", "umbra_knight", 0, 0, { damage = 0, hp = 1e9 })
		knight.speed = 0
		local near = g.add("b", "antlion", 22, 0, DUMMY)
		local flier = g.add("b", "wasp", 0, 24, DUMMY)
		local far = g.add("b", "antlion", 60, 0, DUMMY)
		local friend = g.add("friend", "stag_beetle", -20, 0, DUMMY)
		local boss = g.add("neutral", "boss_mantis", 0, -30, DUMMY)
		for _, u in { near, flier, far, friend, boss } do
			u.speed = 0
		end
		local function off(u)
			return math.sqrt((u.x - knight.x) ^ 2 + (u.z - knight.z) ^ 2) - u.radius - knight.radius
		end
		t.ok(
			g.run(3, function()
				return knight.powerAt > 0
			end),
			"somebody to fight"
		)
		g.run(1)
		t.ok(off(near) < 5, `within reach: {off(near)}`)
		t.ok(off(flier) < 5, `fliers too: {off(flier)}`)
		t.near(far.x, 60, 0.1)
		t.near(friend.x, -20, 0.1)
		t.near(boss.z, -30, 0.1)
		table.clear(g.sim.shots)
		g.run(28)
		local uses = g.uses(knight)
		t.ok(uses >= 2 and uses <= 4, `{uses} times in 28 seconds`)
	end,
	["a drum quickens blows and a banner makes them harder"] = function(t)
		local function dealt(helper)
			local g = setup()
			g.add("a", "stag_beetle", 0, 0, { hp = 1e9, damage = 100 })
			if helper then
				g.add("a", helper, -4, 0, { hp = 1e9, damage = 0 })
			end
			local foe = g.add("b", "stag_beetle", 8, 0, DUMMY)
			g.run(40)
			return foe.maxHp - foe.hp
		end
		local alone = dealt(nil)
		t.near(dealt("drummer") / alone, 1.13, 0.05)
		t.near(dealt("banner_major") / alone, 1.2, 0.03)
	end,
	["marks survive the wire"] = function(t)
		local list = { { nid = 65535, status = 15 }, { nid = 3, status = 0 } }
		local b = Codec.encodeMarks(list)
		t.eq(buffer.len(b), 6)
		local back = Codec.decodeMarks(b)
		t.eq(#back, 2)
		t.eq(back[1].nid, 65535)
		t.eq(back[1].status, 15)
		t.eq(back[2].status, 0)
	end,
}
